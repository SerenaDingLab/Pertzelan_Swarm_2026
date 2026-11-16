classdef SimAnalyzerElongation < handle
    properties
        nVideos = 5*24;%*10; % 3 times 8 workers
        totalWorms = 70;
        worldSize = 50; % mm %10
        duration = 30*60; %60*60; %sec
        
        rootFolder = DataManager.ROOT_ELONGATION;
        minVecLength= 2*20; % two worm bodylengths
        anglesPreds;
        anglesSucs;
        
        isRound = false;
        isRoamingOnly = false;
    end
    methods
        function obj = SimAnalyzerElongation(isRound, isRoamingOnly)
            if nargin > 0
                obj.isRound = isRound;
            end
            if nargin > 1
                obj.isRoamingOnly = isRoamingOnly;
            end
            if obj.isRoamingOnly
                obj.rootFolder = obj.rootFolder+"RoamingOnly";
            end
            if obj.isRound
                obj.rootFolder = obj.rootFolder+"\round";
                obj.nVideos = 10*obj.nVideos;
            else
                obj.rootFolder = obj.rootFolder+"\elongated";
            end
        end
        function createVideos(obj)
            parfor vidID = 1:obj.nVideos
                s = Sim();
                s.isRsvEllipse = false;
                s.isRound = obj.isRound;
                s.nWorms = obj.totalWorms;
                s.rsvSizeFactor = 0.5;
                s.optimalDensity = 12; % todo both high and loe
                s.worldSizeMM = obj.worldSize;
                s.opacity = 1;
                s.foodDistFromRsv = 200;%-.5;%20;%-.5;% 100; on food : off food
                s.simName = "indivudiuals"+vidID;
                s.vidFolder = obj.rootFolder;
                s.vidFPS = 1; % every step.
                s.dispVis = false;
                s.terminationCondition = Sim.TERMINATION_DURATION;
                s.duration = obj.duration;%45*60; % sec
                if obj.isRoamingOnly
                    s.avgRoamingSteps = inf; % steps
                    s.avgDwellingSteps = eps;
                end
                s.init();
                s.run();
            end
        end
        function generateVDs(obj)
            vids = dir(fullfile(obj.rootFolder, "*.avi"));
            vidPaths = string(fullfile({vids.folder}, {vids.name}));  % array of full paths
            
            totalWorms = obj.totalWorms;
            rootFolder = obj.rootFolder;
            
            parfor i = 1:numel(vidPaths)
                vd = VidData(vidPaths(i), totalWorms);
                if ~isfile(fullfile(rootFolder, "vd_" + vd.vidFileOnlyName + ".mat"))
                    vd.vidType = "sim";
                    vd.minSingleArea = 5;
                    % vd.maxSingleArea = 24;
                    vd.edgeMaxLength = 10;
                    vd.run();
                    
                    saveparfor(fullfile(rootFolder, "vd_" + vd.vidFileOnlyName + ".mat"), vd, "vd");
                end
            end
        end
        function analyzeVDs(obj)
            VDs = dir(fullfile(obj.rootFolder, "*.mat"));
            vdPaths = string(fullfile({VDs.folder}, {VDs.name}));  % array of full paths
            
            % Preallocate cell arrays for worker results
            nVids = numel(vdPaths);
            allPreds = cell(1, nVids);
            allSucs  = cell(1, nVids);
            
            parfor i = 1:nVids
                % warning("todo parfor");
                vdPath = vdPaths(i);
                dispi(i,1, nVids, "analyzing vd", vdPath);
                res = load(vdPath);
                vd = res.vd;
                
                T = vd.GGroups.Nodes;
                idx = (T.Size == T.MinSize) & (T.Size == T.MaxSize);
                ggroupKnownSizes = subgraph(vd.GGroups, idx);
                
                relevantPairs = obj.getRelevantPairs(ggroupKnownSizes);
                
                % local accumulators (normal arrays)
                localPreds = [];
                localSucs  = [];
                
                for j = 1:numel(relevantPairs)
                    p = relevantPairs(j);
                    [angPreds, angSucs] = obj.getAngles(vd, p{1});
                    if ~isempty(angPreds) && ~isempty(angSucs)
                        localPreds = [localPreds, angPreds];
                        localSucs  = [localSucs,  angSucs];
                    end
                end
                
                allPreds{i} = localPreds;
                allSucs{i}  = localSucs;
            end
            
            % Merge results (order doesn't matter)
            obj.anglesPreds = [allPreds{:}];
            obj.anglesSucs  = [allSucs{:}];
        end
        
        function plotAngleDistributions(obj, scaleToCrossSection)
            % Plot angular distributions before/after interactions and log nematic
            % alignment statistics via the angle-doubling method.
            %
            % Doubling (0-pi -> 0-2pi): a uniform half-circle maps to a uniform full
            % circle (no boundary artifact); nematic peaks at 0 and 180 deg merge
            % into a single peak detectable by Rayleigh / mean resultant length r.
            % Statistics use corrected histogram counts (same data as the plot).
            
            if nargin < 2 || isempty(scaleToCrossSection)
                scaleToCrossSection = true;
            end
            
            % --- preprocess angles ---
            predsRad = mod(obj.anglesPreds(:), 2*pi);  predsRad = predsRad(isfinite(predsRad));
            sucsRad  = mod(obj.anglesSucs(:),  2*pi);  sucsRad  = sucsRad(isfinite(sucsRad));
            
            % --- histogram (18 bins over 0-2pi; data occupies bins 1-9) ---
            nbins   = 18;
            edges   = linspace(0, 2*pi, nbins+1);
            centers = edges(1:end-1) + diff(edges)/2;
            
            predsCounts = histcounts(predsRad, edges);
            sucsCounts  = histcounts(sucsRad,  edges);
            
            % cross-section correction for elongated agents
            if scaleToCrossSection && ~obj.isRound
                shortSide = 1; longSide = 20;
                cs = shortSide .* abs(cos(centers)) + longSide .* abs(sin(centers));
                cs = cs ./ mean(cs);
                predsCounts = predsCounts ./ cs;
                sucsCounts  = sucsCounts  ./ cs;
            end
            
            % normalise to rates for plotting
            predsRates = predsCounts / sum(predsCounts);
            sucsRates  = sucsCounts  / sum(sucsCounts);
            
            upper = ceil(max([predsRates, sucsRates]) * 10) / 10;
            if ~(isfinite(upper) && upper > 0), upper = 0.1; end
            
            % --- plot ---
            figure;
            subplot(1,2,1);
            polarhistogram("BinEdges", edges, "BinCounts", predsRates, ...
                "FaceColor", [0.2 0.6 0.8], "EdgeColor", "k");
            title("before meeting (rate)");  rlim([0 upper]);
            
            subplot(1,2,2);
            polarhistogram("BinEdges", edges, "BinCounts", sucsRates, ...
                "FaceColor", [0.9 0.4 0.4], "EdgeColor", "k");
            title("after meeting (rate)");   rlim([0 upper]);
            
            % --- nematic statistics: angle-doubling on corrected histogram ---
            activeBins  = 1:9;
            centersDbl  = 2 * centers(activeBins);   % 0-pi -> 0-2pi
            
            r_before = computeR(predsCounts(activeBins), centersDbl);
            r_after  = computeR(sucsCounts(activeBins),  centersDbl);
            
            n_before = sum(predsRad <= pi);
            n_after  = sum(sucsRad  <= pi);
            % Rayleigh p from corrected histogram (consistent with r_before/r_after)
            n_eff_before = sum(predsCounts(activeBins));
            n_eff_after  = sum(sucsCounts(activeBins));
            p_before = exp(-n_eff_before * r_before^2);
            p_after  = exp(-n_eff_after  * r_after^2);
            
            % --- console output ---
            fprintf('\n=== NEMATIC ALIGNMENT (doubling method) ===\n');
            if obj.isRound
                fprintf('Agent type: ROUND\n');
            else
                fprintf('Agent type: ELONGATED (cross-section corrected)\n');
            end
            fprintf('n interactions: before=%d, after=%d\n', n_before, n_after);
            fprintf('r (corrected histogram): before=%.4f, after=%.4f\n', r_before, r_after);
            fprintf('Rayleigh p (corrected): before=%.4g, after=%.4g\n', p_before, p_after);
            if    r_after > 0.3, fprintf('-> STRONG nematic alignment\n');
            elseif r_after > 0.1, fprintf('-> MODERATE nematic alignment\n');
            else,                 fprintf('-> WEAK or NO nematic alignment\n');
            end
            fprintf('============================================\n\n');
            
            % --- log ---
            if obj.isRound
                figRef = "FigElongation_angular_round";     agentType = "round";
            else
                figRef = "FigElongation_angular_elongated"; agentType = "elongated";
            end
            logger = StatisticsLogger();
            logger.logDescriptive(figRef, "nematic_r", ...
                "Mean resultant length r (corrected, doubled)", ...
                r_after, r_before, "r", ...
                sprintf("%s: n=%d, r_before=%.4f, r_after=%.4f, p=%.4g", ...
                agentType, n_after, r_before, r_after, p_after), ...
                p_after);
            idx = logger.statsTable.FigureRef == figRef & logger.statsTable.Metric == "nematic_r";
            logger.statsTable.AnalysisType(idx) = "CircularStats";
            logger.statsTable.TestType(idx) = "Rayleigh";
            logger.statsTable.TestStatistic(idx) = r_after;
            logger.save();
            % --- nested helpers (must be last, after all executable statements) ---
            function r = computeR(weights, angles)
                w = weights(:) / sum(weights(:));
                r = abs(sum(w .* exp(1i * angles(:))));
            end
        end
        % function r = computeR(weights, angles)
        %     % Mean resultant length from weights and angles (vectors, any units).
        %     w = weights(:) / sum(weights(:));
        %     r = abs(sum(w .* exp(1i * angles(:))));
        % end
        function generateElongatedRoundComparison(obj)
            rootDir = DataManager.ROOT_ELONGATION+"\elongatedRoundComparison";
            s = Sim();
            s.vidFolder = rootDir;
            s.simName = "elongated";
            s.terminationCondition = Sim.TERMINATION_DURATION;
            s.duration = 60000; %40000; % sec
            s.init();
            s.run();
            
            af = AllFrames(s.vidFolder+"\"+s.simName+".avi",s.vidFolder+"\"+s.simName); % todo s.getVidName#
            af.plotAllFrames(true);
            af.plotMinFramesInds();
            
            sRound = copy(s);
            sRound.simName = "round";
            sRound.isRound = true;
            sRound.init();
            sRound.run();
            
            af = AllFrames(sRound.vidFolder+"\"+sRound.simName+".avi",sRound.vidFolder+"\"+sRound.simName); % todo s.getVidName#
            af.plotAllFrames(true);
            af.plotMinFramesInds();
        end
    end
    methods(Access=private)
        function relevantPairs = getRelevantPairs(obj, ggroupKnownSizes)
            G = ggroupKnownSizes;
            T = G.Nodes;
            
            % Find candidate central nodes
            isCenter = (T.Size == 2);
            
            % Preallocate cell array for the resulting subgraphs
            relevantPairs = {};
            
            for i = find(isCenter)'  % iterate over central nodes
                % Get successors and predecessors
                succ = successors(G, i);
                pred = predecessors(G, i);
                
                % Filter by size==1
                succ = succ(T.Size(succ) == 1);
                pred = pred(T.Size(pred) == 1);
                
                % Check the 2+2 condition
                % if numel(pred) == 2
                %     if numel(succ) == 2
                %         nodes = [i; succ; pred];
                %     else
                %         nodes = [i; pred];
                %     end
                %     relevantPairs{end+1} = subgraph(G, nodes); %#ok<SAGROW>
                % end
                if numel(pred) == 2 && numel(succ) == 2
                    nodes = [i; succ; pred];
                    relevantPairs{end+1} = subgraph(G, nodes); %#ok<SAGROW>
                end
            end
        end
        function [angPreds, angSucs] = getAngles_old(obj,vd, p)
            angPreds = [];
            angSucs = [];
            
            cent = find(p.Nodes.Size == 2, 1);
            
            preds = p.predecessors(cent);
            vp1 = obj.getVec(vd, p.Nodes(preds(1), :), true);
            vp2 = obj.getVec(vd, p.Nodes(preds(2), :), true);
            if ~isempty(vp1) && ~isempty(vp2)
                if isequal(vp1,vp2)
                    angPreds = 0;
                else
                    vp1 = vp1 / norm(vp1);
                    vp2 = vp2 / norm(vp2);
                    th1 = atan2(vp1(2), vp1(1));
                    th2 = atan2(vp2(2), vp2(1));
                    
                    % try CircStat2012a's circ_dist if available
                    d = circ_dist(th2, th1);   % in [-pi, pi]
                    angPreds = abs(d);
                end
            else
                return; % empty angles
            end
            %% check if the group of 2 is moving together
            if ~isempty(obj.getVec(vd, p.Nodes(cent,:))) % both moved together for enough time
                angSucs = 0;
                return;
            end
            %% if has perds andgle and the group of 2 is not moving together
            sucs = p.successors(cent);
            vs1 = obj.getVec(vd, p.Nodes(sucs(1),:));
            vs2 = obj.getVec(vd, p.Nodes(sucs(2),:));
            if ~isempty(vs1) && ~isempty(vs2)
                if isequal(vs1,vs2)
                    angSucs = 0;
                else
                    vs1 = vs1 / norm(vs1);
                    vs2 = vs2 / norm(vs2);
                    % angles
                    th1 = atan2(vs1(2), vs1(1));
                    th2 = atan2(vs2(2), vs2(1));
                    
                    % try CircStat2012a's circ_dist if available
                    d = circ_dist(th2, th1);   % in [-pi, pi]
                    angSucs = abs(d);
                end
            else
                angSucs = [];
            end
        end
        function [angPreds, angSucs] = getAngles(obj,vd, p)
            angPreds = [];
            angSucs = [];
            
            cent = find(p.Nodes.Size == 2, 1);
            centNode = p.Nodes(cent,:);
            pairNodes = vd.G.Nodes(vd.G.Nodes.GroupID==centNode.ID,:);
            meetingPoint = pairNodes.Centroid(pairNodes.NodeID == min(pairNodes.NodeID),:);
            
            preds = p.predecessors(cent);
            vp1 = obj.getVec(vd, p.Nodes(preds(1), :), meetingPoint, true);
            vp2 = obj.getVec(vd, p.Nodes(preds(2), :),meetingPoint, true);
            if ~isempty(vp1) && ~isempty(vp2)
                if isequal(vp1,vp2)
                    angPreds = 0;
                else
                    vp1 = vp1 / norm(vp1);
                    vp2 = vp2 / norm(vp2);
                    th1 = atan2(vp1(2), vp1(1));
                    th2 = atan2(vp2(2), vp2(1));
                    
                    % try CircStat2012a's circ_dist if available
                    d = circ_dist(th2, th1);   % in [-pi, pi]
                    angPreds = abs(d);
                end
            else
                return; % empty angles
            end
            %% check if the group of 2 is moving together
            if ~isempty(obj.getVec(vd, p.Nodes(cent,:), meetingPoint)) % both moved together for enough time
                angSucs = 0;
                return;
            end
            %% if has perds andgle and the group of 2 is not moving together
            sucs = p.successors(cent);
            vs1 = obj.getVec(vd, p.Nodes(sucs(1),:), meetingPoint);
            vs2 = obj.getVec(vd, p.Nodes(sucs(2),:), meetingPoint);
            if ~isempty(vs1) && ~isempty(vs2)
                if isequal(vs1,vs2)
                    angSucs = 0;
                else
                    vs1 = vs1 / norm(vs1);
                    vs2 = vs2 / norm(vs2);
                    % angles
                    th1 = atan2(vs1(2), vs1(1));
                    th2 = atan2(vs2(2), vs2(1));
                    
                    % try CircStat2012a's circ_dist if available
                    d = circ_dist(th2, th1);   % in [-pi, pi]
                    angSucs = abs(d);
                end
            else
                angSucs = [];
            end
        end
        function vec = getVec(obj, vd, ggroupNode, meetingPoint, isReverse)
            if nargin < 5
                isReverse = false;
            end
            GSub = vd.G.subgraph(vd.G.Nodes.GroupID == ggroupNode.ID);
            % distances
            T = GSub.Nodes;
            if isReverse
                T.NodeID = - T.NodeID; % to flip the vectors orientation
            end
            % [~, idxMin] = min(T.NodeID);          % index of the node with minimal NodeID
            % c0 = T.Centroid(idxMin, :);           % centroid of that node
            c0 = meetingPoint;
            dists = sqrt(sum((T.Centroid - c0).^2, 2));
            T.("Dists") = dists;            % add new node variable (modern string syntax)
            % centroid of the nearest node where distance > 10
            cand = find(T.Dists > obj.minVecLength);      % indices with distance > 10
            if isempty(cand)
                vec = [];                     % none found
            else
                [~, k] = min(T.NodeID(cand));      % pick candidate with minimal NodeID
                idx = cand(k);
                centroid = T.Centroid(idx, :);
                vec = centroid-c0;
            end
        end
    end
end

