classdef Props2GCTR < handle
    methods (Static)
        function makeG(vd)
            vd.G = digraph();
            nodeID = 1;
            prevStats = [];
            for frameIndex = 1:length(vd.propsArray)
                dispi(frameIndex,1000,length(vd.propsArray), "adding to G data, " + vd.vidFileOnlyName);
                stats = vd.propsArray{frameIndex};
                %% add nodes
                for i=1:length(stats)
                    stats(i).NodeID = nodeID;
                    nodeID = nodeID+1;
                end
                if ~(frameIndex==vd.vr.NumFrames || isempty(stats))
                    try
                        vd.G = vd.G.addnode(struct2table(stats,'AsArray', true));
                    catch ME
                        warning("addnode failed:" + ME.message);
                    end
                end
                %% add edges
                if frameIndex > 1 && ~isempty(prevStats) && ~isempty(stats)
                    [s, t] = Props2GCTR.getEdges(prevStats,stats);
                    vd.G = vd.G.addedge(s,t);
                end
                prevStats = stats;
            end
            Props2GCTR.removeNodesNearMargin(vd);
            Props2GCTR.removeLargeSteps(vd);
        end
    end
    methods(Static, Access=private)
        function [s,t] = getEdges(prevFrameStats, currentFrameStats)
            [s1, t1] = Props2GCTR.getNearestNodes(prevFrameStats, currentFrameStats);
            [t2, s2] = Props2GCTR.getNearestNodes(currentFrameStats, prevFrameStats);%flip sources and targets
            % merge
            s = [s1, s2];
            t = [t1, t2];
            st = [s ; t];
            st = unique(st','rows','stable');
            s = st(:,1)';
            t = st(:,2)';
        end
        function [s, t] = getNearestNodes(stats1, stats2)
            % Extract centroids of objects in stats1 and stats2
            centroids1 = cat(1, stats1.Centroid); % Centroids of stats1
            centroids2 = cat(1, stats2.Centroid); % Centroids of stats2
            
            % Calculate pairwise distances between centroids
            distances = sqrt(sum((centroids1 - permute(centroids2, [3, 2, 1])).^2, 2));
            
            % Find the index of the nearest centroid in stats2 for each centroid in stats1
            [~, nearestIndices] = min(distances, [], 3);
            
            s = [stats1.NodeID];
            t = [stats2(nearestIndices).NodeID];
        end
        function removeLargeSteps(vd)
            disp("removing edges of steps larger than "+vd.edgeMaxLength + " ," + vd.vidFileOnlyName);
            %numEdges = numedges(vd.G);
            %edgeLengths = zeros(numEdges, 1);
            sourceNodes = vd.G.Edges.EndNodes(:, 1);
            targetNodes = vd.G.Edges.EndNodes(:, 2);
            
            % Get centroids of the source and target nodes
            sourceCentroids = vd.G.Nodes.Centroid(sourceNodes,:);
            targetCentroids = vd.G.Nodes.Centroid(targetNodes,:);
            
            % Calculate distance between centroids
            %edgeLengths = norm(sourceCentroids - targetCentroids);
            edgeLengths = vecnorm(sourceCentroids - targetCentroids, 2, 2);
            edgesToRemove = edgeLengths > vd.edgeMaxLength;
            vd.G = rmedge(vd.G, find(edgesToRemove));
            disp("removed "+sum(edgesToRemove)+" edges, " + vd.vidFileOnlyName);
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
