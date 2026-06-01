clear all; close all; tic;
% addpath(genpath(pwd));
dm = DataManager();

%% Surabhi's AF, AFA
%dm.generatAFs(dm.VID_SURABHI,dm.AF_SURABHI);
%dm.generateAFAs(dm.AF_SURABHI,dm.AFA_SURABHI);
dm.generatAFs(dm.VID_SURABHI_ALL,dm.AF_SURABHI_ALL);
dm.generateAFAs(dm.AF_SURABHI_ALL,dm.AFA_SURABHI_ALL);

%% faked dataset
dm.createFakedDataset();
popSizes = [700,700, 700, 700,...
    1000, 1000, 1000, 1000,...
    1500, 1500, 1500, 1500, 1500, ...
    2000, ...
    4000, 4000, ...
    5000, 5000, 5000, 5000];
dm.createFakedDataset([], "nWorms", popSizes);
aspectRatios = [2, 2, 2, 2,...
    3, 3, 3, 3, 3, ...
    10, 10, 10, 10, ...
    20, 20, ...
    80, 80, 100, 100, 100];
dm.createFakedDataset([], "nWormsCoords", aspectRatios);

%% OD gradient
dm.generateDensityGrad(1500);
dm.generateNWormsGrad();
dm.generateAspectRatioGrad(1500);
dm.generateCollectiveFeedingEfficiencyGrad(1500); % todo remove all the 1500's from everywhere. should use the default

%% roaming dwelling gradient
dm.generateRoamingDwellingGrad(1500);

%% elongation analysis
sae = SimAnalyzerElongation();
sae.generateElongatedRoundComparison();

sae = SimAnalyzerElongation(false,false);
sae.createVideos();
sae.generateVDs();

sae = SimAnalyzerElongation(true,false); % round
sae.createVideos();
sae.generateVDs();

%% no optimal density
dm.generateNoOD();

%% dynamic networks
sdna = SimDynamicNetworksAnalyzer(1500);
sdna.createDatasets();
sdna.createFakedAFs();
dm.refreshAllAFAs(dm.ROOT_DYNAMIC_NETWORKS+"\"+"1500"); %todo better

sdna = SimDynamicNetworksAnalyzer(5000);
sdna.createDatasets();
sdna.createFakedAFs();
dm.refreshAllAFAs(dm.ROOT_DYNAMIC_NETWORKS+"\"+"5000"); %todo better


sdna = SimDynamicNetworksAnalyzer();
sdna.createDatasets();
sdna.createFakedAFs();
dm.refreshAllAFAs(dm.ROOT_DYNAMIC_NETWORKS+"\"+"20000"); %todo better

%% supplementary videos: S1: exp/sim comparison, S2: no-factors 
dm.generateSuppVideos();

%% TCI sensitivity
TCISensitivity.generate();

%% wave screanshots
afN2Path = osPath("Assaf\articleDataEllipse\Surabhi\AF\N2\20240815\N2_20K+OMG10_1K_15_8_24-03af.mat");
afaN2 = AllFramesAnalyzer(afN2Path);
wp = afaN2.wp;
disp(wp.afa.waveStartFrame+"-"+wp.afa.waveEndFrame);
fIdx = floor(wp.afa.waveStartFrame+(wp.afa.waveEndFrame-wp.afa.waveStartFrame)/2);
wp.plotFrame(fIdx+5);
saveas(gcf, dm.WAVES_EXAMPLES+"\N2.png");

afDA609Path = osPath("Assaf\articleDataEllipse\Surabhi\AF\DA609\20240426\DA609_8K_OMG2_14K_20240426_01af.mat");
afaDA609 = AllFramesAnalyzer(afDA609Path,[],[],[],true);
wp = afaDA609.wp;
disp(wp.afa.waveStartFrame+"-"+wp.afa.waveEndFrame);
fIdx = floor(wp.afa.waveStartFrame+(wp.afa.waveEndFrame-wp.afa.waveStartFrame)/2);
wp.plotFrame(fIdx-10);
saveas(gcf, dm.WAVES_EXAMPLES+"\DA609.png");

%%refresh AFAs
% dm.refreshAllAFAs(osPath("Assaf\articleData\gradDensities\7500"));
% dm.refreshAllAFAs();
% dm.generateAFA(osPath("Assaf\articleData\gradDensities\7500\AF\nWorms.7500.optimalDensity.6af.mat"),"",0);
