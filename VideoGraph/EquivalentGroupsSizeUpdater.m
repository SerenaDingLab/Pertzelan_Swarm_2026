classdef EquivalentGroupsSizeUpdater < handle
    % todo maybe non static
    methods(Static)
        function updateSizesByEquivalentGroups(vd)
            if ~isequal(1:height(vd.GGroups.Nodes),vd.GGroups.Nodes.ID')
                error("the ID column is not valid. todo: fix it better than in the way it is being done now");
            end
            vdi = VDInspector(vd);
            isdone = false(height(vd.GGroups.Nodes),1);
            for gid = vd.GGroups.Nodes.ID'
                if ~isdone(gid)
                    if vdi.isGenerallyProblematic(gid)
                        %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
                        % subplot(1,2,1);
                        % vdi.plotProblematicComp(gid,"before");
                        compNodes = vdi.getProblematicComponent(gid, []); % logical index
                        EquivalentGroupsSizeUpdater.updateCompEquivalentGroups(vd,compNodes);
                        isdone(compNodes) = true;
                        dispi(gid, 1, height(vd.GGroups.Nodes), "narrowing size renge by equivalence division groups," + vd.vidFileOnlyName);
                        %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%555
                        % subplot(1,2,2);
                        % vdi.plotProblematicComp(gid,"after");
                        % aa=0;
                    end
                    isdone(gid) = true;
                end
            end
        end
    end
    methods(Static, Access=private)
        function updateCompEquivalentGroups(vd, compNodes)
            eqGIDs = EquivalentGroupsSizeUpdater.getEqGroupsIDs(vd, compNodes);
            for eqDivision = eqGIDs'
                EquivalentGroupsSizeUpdater.updateEqGroupsSizes(vd, eqDivision{1});
            end
        end
        function eqGIDs = getEqGroupsIDs(vd, compNodes)
            compG = subgraph(vd.GGroups,compNodes);
            
            % create virtual source
            orgSources = find(indegree(compG) == 0);
            numNodes = numnodes(compG); % Number of nodes in the graph
            virtualSource = numNodes + 1; % Index for the new virtual source node
            % Create edges from the virtual source to nodes without predecessors
            newEdgesSource = repmat(virtualSource, size(orgSources));
            newEdgesTarget = orgSources;
            newWeights = zeros(size(newEdgesSource))-1; % Assign weights (e.g., all -1s)
            % Add the virtual source and edges to the graph
            compG = addedge(compG, newEdgesSource, newEdgesTarget, newWeights);
            
            % create virtual source % todo function
            orgTargets = find(outdegree(compG) == 0);
            numNodes = numnodes(compG); % Number of nodes in the graph
            virtualTarget = numNodes + 1; % Index for the new virtual source node
            % Create edges from the virtual source to nodes without predecessors
            newEdgesTarget = repmat(virtualTarget, size(orgTargets));
            newEdgesSource = orgTargets;
            newWeights = zeros(size(newEdgesSource))-1; % Assign weights (e.g., all -1s)
            % Add the virtual source and edges to the graph
            compG = addedge(compG, newEdgesSource, newEdgesTarget,newWeights);
            
            % Find all paths from virtual source  to virtual target
            numPathThreshold = 1e5;
            allCompPaths = allpaths(compG, virtualSource, virtualTarget, "MaxNumPaths", numPathThreshold);
            if length(allCompPaths) == numPathThreshold %todo warning and return; after capturing it
                warning("too many paths in connected component for "+ vd.vidFileOnlyName);
                eqGIDs = {};
                return;
            end
            % remove the virtual source and target from the paths and from compG
            compG = compG.rmnode([virtualSource, virtualTarget]);
            allCompPaths = cellfun(@(path) path(path ~= virtualSource & path ~= virtualTarget), allCompPaths, 'UniformOutput', false);
            
            % Number of nodes in the graph
            numNodes = numnodes(compG);
            
            % Initialize a presence matrix
            presenceMatrix = zeros(length(allCompPaths), numNodes);
            
            % Populate the presence matrix
            for i = 1:length(allCompPaths)
                path = allCompPaths{i};
                presenceMatrix(i, path) = 1; % Mark nodes present in the path
            end
            
            % Group nodes based on identical presence vectors
            [~, ~, groupIndices] = unique(presenceMatrix', 'rows'); % Transpose to compare columns
            eqGIDs = accumarray(groupIndices, (1:numNodes)', [], @(x) {x});
            %translate to original gids
            for i=1:length(eqGIDs)
                eqGIDs{i} = compG.Nodes.ID(eqGIDs{i});
            end
        end
        function updateEqGroupsSizes(vd, eqDivision)
            if length(eqDivision) > 1
                minSize = -inf;
                maxSize = inf;
                for gid = eqDivision'
                    minSize = max(minSize,vd.GGroups.Nodes.MinSize(gid));
                    maxSize = min(maxSize,vd.GGroups.Nodes.MaxSize(gid));
                end
                if minSize > maxSize
                    warning("minSize "+minSize + " > maxSize "+maxSize + "," + vd.vidFileOnlyName);
                    return;
                end
                for gid = eqDivision'
                    vd.GGroups.Nodes.MinSize(gid) = minSize;
                    vd.GGroups.Nodes.MaxSize(gid) = maxSize;
                    if minSize == maxSize
                        vd.GGroups.Nodes.Size(gid) = maxSize;
                    end
                end
            end
        end
    end
end