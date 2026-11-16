classdef VidData < handle
    properties(Constant)
        VID_TYPE_GRAY = "gray";
        VID_TYPE_GREEN_TAGS = "green";
        VID_TYPE_SIM = "sim";
        EMMA_THRESHOLD = 10; % todo better
    end
    properties
        %folderName = "videos/";
        vidName;
        vidFileOnlyName;
        vr;
        propsArray;
        
        minSingleArea = 2000;
        % maxSingleArea = 4500;
        edgeMaxLength = 200;
        totalWorms = 40; %todo better
        strain;
        ggroupsDefaultNode; % = table(-1, 0, 1, obj.totalWorms, 0, false, obj.totalWorms, -1,'VariableNames',...
        %     {'ID', 'Size', 'MinSize', 'MaxSize', 'MaxArea', 'IsConflict', 'MaxFlow','OriginalIndex', 'Size2'});
        
        G;
        %G2;
        GGroups;
        %GGroups2;
        compactedSoFar;
        vidType = "gray"; % "greenTags"
        redThresh = 30;
        tagLength = 10;
        tagIntensitySDs = 10;
        
        isCTRDist = true;
        useBackgroundMask = true;
        removeNearMargines = true;
        removeNonMovingWorms = false;
        
        minTrajFrames = 4;
        minTrajSpeed = 0;%0.25; % moved 1 pixel once
    end
    methods
        function obj = VidData(vidName, totalWorms)
            obj.vidName = vidName;
            [~,name,ext] = fileparts(obj.vidName);
            obj.vidFileOnlyName = name+ext;
            if nargin > 1
                obj.totalWorms = totalWorms;
            end
            obj.ggroupsDefaultNode = table(-1, 0, 1, obj.totalWorms, 0, false, obj.totalWorms, -1,...
                -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1, -1,'VariableNames',...
                {'ID', 'Size', 'MinSize', 'MaxSize', 'MaxArea', 'IsConflict', 'MaxFlow','OriginalIndex', ...
                'MinFrameIndex','MaxFrameIndex','NFrames','TrajDisplacement','TrajDisplacementX', ...
                'TrajDisplacementY','TrajSpeed','TrajEfficiency','TrajLength','TrajVelocityX', ...
                'TrajVelocityY','TrajArea','TrajCompactness','TrajAngle','TrajKappa','TrajRayleigh','TrajZigzagness'});
        end
        
        function run(obj)
            Vid2Props.processVideo(obj);
            if obj.isCTRDist
                Props2GCTR.makeG(obj);
            else
                Props2GPXL.makeG(obj);
            end
            GGroupsGenerator.generate(obj);
            TrajProcessor.addTrajProperties(obj);
            GroupSizeUpdater.initSizes(obj);
            prevMinSizes = [];
            prevSizes = [];
            prevMaxSizes = [];
            maxItr = 5;
            counter = 0;
            while (~isequal(prevMinSizes, obj.GGroups.Nodes.MinSize) || ...
                    ~isequal(prevSizes,obj.GGroups.Nodes.Size) || ...
                    ~isequal(prevMaxSizes,obj.GGroups.Nodes.MaxSize)) && counter <= maxItr
                counter = counter+1;
                prevMinSizes = obj.GGroups.Nodes.MinSize;
                prevSizes = obj.GGroups.Nodes.Size;
                prevMaxSizes = obj.GGroups.Nodes.MaxSize;
                
                GroupSizeUpdater.updateSizes(obj);
                MinMaxSizeUpdater.updateMinMaxSizes(obj);
                EquivalentGroupsSizeUpdater.updateSizesByEquivalentGroups(obj);
            end
            if counter > maxItr
                logMessage1(obj.vidName+ "repeated the group size updates more than "+maxItr+" times");
                warning("too many groups size corrections (more than "+maxItr+" iterations). Better check how comes");
            end
        end
        function refreshPath(obj)
            obj.vidName = osPath(obj.vidName);
            [~,name,ext] = fileparts(obj.vidName);
            obj.vidFileOnlyName = name+ext;
            obj.vr = VideoReader(obj.vidName);
        end
        function makeLighter(obj)
            obj.propsArray = [];
            obj.G.Nodes.PixelIdxList = [];
        end
    end
    
    methods(Static)
        function vd = vdGray2048(vidName)
            vd = VidData(vidName);
            vd.vidType = "gray";
            vd.minSingleArea = 2000;
            % vd.maxSingleArea = 4500;
            vd.edgeMaxLength = 200;
            vd.run();
        end
        function vd = vdGray512(vidName)
            vd = VidData(vidName);
            metadataFileName = osPath("Serena\AggregationScreening\metadata_aggregationScreening.csv",Path.FINAL_DATASETS);
            metadata = readtable(metadataFileName);
            [~, hdf5FileName, ext] = fileparts(vd.vidName);
            vd.totalWorms = metadata.wormNum(metadata.basename == hdf5FileName);
            vd.strain = string(metadata.strain_name(metadata.basename == hdf5FileName));
            if isempty(vd.totalWorms)
                warning("could not find file "+hdf5FileName+ext+" in metadatafile");
                return;
            end
            vd.isCTRDist = false;
            vd.vidType = "gray";
            vd.minSingleArea = 10;% 4th of the original videos
            % vd.maxSingleArea = 45;
            vd.edgeMaxLength = 25;
            vd.run();
        end
        function vd = vdGreen(vidName)
            vd = VidData(vidName);
            vd.vidType = "green";
            vd.minSingleArea = 4;
            vd.edgeMaxLength = 10;
            vd.tagIntensitySDs = 15;
            vd.run();
        end
        function vd = vdGreenDownscaledWithOverlaps(vidName)
            vd = VidData(vidName);
            vd.vidType = "green";
            vd.minSingleArea = 10;
            vd.edgeMaxLength = 1e-10;%practically only overlaps
            vd.tagLength = 2;
            vd.run();
        end
        function isSuccess = DPGenerateGray512VD(srcPath, destPathNoExt, itrPercent)
            %todo move to DPFuncs
            disp(itrPercent+"%, generating vd for "+srcPath);
            vd = VidData.vdGray512(srcPath);
            save(destPathNoExt+".mat","vd");
            isSuccess = true;
        end
        function isSuccess = DPGenerateGreenVD(srcPath, destPathNoExt, itrPercent)
            %todo move to DPFuncs
            disp(itrPercent+"%, generating vd for "+srcPath);
            vd = VidData.vdGreen(srcPath);
            save(destPathNoExt+".mat","vd");
            isSuccess = true;
        end
        function vd = concat(vd,vd2) % add vd2 to vd as if it was the next frames of the same video
            maxGNodeID = max(vd.G.Nodes.NodeID);
            maxFrameIndex = max(vd.G.Nodes.FrameIndex);
            maxGroupID = max(vd.GGroups.Nodes.ID);
            
            vd2.G.Nodes.NodeID  = vd2.G.Nodes.NodeID + maxGNodeID;
            vd2.G.Nodes.FrameIndex  = vd2.G.Nodes.FrameIndex + maxFrameIndex;
            vd2.G.Nodes.GroupID  = vd2.G.Nodes.GroupID + maxGroupID;
            endNodes  = vd2.G.Edges.EndNodes + maxGNodeID;
            vd2.G = rmedge(vd2.G, 1:numedges(vd2.G));
            vd2.G = addedge(vd2.G, endNodes(:,1), endNodes(:,2));
            
            vd2.GGroups.Nodes.ID = vd2.GGroups.Nodes.ID + maxGroupID;
            vd2.GGroups.Nodes.MinFrameIndex = vd2.GGroups.Nodes.MinFrameIndex + maxFrameIndex;
            vd2.GGroups.Nodes.MaxFrameIndex = vd2.GGroups.Nodes.MaxFrameIndex + maxFrameIndex;
            endNodes  = vd2.GGroups.Edges.EndNodes + maxGroupID;
            weights = vd2.GGroups.Edges.Weight;
            frameIndex = vd2.GGroups.Edges.FrameIndex + maxFrameIndex;
            vd2.GGroups = rmedge(vd2.GGroups, 1:numedges(vd2.GGroups));
            edgeTable = table(endNodes(:,1), endNodes(:,2), weights, frameIndex, ...
                'VariableNames', {'EndNodes_1', 'EndNodes_2',  'Weight', 'FrameIndex'});
            vd2.GGroups = addedge(vd2.GGroups, edgeTable.EndNodes_1, edgeTable.EndNodes_2,edgeTable.Weight);
            vd2.GGroups.Edges.FrameIndex = edgeTable.FrameIndex;
            
            vd.G=vd.G.addnode(vd2.G.Nodes);
            vd.G.addedge(vd2.G.Edges.EndNodes(:,1), vd2.G.Edges.EndNodes(:,2));
            vd.GGroups.addnode(vd2.GGroups.Nodes);
            vd.GGroups.addedge(vd2.GGroups.Edges.EndNodes(:,1), vd2.GGroups.Edges.EndNodes(:,2),vd2.GGroups.Weights);
            
            vd.G.Nodes = [vd.G.Nodes ; vd2.G.Nodes];
            vd.G.Edges = [vd.G.Edges ; vd2.G.Edges];
            vd.GGroups.Nodes = [vd.GGroups.Nodes ; vd2.GGroups.Nodes];
            vd.GGroups.Edges = [vd.GGroups.Edges ; vd2.GGroups.Edges];
        end
    end
end
