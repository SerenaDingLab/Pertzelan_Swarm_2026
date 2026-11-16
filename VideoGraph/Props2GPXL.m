classdef Props2GPXL < handle
    methods (Static)
        function makeG(vd)
            vd.G = digraph();
            nodeID = 1;
            prevStats = [];
            for frameIndex = 1:length(vd.propsArray)
                dispi(frameIndex,1000, length(vd.propsArray), "adding to G data, " + vd.vidFileOnlyName);
                stats = vd.propsArray{frameIndex};
                %% add nodes
                for i=1:length(stats)
                    stats(i).NodeID = nodeID;
                    nodeID = nodeID+1;
                end
                if frameIndex~=vd.vr.NumFrames && ~isempty(stats)
                    if isscalar(stats)
                        vd.G = vd.G.addnode(struct2table(stats, 'AsArray', true));
                    else
                        if numnodes(vd.G) > 0 && size(struct2table(stats),2) ~= size(vd.G.Nodes,2)
                            disp("todo: what is this check?"+stats);
                        end
                        try
                            vd.G = vd.G.addnode(struct2table(stats));
                            %vd.G = vd.G.addnode(struct2table(stats, 'AsArray', true));
                        catch % todo remove
                            save("badVD.mat","vd");
                            save("badStats.mat", "stats");
                            disp(stats);
                            disp("vd.G size "+ size(vd.G));
                            disp("statsSize "+ size(stats));
                            error("the problematic one save to badVD, badStats");
                            
                        end
                    end
                end
                %% add edges
                if frameIndex~=vd.vr.NumFrames && frameIndex > 1 && ~isempty(stats)
                    [s, t, edgesLengths] = Props2GPXL.getEdges(prevStats,stats, vd);
                    if ~isempty(s)
                        vd.G = vd.G.addedge(s,t);% todo add edges lengths
                    end
                end
                prevStats = stats;
            end
            if vd.removeNearMargines
                Props2GPXL.removeNodesNearMargin(vd);
            end
        end
    end
    methods(Static, Access=private)
        function [s,t,edgesLengths] = getEdges(prevFrameStats, currentFrameStats, vd)
            if isempty(prevFrameStats) || isempty(currentFrameStats)
                s = [];
                t = [];
                edgesLengths = [];
                return;
            end
            numelPrev = length(prevFrameStats);
            numelCurrent = length(currentFrameStats);
            distsM = inf(numelPrev,numelCurrent); %dist < vdThreshold inf means edge
            % check for overlaps
            for prevInd = 1:numelPrev
                for currInd = 1:numelCurrent
                    overlap = intersect(prevFrameStats(prevInd).PixelIdxList, currentFrameStats(currInd).PixelIdxList);
                    if ~isempty(overlap)
                        distsM(prevInd,currInd) = 0;
                    end
                end
            end
            % where no overlaps check for min distance. both directions
            imageSize = [vd.vr.Height, vd.vr.Width];
            distsMForward = Props2GPXL.getDists(distsM, prevFrameStats, currentFrameStats,imageSize, vd.edgeMaxLength);
            distsMBackward = Props2GPXL.getDists(distsM', currentFrameStats, prevFrameStats', imageSize, vd.edgeMaxLength);
            distsMBackward = distsMBackward';
            distM = min(distsMForward,distsMBackward);
            
            [rows, cols] = find(distM <  vd.edgeMaxLength);
            edgesLengths = distM(distM < vd.edgeMaxLength);
            sNodeIDs = [prevFrameStats.NodeID]; % Convert to array
            s = sNodeIDs(rows);
            tNodeIDs = [currentFrameStats.NodeID]; % Convert to array
            t = tNodeIDs(cols);
        end
        function distsMForward = getDists(distsM, prevFrameStats, currentFrameStats,imageSize, edgeMaxLength)
            distsMForward = distsM;
            for prevInd = 1:length(prevFrameStats)
                if all(isinf(distsMForward(prevInd,:))) % all inf. no edge
                    
                    minDist = inf;
                    minDistCurrInd = -1;
                    %maskPrevItem = gpuArray.false(imageSize);
                    %maskPrevItem(prevFrameStats(prevInd).PixelIdxList) = true;
                    %prevItemDists = bwdist(maskPrevItem);
                    
                    [expendedBoxIdxList,xMin,yMin,xMax,yMax] = ...
                        Props2GPXL.getExpendedBox(prevFrameStats(prevInd).BoundingBox,edgeMaxLength, imageSize);
                    expandedBoxSize = [yMax - yMin + 1, xMax - xMin + 1];
                    expandedMaskBase = false(expandedBoxSize);
                    maskPrevItem = Props2GPXL.getIntersectingMask(prevFrameStats(prevInd).PixelIdxList,imageSize,expandedMaskBase,xMin,yMin);
                    prevItemDists = bwdist(maskPrevItem);
                    for i = 1:length(currentFrameStats)
                        intersectingIndices = intersect(currentFrameStats(i).PixelIdxList, expendedBoxIdxList);
                        if ~isempty(intersectingIndices)
                            maskCurrentItem = Props2GPXL.getIntersectingMask(intersectingIndices,imageSize,expandedMaskBase,xMin,yMin);
                            distI = min(prevItemDists(maskCurrentItem));
                            if distI < minDist
                                minDist = distI;
                                minDistCurrInd = i;
                            end
                        end
                        % distI = Props2GPXL.minDistBetweenPixelLists(prevItemDists, currentFrameStats(i).PixelIdxList, imageSize);
                        % if distI < minDist
                        %     minDist = distI;
                        %     minDistCurrInd = i;
                        % end
                    end
                    if ~isinf(minDist)
                        distsMForward(prevInd,minDistCurrInd) = minDist;
                    end
                end
            end
        end
        function mask = getIntersectingMask(intersectingIndices,imageSize,mask,xMin,yMin)
            % Calculate the relative positions within the expanded bounding box
            [yItem, xItem] = ind2sub(imageSize, intersectingIndices);
            yItemRelative = yItem - yMin + 1;
            xItemRelative = xItem - xMin + 1;
            % Convert the relative positions to linear indices within the mask
            maskIndices = sub2ind(size(mask), yItemRelative, xItemRelative);
            % Set these positions to true in the mask
            mask(maskIndices) = true;
        end
        function [expendedBoxIdxList,xMin,yMin,xMax,yMax] = getExpendedBox(bbox,margin, imageSize)
            xMin = round(max(floor(bbox(1)) - margin, 1));
            yMin = round(max(floor(bbox(2)) - margin, 1));
            xMax = round(min(ceil(bbox(1) + bbox(3)) + margin, imageSize(2)));
            yMax = round(min(ceil(bbox(2) + bbox(4)) + margin, imageSize(1)));
            % Create a mask for the expanded bounding box
            expandedMask = false(imageSize);
            expandedMask(yMin:yMax, xMin:xMax) = true;
            % Get the PixelIdxList of the expanded region
            expendedBoxIdxList = find(expandedMask);
        end
        function minDist = minDistBetweenPixelLists(itemDists, pixelListOtherFrameItem, imageSize)
            % Convert pixel lists to binary masks
            %mask1 = gpuArray.false(imageSize);
            mask2 = gpuArray.false(imageSize);
            
            %mask1(pixelList1) = true;
            mask2(pixelListOtherFrameItem) = true;
            
            % Calculate the distance transform from mask1
            %distTransform = bwdist(mask1);
            
            % Get the minimum distance from any pixel in mask2 to mask1
            minDist = min(itemDists(mask2));
            
            % Gather the result back to the CPU
            minDist = gather(minDist);
        end
        
        function removeNodesNearMargin(vd)
            margin = vd.edgeMaxLength;
            
            % Get centroids of the nodes
            centroids = vd.G.Nodes.Centroid;  % assuming Centroid is a property of G.Nodes
            
            % Logical condition to find nodes close to the margins
            nodesToRemove = centroids(:, 1) <= margin | ...
                centroids(:, 1) >= (vd.vr.Width - margin) | ...
                centroids(:, 2) <= margin | ...
                centroids(:, 2) >= (vd.vr.Height - margin);
            
            % Remove nodes and their associated edges
            vd.G = vd.G.rmnode(find(nodesToRemove));
        end
    end
end
