classdef SimAnalyzer < handle
    properties
        rootFolder;
        afFolder;
        afaFolder;
        T;
    end
    methods
        function obj = SimAnalyzer(rootFolder)
            if nargin > 0
                obj.rootFolder = rootFolder;
            else
                obj.rootFolder = osPath("Assaf\simDifferentConfs7500\", Path.DATA);
            end
            obj.afFolder = obj.rootFolder + "AF\";
            obj.afaFolder = obj.rootFolder + "AFA\";
            obj.collectAFATable();
        end
        function afa = getAFA(obj, d, food)
            afa = obj.T.afa(obj.T.density == d & obj.T.food == food);
        end
        
        function plotBimodalitySmall(obj, food)
            obj.plotAFAFieldOnDensity(food, "bimScoreSmall");
            %        obj.plotAFAFiledOnDensity(food, "pixleBrightnessDeciles(5)");
        end
        function plotBimodalityLarge(obj, food)
            obj.plotAFAFieldOnDensity(food, "bimScoreLarge");
        end
        function plotSpeeds(obj, food)
            obj.plotAFAFieldOnDensity(food, "waveSpeedTotal");
        end
        
        function results = plotMIRFoodSensitivity(obj)
            results = obj.plotFoodSensitivities("largestSquareArea");
        end
        function results = plotLargeHoleFoodSensitivity(obj)
            results = obj.plotFoodSensitivities("largeHoleArea5");
        end
        
        function stats = analyzeDensityTrend(obj,results)
            % analyzeDensityTrend  Test and plot density -> sensitivity trend
            %   stats = analyzeDensityTrend(results)
            %
            % Input:
            %   results - table with at least variables: density, foldChange
            %             foldChange must be numeric (max/min), >0 to be usable.
            %
            % Output:
            %   stats - struct with correlation coefficients, p-values, and linear model
            
            % --- Prepare and validate ---
            assert(istable(results), "Input must be a table named results.");
            assert(any(strcmp(results.Properties.VariableNames,'density')), "results must have 'density' column.");
            assert(any(strcmp(results.Properties.VariableNames,'foldChange')), "results must have 'foldChange' column.");
            
            % select valid rows: foldChange > 0 and not NaN
            valid = ~isnan(results.foldChange) & (results.foldChange > 0) & ~isnan(results.density);
            if sum(valid) < 3
                error("Need at least 3 valid density rows with foldChange>0 to test a trend.");
            end
            
            dens = double(results.density(valid));
            fc   = double(results.foldChange(valid));
            
            % compute metric: log10(foldChange)
            logFC = log10(fc);
            
            % --- Correlations ---
            [rPearson,pPearson]   = corr(dens, logFC, 'Type','Pearson',  'Rows','complete');
            [rSpearman,pSpearman] = corr(dens, logFC, 'Type','Spearman', 'Rows','complete');
            
            % --- Linear regression (logFC ~ density) ---
            tbl = table(dens(:), logFC(:), 'VariableNames', {'density','logFold'});
            mdl = fitlm(tbl, 'logFold ~ density');  % gives slope, intercept, p-values, R^2
            
            % Collect results
            stats.density = dens;
            stats.foldChange = fc;
            stats.logFold = logFC;
            stats.rPearson = rPearson;
            stats.pPearson = pPearson;
            stats.rSpearman = rSpearman;
            stats.pSpearman = pSpearman;
            stats.lm = mdl;
            
            % --- Plot ---
            figure('Name','Density vs log10(foldChange)','NumberTitle','off');
            scatter(dens, logFC, 80, 'filled');
            hold on;
            % fitted line from model
            xfit = linspace(min(dens), max(dens), 200)';
            yfit = predict(mdl, xfit);
            plot(xfit, yfit, 'LineWidth', 1.6);
            
            xlabel("density");
            ylabel("sensitivity: log_{10}(foldChange)");
            title("Trend of log_{10}(foldChange) vs density");
            
            % annotation text with stats
            s = sprintf("Pearson r = %.3f (p = %.3g)\nSpearman rho = %.3f (p = %.3g)\nLinear slope = %.4f (p = %.3g)\nR^2 = %.3f", ...
                rPearson, pPearson, rSpearman, pSpearman, mdl.Coefficients.Estimate(2), mdl.Coefficients.pValue(2), mdl.Rsquared.Ordinary);
            xlims = xlim(); ylims = ylim();
            txtX = xlims(1) + 0.03*diff(xlims);
            txtY = ylims(2) - 0.08*diff(ylims);
            text(txtX, txtY, s, 'VerticalAlignment','top', 'FontSize', 10, 'BackgroundColor','w', 'EdgeColor','k', 'Margin',4);
            
            grid on;
            legend('data','linear fit','Location','best');
            
            % Print short summary to command window
            fprintf("\n--- Density trend summary ---\n");
            fprintf("Pearson r = %.3f, p = %.3g\n", rPearson, pPearson);
            fprintf("Spearman rho = %.3f, p = %.3g\n", rSpearman, pSpearman);
            fprintf("Linear model slope = %.4f (p = %.3g), intercept = %.4f, R2 = %.3f\n\n", ...
                mdl.Coefficients.Estimate(2), mdl.Coefficients.pValue(2), mdl.Coefficients.Estimate(1), mdl.Rsquared.Ordinary);
            
        end
        
    end
    methods(Access = private)
        function collectAFATable(obj)
            files = dir(fullfile(obj.afaFolder, "*.mat"));
            n = numel(files);
            
            foods = NaN(n,1);
            dens  = NaN(n,1);
            afaCell = cell(n,1);
            
            for k = 1:n
                fname = files(k).name;
                dispi(k,1,n,"loading afa", files(k).name);
                % parse food (e.g. "food0.998")
                tok = regexp(fname, "food([0-9]+(?:\.[0-9]+)?)", "tokens", "once");
                if ~isempty(tok)
                    foods(k) = str2double(tok{1});
                end
                % parse density (e.g. "optimalDensity8" or fallback "density8")
                tok2 = regexp(fname, "optimalDensity([0-9]+(?:\.[0-9]+)?)", "tokens", "once");
                if isempty(tok2)
                    tok2 = regexp(fname, "density([0-9]+(?:\.[0-9]+)?)", "tokens", "once");
                end
                if ~isempty(tok2)
                    dens(k) = str2double(tok2{1});
                end
                % load afa only
                s = load(fullfile(obj.afaFolder, fname), "afa");
                if isfield(s, "afa")
                    afaCell{k} = s.afa;
                else
                    afaCell{k} = [];
                    warning("collectAfaTable:MissingAfa", "File %s does not contain variable 'afa'.", fname);
                end
            end
            afa = vertcat(afaCell{:}); % remove the cells
            obj.T = table(foods, dens, afa, 'VariableNames', {'food','density','afa'});
        end
        function plotAFAFieldOnDensity(obj, food, fieldName)
            % plotAFAFiledOnDensity  Scatter field values vs density (pretty plot)
            %   plotAFAFiledOnDensity(obj, food, fieldName)
            %
            % Inputs:
            %   obj        - object with table obj.T containing variables 'food','density','afa'
            %   food       - value used to select rows (same type as obj.T.food)
            %   fieldName  - name of the field to extract from each afa
            
            % select rows for the requested food
            mask = obj.T.food == food;
            densities = double(obj.T.density(mask));
            afas      = obj.T.afa(mask);
            
            if isempty(densities)
                warning("No rows found for food = %s", string(food));
                return
            end
            
            % extract field values (works for object arrays or cell arrays)
            if iscell(afas)
                fieldVals = double(cellfun(@(a) a.(fieldName), afas));
            else
                fieldVals = double(arrayfun(@(a) a.(fieldName), afas));
            end
            
            % create figure and axes
            figure('Name', fieldName + " on optimal densities", 'NumberTitle','off', 'Color','w');
            ax = axes('Box','on'); hold(ax,'on');
            
            % scatter: color by density, filled markers, black edges
            markerSize = 80;
            h = scatter(ax, densities, fieldVals, markerSize, densities, 'filled', ...
                'MarkerEdgeColor','k', 'LineWidth', 0.6, 'MarkerFaceAlpha', 0.85);
            
            % colormap and colorbar
            colormap(ax, parula);
            cb = colorbar(ax);
            cb.Label.String = "Density";
            
            % linear fit + annotation (if more than 1 unique density)
            if numel(densities) > 1 && numel(unique(densities)) > 1 && false % todo better
                p = polyfit(densities, fieldVals, 1);
                xFit = linspace(min(densities), max(densities), 200);
                yFit = polyval(p, xFit);
                plot(ax, xFit, yFit, 'k-', 'LineWidth', 2);
                
                % compute R^2
                yPred = polyval(p, densities);
                SSE = sum((fieldVals - yPred).^2);
                SST = sum((fieldVals - mean(fieldVals)).^2);
                if SST > 0
                    R2 = 1 - SSE / SST;
                else
                    R2 = NaN;
                end
                
                % annotation in upper-left of axes
                ann = sprintf("slope = %.3g\nR^2 = %.3g", p(1), R2);
                text(ax, 0.02, 0.98, ann, 'Units','normalized', 'VerticalAlignment','top', ...
                    'BackgroundColor','w', 'EdgeColor','k', 'Margin', 4, 'FontSize', 10);
            end
            
            % labels, title, grid, ticks
            xlabel(ax, "Density", 'FontWeight','bold', 'FontSize', 12);
            ylabel(ax, fieldName, 'FontWeight','bold', 'FontSize', 12);
            title(ax, fieldName + "  (food = " + string(food) + ")", 'FontWeight','bold', 'FontSize', 13);
            grid(ax, 'on');
            set(ax, 'FontSize', 11, 'LineWidth', 1);
            
            % nice axis padding
            xlim(ax, [min(densities) - 0.5, max(densities) + 0.5]);
            yRange = max(fieldVals) - min(fieldVals);
            if yRange == 0
                ylim(ax, [min(fieldVals) - 1, max(fieldVals) + 1]);
            else
                ylim(ax, [min(fieldVals) - 0.08*yRange, max(fieldVals) + 0.08*yRange]);
            end
            
            % make plot nicely exportable
            set(gcf, 'InvertHardcopy', 'off');
            
        end
        function results = plotFoodSensitivities(obj, fieldName)
            % plotFoodSensitivities  Plot raw and per-density-min-ratio responses across foods
            %   results = obj.plotFoodSensitivities(fieldName)
            %
            % Notes:
            % - Extracted values are converted to double to avoid integer-type errors.
            % - Normalization: vals / min(vals) (minRatio). Fallbacks: 'constant' or 'zscore'.
            
            % Prepare figure
            figure('Name', fieldName + " on food, different densities", 'NumberTitle', 'off');
            t = tiledlayout(2,1, 'Padding','compact','TileSpacing','compact'); %#ok<NASGU>
            
            % densities as double
            densities = double(unique(obj.T.density));
            nD = numel(densities);
            cmap = parula(nD);
            
            % Global food ordering
            allFoods = unique(obj.T.food, 'stable');
            nFoods = numel(allFoods);
            
            % Preallocate results table with correct types
            results = table(densities(:), repmat(string(""), nD, 1), ...
                nan(nD,1), nan(nD,1), nan(nD,1), nan(nD,1), nan(nD,1), nan(nD,1), ...
                'VariableNames', ["density","normalization","variance","slope","R2","foldChange","meanVal","medianVal"]);
            
            % Left: raw
            axRaw = nexttile(1);
            hold(axRaw, 'on');
            title(axRaw, "Raw values");
            xlabel(axRaw, "food");
            ylabel(axRaw, fieldName);
            
            % Right: normalized
            axNorm = nexttile(2);
            hold(axNorm, 'on');
            title(axNorm, "Per-density normalized (min-ratio) and linear trend");
            xlabel(axNorm, "food");
            ylabel(axNorm, "normalized " + fieldName);
            
            % set x ticks/labels
            xticks(axRaw, 1:nFoods); xticklabels(axRaw, string(allFoods));
            xticks(axNorm, 1:nFoods); xticklabels(axNorm, string(allFoods));
            set([axRaw, axNorm], 'XLim', [0.5, nFoods + 0.5], 'XTick', 1:nFoods);
            
            for i = 1:nD
                d = densities(i);
                mask = obj.T.density == d;
                foods = obj.T.food(mask);
                afas = obj.T.afa(mask);
                
                if isempty(afas)
                    continue
                end
                
                % Extract values and convert to double (works for object arrays or cell arrays)
                if iscell(afas)
                    vals = cellfun(@(a) double(a.(fieldName)), afas);
                else
                    vals = arrayfun(@(a) double(a.(fieldName)), afas);
                end
                vals = double(vals(:)); % ensure column vector of doubles
                
                % Map foods to global numeric x positions
                x = double(categorical(foods, allFoods)); % indices 1..nFoods
                
                % Plot raw values
                plot(axRaw, x, vals, "-o", 'DisplayName', "d=" + d, 'Color', cmap(i,:), 'MarkerFaceColor', cmap(i,:));
                
                % Basic orig-scale stats
                results.meanVal(i) = mean(vals, 'omitnan');
                results.medianVal(i) = median(vals, 'omitnan');
                minVal = min(vals);
                maxVal = max(vals);
                
                % Normalization: min-ratio if valid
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
                    % fallback to zscore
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
                
                % Ensure normVals are doubles
                normVals = double(normVals(:));
                
                % Variance on normalized values
                results.variance(i) = var(normVals, 'omitnan');
                
                % Linear fit on normalized values vs food index
                if numel(unique(x)) > 1 && any(~isnan(normVals))
                    p = polyfit(double(x), normVals, 1);
                    results.slope(i) = double(p(1));
                    yfit = polyval(p, double(x));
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
                
                % Plot normalized values and fit
                plot(axNorm, x, normVals, "-o", 'DisplayName', "d=" + d + " (s=" + num2str(results.slope(i),'%.3g') + ", v=" + num2str(results.variance(i),'%.3g') + ")", ...
                    'Color', cmap(i,:), 'MarkerFaceColor', cmap(i,:));
                if ~isnan(results.slope(i))
                    xf = linspace(1, nFoods, 80);
                    yf = polyval(p, xf);
                    plot(axNorm, xf, yf, '-', 'Color', cmap(i,:), 'LineWidth', 1.2);
                end
            end
            
            % polish
            legend(axRaw, 'Location', 'bestoutside');
            legend(axNorm, 'Location', 'bestoutside');
            grid(axRaw, 'on'); grid(axNorm, 'on');
            
            % display & annotate
            disp("Per-density results (normalization relative to each density):");
            disp(results);
            
            txtLines = strings(0,1);
            for i = 1:height(results)
                txtLines(end+1) = "d=" + results.density(i) + ": norm=" + results.normalization(i) + ...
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
    end
 end