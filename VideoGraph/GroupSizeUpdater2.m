classdef GroupSizeUpdater2 < handle
    methods (Static)
        function updateSizes(vd)
            % Main public method to update group sizes
            % Initialize Size2 and IsConflict fields
            GroupSizeUpdater2.initializeFields(vd);
            
            % Detect initial singles
            GroupSizeUpdater2.detectSingles(vd);
            
            % Iteratively update sizes
            GroupSizeUpdater2.iterativeSizeUpdate(vd);
            
            disp('Group size updates completed.');
        end
    end
    
    methods (Static, Access = private)
        function initializeFields(vd)
            % Add new fields to GGroups.Nodes
            nodesNum = numnodes(vd.GGroups);
            vd.GGroups.Nodes.Size2 = zeros(nodesNum, 1);  % Initialize sizes as unknown
            vd.GGroups.Nodes.IsConflict = false(nodesNum, 1);  % Track conflicts
        end
        
        function detectSingles(vd)
            % Detect single-sized groups based on area thresholds
            vd.G.Nodes.IsSingle = vd.G.Nodes.Area > vd.minSingleArea & vd.G.Nodes.Area < vd.maxSingleArea;
            numSingles = sum(vd.G.Nodes.IsSingle);
            disp(numSingles + " singles detected.");
            
            % Assign single size to corresponding groups
            for ngid = 1:numnodes(vd.GGroups)
                groupNodes = vd.G.Nodes.GroupID == ngid;
                numSinglesInGroup = sum(vd.G.Nodes.IsSingle & groupNodes);
                groupSize = sum(groupNodes);
                
                if indegree(vd.GGroups, ngid) > 1 || outdegree(vd.GGroups, ngid) > 1
                    vd.GGroups.Nodes.Size2(ngid) = 0;  % Ambiguous junctions
                elseif numSinglesInGroup / groupSize > 0.7  % Threshold
                    vd.GGroups.Nodes.Size2(ngid) = 1;  % Likely a single group
                end
            end
        end
        
        function iterativeSizeUpdate(vd)
            % Iteratively update sizes until no further progress
            stillProgress = true;
            maxFrameInd = max(vd.G.Nodes.FrameIndex);
            iterationCount = 0;
            
            while stillProgress
                stillProgress = false;
                iterationCount = iterationCount + 1;
                disp("Iteration " + iterationCount + " started.");
                
                for fInd = 1:maxFrameInd
                    % Extract subgraph for the current frame index
                    subG = GUtils.getSubgraphByFrameIndex(vd, fInd, true);
                    subGComps = conncomp(subG, 'Type', 'weak');
                    
                    for comp = 1:max(subGComps)
                        compNodes = subGComps == comp;
                        if sum(compNodes) > 1
                            % Attempt to resolve sizes for this component
                            progress = GroupSizeUpdater2.resolveComponent(vd, subG, compNodes);
                            stillProgress = stillProgress || progress;
                        end
                    end
                end
            end
        end
        
        function progress = resolveComponent(vd, subG, compNodes)
            % Resolve sizes for a single connected component
            progress = false;
            if ~any(subG.Nodes.Size2(compNodes) == -1)  % No conflicts in the component
                if sum(subG.Nodes.Size2(compNodes) == 0) == 1  % One unknown size
                    compNodesInds = find(compNodes);
                    unknownNodeRelIdx = subG.Nodes.Size2(compNodes) == 0;
                    unknownNodeIdx = compNodesInds(unknownNodeRelIdx);
                    sourceNodes = compNodesInds(ismember(compNodesInds, subG.Edges.EndNodes(:, 1)));
                    targetNodes = compNodesInds(ismember(compNodesInds, subG.Edges.EndNodes(:, 2)));
                    
                    sourceTotalSize = sum(subG.Nodes.Size2(sourceNodes));
                    targetTotalSize = sum(subG.Nodes.Size2(targetNodes));
                    ggroupsIdx = subG.Nodes.OriginalIndex(unknownNodeIdx);
                    
                    if ismember(unknownNodeIdx, sourceNodes)
                        vd.GGroups.Nodes.Size2(ggroupsIdx) = targetTotalSize - sourceTotalSize;
                    else
                        vd.GGroups.Nodes.Size2(ggroupsIdx) = sourceTotalSize - targetTotalSize;
                    end
                    
                    % Conflict detection
                    if vd.GGroups.Nodes.Size2(ggroupsIdx) <= 0
                        vd.GGroups.Nodes.IsConflict(ggroupsIdx) = true;
                        disp("Conflict detected for group " + ggroupsIdx);
                        vd.GGroups.Nodes.Size2(ggroupsIdx) = -1;  % Mark as conflict
                    end
                    
                    progress = true;
                end
            end
        end
    end
end
