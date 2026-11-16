classdef SimCloseup < handle
    % Records a square window inside the food patch, from the moment the wave
    % enters it. Opens its writer lazily and stops at bytesLimit.
    
    properties
        sim
        rect                                % [r1 r2 c1 c2]
        vw = []
        profile = "Motion JPEG AVI"         % "Uncompressed AVI" for bit-exact, then raise bytesLimit
        bytesLimit = 20e6
        startFraction = 0.5                 % window column peak, relative to the world column peak
        minStep                             % ignore the first 10% of the run
        topMargin = 10                      % px below the top edge of the food patch
        stepEvery = 10                      % record every Nth simulation step
        frameRate = 20                      % playback fps of the working clip
        framesFolder                        % lossless PNG of every recorded crop
        nWritten = 0
        done = false
    end
    
    methods
        function obj = SimCloseup(sim)
            obj.sim = sim;
            obj.minStep = 0.1 * sim.duration * Sim.STEPS_PER_SEC_N2;
            n = sim.worldSizePX;
            rows = find(any(sim.foodPatch > 0, 2));
            side = round(0.5 * numel(rows));
            c2 = n - 2*floor(n/20);                   % left edge of the termination band
            r1 = min(rows) + obj.topMargin;           % top of the patch, clear of the boundary
            obj.rect = [r1, r1+side-1, c2-side+1, c2];
            obj.framesFolder = sim.vidFolder + "/" + sim.simName + "_closeupFrames";
            mkdir(obj.framesFolder);
            disp("closeup window: " + side + " px (" + side/sim.pxPerMM + " mm)");
        end
        
        function addFrame(obj, f, i)
            if obj.done || i < obj.minStep || mod(i, obj.stepEvery) ~= 0
                return
            end
            r = obj.rect;
            startCol = r(3) + round((r(4)-r(3))/5);
            endCol = r(4);
            if isempty(obj.vw)
                cols = sum(obj.sim.worldMatrix, 1);
                if max(cols(startCol:endCol)) < obj.startFraction * max(cols)
                    return
                end
                obj.vw = VideoWriter(obj.sim.vidFolder + "/" + obj.sim.simName + "_closeup", obj.profile);
                obj.vw.Quality = 100;
                obj.vw.FrameRate = obj.frameRate;
                obj.vw.open();
            end
            crop = f(r(1):r(2), r(3):r(4), :);
            obj.vw.writeVideo(crop);
            obj.nWritten = obj.nWritten + 1;
            imwrite(crop, obj.framesFolder + "/f" + sprintf("%05d", obj.nWritten) + ".png");
            if mod(i, 100) == 0
                d = dir(obj.vw.Path + "/" + obj.vw.Filename);
                if d.bytes > obj.bytesLimit, obj.close(); end
            end
        end
        
        function close(obj)
            if ~isempty(obj.vw) && ~obj.done
                obj.vw.close();
                obj.done = true;
            end
        end
    end
end