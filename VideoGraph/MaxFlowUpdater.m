classdef MaxFlowUpdater < handle
    methods (Static)
        function updateMaxFlows(vd) %moving only forward. should be good enough
            vd.GGroups.Nodes.MaxFlow = zeros(numnodes(vd.GGroups),1)+vd.totalWorms;
            MaxFlowUpdater.updateEdgeWeigtByTaget(vd);% wherever the group size > 0 the outgoing edges gets this weight
            maxFlows = MaxFlowUpdater.getMaxFlows(vd);
            GGroupsFlipped = flipedge(vd.GGroups,vd.GGroups.Edges.EndNodes(:, 1),vd.GGroups.Edges.EndNodes(:, 2));
            maxFlowsFlipped = MaxFlowUpdater.getMaxFlows(vd);
            maxFlows = min(maxFlows,maxFlowsFlipped);%flow may be constareinted either from fornt or back
            vd.GGroups.Nodes.MaxFlow = maxFlows';
            vd.GGroups.Nodes.MaxFlow(vd.GGroups.Nodes.Size>0)=vd.GGroups.Nodes.Size(vd.GGroups.Nodes.Size>0);
        end
    end
    methods(Static, Access=private)
        function maxFlowValues = getMaxFlows(vd)
            % Find nodes with no predecessors (source candidates)
            noPredecessors = find(indegree(vd.GGroups) == 0);

            % Create a new digraph with general source and target nodes
            G_extended = addnode(vd.GGroups, 's'); % we are okay with the warning
            G_extended.Nodes.MaxFlow(findnode(G_extended, 's')) = vd.totalWorms;
            % Connect the source to nodes without predecessors with infinite weight
            for node = noPredecessors'
                G_extended = addedge(G_extended, 's', G_extended.Nodes.Name(node), G_extended.Nodes.MaxFlow(node));
            end

            %maxFlowValues = zeros(numnodes(G_extended),1);
            for node = 1:numnodes(G_extended)
                if node ~= findnode(G_extended, 's')
                    % Calculate maximum flow from source to target for the current node
                    maxFlowValues(node) = min(maxflow(G_extended, 's', node),vd.totalWorms);
                end
            end
        end
        function updateEdgeWeigtByTaget(vd)
            for eInd = 1:numedges(vd.GGroups)
                tInd = vd.GGroups.Edges.EndNodes(eInd,2);
                tSize = vd.GGroups.Nodes.Size(tInd);
                if tSize > 0
                    vd.GGroups.Nodes.MaxFlow(tInd) = tSize;
                    vd.GGroups.Edges.Weight(eInd) = tSize;
                end
            end
        end
    end
end
