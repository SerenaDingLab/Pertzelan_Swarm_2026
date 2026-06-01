classdef StrainComparison < handle
    properties
        sdN2 StrainDataset;
        sdDA609 StrainDataset;
        
        outRootSensitivityAllFrames string;
        outRootSensitivityAFA string;
        
        dm DataManager;
        mode string;
        name string;
        
        exampleFiles = ["Dataset1_15_wurmuration\ProcessedVideos\BRIGHTFIELD_TIFF\DA609\20240426\DA609_8K_OMG2_14K_20240426_01af.mat", ...
            "Dataset1_15_wurmuration\ProcessedVideos\BRIGHTFIELD_TIFF\N2\20240925\N2_20K_OMG10_1K_20240925-02af.mat", ...
            "Dataset1_15_wurmuration\ProcessedVideos\BRIGHTFIELD_TIFF\N2\20240817\N2_20K+OMG10_1K_17_8_24-01af.mat"];
        
    end
    methods
        function obj = StrainComparison(mode)
            if nargin < 1
                mode="exp";
            end
            obj.mode = mode;
            obj.name = obj.mode;
            obj.outRootSensitivityAllFrames = osPath("Assaf/AllFramesSensitivity");
            obj.outRootSensitivityAFA = obj.outRootSensitivityAllFrames+"AFA";
            obj.dm = DataManager();
            switch obj.mode
                case "exp"
                    obj.sdN2 = StrainDataset(osPath(obj.dm.AFA_SURABHI+"\N2"), "N2");
                    obj.sdDA609 = StrainDataset(osPath(obj.dm.AFA_SURABHI+"\DA609"), "DA609");
                case "sim"
                    obj.sdN2 = StrainDataset(osPath(obj.dm.ROOT_FAKED_DATASET  +"\AFA\N2"), "N2");
                    obj.sdDA609 = StrainDataset(osPath(obj.dm.ROOT_FAKED_DATASET+"\AFA\DA609"), "DA609");
                case "simPopSize"
                    obj.sdN2 = StrainDataset(osPath(obj.dm.ROOT_FAKED_DATASET_VAR_POP_SIZE  +"\AFA\N2"), "N2");
                    obj.sdDA609 = StrainDataset(osPath(obj.dm.ROOT_FAKED_DATASET_VAR_POP_SIZE+"\AFA\DA609"), "DA609");
                    % case "simAspectRatio"
                    %     obj.sdN2 = StrainDataset(osPath(obj.dm.ROOT_FAKED_DATASET_VAR_ASPECT_RATIO  +"\AFA\N2"), "N2");
                    %     obj.sdDA609 = StrainDataset(osPath(obj.dm.ROOT_FAKED_DATASET_VAR_ASPECT_RATIO+"\AFA\DA609"), "DA609");
                otherwise
                    error("unknown mode: "+mode);
            end
        end
        function generateCrossSnapshots(obj)
            vr = VideoReader("crossVideoshort.mp4");
            crossX = 1008;
            crossY = 818;
            xPadding = crossX - 826;
            yPadding = abs(crossY - 950);
            cropRect = [crossX - xPadding, crossY - yPadding, ...
                2*xPadding, 2*yPadding];
            f0 = imcrop(vr.read(92), cropRect);
            f1 = imcrop(vr.read(88), cropRect);
            f2 = imcrop(vr.read(100), cropRect);
            f3 = imcrop(vr.read(108), cropRect);
            f4 = imcrop(vr.read(125), cropRect);
            figure; imshow(f0);
            %figure; imshow(f1);
            figure; imshow(f2);
            %figure; imshow(f3);
            figure; imshow(f4);
        end
        function plotAllMetrics(obj, otherSC, metrics)
            % plotAllMetrics  2×2 tiled violin comparison of two StrainComparison.
            %
            %   Each panel: 4 violins
            %     pos 1 – obj.sdN2        (light blue)
            %     pos 2 – obj.sdDA609     (dark blue)
            %     pos 3 – otherSC.sdN2    (light red)
            %     pos 4 – otherSC.sdDA609 (dark red)
            %   Significance brackets within each AR's N2 vs DA609 pair.
            %
            %   Usage:  ar1.plotAllMetrics(ar2)
            if nargin < 3
                metrics = ["waveSpeedTotal", "waveMeanWidths", "waveMeanSquares", ...
                    "bimScoreSmall", "largeHoleArea5", "MIR"];
                %"waveMeanWaveBimScores"?
            end
            labels  = ["(i)", "(ii)", "(iii)", "(iv)", "(v)", "(vi)"];
            
            % Colour scheme: two hues × light/dark
            colors = [0.20 0.45 0.70;   % obj   N2
                0.07 0.24 0.42;   % obj   DA609
                0.85 0.33 0.10;   % other N2
                0.50 0.15 0.05];  % other DA609
            
            fig = figure;
            layout = [1 1; 1 2; 2 2; 2 2; 2 3; 2 3];
            t = tiledlayout(fig, layout(numel(metrics), 1), layout(numel(metrics), 2), "Padding", "compact", "TileSpacing", "compact");
            for i = 1:numel(metrics)
                ax = nexttile(t, i);
                hold(ax, 'on');
                
                % Extract & clean (raw)
                A = obj.sdN2.dataTableExp.(metrics(i));        A = A(~isnan(A));
                B = obj.sdDA609.dataTableExp.(metrics(i));     B = B(~isnan(B));
                C = otherSC.sdN2.dataTableExp.(metrics(i));    C = C(~isnan(C));
                D = otherSC.sdDA609.dataTableExp.(metrics(i)); D = D(~isnan(D));
                
                if strcmp(metrics(i), "waveSpeedManual")
                    if isempty(A), A = obj.sdN2.dataTableExp.waveSpeedTotal;       A = A(~isnan(A)); end
                    if isempty(B), B = obj.sdDA609.dataTableExp.waveSpeedTotal;    B = B(~isnan(B)); end
                    if isempty(C), C = otherSC.sdN2.dataTableExp.waveSpeedTotal;   C = C(~isnan(C)); end
                    if isempty(D), D = otherSC.sdDA609.dataTableExp.waveSpeedTotal; D = D(~isnan(D)); end
                end
                
                % Keep raw copies for console output
                rawA = A;  rawB = B;  rawC = C;  rawD = D;
                
                % Normalise each pair independently to [0 1].
                % p-values are invariant under monotone scaling so permTest
                % inside drawSigBracket stays valid on the scaled data.
                [A, B] = normalizePair(A, B);
                [C, D] = normalizePair(C, D);
                
                % Draw four groups via shared helper (receives scaled data)
                drawViolinGroup(ax, 1, A, colors(1,:));
                drawViolinGroup(ax, 2, B, colors(2,:));
                drawViolinGroup(ax, 3, C, colors(3,:));
                drawViolinGroup(ax, 4, D, colors(4,:));
                
                % Significance brackets (scaled data → correct y-placement)
                % Significance brackets at a shared y so bars align across pairs
                yShared = max([A; B; C; D]) * 1.10;
                drawSigBracket(ax, 1, 2, A, B, yShared);
                drawSigBracket(ax, 3, 4, C, D, yShared);
                %ylim(ax, [0, yShared * 1.18]);
                ylim(ax, [-0.55, 1.6]);
                % Labels
                set(ax, 'XTick', [1 2 3 4], ...
                    'XTickLabel', {obj.name+' N2',    obj.name+' DA609', ...
                    otherSC.name+' N2', otherSC.name+' DA609'});
                ylabel(ax, "Normalized " + metrics(i) + " [0–1]");
                
                % Panel label
                % text(ax, 0.02, 0.98, labels(i), ...
                %     "Units", "normalized", "FontWeight", "bold", ...
                %     "FontSize", 12, "HorizontalAlignment", "left", ...
                %     "VerticalAlignment", "top");
                
                hold(ax, 'off');
                
                % Console summary (raw and normalised)
                names    = {obj.name+'. N2', obj.name+'. DA609', otherSC.name+'. N2', otherSC.name+'. DA609'};
                rawGroups = {rawA, rawB, rawC, rawD};
                groups    = {A,    B,    C,    D};
                % Log to StatisticsLogger
                logger = StatisticsLogger();  % Loads existing table
                
                % Figure reference
                if strcmp(obj.name, "exp") && strcmp(otherSC.name, "sim")
                    figBase = "Fig3";
                elseif strcmp(obj.name, "sim") && strcmp(otherSC.name, "sim")
                    figBase = "Fig3_sim_only";
                else
                    figBase = "Comparison_" + obj.name + "_vs_" + otherSC.name;
                end
                
                % Log obj dataset (exp or sim1)
                logger.logTwoGroup(...
                    figBase + "_" + metrics(i), ...
                    metrics(i), ...
                    names{1}, mean(rawA,'omitnan'), std(rawA,'omitnan'), numel(rawA), ...
                    names{2}, mean(rawB,'omitnan'), std(rawB,'omitnan'), numel(rawB), ...
                    'Permutation', permTest(A,B), ...
                    '[VERIFY]', obj.name + ' dataset');
                
                % Log other dataset (sim or sim2)
                logger.logTwoGroup(...
                    figBase + "_" + metrics(i) + "_other", ...
                    metrics(i), ...
                    names{3}, mean(rawC,'omitnan'), std(rawC,'omitnan'), numel(rawC), ...
                    names{4}, mean(rawD,'omitnan'), std(rawD,'omitnan'), numel(rawD), ...
                    'Permutation', permTest(C,D), ...
                    '[VERIFY]', otherSC.name + ' dataset');
            end
        end
        function [a, b] = normalizePair(a, b)
            lo = min([a; b]);
            hi = max([a; b]);
            rng = hi - lo;
            if rng == 0          % constant data → leave as zeros
                a = zeros(size(a));
                b = zeros(size(b));
            else
                a = (a - lo) / rng;
                b = (b - lo) / rng;
            end
        end
        function validateMetricDurationIndependence(obj)
            % Pearson correlation between trial duration and primary metrics.
            % Validates that inter-strain comparisons are not confounded by trial length.
            
            tN2    = obj.sdN2.dataTableExp.waveDurationFrames / 6;   % frames → minutes
            tDA609 = obj.sdDA609.dataTableExp.waveDurationFrames / 6;
            
            metrics = ["waveSpeedManual", "waveMeanMIRs", "largeHoleArea5", "MIR"];
            nM      = numel(metrics);
            logger  = StatisticsLogger();
            figRef  = "FigS2_duration_independence";
            
            figure('Color', 'w', 'Units', 'normalized', 'Position', [0.1 0.1 0.7 0.8]);
            
            for i = 1:nM
                m  = metrics(i);
                y1 = obj.sdN2.dataTableExp{:, m};
                y2 = obj.sdDA609.dataTableExp{:, m};
                
                [R1, p1] = corr(tN2,    y1, 'Rows', 'complete');
                [R2, p2] = corr(tDA609, y2, 'Rows', 'complete');
                [Rs1, ps1] = corr(tN2,    y1, 'Rows', 'complete', 'Type', 'Spearman');
                [Rs2, ps2] = corr(tDA609, y2, 'Rows', 'complete', 'Type', 'Spearman');
                
                logger.logDescriptive(figRef, m + "_N2", ...
                    "Pearson R^2 / p, N2 vs trial duration", R1^2, p1, "R^2 / p", ...
                    "Spearman rho=" + sprintf("%.3f", Rs1) + " p=" + sprintf("%.3f", ps1) + ...
                    "; n=" + sum(isfinite(y1) & isfinite(tN2)));
                logger.logDescriptive(figRef, m + "_DA609", ...
                    "Pearson R^2 / p, DA609 vs trial duration", R2^2, p2, "R^2 / p", ...
                    "Spearman rho=" + sprintf("%.3f", Rs2) + " p=" + sprintf("%.3f", ps2) + ...
                    "; n=" + sum(isfinite(y2) & isfinite(tDA609)));
                
                disp(m + "  N2: R²=" + sprintf("%.3f", R1^2) + " p=" + sprintf("%.3f", p1) + ...
                    "  DA609: R²=" + sprintf("%.3f", R2^2) + " p=" + sprintf("%.3f", p2));
                
                subplot(ceil(nM/2), 2, i); hold on;
                scatter(tN2,    y1, 25, [0 0.45 0.74],   'filled', 'MarkerFaceAlpha', 0.5);
                scatter(tDA609, y2, 25, [0.85 0.33 0.10], 'filled', 'MarkerFaceAlpha', 0.5);
                h = lsline;
                set(h(2), 'Color', [0 0.45 0.74],    'LineWidth', 1.2, 'LineStyle', '--');
                set(h(1), 'Color', [0.85 0.33 0.10],  'LineWidth', 1.2, 'LineStyle', '--');
                xlabel("Duration (min)");
                ylabel(strrep(m, "_", " "), 'Interpreter', 'none');
                % title(strrep(m, "_", " ") + newline + ...
                %     "N2 R²=" + sprintf("%.2f", R1^2) + " p=" + sprintf("%.2f", p1) + ...
                %     "  DA609 R²=" + sprintf("%.2f", R2^2) + " p=" + sprintf("%.2f", p2), ...
                %     'Interpreter', 'none');
                grid on;
            end
            relabelSubplots(["Duration (min)","Duration (min)","Duration (min)","Duration (min)"], ["Wave speed (mm/h)", "Wave bulkiness (mm)", "large hole area (mm²)", "TCI bulkiness (mm)"]);
            
            
            [~, p_time] = ttest2(tN2, tDA609);
            logger.logTwoGroup(figRef + "_duration_balance", "waveDuration", ...
                "N2",    mean(tN2,    'omitnan'), std(tN2,    'omitnan'), sum(isfinite(tN2)), ...
                "DA609", mean(tDA609, 'omitnan'), std(tDA609, 'omitnan'), sum(isfinite(tDA609)), ...
                "two-sample t-test", p_time, "min", "trial duration balance");
            
            disp("Duration — N2: " + sprintf("%.1f ± %.0f", mean(tN2,'omitnan'), std(tN2,'omitnan')) + ...
                " min,  DA609: " + sprintf("%.1f ± %.0f", mean(tDA609,'omitnan'), std(tDA609,'omitnan')) + ...
                " min,  t-test p=" + sprintf("%.3f", p_time));
            
            %sgtitle("Metric independence from trial duration", 'FontWeight', 'bold');
        end
        function plotWaveProps(obj)
            obj.sdN2.violinPlot(obj.sdDA609, "waveSpeedTotal");
            obj.sdN2.violinPlot(obj.sdDA609, "waveMeanWidths");
            obj.sdN2.violinPlot(obj.sdDA609, "waveMeanSquares");
        end
        function plotHoleRanksSensitivity_old(obj) % TODO move somewhere that makes sense
            holesRanks = [1,3,5,7,10,15];
            for k = 1:numel(holesRanks)
                holeRank = holesRanks(k);
                obj.sdN2.plotExperimentScatter(obj.sdDA609, ...
                    "largeHoleArea"+holeRank, "largestSquareArea");
                title("hole rank "+holeRank);
            end
        end
        function plotMergedHoleRanking(obj, mode)
            % plotMergedHoleRanking  Plot merged hole data in 'rank' or 'areas' mode + correlation subplot
            %
            % Usage:
            %   plotMergedHoleRanking(obj)            % default: mode = "rank"
            %   plotMergedHoleRanking(obj, "areas")   % show normalized sqrt(area) instead of ranks
            %
            % Behaviour:
            % - merges area matrices returned by generateHoleRankingMatrix() from sdN2 and sdDA609
            % - computes global ranks from the merged areas
            % - orders rows by the rank of the preferred column (prefers column ending with '5', else 3rd)
            % - left subplot: heatmap (rank or normalized-sqrt-area)
            % - right subplot: correlation (Pearson r) between the chosen column and every column (including itself)
            %
            % Correlation is computed on sqrt(area) and uses rows='complete' (ignores NaNs).
            
            if nargin < 2
                mode = "rank";
            end
            mode = string(mode);
            
            % --- pull area matrices and column names ---
            [~, colNames, areaN2]   = obj.sdN2.generateHoleRankingMatrix();
            [~, colNames2, area609] = obj.sdDA609.generateHoleRankingMatrix();
            
            if ~isequal(colNames, colNames2)
                error("plotMergedHoleRanking:ColumnMismatch", "Column names from sdN2 and sdDA609 do not match.");
            end
            
            % --- merge areas ---
            areaMat = [areaN2; area609];     % nExp x nHoles
            [nExp, nHoles] = size(areaMat);
            
            % --- compute GLOBAL ranking from merged areas (1 = largest) ---
            rankMat = NaN(nExp, nHoles);
            for j = 1:nHoles
                col = areaMat(:, j);
                nanMask = isnan(col);
                for i = 1:nExp
                    if nanMask(i)
                        rankMat(i,j) = NaN;
                    else
                        rankMat(i,j) = 1 + sum(~nanMask & col > col(i));
                    end
                end
            end
            
            % --- choose ordering column: prefer largeSkelHoleArea5 (ends with '5') else use 3rd column ---
            idxPrefer = find(~cellfun(@isempty, regexp(colNames, '5$', 'once')), 1);
            if ~isempty(idxPrefer)
                orderCol = idxPrefer;
            else
                orderCol = min(3, nHoles);
                warning("plotMergedHoleRanking:UsingFallbackOrder", ...
                    "Could not find column ending with '5'. Falling back to column %d for ordering.", orderCol);
            end
            
            % --- order rows by rank in chosen column (NaNs last) ---
            rowKey = rankMat(:, orderCol);
            if all(isnan(rowKey))
                rowOrder = 1:nExp; % nothing valid; keep original order
            else
                tmpKey = rowKey;
                tmpKey(isnan(tmpKey)) = max(tmpKey(~isnan(tmpKey)), [], 'omitnan') + 1;
                [~, rowOrder] = sort(tmpKey, "ascend");
            end
            
            areaMat = areaMat(rowOrder, :);
            rankMat = rankMat(rowOrder, :);
            
            % --- extract hole numbers from column names for x labels ---
            holeNumbers = NaN(1, nHoles);
            for j = 1:nHoles
                tok = regexp(colNames{j}, '(\d+)$', 'tokens', 'once');
                if ~isempty(tok)
                    holeNumbers(j) = str2double(tok{1});
                else
                    holeNumbers(j) = j; % fallback
                end
            end
            
            % --- prepare display matrix depending on mode ---
            switch mode
                case "rank"
                    displayMat = rankMat;
                    % compute max rank for colorbar ticks
                    maxRank = max(displayMat(:), [], 'omitnan');
                    if isempty(maxRank) || isnan(maxRank)
                        maxRank = 1;
                    end
                    
                    % For discrete ranks we map display directly to integers [1..maxRank]
                    clim = [1, maxRank];
                    
                case "areas"
                    % sqrt transform and normalize each column to [0,1]
                    displayMat = NaN(size(areaMat));
                    for j = 1:nHoles
                        col = sqrt(areaMat(:, j));   % sqrt transform
                        m = max(col, [], 'omitnan');
                        if m > 0
                            displayMat(:, j) = col / m;
                        else
                            displayMat(:, j) = 0; % all zeros or all NaN -> show zeros
                        end
                    end
                    clim = [0, 1];
                    
                otherwise
                    error("plotMergedHoleRanking:BadMode", "Unknown mode '%s'. Use 'rank' or 'areas'.", mode);
            end
            
            % --- create tiled layout and two axes side-by-side ---
            t = tiledlayout(1,2, 'TileSpacing','compact', 'Padding','compact');
            
            % create axes and then tweak positioning to give more space to correlation plot
            axHeat = nexttile(t, 1);
            axCorr = nexttile(t, 2);
            
            % adjust positions manually: heatmap narrow, correlation wider
            % positions are [left bottom width height] in normalized figure units
            % adjust these numbers if you want different relative sizes
            axHeat.Position = [0.06 0.12 0.40 0.80];   % narrow, tall
            axCorr.Position = [0.52 0.12 0.42 0.80];   % wider
            
            % --- heatmap (left) ---
            % map NaNs in displayMat to a distinct value if needed (only relevant for rank mode)
            nanMaskPlot = isnan(displayMat);
            if any(nanMaskPlot(:))
                % choose a value below clim(1) so NaNs map to leftmost color
                displayForPlot = displayMat;
                displayForPlot(nanMaskPlot) = clim(1) - 1;
            else
                displayForPlot = displayMat;
            end
            
            axes(axHeat); %#ok<LAXES>
            imagesc(displayForPlot);
            colormap(axHeat, jet);
            
            % colorbar handling
            cbar = colorbar(axHeat);
            if mode == "rank"
                % discrete, integer ticks 1..maxRank, and reversed so 1 is top color visually
                set(axHeat, 'CLim', [clim(1)-1, clim(2)]);  % include NaN-mapped slot on left
                cbar.Ticks = 1:maxRank;
                cbar.TickLabels = string(1:maxRank);
                cbar.Label.String = "Ranking (1 = largest)";
                set(cbar, 'Direction', 'reverse'); % max at bottom visually
            else
                set(axHeat, 'CLim', clim);
                cbar.Label.String = "Normalized sqrt(area)";
            end
            
            % axis ticks and labels for heatmap
            axHeat.XTick = 1:nHoles;
            axHeat.XTickLabel = string(holeNumbers);
            xlabel(axHeat, "k'th hole");
            axHeat.YTick = [];
            ylabel(axHeat, "Experiments");
            title(axHeat, sprintf("Merged hole %s (ordered by k=%d)", mode, holeNumbers(orderCol)));
            
            set(axHeat, 'YDir', 'reverse');
            axis(axHeat, 'tight');
            axis(axHeat, 'equal');
            
            % overlay ranking numbers for rank mode, or area numbers rounded for areas mode
            cmap = colormap(axHeat);
            cmapLen = size(cmap,1);
            validVals = displayMat(~isnan(displayMat));
            if isempty(validVals)
                vmin = 0; vmax = 1;
            else
                vmin = min(validVals(:)); vmax = max(validVals(:));
                if vmin == vmax
                    vmin = vmin - 0.5; vmax = vmax + 0.5;
                end
            end
            
            for i = 1:nExp
                for j = 1:nHoles
                    val = displayMat(i,j);
                    if isnan(val)
                        txt = "-";
                        txtColor = [0.15 0.15 0.15];
                    else
                        if mode == "rank"
                            txt = sprintf("%d", val);
                        else
                            % show normalized area with two decimals
                            txt = sprintf("%.2f", val);
                        end
                        % choose readable color based on colormap luminance
                        if mode == "rank"
                            % map integer rank to cmap index
                            if vmax > vmin
                                vn = (val - vmin) / (vmax - vmin);
                            else
                                vn = 0.5;
                            end
                            idx = min(max(round(vn*(cmapLen-1))+1,1),cmapLen);
                        else
                            % val in [0,1] -> map directly
                            vn = (val - vmin) / (vmax - vmin);
                            idx = min(max(round(vn*(cmapLen-1))+1,1),cmapLen);
                        end
                        rgb = cmap(idx, :);
                        lum = 0.299*rgb(1) + 0.587*rgb(2) + 0.114*rgb(3);
                        txtColor = lum < 0.5;
                        if txtColor
                            txtColor = [1 1 1];
                        else
                            txtColor = [0 0 0];
                        end
                    end
                    
                    text(axHeat, j, i, txt, ...
                        'HorizontalAlignment','center', ...
                        'VerticalAlignment','middle', ...
                        'FontWeight','bold', ...
                        'FontSize',9, ...
                        'Color',txtColor);
                end
            end
            
            % --- correlation plot (right) ---
            axes(axCorr); %#ok<LAXES>
            
            % Spearman r between reference column and all columns (ordering stability)
            target = areaMat(:, orderCol);
            corrData = NaN(1, nHoles);
            for j = 1:nHoles
                other = areaMat(:, j);
                if all(isnan(target)) || all(isnan(other))
                    corrData(j) = NaN;
                else
                    [corrData(j), corrPval] = corr(target, other, 'type', 'Spearman', 'rows', 'complete');
                end
            end
            
            % Log Pearson r for each hole rank
            logger = StatisticsLogger();
            for j = 1:nHoles
                logger.logCorrelation("FigS4_holeRanking_k" + holeNumbers(j), ...
                    "rank_k" + holeNumbers(j), "rank_k" + holeNumbers(orderCol), ...
                    corrData(j), corrPval, nExp, "r", "r", ...
                    "ordering stability vs reference k=" + holeNumbers(orderCol) + "; mode=" + mode);
            end
            
            % sort by actual hole index k for proper left-to-right ordering
            [holeNumbersSorted, sidx] = sort(holeNumbers);
            corrSorted = corrData(sidx);
            
            % line plot: correlation vs actual hole index
            plot(axCorr, holeNumbersSorted, corrSorted, '-o', ...
                'LineWidth', 1.5, 'MarkerSize', 6);
            hold(axCorr, 'on');
            
            % highlight the reference hole (k = holeNumbers(orderCol))
            kRef = holeNumbers(orderCol);
            idxRef = find(holeNumbersSorted == kRef, 1);
            if ~isempty(idxRef)
                plot(axCorr, holeNumbersSorted(idxRef), corrSorted(idxRef), 'o', ...
                    'MarkerSize', 10, ...
                    'MarkerFaceColor', [0.9 0.3 0.2], ...
                    'MarkerEdgeColor', 'k');
            end
            
            % axes labels and title
            xlabel(axCorr, "k'th hole");
            ylabel(axCorr, "Spearman r (areas)");
            title(axCorr, sprintf("Correlation with k=%d", kRef));
            grid(axCorr, 'on');
            
            % % automatic y-range with small padding (better resolution)
            % validCorr = corrSorted(~isnan(corrSorted));
            % if ~isempty(validCorr)
            %     ymin = min(validCorr);
            %     ymax = max(validCorr);
            %     if ymin == ymax
            %         padding = 0.05;
            %     else
            %         padding = 0.08 * (ymax - ymin);
            %     end
            %     ylim(axCorr, [ymin - padding, ymax + padding]);
            % end
            
            % x ticks exactly at the exp k values
            axCorr.XTick = holeNumbersSorted;
            if numel(holeNumbersSorted) > 12
                axCorr.XTickLabelRotation = 45;
            else
                axCorr.XTickLabelRotation = 0;
            end
            
            hold(axCorr, 'off');
            % axes niceties
            xlabel(axCorr, "k'th hole");
            ylabel(axCorr, "Spearman r (areas)");
            title(axCorr, sprintf("Correlation of k=%d with other holes", holeNumbers(orderCol)));
            grid(axCorr, 'on');
            ylim(axCorr, [0.5, 1.05]);
            xlim(axCorr, [0, 16]);
            
            % make x ticks show holeNumbers and rotate if many
            axCorr.XTick = holeNumbers;
            if nHoles > 12
                axCorr.XTickLabelRotation = 45;
            else
                axCorr.XTickLabelRotation = 0;
            end
            
            % final layout tweaks
            drawnow;
        end
    end
end