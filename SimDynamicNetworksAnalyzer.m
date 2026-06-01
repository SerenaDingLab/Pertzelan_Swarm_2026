classdef SimDynamicNetworksAnalyzer < handle
    properties
        dm = DataManager();
        nWorms = 20000
    end
    methods
        function obj = SimDynamicNetworksAnalyzer(nWorms)
            if nargin > 0
                obj.nWorms = nWorms;
            end
        end
        function createDatasets(obj)
            densities = [4, 6 ,10, 12, 16, 20, 24, 32];
            parfor i=1:length(densities)
                obj.createVideo(densities(i),false);
                obj.createVideo(densities(i),true);
            end
        end
        
        function createFakedAFs(obj)
            folder = obj.dm.ROOT_DYNAMIC_NETWORKS + "\" + obj.nWorms;
            files  = dir(folder + "\*.avi");
            
            for k = 1:numel(files)
                fullPath = folder + "\" + files(k).name;
                obj.createFakedAF(fullPath);
            end
        end
        function createFakedAF(obj,path)
            vr = VideoReader(path);
            f = toGray(vr.read(floor(vr.NumFrames/2)));
            
            allFramesImg = double(f)/double(max(f(:)));
            [h, w] = size(allFramesImg);
            corners = [
                1, 1;    % top-left
                1, w;    % top-right
                h, w;    % bottom-right
                h, 1     % bottom-left
                ];
            coordinatesFood = corners;
            [folder, name, ext] = fileparts(path);
            afFolder = folder +"\AF";
            afPath = afFolder+"\"+name+".mat";
            af=AllFrames(path,afFolder);
            af.allFramesImg = allFramesImg;
            af.coordinatesFood = coordinatesFood;
            
            
            mkdir(afFolder);
            save(afPath, "af");
        end
        
        function plotAllNetworks(obj, defaultPath, t0, timespan, densities)
            % plotAllNetworks(~, defaultPath, t0, timespan)
            %   Create a 2x8 montage of composite images (9.5 h vs 10 h overlay).
            %   defaultPath contains OD*.avi; roaming videos are in defaultPath+"Roaming".
            %
            %   Example:
            %     plotAllNetworks([], "C:\data\simulations\", 9.5, 0.5)
            
            
            %densities = [4 6 10 12 16 20 24 32];
            paths = [defaultPath, defaultPath + "Roaming"]; % top row = default, bottom = roaming
            
            % create figure with tiled layout
            fig = figure('Name',"Supplementary: dynamic network (no food)", 'NumberTitle','off', 'Color','w',...
                'Units','normalized','Position',[0.05 0.05 0.9 0.7]);
            t = tiledlayout(2, numel(densities), 'TileSpacing','compact', 'Padding','compact');
            
            for row = 1:2
                for col = 1:numel(densities)
                    dens = densities(col);
                    vidPath = obj.findVideoFile(paths(row), dens);
                    img = [];
                    if isempty(vidPath)
                        img = obj.missingImage(512,512, sprintf("missing\nOD%d", dens));
                    else
                        try
                            img = obj.pairComposite(vidPath, t0, timespan); % returns RGB image
                        catch ME
                            warning("Could not build composite for %s: %s", vidPath, ME.message);
                            img = obj.missingImage(512,512, sprintf("error\nOD%d", dens));
                        end
                    end
                    
                    nexttile((row-1)*numel(densities) + col);
                    imshow(img, []), axis off
                    if row==1
                        title("OD" + dens, 'FontWeight','normal')
                    end
                    if col==1
                        % left-side row label
                        if row==1
                            ylabel("Default", 'FontWeight','bold')
                        else
                            ylabel("Roaming", 'FontWeight','bold')
                        end
                    end
                end
            end
            
            % caption annotation (compactly placed under the tiled figure)
            caption = sprintf(['Top row: default state transitions. Bottom row: roaming-only. ',...
                'Columns (left->right): OD = %s. Each panel overlays frame at t=%.3fs (gray) with t=%.3fs (blue).'], ...
                join(string(densities), ", "), t0, t0+timespan);
            annotation('textbox',[0.01 0.01 0.98 0.05],'String',caption,'Interpreter','none', ...
                'EdgeColor','none','HorizontalAlignment','center','FontSize',9);
            
        end
    end
    methods(Access=private)
        function createVideo(obj, pd, isRoamingOnly)
            s = Sim();
            s.scentThreshold = 1;
           % s.isRsvEllipse = false;
            s.nWorms = obj.nWorms;
            %s.rsvSizeFactor = 0.025;
            s.optimalDensity = pd; % todo both high and low
            %s.worldSizeMM = 20;
            %s.foodPatchStartRate = inf;
            
            s.simName = "nWorms."+obj.nWorms+".optimalDensity."+s.optimalDensity;
            s.vidFPS = 0.01; % every step.
            s.vidFolder = obj.dm.ROOT_DYNAMIC_NETWORKS+"/"+obj.nWorms+"/";
            s.dispVis = false; %true;
            s.terminationCondition = Sim.TERMINATION_DURATION;
            s.duration = 10*60*60; % sec
            if isRoamingOnly
                s.avgRoamingSteps = inf; % steps
                s.avgDwellingSteps = eps;
                s.vidFolder = s.vidFolder+"Roaming/";
            end
            s.init();
            s.run();
        end
        
        %% plot
        function C = pairComposite(obj, vidPath, t0, timespan)
            
            vr = VideoReader(vidPath);
            t1 = t0 + timespan;
            
            f0 = vr.read(t0);
            f1 = vr.read(t1);
            r = f0(:,:,1);
            g = f0(:,:,2);
            b = f0(:,:,3);
            b(f1(:,:,3)<f0(:,:,3)) = max(f0(:));
            %b = 0.5*f0(:,:,3)+0.5*f1(:,:,3);
            C = cat(3,r,g,b);
        end
        function fullpath = findVideoFile(obj,folder, dens)
            % try common naming possibilities
            candidates = [sprintf("OD%d.avi",dens), sprintf("od%d.avi",dens), ...
                sprintf("OD%d.mp4",dens), sprintf("od%d.mp4",dens)];
            fullpath = "";
            for k=1:numel(candidates)
                p = fullfile(folder, candidates(k));
                if isfile(p)
                    fullpath = p;
                    return
                end
            end
        end
        function img = missingImage(obj, h, w, msg)
            if nargin<2, h=256; w=256; end
            img = repmat(linspace(0.9,0.7,w), h,1); % gray background
            img = repmat(img,1,1,3);
            % render text using insertText if available (Image Processing Toolbox), otherwise leave blank
            if exist('insertText','file') == 2
                img = im2uint8(img);
                img = insertText(img, [w*0.05 h*0.45], msg, 'FontSize', 18, 'BoxColor','white', 'BoxOpacity',0.6);
            else
                % cannot draw text; return gray patch
                img = im2double(img);
            end
        end
        function dispPair(obj, videoPath, t0, timespan)
            imshow(obj.pairComposite(videoPath,t0,timespan), []), axis off
        end
    end
end