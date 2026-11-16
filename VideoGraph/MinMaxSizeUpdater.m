classdef MinMaxSizeUpdater < handle

    methods(Static)
        function updateMinMaxSizes(vd)
            MinMaxSizeUpdater.initMinMaxBySize(vd);
            maxFrameInd = max(vd.G.Nodes.FrameIndex);
            counter = 0;
            prevCounter = -1;
            while prevCounter < counter && counter <= numnodes(vd.GGroups) 
                dispi(counter,1, numnodes(vd.GGroups), " updating min/max sizes", vd.vidFileOnlyName);
                %disp("updated "+counter+"/"+numnodes(vd.GGroups)+" min,max sizes, " + vd.vidFileOnlyName);
                prevCounter = counter;
                for fInd=1:maxFrameInd %
                    subG = GUtils.getSubgraphByFrameIndex(vd, fInd, false);
                    subGComps = conncomp(subG,'Type','weak');
                    for comp = 1:max(subGComps)% for each component of these two frames
                        compNodes = subGComps == comp; % logical index
                        if sum(compNodes) > 1 % if more than 1 nodes in the component
                            compNodesInds = find(compNodes); % the indices of the component nodes in subG
                            sourceNodes = compNodesInds(ismember(compNodesInds,subG.Edges.EndNodes(:,1)));% in subG
                            targetNodes = compNodesInds(ismember(compNodesInds,subG.Edges.EndNodes(:,2)));
                            ggroupsSources = subG.Nodes.OriginalIndex(sourceNodes);
                            ggroupsTargets = subG.Nodes.OriginalIndex(targetNodes);
                            if isscalar(sourceNodes) % todo function
                                counter = counter + MinMaxSizeUpdater.updateN(vd, ggroupsSources, ggroupsTargets);
                                counter = counter + MinMaxSizeUpdater.updateSiblings(vd, ggroupsSources, ggroupsTargets);
                            end
                            if isscalar(targetNodes) % todo function
                                counter = counter + MinMaxSizeUpdater.updateN(vd, ggroupsTargets, ggroupsSources);
                                counter = counter + MinMaxSizeUpdater.updateSiblings(vd, ggroupsTargets, ggroupsSources);
                            end
                        end
                    end
                end
            end
            MinMaxSizeUpdater.deductAllOtherGroupsFromMax(vd);
        end
    end
    methods(Static, Access=private)
        function counter = updateN(vd, n,sibs)
            counter = 0;
            if vd.GGroups.Nodes.Size(n) < 1
                nMin = vd.GGroups.Nodes.MinSize(n);
                nMax = vd.GGroups.Nodes.MaxSize(n);
                if nMin < nMax
                    sibsSumMin = sum(vd.GGroups.Nodes.MinSize(sibs));
                    if sibsSumMin > nMin
                        vd.GGroups.Nodes.MinSize(n) = sibsSumMin;
                        counter = counter + 1;
                    end
                    sibsSumMax = sum(vd.GGroups.Nodes.MaxSize(sibs));
                    if sibsSumMax < nMax
                        vd.GGroups.Nodes.MaxSize(n) = sibsSumMax;
                        counter = counter + 1;
                    end
                    if vd.GGroups.Nodes.MinSize(n)>vd.GGroups.Nodes.MaxSize(n)
                        vd.GGroups.Nodes.MinSize(n) = vd.GGroups.Nodes.MaxSize(n); % todo better
                    end
                    if vd.GGroups.Nodes.MinSize(n) == vd.GGroups.Nodes.MaxSize(n)
                        vd.GGroups.Nodes.Size(n) = vd.GGroups.Nodes.MinSize(n);
                    end
                end
            end
        end
        function counter = updateSiblings(vd, n,sibs)
            counter = 0;
            nMax = vd.GGroups.Nodes.MaxSize(n);
            nMin = vd.GGroups.Nodes.MinSize(n);
            for sib = sibs'
                if vd.GGroups.Nodes.Size(sib) < 1
                otherSibs = sibs(sibs~=sib);
                sibMax = vd.GGroups.Nodes.MaxSize(sib);
                otherSibsSumMin = sum(vd.GGroups.Nodes.MinSize(otherSibs));
                if sibMax > nMax - otherSibsSumMin
                    vd.GGroups.Nodes.MaxSize(sib) = max(1,min(vd.totalWorms,nMax-otherSibsSumMin));
                    counter = counter + 1;
                end
                sibMin = vd.GGroups.Nodes.MinSize(sib);
                otherSibsSumMax = sum(vd.GGroups.Nodes.MaxSize(otherSibs));
                if sibMin < nMin-otherSibsSumMax
                    vd.GGroups.Nodes.MinSize(sib) = max(1,nMin-otherSibsSumMax);
                    counter = counter + 1;
                end
                if vd.GGroups.Nodes.MinSize(sib)>vd.GGroups.Nodes.MaxSize(sib)
                    vd.GGroups.Nodes.MinSize(sib)=vd.GGroups.Nodes.MaxSize(sib); %todo better
                end
                if vd.GGroups.Nodes.MinSize(sib) == vd.GGroups.Nodes.MaxSize(sib)
                    vd.GGroups.Nodes.Size(sib) = vd.GGroups.Nodes.MinSize(sib);
                end
                end
            end
        end
       
        function initMinMaxBySize(vd)
            vd.GGroups.Nodes.MinSize(:) = 1;
            vd.GGroups.Nodes.MaxSize(:) = vd.totalWorms;
            if ~isempty(vd.GGroups.Nodes.MinSize(vd.GGroups.Nodes.Size>0))
                vd.GGroups.Nodes.MinSize(vd.GGroups.Nodes.Size>0) = vd.GGroups.Nodes.Size(vd.GGroups.Nodes.Size>0);
                vd.GGroups.Nodes.MaxSize(vd.GGroups.Nodes.Size>0) = vd.GGroups.Nodes.Size(vd.GGroups.Nodes.Size>0);
            end
        end
        function deductAllOtherGroupsFromMax(vd)
            problematicCounter = 0;
            for gid = 1:numnodes(vd.GGroups)
                startFrame = min(vd.G.Nodes.FrameIndex(vd.G.Nodes.GroupID == gid));
                endFrame = max(vd.G.Nodes.FrameIndex(vd.G.Nodes.GroupID == gid));
                maxSumMins = 0;
                for frameInd = startFrame:endFrame
                    groupsInRange = unique(vd.G.Nodes.GroupID(vd.G.Nodes.FrameIndex == frameInd));
                    groupsInRange(groupsInRange==gid) = [];
                    sumMins = sum(vd.GGroups.Nodes.MinSize(groupsInRange));
                    if sumMins > maxSumMins
                        maxSumMins=sumMins;
                    end
                end
                alternativeMaxSize = vd.totalWorms-maxSumMins;
                if alternativeMaxSize < vd.GGroups.Nodes.MaxSize(gid)
                    if alternativeMaxSize < vd.GGroups.Nodes.MinSize(gid)
                        % disp(alternativeMaxSize+ ">"
                        % +vd.GGroups.Nodes.MinSize(gid)+" error
                        % probably.alternativeMaxSize > vd.GGroups.Nodes.MinSize(gid)"); todo fix the totalWorms and bring back this "disp"
                        %vd.GGroups.Nodes.MaxSize(gid) = vd.GGroups.Nodes.MinSize(gid); %todo better
                        problematicCounter=problematicCounter+1;
                    else
                        vd.GGroups.Nodes.MaxSize(gid) = alternativeMaxSize;
                    end
                    if vd.GGroups.Nodes.MaxSize(gid) == vd.GGroups.Nodes.MinSize(gid)
                        vd.GGroups.Nodes.Size(gid) = vd.GGroups.Nodes.MaxSize(gid);
                    end
                end
            end
            disp("todo: decide what to do with this ratio "+problematicCounter+"/"+numnodes(vd.GGroups));
        end
    end
end