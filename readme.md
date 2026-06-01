# Wurmuration: Code for "From Networks to Traveling Waves and Back"

This repository contains the MATLAB code used to generate all simulations, data processing pipelines, and figures in:

> Pertzelan A., Sudevan S., Ding S.S. (2025). From Networks to Traveling Waves and Back: Cryptic Pattern Persistence Across Phases in *C. elegans*.

---

## System requirements

- **MATLAB** R2019b or later (required for `arguments` blocks and `tiledlayout`)
- **Toolboxes:**
  - Image Processing Toolbox (TCI generation, morphological operations, region analysis)
  - Statistics and Machine Learning Toolbox (Otsu thresholding, correlation, linear models)
  - Parallel Computing Toolbox (optional; `parfor` loops fall back to serial execution if absent)
- **Third-party MATLAB package:**
  - [CircStat2012a](https://github.com/circstat/circstat-matlab) (Berens 2009) — required for nematic alignment analysis (`circ_dist`)

Tested on MATLAB R2022b (Windows 10/11) and R2023a (Linux). No non-standard hardware required. Simulation of a single parameter set (~1,500 agents, default duration) takes approximately 10–30 minutes on a standard desktop CPU; full dataset generation using parallel workers requires several days.

---

## Installation

Clone or download this repository. Add the root folder (and subfolders) to the MATLAB path:

```matlab
addpath(genpath('/path/to/this/repo'))
```

**Path configuration.** All file paths are managed through the `osPath()` utility and a `Path` enum (not included in this repository). Before running any analysis, update the base data paths in `DataManager.m` to reflect your local directory structure. The constants at the top of `DataManager.m` define all root folders for experimental data, simulation outputs, and analysis results.

---

## Data availability

Experimental videos and processed datasets are deposited at Zenodo: [DOI to be inserted upon publication]. Download and extract to the directories referenced in `DataManager.m`.

---

## Reproducing the analyses

Two entry-point scripts orchestrate the full pipeline:

| Script | Purpose |
|--------|---------|
| `aa_dataGeneration.m` | Run all simulations and process all experimental and simulated data. Run once before analysis. |
| `aa_analysis.m` | Generate all figures and statistical outputs reported in the manuscript. |
| `aa_images_and_videos_panels.m` | Crop and export image and video panels (called from `aa_analysis.m`). |

Run `aa_dataGeneration.m` first. This script is structured sequentially; individual sections can be run independently if partial data already exists. **Note:** full data generation requires access to the raw experimental videos deposited on Zenodo and will overwrite existing processed files if run in full.

---

## Repository structure

### Simulation

| File | Description |
|------|-------------|
| `Sim.m` | Agent-based model. Implements body geometry, roaming–dwelling switching, preferred-density navigation, food chemotaxis, and food consumption. Fully self-contained; can be run independently of experimental data. |
| `SimAnalyzerElongation.m` | Generates and analyses pairwise interaction events for the elongated vs. round body shape comparison (Fig. 2d). |
| `SimDynamicNetworksAnalyzer.m` | Generates and visualises dynamic network simulations without food (Fig. 2g). |
| `SimGradAnalyzer.m` | Loads AFA files from simulation gradient sweeps and produces gradient plots. |

### Experimental and simulation data processing

| File | Description |
|------|-------------|
| `AllFrames.m` | Generates the Temporal Composite Image (TCI) from a video or image sequence. |
| `AllFramesAnalyzer.m` | Extracts network metrics (hole segmentation, TCI bulkiness, wave boundaries) from a TCI. |
| `WaveProperties.m` | Extracts per-frame wave metrics (speed, bulkiness, width, centerline) from video frames during the wave phase. |

### Comparative analysis

| File | Description |
|------|-------------|
| `StrainDataset.m` | Aggregates all AFA files for a single strain into per-experiment summary statistics and wave property time series. |
| `StrainComparison.m` | Compares N2 and DA609 datasets; produces violin plots, scatter plots, and merged hole-rank matrices. |
| `TCISensitivity.m` | Generates and plots TCI pipeline sensitivity results (Supplementary Fig. S3). |

### Annotation GUIs

| File | Description |
|------|-------------|
| `GUIforRegionMarking.m` | GUI for manually annotating food patch boundaries on experimental videos. Outputs saved to `videoData.mat`. |
| `WavesSpeedGUI.m` | GUI for manually annotating wave start/end coordinates for speed calculation. Outputs saved to `wavesSpeedsAnnotations.mat`. |

### Infrastructure

| File | Description |
|------|-------------|
| `DataManager.m` | Defines all data paths and orchestrates bulk data generation across experimental and simulation datasets. |
| `StatisticsLogger.m` | Centralized logging of all statistical results reported in the manuscript to `manuscript_statistics.mat` / `manuscript_statistics.csv`. |

---

## Custom utility functions

The following utility functions are called throughout the codebase but are part of a separate internal library not included here. Their purpose is indicated by name:

- `osPath()` — normalises file paths across operating systems
- `dispi()` — displays progress messages at specified intervals
- `saveparfor()` — thread-safe save inside `parfor` loops
- `DatasetProcessor` — recursively processes folders of data files
- `ImageFolderReader`, `FlatFieldCorrector` — low-level video/image reading and illumination correction
- `maxInscribedDisk()` — computes the largest inscribed disk of a binary mask (used for TCI bulkiness and wave bulkiness)
- `residualBimSimple()` — computes a bimodality score from a local residual map
- `permTest()` — two-sample permutation test
- `drawViolinGroup()`, `drawSigBracket()` — violin plot rendering and significance brackets
- `PanelFormatter` — figure export and panel labelling for manuscript figures

These functions are available from the corresponding author upon request.

---

## Citation

If you use this code, please cite the manuscript above and the CircStat toolbox if the nematic alignment analysis is used:

> Berens P. (2009). CircStat: A MATLAB toolbox for circular statistics. *Journal of Statistical Software*, 31(10).

---

## License

MIT License. See `LICENSE` for details.