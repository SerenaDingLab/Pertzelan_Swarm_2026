classdef WaveProperties < handle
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

        function frames = subsetFrames(obj)
            frameInterval = 60;
            frames = (obj.afa.waveStartFrame + 10*frameInterval) : frameInterval : obj.afa.waveEndFrame;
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
    end
end