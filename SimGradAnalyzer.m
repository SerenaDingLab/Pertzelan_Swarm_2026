classdef SimGradAnalyzer < handle
    % SimGradAnalyzer  Analyze simulation outputs saved as *_afa.mat
    %
    % Filenames must contain simulation parameter name/value pairs:
    %   paramA.1.23.paramB.4...._afa.mat
    %
    % "Simulation parameters" are parsed from filenames and stored as table
    % columns in obj.T. The actual analysis metrics (bimScoreSmall, etc.)
    % are fields inside the saved 'afa' variable and are treated as
    % "analysis metrics" (not parsed from filenames).
    %
    % Public convenience plotting functions remain but under the hood the
    % generalized method plotAnalysisOnParameter(...) should be used.
    
    properties
        rootFolder string
        afFolder   string
        afaFolder  string
        T          table             % table of parsed parameters + filename + afa
        ParsedParamNames string      % original parsed parameter names (in order found)
        ParamNameMap               % containers.Map originalName -> validVarName
    end
    
    methods
        function obj = SimGradAnalyzer(rootFolder)
            if nargin > 0
                obj.rootFolder = string(rootFolder);
            else
                obj.rootFolder = string(fullfile(pwd, "simDifferentConfs7500"));
            end
            obj.afFolder = obj.rootFolder + filesep + "AF" + filesep;
            obj.afaFolder = obj.rootFolder + filesep + "AFA" + filesep;
            obj.collectAFATable();
        end
        
        function afa = getAFA(obj, d, food)
            % legacy helper kept for compatibility: returns afa entries matching
            % optimalDensity==d & food==food
            assert(~isempty(obj.T), "Table is empty. Did collectAFATable run?");
            assert(any(strcmp(obj.T.Properties.VariableNames, "optimalDensity")), "Table lacks 'optimalDensity' column.");
            assert(any(strcmp(obj.T.Properties.VariableNames, "food")), "Table lacks 'food' column.");
            mask = (double(obj.T.optimalDensity) == double(d)) & (double(obj.T.food) == double(food));
            afa = obj.T.afa(mask);
        end
        
        function plotAllMetrics(obj, plotTitle, gradParamName, filterParamName, filterVal)
            if nargin < 4
                filterParamName = [];
                filterVal = [];
            end
            figure;
            hold on;
            subplot(2,2,1);
            obj.plotSpeeds(gradParamName, filterParamName, filterVal);
            title("wave speed");
            subplot(2,2,2);
            obj.plotBimodalitySmall(gradParamName, filterParamName, filterVal);
            title("sharpness");
            subplot(2,2,3);
            obj.plotMeanSkelHoles(gradParamName, filterParamName, filterVal);
            %obj.plotLargeHoles(gradParamName, filterParamName, filterVal);
            title("hole size");
            subplot(2,2,4);
            %obj.plotMIRDiscs(gradParamName, filterParamName, filterVal);
            obj.plotMIRs(gradParamName, filterParamName, filterVal);
            title("bulkiness");
            sgtitle(plotTitle)
            hold off;
        end
        function plotSpeeds(obj, gradParamName, filterParamName, filterVal)
            if nargin < 2 || isempty(gradParamName)
                error("Gradient parameter name (gradParamName) is required.");
            end
            if nargin < 3, filterParamName = []; end
            if nargin < 4, filterVal = []; end
            obj.plotAnalysisOnParameter("waveSpeedTotal", gradParamName, filterParamName, filterVal);
        end
        function plotBimodalitySmall(obj, gradParamName, filterParamName, filterVal)
            % plotBimodalitySmall(obj, gradParamName)                    -> no filter
            % plotBimodalitySmall(obj, gradParamName, filterParamName, filterVal)
            % gradParamName is required (the simulation parameter used as gradient)
            if nargin < 2 || isempty(gradParamName)
                error("Gradient parameter name (gradParamName) is required.");
            end
            if nargin < 3, filterParamName = []; end
            if nargin < 4, filterVal = []; end
            obj.plotAnalysisOnParameter("bimScoreSmall", gradParamName, filterParamName, filterVal);
        end
        function plotLargeHoles(obj, gradParamName, filterParamName, filterVal)
            if nargin < 2 || isempty(gradParamName)
                error("Gradient parameter name (gradParamName) is required.");
            end
            if nargin < 3, filterParamName = []; end
            if nargin < 4, filterVal = []; end
            obj.plotAnalysisOnParameter("largeHoleArea5", gradParamName, filterParamName, filterVal);
        end
        function plotMeanSkelHoles(obj, gradParamName, filterParamName, filterVal)
            if nargin < 2 || isempty(gradParamName)
                error("Gradient parameter name (gradParamName) is required.");
            end
            if nargin < 3, filterParamName = []; end
            if nargin < 4, filterVal = []; end
            obj.plotAnalysisOnParameter("meanSkelHoleArea", gradParamName, filterParamName, filterVal);
        end
        function plotMIRs(obj, gradParamName, filterParamName, filterVal)
            if nargin < 2 || isempty(gradParamName)
                error("Gradient parameter name (gradParamName) is required.");
            end
            if nargin < 3, filterParamName = []; end
            if nargin < 4, filterVal = []; end
            % obj.plotAnalysisOnParameter("largestSquareArea", gradParamName, filterParamName, filterVal);
            obj.plotAnalysisOnParameter("waveMeanLargestSquare", gradParamName, filterParamName, filterVal);
        end
        function plotMIRDiscs(obj, gradParamName, filterParamName, filterVal)
            if nargin < 2 || isempty(gradParamName)
                error("Gradient parameter name (gradParamName) is required.");
            end
            if nargin < 3, filterParamName = []; end
            if nargin < 4, filterVal = []; end
            obj.plotAnalysisOnParameter("largestDiscRadius", gradParamName, filterParamName, filterVal);
        end
        function plotSkelVsRealHole(obj, gradParamName)
            % obj.scatterAcrossGrad(gradParamName, "meanSkelHoleArea", "largeHoleArea5");
            %obj.propsRatioAcrossGrad(gradParamName, "meanSkelHoleArea", "largeHoleArea5");
            obj.propsRatioAcrossGrad(gradParamName, "meanSkelHoleArea", "largeHoleArea5");
        end
        function out = propsRatioAcrossGrad(obj, gradPropName, prop1, prop2)
            % propsRatioAcrossGrad_small(obj, gradPropName, prop1, prop2)
            % Small-sample visualization (n < 10). Middle panel: points, smooth path
            % ordered by gradient (lowest->highest), numeric gradient labels above dots,
            % and arrows indicating direction.
            
            T = obj.T;
            g = T.(gradPropName);
            afaCol = T.afa;
            
            % extract properties (cell or object array)
            if iscell(afaCol)
                a = cellfun(@(x) x.(prop1), afaCol);
                b = cellfun(@(x) x.(prop2), afaCol);
            else
                a = arrayfun(@(x) x.(prop1), afaCol);
                b = arrayfun(@(x) x.(prop2), afaCol);
            end
            
            % filter non-finite entries
            g = g(:); a = a(:); b = b(:);
            valid = isfinite(g) & isfinite(a) & isfinite(b);
            g = g(valid); a = a(valid); b = b(valid);
            
            n = numel(g);
            if n == 0
                error("No valid data points.");
            end
            
            % labels: gradient values formatted (user asked what the numbers mean)
            gradLabels = compose("%.4g", g);  % string labels of raw gradient values
            
            % sort everything by gradient ascending (lowest -> highest)
            [gS, idx] = sort(g, "ascend");
            aS = a(idx);
            bS = b(idx);
            gradLabelsS = gradLabels(idx);
            
            % prepare figure with three panels
            fig = figure;
            %fig.Name = "propsRatioAcrossGrad_small";
            
            % 1) Normalized overlay (no smoothing)
            aN = obj.normalizeSafe(aS);
            bN = obj.normalizeSafe(bS);
            plot(gS, aN, "-o", "Color", [0 0 0], "LineWidth", 1.2, "MarkerSize", 2); hold on;
            plot(gS, bN, "-s", "Color", [0.6 0.6 0.6], "LineWidth", 1.2, "MarkerSize", 2);
            xlabel(gradPropName); ylabel("normalized (range)");
            legend("TCI bulkiness", "large hole area", "Location", "best");
            hold off;
            
            out.n = n;
            if n >= 2
                [out.rho_p1, out.pval_p1] = corr(g, a, "Type", "Spearman");
                [out.rho_p2, out.pval_p2] = corr(g, b, "Type", "Spearman");
            else
                out.rho_p1 = NaN;
                out.rho_p2 = NaN;
                out.pval_p1 = NaN;
                out.pval_p2 = NaN;
            end
            
            % Log to StatisticsLogger
            logger = StatisticsLogger();
            
            % Infer figure reference from gradient parameter
            if contains(gradPropName, "nWorms") && ~contains(gradPropName, "Coords")
                figRef = "Fig4b";
            else
                figRef = "SuppFig_" + gradPropName;
            end
            
            % Log both correlations
            logger.logCorrelation(figRef + "_" + prop1, prop1, gradPropName, ...
                out.rho_p1, out.pval_p1, n, 'mm', '', '');
            
            logger.logCorrelation(figRef + "_" + prop2, prop2, gradPropName, ...
                out.rho_p2, out.pval_p2, n, 'mm^2', '', '');
            
            disp(out);  % Still show in console for immediate feedback
        end
        
        
        %% Sensitivity plotting: generalized from old food-sensitivities
        function results = plotPropertySensitivities(obj, propName, metricName, groupByParam)
            % plotPropertySensitivities
            assert(~isempty(obj.T), "Table is empty.");
            propName = string(propName);
            groupByParam = string(groupByParam);
            if ~isKey(obj.ParamNameMap, char(propName))
                error("Parameter '%s' not found.", propName);
            end
            if ~isKey(obj.ParamNameMap, char(groupByParam))
                error("Grouping parameter '%s' not found.", groupByParam);
            end
            propVar = obj.ParamNameMap(char(propName));
            groupVar = obj.ParamNameMap(char(groupByParam));
            
            % --- convert property column to numeric if possible ---
            rawPropCol = obj.T.(propVar);
            % Attempt numeric conversion for several common types
            if isnumeric(rawPropCol)
                propAllNumeric = double(rawPropCol);
            elseif iscategorical(rawPropCol)
                s = string(rawPropCol);
                propAllNumeric = str2double(s);
            elseif isstring(rawPropCol) || iscellstr(rawPropCol) || iscell(rawPropCol)
                % cell may contain numeric strings
                propAllNumeric = str2double(string(rawPropCol));
            else
                % unknown type: try to make string and str2double
                propAllNumeric = str2double(string(rawPropCol));
            end
            
            % check whether conversion succeeded for at least some values
            isNumericLike = ~all(isnan(propAllNumeric));
            if isNumericLike
                % Use numeric ordering: unique sorted ascending
                allProps = unique(propAllNumeric);       % sorted ascending for numeric
                nX = numel(allProps);
            else
                % Fallback to categorical behavior (non-numeric property)
                allProps = unique(obj.T.(propVar), 'stable');
                nX = numel(allProps);
                % convert to string array for labels
                allProps = string(allProps);
            end
            
            groups = unique(obj.T.(groupVar));
            groups = double(groups(:));
            nG = numel(groups);
            cmap = parula(max(nG,1));
            
            results = table(groups(:), repmat(string(""), nG, 1), nan(nG,1), nan(nG,1), nan(nG,1), nan(nG,1), nan(nG,1), nan(nG,1), ...
                'VariableNames', [groupByParam,"normalization","variance","slope","R2","foldChange","meanVal","medianVal"]);
            
            fig = figure('Name', metricName + " on " + propName + ", grouped by " + groupByParam, 'NumberTitle','off');
            t = tiledlayout(2,1, 'Padding','compact','TileSpacing','compact'); %#ok<NASGU>
            axRaw = nexttile(1); hold(axRaw,'on'); title(axRaw,"Raw values"); xlabel(axRaw, string(propName)); ylabel(axRaw, metricName);
            axNorm = nexttile(2); hold(axNorm,'on'); title(axNorm,"Per-group normalized (min-ratio) and linear trend"); xlabel(axNorm, string(propName)); ylabel(axNorm,"normalized " + metricName);
            
            % configure x ticks depending on numeric or categorical fallback
            if isNumericLike
                % numeric x axis: ticks at the numeric unique values
                xticks(axRaw, allProps);
                xticks(axNorm, allProps);
                xtickformat(axRaw, '%.6g');   % compact numeric formatting
                xtickformat(axNorm, '%.6g');
                % limits: small padding
                if nX > 1
                    dx = max( eps(max(allProps)), (max(allProps)-min(allProps))*0.02 );
                    set([axRaw, axNorm], 'XLim', [min(allProps)-dx, max(allProps)+dx]);
                end
            else
                % categorical fallback: numeric indices 1..nX
                xticks(axRaw, 1:nX); xticklabels(axRaw, string(allProps));
                xticks(axNorm, 1:nX); xticklabels(axNorm, string(allProps));
                set([axRaw, axNorm], 'XLim', [0.5, nX + 0.5], 'XTick', 1:nX);
            end
            
            for i = 1:nG
                g = groups(i);
                mask = double(obj.T.(groupVar)) == double(g);
                propValsRaw = obj.T.(propVar)(mask);
                if isNumericLike
                    propVals = propAllNumeric(mask);
                else
                    propVals = string(propValsRaw);
                    % map categorical to indices for plotting
                    [~, propIdx] = ismember(propVals, allProps);
                end
                
                afas = obj.T.afa(mask);
                if isempty(afas)
                    continue
                end
                if iscell(afas)
                    vals = cellfun(@(a) double(a.(metricName)), afas);
                else
                    vals = arrayfun(@(a) double(a.(metricName)), afas);
                end
                vals = double(vals(:));
                
                % plot raw
                if isNumericLike
                    xplot = propVals;
                    plot(axRaw, xplot, vals, "-o", 'DisplayName', "g=" + g, 'Color', cmap(i,:), 'MarkerFaceColor', cmap(i,:));
                else
                    xplot = propIdx;
                    plot(axRaw, xplot, vals, "-o", 'DisplayName', "g=" + g, 'Color', cmap(i,:), 'MarkerFaceColor', cmap(i,:));
                end
                
                results.meanVal(i) = mean(vals, 'omitnan');
                results.medianVal(i) = median(vals, 'omitnan');
                minVal = min(vals); maxVal = max(vals);
                
                if numel(vals) > 0 && minVal > 0 && maxVal > minVal
                    normMethod = "minRatio";
                    normVals = vals ./ double(minVal);
                    results.normalization(i) = normMethod;
                    results.foldChange(i) = double(maxVal) / double(minVal);
                elseif all(vals == vals(1))
                    normMethod = "constant";
                    normVals = zeros(size(vals));
                    results.normalization(i) = normMethod;
                    results.foldChange(i) = 1;
                else
                    normMethod = "zscore";
                    if numel(vals) > 1 && std(vals) > 0
                        normVals = (vals - mean(vals)) ./ std(vals);
                    else
                        normVals = zeros(size(vals));
                    end
                    results.normalization(i) = normMethod;
                    if minVal > 0
                        results.foldChange(i) = double(maxVal) / double(minVal);
                    else
                        results.foldChange(i) = NaN;
                    end
                end
                
                normVals = double(normVals(:));
                results.variance(i) = var(normVals, 'omitnan');
                
                % linear fit: use numeric x if available; otherwise fit on indices
                if isNumericLike
                    if numel(unique(xplot)) > 1 && any(~isnan(normVals))
                        p = polyfit(double(xplot), normVals, 1); % slope per unit of prop
                        results.slope(i) = double(p(1));
                        yfit = polyval(p, double(xplot));
                        SSE = sum((normVals - yfit).^2);
                        SST = sum((normVals - mean(normVals)).^2);
                        if SST > 0
                            results.R2(i) = 1 - SSE/SST;
                        else
                            results.R2(i) = NaN;
                        end
                    else
                        results.slope(i) = NaN;
                        results.R2(i) = NaN;
                    end
                    plot(axNorm, xplot, normVals, "-o", 'DisplayName', "g=" + g + " (s=" + num2str(results.slope(i),'%.3g') + ", v=" + num2str(results.variance(i),'%.3g') + ")", ...
                        'Color', cmap(i,:), 'MarkerFaceColor', cmap(i,:));
                    if ~isnan(results.slope(i))
                        xf = linspace(min(allProps), max(allProps), 80);
                        yf = polyval(p, xf);
                        plot(axNorm, xf, yf, '-', 'Color', cmap(i,:), 'LineWidth', 1.2);
                    end
                else
                    % categorical fallback: operate on indices 1..nX (like original)
                    xidx = xplot;
                    if numel(unique(xidx)) > 1 && any(~isnan(normVals))
                        p = polyfit(double(xidx), normVals, 1);
                        results.slope(i) = double(p(1));
                        yfit = polyval(p, double(xidx));
                        SSE = sum((normVals - yfit).^2);
                        SST = sum((normVals - mean(normVals)).^2);
                        if SST > 0
                            results.R2(i) = 1 - SSE/SST;
                        else
                            results.R2(i) = NaN;
                        end
                    else
                        results.slope(i) = NaN;
                        results.R2(i) = NaN;
                    end
                    plot(axNorm, xidx, normVals, "-o", 'DisplayName', "g=" + g + " (s=" + num2str(results.slope(i),'%.3g') + ", v=" + num2str(results.variance(i),'%.3g') + ")", ...
                        'Color', cmap(i,:), 'MarkerFaceColor', cmap(i,:));
                    if ~isnan(results.slope(i))
                        xf = linspace(1, nX, 80);
                        yf = polyval(p, xf);
                        plot(axNorm, xf, yf, '-', 'Color', cmap(i,:), 'LineWidth', 1.2);
                    end
                end
            end
            
            legend(axRaw, 'Location', 'bestoutside');
            legend(axNorm, 'Location', 'bestoutside');
            grid(axRaw,'on'); grid(axNorm,'on');
            disp("Per-group results (normalization relative to each group):");
            disp(results);
            
            % annotate text
            txtLines = strings(0,1);
            for i = 1:height(results)
                txtLines(end+1) = "g=" + results.(groupByParam)(i) + ": norm=" + results.normalization(i) + ...
                    ", var=" + num2str(results.variance(i),'%.3g') + ...
                    ", slope=" + num2str(results.slope(i),'%.3g') + ...
                    ", R^2=" + num2str(results.R2(i),'%.3g') + ...
                    ", fold=" + num2str(results.foldChange(i),'%.3g');
            end
            if ~isempty(txtLines)
                annotation('textbox', [0.52, 0.55, 0.45, 0.4], 'String', join(txtLines,newline), ...
                    'FitBoxToText','on', 'Interpreter','none', 'FontSize',9);
            end
        end
        % unchanged analysis helper (expects results table with 'density' & 'foldChange')
        function stats = analyzeDensityTrend(obj,results)
            assert(istable(results), "Input must be a table named results.");
            assert(any(strcmp(results.Properties.VariableNames,'optimalDensity')), "results must have 'density' column.");
            assert(any(strcmp(results.Properties.VariableNames,'foldChange')), "results must have 'foldChange' column.");
            
            valid = ~isnan(results.foldChange) & (results.foldChange > 0) & ~isnan(results.optimalDensity);
            if sum(valid) < 3
                error("Need at least 3 valid density rows with foldChange>0 to test a trend.");
            end
            
            densRaw = results.optimalDensity(valid);
            % convert to numeric if needed
            if isnumeric(densRaw)
                dens = double(densRaw);
            else
                dens = str2double(string(densRaw));
            end
            
            fc   = double(results.foldChange(valid));
            logFC = log10(fc);
            
            [rPearson,pPearson]   = corr(dens, logFC, 'Type','Pearson',  'Rows','complete');
            [rSpearman,pSpearman] = corr(dens, logFC, 'Type','Spearman', 'Rows','complete');
            tbl = table(dens(:), logFC(:), 'VariableNames', {'density','logFold'});
            mdl = fitlm(tbl, 'logFold ~ density');
            stats.density = dens;
            stats.foldChange = fc;
            stats.logFold = logFC;
            stats.rPearson = rPearson;
            stats.pPearson = pPearson;
            stats.rSpearman = rSpearman;
            stats.pSpearman = pSpearman;
            stats.lm = mdl;
            
            figure('Name','Density vs log10(foldChange)','NumberTitle','off');
            scatter(dens, logFC, 80, 'filled');
            hold on;
            xfit = linspace(min(dens), max(dens), 200)';
            yfit = predict(mdl, xfit);
            plot(xfit, yfit, 'LineWidth', 1.6);
            xlabel("density");
            ylabel("sensitivity: log_{10}(foldChange)");
            title("Trend of log_{10}(foldChange) vs density");
            s = sprintf("Pearson r = %.3f (p = %.3g)\nSpearman rho = %.3f (p = %.3g)\nLinear slope = %.4f (p = %.3g)\nR^2 = %.3f", ...
                rPearson, pPearson, rSpearman, pSpearman, mdl.Coefficients.Estimate(2), mdl.Coefficients.pValue(2), mdl.Rsquared.Ordinary);
            xlims = xlim(); ylims = ylim();
            txtX = xlims(1) + 0.03*diff(xlims);
            txtY = ylims(2) - 0.08*diff(ylims);
            text(txtX, txtY, s, 'VerticalAlignment','top', 'FontSize', 10, 'BackgroundColor','w', 'EdgeColor','k', 'Margin',4);
            grid on;
            legend('data','linear fit','Location','best');
            fprintf("\n--- Density trend summary ---\n");
            fprintf("Pearson r = %.3f, p = %.3g\n", rPearson, pPearson);
            fprintf("Spearman rho = %.3f, p = %.3g\n", rSpearman, pSpearman);
            fprintf("Linear model slope = %.4f (p = %.3g), intercept = %.4f, R2 = %.3f\n\n", ...
                mdl.Coefficients.Estimate(2), mdl.Coefficients.pValue(2), mdl.Coefficients.Estimate(1), mdl.Rsquared.Ordinary);
        end
    end
    
    methods (Access = private)
        function collectAFATable(obj)
            % Parse filenames and assemble the table obj.T (parameters extracted)
            obj.ParsedParamNames = string.empty;
            obj.ParamNameMap = containers.Map("KeyType","char","ValueType","char");
            
            if ~isfolder(obj.afaFolder)
                warning("AFA folder '%s' does not exist. obj.T will be empty.", obj.afaFolder);
                obj.T = table();
                return
            end
            files = dir(fullfile(obj.afaFolder, "*_afa.mat"));
            n = numel(files);
            if n == 0
                obj.T = table();
                return
            end
            
            perFileParams = cell(n,1);
            afaCell = cell(n,1);
            fileNames = string(nan(n,1));
            allNames = string.empty;
            
            % token: paramName . value  (value is anything but dot)
            tokenPattern = "([A-Za-z_][A-Za-z0-9_]*)\.(-?[0-9]+(?:\.[0-9]+)?|[^.]+)";
            
            for k = 1:n
                fname = files(k).name;
                fileNames(k) = string(fname);
                base = regexprep(fname, "_afa\.mat$", ""); % remove suffix
                toks = regexp(base, tokenPattern, "tokens");
                row = struct();
                for t = 1:numel(toks)
                    pair = toks{t};
                    if numel(pair) < 2, continue; end
                    name = string(pair{1});
                    valStr = pair{2};
                    % attempt numeric conversion; if fail keep string
                    numVal = str2double(valStr);
                    if ~isnan(numVal)
                        val = numVal;
                    else
                        val = valStr;
                    end
                    if ~any(allNames == name)
                        allNames(end+1) = name; %#ok<AGROW>
                    end
                    row.(char(name)) = val;
                end
                perFileParams{k} = row;
                s = load(fullfile(obj.afaFolder, fname), "afa");
                if isfield(s, "afa")
                    afaCell{k} = s.afa;
                else
                    afaCell{k} = [];
                    warning("collectAFATable:MissingAfa", "File %s does not contain variable 'afa'.", fname);
                end
            end
            
            allNames = unique(allNames, 'stable');
            validNames = string(matlab.lang.makeValidName(allNames));
            for i = 1:numel(allNames)
                obj.ParsedParamNames(end+1) = allNames(i);
                obj.ParamNameMap(char(allNames(i))) = char(validNames(i));
            end
            
            % Build arrays for parameters
            dataStruct = struct();
            for i = 1:numel(validNames)
                dataStruct.(char(validNames(i))) = nan(n,1);
            end
            
            for k = 1:n
                row = perFileParams{k};
                for i = 1:numel(allNames)
                    orig = char(allNames(i));
                    vname = char(validNames(i));
                    if isfield(row, orig)
                        % if numeric value, keep numeric, else attempt to convert to numeric
                        val = row.(orig);
                        if isnumeric(val)
                            dataStruct.(vname)(k) = double(val);
                        else
                            % non-numeric -> store NaN and keep raw string in filename column
                            dataStruct.(vname)(k) = NaN;
                        end
                    else
                        dataStruct.(vname)(k) = NaN;
                    end
                end
            end
            
            tbl = struct2table(dataStruct);
            tbl.filename = fileNames;
            tbl.afa = afaCell;
            propVars = tbl.Properties.VariableNames;
            propVars(ismember(propVars, {'filename','afa'})) = [];
            tbl = tbl(:, [propVars, {'filename','afa'}]);
            obj.T = tbl;
        end
        %% Generalized API: rows mask by parameter(s)
        function mask = getRowsMask(obj, paramName, paramValue, varargin)
            % mask = getRowsMask(obj, paramName, paramValue)
            % Optional extra filters: name,value pairs.
            assert(~isempty(obj.T), "Table is empty.");
            paramName = string(paramName);
            if ~isKey(obj.ParamNameMap, char(paramName))
                error("Parameter '%s' not found in parsed filenames.", paramName);
            end
            varName = obj.ParamNameMap(char(paramName));
            col = obj.T.(varName);
            if isnumeric(col)
                mask = double(col) == double(paramValue);
            else
                mask = string(col) == string(paramValue);
            end
            % optional additional filters
            if ~isempty(varargin)
                if mod(numel(varargin),2) ~= 0
                    error("Optional filters must be provided as name,value pairs.");
                end
                for i=1:2:numel(varargin)
                    pn = string(varargin{i});
                    pv = varargin{i+1};
                    if ~isKey(obj.ParamNameMap, char(pn))
                        error("Filter parameter '%s' not found.", pn);
                    end
                    vn = obj.ParamNameMap(char(pn));
                    c = obj.T.(vn);
                    if isnumeric(c)
                        mask = mask & (double(c) == double(pv));
                    else
                        mask = mask & (string(c) == string(pv));
                    end
                end
            end
        end
        
        %% Generalized plotting: analysis metric vs simulation parameter gradient
        function plotAnalysisOnParameter(obj, analysisMetricName, gradParamName, filterParamName, filterVal)
            % plotAnalysisOnParameter(metric, gradParamName, filterParamName, filterVal)
            %
            % - analysisMetricName: name of field inside afa (e.g. 'bimScoreSmall')
            % - gradParamName: simulation parameter to use as x-axis (required)
            % - filterParamName/filterVal (optional): additional filter by any parsed parameter
            %
            if nargin < 3 || isempty(gradParamName)
                error("Gradient parameter name (gradParamName) is required.");
            end
            if nargin < 4, filterParamName = []; end
            if nargin < 5, filterVal = []; end
            assert(~isempty(obj.T), "Table is empty.");
            gradParamName = string(gradParamName);
            if ~isKey(obj.ParamNameMap, char(gradParamName))
                error("Gradient parameter '%s' not found among parsed parameters.", gradParamName);
            end
            gradVar = obj.ParamNameMap(char(gradParamName));
            
            % find unique grad values and compute mean metric per grad value (respecting filter)
            gradValsUnique = unique(obj.T.(gradVar));
            gradValsUnique = double(gradValsUnique(:));
            meanMetricPerGrad = nan(numel(gradValsUnique),1);
            anyData = false;
            for i = 1:numel(gradValsUnique)
                g = gradValsUnique(i);
                if isempty(filterParamName)
                    mask = obj.getRowsMask(gradParamName, g);
                else
                    if ~isKey(obj.ParamNameMap, char(filterParamName))
                        error("Filter parameter '%s' not found among parsed parameters.", string(filterParamName));
                    end
                    mask = obj.getRowsMask(gradParamName, g, filterParamName, filterVal);
                end
                if ~any(mask)
                    meanMetricPerGrad(i) = NaN;
                    continue
                end
                afas = obj.T.afa(mask);
                % extract metric values
                if iscell(afas)
                    try
                        vals = double(cellfun(@(a) a.(analysisMetricName), afas));
                    catch ME
                        error("Error extracting metric '%s' from afa entries: %s", analysisMetricName, ME.message);
                    end
                else
                    try
                        vals = double(arrayfun(@(a) a.(analysisMetricName), afas));
                    catch ME
                        error("Error extracting metric '%s' from afa entries: %s", analysisMetricName, ME.message);
                    end
                end
                meanMetricPerGrad(i) = mean(vals, 'omitnan');
                anyData = true;
            end
            
            if ~anyData
                if isempty(filterParamName)
                    warning("No data found to plot metric '%s' vs parameter '%s'.", analysisMetricName, gradParamName);
                else
                    warning("No data found to plot metric '%s' vs parameter '%s' with filter %s=%s.", ...
                        analysisMetricName, gradParamName, string(filterParamName), string(filterVal));
                end
                return
            end
            
            % Plot
            %figure('Name', analysisMetricName + " vs " + gradParamName, 'NumberTitle','off', 'Color','w');
            %ax = axes('Box','on'); hold(ax,'on');
            ax = gca; hold(ax,"on");
            scatter(ax, gradValsUnique, meanMetricPerGrad, 100, gradValsUnique, 'filled', 'MarkerEdgeColor','k');
            colormap(ax, parula);
            %cb = colorbar(ax); cb.Label.String = gradParamName;
            %xlabel(ax, gradParamName, 'FontWeight','bold');
            %ylabel(ax, analysisMetricName, 'FontWeight','bold');
            if isempty(filterParamName)
                title(ax, analysisMetricName, 'FontWeight','bold');
            else
                title(ax, analysisMetricName + " (" + string(filterParamName) + "=" + string(filterVal) + ")", 'FontWeight','bold');
            end
            grid(ax,'on');
            set(gcf,'InvertHardcopy','off');
        end
        function h = scatterAcrossGrad(obj, gradPropName, prop1, prop2)
            % scatterAcrossGrad(obj, gradPropName, prop1, prop2)
            %   Scatter prop1 vs prop2 for each obj.T.afa entry, colored by
            %   the values in obj.T.(gradPropName). Minimal checks, concise.
            
            T = obj.T;
            grad = T.(gradPropName);          % column of gradient values
            afaCol = T.afa;                   % column containing your afa objects
            
            % extract property values from afa objects (support cell or object array)
            if iscell(afaCol)
                p1 = cellfun(@(a) a.(prop1), afaCol);
                p2 = cellfun(@(a) a.(prop2), afaCol);
            else
                p1 = arrayfun(@(a) a.(prop1), afaCol);
                p2 = arrayfun(@(a) a.(prop2), afaCol);
            end
            
            % normalize shapes and remove non-finite entries
            grad = grad(:);
            p1 = p1(:);
            p2 = p2(:);
            valid = isfinite(grad) & isfinite(p1) & isfinite(p2);
            grad = grad(valid);
            p1 = p1(valid);
            p2 = p2(valid);
            
            % sort by gradient and scatter
            [sortedGrad, idx] = sort(grad);
            x = p1(idx);
            y = p2(idx);
            
            figure;
            h = scatter(x, y, 36, sortedGrad, "filled");  % 36 = marker size
            colormap(parula);
            cb = colorbar;
            cb.Label.String = gradPropName;
            xlabel(prop1);
            ylabel(prop2);
            title("Scatter of " + prop1 + " vs " + prop2 + " colored by " + gradPropName);
        end
        
        % --- object helper method: normalizeSafe(~, x) ---
        function y = normalizeSafe(~, x)
            % normalizeSafe(~, x) -> normalize x to [0,1] robustly
            x = x(:);
            if all(isnan(x))
                y = x;
                return
            end
            xmin = min(x);
            xmax = max(x);
            if xmax == xmin
                y = zeros(size(x)); % constant series -> flat zero
            else
                y = (x - xmin) / (xmax - xmin);
            end
        end
        
    end
end
