classdef WaveProperties < handle
    properties (Constant)
        FPS = 0.1;             % acquisition and simulation render rate (1 frame / 10 s)
        FRONT_INTERVAL = 10;   % P7 default sampling interval (100 s)
    end
    properties
        afa
        centerlinesLengths
        areas
        sumsDarknesses
        sumsDarknessesOutsideWave
        sumsDarknessesOutsideWaveBB
        sampPTS
        speeds
        accelerations
        widths
        discsCenters
        discsRadii
        curvesMags
        curvesDirs
        bimScores
    end
    
    methods
        function obj = WaveProperties(afa)
            obj.afa = afa;
            obj.compute();
        end
        
        function plotFrame(obj, frameIdx)
            % Works on any frame, not just the computed subset.
            fr = obj.computeFrame(frameIdx);
            figure;
            obj.renderFrame(fr, frameIdx, gca);
        end
        
        function makeVideo(obj, showFigure)
            if nargin < 2, showFigure = false; end
            if obj.afa.waveStartFrame == -inf, return; end
            
            vidName = obj.afa.af.outFolderOrFileName + "_waveWidthSpeed.mp4";
            vw = VideoWriter(vidName, "MPEG-4");
            vw.FrameRate = 10;
            open(vw);
            
            figVis = "off";
            if showFigure, figVis = "on"; disp("showFigure is true. should be false usually"); end
            hFig = figure("Visible", figVis, "Position", [100 100 640 480]);
            ax   = axes("Parent", hFig, "Units", "pixels", "Position", [1 1 640 480]);
            drawnow;
            
            for frameIdx = obj.subsetFrames()
                dispi(frameIdx, 1, obj.afa.waveEndFrame, "wave video", obj.afa.afPath);
                fr = obj.computeFrame(frameIdx);
                obj.renderFrame(fr, frameIdx, ax);
                drawnow; drawnow;
                frame = getframe(ax);
                if size(frame.cdata, 3) == 1
                    frame.cdata = repmat(frame.cdata, 1, 1, 3);
                end
                writeVideo(vw, frame.cdata);
            end
            
            close(vw);
            close(hFig);
        end
        
        function fk = frontKinematics(obj, frameInterval)
            % P7 (R1-6): front position and width over time, measured from the raw frames
            % rather than from getWaveMask, so the wave detector is not used to demonstrate
            % that a wave exists. Uses its own dense grid and does not touch compute() or
            % subsetFrames(), so no locked metric moves. Assumes the front advances towards
            % increasing columns (+x), as the reservoir/patch geometry sets.
            if nargin < 2, frameInterval = obj.FRONT_INTERVAL; end
            fk = WaveProperties.emptyFront();
            fk.path = obj.afa.afPath;
            if obj.afa.waveStartFrame == -inf, return; end
            
            settle = min(600, round(0.2*(obj.afa.waveEndFrame - obj.afa.waveStartFrame))); % formation transient, as in subsetFrames
            frames = (obj.afa.waveStartFrame + settle) : frameInterval : obj.afa.waveEndFrame;
            frames = frames(frames >= 1 & frames <= obj.afa.af.ifr.NumFrames);
            if numel(frames) < 5, return; end
            
            W       = size(obj.afa.baseImage, 2) / 2048;
            mask    = imcrop(imerode(obj.afa.foodMask, strel("disk", floor(50*W))), obj.afa.wormsOnFoodBB);
            mask    = obj.centralRows(mask, 0.6);   % middle band only: a curved front smears the column average
            nPerCol = sum(mask, 1);
            valid   = nPerCol > 0.8 * max(nPerCol); % columns with a near-constant number of patch rows
            
            fk.K = nan(nnz(valid), numel(frames));
            for i = 1:numel(frames)
                dispi(frames(i), 1, obj.afa.waveEndFrame, "front kinematics", obj.afa.afPath);
                darkness   = 1 - imcrop(obj.loadFrame(frames(i)), obj.afa.wormsOnFoodBB);
                prof       = sum(darkness .* mask, 1, "omitnan") ./ nPerCol;
                fk.K(:, i) = prof(valid);
            end
            
            fk.frames = frames;
            fk.tH     = (frames - frames(1))' / obj.FPS / 3600;
            fk.xMM    = (0:size(fk.K,1)-1)' / obj.afa.pxPerMM;
            [fk.peakMM, fk.frontMM, fk.trailMM] = deal(nan(numel(frames), 1));
            smoothWin = max(3, round(obj.afa.pxPerMM));   % ~1 mm
            for i = 1:numel(frames)
                p = movmean(fk.K(:,i) - prctile(fk.K(:,i), 10), smoothWin, "omitnan");
                [pk, iPk] = max(p);
                iLead  = obj.halfCross(p, iPk,  1, pk/2);
                iTrail = obj.halfCross(p, iPk, -1, pk/2);
                fk.peakMM(i) = fk.xMM(iPk);
                if ~isnan(iLead),  fk.frontMM(i) = fk.xMM(iLead);  end
                if ~isnan(iTrail), fk.trailMM(i) = fk.xMM(iTrail); end
            end
            drop = fk.frontMM < cummax(fk.frontMM, "omitnan") - 2;   % mm; a consumption front cannot recede
            fk.frontMM(drop) = NaN;
            fk.trailMM(drop) = NaN;
            fk.widthMM  = fk.frontMM - fk.trailMM;
            fk.resolved = mean(isfinite(fk.widthMM));
            
            ok = isfinite(fk.frontMM);
            if nnz(ok) < 3, return; end
            fk.fit         = polyfit(fk.tH(ok), fk.frontMM(ok), 1);
            resid          = fk.frontMM(ok) - polyval(fk.fit, fk.tH(ok));
            fk.speedMMPerH = fk.fit(1);
            fk.r2          = 1 - sum(resid.^2) / sum((fk.frontMM(ok) - mean(fk.frontMM(ok))).^2);
            fk.widthCV     = std(fk.widthMM, "omitnan") / mean(fk.widthMM, "omitnan");
        end
        
        function fk = kymograph(obj, frameInterval)
            % Single-trial entry point: compute and plot the space-time profile.
            if nargin < 2, frameInterval = obj.FRONT_INTERVAL; end
            fk = obj.frontKinematics(frameInterval);
            WaveProperties.plotKymograph(fk);
        end
    end
    
    methods (Static)
        function fk = emptyFront()
            fk = struct("path", "", "frames", [], "tH", [], "xMM", [], "K", [], ...
                "peakMM", [], "frontMM", [], "trailMM", [], "widthMM", [], ...
                "fit", [NaN NaN], "speedMMPerH", NaN, "r2", NaN, "widthCV", NaN, "resolved", NaN);
        end
        
        % function plotKymograph(fk, mainFigure)
        %     % P7 panels a,b: raw space-time profile with the measured front and its linear fit.
        %     % mainFigure: Figure 4e styling — front and fit only, in an accent that does not
        %     % collide with the experiment/simulation blue and orange of Figure 4a,c.
        %     if nargin < 2, mainFigure = false; end
        %     accent = [0.64 0.08 0.18];               % blue/orange are reserved for strain in panels b-d
        %     light  = accent + 0.45 * (1 - accent);
        %     figure; ax = gca; hold(ax, "on");
        %     imagesc(ax, fk.tH, fk.xMM, fk.K);
        %     axis(ax, "xy"); axis(ax, "tight");
        %     colormap(ax, flipud(gray));
        %     cb = colorbar(ax); cb.Label.String = "mean darkness (worm density)";
        %     if ~mainFigure                            % trail + peak + front = three parallel tracks if the profile translates rigidly
        %         plot(ax, fk.tH, fk.trailMM, ".", "Color", light);
        %         %plot(ax, fk.tH, fk.peakMM,  ".", "Color", light);
        %     end
        %     plot(ax, fk.tH, fk.frontMM, ".", "Color", accent);
        %     plot(ax, fk.tH, polyval(fk.fit, fk.tH), "-", "Color", accent, "LineWidth", 1.2);
        %     xlabel(ax, "time (h)"); ylabel(ax, "position along the patch (mm)");
        %     if ~mainFigure
        %         title(ax, "front speed " + round(fk.speedMMPerH, 2) + " mm/h, R² = " + round(fk.r2, 3));
        %     end
        %     hold(ax, "off");
        % end
        function plotKymograph(fk, ax, ttl)
            % Leading edge and its linear fit in red, trailing edge in blue.
            % Fig. 4b(ii): plotKymograph(fk), with colorbar. Supplementary Fig. 1a: plotKymograph(fk, ax, strain).
            if nargin < 2, figure; ax = gca; end
            red = [0.80 0.10 0.10];  blue = [0 0.45 0.74];
            hold(ax, "on");
            imagesc(ax, fk.tH, fk.xMM, fk.K);
            axis(ax, "xy"); axis(ax, "tight");
            colormap(ax, flipud(gray));
            plot(ax, fk.tH, fk.trailMM, ".", "Color", blue);
            plot(ax, fk.tH, fk.frontMM, ".", "Color", red);
            plot(ax, fk.tH, polyval(fk.fit, fk.tH), "-", "Color", red, "LineWidth", 1.2);
            xlabel(ax, "time (h)"); ylabel(ax, "position along the patch (mm)");
            if nargin < 3
                cb = colorbar(ax); cb.Label.String = "mean darkness (worm density)";
            else
                title(ax, ttl);
                text(ax, 0.04, 0.96, [round(fk.speedMMPerH, 2) + " mm/h"; "R² = " + round(fk.r2, 3)], ...
                    "Units", "normalized", "VerticalAlignment", "top");
            end
            hold(ax, "off");
        end
    end
    
    % ── Core computation ──────────────────────────────────────────────────────────
    methods (Access = private)
        function compute(obj)
            if obj.afa.waveStartFrame == -inf, return; end
            
            frames  = obj.subsetFrames();
            nF      = numel(frames);
            N       = 9; % waveSampNum
            
            obj.centerlinesLengths          = zeros(nF, 1);
            obj.areas                       = zeros(nF, 1);
            obj.sumsDarknesses              = zeros(nF, 1);
            obj.sumsDarknessesOutsideWave   = zeros(nF, 1);
            obj.sumsDarknessesOutsideWaveBB = zeros(nF, 1);
            obj.sampPTS                     = zeros(N, 2, nF);
            obj.discsCenters                = zeros(nF, 2);
            obj.discsRadii                  = zeros(nF, 1);
            obj.curvesMags                  = zeros(nF, N);
            obj.curvesDirs                  = zeros(nF, N);
            obj.bimScores                   = zeros(nF, 1);
            segsAll                         = zeros(N, 4, nF);
            
            for i = 1:nF
                dispi(frames(i), 1, obj.afa.waveEndFrame, "wave properties", obj.afa.afPath);
                fr = obj.computeFrame(frames(i));
                
                obj.centerlinesLengths(i)          = fr.centerlinesLength;
                obj.areas(i)                       = fr.area;
                obj.sumsDarknesses(i)              = fr.sumsDarkness;
                obj.sumsDarknessesOutsideWave(i)   = fr.sumsDarknessOutsideWave;
                obj.sumsDarknessesOutsideWaveBB(i) = fr.sumsDarknessOutsideWaveBB;
                obj.discsCenters(i,:)              = fr.discCenter;
                obj.discsRadii(i)                  = fr.discRadius;
                obj.bimScores(i)                   = fr.bimScore;
                obj.sampPTS(:,:,i)                 = fr.sampPts;
                segsAll(:,:,i)                     = fr.segs;
                obj.curvesMags(i,:)                = fr.curvesMag;
                obj.curvesDirs(i,:)                = fr.curvesDir;
            end
            
            d                 = diff(obj.sampPTS, 1, 3);
            obj.speeds        = squeeze(sqrt(sum(d.^2, 2)))' / obj.afa.pxPerMM;
            obj.accelerations = diff(obj.speeds);
            segDiff    = segsAll(:,3:4,:) - segsAll(:,1:2,:);
            obj.widths = squeeze(sqrt(sum(segDiff.^2, 2)))' / obj.afa.pxPerMM;
        end
        
        function fr = computeFrame(obj, frameIdx)
            % Per-frame computation. Returns a struct used by compute() and plotFrame().
            N      = 9;
            pxPerMM = obj.afa.pxPerMM;
            
            fr.waveMask = obj.getWaveMask(frameIdx);
            f           = obj.loadFrame(frameIdx);
            fNeg        = 1 - f;
            fr.fCropped = imcrop(f, obj.afa.wormsOnFoodBB);
            
            fr.pts               = obj.centerline_avg(fr.waveMask);
            fr.centerlinesLength = sum(sqrt(sum(diff(fr.pts).^2, 2))) / pxPerMM;
            fr.area              = nnz(fr.waveMask) / pxPerMM^2;
            
            [fr.discCenter, radius] = maxInscribedDisk(fr.waveMask, 1);
            fr.discRadius           = radius / pxPerMM;
            
            fr.sumsDarkness              = sum(fNeg(fr.waveMask), "omitmissing");
            fr.sumsDarknessOutsideWave   = sum(fNeg(~fr.waveMask), "omitmissing");
            bbMask = obj.getWaveBBMask(fr.waveMask);
            fr.sumsDarknessOutsideWaveBB = sum(fNeg(~bbMask), "omitmissing");
            
            fNegCropped    = imcrop(fNeg, obj.afa.wormsOnFoodBB);
            [~, fr.bimScore] = residualBimSimple(fNegCropped, fr.waveMask, 9, "median");
            
            fr.sampPts   = obj.getSamplingPoints(fr.pts, N);
            fr.segs      = obj.getNormals(fr.waveMask, fr.sampPts);
            [kMag, kDir] = obj.computeCurvature(fr.sampPts);
            fr.curvesMag = kMag / pxPerMM;
            fr.curvesDir = kDir;
        end
        
        function renderFrame(obj, fr, frameIdx, ax)
            N = size(fr.sampPts, 1);
            imshow(fr.fCropped, "Parent", ax);
            hold(ax, "on");
            
            redLayer = cat(3, ones(size(fr.waveMask)), zeros(size(fr.waveMask)), zeros(size(fr.waveMask)));
            h = imshow(redLayer, "Parent", ax);
            set(h, "AlphaData", 0.1 * fr.waveMask);
            
            if ~isempty(fr.pts)
                plot(ax, fr.pts(:,1), fr.pts(:,2), "Color", [0.3 0 0.3], "LineWidth", 1);
                plot(ax, fr.sampPts(:,1), fr.sampPts(:,2), "o", ...
                    "Color", [0 0 0.6], "MarkerSize", 6, "LineStyle", "none", "LineWidth", 2);
                for k = 1:N
                    seg = fr.segs(k,:);
                    if all(~isnan(seg))
                        plot(ax, [seg(1) seg(3)], [seg(2) seg(4)], "-", "Color", [0 0.6 0], "LineWidth", 2);
                    end
                end
                mirPX = fr.discRadius * obj.afa.pxPerMM;
                c = fr.discCenter;
                rectangle("Parent", ax, ...
                    "Position", [c(2)-mirPX, c(1)-mirPX, 2*mirPX, 2*mirPX], ...
                    "Curvature", [1 1], "EdgeColor", [0.8 0.8 0], "LineWidth", 2);
            else
                warning("empty pts for frame " + frameIdx);
            end
            hold(ax, "off");
        end
        
        % function frames = subsetFrames(obj)
        %     frameInterval = 60;
        %     frames = (obj.afa.waveStartFrame + 10*frameInterval) : frameInterval : obj.afa.waveEndFrame;
        % end
        function frames = subsetFrames(obj)
            frameInterval = 60;
            settle = 10*frameInterval;
            if obj.afa.waveStartFrame + settle > obj.afa.waveEndFrame   % wave shorter than the standard transient
                settle = round(0.2*(obj.afa.waveEndFrame - obj.afa.waveStartFrame));   % as in frontKinematics
            end
            frames = (obj.afa.waveStartFrame + settle) : frameInterval : obj.afa.waveEndFrame;
        end
    end
    
    % ── Image / geometry helpers ──────────────────────────────────────────────────
    methods (Access = private)
        function f = loadFrame(obj, frameIdx)
            f = double(obj.afa.af.ifr.read(frameIdx));
            f = f / max(f(:));
            f = obj.afa.af.ffc.flattenFrame(f);
        end
        
        function waveMask = getWaveMask(obj, frameIdx)
            f          = obj.loadFrame(frameIdx);
            W          = size(f, 2) / 2048;
            fCropped   = imcrop(f, obj.afa.wormsOnFoodBB);
            bw         = imbinarize(imcomplement(fCropped));
            erodedFood = imcrop(imerode(obj.afa.foodMask, strel("disk", floor(50*W))), obj.afa.wormsOnFoodBB);
            bw         = bw & erodedFood;
            se         = strel("disk", floor(7*W));
            bw         = bwmorph(bw, "spur", floor(100*W));
            bw         = imopen(bw, strel("disk", floor(5*W)));
            bw         = bwareaopen(bw, floor(2000*W^2));
            bw         = imclose(bw, se);
            waveMask   = bwareaopen(imopen(bw, se), floor(2000*W^2));
        end
        
        function bbMask = getWaveBBMask(~, waveMask)
            [r, c]  = find(waveMask);
            m       = 10;
            bbMask  = false(size(waveMask));
            if isempty(r), return; end
            bbMask(max(min(r)-m,1):min(max(r)+m,size(waveMask,1)), ...
                max(min(c)-m,1):min(max(c)+m,size(waveMask,2))) = true;
        end
        
        function pts = centerline_avg(~, mask)
            mask = mask > 0;
            xs = []; ys = [];
            for y = 1:size(mask,1)
                cols_true = find(mask(y,:));
                if ~isempty(cols_true)
                    xs(end+1,1) = mean(cols_true); %#ok<AGROW>
                    ys(end+1,1) = y;               %#ok<AGROW>
                end
            end
            pts = [xs, ys];
            if size(pts,1) > 200
                pts = [movmean(pts(:,1), 200), movmean(pts(:,2), 200)];
            end
        end
        
        function sampPts = getSamplingPoints(~, pts, sampSize)
            N = size(pts, 1);
            if N == 0, sampPts = nan(sampSize, 2); return; end
            if N == 1, sampPts = repmat(pts, sampSize, 1); return; end
            cumLen     = [0; cumsum(hypot(diff(pts(:,1)), diff(pts(:,2))))];
            [uLen, ia] = unique(cumLen, "stable");
            uPts       = pts(ia,:);
            if numel(uLen) == 1, sampPts = repmat(uPts, sampSize, 1); return; end
            t       = linspace(0, uLen(end), sampSize);
            sampPts = [interp1(uLen, uPts(:,1), t, "linear")', ...
                interp1(uLen, uPts(:,2), t, "linear")'];
        end
        
        function segs = getNormals(~, mask, sampPts)
            mask    = mask > 0;
            M       = size(sampPts, 1);
            segs    = nan(M, 4);
            maxDist = max(size(mask));
            sRange  = linspace(-maxDist, maxDist, 2*maxDist+1);
            halfWin = 4;
            for i = 1:M
                idxRange = max(1,i-halfWin) : min(M,i+halfWin);
                localPts = sampPts(idxRange,:);
                [~,~,V]  = svd(localPts - mean(localPts,1), "econ");
                tvec     = V(:,1)';
                if i < M && dot(tvec, sampPts(min(i+1,M),:) - sampPts(i,:)) < 0
                    tvec = -tvec;
                end
                nvec = [-tvec(2), tvec(1)]; nvec = nvec / norm(nvec);
                xx   = sampPts(i,1) + nvec(1)*sRange;
                yy   = sampPts(i,2) + nvec(2)*sRange;
                ok   = xx>=1 & xx<=size(mask,2) & yy>=1 & yy<=size(mask,1);
                xi   = xx(ok); yi = yy(ok);
                vals = interp2(double(mask), xi, yi, "nearest");
                f1   = find(vals==1, 1, "first");
                l1   = find(vals==1, 1, "last");
                if ~isempty(f1) && ~isempty(l1)
                    segs(i,:) = [xi(f1), yi(f1), xi(l1), yi(l1)];
                end
            end
        end
        
        function [kMag, thetaN] = computeCurvature(~, sampPts)
            diffs   = diff(sampPts, 1, 1);
            s       = [0; cumsum(sqrt(sum(diffs.^2, 2)))];
            dx      = gradient(sampPts(:,1), s);
            dy      = gradient(sampPts(:,2), s);
            d2x     = gradient(dx, s);
            d2y     = gradient(dy, s);
            kSigned = (dx.*d2y - dy.*d2x) ./ (dx.^2 + dy.^2).^(3/2);
            kMag    = abs(kSigned);
            thetaN  = atan2(dy, dx) + sign(kSigned) * (pi/2);
        end
        
        function mask = centralRows(~, mask, frac)
            rows = find(any(mask, 2));
            if isempty(rows), return; end
            c = mean(rows([1 end]));
            h = frac * (rows(end) - rows(1) + 1) / 2;
            mask([1:floor(c-h), ceil(c+h):end], :) = false;
        end
        
        function idx = halfCross(~, p, iPk, dir, half)
            % Walk from the peak until the profile drops below half its height.
            % NaN if the band reaches the edge of the measured patch: front not resolved.
            idx = iPk;
            while idx + dir >= 1 && idx + dir <= numel(p) && p(idx + dir) >= half
                idx = idx + dir;
            end
            if idx == 1 || idx == numel(p), idx = NaN; end
        end
    end
end