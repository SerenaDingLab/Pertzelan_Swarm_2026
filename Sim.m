classdef Sim < matlab.mixin.Copyable
    properties(Constant)
        %STRAIN_N2 = "N2";
        %STRAIN_DA609 = "DA609";
        STEPS_PER_SEC_N2 = 4; % adjusting 1/20mm step to know N2 worm speed todo vidres in the costructor by worm length
        %STEPS_PER_SEC_DA609 = 7;
        
        TERMINATION_DURATION = "duration";
        TERMINATION_PATCH_CONSUMPTION = "patchConsumption";
    end
    properties
        terminationCondition = Sim.TERMINATION_PATCH_CONSUMPTION;
        %strain = "N2";
        duration = 4*60*60; % seconds
        
        % worms
        nWorms = 1500;
        positions;          % Nx20x2
        headIdx;
        nWormsCoords = 20; % 1/20mm per step ->  1/3, - 1/5 sec per step (chatGPT)
        rsvSize;
        rsvSizeFactor = 0.1; % of worldSizePX todo remove?
        rsvRightEdgeRate = 0.8;
        isRsvEllipse = true;
        ellipseShrinkFactor = .7;
        
        % canceling critical features
        isRound = false;
        isNoDensity = false;
        startOnFood = false;
        startAsFront  = false; % P2 primary control (R2-major-2): narrow structureless front, no reservoir
        frontWidthRate = 0.05;  % width of the seeded front as a fraction of the patch width (tune 0.05–0.2)
        
        % worms motion
        directionality = 2*pi*(45/360); % maybe 60
        isRoaming;
        avgRoamingSteps = 50; %inf; % steps
        avgDwellingSteps = 100; %eps;
        
        optimalDensity = 12; %per pixel
        distFromOptimalDensity;
        foodAttractionFactor = 0;
        
        % world
        worldSizeMM = 30;
        pxPerMM = 20;
        worldSizePX;
        rsvCoords;    % [x y w h]
        worldMatrix;
        
        % food
        foodPatch;
        patchCornersRoundFrac = 1;%0.7;%0.5;
        foodConsumptionRate = 0.999; %todo probably less
        foodDistFromRsv = 1 % in rsvSize units % todo remove
        foodPatchHeight = 0.4; % world size rate
        foodPatchStartRate = 0.3; % NEW: food patch start as rate of world size
        collectiveFeedingEfficiency = .2; % 1 all same consumption, 0 only the first eats
        
        % scent
        scentSigma = 50;        % current gaussian sigma
        scentMag;
        scentAng;
        scentThreshold = 0.4; % todo proprties for the rest and better names
        
        % visualizazion
        opacity = 0.1;
        pauseTime = 0;
        vidFPS = 0.1; %frame per 10 second
        dispVis = true;
        dispFood = false;
        vw;
        simName = "default";
        vidFolder = ".";
        darkMode = false;
        taggedRate = 0;
        taggedWorms;
        generateCloseup = false;
        closeup;
    end
    methods
        function obj = Sim(nWorms,worldSizeMM)
            if nargin > 0
                obj.nWorms = nWorms;
            end
            if nargin > 1
                obj.worldSizeMM = worldSizeMM;
            end
            obj.init();
        end
        function init(obj)
            % init world
            obj.worldSizePX = obj.worldSizeMM * obj.pxPerMM;%obj.nWormsCoords; %15cm
            obj.worldMatrix = zeros(obj.worldSizePX);
            
            %init food
            obj.initFoodPatch();
            
            % init the worms
            obj.positions = zeros(obj.nWorms, obj.nWormsCoords, 2);
            obj.headIdx = zeros(obj.nWorms, 1)+obj.nWormsCoords;
            if obj.startAsFront
                obj.initPositionsFront();
            elseif obj.startOnFood
                obj.initPositionsOnFood();
            elseif ~obj.isRsvEllipse
                obj.initPositions();
            else
                obj.initPositionsEllipse();
            end
            % initial roaming/dwelling
            pRD = 1/obj.avgRoamingSteps; % Roaming -> Dwelling
            pDR = 1/obj.avgDwellingSteps;  % Dwelling -> Roaming
            piR = pDR / (pRD + pDR); % Steady-state roaming probability
            obj.isRoaming = rand(obj.nWorms,1) < piR;
            % init tagged
            obj.taggedWorms = rand(obj.nWorms,1) < obj.taggedRate;
        end
        function run(obj)
            vidResSteps = obj.STEPS_PER_SEC_N2/obj.vidFPS;
            nSteps = obj.duration * obj.STEPS_PER_SEC_N2;
            mkdir(obj.vidFolder);
            obj.vw = VideoWriter(obj.vidFolder+"/"+obj.simName);
            obj.vw.FrameRate = 60*obj.vidFPS; % minute per second. 60 times faster than real.
            obj.vw.open();
            if obj.generateCloseup, obj.closeup = SimCloseup(obj); end
            if obj.dispVis % make the figure stable
                hFig = figure("Color", [0.1 0.1 0.1]);
                hAx = axes(hFig);
                obj.doStep();
                hImg = imshow(obj.createFrame(), "Parent", hAx);
                title(1+", "+osPath(obj.vidFolder+"/"+obj.simName,Path.LOCAL), ...
                    "Interpreter", "none");
                drawnow;
            end
            isFinished = false;
            i = 1;
            totaLStepsToDisp = nSteps;
            initialFoodInPatch = sum(obj.foodPatch(:));
            initialFoodInPatchEnd = obj.getPatchEndFood();
            while ~isFinished
                %for i=1:nSteps
                dispi(i,100,totaLStepsToDisp,"steps",obj.vidFolder+"\"+obj.simName);
                obj.doStep();
                if mod(i,vidResSteps) == 0
                    f = obj.createFrame();
                    obj.vw.writeVideo(f);
                    if obj.generateCloseup, obj.closeup.addFrame(f, i); end
                    if obj.dispVis
                        set(hImg, "CData", f); % not imshow to keep the figure stable
                        drawnow; % keeps it square somehow
                        title(i+"/"+totaLStepsToDisp+", "+osPath(obj.vidFolder+"/"+obj.simName,Path.LOCAL), ...
                            "Interpreter", "none");
                        pause(obj.pauseTime);
                    end
                end
                i=i+1;
                if obj.terminationCondition == obj.TERMINATION_DURATION
                    isFinished = i > nSteps;
                elseif obj.terminationCondition == obj.TERMINATION_PATCH_CONSUMPTION
                    isFinished = obj.getPatchEndFood() < 0.5*initialFoodInPatchEnd; % finished half of the food in the patch end
                    rateEaten = eps+(initialFoodInPatch-sum(obj.foodPatch(:)))/(0.925*initialFoodInPatch);% 0.952 because the last 5% slice is not computed and the one before is only half
                    totaLStepsToDisp = floor(i/rateEaten);
                else
                    error("unknown termination condition (probably typo): "+ obj.terminationCondition);
                end
            end
            obj.vw.close();
            if obj.generateCloseup, obj.closeup.close(); end
        end
    end
    methods(Static)
        function [pLeaveRoam, pLeaveDwell] = switchProbabilities(rel, baseRoam, baseDwell)
            %SWITCHPROBABILITIES Leave probabilities from the normalized density
            % mismatch rel = d(rho)/PD. Shared by updateRoaming and the
            % effective-motility figure (R2-minor-8, R1-5).
            relClamped = min(max(rel, 0), 1);
            pLeaveRoam  = (1 - relClamped) + relClamped * baseRoam;
            pLeaveDwell = relClamped * baseDwell;
            above = rel > 1;
            if any(above(:))
                excess = rel(above) - 1;
                pLeaveRoam(above)  = baseRoam * exp(-excess);
                pLeaveDwell(above) = baseDwell + (1 - baseDwell) * (1 - exp(-excess));
            end
            pLeaveRoam  = max(pLeaveRoam,  baseRoam/4);
            pLeaveDwell = max(pLeaveDwell, baseDwell/4);
        end
    end
    methods(Access=private)
        function initPositions_old(obj)
            % init the reservoir positions
            obj.rsvSize = obj.worldSizePX*obj.rsvSizeFactor;
            obj.rsvCoords = [  obj.rsvSize, ...
                obj.worldSizePX/2 - obj.rsvSize/2, ...
                obj.rsvSize, ...
                obj.rsvSize];
            
            rc = obj.rsvCoords;        % [x y w h]
            
            xmin = rc(1);
            ymin = rc(2);
            w    = rc(3);
            h    = rc(4);
            
            N = obj.nWorms;
            M = obj.nWormsCoords;
            
            % preallocate (single for memory)
            positions = zeros(N, M, 2, "single");
            
            % random center position per worm
            xs = xmin + w .* rand(N, 1, "single");
            ys = ymin + h .* rand(N, 1, "single");
            
            % replicate so all M coordinates of each worm are identical
            positions(:, :, 1) = repmat(xs, 1, M);
            positions(:, :, 2) = repmat(ys, 1, M);
            
            obj.positions = positions;
        end
        function initPositions(obj)
            % init the reservoir positions
            obj.rsvSize = obj.worldSizePX*obj.rsvSizeFactor;
            obj.rsvCoords = [  obj.rsvSize, ...
                obj.worldSizePX/2 - obj.rsvSize/2, ...
                obj.rsvSize, ...
                obj.rsvSize];
            
            rc = obj.rsvCoords;        % [x y w h]
            
            xmin = rc(1);
            ymin = rc(2);
            w    = rc(3);
            h    = rc(4);
            
            N = obj.nWorms;
            M = obj.nWormsCoords;
            
            % preallocate (single for memory)
            positions = zeros(N, M, 2, "single");
            
            % random center position per worm
            xs = xmin + w .* rand(N, 1, "single");
            ys = ymin + h .* rand(N, 1, "single");
            
            % replicate so all M coordinates of each worm are identical
            positions(:, :, 1) = repmat(xs, 1, M);
            positions(:, :, 2) = repmat(ys, 1, M);
            
            obj.positions = positions;
        end
        
        function initPositionsEllipse(obj)
            % Must be called AFTER initFoodPatch so food patch dimensions are known
            
            % Get food patch dimensions
            h = obj.worldSizePX * obj.foodPatchHeight;
            foodTop = obj.worldSizePX/2 - h/2;
            foodBottom = obj.worldSizePX/2 + h/2;
            foodLeft = obj.worldSizePX * obj.foodPatchStartRate;
            
            % Ellipse parameters
            leftWall = 1;
            freeSpace = foodLeft - leftWall;
            ellipseRight = leftWall + freeSpace * obj.rsvRightEdgeRate;
            
            % Ellipse center and radii
            cx = (leftWall + ellipseRight) / 2;
            cy = obj.worldSizePX / 2;
            rx = (ellipseRight - leftWall)*obj.ellipseShrinkFactor / 2;  % horizontal radius
            ry = (foodBottom - foodTop)*obj.ellipseShrinkFactor / 2;     % vertical radius
            
            % Store reservoir info for compatibility
            %obj.rsvSize = 2 * rx;
            obj.rsvCoords = [leftWall, foodTop, ellipseRight - leftWall, foodBottom - foodTop];
            
            N = obj.nWorms;
            M = obj.nWormsCoords;
            positions = zeros(N, M, 2, "single");
            
            % Random points INSIDE ellipse (uniform distribution)
            r = sqrt(rand(N, 1, "single"));      % sqrt for uniform area distribution
            theta = 2 * pi * rand(N, 1, "single");
            
            % Points inside ellipse
            xs = cx + rx * r .* cos(theta);
            ys = cy + ry * r .* sin(theta);
            
            % Replicate across M coordinates
            positions(:, :, 1) = repmat(xs, 1, M);
            positions(:, :, 2) = repmat(ys, 1, M);
            
            obj.positions = positions;
        end
        function initPositionsFront(obj)
            % P2 primary control (R2-major-2): seed a narrow, structureless front
            % at the LEFT edge of the food patch. No reservoir and no prior network,
            % but the front advances rightward as a wave. Tests whether the on-food
            % network is generated fresh by the wave front rather than inherited.
            % Must be called AFTER initFoodPatch so foodPatch is defined.
            N = obj.nWorms;
            M = obj.nWormsCoords;
            positions = zeros(N, M, 2, "single");
            
            xl = obj.worldSizePX * obj.foodPatchStartRate;                 % food left edge
            frontRight = xl + (obj.worldSizePX - xl) * obj.frontWidthRate; % narrow left strip
            
            mask = obj.foodPatch > 0;
            mask(:, ceil(frontRight):end) = false;          % keep only the left strip, on food
            foodLin = find(mask);
            pick = foodLin(randi(numel(foodLin), N, 1));    % uniform within the strip
            [ys, xs] = ind2sub(size(obj.foodPatch), pick);
            
            xs = single(xs) - rand(N, 1, "single");
            ys = single(ys) - rand(N, 1, "single");
            
            positions(:, :, 1) = repmat(xs, 1, M);
            positions(:, :, 2) = repmat(ys, 1, M);
            obj.positions = positions;
        end
        function initPositionsOnFood(obj)
            % P2 control: seed all agents uniformly on the food patch at t=0,
            % with no preceding off-food reservoir/network phase.
            % Must be called AFTER initFoodPatch so foodPatch is defined.
            N = obj.nWorms;
            M = obj.nWormsCoords;
            positions = zeros(N, M, 2, "single");
            
            foodLin = find(obj.foodPatch > 0);             % on-patch pixels (respects rounded corners)
            pick = foodLin(randi(numel(foodLin), N, 1));   % uniform over the patch
            [ys, xs] = ind2sub(size(obj.foodPatch), pick); % row=y, col=x
            
            % sub-pixel jitter so agents don't stack on integer centres
            xs = single(xs) - rand(N, 1, "single");
            ys = single(ys) - rand(N, 1, "single");
            
            positions(:, :, 1) = repmat(xs, 1, M);
            positions(:, :, 2) = repmat(ys, 1, M);
            obj.positions = positions;
        end
        function initFoodPatch(obj) % todo public?
            % Hardcoded roundness fraction (0 = sharp, 1 = half-circle ends)
            
            
            % --- compute rectangle geometry (same logic as before) ---
            %endRsvX = obj.rsvCoords(1) + obj.rsvCoords(3); % rsv x + width
            %xl = endRsvX + obj.foodDistFromRsv * obj.rsvCoords(3); % left part of the patch
            xl = obj.worldSizePX * obj.foodPatchStartRate; % left edge of food patch
            
            obj.scentSigma = ceil(xl/2); % make sure that we feel the food everywhere to the front
            h = obj.worldSizePX * obj.foodPatchHeight;
            
            % foodRect = [left, top, height, width]
            foodRect = [xl, obj.worldSizePX/2 - h/2, h, obj.worldSizePX - xl];
            
            % Initialize food patch
            obj.foodPatch = zeros(size(obj.worldMatrix));
            
            % --- integer rectangle bounds (clamp to matrix) ---
            rowsN = size(obj.foodPatch, 1);
            colsN = size(obj.foodPatch, 2);
            
            r1 = max(1, round(foodRect(2)));
            r2 = min(rowsN, r1 + round(foodRect(3)) - 1);
            c1 = max(1, round(foodRect(1)));
            c2 = min(colsN, c1 + round(foodRect(4)) - 1);
            
            if r2 < r1 || c2 < c1
                return; % nothing to draw
            end
            
            % Fill rectangle
            obj.foodPatch(r1:r2, c1:c2) = 1;
            
            % --- compute radius in pixels, clipped to half-height ---
            rectHeight = r2 - r1 + 1;
            radius = obj.patchCornersRoundFrac * (rectHeight / 2);
            R = max(0, floor(radius)); % integer pixel radius
            
            % if R==0 nothing to round
            if R == 0
                return;
            end
            
            % ensure radius doesn't exceed half height (safety)
            R = min(R, floor(rectHeight/2));
            
            % --- carve top-left quarter-circle ---
            top_rows = r1 : min(r1 + R - 1, r2);
            left_cols = c1 : min(c1 + R - 1, c2);
            
            if ~isempty(top_rows) && ~isempty(left_cols)
                [Cgrid, Rgrid] = meshgrid(left_cols, top_rows); % Cgrid = x, Rgrid = y
                % use center at (c1 + R, r1 + R) -- using continuous coords is fine
                cx = c1 + R - 0.5;
                cy = r1 + R - 0.5;
                dist2 = (Cgrid - cx).^2 + (Rgrid - cy).^2;
                keep = dist2 <= (R - 0.5)^2; % keep points inside quarter circle
                % inside rectangle block: keep only those pixels; others become 0
                block = obj.foodPatch(top_rows, left_cols);
                block(~keep) = 0;
                obj.foodPatch(top_rows, left_cols) = block;
            end
            
            % --- carve bottom-left quarter-circle ---
            bottom_rows = max(r1, r2 - R + 1) : r2;
            left_cols = c1 : min(c1 + R - 1, c2);
            
            if ~isempty(bottom_rows) && ~isempty(left_cols)
                [Cgrid, Rgrid] = meshgrid(left_cols, bottom_rows);
                cx = c1 + R - 0.5;
                cy = r2 - R + 1 - 0.5; % center R pixels above the bottom edge
                dist2 = (Cgrid - cx).^2 + (Rgrid - cy).^2;
                keep = dist2 <= (R - 0.5)^2;
                block = obj.foodPatch(bottom_rows, left_cols);
                block(~keep) = 0;
                obj.foodPatch(bottom_rows, left_cols) = block;
            end
        end
        
        function doStep(obj)
            % one simulation step: worms optionally advance their head by 1 unit
            obj.updateWorldMatrix();
            obj.updateDistFromOptimalDensities();
            obj.computeScent();
            obj.updateRoaming();
            [bestXY, idxScent, idxLonely, idxSocial] = obj.assignRoamersToStrategies();
            
            obj.doStepScent(idxScent);
            obj.doStepLonely(idxLonely);
            obj.doStepSocial(idxSocial, bestXY);
            
            obj.eat();
        end
        
        function updateWorldMatrix(obj)
            % read sizes
            W = obj.worldSizePX;
            % flatten positions and map to integer cell indices (crop decimals)
            pos = obj.positions;                       % N x M x 2
            xs = pos(:,:,1); ys = pos(:,:,2);
            xs = floor(xs(:)); ys = floor(ys(:));      % crop decimal part
            % build linear indices and accumulate counts
            lin = sub2ind([W, W], ys, xs);             % row = y, col = x
            countsVec = accumarray(lin, 1, [W*W, 1]);  % W*W x 1
            % reshape to matrix (rows = 1..W correspond to y)
            obj.worldMatrix(:) = reshape(countsVec, W, W);
        end
        function updateDistFromOptimalDensities(obj)% distance from optimal density. too low is better than too high
            obj.distFromOptimalDensity = obj.worldMatrix - obj.optimalDensity;
            obj.distFromOptimalDensity(obj.distFromOptimalDensity>0) = 3*obj.distFromOptimalDensity(obj.distFromOptimalDensity>0);
            obj.distFromOptimalDensity = abs(obj.distFromOptimalDensity);
            if obj.isNoDensity
                obj.distFromOptimalDensity(:) = obj.optimalDensity;
            end
        end
        function updateRoaming(obj)
            % Density-dependent roaming update (corrected above-optimal behavior)
            %
            % - rel = 0  -> p_leave_roam = 1, p_leave_dwell = 0
            % - rel = 1  -> p_leave_roam = base_leave_roam, p_leave_dwell = base_leave_dwell
            % - rel > 1  -> p_leave_roam -> 0, p_leave_dwell -> 1 (as rel grows)
            %
            % Note: alpha controls how fast probabilities saturate above optimal.
            
            % base leave probabilities at optimal density
            base_leave_roam  = 1 / obj.avgRoamingSteps;
            base_leave_dwell = 1 / obj.avgDwellingSteps;
            
            N = obj.nWorms;
            M = obj.nWormsCoords;
            W = double(obj.worldSizePX);
            
            % --- per-worm summed distance from optimal density ---
            posX = floor(obj.positions(:,:,1)); % N x M
            posY = floor(obj.positions(:,:,2)); % N x M
            posX = min(max(posX, 1), W);
            posY = min(max(posY, 1), W);
            
            linIdx = sub2ind([W, W], posY, posX); % N x M
            vals = reshape(obj.distFromOptimalDensity(linIdx), N, M);
            wormDensitySum = sum(vals, 2); % N x 1
            
            % --- normalized relative to optimal ---
            optSum = double(M) * obj.optimalDensity;
            rel = wormDensitySum ./ optSum; % rel in [0, inf)
            
            % % --- interpolate for 0 <= rel <= 1 ---
            % rel_clamped = min(max(rel, 0), 1);
            % p_leave_roam  = (1 - rel_clamped) * 1 + rel_clamped * base_leave_roam;  % from 1 -> base
            % p_leave_dwell = (1 - rel_clamped) * 0 + rel_clamped * base_leave_dwell; % from 0 -> base
            % 
            % % --- above optimal: move p_leave_roam down toward 0, p_leave_dwell up toward 1 ---
            % aboveMask = rel > 1;
            % if any(aboveMask)
            %     excess = rel(aboveMask) - 1; % how far above optimal
            %     alpha = 1.0; % tune: larger -> faster saturation
            %     % decrease probability to leave roaming (decays to 0)
            %     p_leave_roam(aboveMask)  = base_leave_roam .* exp(-alpha * excess);
            %     % increase probability to leave dwelling (rises to 1)
            %     p_leave_dwell(aboveMask) = base_leave_dwell + (1 - base_leave_dwell) .* (1 - exp(-alpha * excess));
            % end
            % 
            % % --- exact zero rule (optional but explicit) ---
            % zeroMask = (wormDensitySum == 0);
            % if any(zeroMask)
            %     p_leave_roam(zeroMask)  = 1;
            %     p_leave_dwell(zeroMask) = 0;
            % end
            % epsLeaveRoam = base_leave_roam/4;
            % epsLeaveDwell = base_leave_dwell/4;
            % p_leave_roam(p_leave_roam < epsLeaveRoam) = epsLeaveRoam;
            % p_leave_dwell(p_leave_dwell < epsLeaveDwell) = epsLeaveDwell;
                        [p_leave_roam, p_leave_dwell] = Sim.switchProbabilities(rel, base_leave_roam, base_leave_dwell);
            % --- stochastic update ---
            r = rand(N,1);
            toDwell = obj.isRoaming & (r < p_leave_roam);   % roaming -> dwelling
            toRoam  = ~obj.isRoaming & (r < p_leave_dwell); % dwelling -> roaming
            
            obj.isRoaming(toDwell) = false;
            obj.isRoaming(toRoam)  = true;
        end
        
        function computeScent(obj)
            % computeScent - distance-transform propagation with exponential decay
            % OPTIMIZED: Uses 50x50 downsampling for speed
            
            A = single(obj.foodPatch);
            sz = size(A);
            
            % trivial / constant cases
            minA = min(A(:));
            maxA = max(A(:));
            if maxA == minA
                obj.scentMag = A;
                obj.scentAng = zeros(sz, 'single');
                return;
            end
            
            % normalize to [0,1] for stable parameters
            A0 = (A - minA) ./ (maxA - minA);
            
            % resize down for computation
            A0_small = imresize(A0, [150, 150], 'bilinear');
            
            % ---------- PARAMETERS ----------
            nLevels = 64;
            decayRadius = 150 * 0.9;  % scaled for 50x50 image
            tol = 0.01;
            beta = -log(tol) / decayRadius;
            % --------------------------------
            
            levels = linspace(0, 1, nLevels);
            propagated = -inf(150, 150, 'single');
            
            % compute on small image
            for k = nLevels:-1:1
                lvl = levels(k);
                M = (A0_small >= lvl);
                if ~any(M(:))
                    continue;
                end
                d = bwdist(M, 'euclidean');
                cand = lvl .* exp(-beta .* d);
                propagated = max(propagated, cand);
            end
            
            scentMagNorm_small = max(A0_small, max(propagated, 0));
            
            % compute gradients on small image first (before resize corruption)
            % [Gx_small, Gy_small] = imgradientxy(scentMagNorm_small, 'sobel');
            [Gx_small, Gy_small] = gradient(scentMagNorm_small);
            
            scentAng_small = atan2(Gy_small, Gx_small);
            
            % detect 3x3 constant neighborhoods and assign random angle to the center pixels
            local_max = imdilate(scentMagNorm_small, ones(3,3));
            local_min = imerode(scentMagNorm_small, ones(3,3));
            const_mask = (local_max == local_min);          % true where the 3x3 block is constant
            nConst = nnz(const_mask);
            if nConst > 0
                scentAng_small(const_mask) = single(2*pi*rand(nConst,1))-pi;
            end
            
            % resize back - use 'nearest' for angles to avoid averaging circular values
            scentMagNorm = imresize(scentMagNorm_small, sz, 'bilinear');
            scentAng = imresize(scentAng_small, sz, 'nearest');
            
            % preserve original food values in magnitude
            scentMagNorm = max(A0, scentMagNorm);
            
            % map back to original range
            obj.scentMag = single(scentMagNorm .* (maxA - minA) + minA);
            obj.scentAng = scentAng;
        end
        function [bestXY, idxScent, idxLonely, idxSocial] = assignRoamersToStrategies(obj)
            % update opsitions
            idxRoam = find(obj.isRoaming);
            if isempty(idxRoam)
                bestXY = [];
                idxScent = [];
                idxLonely = [];
                idxSocial = [];
                return
            end
            [idxScent, pGuided] = obj.getScentGuidedWorms(idxRoam);
            idxRoam = setdiff(idxRoam, idxScent);
            [neighborsXY, neighborLin, idxList] = obj.get8NeighborsFloor(idxRoam);
            [neighborsXY, neighborLin, idxList] = obj.removeNeighborsIntersectingWithTheSameWorm(neighborsXY, neighborLin, idxList);
            [bestXY, bestLin, idxLonely, idxSocial] = obj.getBestDensityNeighbour(neighborLin, neighborsXY, idxList);
            if obj.isNoDensity % lonly only
                idxLonely = [idxLonely ; idxSocial];
                idxSocial(idxSocial) = [];
            end
        end
        function doStepScent(obj, idxScent)
            if isempty(idxScent)
                return
            end
            
            M = obj.nWormsCoords;
            
            oldHead = obj.headIdx;                    % N x 1
            newHead = mod(oldHead, M) + 1;            % N x 1 (circular +1)
            
            % prepare coordinates & new-head indices for the subset
            [hx, hy, tx, ty, newInd2D, newH] = obj.prepareHeadTargets(idxScent, oldHead, newHead);
            
            % sample scent angle at head pixel coordinates (floor snapping)
            [H, W] = size(obj.scentAng);
            %xi = floor(hx);
            %yi = floor(hy);
            xi = round(hx);
            yi = round(hy);
            xi = max(1, min(W, xi));
            yi = max(1, min(H, yi));
            sAng = obj.scentAng(sub2ind([H, W], yi, xi));  % Kx1
            
            % direction vectors from scent angle (unit length)
            vx = cos(sAng);
            vy = sin(sAng);
            
            % compute noisy, unit-length step and clamp to world
            [nx, ny] = obj.computeStepFromVectors(hx, hy, vx, vy);
            
            % write new heads and update head indices for this subset
            obj.writeNewHeads(idxScent, newH, newInd2D, nx, ny);
        end
        function doStepLonely(obj, idxLonely) % tail-head + noise. basically correlated random walk (natural choice of memory)
            if isempty(idxLonely)
                return
            end
            
            M = obj.nWormsCoords;
            
            oldHead = obj.headIdx;                    % N x 1
            newHead = mod(oldHead, M) + 1;            % N x 1 (circular +1)
            
            % prepare coordinates & new-head indices for the subset
            [hx, hy, tx, ty, newInd2D, newH] = obj.prepareHeadTargets(idxLonely, oldHead, newHead);
            
            % direction vectors: head <- tail  (vector from tail to head)
            vx = hx - tx;
            vy = hy - ty;
            
            % compute noisy, unit-length step and clamp to world
            [nx, ny] = obj.computeStepFromVectors(hx, hy, vx, vy);
            
            % write new heads and update head indices for this subset
            obj.writeNewHeads(idxLonely, newH, newInd2D, nx, ny);
        end
        function doStepSocial(obj, idxSocial, bestXY)
            % idxSocial: kx1 list of worm indices (global)
            % bestXY: kx2 matrix of [x y] coordinates for chosen best neighbour,
            %        must be aligned with idxSocial (same order)
            
            if isempty(idxSocial)
                return
            end
            bestXY = bestXY+0.5; %centers of the "floored" cells
            oldHead = obj.headIdx;
            newHead = mod(oldHead, obj.nWormsCoords) + 1;
            
            % prepare head coordinates and new-head slot indices
            [hx, hy, ~, ~, newInd2D, newH] = obj.prepareHeadTargets(idxSocial, oldHead, newHead);
            
            % direction vectors: head -> bestXY
            bx = bestXY(:,1);
            by = bestXY(:,2);
            vx = bx - hx;
            vy = by - hy;
            
            % compute noisy, unit-length step and clamp
            [nx, ny] = obj.computeStepFromVectors(hx, hy, vx, vy);
            
            % write new heads and update head indices
            obj.writeNewHeads(idxSocial, newH, newInd2D, nx, ny);
        end
        
        function eat(obj)
            % Apply food consumption under each worm head:
            % each head multiplies the pixel by obj.foodConsumptionRate (multiplicative per head)
            
            W = double(obj.worldSizePX);
            N = obj.nWorms;
            M = obj.nWormsCoords;
            
            % get head positions (one per worm)
            rows = (1:N).';
            cols = obj.headIdx(:);                      % N x 1, values in 1..M
            ind2D = sub2ind([N, M], rows, cols);        % indices into positions NxM
            
            hx = floor(obj.positions(:,:,1)); hx = hx(ind2D);   % N x 1
            hy = floor(obj.positions(:,:,2)); hy = hy(ind2D);   % N x 1
            
            % clamp to valid pixel coords
            hx = min(max(hx, 1), W);
            hy = min(max(hy, 1), W);
            
            % linear indices into foodPatch (W x W)
            lin = sub2ind([W, W], hy, hx);             % N x 1
            
            % count how many heads fall on each pixel
            counts = accumarray(lin, 1, [W*W, 1]);     % W*W x 1
            ix = find(counts);
            if isempty(ix)
                return
            end
            
            % apply multiplicative consumption: value -> value * rate^count
            % 1 all eat the same, 0 only one agent eats
            k = 1 / obj.collectiveFeedingEfficiency;
            effectiveN = 1 + (counts(ix)-1) ./ (1 + k*(counts(ix)-1));
            powvals    = obj.foodConsumptionRate .^ effectiveN;   % vector of length nnz
            %powvals = obj.foodConsumptionRate .^ counts(ix);  % vector of length nnz
            oldvals = obj.foodPatch(ix);                      % works for sparse or full
            obj.foodPatch(ix) = oldvals .* powvals;
        end
        function sliceSum = getPatchEndFood(obj)
            n = obj.worldSizePX;
            sliceWidth = floor(n/20);
            idxStart = n - 2*sliceWidth + 1;
            idxEnd   = n - sliceWidth;
            sliceSum = sum(obj.foodPatch(:, idxStart:idxEnd), "all");
        end
        
        function f = createFrame(obj)
            M = obj.worldMatrix *obj.opacity;
            M(M>1) = 1;
            M = 1-M;
            
            if obj.dispFood
                MFood = obj.foodPatch;% * obj.opacity;
                foodThresh = 0.1;
                muchFood = MFood;
                muchFood(muchFood<foodThresh) = 0;
                littleFood = MFood;
                littleFood(littleFood>=foodThresh) = 0;
                %muchFood = muchFood*.2;
                %littleFood = littleFood*.2;
                littleFood(littleFood > 0 & littleFood < foodThresh/3) = foodThresh/3;
                intensityFactor = .5;
                r = M - intensityFactor*muchFood;
                g = M - intensityFactor*(muchFood + littleFood);
                b = M - intensityFactor*littleFood;
                rgb = cat(3, r, g, b);
                rgb = min(max(rgb, 0), 1);
                f = rgb;
            elseif obj.taggedRate > 0
                f = cat(3, M, M, M);
                pos = round(obj.positions(obj.taggedWorms, :, :));
                idx = sub2ind(size(f, 1:2), pos(:, :, 2), pos(:, :, 1));
                numPixels = size(f, 1) * size(f, 2);
                goodColor = [1, 0, 1]; % Use [1, 0, 1] if rgb is double in range [0, 1]
                f(idx) = goodColor(1);
                f(idx + numPixels) = goodColor(2);
                f(idx + 2 * numPixels) = goodColor(3);
            else
                f = M;
            end
            if obj.darkMode
                f = (max(f(:))-f)/2;
            end
        end
        
        % linear indexing trick to efficiently get the worms directions etc.
        function [scentIdx, pGuided] = getScentGuidedWorms(obj, roamIdx, foodThreshold, foodSoftness, scentSoftness)
            %GETSCENTGUIDEDWORMS Decide which roaming worms are guided by scent,
            %considering both food and local scent magnitude.
            %
            % Inputs:
            %   roamIdx       : vector of worm indices currently roaming
            %   foodThreshold : food above which guidance probability ~ 0 (default 0.2)
            %   foodSoftness  : transition width for food logistic (default 0.05)
            %   scentThreshold: scent magnitude above which probability rises (default 0.5)
            %   scentSoftness : transition width for scent logistic (default 0.05)
            %
            % Outputs:
            %   guidedIdx : subset of roamIdx deemed scent-guided
            %   pGuided   : combined probability for each worm in roamIdx
            
            if nargin < 3 || isempty(foodThreshold), foodThreshold = 0.2; end
            if nargin < 4 || isempty(foodSoftness),  foodSoftness  = 0.05; end
            if nargin < 5 || isempty(scentSoftness),  scentSoftness  = 0.05; end
            
            food = obj.foodPatch;
            scent = obj.scentMag;
            [H, W] = size(food);
            
            headIdxs = obj.headIdx(roamIdx);
            
            % Vectorized head positions
            linIdxs = sub2ind([size(obj.positions,1), size(obj.positions,2)], roamIdx(:), headIdxs(:));
            xq = obj.positions(:,:,1); xq = xq(linIdxs);
            yq = obj.positions(:,:,2); yq = yq(linIdxs);
            
            % Snap to pixel coordinates
            xi = max(1, min(W, floor(xq)));
            yi = max(1, min(H, floor(yq)));
            
            % --- Step 1: Food-based logistic ---
            fAtHead = food(sub2ind([H,W], yi, xi));
            pFood = 1 ./ (1 + exp((fAtHead - foodThreshold) ./ max(foodSoftness, eps)));
            
            % --- Step 2: Scent-based logistic ---
            sAtHead = scent(sub2ind([H,W], yi, xi));
            pScent = 1 ./ (1 + exp(-(sAtHead - obj.scentThreshold) ./ max(scentSoftness, eps)));
            
            % --- Step 3: Combine probabilities (intersection) ---
            pGuided = pFood .* pScent;
            
            % --- Step 4: Stochastic draw ---
            guidedMask = rand(size(pGuided)) < pGuided;
            scentIdx = roamIdx(guidedMask);
        end
        
        function [hx, hy, tx, ty, newInd2D, newH] = prepareHeadTargets(obj, idxSubset, oldHeadAll, newHeadAll)
            % Returns head coords (hx,hy), target-slot coords (tx,ty) which are
            % the contents of the new head ring-buffer slot (or a substitute when
            % obj.isRound), and the linear 2-D indices for the new slots (newInd2D)
            % and the new head indices (newH).
            %
            % Minimal change: when obj.isRound is true, choose tx,ty from the slot
            % approximately opposite the head (floor(M/2) away) so direction vector
            % is long and preserves correlated random-walk behavior.
            
            idxSubset = idxSubset(:);
            
            N = obj.nWorms;
            M = obj.nWormsCoords;
            
            oldH = oldHeadAll(idxSubset);    % k x 1
            newH = newHeadAll(idxSubset);    % k x 1
            
            % 2D indices into N x M matrices
            headInd2D = sub2ind([N, M], idxSubset, oldH); % head slot
            newInd2D  = sub2ind([N, M], idxSubset, newH); % new head slot (where we will write)
            
            % extract coordinates from the 3D positions array
            posX = obj.positions(:,:,1); % N x M
            posY = obj.positions(:,:,2); % N x M
            
            hx = posX(headInd2D); hy = posY(headInd2D);   % current head coords (k x 1)
            
            % --- KEY CHANGE: when round worms are used, use the slot opposite the head
            % rather than the immediate tail slot that will be overwritten. This gives a
            % longer, meaningful direction vector (diameter of the patch) and prevents
            % tiny vectors that -> random angles.
            if obj.isRound
                halfStep = floor(M/2);
                % compute opposite indices (vectorized)
                oppIdx = mod(oldH - 1 + halfStep, M) + 1;        % k x 1 (1..M)
                oppInd2D = sub2ind([N, M], idxSubset, oppIdx);
                tx = posX(oppInd2D);
                ty = posY(oppInd2D);
            else
                % original behaviour: tx/ty == contents of the new head slot (the overwritten tail)
                tx = posX(newInd2D); ty = posY(newInd2D);     % content of new head slot (k x 1)
            end
        end
        
        function [nx, ny] = computeStepFromVectors(obj, hx, hy, vx, vy)
            % Given head coords hx,hy and direction vectors vx,vy (k x 1 each),
            % compute a noisy unit-length step and clamp coordinates to world bounds.
            %
            % Uses obj.directionality and obj.worldSizePX.
            
            W = double(obj.worldSizePX);
            k = numel(hx);
            
            r = hypot(vx, vy);                    % k x 1
            baseAng = atan2(vy, vx);              % k x 1
            
            % add directional noise
            noise = (2*rand(k,1) - 1) * obj.directionality; % ±directionality
            newAng = baseAng + noise;
            
            % where direction vector is (near) zero -> pick fully random angle
            zeroMask = r < 1e-12;
            if any(zeroMask)
                newAng(zeroMask) = 2*pi*rand(nnz(zeroMask), 1);
            end
            
            % unit step
            ux = cos(newAng);
            uy = sin(newAng);
            nx = hx + ux;
            ny = hy + uy;
            
            % clamp to bounds
            nx = min(max(nx, 1), W);
            ny = min(max(ny, 1), W);
        end
        function writeNewHeads(obj, idxSubset, newH, newInd2D, nx, ny)
            idxSubset = idxSubset(:);
            k = numel(idxSubset);
            if k == 0
                return;
            end
            
            N = obj.nWorms;
            M = obj.nWormsCoords;
            posClass = class(obj.positions);
            W = double(obj.worldSizePX);
            
            % --- STEP 0: capture previous state ---
            oldH = obj.headIdx(idxSubset);
            headInd2D_old = sub2ind([N, M], idxSubset, oldH);
            posX_all = double(obj.positions(:,:,1));
            posY_all = double(obj.positions(:,:,2));
            oldHx = posX_all(headInd2D_old);
            oldHy = posY_all(headInd2D_old);
            
            % --- STEP 1: write new head & update headIdx ---
            indX3 = sub2ind([N, M, 2], idxSubset, newH, ones(k,1));
            indY3 = sub2ind([N, M, 2], idxSubset, newH, 2*ones(k,1));
            obj.positions(indX3) = nx;
            obj.positions(indY3) = ny;
            obj.headIdx(idxSubset) = newH;
            
            if ~obj.isRound
                return;
            end
            
            % -----------------------
            % ROUND PATH: create cluster + translated tail
            % -----------------------
            hx_all = double(nx(:));
            hy_all = double(ny(:));
            
            % Movement vector (how far the head moved)
            dx_move = hx_all - oldHx;  % k x 1
            dy_move = hy_all - oldHy;  % k x 1
            
            % Short preserved tail
            histLen = min(max(2, round(M*0.15)), M-1);
            circleLen = M - histLen;
            
            % Capture preserved history and TRANSLATE it by the movement vector
            if histLen > 0
                prevOffsets = 0:(histLen-1);
                prevSlots = mod(oldH(:,ones(1,histLen)) - prevOffsets - 1, M) + 1;
                rowsMatPrev = idxSubset(:, ones(1,histLen));
                linPrev = sub2ind([N, M], rowsMatPrev(:), prevSlots(:));
                prevXvals = posX_all(linPrev);
                prevYvals = posY_all(linPrev);
                prevXvals = reshape(prevXvals, k, histLen);
                prevYvals = reshape(prevYvals, k, histLen);
                
                % KEY FIX: translate the tail coordinates by the movement vector
                prevXvals = prevXvals + dx_move(:, ones(1, histLen));
                prevYvals = prevYvals + dy_move(:, ones(1, histLen));
            else
                prevXvals = zeros(k,0);
                prevYvals = zeros(k,0);
            end
            
            % Create body cluster
            nBody = max(circleLen - 1, 0);
            desiredArea = 20;
            r_base = sqrt(desiredArea / pi);
            r = r_base * 0.8;
            
            wormIds = double(idxSubset(:));
            if nBody > 0
                baseAngles = linspace(0, 2*pi, nBody+1);
                baseAngles(end) = [];
                phase = mod(wormIds * 0.927, 2*pi);
                phaseMat = phase(:, ones(1, nBody));
                Pmat = (0:(nBody-1));
                Pmat = Pmat(ones(k,1), :);
                jitter = 0.12 * sin(0.41*wormIds(:,ones(1,nBody)) + 0.73*Pmat);
                Angles = baseAngles(ones(k,1), :) + phaseMat + jitter;
                
                radFactor = 0.3 + 0.7 * (0.5 + 0.5*sin(0.37*wormIds(:,ones(1,nBody)) + 0.21*Pmat));
                Rvals = r .* radFactor;
                
                Xc = hx_all(:, ones(1, nBody)) + Rvals .* cos(Angles);
                Yc = hy_all(:, ones(1, nBody)) + Rvals .* sin(Angles);
            else
                Xc = zeros(k,0);
                Yc = zeros(k,0);
            end
            
            % Assemble all M slots
            tmpAll = zeros(k, M, 2, 'double');
            tmpAll(:,1,1) = hx_all;
            tmpAll(:,1,2) = hy_all;
            if nBody > 0
                tmpAll(:, 2:circleLen, 1) = Xc(:, 1:nBody);
                tmpAll(:, 2:circleLen, 2) = Yc(:, 1:nBody);
            end
            if histLen > 0
                tmpAll(:, circleLen+1 : M, 1) = prevXvals;
                tmpAll(:, circleLen+1 : M, 2) = prevYvals;
            end
            
            % Clamp to world bounds
            tmpAll(:,:,1) = min(max(tmpAll(:,:,1), 1), W);
            tmpAll(:,:,2) = min(max(tmpAll(:,:,2), 1), W);
            
            % Write back all M slots
            tmp_cast = cast(tmpAll, posClass);
            offsetsSlots = mod(newH(:,ones(1,M)) - 1 + (0:(M-1)), M) + 1;
            rowsMat = idxSubset(:, ones(1, M));
            
            linX3 = sub2ind([N, M, 2], rowsMat(:), offsetsSlots(:), ones(k*M,1));
            linY3 = sub2ind([N, M, 2], rowsMat(:), offsetsSlots(:), 2*ones(k*M,1));
            tmpX = tmp_cast(:,:,1);
            tmpY = tmp_cast(:,:,2);
            obj.positions(linX3) = tmpX(:);
            obj.positions(linY3) = tmpY(:);
        end
        function writeNewHeads_old(obj, idxSubset, newH, newInd2D, nx, ny)
            % WRITENEWHEADS - robust update of head & body coordinates (vectorized)
            % - preserves continuous precision (do all internal math in double)
            % - generates a compact cluster of points in front of the head
            % - appends a short preserved head-history tail (so motion correlation kept)
            % - always overwrites all M slots for updated worms
            %
            % Inputs: idxSubset (kx1), newH (kx1), newInd2D (kx1, unused), nx, ny (kx1)
            idxSubset = idxSubset(:);
            k = numel(idxSubset);
            if k == 0
                return;
            end
            
            N = obj.nWorms;
            M = obj.nWormsCoords;
            posClass = class(obj.positions);    % keep original storage type
            W = double(obj.worldSizePX);
            
            % --- STEP 0: capture previous-state BEFORE any writes (use double) ---
            oldH = obj.headIdx(idxSubset);                       % k x 1
            headInd2D_old = sub2ind([N, M], idxSubset, oldH);    % k x 1
            posX_all = double(obj.positions(:,:,1));             % N x M (double)
            posY_all = double(obj.positions(:,:,2));             % N x M (double)
            oldHx = posX_all(headInd2D_old);                     % k x 1
            oldHy = posY_all(headInd2D_old);                     % k x 1
            
            % --- short preserved tail (small number avoids big static blocks) ---
            % Recommended: small tail to keep motion correlation but avoid large static block
            histLen = min( max(2, round(M*0.15)), M-1 ); % ~3 for M=20
            circleLen = M - histLen; % number of slots used for head+cluster
            
            % capture preserved head-history (newest -> oldest) as continuous doubles
            if histLen > 0
                prevOffsets = 0:(histLen-1);
                prevSlots = mod(oldH(:,ones(1,histLen)) - prevOffsets - 1, M) + 1; % k x histLen
                rowsMatPrev = idxSubset(:, ones(1,histLen));                      % k x histLen
                linPrev = sub2ind([N, M], rowsMatPrev(:), prevSlots(:));          % (k*histLen)x1
                prevXvals = posX_all(linPrev);
                prevYvals = posY_all(linPrev);
                prevXvals = reshape(prevXvals, k, histLen); % k x histLen (double)
                prevYvals = reshape(prevYvals, k, histLen); % k x histLen
            else
                prevXvals = zeros(k,0);
                prevYvals = zeros(k,0);
            end
            
            % --- STEP 1: atomic write of new head coords & update headIdx ---
            indX3 = sub2ind([N, M, 2], idxSubset, newH, ones(k,1));
            indY3 = sub2ind([N, M, 2], idxSubset, newH, 2*ones(k,1));
            % write heads (these are continuous nx,ny; keep double until cast at end)
            obj.positions(indX3) = nx;
            obj.positions(indY3) = ny;
            obj.headIdx(idxSubset) = newH;
            
            % if not round: head already written, done
            if ~obj.isRound
                return;
            end
            
            % -----------------------
            % ROUND PATH: build tight cluster of points in front of head
            % -----------------------
            hx_all = double(nx(:)); hy_all = double(ny(:)); % k x 1 double
            
            % exactly how many body points (excluding head) we need:
            nBody = max(circleLen - 1, 0); % this + head = circleLen total front points
            
            % choose a compact cluster radius (tight group)
            desiredArea = 20;
            r_base = sqrt(desiredArea / pi); % ~2.52
            % tighten a bit to get compact group
            r = r_base * 0.8; % ~2.0
            
            % deterministic per-worm variations to avoid perfect symmetry
            wormIds = double(idxSubset(:));
            if nBody > 0
                baseAngles = linspace(0, 2*pi, nBody+1); baseAngles(end) = []; % 1 x nBody
                % per-worm phase + small jitter:
                phase = mod(wormIds * 0.927, 2*pi);
                phaseMat = phase(:, ones(1, nBody));
                Pmat = (0:(nBody-1)); Pmat = Pmat(ones(k,1), :);
                jitter = 0.12 * sin(0.41*wormIds(:,ones(1,nBody)) + 0.73*Pmat); % k x nBody
                Angles = baseAngles(ones(k,1), :) + phaseMat + jitter; % k x nBody
                
                % radius per-point to make shape less regular (0.3..1.0)*r
                radFactor = 0.3 + 0.7 * (0.5 + 0.5*sin(0.37*wormIds(:,ones(1,nBody)) + 0.21*Pmat));
                Rvals = r .* radFactor; % k x nBody
                
                Xc = hx_all(:, ones(1, nBody)) + Rvals .* cos(Angles); % k x nBody
                Yc = hy_all(:, ones(1, nBody)) + Rvals .* sin(Angles); % k x nBody
            else
                Xc = zeros(k,0); Yc = zeros(k,0);
            end
            
            % assemble continuous coordinates for all M slots (k x M x 2)
            tmpAll = zeros(k, M, 2, 'double');
            tmpAll(:,1,1) = hx_all; tmpAll(:,1,2) = hy_all; % head at slot 1
            if nBody > 0
                tmpAll(:, 2:circleLen, 1) = Xc(:, 1:nBody);
                tmpAll(:, 2:circleLen, 2) = Yc(:, 1:nBody);
            end
            if histLen > 0
                tmpAll(:, circleLen+1 : M, 1) = prevXvals; % preserved history, newest->oldest
                tmpAll(:, circleLen+1 : M, 2) = prevYvals;
            end
            
            % clamp continuous coords to world bounds
            tmpAll(:,:,1) = min(max(tmpAll(:,:,1), 1), W);
            tmpAll(:,:,2) = min(max(tmpAll(:,:,2), 1), W);
            
            % -------- Avoid early rounding / integerization --------
            % IMPORTANT: do not floor/round tmpAll or convert to integer here.
            % Keep continuous values (double), we will cast to posClass at the end.
            % This prevents unintended quantization that produces 45-degree biases.
            
            % write back all M slots for each worm (cast only at the end)
            tmp_cast = cast(tmpAll, posClass); % convert to storage type once
            offsetsSlots = mod(newH(:,ones(1,M)) - 1 + (0:(M-1)), M) + 1; % k x M
            rowsMat = idxSubset(:, ones(1, M));                         % k x M
            
            linX3 = sub2ind([N, M, 2], rowsMat(:), offsetsSlots(:), ones(k*M,1));
            linY3 = sub2ind([N, M, 2], rowsMat(:), offsetsSlots(:), 2*ones(k*M,1));
            tmpX = tmp_cast(:,:,1);
            tmpY = tmp_cast(:,:,2);
            obj.positions(linX3) = tmpX(:);
            obj.positions(linY3) = tmpY(:);
        end
        
        function templates = getRoundTemplates(obj, nOffsets)
            % templates = getRoundTemplates(nOffsets)
            % returns 1x8 cell array, each entry is nOffsets x 2 double [dx,dy]
            % The k-th template corresponds to behind direction angle = (k-1)*pi/4,
            % i.e. bin 1 -> angle 0, bin 2 -> pi/4, ... bin 8 -> 7*pi/4 (consistent with binIdx mapping).
            
            persistent cacheKeys cacheVals
            if isempty(cacheKeys)
                cacheKeys = {};
                cacheVals = {};
            end
            
            key = sprintf("roundT_%d", nOffsets);
            % fast cache lookup
            idx = find(strcmp(cacheKeys, key), 1);
            if ~isempty(idx)
                templates = cacheVals{idx};
                return;
            end
            
            % build canonical disk template (canonical behind = [-1,0], angle = pi)
            r = sqrt(double(nOffsets) / pi);
            R = max(1, ceil(r));
            % build mask
            [XX, YY] = meshgrid(-R:R, -R:R);
            mask = (XX.^2 + YY.^2) <= r^2;
            mask(XX == 0 & YY == 0) = false; % remove center
            baseOffs = double([XX(mask), YY(mask)]); % [dx,dy]
            
            % ensure uniqueness and sort by distance
            baseOffs = unique(baseOffs, 'rows', 'stable');
            d2 = sum(baseOffs.^2, 2);
            [~, ord] = sort(d2);
            baseOffs = baseOffs(ord, :);
            
            % ensure at least nOffsets entries by expanding R if needed
            it = 0;
            while size(baseOffs,1) < nOffsets && it < 50
                it = it + 1;
                R = R + 1;
                [XX, YY] = meshgrid(-R:R, -R:R);
                mask = (XX.^2 + YY.^2) <= r^2;
                mask(XX == 0 & YY == 0) = false;
                baseOffs = unique([baseOffs; double([XX(mask), YY(mask)])], 'rows', 'stable');
                d2 = sum(baseOffs.^2, 2);
                [~, ord] = sort(d2);
                baseOffs = baseOffs(ord, :);
            end
            
            % Now create 8 rotated variants: angles such that canonical behind [-1,0] (pi) maps to target angle
            templates = cell(1,8);
            for k = 1:8
                ang_target = (k-1) * (pi/4); % 0, pi/4, ..., 7*pi/4
                ang_canon = pi;              % canonical behind angle (for [-1,0])
                theta = ang_target - ang_canon;
                c = cos(theta); s = sin(theta);
                Rmat = [c -s; s c];
                rot = (Rmat * baseOffs.').';         % Nx2
                rotR = round(rot);                   % integer lattice (double type)
                rotR = unique(rotR, 'rows', 'stable');
                % ensure target behind present
                behind_target = round([cos(ang_target), sin(ang_target)]);
                if isequal(behind_target, [0 0])
                    % degenerate, pick [-1 0]
                    behind_target = [-1 0];
                end
                if ~ismember(behind_target, rotR, 'rows')
                    rotR(end+1, :) = behind_target;
                end
                % sort by distance and take nearest nOffsets (keeping behind)
                d2 = sum(rotR.^2, 2);
                [~, od] = sort(d2, 'ascend');
                rotR = rotR(od, :);
                
                % keep exactly nOffsets but ensure behind is last
                bi = find(ismember(rotR, behind_target, 'rows'), 1);
                if isempty(bi)
                    rotR = rotR(1:min(end, nOffsets), :);
                    rotR(end, :) = behind_target;
                    bi = size(rotR,1);
                end
                
                if size(rotR,1) > nOffsets
                    if bi <= nOffsets
                        rotR = rotR(1:nOffsets, :);
                    else
                        % keep first nOffsets-1 plus behind
                        rotR = [rotR(1:(nOffsets-1), :); rotR(bi, :)];
                    end
                else
                    rotR = rotR(1:min(end, nOffsets), :);
                    if size(rotR,1) < nOffsets
                        % pad by nearest integer points (rare)
                        padNeeded = nOffsets - size(rotR,1);
                        extra = repmat(rotR(end,:), padNeeded, 1);
                        rotR = [rotR; extra];
                    end
                end
                
                % move behind to last row
                bi = find(ismember(rotR, behind_target, 'rows'), 1);
                if bi ~= nOffsets
                    tmpRow = rotR(bi,:);
                    rotR(bi,:) = [];
                    rotR = [rotR; tmpRow];
                end
                
                templates{k} = double(rotR);
            end
            
            % cache
            cacheKeys{end+1} = key; %#ok<AGROW>
            cacheVals{end+1} = templates; %#ok<AGROW>
        end
        
        function [bestXY, bestLin, idxLonely, idxSocial] = getBestDensityNeighbour(obj, neighborLin, neighborsXY, idxList)
            %GETIBESTDENSITYNEIGHBOUR  Choose a random minimal-distance neighbour per worm
            %
            % Inputs
            %   neighborLin   - K x 8 array of linear indices into W x W (double with NaNs)
            %   neighborsXY   - K x 8 x 2 array of integer neighbour coordinates (x,y),
            %                   NaN where neighbor does not exist
            %   idxList       - K x 1 vector of global worm indices (rows correspond to these worms)
            %
            % Outputs
            %   bestXY        - K x 2 matrix [x, y] of chosen neighbour coordinates (NaN if none)
            %   bestLin       - K x 1 linear index into W x W of chosen neighbour (NaN if none)
            %   idxLonlies    - K x 1 logical: true if all (non-NaN) neighbours have same distance value
            %
            % Notes
            %   - Rows correspond to idxList: row k is for worm idxList(k).
            %   - If a worm has zero valid neighbours (all NaN), bestXY/bestLin are NaN and idxLonlies = true.
            %   - Uses obj.distFromOptimalDensity which is W x W.
            
            % quick checks / normalization
            if isempty(idxList)
                bestXY = zeros(0,2);
                bestLin = zeros(0,1);
                idxLonely = false(0,1);
                idxSocial = false(0,1);
                return
            end
            
            % ensure neighborLin is double so NaN is supported
            neighborLin = double(neighborLin);
            
            K = size(neighborLin, 1);
            nCols = size(neighborLin, 2); % expect 8
            
            % prepare outputs
            bestLin = NaN(K,1);
            bestXY = NaN(K,2);
            
            % load the dist matrix
            %D = obj.distFromOptimalDensity; % W x W
            distNoiseEps = 0.0001;
            D = obj.distFromOptimalDensity - obj.foodAttractionFactor*obj.foodPatch; % W x W - food
            obj.foodPatch(obj.foodPatch < distNoiseEps) = 0; % cancel the tiny food lefovers
            % Build value matrix: K x 8 (NaN where neighborLin is NaN)
            valMat = nan(K, nCols);
            validMask = ~isnan(neighborLin);        % K x 8 logical
            if any(validMask(:))
                vals = D(neighborLin(validMask));   % linear indexing into D
                valMat(validMask) = vals;
            end
            
            % count valid neighbours per worm
            validCount = sum(validMask, 2);
            
            % for worms with no valid neighbours, treat them as 'lonely' (as requested)
            noNeighborRows = (validCount == 0);
            
            % compute row-wise min and max (omit NaNs)
            rowMin = min(valMat, [], 2, 'omitnan');
            rowMax = max(valMat, [], 2, 'omitnan');
            
            % idxLonlies: true when either there are zero valid neighbours or all valid neighbours equal
            idxLonely = (noNeighborRows) | (rowMin == rowMax);
            
            % candidate mask: neighbour equals rowMin (and is valid)
            % protect against NaN comparisons by combining with validMask
            candidateMask = (valMat == rowMin) & validMask; % K x 8 logical
            
            % For rows that have at least one candidate, pick one uniformly at random.
            % Vectorized trick: assign random number to each candidate cell, zero/ -Inf to others,
            % and pick column with maximum random value per row.
            % If a row has no candidate (all false), we'll skip it below.
            hasCandidate = any(candidateMask, 2);
            
            if any(hasCandidate)
                % R: random numbers K x 8
                R = rand(K, nCols);
                % suppress non-candidates
                R(~candidateMask) = -Inf;
                
                % pick column index of the chosen candidate (for rows with candidates)
                [~, chosenCol] = max(R, [], 2);  % chosenCol is K x 1 (for rows with no candidate gives 1)
                chosenCol(~hasCandidate) = 1;    % placeholder for no-candidate rows
                
                % linear indexing into neighbor arrays to extract chosen neighbours
                rows = (1:K).';
                idx = sub2ind([K, nCols], rows, chosenCol);
                
                % extract chosen linear indices and XY
                chosenLin = neighborLin(idx);           % may contain NaN for no-candidate rows
                chosenX = neighborsXY(:,:,1);
                chosenY = neighborsXY(:,:,2);
                chosenX = chosenX(idx);
                chosenY = chosenY(idx);
                
                % assign into outputs, leaving NaN for rows without candidates
                validChosen = hasCandidate;
                bestLin(validChosen) = chosenLin(validChosen);
                bestXY(validChosen, 1) = chosenX(validChosen);
                bestXY(validChosen, 2) = chosenY(validChosen);
            end
            
            % ensure rows with zero neighbours stay NaN in outputs and true in idxLonlies
            bestLin(noNeighborRows) = NaN;
            bestXY(noNeighborRows, :) = NaN;
            idxLonely(noNeighborRows) = true;
            % filetering the best coords by index social only
            idxSocial = ~ idxLonely;
            bestLin = bestLin(idxSocial);
            bestXY = bestXY(idxSocial,:);
            % converting idxLonely and social to actual worm indices
            idxLonely = idxList(idxLonely);
            idxSocial = idxList(idxSocial);
        end
        function [neighborsXY, neighborLin, idxList] = get8NeighborsFloor(obj, idxRoam)
            %GET8NEIGHBORSFLOOR  Return 8-neighbour pixels (floor(x),floor(y)) for roaming worms
            %
            %   [neighborsXY, neighborLin, idxList] = obj.get8NeighborsFloor(idxRoam)
            %
            % Inputs
            %   idxRoam   - logical N×1 or index vector selecting worms
            %
            % Outputs
            %   neighborsXY - K×8×2 array of integer coordinates. For worm k:
            %                 neighborsXY(k, j, 1) is x, neighborsXY(k, j, 2) is y,
            %                 where j = 1..8 enumerates the 8-neighbours:
            %                 (x-1,y-1), (x,y-1), (x+1,y-1), (x-1,y), (x+1,y),
            %                 (x-1,y+1), (x,y+1), (x+1,y+1)
            %   neighborLin  - K×8 array of linear indices into a W×W grid
            %                  (rows = y, cols = x) computed with sub2ind([W,W], y, x)
            %   idxList      - K×1 vector of global worm indices corresponding to rows
            %
            % Notes
            %   - This is fully vectorized. Coordinates are clamped to [1, W].
            %   - Assumes obj.positions is N×M×2 and obj.headIdx is N×1.
            %   - If no worms selected, returns empty arrays.
            
            % normalize idxRoam to index list
            if isempty(idxRoam)
                neighborsXY = zeros(0,8,2);
                neighborLin  = zeros(0,8);
                idxList = zeros(0,1);
                return
            end
            if islogical(idxRoam)
                idxList = find(idxRoam(:));
            else
                idxList = idxRoam(:);
            end
            K = numel(idxList);
            if K == 0
                neighborsXY = zeros(0,8,2);
                neighborLin  = zeros(0,8);
                return
            end
            
            % sizes and convenience references
            N = obj.nWorms;
            M = obj.nWormsCoords;
            W = obj.worldSizePX;               % pixel grid size (assumed square)
            posX = obj.positions(:,:,1);       % N x M
            posY = obj.positions(:,:,2);       % N x M
            
            % head indices for selected worms and linear index into N x M grid
            headIdxSel = obj.headIdx(idxList);            % K x 1
            linNM = sub2ind([N, M], idxList, headIdxSel); % K x 1
            
            % extract continuous head positions
            hx = posX(linNM);    % K x 1
            hy = posY(linNM);    % K x 1
            
            % floor to pixel centers
            fx = floor(hx);
            fy = floor(hy);
            
            % 8-neighbour offsets (x then y)
            offsX = [-1,  0,  1, -1,  1, -1,  0,  1];
            offsY = [-1, -1, -1,  0,  0,  1,  1,  1];
            
            % vectorized neighbor coords (K x 8)
            neighborsX = fx(:, ones(1,8)) + offsX;  % uses implicit expansion
            neighborsY = fy(:, ones(1,8)) + offsY;
            
            % clamp to image bounds [1, W]
            neighborsX = min(max(neighborsX, 1), double(W));
            neighborsY = min(max(neighborsY, 1), double(W));
            
            % linear indices into W x W grid (row = y, col = x)
            neighborLin = sub2ind([W, W], neighborsY, neighborsX);
            
            % pack XY into K x 8 x 2 (x then y)
            neighborsXY = zeros(K, 8, 2);
            neighborsXY(:,:,1) = neighborsX;
            neighborsXY(:,:,2) = neighborsY;
        end
        function [neighborsXY, neighborLin, idxList] = removeNeighborsIntersectingWithTheSameWorm(obj, neighborsXY, neighborLin, idxList)
            % Remove neighbor pixels that belong to the same worm (replace with NaN)
            % Hybrid vectorized approach: vectorized across worms, loop over M (small).
            
            if isempty(idxList)
                return
            end
            
            % ensure neighborLin is double so we can assign NaN
            neighborLin = double(neighborLin);
            
            K = size(neighborsXY, 1);   % number of selected worms (rows)
            M = size(obj.positions, 2); % ring-buffer length (small, e.g. 20)
            W = obj.worldSizePX;
            
            % Build worm linear indices once: N x M
            posX = floor(obj.positions(:,:,1)); % N x M
            posY = floor(obj.positions(:,:,2)); % N x M
            % Note: sub2ind expects row = y, col = x
            wormLinAll = sub2ind([double(W), double(W)], posY, posX); % N x M
            
            % take only the rows we care about (K x M)
            wormLin_sub = wormLinAll(idxList, :);  % K x M
            
            % Prepare mask (K x 8) of neighbors that are "self"
            maskSelf = false(K, size(neighborLin,2));
            
            % Loop over M (20 iterations) — cheap — compare each worm's pixels against all neighbors
            % This avoids allocating K x 8 x M temporary
            for mm = 1:M
                maskSelf = maskSelf | (neighborLin == wormLin_sub(:, mm));
            end
            
            % Apply mask: set neighbor entries to NaN where they coincide with the same worm
            neighborLin(maskSelf) = NaN;
            
            % set x,y channels in neighborsXY to NaN
            chX = neighborsXY(:,:,1);
            chY = neighborsXY(:,:,2);
            chX(maskSelf) = NaN;
            chY(maskSelf) = NaN;
            neighborsXY(:,:,1) = chX;
            neighborsXY(:,:,2) = chY;
            
            % idxList remains Kx1 (it identifies the worm rows)
        end
    end
end