classdef StrainDataset < handle
    properties
        folderPath;  % Root folder path to scan recursively
        name;
        dataTableVideos;   % Table holding means and standard deviations for each afa object
        pathsNames;
        pathsExps; % per experiment
        dataTableExp;
        expLookup; % which videos belongs to which experiemtns
        
        waves;
        % wavesClean;
        cleanWaveWindow = [60 240]; % todo maybe allFrames only in this range?
    end
    properties (Dependent)
        label string   % published strain label; name stays the CSV key
    end
    methods
        function obj = StrainDataset(folderPath, name)
            obj.name = name;
            obj.folderPath = folderPath;
            obj.createVideoData();
            obj.createExperimentsData();
        end
        
        
        %% plots
        function plotHoleRanking(obj)
            % plotHoleRanking  Display ranking matrix for largeSkelHoleArea# columns
            %
            % Usage: obj.plotHoleRanking()
            %
            % Shows the ranking matrix using imagesc + jet colormap. Each cell prints
            % the rank number; NaNs appear as '-' and are shown in neutral grey.
            
            [rankMat, colNames] = obj.generateHoleRankingMatrix();
            rowScore = sum(rankMat, 2, "omitnan");   % sum across holes per experiment
            [~, rowOrder] = sort(rowScore, "ascend");
            rankMat = rankMat(rowOrder, :);
            if isempty(rankMat)
                warning("plotHoleRanking:Empty", "Ranking matrix is empty. Nothing to plot.");
                return;
            end
            
            [nExp, nHoles] = size(rankMat);
            
            fig = figure('Name', "Hole ranking", 'NumberTitle', 'off');
            ax = axes(fig);
            
            % prepare values for colormap scaling
            nanMask = isnan(rankMat);
            validVals = rankMat(~nanMask);
            
            if isempty(validVals)
                minVal = 0; maxVal = 1;
            else
                minVal = min(validVals(:));
                maxVal = max(validVals(:));
                if minVal == maxVal
                    minVal = minVal - 0.5;
                    maxVal = maxVal + 0.5;
                end
            end
            
            % map NaNs to a distinct value below minVal so we can color them separately
            displayMat = rankMat;
            displayMat(nanMask) = minVal - 1;
            
            imagesc(ax, displayMat);
            cmap = parula(256);
            colormap(ax, cmap);
            cbar = colorbar(ax);
            cbar.Label.String = "Ranking (1 = largest)";
            
            % set limits so the NaN-mapped value occupies the leftmost color
            set(ax, 'CLim', [minVal - 1, maxVal]);
            
            % ticks and labels
            ax.XTick = 1:nHoles;
            ax.YTick = 1:nExp;
            
            % use provided column names if available
            try
                if ~isempty(colNames)
                    ax.XTickLabel = colNames;
                else
                    ax.XTickLabel = 1:nHoles;
                end
            catch
                ax.XTickLabel = 1:nHoles;
            end
            ax.YTickLabel = 1:nExp;
            
            xlabel(ax, "Hole column");
            ylabel(ax, "Experiment (row)");
            title(ax, "Hole ranking (1 = largest)");
            
            % overlay text labels. Determine readable text color from cell color luminance.
            cmapLen = size(cmap, 1);
            for i = 1:nExp
                for j = 1:nHoles
                    val = rankMat(i,j);
                    if isnan(val)
                        txt = "-";
                        txtColor = [0.15 0.15 0.15]; % dark grey for NaN
                    else
                        txt = sprintf("%d", val);
                        % normalize val into [0,1] across [minVal, maxVal]
                        if maxVal > minVal
                            vn = (val - minVal) / (maxVal - minVal);
                        else
                            vn = 0.5;
                        end
                        idx = min(max(round( vn*(cmapLen-1) ) + 1, 1), cmapLen);
                        cellRGB = cmap(idx, :);
                        % luminance (perceived brightness)
                        lum = 0.299*cellRGB(1) + 0.587*cellRGB(2) + 0.114*cellRGB(3);
                        if lum < 0.5
                            txtColor = [1 1 1]; % use white on dark cells
                        else
                            txtColor = [0 0 0]; % black on bright cells
                        end
                    end
                    
                    text(ax, j, i, txt, ...
                        'HorizontalAlignment', 'center', ...
                        'VerticalAlignment', 'middle', ...
                        'FontWeight', 'bold', ...
                        'Color', txtColor, ...
                        'FontSize', 10);
                end
            end
            
            % show experiment 1 at top for natural reading order
            set(ax, 'YDir', 'reverse');
            
            axis(ax, 'tight');
            axis(ax, 'equal');
        end
        function plotAllMetrics(obj, other, mode)
            if nargin < 3
                mode = "boxPlot";
            end
            switch mode
                case "boxPlot"
                    fh = @(metric) obj.boxplot(other, metric);
                otherwise
                    fh = @(metric) obj.violinPlot(other, metric);
            end
            
            fig = figure;
            t = tiledlayout(fig, 2, 2, "Padding","compact", "TileSpacing","compact");
            
            
            %metrics = ["waveSpeedManual","bimScoreSmall","largeHoleArea5","waveMeanSquares"];
            %metrics = ["waveSpeedManual","bimScoreSmall","largeSkelHoleArea5","waveMeanSquares"];
            % exp difference but not sim: "largestSquareArea", "MIR",
            % exp and sim: "waveMeanMIRs", "waveMeanSquares"
            %metrics = ["waveSpeedManual","bimScoreSmall","meanSkelHoleArea","waveMeanSquares"];
            metrics = ["waveSpeedManual","waveMeanWaveBimScores","largeHoleArea5","waveMeanMIRs"];
            
            % if isnan(obj.dataTableExp.waveSpeedManual)
            %     metrics(1) = "waveSpeedTotal"; % fallback if there is no manual (reliable for simulated data)
            % end
            labels  = ["(i)","(ii)","(iii)","(iv)"];
            
            for i = 1:4
                ax = nexttile(t, i);
                fh(metrics(i));
                text(ax, 0.02, 0.98, labels(i), ...
                    "Units","normalized", ...
                    "FontWeight","bold", ...
                    "FontSize",12, ...
                    "HorizontalAlignment","left", ...
                    "VerticalAlignment","top");
            end
            
            %title(t, mode + " of metrics");
        end
        
        function boxplot(obj, other, fieldName)
            N2Fld = obj.dataTableExp.(fieldName);
            DA609Fld = other.dataTableExp.(fieldName);
            
            % figure;
            hold on;
            x1 = ones(size(N2Fld));
            x2 = 2*ones(size(DA609Fld));
            boxchart(x1, N2Fld, 'BoxWidth',0.5, 'MarkerStyle','none');
            boxchart(x2, DA609Fld, 'BoxWidth',0.5, 'MarkerStyle','none');
            set(gca, 'XTick',[1 2], 'XTickLabel',{obj.label, other.label});
            ylabel("Mean "+ fieldName);
            %title(sprintf("Boxchart of Mean %s Between Hours 2–4", obj.name));
            hold off;
            
            % Display mean and standard deviation
            disp(fieldName+ " " + obj.name + ...
                ", Mean: " + num2str(mean(N2Fld,'omitnan')) + ...
                ", Std: " + num2str(std(N2Fld,'omitnan')));
            
            disp(fieldName+ " " + other.name + ...
                ", Mean: " + num2str(mean(DA609Fld,'omitnan')) + ...
                ", Std: " + num2str(std(DA609Fld,'omitnan')));
        end
        
        function violinPlot(obj, other, fieldName)
            % violinPlot  Two-group violin comparison using shared helpers.
            %
            % Draws violins for obj (pos 1) and other (pos 2), overlays
            % jittered scatter + mean markers, adds a significance bracket,
            % attaches per-point click callbacks, and prints summary to console.
            
            % --- extract & clean -----------------------------------------
            A = obj.dataTableExp.(fieldName);   A = A(~isnan(A));
            B = other.dataTableExp.(fieldName); B = B(~isnan(B));
            
            if isempty(A) && isempty(B)
                warning("Both data sets are empty for field: %s", fieldName);
                return;
            end
            
            colors = [0.2 0.6 0.8;    % obj
                0.8 0.4 0.4];   % other
            
            hold on;
            ax = gca;
            
            % --- draw each group via shared helper ------------------------
            hA = drawViolinGroup(ax, 1, A, colors(1,:));
            hB = drawViolinGroup(ax, 2, B, colors(2,:));
            
            % --- significance bracket via shared helper ------------------
            drawSigBracket(ax, 1, 2, A, B);
            
            % --- labels --------------------------------------------------
            set(ax, 'XTick', [1 2], 'XTickLabel', {obj.label, other.label});
            ylabel("Mean " + fieldName);
            
            hold off;
            
            % --- console summary -----------------------------------------
            disp(fieldName + ":");
            disp(fieldName + " " + obj.name   + ", Mean: " + string(mean(A,'omitnan')) + ", Std: " + string(std(A,'omitnan')));
            disp(fieldName + " " + other.name + ", Mean: " + string(mean(B,'omitnan')) + ", Std: " + string(std(B,'omitnan')));
            disp("p-val (perm): " + string(permTest(A, B)));
            
            % --- per-point click callback --------------------------------
            function onPointClicked(src, ~)
                if ~isgraphics(src), return; end
                ax_ = ancestor(src, 'axes');
                if isempty(ax_) || ~isgraphics(ax_), return; end
                
                cp      = get(ax_, 'CurrentPoint');
                clickXY = cp(1, 1:2);
                
                xd = double(get(src, 'XData'));
                yd = double(get(src, 'YData'));
                if isempty(xd) || isempty(yd), return; end
                
                d2  = (xd - clickXY(1)).^2 + (yd - clickXY(2)).^2;
                [~, idx] = min(d2);
                
                evtStruct.Target   = src;
                evtStruct.Position = [xd(idx), yd(idx)];
                obj.scatterDatatipExp(evtStruct, hA, obj, hB, other);
            end
            
            try
                if ~isempty(hA) && isgraphics(hA)
                    hA.ButtonDownFcn = @onPointClicked;
                end
                if ~isempty(hB) && isgraphics(hB)
                    hB.ButtonDownFcn = @onPointClicked;
                end
            catch, end
        end
        
        function plotExperimentScatter(obj, other, xField, yField, scName)
            x1 = double(obj.dataTableExp.(xField));    y1 = double(obj.dataTableExp.(yField));
            x2 = double(other.dataTableExp.(xField));  y2 = double(other.dataTableExp.(yField));
            valid1 = isfinite(x1) & isfinite(y1);
            valid2 = isfinite(x2) & isfinite(y2);
            x1 = x1(valid1); y1 = y1(valid1);
            x2 = x2(valid2); y2 = y2(valid2);
            
            figure; hold on;
            co = get(gca, 'ColorOrder');
            % scatter(x1, y1, 50, co(1,:), "filled", "DisplayName", obj.italicGene(obj.label));
            % scatter(x2, y2, 50, co(2,:), "filled", "DisplayName", obj.italicGene(other.label));
            % display only: npr-1 mean as origin and npr-1 s.d. as unit; the statistics below use the raw values
            mx = mean(x2);  sx = std(x2);
            my = mean(y2);  sy = std(y2);
            scatter((x1 - mx)/sx, (y1 - my)/sy, 50, co(1,:), "filled", "DisplayName", obj.italicGene(obj.label));
            scatter((x2 - mx)/sx, (y2 - my)/sy, 50, co(2,:), "filled", "DisplayName", obj.italicGene(other.label));
            
            [px, sdRx] = obj.permSDRatio(x1, x2);
            [py, sdRy] = obj.permSDRatio(y1, y2);
            [rho1, p_rho1] = corr(x1, y1, 'Type', 'Spearman', 'Rows', 'pairwise');
            [rho2, p_rho2] = corr(x2, y2, 'Type', 'Spearman', 'Rows', 'pairwise');
            
            xlabel(obj.axisLabel(xField), "Interpreter", "tex");
            ylabel(obj.axisLabel(yField), "Interpreter", "tex");
            legend("Location", "best", "Interpreter", "tex");
            % title(sprintf('SD ratio x: %.1f× (p=%.3f)  y: %.1f× (p=%.3f)', sdRx, px, sdRy, py), ...
            %     'Interpreter', 'none');
            
            logger = StatisticsLogger();
            logger.logDescriptive("Fig5a_scatter_" + scName + "_" + xField, "SD_ratio_" + obj.label + "_vs_" + other.label, ...
                xField + " SD ratio (permutation)", sdRx, NaN, xField, ...
                sprintf("n1=%d n2=%d", numel(x1), numel(x2)), px);
            logger.logCorrelation("Fig5a_scatter_" + scName + "_" + xField + "_within_" + obj.label, xField, yField, ...
                rho1, p_rho1, numel(x1), "", "", obj.label + " within-strain scatter Spearman");
            logger.logCorrelation("Fig5a_scatter_" + scName + "_" + xField + "_within_" + other.label, xField, yField, ...
                rho2, p_rho2, numel(x2), "", "", other.label + " within-strain scatter Spearman");
            logger.logDescriptive("Fig5a_scatter_" + scName + "_" + yField, ...
                "SD_ratio_" + obj.label + "_vs_" + other.label, ...
                yField + " SD ratio (permutation)", sdRy, NaN, yField, ...
                sprintf("n1=%d n2=%d", numel(y1), numel(y2)), py);
            hold off;
        end
        
        function plotConfEllipse(obj, x, y, color)
            mu = [mean(x), mean(y)];
            C  = cov(x, y);
            [V, D] = eig(C);
            % 95% CI chi2(2) threshold
            t = sqrt(5.991);
            theta = linspace(0, 2*pi, 200);
            ellipse = t * V * sqrt(D) * [cos(theta); sin(theta)];
            plot(mu(1) + ellipse(1,:), mu(2) + ellipse(2,:), '-', 'Color', color, 'LineWidth', 1.5, ...
                'HandleVisibility', 'off');
        end
        
        function [p, sdRatio] = permSDRatio(obj , a, b, nPerm)
            if nargin < 4, nPerm = 100000; end
            a = a(isfinite(a)); b = b(isfinite(b));
            sdRatio = std(a) / std(b);
            observed = log(sdRatio);  % log ratio: positive = a more variable
            pool = [a(:); b(:)];
            nA = numel(a);
            nullDist = zeros(nPerm, 1);
            for i = 1:nPerm
                perm = pool(randperm(numel(pool)));
                nullDist(i) = log(std(perm(1:nA)) / std(perm(nA+1:end)));
            end
            p = (sum(abs(nullDist) >= abs(observed)) + 1) / (nPerm + 1);  % add-1, as in permTest
        end
        function plotExperimentScatter_old(obj, other, xField, yField, analyzeExceptionalTrend)
            % plotExperimentScatter  Y-only exceptional rule; simplified behavior.
            %
            % USAGE
            %   plotExperimentScatter(obj, other, 'x', 'y')
            %   plotExperimentScatter(obj, other, 'x', 'y', true)
            %
            % BEHAVIOR
            % - Exceptional is defined using the Y axis only (relative to group-2).
            % - If analyzeExceptionalTrend == true (default) the function:
            %     * splits group-1 into in-range vs exceptional (Y-based),
            %     * plots group-2 (orange) and group-1 (in-range: blue circles;
            %       exceptional: blue squares),
            %     * fits a regression y~x on the exceptional group-1 points and prints
            %       results to the console.
            % - If analyzeExceptionalTrend == false the function simply plots group-2
            %   (orange circles) and group-1 (blue circles) with no division and no console output.
            
            if nargin < 5 || isempty(analyzeExceptionalTrend)
                analyzeExceptionalTrend = true;
            end
            
            % Extract data (force numeric vectors)
            x1 = double(obj.dataTableExp.(xField));
            y1 = double(obj.dataTableExp.(yField));
            x2 = double(other.dataTableExp.(xField));
            y2 = double(other.dataTableExp.(yField));
            
            % Baseline from group-2 (other) — only y used for exceptional decision
            y2min = min(y2); y2max = max(y2);
            y2mu = mean(y2); y2sd = std(y2);
            
            % Determine exceptional/in-range only if requested
            if analyzeExceptionalTrend
                % generous rule on Y only: outside min/max OR beyond mean +/- 2*sd
                outsideYrange = (y1 < y2min) | (y1 > y2max);
                outsideY2sd   = (y1 < (y2mu - 2*y2sd)) | (y1 > (y2mu + 2*y2sd));
                exceptional = outsideYrange | outsideY2sd;
                inRange = ~exceptional;
            else
                % no division, no diagnostics
                exceptional = false(size(y1));
                inRange = true(size(y1));
            end
            
            % Prepare figure and default colors
            figure;
            ax = gca; hold on;
            co = get(ax, 'ColorOrder');
            col1 = co(1,:); % blue
            col2 = co(2,:); % orange
            
            % Plot group-2 (baseline) as orange circles
            hB = scatter(ax, x2, y2, 8, 'o', 'filled', 'MarkerFaceColor', col2, 'DisplayName', other.label);
            
            % Plot group-1 depending on mode
            if analyzeExceptionalTrend
                if any(inRange)
                    hA = scatter(ax, x1(inRange), y1(inRange), 8, 'o', 'filled', 'MarkerFaceColor', col1, 'DisplayName', obj.label + " (in-range)");
                end
                if any(exceptional)
                    hA = scatter(ax, x1(exceptional), y1(exceptional), 8, 's', 'filled', 'MarkerFaceColor', col1, 'LineWidth', 1.2, 'DisplayName', obj.label + " (exceptional)");
                end
            else
                % single group-1 scatter in blue (no division, no output)
                hA = scatter(ax, x1, y1, 8, 'o', 'filled', 'MarkerFaceColor', col1, 'DisplayName', obj.label);
            end
            
            xlabel(ax, xField, 'Interpreter', 'none');
            ylabel(ax, yField, 'Interpreter', 'none');
            legend(ax, 'Location', 'best');
            
            % If in analysis mode, print summary and run regression on exceptional values only
            if analyzeExceptionalTrend
                fprintf('--- plotExperimentScatter summary ---\n');
                fprintf('Group-2 (baseline) n = %d\n', numel(x2));
                fprintf('Group-1 (total)     n = %d\n', numel(x1));
                fprintf('Exceptional (n)     = %d\n', sum(exceptional));
                
                if sum(exceptional) >= 2
                    xe = x1(exceptional); ye = y1(exceptional);
                    mdl = fitlm(xe, ye); % linear regression y ~ x
                    xx = linspace(min(xe), max(xe), 100)';
                    yy = predict(mdl, xx);
                    plot(ax, xx, yy, '-', 'Color', col1, 'LineWidth', 1.6, 'DisplayName', 'Exceptional trend');
                    R2 = mdl.Rsquared.Ordinary;
                    pSlope = mdl.Coefficients.pValue(2);
                    fprintf('Exceptional trend (regression on exceptional GROUP-1 points):\n');
                    fprintf('  R^2 = %.2f, p = %.3g\n', R2, pSlope);
                elseif sum(exceptional) == 1
                    fprintf('Only 1 exceptional point — no regression fitted.\n');
                else
                    fprintf('No exceptional points detected.\n');
                end
                % Log to StatisticsLogger
                valid1 = isfinite(x1) & isfinite(y1);
                logger = StatisticsLogger();
                logger.logExceptionalTrends("SuppFig_holeVsMIR", xField, yField, ...
                    sum(valid1), sum(exceptional & valid1), obj.name, other.name, ...
                    '[VERIFY]', sprintf('Baseline: %s, n=%d', other.name, sum(isfinite(y2))));
            end
            
            % Enable data cursor (best-effort)
            dcm = datacursormode(gcf);
            dcm.Enable = 'on';
            try
                dcm.UpdateFcn = @(~,evt) obj.scatterDatatipExp(evt,  hA, obj, hB, other);
            catch
                % ignore if method unavailable
            end
            
            hold off;
        end
        
        function compareAllBrightnessDeciles(obj,other)
            % we see separation in the bright areas but not in the dark.
            % todo remove the very top 10th as this is the max - or specify in the text
            % that may represent rare cases.
            % ====== paired‐boxchart for deciles 2–10 normalized by decile 1 ======
            
            deciles    = 2:9;
            numPlots   = numel(deciles);
            
            % pick two distinct colours
            colN2    = [0 0.4470 0.7410];    % blue-ish
            colDA609 = [0.8500 0.3250 0.0980];% red-ish
            
            figure;
            hold on;
            
            % keep handles for the legend
            hN2    = gobjects(1,numPlots);
            hDA609 = gobjects(1,numPlots);
            
            for k = 1:numPlots
                i = deciles(k);
                name_i   = sprintf('pixelBrightnessDecile%d', i);
                name_1   = 'pixelBrightnessDecile1';
                
                % compute normalized data
                dataN2    = obj.dataTableExp.(name_i)   ./ obj.dataTableExp.(name_1);
                dataDA609 = other.dataTableExp.(name_i)   ./ other.dataTableExp.(name_1);
                
                % plot N2 at x = i–0.15
                hN2(k) = boxchart( repmat(i-0.15, size(dataN2)),    dataN2,    ...
                    'BoxFaceColor', colN2,            ...
                    'MarkerStyle',  'none' );
                
                % plot DA609 at x = i+0.15
                hDA609(k) = boxchart( repmat(i+0.15, size(dataDA609)), dataDA609, ...
                    'BoxFaceColor', colDA609,          ...
                    'MarkerStyle',  'none' );
            end
            
            hold off;
            
            % tidy up axes
            xlim([1.5, deciles(end)+0.5]);
            xticks(deciles);
            xticklabels(string(deciles));
            xlabel('pixels brightness deciles (normalized to decile 1)', 'FontWeight','bold');
            ylabel('ratio relative to decile 1',                      'FontWeight','bold');
            
            % legend
            legend([hN2(1), hDA609(1)], {obj.label, other.label}, 'Location','best');
            
            %title('Normalized Brightness‐Decile Distributions (2–10)','FontWeight','bold');
            
            set(gca, 'FontName','Arial', 'FontSize',12, 'FontWeight','bold');
            box on;
            grid on;
            
        end
        
        %% hole ranking
        function [rankMat, colNames, areaMat] = generateHoleRankingMatrix(obj)
            % generateHoleRankingMatrix  Build ranking matrix and return raw area matrix
            %
            % [rankMat, colNames, areaMat] = obj.generateHoleRankingMatrix()
            % - Matches columns named ^largeSkelHoleArea\d+$
            % - areaMat is numeric nExp x nHoles (NaN where impossible to convert)
            % - rankMat uses definition: 1 + number of experiments with STRICTLY larger value
            %   (NaN rows remain NaN in rankMat for that column).
            
            if isempty(obj.dataTableExp) || ~istable(obj.dataTableExp)
                error("generateHoleRankingMatrix:BadTable", "obj.dataTableExp must be a non-empty table.");
            end
            
            varNames = obj.dataTableExp.Properties.VariableNames;
            
            % strict pattern: largeSkelHoleArea followed by digits
            isMatch = ~cellfun(@isempty, regexp(varNames, '^largeSkelHoleArea\d+$', 'once'));
            colIdx = find(isMatch);
            
            if isempty(colIdx)
                % fallback: case-insensitive contains
                isMatchAlt = contains(varNames, "largeSkelHoleArea", "IgnoreCase", true);
                colIdx = find(isMatchAlt);
                if isempty(colIdx)
                    error("generateHoleRankingMatrix:NoColumns", ...
                        'No columns found matching pattern ^largeSkelHoleArea\d+$ in dataTableExp.');
                end
            end
            
            colNames = varNames(colIdx);
            
            % extract raw values
            rawVals = obj.dataTableExp{:, colIdx};
            
            % convert to numeric areaMat (nExp x nHoles)
            if isnumeric(rawVals)
                areaMat = rawVals;
            elseif iscell(rawVals)
                tmp = NaN(size(rawVals));
                for k = 1:numel(rawVals)
                    el = rawVals{k};
                    if isnumeric(el) && isscalar(el)
                        tmp(k) = el;
                    elseif isstring(el) || ischar(el)
                        tmp(k) = str2double(el);
                    else
                        tmp(k) = NaN;
                    end
                end
                areaMat = reshape(tmp, size(rawVals));
            elseif isstring(rawVals) || ischar(rawVals)
                areaMat = double(str2double(rawVals));
            else
                % last resort cast
                try
                    areaMat = double(rawVals);
                catch
                    error("generateHoleRankingMatrix:BadType", "Could not convert selected columns to numeric.");
                end
            end
            
            [nExp, nHoles] = size(areaMat);
            rankMat = NaN(nExp, nHoles);
            
            % compute rank matrix column-wise (1 = largest)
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
        end
        %% leave here?
        function plotExperimentWaveProp(obj, expIdx, metric)
            arguments
                obj StrainDataset
                expIdx (1,1) double {mustBeInteger, mustBePositive}
                metric {mustBeMember(metric, {'widths','speeds'})}
            end
            
            %expData = obj.wavesClean(expIdx);
            expData = obj.waves(expIdx);
            switch metric
                case 'widths'
                    data = expData.widths;
                    ylabelStr = 'Wave Width (smoothed)';
                case 'speeds'
                    data = expData.speeds;
                    ylabelStr = 'Wave Speed (smoothed)';
                otherwise
                    error("cannot plot for metric "+ metric);
            end
            %dataLength = min(400,size(data,1));
            dataLength = size(data,1);
            data = data(1:dataLength,:);
            vids   = obj.waves(expIdx).vidsNFrames;
            breaks = cumsum(vids);
            
            % Prepare figure
            figure; hold on;
            
            nFrames = size(data,1);
            nLines  = size(data,2);
            
            % parameter t goes from 0 to 1 across your lines
            t = linspace(0,1,nLines)';
            
            % build colormap so that:
            %   t in [0,0.5]  : green -> red
            %   t in (0.5,1]  : red   -> blue
            cmap = zeros(nLines,3);
            for k = 1:nLines
                if t(k) <= 0.5
                    f = t(k)/0.5;
                    cmap(k,:) = (1-f)*[0,1,0] + f*[1,0,0];
                else
                    f = (t(k)-0.5)/0.5;
                    cmap(k,:) = (1-f)*[1,0,0] + f*[0,0,1];
                end
            end
            
            % transparency ramp: peaks at center (t=0.5), zero at extremes
            alpha = 1 - abs(2*(t - 0.5));
            
            % plot each smoothed trace with RGBA
            for col = 1:nLines
                h = plot(1:nFrames, data(:,col), 'LineWidth', 1.5);
                h.Color = [cmap(col,:), alpha(col)];
                h.DisplayName = sprintf('%s %d', metric, col);
            end
            
            % mark video boundaries
            breaks = breaks(breaks <= nFrames);
            for b = breaks'
                line([b b], ylim, ...
                    'Color', [0 0 0 0.2], ...
                    'LineStyle','--', ...
                    'HandleVisibility','off');
            end
            
            
            xlabel('Frame');
            ylabel(ylabelStr);
            xlim([1 (obj.cleanWaveWindow(2)-obj.cleanWaveWindow(1))]);
            legend('show','Location','best');
            title(obj.label+": Experiment "+expIdx+": All "+num2str(nLines)+" "+metric+" (cleaned data");
            hold off;
        end
        
        %% not used (may still be needed)
        function showDependencies(obj,objTable)
            % Show dependency plots (pairplots) for parameters in the dataTable.
            % One pairs plot for all the means and another for all the SDs.
            vars = objTable.Properties.VariableNames;
            
            if ~isempty(vars)
                data = objTable{:, :};%vars};
                figure;
                [~, ax] = plotmatrix(data);
                n = length(vars);
                % Label bottom row (x-axis) and left column (y-axis) of the pairplot.
                for j = 1:n
                    ax(n, j).XLabel.String = vars{j};
                end
                for i = 1:n
                    ax(i, 1).YLabel.String = vars{i};
                end
                %sgtitle('Pairs Plot of TableVars');
            end
        end
        function scatterExperimentProps(obj, expIdx, propX, propY)
            % scatterExperimentProps  Scatter two wave properties for a given experiment.
            %
            %   scatterExperimentProps(obj, expIdx, propX, propY) extracts the
            %   cell-array properties propX and propY from StrainDataset object obj
            %   for experiment index expIdx, takes the middle column if multiple
            %   columns are present, crops to the shorter length, and creates a
            %   scatter plot of propX vs. propY.
            %
            arguments
                obj StrainDataset
                expIdx (1,1) double {mustBeInteger, mustBePositive}
                propX (1,:) string
                propY (1,:) string
            end
            % Extract data for each property
            %expData = obj.wavesClean(expIdx);
            expData = obj.waves(expIdx);
            dataX = expData.(propX);
            dataY = expData.(propY);
            
            
            
            % dataX = obj.wavesClean.(propX){expIdx};
            % dataY = obj.wavesClean.(propY){expIdx};
            
            % If multiple columns, take the middle one
            if size(dataX, 2) > 1
                midX = ceil(size(dataX,2)/2);
                dataX = dataX(:, midX);
            end
            if size(dataY, 2) > 1
                midY = ceil(size(dataY,2)/2);
                dataY = dataY(:, midY);
            end
            
            % Crop to common length
            n = min(length(dataX), length(dataY));
            dataX = dataX(1:n);
            dataY = dataY(1:n);
            
            % Create scatter plot
            figure;
            scatter(dataX, dataY, 8, 'filled');
            xlabel(sprintf('%s (Experiment %d)', propX, expIdx));
            ylabel(sprintf('%s (Experiment %d)', propY, expIdx));
            title(sprintf('%s vs. %s for %s (Exp %d)', propY, propX, obj.label, expIdx));
            grid on;
        end
        function plotWavesOfAllExpsPerMeasuremntDataPoint(obj, otherSD, metric, colIdx, mode)
            % plotWaves  Three‐mode plot of selected wave metric for two StrainDatasets objects
            %
            arguments
                obj       StrainDataset
                otherSD  StrainDataset
                % metric    string {mustBeMember(metric,["squares","mir","widths","speeds", "bulkinesses","densities"]) }
                metric    string {mustBeMember(metric,["mir","widths","speeds", "bulkinesses","densities"]) }
                colIdx    double {mustBeInteger,mustBePositive,mustBeLessThanOrEqual(colIdx,10)} = 1
                mode      string {mustBeMember(mode,["lines","summary"])} = "lines"
            end
            
            ylabelStr = buildYLabel(metric,colIdx);
            cmap   = lines(2);
            colors = {cmap(1,:), cmap(2,:)};
            
            figure; hold on;
            plotMode(obj, colors{1}, obj.name);
            plotMode(otherSD, colors{2}, otherSD.name);
            xlabel("Frame"); ylabel(ylabelStr);
            legend("Location","best");
            title(sprintf("%s of Wave %s (cleaned)", capitalize(mode), metric));
            hold off;
            
            function lbl = buildYLabel(m, col)
                switch m
                    %case "squares",     lbl = "Wave Square (smoothed)";
                    case "mir",     lbl = "Wave MIR (smoothed)";
                    case "bulkinesses", lbl = "Wave Bulkiness (centerline/area, smoothed)";
                    case "densities",   lbl = "Wave Density (mean darkness, smoothed)";
                    case "widths",      lbl = sprintf("Wave Width (col %d, smoothed)", col);
                    case "speeds",      lbl = sprintf("Wave Speed (col %d, smoothed)", col);
                        %case "accelerations",      lbl = sprintf("Wave Acceleration (col %d, smoothed)", col);
                end
            end
            
            function plotMode(sd, color, nameStr)
                Ys = collectTraces(sd);
                Ns = cellfun(@numel, Ys);
                switch mode
                    case "lines"
                        hFirst = plotLineTraces(Ys, color, nameStr);
                        plotBoundaries(sd, Ys, color);
                        set(hFirst, "HandleVisibility","on");
                    case "summary"
                        % L = min([max(Ns),400]);
                        L = max(Ns);
                        M = nan(numel(Ys), L);
                        for k = 1:numel(Ys)
                            M(k,1:min(Ns(k),L)) = Ys{k}(1:min(Ns(k),L));
                        end
                        mu = nanmean(M,1); s = nanstd(M,0,1); x = 1:L;
                        
                        
                        upper = mu + s;
                        lower = mu - s;
                        
                        % find the last index that isn’t NaN in both upper & lower
                        valid = ~isnan(upper) & ~isnan(lower);
                        lastIdx = find(valid, 1, 'last');
                        % now restrict to 1:lastIdx
                        xCorrected     = x(1:lastIdx);
                        upper2 = upper(1:lastIdx);
                        lower2 = lower(1:lastIdx);
                        fill([xCorrected, fliplr(xCorrected)], [upper2, fliplr(lower2)], ...
                            color, 'FaceAlpha', 0.2, 'EdgeColor', 'none', ...
                            'HandleVisibility','off');
                        plot(xCorrected, mu(1:lastIdx), '-', ...
                            'Color', color, 'LineWidth', 1.5, 'DisplayName', nameStr);
                        
                        % fill([x fliplr(x)], [mu+s fliplr(mu-s)], color, 'FaceAlpha',0.2, 'EdgeColor','none','HandleVisibility','off');
                        % plot(x, mu, '-', 'Color', color, 'LineWidth',1.5, 'DisplayName', nameStr);
                end
            end
            
            function Ys = collectTraces(sd)
                Ys = {};
                for i = 1:numel(sd.waves)
                    entry = sd.wave(i);
                    if isempty(entry.(metric)), continue; end
                    y = extractVec(entry.(metric));
                    Ys{end+1} = movmean(y,50);
                end
            end
            
            function h = plotLineTraces(YsCell, color, nameStr)
                h = [];
                for k = 1:numel(YsCell)
                    y = YsCell{k};
                    if k == 1
                        h = plot(1:numel(y), y, '-', 'Color', color, 'DisplayName', nameStr);
                    else
                        plot(1:numel(y), y, '-', 'Color', color, 'HandleVisibility','off');
                    end
                end
            end
            
            function plotBoundaries(sd, YsCell, color)
                for k = 1:numel(YsCell)
                    n = numel(YsCell{k});
                    breaks = cumsum(sd.waves(k).vidsNFrames); breaks = breaks(breaks<=n);
                    plot(breaks, YsCell{k}(breaks), 'o', 'Color', color, 'HandleVisibility','off');
                end
            end
            
            function y = extractVec(data)
                %if any(strcmp(metric,{'squares','mir','bulkinesses','densities'}))
                if any(strcmp(metric,{'mir','bulkinesses','densities'}))
                    y = data;
                else
                    y = data(:,colIdx);
                end
                %y = y(1:min(end,400));
                %y = y(1:end);
            end
            
            function s = capitalize(str), s = [upper(str(1)) str(2:end)]; end
        end
        function s = get.label(obj)
            s = obj.name;
            if obj.name == "DA609", s = "npr-1"; end
        end
    end
    methods (Access=private)
        function createVideoData(obj)
            % Recursively search for all _afa.mat files in the root folder and its subfolders.
            % Uses genpath to get all subfolders.
            allFolders = strsplit(genpath(obj.folderPath), pathsep);
            dataRows = {};
            allColNames = {};
            
            for i = 1:length(allFolders)
                dispi(i, 3, length(allFolders), "generating SD", obj.folderPath)
                currentFolder = allFolders{i};
                if isempty(currentFolder)
                    continue;
                end
                % Get all files ending with '_afa.mat' in the current folder.
                files = dir(fullfile(currentFolder, '*_afa.mat'));
                for j = 1:length(files)
                    afaPath = fullfile(currentFolder, files(j).name);
                    % Load the file expecting a variable 'afa'
                    loadedData = load(afaPath, 'afa');
                    if isfield(loadedData, 'afa')
                        afa = loadedData.afa;
                        % Check if the afa object has the expected properties.
                        if isprop(afa, 'holesMeans') && isprop(afa, 'holesSDs')
                            hm = afa.holesMeans;
                            hs = afa.holesSDs;
                            row = struct();
                            fieldsHM = fieldnames(hm);
                            obj.pathsNames = [obj.pathsNames , string(afaPath)];
                            for k = 1:length(fieldsHM)
                                field = fieldsHM{k};
                                % Process only if both holesMeans and holesSDs have this field.
                                if isfield(hm, field) && isfield(hs, field)
                                    colMean = [field 'Mean'];
                                    colSD   = [field 'SD'];
                                    row.(colMean) = hm.(field);
                                    row.(colSD)   = hs.(field);
                                    % Update list of all column names.
                                    allColNames = union(allColNames, {colMean, colSD});
                                end
                            end
                            allColNames = union(allColNames, {'holesDensityNumber', 'holesDensityArea','holesBrightnessVar', ...
                                'noHolesBrightnessVar', 'pixelsBrightnessDeciles1', ...
                                'pixelsBrightnessDeciles2', ...
                                'pixelsBrightnessDeciles3', ...
                                'pixelsBrightnessDeciles4', ...
                                'pixelsBrightnessDeciles5', ...
                                'pixelsBrightnessDeciles6', ...
                                'pixelsBrightnessDeciles7', ...
                                'pixelsBrightnessDeciles8', ...
                                'pixelsBrightnessDeciles9', ...
                                'pixelsBrightnessDeciles10', ...
                                'largeHoleArea1', ...
                                'largeHoleArea3', ...
                                'largeHoleArea5', ...
                                'largeHoleArea7', ...
                                'largeHoleArea10', ...
                                'largeHoleArea15', ...
                                'meanSkelHoleArea', ...
                                'medianSkelHoleArea', ...
                                'largeSkelHoleArea1', ...
                                'largeSkelHoleArea3', ...
                                'largeSkelHoleArea5', ...
                                'largeSkelHoleArea7', ...
                                'largeSkelHoleArea10', ...
                                'largeSkelHoleArea15', ...
                                'MIR', ...
                                'waveSpeedTotal', ...
                                'waveSpeedManual', ...
                                'meanSumsDarknessesOutsideWave', ...
                                'meanSumsDarknessesOutsideWaveBB', ...
                                'waveNFrames'});
                            %'largestSquareArea', ...
                            row.holesDensityNumber = afa.holesDensityNumber;%todo better
                            row.holesDensityArea = afa.holesDensityArea;
                            row.holesBrightnessVar = afa.holesBrightnessVar;
                            row.noHolesBrightnessVar = afa.noHolesBrightnessVar;
                            row.pixelsBrightnessDeciles1 = afa.pixleBrightnessDeciles(1); % todo better
                            row.pixelsBrightnessDeciles2 = afa.pixleBrightnessDeciles(2);
                            row.pixelsBrightnessDeciles3 = afa.pixleBrightnessDeciles(3);
                            row.pixelsBrightnessDeciles4 = afa.pixleBrightnessDeciles(4);
                            row.pixelsBrightnessDeciles5 = afa.pixleBrightnessDeciles(5);
                            row.pixelsBrightnessDeciles6 = afa.pixleBrightnessDeciles(6);
                            row.pixelsBrightnessDeciles7 = afa.pixleBrightnessDeciles(7);
                            row.pixelsBrightnessDeciles8 = afa.pixleBrightnessDeciles(8);
                            row.pixelsBrightnessDeciles9 = afa.pixleBrightnessDeciles(9);
                            row.pixelsBrightnessDeciles10 = afa.pixleBrightnessDeciles(10);
                            row.largeHoleArea1 = afa.largeHoleArea1;
                            row.largeHoleArea3 = afa.largeHoleArea3;
                            row.largeHoleArea5 = afa.largeHoleArea5;
                            row.largeHoleArea7 = afa.largeHoleArea7;
                            row.largeHoleArea10 = afa.largeHoleArea10;
                            row.largeHoleArea15 = afa.largeHoleArea15;
                            row.meanSkelHoleArea = afa.meanSkelHoleArea;
                            row.medianSkelHoleArea = afa.medianSkelHoleArea;
                            row.largeSkelHoleArea1 = afa.largeSkelHoleArea1;
                            row.largeSkelHoleArea3 = afa.largeSkelHoleArea3;
                            row.largeSkelHoleArea5 = afa.largeSkelHoleArea5;
                            row.largeSkelHoleArea7 = afa.largeSkelHoleArea7;
                            row.largeSkelHoleArea10 = afa.largeSkelHoleArea10;
                            row.largeSkelHoleArea15 = afa.largeSkelHoleArea15;
                            
                            % row.largestSquareArea = afa.largestSquareArea;
                            row.MIR = afa.largestDiscRadius;
                            row.waveSpeedTotal = afa.waveSpeedTotal;
                            row.waveSpeedManual = afa.waveSpeedManual;
                            if obj.hasRsv(afaPath)
                                row.meanSumsDarknessesOutsideWave = [];
                                row.meanSumsDarknessesOutsideWaveBB = [];
                            else
                                row.meanSumsDarknessesOutsideWave = afa.meanSumsDarknessesOutsideWave;
                                row.meanSumsDarknessesOutsideWaveBB = afa.meanSumsDarknessesOutsideWaveBB;
                            end
                            row.waveNFrames = afa.waveEndFrame - afa.waveStartFrame;
                            dataRows{end+1,1} = row;  %#ok<AGROW>
                        end
                    end
                end
            end
            
            % Create the data table. Fill missing fields with NaN.
            if isempty(dataRows)
                obj.dataTableVideos = table();
                return;
            end
            
            numRows = length(dataRows);
            numCols = length(allColNames);
            dataMat = cell(numRows, numCols);
            for i = 1:numRows
                rowStruct = dataRows{i};
                for j = 1:numCols
                    colName = allColNames{j};
                    if isfield(rowStruct, colName)
                        dataMat{i,j} = rowStruct.(colName);
                    else
                        dataMat{i,j} = NaN;
                    end
                end
            end
            
            obj.dataTableVideos = cell2table(dataMat, 'VariableNames', allColNames);
        end
        function obj = createExperimentsData(obj)
            % Find each unique folder (i.e. each experiment)
            [folderPaths, ~, ~] = fileparts(obj.pathsNames);
            obj.pathsExps  = unique(folderPaths);
            
            nExp = numel(obj.pathsExps);
            % Initialize lookup
            obj.expLookup = cell(nExp,1);
            % Prepare storage for summaries
            largeHoleArea1        = nan(nExp,1);
            largeHoleArea3        = nan(nExp,1);
            largeHoleArea5        = nan(nExp,1);
            largeHoleArea7        = nan(nExp,1);
            largeHoleArea10       = nan(nExp,1);
            largeHoleArea15       = nan(nExp,1);
            meanSkelHoleArea          = nan(nExp,1);
            medianSkelHoleArea        = nan(nExp,1);
            largeSkelHoleArea1        = nan(nExp,1);
            largeSkelHoleArea3        = nan(nExp,1);
            largeSkelHoleArea5        = nan(nExp,1);
            largeSkelHoleArea7        = nan(nExp,1);
            largeSkelHoleArea10       = nan(nExp,1);
            largeSkelHoleArea15       = nan(nExp,1);
            %largestSquareArea     = -inf(nExp,1);
            MIR     = -inf(nExp,1);
            brightnessVar         = nan(nExp,1);
            waveSpeedTotal = nan(nExp,1);
            waveSpeedManual = nan(nExp,1);
            elongation = nan(nExp,1);
            bimScoreOld = nan(nExp,1);
            bimScore = nan(nExp,1);
            waveDurationFrames = zeros(nExp,1);
            % Generalized decile ratios: 10 deciles per experiment
            pixelBrightnessDec    = nan(nExp,10);
            %waveSquareSizeDec        = nan(nExp,10);
            waveMIRDec        = nan(nExp,10);
            % weightedWaveSpeed = nan(nExp,1);
            for k = 1:nExp
                thisExp = obj.pathsExps{k};
                % Files in this experiment
                isInThisExp = strcmp(folderPaths, thisExp);
                fileIdx     = find(isInThisExp,1);%!!!!!!!!!!
                % Store lookup: all file paths for this experiment
                obj.expLookup{k} = obj.pathsNames(fileIdx);
                % Temp collectors
                areasAll        = [];
                areasSkelAll        = [];
                brightnessWeights = [];
                brightnessVars    = [];
                nFrames = [];
                nFramesManual = [];
                waveSpeedTotals = [];
                waveSpeedManuals = [];
                elongations = [];
                bimOld = [];
                bim = [];
                % For decile ratios: collect weights and ratios per decile
                decileWeights    = [];
                decileRatios     = [];
                %speedWeights      = [];
                expWaveSpeeds        = [];
                %expWaveAccelerations        = [];
                expWaveWidths = [];
                %expWaveSquaresSizes = [];
                expWaveMIRs = [];
                expWavesCenterLinesLengths =[];
                expWavesAreas = [];
                expWavesDarknesses = [];
                expWavesBimScores = [];
                expWavesVidsNFrames = [];
                prevPathName = [];
                for ii = fileIdx
                    loaded = load(obj.pathsNames{ii}, 'afa');
                    afa = loaded.afa;
                    holeStats = afa.holes;
                    thisAreas = [holeStats.Area]' / afa.pxPerMM^2;
                    areasAll = [areasAll; thisAreas];
                    areasSkelAll = [areasSkelAll, afa.areasSkel];
                    % track largest square area
                    %largestSquareArea(k) = max(largestSquareArea(k), obj.dataTableVideos.largestSquareArea(ii));
                    MIR(k) = max(MIR(k), obj.dataTableVideos.MIR(ii));
                    waveDurationFrames(k) = waveDurationFrames(k) + obj.dataTableVideos.waveNFrames(ii);
                    disp(waveDurationFrames(k) + "   " + obj.pathsNames(fileIdx));
                    % holeBrightnessVar
                    totalArea = sum(thisAreas);
                    brightnessWeights = [brightnessWeights; totalArea];
                    brightnessVars    = [brightnessVars; obj.dataTableVideos.holesBrightnessVar(ii)];
                    nFrames = [nFrames; afa.waveEndFrame - afa.waveStartFrame];
                    nFramesManual = [nFramesManual; afa.waveEndFrameManual - afa.waveStartFrameManual];
                    waveSpeedTotals = [waveSpeedTotals; afa.waveSpeedTotal];
                    waveSpeedManuals = [waveSpeedManuals; afa.waveSpeedManual];
                    elongations = [elongations ; obj.dataTableVideos.elongationMean(ii)];
                    bimOld = [bimOld; afa.bimScoreOld];
                    bim = [bim; afa.bimScore];
                    % decile ratios for this file (normalized by 1st decile)
                    ratios_i = afa.pixleBrightnessDeciles(:) / afa.pixleBrightnessDeciles(1);
                    % Collect weights and ratios
                    decileWeights  = [decileWeights; totalArea];
                    % Expand weights into matrix for each decile
                    decileRatios   = [decileRatios; ratios_i'];
                    
                    expWaveSpeeds = [expWaveSpeeds ; afa.wp.speeds];
                    %expWaveAccelerations = [expWaveAccelerations ; afa.wp.accelerations];
                    expWaveWidths = [expWaveWidths ; afa.wp.widths];
                    %expWaveSquaresSizes = [expWaveSquaresSizes ; afa.wp.squaresAreas];
                    expWaveMIRs = [expWaveMIRs ; afa.wp.discsRadii];
                    expWavesCenterLinesLengths = [expWavesCenterLinesLengths ; afa.wp.centerlinesLengths];
                    expWavesAreas = [expWavesAreas ; afa.wp.areas];
                    expWavesDarknesses = [expWavesDarknesses ; afa.wp.sumsDarknesses];
                    expWavesBimScores = [expWavesBimScores ; afa.wp.bimScores];
                    expWavesVidsNFrames = [expWavesVidsNFrames ; length(afa.wp.discsRadii)];
                    % end
                    if ~isempty(prevPathName) && string(prevPathName) > string(obj.pathsNames{ii})
                        error("videos are not in alphabetical order "+ prevPathName + ", " + obj.pathsNames{ii});
                    end
                    prevPathName = obj.pathsNames{ii};
                end
                
                % Weighted decile ratios: sum(weight .* ratio) / sum(weight)
                % decileRatios is (nFiles x 10), decileWeights is (nFiles x 1)
                pixelBrightnessDec(k, :) = (decileWeights' * decileRatios) / sum(decileWeights);
                
                % kth-largest hole areas
                sortedAreas = sort(areasAll, 'descend');
                largeHoleArea1(k)  = sortedAreas(min(length(sortedAreas),1));
                largeHoleArea3(k)  = sortedAreas(min(length(sortedAreas),3));
                largeHoleArea5(k)  = sortedAreas(min(length(sortedAreas),5));
                largeHoleArea7(k)  = sortedAreas(min(length(sortedAreas),7));
                largeHoleArea10(k) = sortedAreas(min(length(sortedAreas),10));
                largeHoleArea15(k) = sortedAreas(min(length(sortedAreas),15));
                % skeleton hole areas
                sortedAreasSkel = sort(areasSkelAll, 'descend');
                meanSkelHoleArea(k) = mean(sortedAreasSkel);
                medianSkelHoleArea(k) = median(sortedAreasSkel);
                largeSkelHoleArea1(k)  = sortedAreasSkel(min(length(sortedAreasSkel),1));
                largeSkelHoleArea3(k)  = sortedAreasSkel(min(length(sortedAreasSkel),3));
                largeSkelHoleArea5(k)  = sortedAreasSkel(min(length(sortedAreasSkel),5));
                largeSkelHoleArea7(k)  = sortedAreasSkel(min(length(sortedAreasSkel),7));
                largeSkelHoleArea10(k) = sortedAreasSkel(min(length(sortedAreasSkel),10));
                largeSkelHoleArea15(k) = sortedAreasSkel(min(length(sortedAreasSkel),15));
                % weighted brightness variance
                brightnessVar(k) = sum(brightnessWeights .* brightnessVars) / sum(brightnessWeights);
                waveSpeedTotal(k) = mean(waveSpeedTotals, Weights=nFrames);
                waveSpeedManual(k) = mean(waveSpeedManuals, Weights=nFramesManual);
                elongation(k) = mean(elongations, Weights=nFrames);
                %bimScoreOld(k) = mean(bimOld,Weights=nFrames);
                bimScore(k) = mean(bim,Weights=nFrames);
                
                % expWaveSquaresSizesSorted = sort(expWaveSquaresSizes);
                % nSquares = length(expWaveSquaresSizesSorted);
                % for i = 1:10
                %     if i <= length(expWaveSquaresSizesSorted)
                %         waveSquareSizeDec(k,i) = expWaveSquaresSizesSorted(i*max(floor(nSquares/10),1));
                %     end
                % end
                expWaveMIRsSorted = sort(expWaveMIRs);
                nMIRs = length(expWaveMIRsSorted);
                for i = 1:10
                    if i <= length(expWaveMIRsSorted)
                        waveMIRDec(k,i) = expWaveMIRsSorted(i*max(floor(nMIRs/10),1));
                    end
                end
                obj.waves(k).widths = expWaveWidths; % mm
                obj.waves(k).speeds = (expWaveSpeeds*6); % mm/h (wp.speeds is mm per 600 s)
                % obj.waves(k).accelerations = (expWaveAccelerations*60*60); % mm/h^2
                % obj.waves(k).squares = expWaveSquaresSizes; % mm todo: the AllFrames is area. should be the same
                obj.waves(k).MIRs = expWaveMIRs; % mm todo: the AllFrames is area. should be the same
                obj.waves(k).centerLinesLengths = expWavesCenterLinesLengths; % mm
                obj.waves(k).areas = expWavesAreas; % mm^2
                obj.waves(k).darknesses = expWavesDarknesses;
                obj.waves(k).bulkinesses = obj.waves(k).areas ./ obj.waves(k).centerLinesLengths;
                obj.waves(k).densities = expWavesDarknesses ./ expWavesAreas;
                obj.waves(k).waveBimScores = expWavesBimScores;
                
                obj.waves(k).vidsNFrames = expWavesVidsNFrames;
            end
            
            % Build experiment table
            % Name decile columns as pixelBrightnessDecile1...10
            pixelBrightnessDecileNames = arrayfun(@(d) sprintf('pixelBrightnessDecile%d', d), 1:10, 'UniformOutput', false);
            %squareSizeDecileNames = arrayfun(@(d) sprintf('waveSquareSizeDecile%d', d), 1:10, 'UniformOutput', false);
            MIRDecileNames = arrayfun(@(d) sprintf('waveMIRDecile%d', d), 1:10, 'UniformOutput', false);
            % removed largestSquareArea, 'largestSquareArea',
            obj.dataTableExp = table(largeHoleArea1, largeHoleArea3, largeHoleArea5, ...
                largeHoleArea7, largeHoleArea10, largeHoleArea15, ...
                meanSkelHoleArea, medianSkelHoleArea, largeSkelHoleArea1, largeSkelHoleArea3, largeSkelHoleArea5, ...
                largeSkelHoleArea7, largeSkelHoleArea10, largeSkelHoleArea15, MIR, brightnessVar, waveSpeedTotal, waveSpeedManual, elongation, ...
                bimScoreOld, bimScore, waveDurationFrames, ...
                'VariableNames', {'largeHoleArea1', 'largeHoleArea3', 'largeHoleArea5', ...
                'largeHoleArea7', 'largeHoleArea10', 'largeHoleArea15', ...
                'meanSkelHoleArea', 'medianSkelHoleArea', 'largeSkelHoleArea1', 'largeSkelHoleArea3', 'largeSkelHoleArea5', ...
                'largeSkelHoleArea7', 'largeSkelHoleArea10', 'largeSkelHoleArea15', ...
                'MIR'...
                'holesBrightnessVar', 'waveSpeedTotal', 'waveSpeedManual', 'elongation', 'bimScoreOld', 'bimScore', 'waveDurationFrames'});
            % Append decile columns
            for d = 1:10
                obj.dataTableExp.(pixelBrightnessDecileNames{d}) = pixelBrightnessDec(:, d);
                %obj.dataTableExp.(squareSizeDecileNames{d}) = waveSquareSizeDec(:, d);
                obj.dataTableExp.(MIRDecileNames{d}) = waveMIRDec(:, d);
            end
            %obj.cleanWaves();
            obj.addWavesPointEstimates();
        end
        function addWavesPointEstimates(obj)
            % Number of observations
            %nObs = numel(obj.wavesClean);
            nObs = numel(obj.waves);
            
            % Copy out the table so we can add new columns
            T = obj.dataTableExp;
            
            % Identify which struct‐fields to process
            %allFlds = fieldnames(obj.wavesClean);
            allFlds = fieldnames(obj.waves);
            skip    = {'goodMask','startIdx'};
            procFlds = setdiff(allFlds, skip);
            
            % Preallocate and loop over each field
            for f = 1:numel(procFlds)
                fld = procFlds{f};
                vals = nan(nObs,1);
                
                for i = 1:nObs
                    %A = obj.wavesClean(i).(fld);
                    A = obj.waves(i).(fld);
                    [N,M] = size(A);
                    midC = ceil(M/2);
                    
                    % segment = A(:, midC);
                    % vals(i) = mean(segment, 'omitnan');
                    if N >= 180
                        segment = A(1:180, midC);
                        vals(i) = mean(segment, 'omitnan');
                    else
                        vals(i) = mean(A(:,midC), 'omitnan');% todo better NaN;
                    end
                end
                
                % Build a column name like 'waveMean<FieldName>'
                colName = ['waveMean' upper(fld(1)) fld(2:end)];
                T.(colName) = vals;
            end
            
            % Write the updated table back
            obj.dataTableExp = T;
        end
        function txt = scatterDatatipExp(obj, evt, h1, sd1, h2, sd2)
            % scatterDatatipExp  datatip callback that opens holes images for the clicked experiment
            %
            % Called from:
            %   dcm.UpdateFcn = @(~,evt) obj.scatterDatatipExp(evt, h1, obj, h2, other);
            %
            % Inputs (after method implicit obj):
            %   evt   - datatip event object
            %   h1    - scatter handle for the first StrainDataset object
            %   sd1  - StrainDataset instance corresponding to h1
            %   h2    - scatter handle for the second StrainDataset object
            %   sd2  - StrainDataset instance corresponding to h2
            %
            % Output:
            %   txt   - cell array of strings for the datatip label (returned to datacursor)
            
            % Default datatip text
            txt = {};
            try
                clickedHandle = evt.Target;
                pos = evt.Position; % [x y ...]
                
                % Determine which scatter was clicked and get its data
                if isequal(clickedHandle, h1)
                    X = h1.XData; Y = h1.YData; sdClicked = sd1;
                elseif isequal(clickedHandle, h2)
                    X = h2.XData; Y = h2.YData; sdClicked = sd2;
                else
                    txt = {'Unknown target'};
                    return;
                end
                
                % Find nearest point index (robust to floating point)
                d2 = (X - pos(1)).^2 + (Y - pos(2)).^2;
                [~, ptIdx] = min(d2);
                expIdx = ptIdx; % each point corresponds to row / experiment index
                
                % Validate lookup
                if isempty(sdClicked.expLookup) || expIdx > numel(sdClicked.expLookup)
                    txt = {sprintf('No experiment lookup for index %d', expIdx)};
                    return;
                end
                
                % Collect all afa .mat file paths belonging to that experiment
                filePaths = sdClicked.expLookup{expIdx};
                if isempty(filePaths)
                    txt = {sprintf('No files for experiment %d', expIdx)};
                    return;
                end
                
                % Build corresponding holes image paths and show them in a tiled figure
                nFiles = numel(filePaths);
                % layout: roughly square
                nRows = ceil(sqrt(nFiles));
                nCols = ceil(nFiles / nRows);
                
                fig = figure('Name', sprintf('%s — Experiment %d', sdClicked.name, expIdx), ...
                    'NumberTitle', 'off');
                t = tiledlayout(fig, nRows, nCols, 'Padding', 'compact', 'TileSpacing', 'compact');
                
                for k = 1:nFiles
                    nexttile(t, k);
                    [fld, fname] = fileparts(filePaths{k});    % fname typically ends with '_afa'
                    % replace trailing '_afa' with '_holes' (keeps full prefix intact)
                    pngName = replace(string(fname), "_afa", "_holes") + ".png";
                    pngPath = fullfile(fld, char(pngName));
                    
                    if isfile(pngPath)
                        try
                            I = imread(pngPath);
                            % show image (works without Image Processing Toolbox on modern MATLAB)
                            imshow(I);
                            title(char(pngName), 'Interpreter','none', 'FontSize', 9);
                        catch
                            % if imread / imshow fail, fall back to text
                            axis off;
                            text(0.5, 0.5, 'Error reading image', 'HorizontalAlignment','center');
                        end
                    else
                        axis off;
                        text(0.5, 0.5, sprintf('(missing) %s', char(pngName)), ...
                            'HorizontalAlignment','center', 'Interpreter','none');
                    end
                end
                
                % Show experiment folder in the figure title (use last part of the path)
                try
                    % if pathsExps stored as strings/cellstr
                    expFolderFull = sdClicked.pathsExps{expIdx};
                    [~, expFolderName] = fileparts(expFolderFull);
                    sgtitle(t, sprintf('%s — %s', expFolderName, sdClicked.name), 'Interpreter','none');
                catch
                    sgtitle(t, sdClicked.name, 'Interpreter','none');
                end
                
                % Return datatip text (simple summary)
                txt = {sprintf('%s (exp %d)', sdClicked.name, expIdx), ...
                    sprintf('%s files: %d', char(expFolderFull), nFiles)};
            catch ME
                % on any unexpected error, return a simple message and do not crash datatip
                txt = {['Error: ' ME.message]};
            end
        end
        function p_perm = getPerm_old(obj,A,B)
            A = A(~isnan(A)); B = B(~isnan(B));
            if isempty(A) || isempty(B)
                p_perm = NaN;
            else
                obs = mean(A) - mean(B);           % observed difference
                pool = [A; B];
                nA = numel(A); n = numel(pool);
                numPerms = 10000;                  % change if you want more/less precision
                permDiffs = zeros(numPerms,1);
                for k = 1:numPerms
                    idx = randperm(n, nA);
                    permDiffs(k) = mean(pool(idx)) - mean(pool(setdiff(1:n, idx)));
                    % for medians use: permDiffs(k) = median(pool(idx)) - median(pool(setdiff(1:n, idx)));
                end
                p_perm = (sum(abs(permDiffs) >= abs(obs)) + 1) / (numPerms + 1); % add-1 correction
            end
            
        end
        function val = hasRsv(obj,afaPath)
            S = load("videoData.mat","videoData");
            V = S.videoData;                      % struct array
            paths = string({V.path});
            sub  = afaPath(end-30:end-10);
            idx = find(contains(string(paths), sub));
            if isempty(idx)
                val = false;
            else
                val = ~isempty(V(idx).coordinatesReservoir);
            end
        end
        function s = axisLabel(~, m)
            switch m
                case "largeHoleArea5", s = "large hole area (\itnpr-1\rm s.d.)";
                case "MIR",            s = "TCI bulkiness (\itnpr-1\rm s.d.)";
                otherwise,             s = m;
            end
        end
        
        function s = italicGene(~, lbl)
            % gene names are italic in the manuscript; N2 is not
            if startsWith(lbl, "npr-1"), s = "\it" + lbl; else, s = lbl; end
        end
    end
end
