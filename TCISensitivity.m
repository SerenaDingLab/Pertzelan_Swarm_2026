classdef TCISensitivity
    % TCISensitivity  Generate, load, and plot TCI pipeline sensitivity data.
    %
    % The three representative cases are defined in DataManager:
    %   TCI_SENSITIVITY_CASE_NAMES  — subfolder names  (DA609, N2MIR, N2Hole)
    %   TCI_SENSITIVITY_CASE_LABELS — display labels
    %   ROOT_TCI_SENSITIVITY_AF     — AllFrames output root
    %   ROOT_TCI_SENSITIVITY_AFA    — AllFramesAnalyzer output root
    %
    % Typical workflow:
    %   TCISensitivity.generate();          % run once; slow
    %   TCISensitivity.plot("res");
    %   TCISensitivity.plot("time");
    
    % Source AF files for the three representative cases.
    % Paths are relative to DataManager.AF_SURABHI.
    properties (Constant, Access = private)
        % SOURCE_AF_RELPATHS = [ ...
        %     "Dataset1_15_wurmuration\ProcessedVideos\BRIGHTFIELD_TIFF\DA609\20240426\DA609_8K_OMG2_14K_20240426_01af.mat", ...
        %     "Dataset1_15_wurmuration\ProcessedVideos\BRIGHTFIELD_TIFF\N2\20240925\N2_20K_OMG10_1K_20240925-02af.mat", ...
        %     "Dataset1_15_wurmuration\ProcessedVideos\BRIGHTFIELD_TIFF\N2\20240817\N2_20K+OMG10_1K_17_8_24-01af.mat"];
        SOURCE_AF_RELPATHS = [ ...
            "DA609\20240426\DA609_8K_OMG2_14K_20240426_01", ...
            "N2\20240925\N2_20K_OMG10_1K_20240925-02", ...
            "N2\20240817\N2_20K+OMG10_1K_17_8_24-01"];
        
        % Each column: [medianBufferSize; downSampleSize]
        % "res"  sweep: mbs*dss == 60  → x-axis = mbs (subsamples per 10-min buffer)
        % "time" sweep: mbs == 6       → x-axis = mbs*dss*10/60 (buffer duration, min)
        % af1_1 (mbs=1, dss=1) = no temporal pooling; used only as qualitative reference.
        SWEEP_PARAMS = [1  3  6  12 60  1  6  6   6   6   6 ; ...   % medianBufferSize
            60 20 10 5  1   1  1  5   10  20  30];       % downSampleSize
    end
    
    methods (Static)
        function generate()
            % Reprocess the 3 source AF files under all parameter combinations
            % and save AF + AFA results for the sensitivity sweep.
            % Run once; existing files are overwritten.
            
            vidPaths  = DataManager.VID_SURABHI + "\" + TCISensitivity.SOURCE_AF_RELPATHS;
            %afPaths   = DataManager.AF_SURABHI + "\" + TCISensitivity.SOURCE_AF_RELPATHS;
            afRoot    = DataManager.ROOT_TCI_SENSITIVITY_AF;
            afaRoot   = DataManager.ROOT_TCI_SENSITIVITY_AFA;
            caseNames = DataManager.TCI_SENSITIVITY_CASE_NAMES;
            sourceNames = TCISensitivity.SOURCE_AF_RELPATHS;
            mbs       = TCISensitivity.SWEEP_PARAMS(1,:);
            dss       = TCISensitivity.SWEEP_PARAMS(2,:);
            dm = DataManager();
            parfor iC = 1:numel(vidPaths)
                %res       = load(osPath(afPaths(iC)));
                sourceDir   = afRoot + "\temp\" + sourceNames(iC);
                if ~exist(sourceDir, 'dir'), mkdir(sourceDir); end
                caseDir   = afRoot + "\" + caseNames(iC);
                if ~exist(caseDir, 'dir'), mkdir(caseDir); end
                
                for i = 1:numel(mbs)
                    %af = res.obj;
                    af = AllFrames(vidPaths(iC),sourceDir);
                    af.makeAllFrames(mbs(i), dss(i));
                    saveparfor(caseDir + "\af" + mbs(i) + "_" + dss(i) + ".mat", af, "af");
                end
            end
            
            % DatasetProcessor.createProcessedDataset(afRoot, afaRoot, ".mat", @dm.generateAFA);
            dp = DatasetProcessor();
            dp.createProcessedDataset(afRoot, afaRoot, ".mat", ...
                @(p,o,pc) dm.generateAFA(p, o, pc, true));
        end
        
        function d = loadData(mode)
            % Load sensitivity sweep results for a given mode.
            %   mode "res"  — vary subsamples per 10-min buffer (mbs*dss==60)
            %   mode "time" — vary buffer duration at fixed 6 subsamples (mbs==6)
            %
            % Returns struct d with fields used directly by plot().
            
            d.metrics      = ["largeHoleArea5", "largestDiscRadius"];
            d.metricLabels = ["Large hole area (mm²)", "TCI bulkiness (mm)"];
            d.caseNames    = DataManager.TCI_SENSITIVITY_CASE_NAMES;
            d.caseLabels   = DataManager.TCI_SENSITIVITY_CASE_LABELS;
            d.caseColors   = [0.85 0.33 0.10;   % DA609
                0.05 0.25 0.55;   % N2 large holes
                0.35 0.65 0.90];  % N2 large bulkiness
            d.mode = mode;
            
            if mode == "res"
                filterFn  = @(mbs, dss) (mbs * dss) == 60 && ~(mbs == 1 && dss == 1);
                xFn       = @(mbs, ~)   mbs;
                d.defaultX = 6;
                d.xLabel   = "Subsamples per 10-min buffer";
            elseif mode == "time"
                filterFn  = @(mbs, dss) mbs == 6 && ~(mbs == 1 && dss == 1);
                xFn       = @(mbs, dss) mbs * dss * 10 / 60;
                d.defaultX = 10;
                d.xLabel   = "Buffer duration (min)";
            else
                error("unknown mode: " + mode);
            end
            
            afaRoot  = DataManager.ROOT_TCI_SENSITIVITY_AFA;
            expr     = '[^\d](\d+)_(\d+)[^\d]';
            nCases   = numel(d.caseNames);
            nMetrics = numel(d.metrics);
            d.xData  = cell(1, nCases);
            d.yData  = cell(nMetrics, nCases);
            
            for iC = 1:nCases
                folder   = fullfile(afaRoot, d.caseNames(iC));
                matFiles = dir(fullfile(folder, '*_afa.mat'));
                xVec     = [];
                yVecs    = cell(nMetrics, 1);
                
                for k = 1:numel(matFiles)
                    tok = regexp(matFiles(k).name, expr, 'tokens', 'once');
                    if isempty(tok), continue; end
                    mbs = str2double(tok{1});
                    dss = str2double(tok{2});
                    if ~filterFn(mbs, dss), continue; end
                    
                    S = load(fullfile(folder, matFiles(k).name), 'afa');
                    if ~isfield(S, 'afa'), continue; end
                    
                    xVec(end+1) = xFn(mbs, dss); %#ok<AGROW>
                    for iM = 1:nMetrics
                        yVecs{iM}(end+1) = S.afa.(d.metrics(iM)); %#ok<AGROW>
                    end
                end
                
                [xVec, idx] = sort(xVec);
                d.xData{iC} = xVec;
                for iM = 1:nMetrics
                    d.yData{iM, iC} = yVecs{iM}(idx);
                end
            end
        end
        function plot(mode)
            % Load and plot sensitivity curves, then log stability stats.
            %
            % Fixed: create valid dummy legend handles on an invisible axes
            % to avoid the MATLAB legend error for objects with only NaN data.
            
            d        = TCISensitivity.loadData(mode);
            nCases   = numel(d.caseNames);
            nMetrics = numel(d.metrics);
            logger   = StatisticsLogger();
            figRef   = "FigS3_sensitivity_" + mode;
            
            fig = figure;
            t   = tiledlayout(fig, 1, nMetrics, "Padding", "compact", "TileSpacing", "compact");
            
            for iM = 1:nMetrics
                ax = nexttile(t);
                hold(ax, "on");
                
                for iC = 1:nCases
                    x = d.xData{iC};
                    y = d.yData{iM, iC};
                    if isempty(x), continue; end
                    
                    plot(ax, x, y, '-', 'Color', d.caseColors(iC,:), 'LineWidth', 1.5);
                    set(ax, "XScale", "log")
                    scatter(ax, x, y, 40, d.caseColors(iC,:), 'filled');
                    
                    % unique key per metric × case — prevents addOrUpdateRow collision
                    mKey = d.metrics(iM) + "_" + d.caseNames(iC);
                    
                    isDefault = (x == d.defaultX);
                    if any(isDefault)
                        scatter(ax, x(isDefault), y(isDefault), 120, 'k', 'o', ...
                            'LineWidth', 1.5, 'MarkerFaceColor', 'none');
                        
                        valAtDefault = y(isDefault);
                        maxDev       = max(abs(y - valAtDefault));
                        logger.logDescriptive(figRef, mKey, ...
                            d.caseLabels(iC) + " — value at default / max absolute deviation", ...
                            valAtDefault, maxDev, d.metricLabels(iM), ...
                            "mode=" + mode + "; default " + d.xLabel + "=" + d.defaultX);
                        
                        % Failure-mode: value at minimum x and fold-change from default
                        xMin = min(x);
                        if xMin ~= d.defaultX
                            valAtMin = y(x == xMin);
                            logger.logDescriptive(figRef, mKey + "_atMinX", ...
                                d.caseLabels(iC) + " — value at min x / fold-change from default", ...
                                valAtMin, valAtMin / valAtDefault, d.metricLabels(iM), ...
                                "mode=" + mode + "; min " + d.xLabel + "=" + xMin);
                        end
                        
                        % Over-aggregation: value at maximum x (time mode only)
                        if mode == "time"
                            xMax = max(x);
                            valAtMax = y(x == xMax);
                            logger.logDescriptive(figRef, mKey + "_atMaxX", ...
                                d.caseLabels(iC) + " — value at max x / fold-change from default", ...
                                valAtMax, valAtMax / valAtDefault, d.metricLabels(iM), ...
                                "mode=" + mode + "; max " + d.xLabel + "=" + xMax);
                        end
                    end
                end
                
                % Plateau stability (res only): max % change from default across all cases
                if mode == "res"
                    maxPctChange = 0;
                    for iC2 = 1:nCases
                        x2 = d.xData{iC2};
                        y2 = d.yData{iM, iC2};
                        idxDef = find(x2 == d.defaultX, 1);
                        plateauMask = x2 > d.defaultX;
                        if ~isempty(idxDef) && any(plateauMask) && y2(idxDef) ~= 0
                            pct = max(abs(y2(plateauMask) - y2(idxDef))) / abs(y2(idxDef)) * 100;
                            maxPctChange = max(maxPctChange, pct);
                        end
                    end
                    logger.logDescriptive(figRef, d.metrics(iM) + "_plateau_pct", ...
                        "All cases — max % deviation from default in plateau (x > default)", ...
                        maxPctChange, NaN, "%", ...
                        "plateau x > " + d.defaultX + "; " + nCases + " cases");
                end
                
                xlabel(ax, d.xLabel);
                ylabel(ax, d.metricLabels(iM));
                grid(ax, "on");
                hold(ax, "off");
            end
            
            % ----------------------------
            % Create legend using an invisible axes with valid dummy handles
            % ----------------------------
            % Invisible axes to host dummy handles (guaranteed valid objects)
            axLegend = axes(fig, 'Visible','off', 'Units','normalized', 'Position',[0 0 1 1]);
            hold(axLegend, 'on');
            legendHandles = gobjects(1, nCases);
            for i = 1:nCases
                legendHandles(i) = plot(axLegend, NaN, NaN, '-', ...
                    'LineWidth', 1.5, 'Color', d.caseColors(i,:));
            end
            legend(axLegend, legendHandles, replace(d.caseLabels, "npr-1", "\itnpr-1\rm"), "Location", "best");
            set(axLegend, 'Visible','off');
        end
    end
end