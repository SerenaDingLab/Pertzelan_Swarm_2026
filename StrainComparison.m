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
        
        repFronts;   % [N2, npr-1] representative fronts, kept for Figure 4e
        fronts;      % per-trial fronts and tables: Supplementary Fig. 1b,c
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
                case "simFront"
                    obj.sdN2    = StrainDataset(osPath(obj.dm.ROOT_INIT_CONTROLS+"\front\AFA\N2"),    "N2");
                    obj.sdDA609 = StrainDataset(osPath(obj.dm.ROOT_INIT_CONTROLS+"\front\AFA\DA609"), "DA609");
                case "simOnFood"
                    obj.sdN2    = StrainDataset(osPath(obj.dm.ROOT_INIT_CONTROLS+"\onFood\AFA\N2"),    "N2");
                    obj.sdDA609 = StrainDataset(osPath(obj.dm.ROOT_INIT_CONTROLS+"\onFood\AFA\DA609"), "DA609");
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
            unitMap = dictionary(["waveSpeedManual","waveMeanMIRs","largeHoleArea5","MIR"], ["mm/h","mm","mm²","mm"]);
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
                % drawSigBracket(ax, 1, 2, A, B, yShared);
                % drawSigBracket(ax, 3, 4, C, D, yShared);
                pAB = permTest(A, B);   % logged below; the stars show it adjusted within the pair
                pCD = permTest(C, D);
                sigBracket(ax, 1, 2, yShared, min(numel(metrics) * pAB, 1));
                sigBracket(ax, 3, 4, yShared, min(numel(metrics) * pCD, 1));
                %ylim(ax, [0, yShared * 1.18]);
                ylim(ax, [-0.55, 1.6]);
                % Labels
                set(ax, 'XTick', [1 2 3 4], ...
                    'XTickLabel', {obj.name+' N2',    obj.name+' npr-1', ...
                    otherSC.name+' N2', otherSC.name+' npr-1'});
                ylabel(ax, "Normalized " + metrics(i) + " [0–1]");
                
                % Panel label
                % text(ax, 0.02, 0.98, labels(i), ...
                %     "Units", "normalized", "FontWeight", "bold", ...
                %     "FontSize", 12, "HorizontalAlignment", "left", ...
                %     "VerticalAlignment", "top");
                
                hold(ax, 'off');
                
                % Console summary (raw and normalised)
                names    = {obj.name+'. N2', obj.name+'. npr-1', otherSC.name+'. N2', otherSC.name+'. npr-1'};
                rawGroups = {rawA, rawB, rawC, rawD};
                groups    = {A,    B,    C,    D};
                % Log to StatisticsLogger
                logger = StatisticsLogger();  % Loads existing table
                
                % Figure reference
                if strcmp(obj.name, "exp") && strcmp(otherSC.name, "sim")
                    figBase = "Fig4";
                elseif strcmp(obj.name, "sim") && strcmp(otherSC.name, "sim")
                    figBase = "Fig4_sim_only";
                else
                    figBase = "Comparison_" + obj.name + "_vs_" + otherSC.name;
                end
                isWave = ismember(metrics(i), ["waveSpeedManual","waveMeanMIRs"]);
                if isWave, famSuffix = "_wave"; else, famSuffix = "_coverage"; end
                % Log obj dataset (exp or sim1)
                logger.logTwoGroup(...
                    figBase + "_" + metrics(i), ...
                    metrics(i), ...
                    names{1}, mean(rawA,'omitnan'), std(rawA,'omitnan'), numel(rawA), ...
                    names{2}, mean(rawB,'omitnan'), std(rawB,'omitnan'), numel(rawB), ...
                    'Permutation', pAB, ...
                    unitMap(metrics(i)), obj.name + " dataset", obj.name + famSuffix, ...
                    StatisticsLogger.hedgesG(rawA, rawB));
                if isWave
                    logger.logTwoGroup(figBase + "_" + metrics(i) + "_mw", metrics(i), ...
                        names{1}, mean(rawA,'omitnan'), std(rawA,'omitnan'), numel(rawA), ...
                        names{2}, mean(rawB,'omitnan'), std(rawB,'omitnan'), numel(rawB), ...
                        "Mann-Whitney", ranksum(rawA(isfinite(rawA)), rawB(isfinite(rawB))), ...
                        unitMap(metrics(i)), obj.name + " dataset; concordance check");
                end
                
                % Log other dataset (sim or sim2)
                logger.logTwoGroup(...
                    figBase + "_" + metrics(i) + "_other", ...
                    metrics(i), ...
                    names{3}, mean(rawC,'omitnan'), std(rawC,'omitnan'), numel(rawC), ...
                    names{4}, mean(rawD,'omitnan'), std(rawD,'omitnan'), numel(rawD), ...
                    'Permutation', pCD, ...
                    unitMap(metrics(i)), otherSC.name + " dataset", otherSC.name + famSuffix, ...
                    StatisticsLogger.hedgesG(rawC, rawD));
                if isWave
                    logger.logTwoGroup(figBase + "_" + metrics(i) + "_other_mw", metrics(i), ...
                        names{3}, mean(rawC,'omitnan'), std(rawC,'omitnan'), numel(rawC), ...
                        names{4}, mean(rawD,'omitnan'), std(rawD,'omitnan'), numel(rawD), ...
                        "Mann-Whitney", ranksum(rawC(isfinite(rawC)), rawD(isfinite(rawD))), ...
                        unitMap(metrics(i)), otherSC.name + " dataset; concordance check");
                end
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
            unitDur = dictionary(metrics, ["mm/h","mm","mm²","mm"]);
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
                
                n1 = sum(isfinite(y1) & isfinite(tN2));
                n2 = sum(isfinite(y2) & isfinite(tDA609));
                
                logger.logCorrelation(figRef + "_" + m + "_N2_pearson", m, "waveDuration", ...
                    R1, p1, n1, unitDur(m), "min", "N2; R^2 = " + sprintf("%.3f", R1^2), "", "Pearson");
                logger.logCorrelation(figRef + "_" + m + "_N2_spearman", m, "waveDuration", ...
                    Rs1, ps1, n1, unitDur(m), "min", "N2", "", "Spearman");
                logger.logCorrelation(figRef + "_" + m + "_npr1_pearson", m, "waveDuration", ...
                    R2, p2, n2, unitDur(m), "min", "npr-1; R^2 = " + sprintf("%.3f", R2^2), "", "Pearson");
                logger.logCorrelation(figRef + "_" + m + "_npr1_spearman", m, "waveDuration", ...
                    Rs2, ps2, n2, unitDur(m), "min", "npr-1", "", "Spearman");
                
                disp(m + "  N2: R²=" + sprintf("%.3f", R1^2) + " p=" + sprintf("%.3f", p1) + ...
                    "  DA609: R²=" + sprintf("%.3f", R2^2) + " p=" + sprintf("%.3f", p2));
                
                subplot(ceil(nM/2), 2, i); hold on;
                scatter(tN2,    y1, 25, [0 0.45 0.74],   'filled', 'MarkerFaceAlpha', 0.5);
                scatter(tDA609, y2, 25, [0.85 0.33 0.10], 'filled', 'MarkerFaceAlpha', 0.5);
                h = lsline;
                set(h(2), 'Color', [0 0.45 0.74],    'LineWidth', 1.2, 'LineStyle', '--');
                set(h(1), 'Color', [0.85 0.33 0.10],  'LineWidth', 1.2, 'LineStyle', '--');
                if i == 1, legend(["N2", "\itnpr-1"], "Location", "northeast"); end
                xlabel("Wave phase duration (min)");
                ylabel(strrep(m, "_", " "), 'Interpreter', 'none');
                % title(strrep(m, "_", " ") + newline + ...
                %     "N2 R²=" + sprintf("%.2f", R1^2) + " p=" + sprintf("%.2f", p1) + ...
                %     "  DA609 R²=" + sprintf("%.2f", R2^2) + " p=" + sprintf("%.2f", p2), ...
                %     'Interpreter', 'none');
                grid on;
            end
            relabelSubplots(["Duration (min)","Duration (min)","Duration (min)","Duration (min)"], ["Wave speed (mm/h)", "Wave bulkiness (mm)", "Large hole area (mm²)", "TCI bulkiness (mm)"]);
            
            
            [~, p_time] = ttest2(tN2, tDA609);
            p_timeMW = ranksum(tN2(isfinite(tN2)), tDA609(isfinite(tDA609)));
            logger.logTwoGroup(figRef + "_duration_balance", "waveDuration", ...
                "N2",    mean(tN2,    'omitnan'), std(tN2,    'omitnan'), sum(isfinite(tN2)), ...
                "npr-1", mean(tDA609, 'omitnan'), std(tDA609, 'omitnan'), sum(isfinite(tDA609)), ...
                "two-sample t-test", p_time, "min", "wave-phase duration balance");
            logger.logTwoGroup(figRef + "_duration_balance_mw", "waveDuration", ...
                "N2",    mean(tN2,    'omitnan'), std(tN2,    'omitnan'), sum(isfinite(tN2)), ...
                "npr-1", mean(tDA609, 'omitnan'), std(tDA609, 'omitnan'), sum(isfinite(tDA609)), ...
                "Mann-Whitney", p_timeMW, "min", "wave-phase duration balance, non-parametric");
            tAll = [tN2; tDA609];
            logger.logDescriptive(figRef + "_duration_range", "waveDuration", "min, max over all experiments", ...
                min(tAll), max(tAll), "min", "n=" + nnz(isfinite(tAll)));
            
            disp("Duration — N2: " + sprintf("%.1f ± %.0f", mean(tN2,'omitnan'), std(tN2,'omitnan')) + ...
                " min,  DA609: " + sprintf("%.1f ± %.0f", mean(tDA609,'omitnan'), std(tDA609,'omitnan')) + ...
                " min,  t-test p=" + sprintf("%.3f", p_time));
            
            %sgtitle("Metric independence from trial duration", 'FontWeight', 'bold');
        end
        function res = validateWaveDefinition(obj, frameInterval)
            % P7 (R1-6): is it a wave? Front speed from a linear fit of front position
            % against time (R² = speed constancy) and front width (within-trial CV =
            % profile invariance), per experiment, from raw frames. Reads the locked run.
            if nargin < 2, frameInterval = WaveProperties.FRONT_INTERVAL; end
            logger = StatisticsLogger();
            figRef = "FigS_waveDefinition_" + obj.name;   % dataset in the tag (see Fix A)
            
            [tN2,    fkN2]    = obj.collectFronts(obj.sdN2,    frameInterval);
            [tDA609, fkDA609] = obj.collectFronts(obj.sdDA609, frameInterval);
            res = [tN2; tDA609];
            disp(res);
            
            obj.logFronts(logger, figRef, "N2",    tN2);
            obj.logFronts(logger, figRef, "npr-1", tDA609);
            sN2 = tN2.speed(isfinite(tN2.speed));
            sDA = tDA609.speed(isfinite(tDA609.speed));
            logger.logTwoGroup(figRef, "frontSpeed_N2_vs_npr-1", ...
                "N2",    mean(sN2), std(sN2), numel(sN2), ...
                "npr-1", mean(sDA), std(sDA), numel(sDA), ...
                "Permutation", permTest(sN2, sDA), "mm/h", "front speed from the profile fit", "", ...
                StatisticsLogger.hedgesG(sN2, sDA));
            
            ok = isfinite(res.speed) & isfinite(res.speedRef);
            [rho, p] = corr(res.speed(ok), res.speedRef(ok), "Type", "Spearman");
            logger.logCorrelation(figRef, "frontSpeed_profileFit", "waveSpeed_reported", ...
                rho, p, nnz(ok), "mm/h", "mm/h", "pooled over strains; inflated by the strain difference — see the within-strain rows");
            obj.logAgreement(logger, figRef, "N2",    tN2);      % within-strain: the honest agreement statistic
            obj.logAgreement(logger, figRef, "npr-1", tDA609);
            
            obj.repFronts = [obj.representative(fkN2, tN2), obj.representative(fkDA609, tDA609)];
            obj.fronts = struct("fkN2", fkN2, "fkDA609", fkDA609, "tN2", tN2, "tDA609", tDA609);
            strainNames = ["N2", "npr-1"];
            for k = 1:2
                logger.logDescriptive(figRef, "repFront_" + strainNames(k), "front speed, R² of the kymograph shown", ...
                    obj.repFronts(k).speedMMPerH, obj.repFronts(k).r2, "mm/h, R²", ...
                    "replicate whose front speed is closest to the strain median (Supp. Fig. 1a)");
            end
        end
        function [t, fks] = collectFronts(~, sd, frameInterval)
            n = numel(sd.expLookup);
            [speed, r2, widthMean, widthCV, widthCVMask, resolved, widthDrift, widthChange, traverse] = deal(nan(n, 1));
            speedRef = sd.dataTableExp.waveSpeedManual;
            if all(isnan(speedRef)), speedRef = sd.dataTableExp.waveSpeedTotal; end
            fks = repmat(WaveProperties.emptyFront(), n, 1);
            for k = 1:n
                try
                    loaded = load(sd.expLookup{k}, "afa");
                    fks(k) = loaded.afa.wp.frontKinematics(frameInterval);
                catch ME
                    warning("frontKinematics failed for " + sd.expLookup{k} + ": " + ME.message);
                    continue;
                end
                speed(k)     = fks(k).speedMMPerH;
                r2(k)        = fks(k).r2;
                widthMean(k) = mean(fks(k).widthMM, "omitnan");
                widthCV(k)   = fks(k).widthCV;
                resolved(k)  = fks(k).resolved;
                wMask        = mean(sd.waves(k).widths, 2, "omitnan");   % free cross-check, existing pipeline
                widthCVMask(k) = std(wMask, "omitnan") / mean(wMask, "omitnan");
                okW          = isfinite(fks(k).widthMM);
                widthDrift(k)= corr(fks(k).tH(okW), fks(k).widthMM(okW), "Type", "Spearman");  % systematic broadening, not jitter
                cW           = polyfit(fks(k).tH(okW), fks(k).widthMM(okW), 1);
                widthChange(k) = 100 * cW(1) * range(fks(k).tH(okW)) / widthMean(k);            % % width change over the traverse
                traverse(k)  = (max(fks(k).frontMM) - min(fks(k).frontMM)) / widthMean(k);      % distance advanced, in front widths
            end
            strain = repmat(sd.name, n, 1);
            path   = string(sd.expLookup);
            t = table(strain, path, speed, r2, widthMean, widthCV, widthCVMask, resolved, widthDrift, widthChange, traverse, speedRef);
        end
        function logFronts(~, logger, figRef, strainName, t)
            n = nnz(isfinite(t.speed));
            logger.logDescriptive(figRef, "frontSpeed_" + strainName, "mean, SD", ...
                mean(t.speed, "omitnan"), std(t.speed, "omitnan"), "mm/h", "n=" + n);
            logger.logDescriptive(figRef, "frontSpeedR2_" + strainName, "median, IQR", ...
                median(t.r2, "omitnan"), iqr(t.r2), "R²", "linear fit of front position vs time; n=" + n);
            logger.logDescriptive(figRef, "frontWidth_" + strainName, "mean, SD", ...
                mean(t.widthMean, "omitnan"), std(t.widthMean, "omitnan"), "mm", "FWHM of the darkness profile; n=" + n);
            logger.logDescriptive(figRef, "frontWidthCV_" + strainName, "median, IQR", ...
                median(t.widthCV, "omitnan"), iqr(t.widthCV), "-", "within-replicate CV of the front width; n=" + n);
            logger.logDescriptive(figRef, "frontWidthCVMask_" + strainName, "median, IQR", ...
                median(t.widthCVMask, "omitnan"), iqr(t.widthCVMask), "-", "same CV from the existing mask-normal widths");
            logger.logDescriptive(figRef, "frontWidthDrift_" + strainName, "median, IQR", ...
                median(t.widthDrift, "omitnan"), iqr(t.widthDrift), "Spearman rho", "front width vs time within replicate; n=" + n);
            logger.logDescriptive(figRef, "frontTraverse_" + strainName, "median, IQR", ...
                median(t.traverse, "omitnan"), iqr(t.traverse), "front widths", "distance advanced / mean front width");
            logger.logDescriptive(figRef, "frontResolved_" + strainName, "median, IQR", ...
                median(t.resolved, "omitnan"), iqr(t.resolved), "-", "fraction of frames with both half-maximum crossings inside the patch");
            logger.logDescriptive(figRef, "frontWidthChange_" + strainName, "median, IQR", ...
                median(t.widthChange, "omitnan"), iqr(t.widthChange), "%", "fitted width change over the traverse; sign matches frontWidthDrift");
        end
        function logAgreement(~, logger, figRef, strainName, t)
            ok = isfinite(t.speed) & isfinite(t.speedRef);
            [rho, p] = corr(t.speed(ok), t.speedRef(ok), "Type", "Spearman");
            logger.logCorrelation(figRef, "frontSpeed_profileFit_" + strainName, "waveSpeed_reported_" + strainName, ...
                rho, p, nnz(ok), "mm/h", "mm/h", "within-strain agreement between the two speed estimators");
        end
        function fk = representative(~, fks, t)
            % the trial whose front speed is closest to the strain median — state this in the caption
            [~, k] = min(abs(t.speed - median(t.speed, "omitnan")));
            fk = fks(k);
            disp("representative trial: " + fk.path);
        end
        
        % function plotFrontPanels(obj, tl, k0)
        %     % Supplementary Fig. 1b or c: four tiles of tl, from tile k0.
        %     f = obj.fronts;
        %     colN2 = [0 0.45 0.74]; colDA = [0.85 0.33 0.10];
        %     ax = nexttile(tl, k0); hold(ax, "on");
        %     obj.plotTrials(ax, f.fkN2, colN2, "frontMM", true);
        %     xlabel(ax, "time (h)"); ylabel(ax, "front displacement (mm)"); title(ax, "N2");
        %     ax = nexttile(tl, k0 + 1); hold(ax, "on");
        %     obj.plotTrials(ax, f.fkDA609, colDA, "frontMM", true);
        %     xlabel(ax, "time (h)"); ylabel(ax, "front displacement (mm)"); title(ax, "\itnpr-1");
        %     ax = nexttile(tl, k0 + 2); hold(ax, "on");
        %     obj.plotTrials(ax, f.fkN2,    colN2, "widthNorm", false);
        %     obj.plotTrials(ax, f.fkDA609, colDA, "widthNorm", false);
        %     yline(ax, 1, "-", "Color", [.6 .6 .6]);
        %     xlabel(ax, "normalized traverse"); ylabel(ax, "relative front width");
        %     ax = nexttile(tl, k0 + 3); hold(ax, "on");
        %     yyaxis(ax, "left");
        %     obj.plotStrip(ax, 1, f.tN2.r2, colN2); obj.plotStrip(ax, 2, f.tDA609.r2, colDA);
        %     ylabel(ax, "R² of the linear fit");
        %     yyaxis(ax, "right");
        %     obj.plotStrip(ax, 4, f.tN2.widthCV, colN2); obj.plotStrip(ax, 5, f.tDA609.widthCV, colDA);
        %     ylabel(ax, "front width CV"); ylim(ax, [0 0.35]);
        %     ax.YAxis(1).Color = "k";  ax.YAxis(2).Color = "k";
        %     xticks(ax, [1 2 4 5]); xticklabels(ax, ["N2", "\itnpr-1", "N2", "\itnpr-1"]);
        % end
        %
        function axs = plotFrontPanels(obj, tl, k0)
            % Supplementary Fig. 1b or c: one row of tl from tile k0; (i)-(iii) two columns wide, (iv) and (v) one.
            f = obj.fronts;
            colN2 = [0 0.45 0.74]; colDA = [0.85 0.33 0.10];
            axs = gobjects(1, 5);
            axs(1) = nexttile(tl, k0, [1 2]); hold(axs(1), "on");
            obj.plotTrials(axs(1), f.fkN2, colN2, "frontMM", true);
            xlabel(axs(1), "time (h)"); ylabel(axs(1), "front displacement (mm)");
            axs(2) = nexttile(tl, k0 + 2, [1 2]); hold(axs(2), "on");
            obj.plotTrials(axs(2), f.fkDA609, colDA, "frontMM", true);
            xlabel(axs(2), "time (h)"); ylabel(axs(2), "front displacement (mm)");
            % linkaxes(axs(1:2), "x");   % optional: one time axis for both strains
            axs(3) = nexttile(tl, k0 + 4, [1 2]); hold(axs(3), "on");
            obj.plotTrials(axs(3), f.fkN2,    colN2, "widthNorm", false);
            obj.plotTrials(axs(3), f.fkDA609, colDA, "widthNorm", false);
            yline(axs(3), 1, "-", "Color", [.6 .6 .6]);
            xlabel(axs(3), "normalized time"); ylabel(axs(3), "relative front width");
            axs(4) = nexttile(tl, k0 + 6); hold(axs(4), "on");
            obj.plotStrip(axs(4), 1, f.tN2.r2, colN2); obj.plotStrip(axs(4), 2, f.tDA609.r2, colDA);
            ylabel(axs(4), "R² of the linear fit");
            axs(5) = nexttile(tl, k0 + 7); hold(axs(5), "on");
            obj.plotStrip(axs(5), 1, f.tN2.widthCV, colN2); obj.plotStrip(axs(5), 2, f.tDA609.widthCV, colDA);
            ylabel(axs(5), "front width CV"); ylim(axs(5), [0 0.35]);
            for ax = axs(4:5)
                xticks(ax, [1 2]); xticklabels(ax, ["N2", "\itnpr-1"]); xlim(ax, [0.5 2.5]);
            end
        end
        function plotTrials(~, ax, fks, col, fld, zeroStart)
            for k = 1:numel(fks)
                x = fks(k).tH;
                if fld == "widthNorm"
                    y = fks(k).widthMM / mean(fks(k).widthMM, "omitnan");
                    x = (x - x(1)) / range(x);   % normalized traverse: trials differ 3-fold in duration
                else
                    y = fks(k).(fld);
                end
                i0 = find(isfinite(y), 1);
                if isempty(i0), continue; end
                if zeroStart, y = y - y(i0); end
                plot(ax, x, y, "-", "Color", [col 0.6]);
            end
        end
        function plotStrip(~, ax, x, v, col)
            v = v(isfinite(v));
            jitter = linspace(-0.15, 0.15, numel(v))';   % deterministic: rand here would shift every downstream permutation p (rng(0), C2)
            plot(ax, x + jitter, v, "o", "MarkerFaceColor", col, "MarkerEdgeColor", "none", "MarkerSize", 4);
            plot(ax, x + [-0.25 0.25], [median(v) median(v)], "-", "Color", [0 0 0], "LineWidth", 1.5);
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
            t = tiledlayout(figure, 1, 2, 'TileSpacing','compact', 'Padding','compact');
            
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
            title(axHeat, sprintf("Hole %s, ordered by k = %d", mode, holeNumbers(orderCol)));
            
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
            corrN = zeros(1, nHoles);
            for j = 1:nHoles
                ok = ~isnan(target) & ~isnan(areaMat(:, j));
                corrN(j) = sum(ok);
                if corrN(j) > 2
                    corrData(j) = corr(target(ok), areaMat(ok, j), "type", "Spearman");
                end
            end
            
            % Log Spearman rho per rank; descriptive stability, not a null test
            logger = StatisticsLogger();
            for j = 1:nHoles
                if j == orderCol, continue; end   % identity, rho = 1 by definition
                logger.logCorrelation("FigS4_holeRanking_k" + holeNumbers(j), ...
                    "holeArea_k" + holeNumbers(j), "rank_k" + holeNumbers(orderCol), ...
                    corrData(j), NaN, corrN(j), "rank", "rank", ...
                    "ordering stability vs reference k=" + holeNumbers(orderCol) + ...
                    "; descriptive, pairwise-complete n; mode=" + mode);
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
            ylabel(axCorr, "Spearman's \rho");
            title(axCorr, sprintf("Correlation with k = %d", kRef));
            grid(axCorr, 'on');
            
            % x ticks exactly at the exp k values
            axCorr.XTick = holeNumbersSorted;
            if numel(holeNumbersSorted) > 12
                axCorr.XTickLabelRotation = 45;
            else
                axCorr.XTickLabelRotation = 0;
            end
            
            hold(axCorr, 'off');
            % axes niceties
            %xlabel(axCorr, "k'th hole");
            %ylabel(axCorr, "Spearman r (areas)");
            %title(axCorr, sprintf("Correlation of k=%d with other holes", holeNumbers(orderCol)));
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
    methods (Static)
        % function plotSuppFig1(scExp, scSim)
        %     % Supplementary Fig. 1, finished here: rows a (kymographs), b (experiments), c (simulations).
        %     tl = tiledlayout(figure, 3, 4, "TileSpacing", "normal", "Padding", "compact");
        %     scs = [scExp, scSim];
        %     for r = 1:2
        %         for s = 1:2
        %             WaveProperties.plotKymograph(scs(r).repFronts(s), nexttile(tl), "");
        %         end
        %     end
        %     scExp.plotFrontPanels(tl, 5);
        %     scSim.plotFrontPanels(tl, 9);
        %     ttl = ["\bfa\rm  (i) N2, experiment", "(ii) \itnpr-1\rm, experiment", "(iii) N2, simulation", "(iv) \itnpr-1\rm, simulation", ...
        %         "\bfb\rm  (i) N2, experiments", "(ii) \itnpr-1\rm, experiments", "(iii)", "(iv)", ...
        %         "\bfc\rm  (i) N2, simulations", "(ii) \itnpr-1\rm, simulations", "(iii)", "(iv)"];
        %     for k = 1:12
        %         ax = nexttile(tl, k);
        %         title(ax, ttl(k), "FontWeight", "normal");
        %         ax.TitleHorizontalAlignment = "left";
        %     end
        % end
        %
        function plotSuppFig1(scExp, scSim)
            % Supplementary Fig. 1, finished here: rows a (kymographs), b (experiments), c (simulations), on a 3 x 8 grid.
            tl = tiledlayout(figure, 3, 8, "TileSpacing", "normal", "Padding", "compact");
            scs = [scExp, scSim];
            axs = gobjects(1, 14);
            k = 0;
            for r = 1:2
                for s = 1:2
                    k = k + 1;
                    axs(k) = nexttile(tl, 2*k - 1, [1 2]);
                    WaveProperties.plotKymograph(scs(r).repFronts(s), axs(k), "");
                end
            end
            axs(5:9)   = scExp.plotFrontPanels(tl, 9);
            axs(10:14) = scSim.plotFrontPanels(tl, 17);
            ttl = ["\bfa\rm  (i) N2, experiment", "(ii) \itnpr-1\rm, experiment", "(iii) N2, simulation", "(iv) \itnpr-1\rm, simulation", ...
                "\bfb\rm  (i) N2, experiments", "(ii) \itnpr-1\rm, experiments", "(iii)", "(iv)", "(v)", ...
                "\bfc\rm  (i) N2, simulations", "(ii) \itnpr-1\rm, simulations", "(iii)", "(iv)", "(v)"];
            for k = 1:14
                title(axs(k), ttl(k), "FontWeight", "normal");
                axs(k).TitleHorizontalAlignment = "left";
            end
        end
    end
end
function sigBracket(ax, x1, x2, y, p)
% bracket labelled with the stars of an adjusted p-value
if p < 0.001, label = "***"; elseif p < 0.01, label = "**"; elseif p < 0.05, label = "*"; else, label = "n.s."; end
plot(ax, [x1 x1 x2 x2], y + [-0.03 0 0 -0.03], "k-");
text(ax, (x1 + x2) / 2, y, label, "HorizontalAlignment", "center", "VerticalAlignment", "bottom");
end