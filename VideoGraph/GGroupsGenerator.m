classdef GGroupsGenerator < handle
    methods (Static)
        function generate(vd)
           vd.GGroups = digraph();
            vd.GGroups.Nodes = table([], [], [], [], [], [], [], [], ...
                [],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[], [], ...
                              'VariableNames', ...
                              vd.ggroupsDefaultNode.Properties.VariableNames);
            vd.GGroups.Edges.FrameIndex = zeros(0,1);
            vd.GGroups.Edges.Weight = zeros(0,1)+vd.totalWorms;
            vd.G.Nodes.GroupID = zeros(numnodes(vd.G),1);
            for nid = 1:numnodes(vd.G)
                dispi(nid,100, numnodes(vd.G), "making groups, " + vd.vidFileOnlyName);
                if vd.G.Nodes.GroupID(nid)==0
                    vd.GGroups = addnode(vd.GGroups,vd.ggroupsDefaultNode);
                    groupNodeID = numnodes(vd.GGroups);
                    vd.GGroups.Nodes.ID(groupNodeID) = groupNodeID;
                    vd.G.Nodes.GroupID(nid) = groupNodeID;
                    % preds = vd.G.predecessors(nid);
                    % while isscalar(preds) && vd.G.Nodes.GroupID(preds)==0
                    %     predSucs = vd.G.successors(preds); % todo remove this while. We never get here as the nodes starts from low to high so moving forward on the traj was already done
                    %     if isscalar(predSucs)
                    %         vd.G.Nodes.GroupID(preds) = groupNodeID;
                    %         preds = vd.G.predecessors(preds);
                    %     else
                    %         preds = [];
                    %     end
                    % end
                    sucs = vd.G.successors(nid);
                    while isscalar(sucs) && vd.G.Nodes.GroupID(sucs)==0
                        sucPreds = vd.G.predecessors(sucs);
                        if isscalar(sucPreds)
                            vd.G.Nodes.GroupID(sucs) = groupNodeID;
                            sucs = vd.G.successors(sucs);
                        else
                            sucs=[];
                        end
                    end
                end
            end
            % add edges: for each group, 
            for ggid = 1:numnodes(vd.GGroups)
                dispi(ggid, 1000,numnodes(vd.GGroups),"connecting groups, " + vd.vidFileOnlyName);
                ngroupNodesInds = find(vd.G.Nodes.GroupID == ggid);
                filteredNodes = vd.G.Nodes(ngroupNodesInds, :);
                %[~, minIdx] = min(filteredNodes.FrameIndex);
                %originalStartNodeInd = ngroupNodesInds(minIdx);
                [~, maxIdx] = max(filteredNodes.FrameIndex);
                originalEndNodeInd = ngroupNodesInds(maxIdx);
                %preds = vd.G.predecessors(originalStartNodeInd);
                sucs = vd.G.successors(originalEndNodeInd);
                % if ~isempty(preds)
                %     for p=preds'
                %         pNode = vd.G.Nodes(p,:);
                %         myEdge = table([pNode.GroupID ggid], vd.G.Nodes.FrameIndex(originalStartNodeInd),VidData.totalWorms, 'VariableNames', {'EndNodes','FrameIndex','Weight'});
                %         vd.GGroups = addedge(vd.GGroups, myEdge);
                %     end
                % end
                if ~isempty(sucs)
                    for s=sucs'
                        sNode = vd.G.Nodes(s,:);
                        myEdge = table([ggid sNode.GroupID], sNode.FrameIndex,vd.totalWorms, 'VariableNames', {'EndNodes','FrameIndex','Weight'});
                        vd.GGroups = addedge(vd.GGroups, myEdge);
                    end
                end
            end
            GGroupsGenerator.updateMaxArea(vd)
        end
        function generate_old(vd)
            vd.compactedSoFar  = 1;
            vd.GGroups = digraph();
            vd.GGroups.Nodes = table([], [], [], [], [], [], [], [], ...
                              'VariableNames', ...
                              vd.ggroupsDefaultNode.Properties.VariableNames);
            vd.GGroups.Edges.FrameIndex = zeros(0,1);
            vd.GGroups.Edges.Weight = zeros(0,1)+VidData.totalWorms;
            vd.G.Nodes.GroupID = zeros(numnodes(vd.G),1);
            for nid = 1:numnodes(vd.G)
                if vd.G.Nodes.GroupID(nid)==0
                    GGroupsGenerator.createGroupNode(nid, vd);
                end
            end
            GGroupsGenerator.updateMaxArea(vd)
        end
    end
    methods(Static, Access=private)
        function groupNodeID = createGroupNode(rootOrigID, vd)%maybe newID is global
            %attr = table(0, 'VariableNames', {'Size'});
            %Size = table('Size', [1, 1], 'VariableTypes', {'int32'}, 'VariableNames', {'PathStart'});
            vd.GGroups = addnode(vd.GGroups,vd.ggroupsDefaultNode);
            
            groupNodeID = numnodes(vd.GGroups);
            vd.G.Nodes.GroupID(rootOrigID) = groupNodeID;
            vd.GGroups.Nodes.ID(groupNodeID) = groupNodeID;
            nid = rootOrigID;
            isOnBranch = true;
            while isOnBranch
                origSourceEdges = vd.G.Edges.EndNodes(vd.G.Edges.EndNodes(:,1)==nid,:);
                if size(origSourceEdges,1) == 0
                    isOnBranch=false;
                elseif size(origSourceEdges,1) == 1 % source of a single path
                    origTargetID = origSourceEdges(2);
                    origTargetEdges = vd.G.Edges.EndNodes(vd.G.Edges.EndNodes(:,2)==origTargetID,:);
                    if size(origTargetEdges,1) == 1 % target of a single path. should be joined
                        vd.G.Nodes.GroupID(origTargetID) = groupNodeID;
                        nid=origTargetID;
                        vd.compactedSoFar = vd.compactedSoFar + 1;
                        if mod(vd.compactedSoFar,100)== 0
                            dispi(vd.compactedSoFar,100, numnodes(vd.G), "nodes compacted so far," + vd.vidFileOnlyName);
                        end
                    else % more than one source to the target
                        GGroupsGenerator.addGroupEdge(groupNodeID, origTargetID, vd)
                        isOnBranch = false;
                    end
                else % source has two or more targets
                    origTargetsIDs = origSourceEdges(:,2);
                    for origTargetID = origTargetsIDs'
                        GGroupsGenerator.addGroupEdge(groupNodeID, origTargetID, vd)
                    end
                    isOnBranch = false;
                end
            end
        end
        function addGroupEdge(groupSourceID, origTargetID, vd)
            if vd.G.Nodes.GroupID(origTargetID)==0
                targetGroupNodeID = GGroupsGenerator.createGroupNode(origTargetID, vd);
            else % find to which ID it belongs
                targetGroupNodeID = vd.G.Nodes.GroupID(origTargetID);
            end
            % add edge between current and target
            groupFrameIndex = vd.G.Nodes.FrameIndex(origTargetID)-1;
            myEdge = table([groupSourceID targetGroupNodeID], groupFrameIndex,VidData.totalWorms, 'VariableNames', {'EndNodes','FrameIndex','Weight'});
            vd.GGroups = addedge(vd.GGroups, myEdge);
        end
        function updateMaxArea(vd) % todo is it belong to the groupGenerator?
            for gid=1:numnodes(vd.GGroups)
                vd.GGroups.Nodes.MaxArea(gid) = max(vd.G.Nodes.Area(vd.G.Nodes.GroupID == gid));
            end
        end
    end
end
