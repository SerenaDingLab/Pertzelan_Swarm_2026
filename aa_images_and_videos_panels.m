%% aa_crop_definitions.m
pf = PanelFormatter();

RECTS.allFramesSimPanel = [653 323 555 329];
RECTS.afaSimPanel       = [219 262 847 493];
DEFS = struct();
pxPerMmExp = 30;
pxPerMmSim = 20;
pxPerMmSimAfa = 30;

%% Figure 1
DEFS.fig1b_i_screenshot_resv = entry("image", osPath("Surabhi\AxioZoom\Dataset1_15_wurmuration\ProcessedVideos\BRIGHTFIELD_TIFF\DA609\20240426\DA609_8K_OMG2_14K_20240426_01\DA609_8K+OMG2_14K_26_4_24_15CM -01_t0001.tif", Path.FINAL_DATASETS), 0, [1 11 2048 1484], "auto", "phase i snapshot", 1, pxPerMmExp, []);
DEFS.fig1c_i_tci_N2         = entry("image", osPath("Assaf\articleDataEllipse\Surabhi\AF\N2\20240515\N2_20K+OMG10_1K_25C_15_5_24-03_allFrames.png"),            0, [504 106  717  763], "auto", "N2 TCI i",       1, pxPerMmExp, []);
DEFS.fig1c_ii_tci_N2        = entry("image", osPath("Assaf\articleDataEllipse\Surabhi\AF\N2\20240510\N2_20K+OMG10_1K_10_5_24-02_allFrames.png"),               0, [353 129  655  732], "auto", "N2 TCI ii",      1, pxPerMmExp, []);
DEFS.fig1c_iii_tci_N2       = entry("image", osPath("Assaf\articleDataEllipse\Surabhi\AF\N2\20240614\N2_20K+OMG10_1K_14_6_24-02_allFrames.png"),               0, [678 230  482  521], "auto", "N2 TCI iii",     1, pxPerMmExp, []);
DEFS.fig1c_iv_tci_N2        = entry("image", osPath("Assaf\articleDataEllipse\Surabhi\AF\N2\20240817\N2_20K+OMG10_1K_17_8_24-01_allFrames.png"),               0, [601 178  492  554], "auto", "N2 TCI iv",      1, pxPerMmExp, []);
DEFS.fig1c_v_tci_N2         = entry("image", osPath("Assaf\articleDataEllipse\Surabhi\AF\N2\20240514\N2_20K+OMG10_1K_14_5_24-01_allFrames.png"),               0, [339 253  511  573], "auto", "N2 TCI v",       1, pxPerMmExp, []);
DEFS.fig1c_vi_tci_DA609     = entry("image", osPath("Assaf\articleDataEllipse\Surabhi\AF\DA609\20240529_2\DA609_20K_OMG2_1K_20240529(II)_01_allFrames.png"),   0, [518 199  525  585], "auto", "DA609 TCI vi",   1, pxPerMmExp, []);
DEFS.fig1c_vii_tci_DA609    = entry("image", osPath("Assaf\articleDataEllipse\Surabhi\AF\DA609\20240528\DA609_20K_OMG2_1K_20240528_02_allFrames.png"),         0, [632 211  434  496], "auto", "DA609 TCI vii",  1, pxPerMmExp, []);
DEFS.fig1c_viii_tci_DA609   = entry("image", osPath("Assaf\articleDataEllipse\Surabhi\AF\DA609\20240528_2\DA609_20K_OMG2_1K_20240528(II)_02_allFrames.png"),  0, [440 108  449  591], "auto", "DA609 TCI viii", 1, pxPerMmExp, []);
DEFS.fig1c_ix_tci_DA609     = entry("image", osPath("Assaf\articleDataEllipse\Surabhi\AF\DA609\20240516\DA609_20K_OMG2_1K_20240516_02_allFrames.png"),         0, [343 141  523  624], "auto", "DA609 TCI ix",   1, pxPerMmExp, []);
DEFS.fig1c_x_tci_DA609      = entry("image", osPath("Assaf\articleDataEllipse\Surabhi\AF\DA609\20240529\DA609_20K_OMG2_1K_20240529_01_allFrames.png"),         0, [591 180  476  612], "auto", "DA609 TCI x",    1, pxPerMmExp, []);

%% Figure 2
DEFS.fig2a_i_sim_sanpshot1           = entry("video", osPath("Assaf\articleDataEllipse\gradNWorms\videos\sim.fakedParam.nWorms.5000.avi"),                                                        1,    [4   6  594  589], "auto", "sim snapshot t=0",      1, pxPerMmSim, []);
DEFS.fig2b_i_sim_tci_example         = entry("image", osPath("Assaf\articleDataEllipse\fakedDataset\AF\DA609\1\od12_1_allFrames.png"),                                                           0, "allFramesSimPanel",    "auto", "sim TCI example",        1, pxPerMmSim, []);

%% Figure 3
DEFS.fig3a_i_sim_elongated_sanpshot  = entry("video", osPath("Assaf\articleDataEllipse\SimElongation\elongatedRoundComparison\elongated.avi"),                                                 2925,  [416 175  179  242], "auto", "sim elongated wave",     2, pxPerMmSim, []);
DEFS.fig3b_sim_tci_no_dwelling       = entry("image", osPath("Assaf\articleDataEllipse\gradRoamingDwelling\1500\AF\nWorms.1500.avgRoamingSteps.1e+20.avgDwellingSteps.1e-20_allFrames.png"),    0, "allFramesSimPanel",    "auto", "sim TCI no dwelling",    1, pxPerMmSim, []);
DEFS.fig3c_sim_tci_no_PD             = entry("image", osPath("Assaf\articleDataEllipse\simNoOD\AF\noOptimalDensity_allFrames.png"),                                                              0,  "allFramesSimPanel", "auto", "sim TCI no PD",          1, pxPerMmSim, []);
DEFS.fig3d_i_sim_network             = entry("video", osPath("Assaf\articleDataEllipse\simDynamicNetworks\5000\nWorms.5000.optimalDensity.12.avi"),                                              37,  [17 208  113  177], "auto", "sim network i",          1, pxPerMmSim, []);
DEFS.fig3d_ii_sim_network            = entry("video", osPath("Assaf\articleDataEllipse\simDynamicNetworks\5000\nWorms.5000.optimalDensity.12.avi"),                                             122,  [17 208  113  177], "auto", "sim network ii",         1, [], []);
DEFS.fig3d_iii_sim_network           = entry("video", osPath("Assaf\articleDataEllipse\simDynamicNetworks\5000\nWorms.5000.optimalDensity.12.avi"),                                             221,  [17 208  113  177], "auto", "sim network iii",        1, [], []);

%% Figure 4
DEFS.fig4b_N2_wave       = entry("image", osPath("Assaf\articleDataEllipse\wavesExamples\N2.png"),                                                                         0, [395  54  248  476], "auto", "N2 wave example",   1, pxPerMmExp, []);
DEFS.fig4b_DA609_wave    = entry("image", osPath("Assaf\articleDataEllipse\wavesExamples\DA609.png"),                                                                      0, [449  70  169  363], "auto", "DA609 wave example", 1, pxPerMmExp, []);

%% Figure 5
DEFS.fig4d_i_tci_TCI_hole    = entry("image", osPath("Assaf\articleDataEllipse\Surabhi\AFA\N2\20240817\N2_20K+OMG10_1K_17_8_24-01af_holes.png"),        0, [250  47 1357 1170], "auto", "TCI N2 hole",  1, pxPerMmExp, []);
DEFS.fig4d_ii_tci_TCI_MIR    = entry("image", osPath("Assaf\articleDataEllipse\Surabhi\AFA\N2\20240925\N2_20K_OMG10_1K_20240925-02af_holes.png"),       0, [250  42 1357 1160], "auto", "TCI N2 MIR",   1, pxPerMmExp, []);
DEFS.fig4d_iii_tci_TCI_DA609 = entry("image", osPath("Assaf\articleDataEllipse\Surabhi\AFA\DA609\20240426\DA609_8K_OMG2_14K_20240426_01af_holes.png"),  0, [353  51  454  480], "auto", "TCI DA609",    1, pxPerMmExp, []);

DEFS.fig5c_i_axis_highHoles  = entry("image", osPath("Assaf\articleDataEllipse\paramsSensitivity\directionality_minus20\rep1\AFA\directionality_minus20.rep1_holes.png"), 0, "afaSimPanel", "auto", "directionality -20%", 1, pxPerMmSimAfa, []);
DEFS.fig5c_ii_axis_highMIR   = entry("image", osPath("Assaf\articleDataEllipse\paramsSensitivity\directionality_plus20\rep1\AFA\directionality_plus20.rep1_holes.png"),   0, "afaSimPanel", "auto", "directionality +20%", 1, pxPerMmSimAfa, []);

%% Supplementary Figure S1
DEFS.figS1a_tci_Others = entry("image", osPath("Assaf\articleDataEllipse\SurabhiAll\AF\Dataset2_15_wavewidth_test\ProcessedVideos\N2\20240911\N2_20K_OMG10_1K_SNAKE_20240911-02_allFrames.png"),                                      0, [297 106 1052  763], "auto", "other a", 1, pxPerMmExp, []);
DEFS.figS1b_tci_Others = entry("image", osPath("Assaf\articleDataEllipse\SurabhiAll\AF\Dataset3_5_wurmuration_reservoir\ProcessedVideos\DR47\20230906\Experiment-448_allFrames.png"),                                                  0, [855 288  323  358], "auto", "other b", 1, pxPerMmExp, []);
DEFS.figS1c_tci_Others = entry("image", osPath("Assaf\articleDataEllipse\SurabhiAll\AF\Dataset3_5_wurmuration_reservoir\ProcessedVideos\JU1249\20230911\Experiment-450_allFrames.png"),                                                0, [808 280  347  358], "auto", "other c", 1, pxPerMmExp, []);
DEFS.figS1d_tci_Others = entry("image", osPath("Assaf\articleDataEllipse\SurabhiAll\AF\Dataset4_5_wurmuration_reservoir_exploratory\ProcessedVideos\N2\N2_mixculture_20230821\Experiment-444_allFrames.png"),                          0, [824 284  351  358], "auto", "other d", 1, pxPerMmExp, []);
DEFS.figS1e_tci_Others = entry("image", osPath("Assaf\articleDataEllipse\SurabhiAll\AF\Dataset4_5_wurmuration_reservoir_exploratory\ProcessedVideos\N2\N2_starved_20231010\Experiment-457_allFrames.png"),                             0, [806 246  349  426], "auto", "other e", 1, pxPerMmExp, []);
DEFS.figS1f_tci_Others = entry("image", osPath("Assaf\articleDataEllipse\SurabhiAll\AF\Dataset5_5_wurmuration_wavecorrection\ProcessedVideos\OMG2\20230109\Experiment-177_allFrames.png"),                                             0, [545 145  577  620], "auto", "other f", 1, pxPerMmExp, []);
DEFS.figS1g_tci_Others = entry("image", osPath("Assaf\articleDataEllipse\SurabhiAll\AF\Dataset9_9_wurmuration_freezedriedOP50\ProcessedVideos\DA609\20240215\New-01_allFrames.png"),                                                   0, [760 187  507  558], "auto", "other g", 1, pxPerMmExp, []);
DEFS.figS1h_tci_Others = entry("image", osPath("Assaf\articleDataEllipse\SurabhiAll\AF\Dataset9_9_wurmuration_freezedriedOP50\ProcessedVideos\OMG2\20240219\omg2 12k 9 CM-01_allFrames.png"),                                         0, [448 122  757  753], "auto", "other h", 1, pxPerMmExp, []);
DEFS.figS1i_tci_Others = entry("image", osPath("Assaf\articleDataEllipse\SurabhiAll\AF\Dataset13_5_wurmuration_fluorescent_exploratory\ProcessedVideos\DA609\20240419\DA609_10K+OMG2_1K_19_4_24-03.avi_allFrames.png"),               0, [734 263  612  411], "auto", "other i", 1, pxPerMmExp, []);

%% Supplementary Figure S3
DEFS.figS3e_tci_sensitivity = entry("image", osPath("Assaf\articleDataEllipse\TCISensitivity\AFA\DA609\af6_10_holes.png"),  0, [382  47 1097 1160], "auto", "sensitivity e", 1, pxPerMmExp,  []);
DEFS.figS3f_tci_sensitivity = entry("image", osPath("Assaf\articleDataEllipse\TCISensitivity\AFA\N2MIR\af6_10_holes.png"),  0, [255  47 1352 1157], "auto", "sensitivity f", 1, pxPerMmExp,  []);
DEFS.figS3g_tci_sensitivity = entry("image", osPath("Assaf\articleDataEllipse\TCISensitivity\AFA\N2Hole\af6_10_holes.png"), 0, [250  47 1364 1162], "auto", "sensitivity g", 1, pxPerMmExp,  []);
DEFS.figS3h_tci_sensitivity = entry("image", osPath("Assaf\articleDataEllipse\TCISensitivity\AFA\DA609\af1_60_holes.png"),  0, [382  47 1097 1160], "auto", "sensitivity h", 1, pxPerMmExp,  []);
DEFS.figS3i_tci_sensitivity = entry("image", osPath("Assaf\articleDataEllipse\TCISensitivity\AFA\N2MIR\af1_60_holes.png"),  0, [255  47 1352 1157], "auto", "sensitivity i", 1, pxPerMmExp,  []);
DEFS.figS3j_tci_sensitivity = entry("image", osPath("Assaf\articleDataEllipse\TCISensitivity\AFA\N2Hole\af1_60_holes.png"), 0, [250  47 1364 1162], "auto", "sensitivity j", 1, pxPerMmExp, []);
DEFS.figS3k_tci_sensitivity = entry("image", osPath("Assaf\articleDataEllipse\TCISensitivity\AFA\DA609\af6_30_holes.png"),  0, [382  47 1097 1160], "auto", "sensitivity k", 1, pxPerMmExp, []);
DEFS.figS3l_tci_sensitivity = entry("image", osPath("Assaf\articleDataEllipse\TCISensitivity\AFA\N2MIR\af6_30_holes.png"),  0, [255  47 1352 1157], "auto", "sensitivity l", 1, pxPerMmExp, []);
DEFS.figS3m_tci_sensitivity = entry("image", osPath("Assaf\articleDataEllipse\TCISensitivity\AFA\N2Hole\af6_30_holes.png"), 0, [250  47 1364 1162], "auto", "sensitivity m", 1, 30, []);

%% Supplementary Figure S5 — parameter sensitivity (a: composites at the largest-effect perturbations)
sensRoot = "Assaf\articleDataEllipse\paramsSensitivity\";
DEFS.figS5b_i_tci_default      = entry("image", osPath(sensRoot+"default\rep1\AF\default.rep1_allFrames.png"),                               0, "allFramesSimPanel", "auto", "default",            1, pxPerMmSim, []);
DEFS.figS5a_ii_tci_scent_low   = entry("image", osPath(sensRoot+"scentThreshold_minus20\rep1\AF\scentThreshold_minus20.rep1_allFrames.png"), 0, "allFramesSimPanel", "auto", "odor threshold -20%", 1, pxPerMmSim, []);
DEFS.figS5a_iii_tci_scent_high = entry("image", osPath(sensRoot+"scentThreshold_plus20\rep1\AF\scentThreshold_plus20.rep1_allFrames.png"),   0, "allFramesSimPanel", "auto", "odor threshold +20%", 1, pxPerMmSim, []);
DEFS.figS5a_iv_tci_ang_low     = entry("image", osPath(sensRoot+"directionality_minus20\rep1\AF\directionality_minus20.rep1_allFrames.png"), 0, "allFramesSimPanel", "auto", "angular noise -20%",  1, pxPerMmSim, []);
DEFS.figS5a_v_tci_ang_high     = entry("image", osPath(sensRoot+"directionality_plus20\rep1\AF\directionality_plus20.rep1_allFrames.png"),   0, "allFramesSimPanel", "auto", "angular noise +20%",  1, pxPerMmSim, []);


%% do the actual cropping
crops = pf.processImagesAndVideos(DEFS, RECTS);


%% ── local helper ──────────────────────────────────────────────────────────
function s = entry(type, src, frame, rect, saveAs, label, nStack, pxPerMm, hierarchy)
    s.type=type; s.src=src; s.frame=frame; s.rect=rect; s.saveAs=saveAs;
    s.label=label; s.nStack=nStack; s.pxPerMm=pxPerMm; s.hierarchy=hierarchy;
end