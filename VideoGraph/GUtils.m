classdef GUtils < handle % todo maybe add more to here

    methods(Static)
        function subG = getSubgraphByFrameIndex(vd, fInd, shouldBreak)
            groupEdges = vd.GGroups.Edges.FrameIndex==fInd;
            groupNodesInds = unique(vd.GGroups.Edges.EndNodes(groupEdges,:));
            groupNodesInds = sort(groupNodesInds);
            groupNodesInds = groupNodesInds(:);% so it will be rows even when there is only one edge
            subG = subgraph(vd.GGroups, groupNodesInds);
            if ~isempty(groupNodesInds)
                subG.Nodes.OriginalIndex = groupNodesInds;
                if shouldBreak
                    subG = GUtils.BreakNodesWithEvenSizeAndDegree(subG, vd.ggroupsDefaultNode,vd.totalWorms);
                end
            end
        end
    end
    methods(Static, Access=private)
        function subG = BreakNodesWithEvenSizeAndDegree(subG,ggroupsDefaultNode, totalWorms)
            nodesWithEvenSizeInDegree = find((subG.Nodes.Size > 1) & ...
                (subG.Nodes.Size == indegree(subG)));
            for nIn = nodesWithEvenSizeInDegree'
                preds = predecessors(subG,nIn);
                for pred = preds'
                    % fakedNode = table(1,-1, false, Inf,-1, ...
                    %     'VariableNames', subG.Nodes.Properties.VariableNames);
                    fakedNode = ggroupsDefaultNode;
                    fakedNode.Size = 1;
                    fakedNode.OriginalIndex = subG.Nodes.OriginalIndex(pred);
                    subG = addnode(subG,fakedNode);
                    subG = addedge(subG, pred, numnodes(subG),totalWorms);
                end
            end
            subG = rmnode(subG,nodesWithEvenSizeInDegree);
            %% todo un duplicate the code (indegree, out degree)
            nodesWithEvenSizeOutDegree = find((subG.Nodes.Size > 1) & ...
                (subG.Nodes.Size == outdegree(subG)));
            for nOut = nodesWithEvenSizeOutDegree'
                %disp(nOut+"§§§§");
                sucs = successors(subG,nOut);
                for suc = sucs'
                    % fakedNode = table(1,-1, false, Inf,-1, ...
                    %     'VariableNames', subG.Nodes.Properties.VariableNames);
                    fakedNode = ggroupsDefaultNode;
                    fakedNode.Size = 1;
                    fakedNode.OriginalIndex = subG.Nodes.OriginalIndex(suc);
                    subG = addnode(subG,fakedNode);
                    subG = addedge(subG, numnodes(subG),suc, totalWorms);
                end
            end
            subG = rmnode(subG,nodesWithEvenSizeOutDegree);
        end
    end

end
