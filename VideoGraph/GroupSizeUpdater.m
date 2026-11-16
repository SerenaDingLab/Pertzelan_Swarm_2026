classdef GroupSizeUpdater < handle
    methods (Static)
        function initSizes(vd) %moving only forward. should be good enough
            nodesNum = numnodes(vd.GGroups);
            vd.GGroups.Nodes.Size = zeros(nodesNum,1);
            %vd.GGroups.Nodes.MaxFlow = zeros(nodesNum,1)+VidData.totalWorms;
            % if vd.paddingMode else singles (maybe)
            GroupSizeUpdater.updateSingles(vd);
            %GroupSizeUpdater.updateSingles2(vd);
            %GroupSizeUpdater.updateAfterInitialization(vd)
        end
        function updateSizes(vd)
            stillProgress = true;
            maxFrameInd = max(vd.G.Nodes.FrameIndex);
            counter = 0;
            while stillProgress & counter <= numnodes(vd.GGroups)
                dispi(counter,1, numnodes(vd.GGroups), "updating groups sizes", vd.vidFileOnlyName);
                %disp("updated " + counter + "/" + numnodes(vd.GGroups) + " groups sizes," + vd.vidFileOnlyName);
                stillProgress= false;
                % complex = 0;
                % simple = 0;
                for fInd=1:maxFrameInd %
                    subG = GUtils.getSubgraphByFrameIndex(vd, fInd, true); %% todo is it the right way? I should use oly 2-layers comps (e.g. for each conncomp of the graph go layer by layer)
                    subGComps = conncomp(subG,'Type','weak');
                    for comp = 1:max(subGComps)% for each component of these two frames
                        compNodes = subGComps == comp; % logical index
                        if sum(compNodes) > 1 % if more than 1 nodes in the component
                            if ~any(subG.Nodes.Size(compNodes)==-1)% no conflicts TODO -1 as constant
                                if sum(subG.Nodes.Size(compNodes)==0) == 1 % only one unknown
                                    compNodesInds = find(compNodes); % the indices of the component nodes in subG
                                    compnid = subG.Nodes.Size(compNodes)==0; % the relative index of our node in the comp
                                    subGnid = compNodesInds(compnid);% the group node we want to update in the subG
                                    
                                    % separating the nodes into two layers: sourceNodes and targetNodes
                                    all_edges = subG.Edges;
                                    % Find the indices of edges where the source node is in 'nodes'
                                    sourceNodes = compNodesInds(ismember(compNodesInds,all_edges.EndNodes(:,1)));% in subG
                                    targetNodes = compNodesInds(ismember(compNodesInds,all_edges.EndNodes(:,2)));
                                    sourceTotalSize = sum(subG.Nodes.Size(sourceNodes));
                                    targetTotalSize = sum(subG.Nodes.Size(targetNodes));
                                    ggroupsnid = subG.Nodes.OriginalIndex(subGnid);
                                    if ~vd.GGroups.Nodes.IsConflict(ggroupsnid)
                                        if ismember(subGnid,sourceNodes)
                                            vd.GGroups.Nodes.Size(ggroupsnid) = targetTotalSize-sourceTotalSize;
                                        else
                                            vd.GGroups.Nodes.Size(ggroupsnid) = sourceTotalSize-targetTotalSize;
                                        end
                                        if vd.GGroups.Nodes.Size(ggroupsnid)<=0
                                            vd.GGroups.Nodes.IsConflict(ggroupsnid) = true;
                                            disp(" TODO fix. vd.G.Nodes.GroupSize(nid)<=0 " + vd.GGroups.Nodes.Size(ggroupsnid)+ ", "+ vd.vidFileOnlyName);
                                        end
                                        % todo not working. think if we need it: lower bound by area %todo is it only for detected groups? maybe it is for the min/max sizes
                                        % if vd.GGroups.Nodes.Size(ggroupsnid) < (vd.GGroups.Nodes.MaxArea(ggroupsnid)/vd.maxSingleArea)
                                        %     vd.GGroups.Nodes.IsConflict(ggroupsnid) = true;
                                        %     vd.GGroups.Nodes.Size(ggroupsnid) = floor(vd.GGroups.Nodes.MaxArea(ggroupsnid)/vd.maxSingleArea)+1;
                                        % end
                                        stillProgress= true;
                                        counter = counter+1;
                                    end
                                end
                            end
                        end
                    end
                end
            end
            
        end
    end
    methods(Static, Access=private)
        function updateSingles(vd)
            % check where the areas get larger (larger groups) and take 5% below this point
            % areas = vd.G.Nodes.Area;
            % [idx, centers] = kmeans(areas, 2);
            % % Find the threshold as the midpoint between the two cluster centers
            % threshold = mean(centers);
            % areas_below_threshold = areas(areas < threshold);
            % sorted_areas = sort(areas_below_threshold);
            % % Find the 5th percentile (0.05th value) below the threshold
            % p5_index = max(1, round(0.97 * numel(sorted_areas))); % Ensure the index is valid
            % p5_value = sorted_areas(p5_index);
            singleAreaThreshold = GroupSizeUpdater.getSingleAreaThreshold(vd);
            singlesByArea = vd.G.Nodes.Area < singleAreaThreshold;
            
            % original: calculate bypredefined min,maxSingleArea
            %isSingle2 = vd.G.Nodes.Area > vd.minSingleArea & vd.G.Nodes.Area < vd.maxSingleArea;
            
            rateOfSingleInPath = 0.7; %so 3 out of 4 is good enough
            singlesByAreaGroups = false(numnodes(vd.GGroups),1);
            for ngid = 1:numnodes(vd.GGroups)
                groupNodesInds = vd.G.Nodes.GroupID==ngid;
                numOfSingles = sum(singlesByArea & groupNodesInds);
                if numOfSingles / sum(groupNodesInds) > rateOfSingleInPath % todo: min value for singles
                    singlesByAreaGroups(ngid) = 1;
                end
            end
            
            %adding the ones with the very large traj area
            sortedTrajAreas = sort(vd.GGroups.Nodes.TrajArea);
            trajThresholdIndex = round(0.9*numel(sortedTrajAreas));
            trajAreaThreshold = sortedTrajAreas(trajThresholdIndex);
            singlesByTraj = vd.GGroups.Nodes.TrajArea > trajAreaThreshold;
            %merge area and trajAreaSingles
            singlesInds = singlesByAreaGroups | singlesByTraj;
            %remove singles that has > 1 in or out degree (splits or unites groups)
            singlesInds(indegree(vd.GGroups) > 1 | outdegree(vd.GGroups)  > 1) = false;
            
            
            
            % medianTrajArea = median(vd.GGroups.Nodes.TrajArea);
            % singleTrajAreaThreshold = medianTrajArea/5;
            % singlesInds = vd.GGroups.Nodes.TrajArea > singleTrajAreaThreshold & ...
            %     (indegree(vd.GGroups) > 1 | outdegree(vd.GGroups)  > 1);
            vd.GGroups.Nodes.MinSize(singlesInds) = 1;
            vd.GGroups.Nodes.Size(singlesInds) = 1;
            vd.GGroups.Nodes.MaxSize(singlesInds) = 1;
            finalNumOfSingles = sum(vd.GGroups.Nodes.Size == 1);
            disp("num of singles after checkup"+finalNumOfSingles+"/"+numnodes(vd.GGroups)+ ", "+(numnodes(vd.GGroups)-finalNumOfSingles)+" still unknown size, " + vd.vidFileOnlyName);
        end
        function singleAreaThreshold = getSingleAreaThreshold(vd)
            sortedAreas = sort(vd.G.Nodes.Area);
            %plot(sortedAreas); title(vd.totalWorms);
            %hold on;
            
            length1Percent = floor(length(sortedAreas)/100);
            length5Percent = floor(length(sortedAreas)/20);
            length95 = length(sortedAreas)-length5Percent;
            area5Percent = sortedAreas(length5Percent);
            maxArea = max(sortedAreas);
            areaRange = maxArea-area5Percent;
            if vd.totalWorms == 40
                slope = 0.2;
            elseif vd.totalWorms == 5
                slope = 0.5;
            else
                slope = 0.5;
                warning("still need to deal with other number of total worms: "+ vd.totalWorms + ", " + vd.vidFileOnlyName);
            end
            lineIntercept = 2;
            lineAboveSingles = area5Percent + lineIntercept + slope*areaRange/length95*(1:length95);
            lineAboveSingles = [zeros(1, length5Percent), lineAboveSingles]';
            
            
            diffLineAreas = lineAboveSingles-sortedAreas;
            endOfSinglesInd = find(diffLineAreas==max(diffLineAreas))+length5Percent;
            safeEndOfSinglesInd = endOfSinglesInd - 5*length1Percent;
            singleAreaThreshold = sortedAreas(min(safeEndOfSinglesInd,length(sortedAreas)));
            
            plot(lineAboveSingles);
            plot(safeEndOfSinglesInd, singleAreaThreshold, 'o', 'MarkerSize', 6, 'MarkerEdgeColor', 'y', 'MarkerFaceColor', 'none');
            title(vd.totalWorms + ", singleAreaThreshold " + singleAreaThreshold);
            close all;
            
        end
    end
end