classdef DataManager < handle
    properties (Constant)
        %rootArticleData = "Assaf\articleData\";
        rootArticleData = "Assaf\articleDataEllipse\";
        
        VID_SURABHI = osPath("Surabhi\AxioZoom\Dataset1_15_wurmuration\ProcessedVideos\BRIGHTFIELD_TIFF", Path.FINAL_DATASETS);
        AF_SURABHI  = osPath(DataManager.rootArticleData+"Surabhi\AF",  Path.DATA);
        AFA_SURABHI = osPath(DataManager.rootArticleData+"Surabhi\AFA", Path.DATA);
        
        VID_SURABHI_ALL = osPath("Surabhi\AxioZoom", Path.FINAL_DATASETS);
        AF_SURABHI_ALL  = osPath(DataManager.rootArticleData+"SurabhiAll\AF",  Path.DATA);
        AFA_SURABHI_ALL = osPath(DataManager.rootArticleData+"SurabhiAll\AFA", Path.DATA);
        
        ROOT_FAKED_DATASET = osPath(DataManager.rootArticleData+"fakedDataset", Path.DATA);
        ROOT_FAKED_DATASET_VAR_POP_SIZE = osPath(DataManager.rootArticleData+"fakedDatasetnWorms", Path.DATA);
        ROOT_FAKED_DATASET_VAR_ASPECT_RATIO = osPath(DataManager.rootArticleData+"fakedDatasetnWormsCoords", Path.DATA);
        
        ROOT_GRAD_DENSITY = osPath(DataManager.rootArticleData+"gradDensities", Path.DATA);
        ROOT_GRAD_DENSITY_ROAMING_ONLY = osPath(DataManager.rootArticleData+"gradDensitiesRoaming", Path.DATA);
        ROOT_GRAD_DENSITY_FOOD = osPath(DataManager.rootArticleData+"gradDensitiesFood", Path.DATA);
        
        ROOT_GRAD_N_WORMS = osPath(DataManager.rootArticleData+"gradNWorms", Path.DATA);
        ROOT_GRAD_ROAMING_DWELLING = osPath(DataManager.rootArticleData+"gradRoamingDwelling", Path.DATA);
        
        ROOT_GRAD_DENSITY_ROAMING = osPath(DataManager.rootArticleData+"gradDensitiesRoaming", Path.DATA);
        
        ROOT_GRAD_ASPECT_RATIO = osPath(DataManager.rootArticleData+"gradAspectRatios", Path.DATA);
        
        ROOT_GRAD_FEEDING_EFF = osPath(DataManager.rootArticleData+"gradFeedingEffs", Path.DATA);
        
        ROOT_ELONGATION = osPath(DataManager.rootArticleData+"SimElongation");
        
        ROOT_DYNAMIC_NETWORKS = osPath(DataManager.rootArticleData+"simDynamicNetworks");
        ROOT_NO_OD = osPath(DataManager.rootArticleData+"simNoOD");
        ROOT_DISTANT_RESV = osPath(DataManager.rootArticleData+"simNoOD");
        
        ROOT_SENSITIVITY = osPath(DataManager.rootArticleData+"paramsSensitivity", Path.DATA);
        
        ROOT_TCI_SENSITIVITY_AF  = osPath(DataManager.rootArticleData+"TCISensitivity\AF",  Path.DATA);
        ROOT_TCI_SENSITIVITY_AFA = osPath(DataManager.rootArticleData+"TCISensitivity\AFA", Path.DATA);
        
        %ROOT_START_ON_FOOD = osPath(DataManager.rootArticleData+"simStartOnFood");
        ROOT_INIT_CONTROLS = osPath(DataManager.rootArticleData+"simInitControls");
        ROOT_TAGGED = osPath(DataManager.rootArticleData+"tagged");
        ROOT_CLOSEUP_N2_SIM = DataManager.ROOT_TAGGED+"\full_N2_closeupFrames";
        ROOT_CLOSEUP_N2_EXP = osPath("Surabhi\AxioZoom\Dataset1_15_wurmuration\ProcessedVideos\BRIGHTFIELD_TIFF\N2\20240510\N2_20K+OMG10_1K_10_5_24-01",Path.FINAL_DATASETS);
        
        WAVES_EXAMPLES = osPath(DataManager.rootArticleData+"wavesExamples", Path.DATA);
        % The three representative cases used in pipeline-sensitivity figures.
        % Order: DA609 (normal), N2 with large holes, N2 with large MIR.
        TCI_SENSITIVITY_CASE_NAMES = ["DA609", "N2MIR", "N2Hole"];
        TCI_SENSITIVITY_CASE_LABELS = ["npr-1", "N2 (high TCI bulkiness)", "N2 (high large hole area)"];    end
    properties
        isForceNew = false;
    end
    
    methods
        function obj = DataManager()
        end
        
        function generateAFs(obj,rootVidsOrTifs, rootAF)
            % try both tifs and avi's
            DatasetProcessor.createProcessedDataset(rootVidsOrTifs, rootAF,"",@obj.generateAF);
            DatasetProcessor.createProcessedDataset(rootVidsOrTifs, rootAF,".avi",@obj.generateAF);
        end
        function generateAFAs(obj,rootAFs, rootAFAs) % manual annotations
            dp = DatasetProcessor();
            dp.createProcessedDataset(rootAFs, rootAFAs, ".mat",@obj.generateAFA);
        end
        function refreshAllAFAs(obj, rootFolder)
            if nargin < 2 || isempty(rootFolder)
                rootFolder = osPath(obj.rootArticleData);
            end
            allDirs = dir(fullfile(rootFolder, "**"));
            
            for k = 1:numel(allDirs)
                % Skip non-folders and "." ".."
                if ~allDirs(k).isdir || startsWith(allDirs(k).name, ".")
                    continue
                end
                
                if allDirs(k).name == "AF"
                    afPath = fullfile(allDirs(k).folder, "AF");
                    afaPath = fullfile(allDirs(k).folder, "AFA");
                    obj.generateAFAs(afPath, afaPath);
                end
            end
        end
        function refreshAFAPlots(obj, rootFolder)
            % refreshAFAPlots(obj, rootFolder)
            % Scan rootFolder (and subfolders) for *afa.mat files. For each:
            %  - load 'afa'
            %  - if afa.foodMask non-empty and (not in "Surabhi" folder OR manual annotation exists)
            %    -> call afa.plotOverlayRegions(), save figure as <file>_holes.png
            %
            % If rootFolder omitted or empty, uses pwd.
            
            if nargin < 2 || isempty(rootFolder)
                rootFolder = osPath(obj.rootArticleData);
            end
            rootFolder = string(rootFolder);
            
            % Find files recursively (requires recent MATLAB supporting '**')
            files = dir(fullfile(rootFolder, '**', '*afa.mat'));
            if isempty(files)
                disp("No *afa.mat files found under " + rootFolder);
                return
            end
            
            parfor k = 1:numel(files)
                filePath = fullfile(files(k).folder, files(k).name);
                pathToDisp = filePath; % message-friendly path
                dispi(k,1,numel(files), "afa plot",pathToDisp);
                % Load only the 'afa' variable (defensive)
                try
                    S = load(filePath, 'afa');
                catch ME
                    disp("failed to load " + pathToDisp + ": " + ME.message);
                    continue
                end
                
                if ~isfield(S, 'afa') || isempty(S.afa)
                    disp("not saved: no variable 'afa' in " + pathToDisp);
                    continue
                end
                afa = S.afa;
                
                % Check foodMask field existence / emptiness
                hasFoodMask = isprop(afa, "foodMask") && ~isempty(afa.foodMask);
                if ~hasFoodMask
                    disp("not saved: empty foodMask for AFA from " + pathToDisp);
                    continue
                end
                
                % Check Surabhi + manual annotation condition
                folderPath = files(k).folder;
                hasManual = isprop(afa, "waveStartFrameManual") && ~isempty(afa.waveStartFrameManual);
                if contains(folderPath, "Surabhi") && ~hasManual
                    disp("not saved: Surabhi without manual annotation for AFA from " + pathToDisp);
                    continue
                end
                
                % Plot and save (protect with try/catch so one bad file does not stop the run)
                try
                    afa.plotOverlayRegions();
                    
                    [folder, name, ~] = fileparts(filePath);
                    name = extractBefore(name, find(name=='_', 1, "last"));
                    outFile = fullfile(folder, name + "_holes.png");
                    saveas(gcf, char(outFile));
                    close(gcf);
                    
                    disp("!!! successfully saved AFA from " + pathToDisp);
                catch ME
                    % ensure we close the figure if it exists
                    if ~isempty(get(0, 'CurrentFigure'))
                        try close(gcf); catch, end
                    end
                    disp("failed to plot/save AFA for " + pathToDisp + ": " + ME.message);
                    continue
                end
            end
        end
        
        %% faked dataset
        function createFakedDataset(obj, nWorms, gradPropName, gradPropVals)
            if nargin < 2 || isempty(nWorms)
                nWorms = 1500;
            end
            
            hasProperty = nargin >= 3 && ~isempty(gradPropName);
            hasVals     = nargin >= 4 && ~isempty(gradPropVals);
            
            parfor i = 1:20
                % For N2: pass propertyValue only if valsArray provided
                if hasProperty && hasVals
                    % assume valsArray has at least 20 elements (or check beforehand)
                    obj.copyAndRun(i, "N2", 6, nWorms, gradPropName, gradPropVals(i));
                elseif hasProperty
                    obj.copyAndRun(i, "N2", 6, nWorms, gradPropName);
                else
                    obj.copyAndRun(i, "N2", 6, nWorms);
                end
                
                % For DA609: pass propertyName (if provided) but NOT a propertyValue
                if hasProperty
                    obj.copyAndRun(i, "DA609", 12, nWorms, gradPropName);
                else
                    obj.copyAndRun(i, "DA609", 12, nWorms);
                end
            end
        end
        
        
        function copyAndRun(obj, i, strain, od, nWorms, gradPropName, gradPropVal)
            % copyAndRun must be visible to parfor
            % parameters:
            %   propertyName (optional) - string scalar or char
            %   propertyValue (optional) - value to set on Sim as s.(propertyName)
            
            s = Sim();
            s.optimalDensity = od;
            s.nWorms = nWorms;
            s.simName = "od" + s.optimalDensity + "_" + i;
            
            % === build rootPath: concatenate propertyName into the root folder name itself ===
            rootPath = obj.ROOT_FAKED_DATASET;          % ensure string type
            if nargin >= 6 && ~isempty(gradPropName)
                rootPath = rootPath + gradPropName;
            end
            
            % === optionally assign the property to the Sim object ===
            if nargin >= 7 && ~isempty(gradPropName)
                % only set if a propertyValue was actually passed
                s.(gradPropName) = gradPropVal;
            end
            
            % === construct other paths (use filesep for portability) ===
            fs = string(filesep);
            s.vidFolder = rootPath + fs + strain + fs + string(i) + fs;
            afPath  = rootPath + fs + "AF"  + fs + strain + fs + string(i) + fs;
            afaPath = rootPath + fs + "AFA" + fs + strain + fs + string(i) + fs;
            
            obj.runAndProcessSim(s, s.vidFolder, afPath, afaPath, obj.isForceNew);
        end
        %% gradients
        % function generateDensityGrad(obj, nWorms)
        %     if nargin < 2
        %         nWorms = 1500;
        %     end
        %     sBase = Sim();
        %     sBase.nWorms = nWorms;
        %     sBase.simName = "nWorms."+nWorms;
        %     sBase.dispFood = false;
        %     sBase.dispVis = false;
        %     %densities = 2:14;
        %     densities = [2:14, 16, 20, 24, 32];
        %     %densities = [16, 20, 24, 32];
        %
        %     %densities = 2:4;
        %     obj.generateSimGrad(obj.ROOT_GRAD_DENSITY+"/"+nWorms, sBase, "optimalDensity", densities);
        % end
        %
        function generateNWormsGrad(obj)
            sBase = Sim();
            sBase.simName = "sim.fakedParam";
            sBase.dispFood = false;
            sBase.dispVis = false;
            nsWorms = [500, 1000, 1500, 2000, 3000, 4000, 5000, 7500, 10000, 15000, 20000];
            obj.generateSimGrad(obj.ROOT_GRAD_N_WORMS, sBase, "nWorms", nsWorms);
        end
        % function generateAspectRatioGrad(obj, nWorms)
        %     if nargin < 2
        %         nWorms = 1500;
        %     end
        %     sBase = Sim();
        %     sBase.nWorms = nWorms;
        %     sBase.simName = "nWorms."+nWorms;
        %     sBase.foodDistFromRsv = 1; % todo default?
        %     sBase.dispFood = false;
        %     sBase.dispVis = false;
        %     aspectRatios = [2,3,5,10,20,40,80, 160];
        %     obj.generateSimGrad(obj.ROOT_GRAD_ASPECT_RATIO+"/"+nWorms, sBase, "nWormsCoords", aspectRatios);
        % end
        % function generateCollectiveFeedingEfficiencyGrad(obj, nWorms)
        %     if nargin < 2 % todo: all grads into function. remove defaults
        %         nWorms = 1500;
        %     end
        %     sBase = Sim();
        %     sBase.nWorms = nWorms;
        %     sBase.simName = "nWorms."+nWorms;
        %     sBase.foodDistFromRsv = 1; % todo default?
        %     sBase.dispFood = false;
        %     sBase.dispVis = false;
        %     feedingEffs = [0.0001, 0.01, 0.1, 0.15, 0.2, 0.4, 0.7, 1];
        %     sBase.optimalDensity = 6;
        %     obj.generateSimGrad(obj.ROOT_GRAD_FEEDING_EFF+"/N2", sBase, "collectiveFeedingEfficiency", feedingEffs);
        %     sBase.optimalDensity = 12;
        %     obj.generateSimGrad(obj.ROOT_GRAD_FEEDING_EFF+"/DA609", sBase, "collectiveFeedingEfficiency", feedingEffs);
        % end
        %
        function generateDensityRoamingGrad(obj, nWorms)
            if nargin < 2
                nWorms = 1500;
            end
            sBase = Sim();
            sBase.nWorms = nWorms;
            sBase.simName = "nWorms."+nWorms;
            sBase.dispFood = false;
            sBase.dispVis = false;
            sBase.avgRoamingSteps = inf;
            sBase.avgDwellingSteps = eps;
            densities = 5:14;
            obj.generateSimGrad(obj.ROOT_GRAD_DENSITY_ROAMING_ONLY+"/"+nWorms, sBase, "optimalDensity", densities);
        end
        function generateDensityOnFoodGrad(obj, nWorms)
            if nargin < 2
                nWorms = 1500;
            end
            sBase = Sim();
            sBase.nWorms = nWorms;
            sBase.simName = "nWorms."+nWorms;
            sBase.dispFood = false;
            sBase.dispVis = false;
            densities = 5:14;
            foods = [0.998, 0.999, 0.9992, 0.9999, 0.9997];
            obj.generateSimGrad(obj.ROOT_GRAD_DENSITY_FOOD+"/"+nWorms, sBase, ...
                "optimalDensity", densities, "foodConsumptionRate", foods, true);
        end
        function generateDensityOnRoamingGrad(obj, nWorms)
            if nargin < 2
                nWorms = 1500;
            end
            sBase = Sim();
            sBase.nWorms = nWorms;
            sBase.simName = "nWorms."+nWorms;
            sBase.dispFood = false;
            sBase.dispVis = false;
            densities = 5:14;
            roaming = [1e20,   300, 200 ,100, 50,  25,  10]; %default 50
            obj.generateSimGrad(obj.ROOT_GRAD_DENSITY_ROAMING+"/"+nWorms, sBase, ...
                "optimalDensity", densities, "avgRoamingSteps", roaming, true);
        end
        function generateRoamingDwellingGrad(obj, nWorms)
            if nargin < 2
                nWorms = 1500;
            end
            sBase = Sim();
            sBase.nWorms = nWorms;
            sBase.simName = "nWorms."+nWorms;
            sBase.dispFood = false;
            sBase.dispVis = false;
            % roaming = [1e20,   300, 200 ,100, 50,  25,  10]; %default 50
            % dwelling = [1e-20, 10,  25,  50,  100, 200, 300]; % defauplt 100
            roaming = [1e20, 1000, 500, 300, 250, 200, 150, 100, 75, 50, 35, 25, 15, 10, 5]; %default 50
            dwelling = [1e-20, 5, 10, 15, 25, 35, 50, 75, 100, 150, 200, 250, 300, 500, 1000]; % defauplt 100
            obj.generateSimGrad(obj.ROOT_GRAD_ROAMING_DWELLING+"/"+nWorms, sBase, ...
                "avgRoamingSteps", roaming, "avgDwellingSteps", dwelling, false);
        end
        
        function generateSensitivityReplicates(obj, nWorms, nReps)
            if nargin < 2, nWorms = 1500; end
            if nargin < 3, nReps  = 10;   end
            names    = ["nWormsCoords", "avgRoamingSteps", "avgDwellingSteps", ...
                "scentThreshold", "directionality", "collectiveFeedingEfficiency"];
            defaults = [20, 50, 100, 0.4, 2*pi*(45/360), 0.2];
            
            % conditions: shared default (control) + -20% and +20% per parameter
            condName  = "default";  condParam = "";  condValue = NaN;
            for i = 1:numel(names)
                condName(end+1) = names(i)+"_minus20"; condParam(end+1) = names(i); condValue(end+1) = defaults(i)*0.8;
                condName(end+1) = names(i)+"_plus20";  condParam(end+1) = names(i); condValue(end+1) = defaults(i)*1.2;
            end
            
            % flatten (condition x replicate) into one list for a single, saturated parfor
            nCond    = numel(condName);
            runCond  = repelem(condName,  nReps);
            runParam = repelem(condParam, nReps);
            runValue = repelem(condValue, nReps);
            runRep   = repmat(1:nReps, 1, nCond);
            root     = obj.ROOT_SENSITIVITY;
            
            %parfor k = 1:numel(runCond)
            parfor k = 1:numel(runCond)
                repRoot = root + "/" + runCond(k) + "/rep" + runRep(k);
                afaFile = repRoot + "/AFA/" + runCond(k) + ".rep" + runRep(k) + "_afa.mat";
                if isfile(afaFile)
                    continue   % migrated rep or prior run: skip the whole sim+AF+AFA call
                end
                s = Sim();
                s.nWorms    = nWorms;
                s.dispFood  = false;
                s.dispVis   = false;
                s.vidFolder = repRoot + "/videos/";
                if strlength(runParam(k)) > 0
                    s.(runParam(k)) = runValue(k);
                end
                s.simName = runCond(k) + ".rep" + runRep(k);
                try
                    obj.runAndProcessSim(s, s.vidFolder, repRoot+"/AF/", repRoot+"/AFA/", false);
                catch
                    obj.runAndProcessSim(s, s.vidFolder, repRoot+"/AF/", repRoot+"/AFA/", true);
                end
            end
        end
        function generateCornerReplicates(obj, nWorms, nReps, corner)
            % Single combined-perturbation "corner" as a bottom-line interaction test.
            % Every free parameter is set +/-20% in the direction that, summed across the
            % metric panel, moves overall pattern intensity to its extreme:
            %   corner "high" -> all parameters aligned to the larger summed deviation
            %   corner "low"  -> the mirror
            % Directions come from the stage-1 single-parameter deviations (Group1Mean).
            if nargin < 2, nWorms = 1500; end
            if nargin < 3, nReps  = 20;   end
            
            names   = ["nWormsCoords", "avgRoamingSteps", "avgDwellingSteps", ...
                "scentThreshold", "directionality", "collectiveFeedingEfficiency"];
            metrics = ["largeHoleArea5", "MIR", "waveSpeedTotal", "waveMeanMIRs"];
            
            sBase = Sim();
            sBase.nWorms   = nWorms;
            sBase.dispFood = false;
            sBase.dispVis  = false;
            
            factors  = obj.cornerFactors(names, metrics, corner);
            condName = "corner_" + corner;
            root     = obj.ROOT_SENSITIVITY;
            
            parfor k = 1:nReps
                repRoot = root + "/" + condName + "/rep" + k;
                afaFile = repRoot + "/AFA/" + condName + ".rep" + k + "_afa.mat";
                if isfile(afaFile)
                    continue
                end
                s = copy(sBase);
                s.vidFolder = repRoot + "/videos/";
                for i = 1:numel(names)
                    s.(names(i)) = sBase.(names(i)) * factors(i);
                end
                s.simName = condName + ".rep" + k;
                try
                    obj.runAndProcessSim(s, s.vidFolder, repRoot+"/AF/", repRoot+"/AFA/", false);
                catch
                    obj.runAndProcessSim(s, s.vidFolder, repRoot+"/AF/", repRoot+"/AFA/", true);
                end
            end
            disp("corner done: " + condName + " (" + strjoin(names + "=" + factors, ", ") + ")");
        end
        %% no optimal denstiy - trivial special case
        function generateNoOD(obj)
            s = Sim(); % todo path, af + plot
            s.isNoDensity = true;
            s.simName = "noOptimalDensity";
            s.vidFolder=obj.ROOT_NO_OD;
            parfor i=1 % an ugly way to hid the visualization so the figures will be in the right dimensions
                obj.runAndProcessSim(s, obj.ROOT_NO_OD,obj.ROOT_NO_OD+"/AF/", obj.ROOT_NO_OD+"/AFA/", true);
            end
        end
        
        %% tagged
        function generateTagged(obj)
            rng(1);
            s = Sim(); % todo path, af + plot
            s.vidFolder = obj.ROOT_TAGGED;
            s.taggedRate = 0.01;
            s.vidFPS = Sim.STEPS_PER_SEC_N2;     % every step
            s.opacity = 0.05;
            s.dispVis = false;
            s.generateCloseup = true;
            
            s.optimalDensity = 6;
            s.simName = "full_N2";
            s.init();
            s.run();
            
            s.optimalDensity = 12;
            s.simName = "full_DA609";
            s.init();
            s.run();
            
            disp("!!!!!!!!!!!!!!!!TODO CROP!!!!!!!!!!!!!");
        end
        %% closeup comparison — TODO: rebuild as one experiment beside one simulation, single strain, with tagged agents. The 2x2 below is the old both-strain version, kept for its clip-extraction settings.
        % function generateCloseupComparison(obj)
        %     warning("todo the new version");
        %     return;
        %     nFrames     = 15;
        %     expStep     = 10;      % experimental frames between composite frames
        %     frameRate   = 4;
        %     expSideRate = 0.25;    % experimental window side, as a fraction of image height
        %     leadRate    = 0.2;     % where the front sits inside the window on the first frame
        %     pxPerMmExp  = 30;
        % 
        %     framesN2    = obj.ROOT_TAGGED + "/full_N2_closeupFrames";
        %     framesDA609 = obj.ROOT_TAGGED + "/full_DA609_closeupFrames";
        % 
        %     tifN2 = osPath("Surabhi\AxioZoom\Dataset1_15_wurmuration\ProcessedVideos\BRIGHTFIELD_TIFF\N2\20240514\N2_20K+OMG10_1K_14_5_24-01\N2_20K+OMG10_1K_14_5_24-01_t803.tif", Path.FINAL_DATASETS);
        %     tifDA609 = osPath("Surabhi\AxioZoom\Dataset1_15_wurmuration\ProcessedVideos\BRIGHTFIELD_TIFF\DA609\20240426\DA609_8K_OMG2_14K_20240426_01\DA609_8K+OMG2_14K_26_4_24_15CM -01_t1173.tif", Path.FINAL_DATASETS);
        % 
        %     side = size(imread(framesN2 + "/f00001.png"), 1);
        %     disp("simulated tile: " + side/Sim().pxPerMM + " mm");
        % 
        %     p1 = obj.expToClip(tifN2,    nFrames, expStep, expSideRate, leadRate, side, pxPerMmExp, frameRate, "tempExpN2.avi");
        %     p2 = obj.simToClip(framesN2,    nFrames, frameRate, "tempSimN2.avi");
        %     p3 = obj.expToClip(tifDA609, nFrames, expStep, expSideRate, leadRate, side, pxPerMmExp, frameRate, "tempExpDA609.avi");
        %     p4 = obj.simToClip(framesDA609, nFrames, frameRate, "tempSimDA609.avi");
        % 
        %     make2x2Video(p1, p2, p3, p4, [], [], [], [], zeros(1,4), ...
        %         ["a. N2 experiment", "b. N2 simulation (PD=6)", ...
        %         "c. npr-1 experiment", "d. npr-1 simulation (PD=12)"], ...
        %         "Video S5");
        % 
        %     delete(p1, p2, p3, p4);
        % end
        % function outPath = expToClip(obj, tifPath, nFrames, step, sideRate, leadRate, outSide, pxPerMm, frameRate, outPath)
        %     [folder, name] = fileparts(tifPath);
        %     tok     = regexp(name, "^(.*)_t(\d+)$", "tokens", "once");
        %     base    = string(tok{1});
        %     lastIdx = str2double(tok{2});
        %     idx     = lastIdx - step*(nFrames-1) : step : lastIdx;
        % 
        %     r = obj.expCropRect(imread(fullfile(folder, base + "_t" + idx(1) + ".tif")), sideRate, leadRate);
        %     disp("experimental tile: " + (r(2)-r(1)+1)/pxPerMm + " mm, rect " + mat2str(r));
        % 
        %     vw = VideoWriter(outPath, "Uncompressed AVI");
        %     vw.FrameRate = frameRate;
        %     vw.open();
        %     for k = idx
        %         im = im2uint8(imread(fullfile(folder, base + "_t" + k + ".tif")));
        %         if size(im,3) == 1, im = cat(3, im, im, im); end
        %         vw.writeVideo(imresize(im(r(1):r(2), r(3):r(4), :), [outSide outSide]));
        %     end
        %     vw.close();
        % end
        % function outPath = simToClip(~, framesFolder, nFrames, frameRate, outPath)
        %     files = sort(string({dir(framesFolder + "/*.png").name}));
        %     vw = VideoWriter(outPath, "Uncompressed AVI");
        %     vw.FrameRate = frameRate;
        %     vw.open();
        %     for k = round(linspace(1, numel(files), nFrames))
        %         vw.writeVideo(imread(framesFolder + "/" + files(k)));   % native size, no resize
        %     end
        %     vw.close();
        % end
        % function r = expCropRect(~, im, sideRate, leadRate)
        %     % Square window, vertically centred, placed so the front sits leadRate into
        %     % it from the left - the position at which SimCloseup measures its trigger.
        %     if size(im,3) > 1, im = rgb2gray(im); end
        %     h    = size(im,1);
        %     side = round(sideRate * h);
        %     rows = round(h/2) - floor(side/2) + (0:side-1);
        %     darkness = sum(double(max(im(:))) - double(im(rows,:)), 1);
        %     darkness = smoothdata(darkness, "movmean", max(3, round(0.02*numel(darkness))));
        %     [~, frontCol] = max(darkness);
        %     c1 = min(max(1, frontCol - round(leadRate*side)), size(im,2) - side + 1);
        %     r  = [rows(1), rows(end), c1, c1+side-1];
        % end
        % 
                %% closeup comparison: Supplementary Movie 4, N2 experiment beside the PD = 6 simulation, matched in scale and time
         %% closeup comparison: Supplementary Movie 4, N2 experiment beside the PD = 6 simulation, matched in scale and time
        function generateCloseupComparison(obj, nFrames)
            if nargin < 2, nFrames = inf; end   % inf: end when the experimental front reaches the right edge of the window
            autoEnd      = isinf(nFrames);
            expFirst     = 548;
            cropCenterXY = [1050 450];  % [x y] in the experimental frame
            pxPerMmExp   = 30;
            pxPerMmSim   = 20;
            simStep      = 4;           % exp frames 10 s apart (0.1 fps); close-up PNGs every 10 steps at 4 steps/s = 2.5 s
            expGamma     = 0.6;         % < 1 gives the dark (aggregate) range more grey levels
            expSmooth    = 0.005;       % bilateral smoothing (range variance, 0-1 grey scale): removes background grain, keeps worm edges
            upscale      = 6;           % display px per simulated px
            frameRate    = 3;          % 3 frames per s, 10 s per frame -> 30x real time
            labels       = ["Experiment (N2)", "Simulation (PD = 6)"];
            outFile      = "Supplementary Movie 4.mp4";
            
            simFiles = sort(string({dir(obj.ROOT_CLOSEUP_N2_SIM + "/f*.png").name}));
            simFiles = simFiles(1:simStep:end);
            expFiles = string({dir(obj.ROOT_CLOSEUP_N2_EXP + "/*.tif").name});
            expFiles = expFiles(~startsWith(expFiles, "."));   % macOS "._" files
            t = str2double(regexp(expFiles, "(?<=_t)\d+(?=\.tif$)", "match", "once"));
            [t, order] = sort(t);
            expFiles = expFiles(order(t >= expFirst));
            nFrames = min([nFrames, numel(expFiles), numel(simFiles)]);
            
            % experimental window with the physical size of the simulated one
            simSide = size(imread(obj.ROOT_CLOSEUP_N2_SIM + "/" + simFiles(1)), 1);
            expSide = round(simSide / pxPerMmSim * pxPerMmExp);
            rows = round(cropCenterXY(2) - expSide/2) + [1 expSide];
            cols = round(cropCenterXY(1) - expSide/2) + [1 expSide];
            disp("window " + simSide/pxPerMmSim + " mm: " + simSide + " px simulated, " + expSide + ...
                " px experimental (rows " + rows(1) + "-" + rows(2) + ", cols " + cols(1) + "-" + cols(2) + ")");
            
            raw = zeros(expSide, expSide, nFrames);
            simFrames = zeros(simSide, simSide, 3, nFrames, "uint8");
            for k = 1:nFrames
                raw(:,:,k) = im2double(im2gray(imread(obj.ROOT_CLOSEUP_N2_EXP + "/" + expFiles(k), "PixelRegion", {rows, cols})));
                simFrames(:,:,:,k) = obj.renderCloseupFrame(imread(obj.ROOT_CLOSEUP_N2_SIM + "/" + simFiles(k)));
            end
            v = sort(raw(:));
            lims = v(ceil([0.001 0.999] * numel(v)));   % one black-to-white range for all frames
            
            % clip ends when the experimental aggregate reaches the right edge: column darkness, ~1 mm smoothing, above half its maximum
            if autoEnd
                dark = smoothdata(squeeze(mean(1 - rescale(raw, "InputMin", lims(1), "InputMax", lims(2)), 1)), 1, "movmean", pxPerMmExp);
                kExit = find(dark(end, :) >= 0.5 * max(dark, [], "all"), 1);
                if isempty(kExit)
                    disp("experimental front does not reach the right edge; using all " + nFrames + " frames");
                else
                    nFrames = kExit;
                    disp("experimental front reaches the right edge at frame " + kExit + " (" + expFiles(kExit) + ")");
                end
            end
            
            expFrames = zeros(expSide, expSide, nFrames, "uint8");
            for k = 1:nFrames
                expFrames(:,:,k) = im2uint8(imsharpen(imbilatfilt(imadjust(raw(:,:,k), lims, [], expGamma), expSmooth)));
            end
            
            % layout: labels on top, grey outline per panel, 1 mm scale bar under each panel
            S   = upscale * simSide;
            pr  = 60 + (1:S);
            pc1 = 16 + (1:S);
            pc2 = pc1(end) + 24 + (1:S);
            canvas = 255 * ones(pr(end) + 28, pc2(end) + 16, 3, "uint8");
            canvas(pr(1)-2:pr(end)+2, [pc1(1)-2:pc1(end)+2, pc2(1)-2:pc2(end)+2], :) = 150;
            canvas = insertText(canvas, [pc1(S/2) 30; pc2(S/2) 30], labels, "AnchorPoint", "Center", ...
                "FontSize", 30, "Font", "Arial", "BoxOpacity", 0);
            barCols = pc1(end) - upscale*pxPerMmSim + 1 : pc1(end);
            canvas(pr(end) + (9:16), [barCols, barCols + pc2(1) - pc1(1)], :) = 0;
            
            % H.264 at quality 95; shorten the clip, not the quality, until the file is within 30 MB
            mb = inf;
            while mb > 30
                vw = VideoWriter(outFile, "MPEG-4");
                vw.Quality = 100;
                vw.FrameRate = frameRate;
                vw.open();
                for k = 1:nFrames
                    f = canvas;
                    f(pr, pc1, :) = repmat(imresize(expFrames(:,:,k), [S S], "bicubic"), 1, 1, 3);
                    f(pr, pc2, :) = imresize(simFrames(:,:,:,k), [S S], "nearest");
                    vw.writeVideo(f);
                end
                vw.close();
                mb = dir(outFile).bytes / 1e6;
                disp(outFile + ": " + nFrames + " frames, " + round(mb, 1) + " MB");
                if mb > 30, nFrames = floor(nFrames * 29 / mb); end
            end
            disp("10 s per frame in both panels; playback " + 10*frameRate + "x real time, " + nFrames/frameRate + " s");
        end
        function rgb = renderCloseupFrame(~, png)
            % close-up PNG (agents drawn at opacity 0.05) re-rendered as light through stacked agents:
            % each segment transmits segTransmit of the light, so overlaps darken as overlapping worms do in bright field
            segTransmit = 0.8;
            n = round((255 - double(png(:,:,1))) / 12.75);   % agent segments per pixel
            tagged = png(:,:,1) ~= png(:,:,2);
            rgb = repmat(uint8(255 * segTransmit.^n), 1, 1, 3) .* uint8(~tagged) + png .* uint8(tagged);
        end
                %% exp vs sim comparison supplementary video
        function generateSuppVideos(obj)
            % Video S1
            path1 = osPath("Assaf\SurabhiGrayMP4sNew\Dataset1_15_wurmuration\ProcessedVideos\BRIGHTFIELD_TIFF\N2\20240510\N2_20K+OMG10_1K_10_5_24-01.mp4");
            range1 = [10, 60+25];
            path2 = osPath("Assaf\articleDataEllipse\fakedDataset\N2\1\od6_1.avi");
            range2 = [0, 4*60+6];
            path3 = osPath("Assaf\SurabhiGrayMP4s\Dataset1_15_wurmuration\ProcessedVideos\BRIGHTFIELD_TIFF\DA609\20240426\DA609_8K_OMG2_14K_20240426_01.mp4");
            range3 = [34, 2*60+54];
            path4 = osPath("Assaf\articleDataEllipse\fakedDataset\DA609\1\od12_1.avi");
            range4 = [0, 5*60];
            cropRates = [0, 0.4, 0.2, 0.4];
            make2x2Video(path1, path2, path3, path4, ...
                range1, range2, range3, range4, cropRates, ...
                ["a. N2 experiment","b. N2 simulation (PD=6)","c. npr-1 experiment","d. npr-1 simulation (PD=12)"], ...
                "Supplementary Movie 2");
            % Video S2
            path1 = osPath("Assaf\articleDataEllipse\SimElongation\elongatedRoundComparison\round.avi");
            range1 = [];
            path2 = osPath("Assaf\articleDataEllipse\gradRoamingDwelling\1500\videos\nWorms.1500.avgRoamingSteps.1e+20.avgDwellingSteps.1e-20.avi");
            range2 = [];
            path3 = osPath("Assaf\articleDataEllipse\simNoOD\noOptimalDensity.avi");
            range3 = [];
            % tiling two dinamic networks together
            vr6  = VideoReader(osPath("Assaf\articleDataEllipse\simDynamicNetworks\5000\nWorms.5000.optimalDensity.6.avi"));
            vr12 = VideoReader(osPath("Assaf\articleDataEllipse\simDynamicNetworks\5000\nWorms.5000.optimalDensity.12.avi"));
            
            tempConcatDynamicNoFoodName = "tempConcatDynamicNoFood.avi";
            vw = VideoWriter(tempConcatDynamicNoFoodName);
            vw.open();
            
            nFrames = min(vr6.NumFrames, vr12.NumFrames);
            
            for i = 1:nFrames
                dispi(i, 10, nFrames, "concating dynamic networks");
                
                f6  = vr6.read(i);
                f12 = vr12.read(i);
                
                % take left 2/3 of each frame
                w6  = size(f6, 2);
                w12 = size(f12, 2);
                
                f6Cropped  = f6(:, 1:floor(.7*2*w6/3), :);
                f12Cropped = f12(:, 1:floor(.7*2*w12/3), :);
                
                % horizontal concatenation
                fConcat = [f6Cropped, f12Cropped];
                
                vw.writeVideo(fConcat);
            end
            
            vw.close();
            path4 = tempConcatDynamicNoFoodName;
            range4 = [];
            cropRates = [0.3, 0.3, 0.3, 0.3];
            make2x2Video(path1, path2, path3, path4, ...
                range1, range2, range3, range4, cropRates, ...
                ["a. no elongation","b. no dwelling","c. no PD navigation","d. no chemotaxis (PD=6, 12)"], ...
                "Supplementary Movie 3");
        end
        % function generateAFA(obj,inPath, outFolder, percent)
        % pathToDisp = osPath(inPath,Path.LOCAL);
        % disp("trying to generate AFA from "+pathToDisp);
        % if ~contains(inPath, "Surabhi")% todo better
        %     afa = AllFramesAnalyzer(inPath, [], 10,20,true);
        % else
        %     afa = AllFramesAnalyzer(inPath,[],[],[],false);
        % end
        function generateAFA(obj,inPath, outFolder, percent, isExperimental)
            if nargin < 5
                isExperimental = contains(inPath, "Surabhi");
            end
            pathToDisp = osPath(inPath,Path.LOCAL);
            disp("trying to generate AFA from "+pathToDisp);
            if isExperimental
                afa = AllFramesAnalyzer(inPath,[],[],[],false);
            else
                afa = AllFramesAnalyzer(inPath, [], 10,20,true);
            end
            disp("generated (but not saved yet) AFA from "+pathToDisp);
            
            if ~isempty(afa.foodMask)
                if ~contains(inPath, "Surabhi") || ~isempty(afa.waveStartFrameManual)
                    afa.plotOverlayRegions();
                    [folder,name,~] = fileparts(outFolder);
                    save(folder+"\"+name+"_afa.mat","afa");
                    saveas(gcf, folder+"\"+name+"_holes.png");
                    close all;
                    disp("!!! successfully saved AFA from "+pathToDisp);
                else
                    disp("not saved: Surabhi without manual annotation for AFA from "+pathToDisp);
                end
            else
                disp("not saved: empty foodMask for AFA from "+pathToDisp);
            end
        end
        
        %% start on food
        function runInitControlSim(obj, s, mode, strain, i)
            % Path layout and processing for the initial-condition controls.
            % The condition definitions live in NetworkReemergence.
            fs     = string(filesep);
            root   = obj.ROOT_INIT_CONTROLS + fs + mode;
            afaDir = root + fs + "AFA" + fs + strain + fs + string(i) + fs;
            if ~obj.isForceNew && isfile(afaDir + s.simName + "_afa.mat")
                return   % completed on a previous run
            end
            s.vidFolder = root + fs + strain + fs + string(i) + fs;
            afDir       = root + fs + "AF"  + fs + strain + fs + string(i) + fs;
            try
                obj.runAndProcessSim(s, s.vidFolder, afDir, afaDir, obj.isForceNew);
            catch
                obj.runAndProcessSim(s, s.vidFolder, afDir, afaDir, true);
            end
        end
        % function generateInitControl(obj, mode, nReps)
        %     % P2 (R2-major-2) controls: remove the off-food reservoir network and
        %     % vary the on-food initial condition, to test fresh network generation.
        %     %   "front"  : narrow structureless front at the left edge (PRIMARY: wave, no prior network)
        %     %   "onFood" : uniform dispersal over the patch (secondary; R2's literal suggestion, no front)
        %     % Both strains (N2 PD=6, DA609 PD=12), via the usual runAndProcessSim.
        %     if nargin < 3 || isempty(nReps), nReps = 3; end
        %     parfor i = 1:nReps
        %         obj.copyAndRunInitControl(i, "N2",    6,  1500, mode);
        %         obj.copyAndRunInitControl(i, "DA609", 12, 1500, mode);
        %     end
        % end
        %
        % function copyAndRunInitControl(obj, i, strain, od, nWorms, mode)
        %     s = Sim();
        %     s.optimalDensity = od;
        %     s.nWorms = nWorms;
        %     s.dispVis  = false;
        %     s.dispFood = false;
        %     switch mode
        %         case "front",  s.startAsFront = true;
        %         case "onFood", s.startOnFood  = true;
        %         otherwise, error("unknown init-control mode: " + mode);
        %     end
        %     s.simName = "od" + s.optimalDensity + "_" + i;
        %
        %     fs = string(filesep);
        %     root = obj.ROOT_INIT_CONTROLS + fs + mode;
        %     s.vidFolder = root + fs + strain + fs + string(i) + fs;
        %     afPath  = root + fs + "AF"  + fs + strain + fs + string(i) + fs;
        %     afaPath = root + fs + "AFA" + fs + strain + fs + string(i) + fs;
        %
        %     obj.runAndProcessSim(s, s.vidFolder, afPath, afaPath, obj.isForceNew);
        % end
        %
    end
    methods(Access=private)
        function generateAF(obj,inFolderOrFile, outFolder, percent)
            [~,~,ext] = fileparts(inFolderOrFile);
            if ext == ".avi"
                try
                    vr = VideoReader(inFolderOrFile);
                    if vr.Duration < 0.2 %vr.NumFrames < 5
                        return; % todo better
                    end
                catch ME
                    return;% file is corrupted
                end
            end
            if ext ~= ".avi" || ~isGreen(inFolderOrFile)
                af = AllFrames(inFolderOrFile,outFolder);
                if ~af.ifr.isempty()
                    af.createAllVisualizazions();
                end
            end
        end
        
        
        %% gradients
        function generateSimGrad(obj, rootGrad, sBase, propName, propVals, propName2, propVals2, isCartesian)
            if nargin < 6, propName2 = []; end
            if nargin < 7, propVals2 = []; end
            if nargin < 8, isCartesian = false; end
            
            vidPath = rootGrad + "/videos/";
            afPath  = rootGrad + "/AF/";
            afaPath = rootGrad + "/AFA/";
            
            propVals  = propVals(:);
            propVals2 = propVals2(:);
            
            if ~isempty(propName2) && ~isCartesian
                assert(numel(propVals) == numel(propVals2), "pairwise mode requires equal-length value vectors");
            end
            
            parfor i = 1:numel(propVals)
                s = copy(sBase);
                v1 = propVals(i);
                
                s.(propName) = v1;
                s.vidFolder  = vidPath;
                s.simName    = s.simName + "." + string(propName) + "." + string(v1);
                if ~isempty(propName2) && isCartesian
                    % cartesian: loop over propVals2, copy s each iteration
                    for j = 1:numel(propVals2)
                        s2 = copy(s);
                        v2 = propVals2(j);
                        s2.(propName2) = v2;
                        s2.simName = s2.simName + "." + string(propName2) + "." + string(v2);
                        try
                            obj.runAndProcessSim(s2, vidPath, afPath, afaPath, false);
                        catch
                            obj.runAndProcessSim(s2, vidPath, afPath, afaPath, true);
                        end
                    end
                    continue;
                end
                if ~isempty(propName2) % we know that && ~isCartesian
                    % pairwise: update prop2 in the same s and run once
                    v2 = propVals2(i);
                    s.(propName2) = v2;
                    s.simName = s.simName + "." + string(propName2) + "." + string(v2);
                    % no prop2: just run once
                end
                try
                    obj.runAndProcessSim(s, vidPath, afPath, afaPath, false);
                catch
                    obj.runAndProcessSim(s, vidPath, afPath, afaPath, true);
                end
            end
        end
        
        
        %% corners sensitivity
        function factors = cornerFactors(~, names, metrics, corner)
            % Per-parameter factor (0.8 or 1.2): sum the stage-1 +/-20% deviations
            % (Group1Mean, %) across the metric panel and pick the direction that
            % maximises (corner "high") or minimises (corner "low") that sum.
            T = StatisticsLogger().statsTable;
            factors = zeros(1, numel(names));
            for i = 1:numel(names)
                sumLo = 0; sumHi = 0;
                for m = metrics
                    lo = T.Group1Mean(T.FigureRef == "SuppFig_sensitivity_" + names(i) + "_minus20_" + m);
                    hi = T.Group1Mean(T.FigureRef == "SuppFig_sensitivity_" + names(i) + "_plus20_"  + m);
                    if isempty(lo) || isempty(hi)
                        error("missing stage-1 row for " + names(i) + " / " + m + " - run the OAT analyze() first");
                    end
                    sumLo = sumLo + lo;  sumHi = sumHi + hi;
                end
                if corner == "high"
                    useMinus = sumLo > sumHi;
                else
                    useMinus = sumLo < sumHi;
                end
                if useMinus, factors(i) = 0.8; else, factors(i) = 1.2; end
            end
        end
        %% sim processing
        function runAndProcessSim(obj,s, vidDir,afDir, afaDir, forceNewSim)
            if nargin<5
                forceNewSim = false;
            end
            vidName = s.vidFolder+"\"+s.simName+".avi";%todo sim property (or function)
            if forceNewSim || ~isfile(vidName)
                s.init();
                s.run(); % should already have thr video path
            end
            %AllFrames
            mkdir(afDir);
            af = AllFrames(vidName, afDir+s.simName, true); % force new;  todo add the AVI to the vidName
            af.updateFoodCoord(s);
            af.plotAllFrames();
            
            % AFA
            afa = AllFramesAnalyzer(af.savedObjName, [], 10,20);%todo parameter for the min hole area
            if ~isempty(afa.foodMask)
                afa.plotOverlayRegions();
                [folder,name,~] = fileparts(afaDir+s.simName);
                mkdir(afaDir);
                
                % save(folder+"\"+name+"_afa.mat","afa");
                % saveas(gcf, folder+"\"+name+"_holes.png");
                save(afaDir+s.simName+"_afa.mat","afa");
                saveas(gcf, afaDir+s.simName+"_holes.png");
                close all;
            end
        end
        
    end
end