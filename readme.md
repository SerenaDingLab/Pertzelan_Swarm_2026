Wurmuration: code for "From Networks to Traveling Waves and Back"
=================================================================

MATLAB code for the simulations, video processing, statistics and figures
of:

Pertzelan, A., Sudevan, S., Ranjith, G. & Ding, S. S. From Networks to
Traveling Waves and Back: Re-emergent Patterns Across Collective Phases in
C. elegans. Manuscript under review (2026).

- Data (raw videos and TCIs): https://doi.org/10.5281/zenodo.[DATA DOI]
- This code as used in the paper: https://doi.org/10.5281/zenodo.[CODE DOI]
- License: MIT, see LICENSE
- Questions: please open an issue on GitHub


Requirements
------------

- MATLAB R2022a or later (developed and run with R2025b on Windows)
- Image Processing Toolbox
- Statistics and Machine Learning Toolbox
- Parallel Computing Toolbox, optional (without it, parfor loops run
  serially)
- CircStat for MATLAB (Berens 2009), for the alignment analysis:
  https://github.com/circstat/circstat-matlab

No special hardware is needed.


Installation
------------

Download or clone this repository, download CircStat, and add both to the
MATLAB path with their subfolders:

    addpath(genpath("path/to/Wurmuration_2026"))
    addpath(genpath("path/to/circstat-matlab"))

This takes a few minutes. The demo below needs nothing else. To rerun the
analyses of the paper, also get the data and set the paths (see Data and
Paths).


Demo: one simulation
--------------------

The model runs without any data:

    s = Sim();              % 1,500 agents in a 30 mm arena, PD = 12
    s.optimalDensity = 6;   % optional: the N2 setting (12 is npr-1)
    s.simName = "demo";
    s.vidFolder = "demo";
    s.run();                % shows the run and writes demo/demo.avi

The agents leave the reservoir as a branching network, form a wave at the
food patch, and the wave advances across the patch as the agents consume
it (compare Fig. 2c). The run stops when the far end of the patch is half
eaten, after 10 to 30 minutes on a desktop computer.


Reproducing the paper
---------------------

Run three scripts in this order:

1. aa_dataGeneration.m runs all simulations and turns all experimental and
   simulated videos into TCIs and metrics. Its sections can be run one at
   a time. Running all of it takes several days on parallel workers and
   overwrites existing processed files.
2. aa_analysis.m makes the figure panels and writes
   manuscript_statistics.csv, every statistic reported in the paper (the
   source of Supplementary Tables 1, 2 and 4 and Supplementary Data 1), in
   one seeded run (rng(0)).
3. aa_sourceData.m writes Source_Data.xlsx (the values plotted in each
   figure) and Supplementary_Data_1.xlsx (the full table of statistics),
   and checks the values it recomputes against manuscript_statistics.csv.
   Run it after aa_analysis.m in the same session, or on its own.

aa_images_and_videos_panels.m, called from aa_analysis.m, crops and exports
the image panels.

The simulations are stochastic, so a rerun of aa_dataGeneration.m gives
new replicates. The values per replicate behind the paper are in its
Source Data file.


Data
----

The raw videos and the TCIs of the main N2 and npr-1 dataset are on Zenodo
(link above). Two annotation files the analysis reads are in this
repository: videoData.mat (food patch outlines) and
wavesSpeedsAnnotations.mat (start and end positions of each wave). The
values plotted in each figure are in the paper's Source Data file, and
every reported statistic is in its Supplementary Data 1.


Paths
-----

DataManager.m builds every path with osPath, from a path relative to a
root: Path.DATA for processed data and simulation outputs, and
Path.FINAL_DATASETS for the raw videos. Set these roots for your computer
in Path.m and osPath.m (in utils), and place the Zenodo data in the
folders listed at the top of DataManager.m. Folders whose names contain
"Surabhi" hold the experimental data.


Where each figure comes from
----------------------------

- Image panels (Fig. 1, Fig. 2c and d, Fig. 4d, Fig. 5c, Supplementary
  Figs 2 and 6): aa_images_and_videos_panels.m
- Fig. 2a(ii): Sim.switchProbabilities
- Fig. 2b and Supplementary Movie 3: DataManager.m with SimCloseup.m
- Fig. 3a and b: SimAnalyzerElongation.m
- Fig. 3c to e: the leave-one-out simulations in aa_dataGeneration.m (3e
  with SimDynamicNetworksAnalyzer.m)
- Fig. 4a and c: StrainComparison.m
- Fig. 4b: WaveProperties.m
- Fig. 5a: StrainDataset.m
- Fig. 5b and Supplementary Fig. 5: SensitivityAnalysis.m
- Supplementary Fig. 1: StrainComparison.m and WaveProperties.m
- Supplementary Fig. 4: NetworkReemergence.m
- Supplementary Figs 7 and 9: StrainComparison.m
- Supplementary Fig. 8: TCISensitivity.m
- Supplementary Tables 1, 2 and 4: manuscript_statistics.csv
- Effective speed and bout durations (Supplementary Methods):
  tabulateEffectiveMotility.m
- Other supplementary movies: DataManager.m and
  aa_images_and_videos_panels.m


Files
-----

Simulation

- Sim.m: the agent-based model (body elongation, roaming-dwelling
  switching, PD navigation, food chemotaxis, food consumption).
- SimCloseup.m: records a close-up window of a running simulation.
- SimAnalyzerElongation.m: pairwise interactions of elongated and round
  agents.
- SimDynamicNetworksAnalyzer.m: simulations without food chemotaxis.
- NetworkReemergence.m: the control without a network phase, in which the
  wave starts from a structureless front.
- SensitivityAnalysis.m: ±20% perturbations of each parameter, one at a
  time.
- tabulateEffectiveMotility.m: effective speed and bout durations from the
  switching rule.

TCIs and metrics, for experiments and simulations alike

- AllFrames.m: builds the TCI (temporal composite imprint) of a video.
- AllFramesAnalyzer.m: coverage geometry metrics (large hole area, TCI
  bulkiness) and the wave phase boundaries from a TCI.
- WaveProperties.m: wave masks, wave speed and wave bulkiness, and the
  front kinematics.
- TCISensitivity.m: coverage geometry metrics across TCI pipeline
  settings.

Comparison and statistics

- StrainDataset.m: the metrics of all replicates of one strain or
  simulation set.
- StrainComparison.m: N2 against npr-1, in experiments and in simulations.
- StatisticsLogger.m: logs every reported statistic to
  manuscript_statistics.csv.

Annotation of the experimental videos

- GUIforRegionMarking.m: marks the food patch outline (videoData.mat).
- WavesSpeedGUI.m: marks the start and end positions of the wave, for the
  experimental wave speed (wavesSpeedsAnnotations.mat).

Infrastructure

- DataManager.m: data paths, bulk data generation and the supplementary
  movies.
- utils: helper functions, among them osPath and Path (paths),
  DatasetProcessor (batch processing of folders), ImageFolderReader and
  FlatFieldCorrector (reading and flat-field correcting frames),
  maxInscribedDisk (the maximal inscribed disk behind both bulkiness
  metrics), permTest (permutation tests) and the plotting helpers.


Names in the code
-----------------

Some names in the code predate the terms of the paper:

- DA609 is the npr-1 strain, npr-1(ad609). In the simulations, the N2 and
  DA609 sets are the PD = 6 and PD = 12 sets.
- optimalDensity (Sim.m) is PD, the preferred local density;
  directionality is the angular noise (±45° by default).
- MIR, the maximal inscribed radius, is TCI bulkiness; waveMeanMIRs is
  wave bulkiness.
- largeHoleArea5 is large hole area (the fifth-largest hole).
- waveSpeedManual is the wave speed from annotated positions
  (experiments), waveSpeedTotal the automated estimate (simulations).
- Network metrics are the coverage geometry metrics.
- Faked datasets (fakedDataset, createFakedDataset) are simulated datasets
  with the structure of the experimental one.
- AF and AFA files hold an AllFrames object (a TCI) and an
  AllFramesAnalyzer object (its metrics).


Citation
--------

If you use this code, please cite the paper above. The alignment analysis
uses CircStat: Berens, P. CircStat: a MATLAB toolbox for circular
statistics. J. Stat. Softw. 31, 1-21 (2009).
