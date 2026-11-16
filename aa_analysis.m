clear all; close all; rng(0); tic;

dm = DataManager();
pf = PanelFormatter();
panelDir = "panels";
if ~exist(panelDir,'dir'), mkdir(panelDir); end

set(groot, ...
    'defaultFigureColor','white', ...
    'defaultAxesColor','white', ...
    'defaultTextColor','black', ...
    'defaultAxesXColor','black', ...
    'defaultAxesYColor','black', ...
    'defaultAxesZColor','black', ...
    'defaultColorbarColor','black');
% set(groot, ...
%     "defaultAxesFontName", "Arial", ...
%     "defaultTextFontName", "Arial", ...
%     "defaultAxesFontSize", 7, ...
%     "defaultTextFontSize", 7, ...
%     "defaultLegendFontSize", 7, ...
%     "defaultAxesLineWidth", 0.5, ...
%     "defaultLineLineWidth", 1);
%% generate panels todo change the file name
aa_images_and_videos_panels;
%aa_crop_definitions;

%% ── Figure 1 ─────────────────────────────────────────────────────────────────
% all screenshot panels → aa_crop_definitions

%% ── Figure 3 ─────────────────────────────────────────────────────────────────
% a: elongated vs round body shape (2 panels, 1/3 col each)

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


%% ── Figure 4 ─────────────────────────────────────────────────────────────────
% a: wave metrics | c: coverage metrics  (b images; d kymograph — see the wave-definition block)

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
%pf.exportPlot(fullfile(panelDir, "fig4c_coverage_metrics"), gcf, 1/3);


%% ── Figure 5 ─────────────────────────────────────────────────────────────────
% a: exp | sim scatter | b: experimental TCIs (images) | c: trade-off axis | d: sim TCIs (images)
scExp.sdN2.plotExperimentScatter(scExp.sdDA609, "largeHoleArea5", "MIR", "Exp");
axExp = gca;
relabelSubplots(["Large hole area (\itnpr-1\rm s.d.)"], ["TCI bulkiness (\itnpr-1\rm s.d.)"]);
%scExp.sdN2.plotExperimentScatter(scExp.sdDA609, "largeHoleArea5", "MIR", "Exp");
%relabelSubplots(["Large hole area (mm^2)"], ["TCI bulkiness (mm)"]);
% pf.label(gca, [2 1]);
% pf.exportPlot(fullfile(panelDir, "fig5a_i_scatter_exp"), gcf, 1/2);

scSim.sdN2.plotExperimentScatter(scSim.sdDA609, "largeHoleArea5", "MIR", "Sim");
axSim = gca;
relabelSubplots(["Large hole area (\itnpr-1\rm s.d.)"], ["TCI bulkiness (\itnpr-1\rm s.d.)"]);
linkaxes([axExp axSim]);   % same limits in both panels, so the spreads compare directly
% scSim.sdN2.plotExperimentScatter(scSim.sdDA609, "largeHoleArea5", "MIR", "Sim");
% xlim([0 9]); ylim([0 2.4]);
% relabelSubplots(["Large hole area (mm^2)"], ["TCI bulkiness (mm)"]);
% pf.label(gca, [2 2]);
% pf.exportPlot(fullfile(panelDir, "fig5a_ii_scatter_sim"), gcf, 1/2);

% panel c — coverage-geometry trade-off axis; rendered by the sensitivity block below
% pf.exportPlot(fullfile(panelDir, "fig5b_tradeoff_axis"), gcf, 1/2);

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

%% ── Supp. Fig: front kinematics — wave definition (P7 / R1-6) ───────────────
% a 2x2 kymographs (exp/sim x strain) | b displacement | c normalized width | d R² and width CV
% Three MATLAB figures per call: two kymographs, then the 2x2 tile.
scExp = StrainComparison("exp");
scSim = StrainComparison("sim");
resWaveExp = scExp.validateWaveDefinition();   % panels a–f + FigS_waveDefinition_exp rows
resWaveSim = scSim.validateWaveDefinition();   % same measurement on the simulation → FigS_waveDefinition_sim rows
StrainComparison.plotSuppFig1(scExp, scSim); 
exportPanel(gcf, "suppFig1", 16.5, 15);
% Figure 4e — N2 experimental kymograph, main-figure styling (front + fit only)
% old WaveProperties.plotKymograph(scExp.repFronts(1), true);
WaveProperties.plotKymograph(scExp.repFronts(2));
exportPanel(gcf, "fig4b_ii_kymograph", 7.5, 5.4);
% pf.exportPlot(fullfile(panelDir, "fig4b_ii_kymograph"), gcf, 1/3);

%% ── Figure S[X]: parameter sensitivity (replicated +/-20%) ──────────────────
SensitivityAnalysis(dm.ROOT_SENSITIVITY).analyze(["largeHoleArea5", "MIR", "waveSpeedTotal", "waveMeanMIRs"]);% network: largeHoleArea5 (holes), MIR (TCI bulkiness); wave: waveSpeedTotal (speed), waveMeanMIRs (bulkiness)


%% Supp. Fig: network re-emergence from a structureless front (P2 / R2-major-2)
% a large hole area, TCI bulkiness | b 2x2 composite tiles (standard/front x full/excluded)
NetworkReemergence.plotTiles();          % panel b
nr = NetworkReemergence();               % collect metrics (slow; parfor over AF files)
nr.analyze();                            % descriptives + caption ratios
nr.plotMetrics();                        % panel a
% NetworkReemergence.plotExcludedBand(); % crop verification, not a figure panel

%% Supp. Fig Effective Motility plot
tabulateEffectiveMotility();
%% metrics summary csv for zenodo
% cols = ["largeHoleArea1", "largeHoleArea3", "largeHoleArea5", "largeHoleArea7", ...
%         "largeHoleArea10", "largeHoleArea15", "MIR", "waveSpeedTotal", ...
%         "waveDurationFrames", "waveMeanBulkinesses"];
%
% %MIR -> TCI bulkiness
% % waveSpeedTotal -> waveSpeed
%
% % 2. Extract and vertically concatenate the specified columns
% finalTable = [scSim.sdN2.dataTableExp(:, cols); scSim.sdDA609.dataTableExp(:, cols)];
%
% % 3. Create the strain column using vectorized string replication
% finalTable.strain = [repmat("N2", height(scSim.sdN2.dataTableExp), 1); ...
%                      repmat("DA609", height(scSim.sdDA609.dataTableExp), 1)];
%
% % 4. Move the strain column to the first position and save to CSV
% finalTable = movevars(finalTable, "strain", "Before", 1);
% writetable(finalTable, "strain_experiments.csv");

%% Supplmentary effective populationsize
% todo delete the TaggedWaveDensity
% scExp = StrainComparison("exp");
% twd = TaggedWaveDensity(scExp);
% twd.printMapping();
% twd.compute();
% twd.plotCorrelation("N2");
% twd.plotCorrelation("DA609");

%% ── Statistics ───────────────────────────────────────────────────────────────
logger = StatisticsLogger();
logger.applyBonferroni();
logger.exportToCSV('manuscript_statistics.csv');
exportSupplementaryData1("manuscript_statistics.csv", "Supplementary_Data_1.xlsx");
disp("Done. " + toc + "s");

