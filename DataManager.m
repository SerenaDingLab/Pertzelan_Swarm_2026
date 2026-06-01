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
        
        ROOT_SENSITIVITY_AF  = osPath(DataManager.rootArticleData+"TCISensitivity\AF",  Path.DATA);
        ROOT_SENSITIVITY_AFA = osPath(DataManager.rootArticleData+"TCISensitivity\AFA", Path.DATA);
        
        WAVES_EXAMPLES = osPath(DataManager.rootArticleData+"wavesExamples", Path.DATA);
        % The three representative cases used in pipeline-sensitivity figures.
        % Order: DA609 (normal), N2 with large holes, N2 with large MIR.
        SENSITIVITY_CASE_NAMES = ["DA609", "N2MIR", "N2Hole"];
        SENSITIVITY_CASE_LABELS = ["DA609", "N2 (high large hole area)", "N2 (large TCI bulkiness)"];
    end
    properties
        isForceNew = false;
    end
    
    methods
        function obj = DataManager()
        end
        
        function generatAFs(obj,rootVidsOrTifs, rootAF)
            % try both tifs and avi's
            DatasetProcessor.createProcessedDataset(rootVidsOrTifs, rootAF,"",@obj.generateAF);
            DatasetProcessor.createProcessedDataset(rootVidsOrTifs, rootAF,".avi",@obj.generateAF);
        end
        function generateAFAs(obj,rootAFs, rootAFAs) % manual annotations
            DatasetProcessor.createProcessedDataset(rootAFs, rootAFAs, ".mat",@obj.generateAFA);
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
        function generateDensityGrad(obj, nWorms)
            if nargin < 2
                nWorms = 1500;
            end
            sBase = Sim();
            sBase.nWorms = nWorms;
            sBase.simName = "nWorms."+nWorms;
            sBase.dispFood = false;
            sBase.dispVis = false;
            %densities = 2:14;
            densities = [2:14, 16, 20, 24, 32];
            %densities = [16, 20, 24, 32];
            
            %densities = 2:4;
            obj.generateSimGrad(obj.ROOT_GRAD_DENSITY+"/"+nWorms, sBase, "optimalDensity", densities);
        end
        function generateNWormsGrad(obj)
            sBase = Sim();
            sBase.simName = "sim.fakedParam";
            sBase.dispFood = false;
            sBase.dispVis = false;
            nsWorms = [500, 1000, 1500, 2000, 3000, 4000, 5000, 7500, 10000, 15000, 20000];
            obj.generateSimGrad(obj.ROOT_GRAD_N_WORMS, sBase, "nWorms", nsWorms);
        end
        function generateAspectRatioGrad(obj, nWorms)
            if nargin < 2
                nWorms = 1500;
            end
            sBase = Sim();
            sBase.nWorms = nWorms;
            sBase.simName = "nWorms."+nWorms;
            sBase.foodDistFromRsv = 1; % todo default?
            sBase.dispFood = false;
            sBase.dispVis = false;
            aspectRatios = [2,3,5,10,20,40,80, 160];
            obj.generateSimGrad(obj.ROOT_GRAD_ASPECT_RATIO+"/"+nWorms, sBase, "nWormsCoords", aspectRatios);
        end
        function generateCollectiveFeedingEfficiencyGrad(obj, nWorms)
            if nargin < 2 % todo: all grads into function. remove defaults
                nWorms = 1500;
            end
            sBase = Sim();
            sBase.nWorms = nWorms;
            sBase.simName = "nWorms."+nWorms;
            sBase.foodDistFromRsv = 1; % todo default?
            sBase.dispFood = false;
            sBase.dispVis = false;
            feedingEffs = [0.0001, 0.01, 0.1, 0.15, 0.2, 0.4, 0.7, 1];
            sBase.optimalDensity = 6;
            obj.generateSimGrad(obj.ROOT_GRAD_FEEDING_EFF+"/N2", sBase, "collectiveFeedingEfficiency", feedingEffs);
            sBase.optimalDensity = 12;
            obj.generateSimGrad(obj.ROOT_GRAD_FEEDING_EFF+"/DA609", sBase, "collectiveFeedingEfficiency", feedingEffs);
        end
        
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
        
        %% no optimal denstiy - trivial special case
        function generateNoOD(obj)
            s = Sim(); % todo path, af + plot
            s.isNoDensity = true;
            s.simName = "noOptimalDensity";
            s.vidFolder=obj.ROOT_NO_OD;
            % s.init();
            % s.run();
            % af = AllFrames(s.vidFolder+"\"+s.simName+".avi", s.vidFolder+"\"+s.simName, true); % force new;  todo add the AVI to the vidName
            % af.updateFoodCoord(s);
            % save(af.savedObjName, "af");
            % af.plotAllFrames();
            parfor i=1 % an ugly way to hid the visualization so the figures will be in the right dimensions
                obj.runAndProcessSim(s, obj.ROOT_NO_OD,obj.ROOT_NO_OD+"/AF/", obj.ROOT_NO_OD+"/AFA/", true);
            end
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
                ["a. N2 experiment","b. N2 simulation (PD=6)","c. DA609 experiment","d. DA609 simulation (PD=12)"], ...
                "Video S1");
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
                ["a. no elongation","b. no dwelling","c. No social","d. no chemotaxis (PD=6, 12)"], ...
                "Video S2");
        end
        function generateAFA(obj,inPath, outFolder, percent)
            pathToDisp = osPath(inPath,Path.LOCAL);
            disp("trying to generate AFA from "+pathToDisp);
            if ~contains(inPath, "Surabhi")% todo better
                afa = AllFramesAnalyzer(inPath, [], 10,20,true);
            else
                afa = AllFramesAnalyzer(inPath,[],[],[],false);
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