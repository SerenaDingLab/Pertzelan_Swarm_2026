classdef VDInspector < handle
    properties
        vd;
        %prettyVidPath;
        startFrame;
        endFrame;
        croppedRec;
        
        conflicts;
        unknownSizes;
        problematicSizes;
        
        croppedVidName = "cropped.avi";
        vdCropped;
        croppedVidNamePretty = "croppedPretty.avi";
        
        % initial groups sizes? totalworms?
    end
    methods
        function obj = VDInspector(vd)
            obj.vd = vd;
            obj.findGroupsIDsWithProblematicSizes();
            %obj.prettyVidPath = osPath(prettyVidPath);
        end
        function findGroupsIDsWithProblematicSizes(obj)
            obj.conflicts = obj.vd.GGroups.Nodes(obj.vd.GGroups.Nodes.IsConflict == true,:);
            obj.unknownSizes = obj.vd.GGroups.Nodes(obj.vd.GGroups.Nodes.MinSize ~= obj.vd.GGroups.Nodes.MaxSize,:);
            obj.problematicSizes = obj.vd.GGroups.Nodes(obj.vd.GGroups.Nodes.Size < 1 | obj.vd.GGroups.Nodes.Size > obj.vd.totalWorms,:);
            obj.problematicSizes = obj.vd.GGroups.Nodes(ismember(obj.vd.GGroups.Nodes.ID, setdiff(obj.problematicSizes.ID, obj.unknownSizes.ID)),:);
        end
        function val = isGenerallyProblematic(obj,groupID)
            val = any(ismember(groupID, obj.conflicts.ID)) | any(ismember(groupID, obj.unknownSizes.ID)) | any(ismember(groupID, obj.problematicSizes.ID));
        end
        function dispProblematicFrames(obj)
            disp("conflicts (gid, frame. "+height(obj.conflicts)+" found):");
            disp(obj.conflicts.ID+", "+obj.conflicts.MinFrameIndex);
            disp("frames with unknownSizes (gid, frame. "+height(obj.unknownSizes)+" found):");
            disp(obj.unknownSizes.ID+", "+obj.unknownSizes.MinFrameIndex);
            disp("frames with problematicSizes (gid, frame. "+height(obj.problematicSizes)+" found):");
            disp(obj.problematicSizes.ID+", "+obj.problematicSizes.MinFrameIndex);
        end
        function gidList = getProblematicComponent(obj,gid,gidList) % stat with groupID and empty list
            if ismember(gid, gidList)
                return;
            end
            gidList = [gidList, gid];
            if obj.isGenerallyProblematic(gid)
                sucs = obj.vd.GGroups.successors(gid);
                preds = obj.vd.GGroups.predecessors(gid);
                for suc = sucs'
                    gidList = obj.getProblematicComponent(suc, gidList);
                end
                for pred = preds'
                    gidList = obj.getProblematicComponent(pred, gidList);
                end
            end
        end
        
        function boundingBox = getBoundingBox(obj, gidList)
            % Input:
            %   gidList - A list of GroupIDs to filter nodes
            % Output:
            %   boundingBox - A 4-element vector [xmin, ymin, width, height] defining the rectangle
            
            isInGroup = ismember(obj.vd.G.Nodes.GroupID, gidList);
            centroids = obj.vd.G.Nodes.Centroid(isInGroup, :);
            
            xmin = min(centroids(:, 1));
            xmax = max(centroids(:, 1));
            ymin = min(centroids(:, 2));
            ymax = max(centroids(:, 2));
            
            xmin = max(1, xmin - obj.vd.maxSingleArea);
            xmax = min(obj.vd.vr.Width, xmax + obj.vd.maxSingleArea);
            ymin = max(1, ymin - obj.vd.maxSingleArea);
            ymax = min(obj.vd.vr.Height, ymax + obj.vd.maxSingleArea);
            % Define the bounding box as [xmin, ymin, width, height]
            boundingBox = [xmin, ymin, xmax - xmin, ymax - ymin];
        end
        
        function cropVideoByGIDProblematicComp(obj, gid)
            gidList = obj.getProblematicComponent(gid,[]);
            subg = subgraph(obj.vd.G, ismember(obj.vd.G.Nodes.GroupID, gidList));
            fStart = max(1,min(subg.Nodes.FrameIndex)-1);
            fEnd = min(obj.vd.vr.NumFrames-1, max(subg.Nodes.FrameIndex)+1);
            rectPosition = obj.getBoundingBox(gidList);
            obj.cropVideo(fStart, fEnd, rectPosition);
        end
        function plotProblematicComp(obj,gid, plotTitle)
            gidList = obj.getProblematicComponent(gid,[]);
            gg = subgraph(obj.vd.GGroups, ismember(obj.vd.GGroups.Nodes.ID, gidList));
            customLabels = gg.Nodes.ID + "| " +gg.Nodes.MinSize + ", " + gg.Nodes.Size+ ", " + gg.Nodes.MaxSize;
            plot(gg, 'NodeLabel', customLabels,'Layout','layered');
            title(plotTitle);
        end
        function cropVideo(obj, startFrame, endFrame, rectPosition)
            obj.startFrame = startFrame;
            obj.endFrame = endFrame;
            if nargin < 4
                f = obj.vd.vr.read(obj.startFrame);
                f(1:obj.vd.edgeMaxLength,1:3)=max(f(:));
                fig = figure;
                imshow(f);
                hRect = drawrectangle();
                % Get the rectangle's coordinates
                rectPosition = hRect.Position; % [x, y, width, height]
                close(fig);
            end
            obj.croppedRec = int32(rectPosition);
            vw = VideoWriter(obj.croppedVidName,"Grayscale AVI");
            vw.open();
            for i = obj.startFrame:obj.endFrame
                f = obj.vd.vr.read(i);
                fCropped = f(obj.croppedRec(2):(obj.croppedRec(2)+obj.croppedRec(4)), ...
                    obj.croppedRec(1):(obj.croppedRec(1)+obj.croppedRec(3)));
                vw.writeVideo(fCropped);
            end
            vw.close();
        end
        function processCroppedVideo(obj)
            obj.vdCropped = VidData(obj.croppedVidName);
            %vd.totalWorms = 40;
            %% todo function
            obj.vdCropped.isCTRDist = false;
            obj.vdCropped.vidType = "gray";
            obj.vdCropped.minSingleArea = 10;%15;% 4th of the original videos
            obj.vdCropped.maxSingleArea = 30;%45;
            obj.vdCropped.edgeMaxLength = 25;
            obj.vdCropped.removeNearMargines = false;
            obj.vdCropped.useBackgroundMask = false;
            obj.vdCropped.run();
        end
        function createPrettyCroppedVideo(obj)
            vis = Visualizer();
            vis.visTrajLength = 1;
            vis.generateProcessedVideo(obj.vdCropped);
        end
        
        function initGroupsSizes(obj)
            obj.initGroupSizesStart();
            obj.initGroupSizesEnd();
        end
        function initGroupSizesStart(obj)
            obj.mapGroupSizes(obj.startFrame,1);
        end
        function initGroupSizesEnd(obj)
            obj.mapGroupSizes(obj.endFrame,max(obj.vdCropped.G.Nodes.FrameIndex));
        end
        function mapGroupSizes(obj, orgFrameInd,croppedFrameInd)
            % get centroids and gids for the original and the cropped from G where FrameIndex == obj.startFrame
            croppedNodes = obj.vdCropped.G.Nodes.FrameIndex == croppedFrameInd;
            gidListCropped = obj.vdCropped.G.Nodes.GroupID(croppedNodes);
            centroidsCropped = obj.vdCropped.G.Nodes.Centroid(croppedNodes,:);
            
            orgNodes = obj.vd.G.Nodes.FrameIndex == orgFrameInd & ...
                obj.inCroppedRec(obj.vd.G.Nodes.Centroid);
            gidListOrg = obj.vd.G.Nodes.GroupID(orgNodes);
            centroidsOrg = obj.vd.G.Nodes.Centroid(orgNodes,:);
            
            % verify that they are of the same size (they should as it is taken from G)
            %% todo: could have cut groups in the frames that their original centroids are outside
            %   do with pixelList? maybe just remove the size check

            % if nnz(croppedNodes) ~= nnz(orgNodes)
            %     error("cropped and orgignal differ in number of nodes");
            % end
            
            % add the shift from original to the cropped centroids
             centroidsCropped(:,1) = centroidsCropped(:,1) + double(obj.croppedRec(1));          
             centroidsCropped(:,2) = centroidsCropped(:,2) + double(obj.croppedRec(2));   
    
             orgInds = zeros(size(centroidsCropped,1),1);
             mindists = inf(size(centroidsCropped,1),1);
             for i = 1:size(centroidsCropped,1)
                 for j = 1:size(centroidsOrg,1)
                     distIJ = sqrt((centroidsCropped(i,1)-centroidsOrg(j,1))^2+(centroidsCropped(i,2)-centroidsOrg(j,2))^2);
                     if distIJ < mindists(i)
                         mindists(i) = distIJ;
                         orgInds(i) = j;
                     end
                 end
             end

             % updating vdCropped groupsSizes
             for i = 1:length(orgInds)
                 gidOrg = gidListOrg(orgInds(i));
                 groupSizeOrg = obj.vd.GGroups.Nodes.Size(obj.vd.GGroups.Nodes.ID == gidOrg);
                 groupMinSizeOrg = obj.vd.GGroups.Nodes.MinSize(obj.vd.GGroups.Nodes.ID == gidOrg);
                 groupMaxSizeOrg = obj.vd.GGroups.Nodes.MaxSize(obj.vd.GGroups.Nodes.ID == gidOrg);
                 
                 gidCropped = gidListCropped(i);
                 gCroppedInd = obj.vdCropped.GGroups.Nodes.ID == gidCropped; 
                 obj.vdCropped.GGroups.Nodes.Size(gCroppedInd) = groupSizeOrg;
                 obj.vdCropped.GGroups.Nodes.MinSize(gCroppedInd) = groupMinSizeOrg;
                 obj.vdCropped.GGroups.Nodes.MaxSize(gCroppedInd) = groupMaxSizeOrg;
             end
        end
        function val = inCroppedRec(obj, centroids)
            val = centroids(:,1) >= obj.croppedRec(1) & ...
                centroids(:,1) <= obj.croppedRec(1) + obj.croppedRec(3) & ...
                centroids(:,2) >= obj.croppedRec(2) & ...
                centroids(:,2) <= obj.croppedRec(2) + obj.croppedRec(4);
            % val = centroids(:,2) >= obj.croppedRec(1) & ...
            %     centroids(:,2) <= obj.croppedRec(1) + obj.croppedRec(3) & ...
            %     centroids(:,1) >= obj.croppedRec(2) & ...
            %     centroids(:,1) <= obj.croppedRec(2) + obj.croppedRec(4);
        end
        % function mapGroupsIDs(obj)
        %     % map by centroids the groupIDs from the original vd to the
        %     % croppedVD.
        % end
        % function mapStartEndGroupsSizes(obj)
        %     % map by centroids the groupIDs from the original vd to the croppedVD.
        %     % error if there is no one to one mapping (maybe use
        %     % almostEqual)
        % end
        % 
        % function getOriginalDataIncroppedSection(obj)
        %     % obj.vd where between start to end in rectangles subgraphs and
        %     % whatever else is there
        % end
        % 
        % 
        % function plotG(GGroups)
        %     %probably with groupID, also GGroups
        % end
    end
end