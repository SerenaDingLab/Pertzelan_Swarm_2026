clear all; close all; tic;

dm = DataManager();
pf = PanelFormatter();
panelDir = "panels";
if ~exist(panelDir,'dir'), mkdir(panelDir); end

set(groot, 'defaultFigureColor','white', 'defaultAxesColor','white', ...
    'defaultTextColor','black',   'defaultAxesXColor','black', ...
    'defaultAxesYColor','black',  'defaultAxesZColor','black');

%% generate panels todo change the file name 
aa_images_and_videos_panels;
%aa_crop_definitions;

%% ── Figure 1 ─────────────────────────────────────────────────────────────────
% all screenshot panels → aa_crop_definitions

%% ── Figure 2 ─────────────────────────────────────────────────────────────────
% c: elongated vs round body shape (2 panels, 1/3 col each)

saeElongated = SimAnalyzerElongation(false, false);
saeElongated.analyzeVDs();
disp(numel(saeElongated.anglesPreds) + " angles sampled");
saeElongated.plotAngleDistributions();
%pf.label(gca, [3 1]);
%pf.exportPlot(fullfile(panelDir, "fig2c_i_elongated"), gcf, 1/3);

saeRound = SimAnalyzerElongation(true, false);
saeRound.analyzeVDs();
disp(numel(saeRound.anglesPreds) + " angles sampled");
saeRound.plotAngleDistributions();
%pf.label(gca, [3 2]);
%pf.exportPlot(fullfile(panelDir, "fig2c_ii_round"), gcf, 1/3);


%% ── Figure 3 ─────────────────────────────────────────────────────────────────
% 3 cols: wave metrics | network metrics | scatter

scExp = StrainComparison("exp");
scSim  = StrainComparison("sim");
metricsWave    = ["waveSpeedManual", "waveMeanMIRs"];%,"waveMeanWaveBimScores"];
metricsNetwork = ["largeHoleArea5","MIR"];%,"bimScore"];

scExp.plotAllMetrics(scSim, metricsWave);
relabelSubplots(["","",""], ["Norm. wave speed", "Norm. wave bulkiness", "Norm. wave width"]);
%pf.label(gca, 1);
%pf.exportPlot(fullfile(panelDir, "fig3a_wave_metrics"), gcf, 1/3);

scExp.plotAllMetrics(scSim, metricsNetwork);
relabelSubplots(["",""], ["Norm. large hole area", "Norm. TCI bulkiness"]);
%pf.label(gca, 2);
%pf.exportPlot(fullfile(panelDir, "fig3b_network_metrics"), gcf, 1/3);



%% ── Figure 4 ─────────────────────────────────────────────────────────────────
% 3 cols: gradient | scatter | screenshots (2 stacked)
% All panels 1/3 col. Screenshots: nStack=2 so each fits half a plot height.
% Scale bar on top screenshot of each pair only.

scExp.sdN2.plotExperimentScatter(scExp.sdDA609, 'largeHoleArea5','MIR', "Exp");
relabelSubplots(["large hole area"], ["TCI bulkiness"]);
% pf.label(gca, [3 1]);
% pf.exportPlot(fullfile(panelDir, "fig4a_scatter_exp"), gcf, 1/2);

scSim.sdN2.plotExperimentScatter(scSim.sdDA609, 'largeHoleArea5','MIR', "Sim");
xlim([0 3600]);
ylim([0 2.4]);
relabelSubplots(["large hole area"], ["TCI bulkiness"]);
% pf.label(gca, [3 2]);
% pf.exportPlot(fullfile(panelDir, "fig4a_scatter_sim"), gcf, 1/2);

sga = SimGradAnalyzer(dm.ROOT_GRAD_N_WORMS);
sga.propsRatioAcrossGrad("nWorms", "largestDiscRadius", "largeHoleArea5");
relabelSubplots(["Effective populaion size"], ["Normalized range"]);
% pf.label(gca, [1 1]);
% pf.exportPlot(fullfile(panelDir, "fig4b_i_popsize_gradient"), gcf, 1/2);

scSimPopSize = StrainComparison("simPopSize");
scSimPopSize.sdN2.plotExperimentScatter(scSimPopSize.sdDA609, 'largeHoleArea5','MIR', "SimPopSize");
xlim([0 3600]);
ylim([0 2.4]);
relabelSubplots(["Large hole area"], ["TCI bulkiness"]);
% pf.label(gca, [1 2]);

% pf.exportPlot(fullfile(panelDir, "fig4b_ii_popsize_scatter"), gcf, 1/2);


%% ── Figure S2: duration independence ─────────────────────────────────
scExp = StrainComparison("exp");
scExp.validateMetricDurationIndependence();

% pf.exportPlot(fullfile(panelDir, "figS_duration_independence"), gcf, 1);

%% ── Figure S3: TCI sensitivity ────────────────────────────────────────────────────────────────

TCISensitivity.plot("res");
%pf.label(gca, 1);
%pf.exportPlot(fullfile(panelDir, "figS1a_tci_res"), gcf, 1/2);

TCISensitivity.plot("time");
%pf.label(gca, 2);
%pf.exportPlot(fullfile(panelDir, "figS1b_tci_time"), gcf, 1/2);


%% ── Figure S4: large hole ranks ────────────────────────────────────────────────────────────────

scExp = StrainComparison("exp");
scExp.plotMergedHoleRanking("rank");
% pf.label(gca, 1);
% pf.exportPlot(fullfile(panelDir, "figS2a_hole_ranking"), gcf, 1);


% %% ── Figure S#  deleted────────────────────────────────────────────────────────────────
% % sensitivity of the metrics to time of the wave phase (hope for no correlation)
% scExp = StrainComparison("exp");
% scSim  = StrainComparison("sim");
% % --- Setup ---
% tN2 = scExp.sdN2.dataTableExp.waveDurationFrames / 6;% minutes
% tDA609 = scExp.sdDA609.dataTableExp.waveDurationFrames / 6;
% metricsWave    = ["waveSpeedManual", "waveMeanMIRs"];%,"waveMeanWaveBimScores"];
% metricsNetwork = ["largeHoleArea5","MIR"];%,"bimScore"];
% metrics = [metricsWave, metricsNetwork];
% 
% nMetrics = length(metrics);
% nCols = 2;
% nRows = ceil(nMetrics / nCols);
% figure('Color', 'w', 'Units', 'normalized', 'Position', [0.1 0.1 0.7 0.8]);
% 
% disp("--- CORRELATION ANALYSIS RESULTS ---");
% disp(" ");
% 
% for i = 1:nMetrics
%     mw = metrics(i);
% 
%     % Data Extraction
%     y1 = scExp.sdN2.dataTableExp{:, mw};
%     y2 = scExp.sdDA609.dataTableExp{:, mw};
% 
%     % Calculations (Pearson)
%     [R1, p1] = corr(tN2, y1, 'Rows', 'complete');
%     [R2, p2] = corr(tDA609, y2, 'Rows', 'complete');
%     rSq1 = R1^2;
%     rSq2 = R2^2;
% 
%     % 1. Console Output (Using string concatenation with +)
%     disp("Metric: " + mw);
%     disp("  N2:    R^2 = " + num2str(rSq1, '%.4f') + ", p = " + num2str(p1, '%.4f'));
%     disp("  DA609: R^2 = " + num2str(rSq2, '%.4f') + ", p = " + num2str(p2, '%.4f'));
%     disp(" ");
% 
%     % 2. Subplot Generation
%     subplot(nRows, nCols, i);
%     hold on;
% 
%     % Scatter plots
%     scatter(tN2, y1, 25, [0 0.45 0.74], 'filled', 'MarkerFaceAlpha', 0.4);
%     scatter(tDA609, y2, 25, [0.85 0.33 0.1], 'filled', 'MarkerFaceAlpha', 0.4);
% 
%     % Trend lines
%     h = lsline;
%     set(h(2), 'Color', [0 0.45 0.74], 'LineWidth', 1.2, 'LineStyle', '--');
%     set(h(1), 'Color', [0.85 0.33 0.1], 'LineWidth', 1.2, 'LineStyle', '--');
% 
%     % Formatting
%     xlabel("Time (min)");
%     ylabel("Value");
%     grid on;
% 
%     % 3. Subplot Titles (Using string concatenation with +)
%     % Note: title() still prefers char arrays for some LaTeX features,
%     % but we can use strings for the labels.
%     cleanName = strrep(mw, "_", " ");
%     titleLine1 = cleanName;
%     titleLine2 = "N2 R^2=" + num2str(rSq1, '%.3f') + " (p=" + num2str(p1, '%.2f') + ")";
%     titleLine3 = "DA6 R^2=" + num2str(rSq2, '%.3f') + " (p=" + num2str(p2, '%.2f') + ")";
% 
%     title({titleLine1; (titleLine2 + " | " + titleLine3)}, 'Interpreter', 'none');
% end
% 
% sgtitle("Independence Test: Metrics vs. Trial Duration", 'FontWeight', 'bold');
% 
% % test differences in trails
% [h, p_time] = ttest2(tN2, tDA609);
% 
% disp("--- TIME DISTRIBUTION CHECK ---");
% disp("Mean Time N2: " + num2str(mean(tN2), '%.1f') + " min");
% disp("Mean Time DA: " + num2str(mean(tDA609), '%.1f') + " min");
% disp("T-test p-value for Time: " + num2str(p_time, '%.3f'));
% 
% if p_time > 0.05
%     disp("SUCCESS: No significant difference in trial durations between groups.");
% else
%     disp("WARNING: Significant difference in trial durations.");
% end


%% ── Statistics ───────────────────────────────────────────────────────────────
logger = StatisticsLogger();
logger.exportToCSV('manuscript_statistics.csv');
disp("Done. " + toc + "s");