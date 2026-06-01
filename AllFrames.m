classdef AllFrames < handle
    properties
        %rootFolder; % todo better
        outFolderOrFileName;
        savedObjName;
        %outFileName;
        
        ifr; %ImageFolderReader
        ffc; % FlatFieldCorrector
        
        maskThresh = 20; %todo remove??
        maskGradPaddingSize = 50; %todo remove??
        downsampleSize = 10; 
        buffSize = 6;%8;% "tolerance" to accidental visit in islands. 1 is no buf, 40 is too much default taking from the downsamples
        
        minPixelThreshold = 0.5;
        
        allFramesImg;
        minFramesInds;
        skeleton;
        
        coordinatesFood;
        
        createVideos = true; % todo remove?
        alsoAddFrameOnVideos = true; %todo: binarize dynamically?? if threshold does not work
    end
    methods
        function obj = AllFrames(inFolderOrFileName, destFolderOrFileName, forceNew)
            if nargin < 3
                forceNew = true;
            end
            %obj.rootFolder = rootFolder;
            obj.outFolderOrFileName = destFolderOrFileName;
            obj.savedObjName = obj.outFolderOrFileName+"af.mat";
            if ~forceNew && isfile(obj.savedObjName)
                res = load(obj.savedObjName);
                obj = res.obj;
                return;
            end
            obj.ifr = ImageFolderReader(inFolderOrFileName);
            obj.ffc = FlatFieldCorrector(inFolderOrFileName);% todo think if I need both ifr and ffc here. maybe ffc takes ifr as parameter
            if ~obj.ifr.isempty()
                obj.makeAllFrames();
            end
        end
        function val = isempty(obj)
            val = obj.ifr.isempty();
        end
        function makeAllFrames(obj, buffSize, donsampleSize)
            if obj.ifr.isempty()
                return;
            end
            if nargin > 1
                obj.buffSize = buffSize;
            end
            if nargin > 2
                obj.downsampleSize = donsampleSize;
            end
            ringind = 1;
            obj.allFramesImg = inf(obj.ifr.imgSize);
            medianBuffer = inf([obj.ifr.imgSize, obj.buffSize]);
            obj.minFramesInds = -inf(obj.ifr.imgSize);
            for i = 1:obj.downsampleSize:obj.ifr.NumFrames
                dispi(i,1,obj.ifr.NumFrames, "all frames ", obj.outFolderOrFileName);
                medianBuffer = obj.updateAllFramesImg(i,medianBuffer,ringind);
                ringind = ringind+1;
                if ringind>=obj.buffSize
                    ringind = 1;
                end
            end
            obj.allFramesImg(isinf(obj.allFramesImg)) = 0; % todo should not be relevant
            obj.allFramesImg = mat2gray(obj.allFramesImg);
            obj.skeleton = bwskel(obj.allFramesImg > obj.minPixelThreshold);
            obj.updateFoodCoord();
            save(obj.savedObjName, "obj");
        end
        
        function annotationsRow = getAnnotationsRow(obj, annotationFileName, tableName)
            S = load(annotationFileName);
            annotations = S.(tableName);
            
            % get annotation paths as strings and normalize
            if istable(annotations)
                ann = string(annotations.path);
            else
                ann = string({annotations.path});
            end
            ann = replace(ann, "\", "/");                           % unify separators
            ann = regexprep(lower(ann), '\.(mp4|avi|af\.mat|mat)$', ''); % strip extensions (case-insensitive)
            
            % normalize saved name
            saved = string(obj.outFolderOrFileName);
            saved = replace(saved, "\", "/");
            saved = regexprep(lower(saved), '\.(mp4|avi|af\.mat|mat)$', '');
            
            % 1) try matching full trailing folder-tree (suffix)
            mask = endsWith(ann, saved);
            
            % 2) fallback: match by filename only
            if ~any(mask)
                annBase   = regexprep(ann, '^.*/', ''); % keep text after last '/'
                savedBase = regexprep(saved, '^.*/', '');
                mask = (annBase == savedBase);
            end
            
            % pick first match and copy coordinates if present
            % if nnz(mask) > 1
            %     error("more than one files found in annotations for " + osPath(obj.outFolderOrFileName, Path.LOCAL));
            % end % todo clean the VideoData.mat table
            if nnz(mask) == 0
                warning("no food annottations for " + osPath(obj.outFolderOrFileName, Path.LOCAL))
            end
            i = find(mask, 1,"first");
            if istable(annotations)
                annotationsRow = annotations(i,:);
            else
                annotationsRow = annotations(i);
            end
            %annotationsRow = annotations(i);
        end
        function updateFoodCoord(obj, s)
            if nargin > 1
                s.init();
                % get food coordinates (row = y, col = x)
                [rows, cols] = find(s.foodPatch > 0);
                
                % compute convex hull
                if isempty(rows)
                    obj.coordinatesFood = []; % no food, nothing to store
                    return;
                end
                K = convhull(cols, rows);  % indices of convex hull vertices
                obj.coordinatesFood = [cols(K), rows(K)];
            else
                annotationsRow = obj.getAnnotationsRow("videoData.mat", "videoData");
                if ~isempty(annotationsRow) && isfield(annotationsRow, "coordinatesFood") && ~isempty(annotationsRow.coordinatesFood)
                    obj.coordinatesFood = annotationsRow.coordinatesFood;
                end
            end
            save(obj.savedObjName, "obj");
        end
        function createAllVisualizazions(obj)
            obj.plotAllFrames();
            obj.plotMinFramesInds();
            % obj.plotSkeleton();
            % obj.createPastAndFutureVideos();
        end
        function plotAllFrames(obj, isSave)
            if nargin < 2
                isSave = true;
            end
            figure; imagesc(obj.allFramesImg);
            axis equal;
            colorbar;
            colormap bone;
            %title(obj.outFileName);
            if isSave
                saveas(gcf, obj.outFolderOrFileName+"_allFrames.png");
            end
        end
        function plotMinFramesInds(obj)
            
            % Create a masked version of obj.minFramesInds
            minFramesIndsMasked = obj.minFramesInds;
            minFramesIndsMasked(obj.allFramesImg > obj.minPixelThreshold) = NaN; % Mask out pixels
            
            % Display the masked image
            imagesc(minFramesIndsMasked);
            axis equal;
            % Get the colormap and extend it by adding black
            cmap = jet;  % Use your preferred colormap
            cmap = [0 0 0; cmap]; % Add black at the beginning
            
            % Apply the modified colormap
            colormap(cmap);
            
            % Adjust color limits to prevent black from being mapped to data
            if min(minFramesIndsMasked, [], 'all') ~= max(minFramesIndsMasked, [], 'all')
                clim([min(minFramesIndsMasked, [], 'all'), max(minFramesIndsMasked, [], 'all')]);
            end
            colorbar;
            title("min frames");
            saveas(gcf, obj.outFolderOrFileName+"_minFrames.png");
        end
        function plotSkeleton(obj)
            %figure; imshowpair(obj.allFramesImg,obj.skeleton);
            figure; imshow(obj.skeleton);
            saveas(gcf, obj.outFolderOrFileName+"_skeleton.png");
        end
        function createPastAndFutureVideos(obj)
            vidNamePast = obj.outFolderOrFileName+"_past.mp4";
            %vidNameFutureToBeReversed = obj.outFolderOrFileName+"_futureToBeReveresed.mp4";
            vidNameFuture = obj.outFolderOrFileName+"_future.mp4";
            vw = VideoWriter(vidNamePast,"MPEG-4");
            vw.FrameRate = 5; % todo better
            vw.open();
            %vwFuture = VideoWriter(vidNameFutureToBeReversed,"MPEG-4");%call the vwReverese and not vwFuture as it is not the final future video yet
            vwFuture = VideoWriter(vidNameFuture,"MPEG-4");%call the vwReverese and not vwFuture as it is not the final future video yet
            vwFuture.FrameRate = 5;
            vwFuture.open();
            
            %allFramesReverse = inf(obj.ifr.imgSize);
            %medianBufferReverse = inf([obj.ifr.imgSize, obj.buffSize]);
            
            for i = 1:obj.downsampleSize:obj.ifr.NumFrames
                dispi(i,1,obj.ifr.NumFrames, "making past and future videos " + obj.outFolderOrFileName);
                %reverseInd = obj.ifr.NumFrames-i+1;
                %[allFramesReverse, medianBufferReverse, ~] = obj.updateAllFramesImg(allFramesReverse,reverseInd,medianBufferReverse,ringind,[]);
                
                f=double(obj.ifr.read(i));
                f=f/max(f(:));
                pastFrames = ones(size(obj.allFramesImg));
                pastFrames(obj.minFramesInds <= i) = obj.allFramesImg(obj.minFramesInds <= i);
                pastFrames(obj.minFramesInds > i) = f(obj.minFramesInds > i);
                pastFrames = obj.createVidFrame(pastFrames,f);
                
                vw.writeVideo(pastFrames);
                %vidFrameReverse = obj.createVidFrame(allFramesReverse,fReverse);
                %aa=double(obj.ifr.read(obj.ifr.NumFrames-i+1));
                %aa=aa/max(aa(:));
                futureFrames = ones(size(obj.allFramesImg));
                futureFrames(obj.minFramesInds >= i) = obj.allFramesImg(obj.minFramesInds >= i);
                futureFrames(obj.minFramesInds < i) = f(obj.minFramesInds < i);
                futureFrames = obj.createVidFrame(futureFrames,f);
                vwFuture.writeVideo(futureFrames);
            end
            vw.close();
            vwFuture.close();
            %reverseVideo(vidNameFutureToBeReversed, vidNameFuture);
            
        end
        
        function showDifferentBuffers(obj,tolerances,donsamleSize)
            if nargin > 2
                obj.downsampleSize = donsamleSize;
            else
                obj.downsampleSize = 1;
            end
            obj.createVideos = false;
            
            vidName = obj.outFolderOrFileName+"_tolerances.mp4";
            vw = VideoWriter(vidName,"MPEG-4");
            vw.FrameRate = 2; % todo better
            vw.open();
            
            for i=tolerances
                disp("***********************");
                disp("creating allFrames with buffer "+i);
                disp("***********************");
                obj.buffSize = i;
                obj.makeAllFrames();
                textString = "buffer "+i*obj.downsampleSize+ " (downsampled "+obj.downsampleSize+")";
                position = [10, 10]; % Top-left corner with some padding
                
                % Insert text into the frame
                frameWithText = insertText(obj.allFramesImg, position, textString, ...
                    'FontSize', 26, 'TextColor', 'white', 'BoxColor', 'black', 'BoxOpacity', 0.5);
                
                vw.writeVideo(frameWithText);
            end
            vw.close();
        end
    end
    methods(Access=private)
        function f = getAllFramesProcessedFrame(obj,i)
            f = obj.ifr.read(i);
            f = obj.ffc.flattenFrame(f);
            f = double(f);
            f(isinf(f))=0;
            f(isnan(f))=0;
            %f = .5*f./median(f(:)); % correcting median todo in flattenFrame?
            %f = f./max(f(:));
            f = mat2gray(f);
        end
        function medianBuffer  = updateAllFramesImg(obj,i,medianBuffer,ringind)
            f = obj.getAllFramesProcessedFrame(i);
            medianBuffer(:,:,ringind) = f;
            medianF = squeeze(median(medianBuffer,3));
            minMask = medianF < obj.allFramesImg;
            obj.allFramesImg(minMask) = medianF(minMask);
            if ~isempty(obj.minFramesInds)
                obj.minFramesInds(minMask) = i;
            end
        end
        function vidFrame = createVidFrame(obj,allFrames,f)
            vidFrame = allFrames;
            if ~obj.alsoAddFrameOnVideos
                return;
            end
            vidFrame(isinf(vidFrame)) = 0;
            vidFrame = mat2gray(vidFrame);
            f(f > .4) = 0;
            vidFrame = cat(3,vidFrame,vidFrame+(1-vidFrame).*f,vidFrame);
            % vidFrameG = vidFrame;
            %  vidFrameG(f>0) = 0;
            %  vidFrame = cat(3,vidFrameG,vidFrameG+(1-vidFrameG).*f,vidFrameG);%todo practically vidFrameG+f
        end
    end
end