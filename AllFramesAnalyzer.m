classdef AllFramesAnalyzer < handle
    properties
        pxPerMM = 30; % default surabho's gray
        afPath;
        af;
        baseImage; % af or skeleton
        foodMask;
        wormsOnFoodMask;
        wormsOnFoodBB;
        bw;
        
        leftCropFraction = []; % P2 MIR bias-cancelling: exclude leftmost fraction of the patch (the seeded front band); [] = no crop
        
        holes;
        bordersHoles;
        bigHoles
        smallHoles
        OtsuThreshFactor = 1;%0.85;
        
        holesAreaUpperBound = inf;%5e3;
        holesAreaLowerBound = 1e2;
        
        holesMeans;
        holesSDs;
        
        holesDensityNumber;
        holesDensityArea;
        holesBrightnessVar;
        noHolesBrightnessVar;
        largeHoleArea1;
        largeHoleArea3;
        largeHoleArea5;
        largeHoleArea7;
        largeHoleArea10;
        largeHoleArea15;
        %largestSquare;
        %largestSquareArea;
        largestDiscCenter; % row, col
        largestDiscRadius;
        pixleBrightnessDeciles;
        bimScoreOld;
        bimScore;
        
        %skeleton
        skel;
        areasSkel;
        meanSkelHoleArea;
        medianSkelHoleArea;
        largeSkelHoleArea1;
        largeSkelHoleArea3;
        largeSkelHoleArea5;
        largeSkelHoleArea7;
        largeSkelHoleArea10;
        largeSkelHoleArea15;
        
        % wave
        waveStartFrame;
        waveEndFrame;
        waveStartCoord;
        waveEndCoord;
        waveSpeedTotal; %todo: compare to mean waveSpeeds and then remove
        wp;
        %waveMeanLargestSquare;
        meanSumsDarknessesOutsideWave;
        meanSumsDarknessesOutsideWaveBB;
        %% manual annotation data
        isManualFilter = true;
        speedsAnnotationFilename = "wavesSpeedsAnnotations.mat";
        waveStartFrameManual = [];
        waveEndFrameManual = [];
        waveStartCoordManual = [];
        waveEndCoordManual = [];
        waveSpeedManual = [];
    end
    methods
        function obj = AllFramesAnalyzer(afPath, OtsuThreshFactor, holesAreaLowerBound, pxPerMM, isManualFilter, leftCropFraction)
            %function obj = AllFramesAnalyzer(afPath, OtsuThreshFactor, holesAreaLowerBound, pxPerMM, isManualFilter)
            obj.afPath = afPath;
            if isfile(obj.afPath)
                res = load(obj.afPath);
                if isfield(res, 'obj')
                    obj.af = res.obj;
                elseif isfield(res, 'af')
                    obj.af = res.af;
                else
                    error('Neither ''obj'' nor ''af'' found in the loaded file.');
                end
            else
                error("no af "+ afPath);
            end
            if nargin >= 2 && ~isempty(OtsuThreshFactor)
                obj.OtsuThreshFactor = OtsuThreshFactor;
            end
            if nargin >= 3 && ~isempty(holesAreaLowerBound)
                obj.holesAreaLowerBound = holesAreaLowerBound;
            end
            if nargin >= 4 && ~isempty(pxPerMM)
                obj.pxPerMM = pxPerMM;
            end
            if nargin >= 5 && ~isempty(isManualFilter)
                obj.isManualFilter = isManualFilter;
            end
            if nargin >= 6 && ~isempty(leftCropFraction)
                obj.leftCropFraction = leftCropFraction;
            end
            obj.baseImage = obj.af.allFramesImg;
            
            if ~isempty(obj.af.coordinatesFood)
                obj.updateManualFields();
                obj.createFoodMask();
                obj.applyLeftCrop(); % only for the wave front SI correction
                obj.getHoles();
                %obj.updateHoleProperties();
                obj.assortHoles();
                obj.createWormsOnFoodMask();
                obj.calculateHolesMeansAndSDs();
                obj.updateSkelHolesProps();
                obj.updateGlobalProperties();
                obj.computeWaveFrames();
                
                obj.wp = WaveProperties(obj);
                %obj.waveMeanLargestSquare = mean(obj.wp.squaresAreas, "omitmissing");
                obj.meanSumsDarknessesOutsideWave = mean(obj.wp.sumsDarknessesOutsideWave, "omitmissing");
                obj.meanSumsDarknessesOutsideWaveBB = mean(obj.wp.sumsDarknessesOutsideWaveBB, "omitmissing");
                %obj.getWidthAndSpeed();
            end
        end
        function updateManualFields(obj) % todo better and private
            annotationsRow = obj.af.getAnnotationsRow(obj.speedsAnnotationFilename, "resultsTable");
            if ~isempty(annotationsRow) && ~isempty(annotationsRow.path)
                obj.waveStartFrameManual = annotationsRow.startFrame;
                obj.waveEndFrameManual = annotationsRow.endFrame;
                obj.waveStartCoordManual = annotationsRow.startCoord{1};
                obj.waveEndCoordManual = annotationsRow.endCoord{1};
                obj.waveSpeedManual = annotationsRow.speed;
            end
        end
        
        function plotOverlayRegions(obj,plotCurvatures)
            if nargin < 2
                plotCurvatures = false;
            end
            % plotOverlayRegions overlays the original image, a binary mask, and
            % region boundaries defined in 'holes' and 'bigHoles' on a single figure.
            %
            % It uses a red overlay for the binary mask, green outlines for regular holes,
            % and blue outlines for the bigHoles.
            
            % Create a figure and show the original image
            figure;
            I = obj.baseImage;
            % I = addScalebarToImage(I,obj.pxPerMM); % try to add the scalebar
            
            imshow(I, []);
            hold on;
            %title('Overlay: Original Image, Mask, and Regions');
            
            % Create a red overlay for the binary mask
            % This creates an RGB image where the red channel is all ones and the others are zeros.
            %redOverlay = cat(3, ones(size(obj.foodMask)), zeros(size(obj.foodMask)), zeros(size(obj.foodMask)));
            %redOverlay = cat(3, ones(size(obj.wormsOnFoodMask)), zeros(size(obj.wormsOnFoodMask)), zeros(size(obj.wormsOnFoodMask)));
            if size(obj.baseImage,1)>1000 % todo better
                lineWidth = 2;
            else
                lineWidth = 1;
            end
            %seklThick = imdilate(obj.skel, strel("disk", lineWidth));
            %redOverlay = cat(3, ones(size(obj.skel)), zeros(size(obj.skel)), zeros(size(obj.skel)));
            %redOverlay = obj.wormsOnFoodMask;
            %hMask = imshow(redOverlay);
            % Use the binary mask to set the transparency: only show red where foodMask is true.
            % Adjust the scaling factor (here 0.3) to control the transparency.
            %set(hMask, 'AlphaData', 0.3 * double(obj.wormsOnFoodMask));
            %set(hMask, 'AlphaData', 1 * double(seklThick));
            %set(hMask, 'AlphaData', 0 * double(seklThick));
            sortedAreas = sort([obj.holes.Area],"descend");
            if length(sortedAreas) >=5
                area5th = sortedAreas(5);
            else
                area5th = sortedAreas(end);
            end
            %Overlay region boundaries from 'holes' (small holes)
            for k = 1:length(obj.holes)
                % Create a blank binary image for the region
                regionMask = false(size(obj.baseImage));
                % Convert the PixelList coordinates to linear indices.
                % Note: PixelList columns are [x y] but image indexing is row (y) then column (x).
                xCoords = obj.holes(k).PixelList(:,1);
                yCoords = obj.holes(k).PixelList(:,2);
                idx = sub2ind(size(obj.baseImage), yCoords, xCoords);
                regionMask(idx) = true;
                
                % Extract boundary coordinates using bwboundaries
                boundaries = bwboundaries(regionMask, 'noholes');
                if ~isempty(boundaries)
                    boundary = boundaries{1}; % Use the first boundary (if there are several)
                    %Plot the boundary in blue for small holes
                    if obj.holes(k).Area == area5th
                        plot(boundary(:,2), boundary(:,1), 'y-', 'LineWidth', lineWidth);
                    else
                        plot(boundary(:,2), boundary(:,1), 'b-', 'LineWidth', lineWidth);
                    end
                end
            end
            
            % Overlay region boundaries from 'bigHoles'
            % for k = 1:length(obj.smallHoles)
            %     % Create a blank binary image for the region
            %     regionMask = false(size(obj.baseImage));
            %     % Convert the PixelList coordinates to linear indices.
            %     xCoords = obj.smallHoles(k).PixelList(:,1);
            %     yCoords = obj.smallHoles(k).PixelList(:,2);
            %     idx = sub2ind(size(obj.baseImage), yCoords, xCoords);
            %     regionMask(idx) = true;
            %
            %     % Extract boundary coordinates using bwboundaries
            %     boundaries = bwboundaries(regionMask, 'noholes');
            %     if ~isempty(boundaries)
            %         boundary = boundaries{1}; % Use the first boundary (if there are several)
            %         % Plot the boundary in green for big holes
            %         plot(boundary(:,2), boundary(:,1), 'g-', 'LineWidth', lineWidth);
            %     end
            % end
            % %rectangle('Position', obj.largestSquare, 'EdgeColor', 'red', 'LineWidth', 1);
            %viscircles(fliplr(obj.largestDiscCenter), obj.largestDiscRadius, 'Color', 'red', 'LineWidth', lineWidth);
            mirPX = obj.largestDiscRadius*obj.pxPerMM;
            rectangle( ...
                "Position", [obj.largestDiscCenter(2)-mirPX, ...
                obj.largestDiscCenter(1)-mirPX, 2*mirPX, 2*mirPX], ...
                "Curvature", [1 1], ...
                "EdgeColor", "yellow", ...
                "LineWidth", lineWidth ...
                );
            
            %plot the start and the end of the waves part
            % Draw vertical lines at the x-coordinates of wave start and end
            %xline(obj.waveStartCoord(2), 'Color', 'g', 'LineWidth', 1.5, 'LineStyle', '--');
            %xline(obj.waveEndCoord(2), 'Color', 'r', 'LineWidth', 1.5, 'LineStyle', '--');
            
            % Plot small markers at the wave start and end coordinates
            %plot(obj.waveStartCoord(2), obj.waveStartCoord(1), 'go', 'MarkerSize', 6, 'MarkerFaceColor', 'g');
            %plot(obj.waveEndCoord(2), obj.waveEndCoord(1), 'ro', 'MarkerSize', 6, 'MarkerFaceColor', 'r');
            
            %%%%
            %% cropping todo add the scalebar back
            bb = obj.wormsOnFoodBB;
            minRow = max(bb(2)-50,1);
            maxRow = min(bb(2)+bb(4)-1+50,size(obj.baseImage,1));
            minCol = max(bb(1)-50,1);
            maxCol = min(bb(1)+bb(3)-1+50,size(obj.baseImage,2));
            axis([minCol, maxCol, minRow, maxRow]);
            axis off;   % if you don’t want tick marks
            
            % Plot additional property values if needed.
            %obj.plotPropertiesValues();
            
            if plotCurvatures
                %% ——— overlay curvature arrows for all frames & samples ———
                % ——— subsample only nFramesQuiver frames for clarity ———
                nFramesQuiver = 9;
                Ftot = size(obj.wp.sampPTS, 3);
                nShow = min(nFramesQuiver, Ftot);
                idx   = round(linspace(1, Ftot, nShow));    % 15 frames spaced over 1…Ftot
                
                % now pick only those frames
                P  = obj.wp.sampPTS(:,:,idx);     % 10×2×nShow
                Km = obj.wp.curvesMags(idx,:);    % nShow×10
                TH = obj.wp.curvesDirs(idx,:);    % nShow×10
                
                % allMags = Km(:);
                % lowCutoff  = prctile(allMags, 10);
                % highCutoff = prctile(allMags, 90);
                % keepMask   = Km > lowCutoff & Km <= highCutoff;
                %
                % % Apply the mask (set the top 5% to NaN so they won’t plot)
                % P(~keepMask) = NaN;
                % Km(~keepMask) = NaN;        % delete large-mag points
                % TH(~keepMask) = NaN;
                
                
                % reshape to (10*F)×1 or ×2
                X   = reshape(P(:,1,:), [], 1);  % x bases
                Y   = reshape(P(:,2,:), [], 1);  % y bases
                X = X + minCol;
                Y = Y + minRow;
                M   = reshape(Km,       [], 1);   % arrow lengths
                %M = -15*M/max(M);
                %M = -sign(M) .* sqrt(abs(M));
                M = log(M);% / log(1.1);
                A   = reshape(TH,      [], 1);   % arrow angles
                
                % compute U,V
                U = M .* cos(A);
                V = M .* sin(A);
                
                visScale = 8;
                U = U*visScale;
                V = V*visScale;
                X = X - U/2;
                Y = Y - V/2;
                
                quiver(X, Y, U, V, ...
                    'Color','b', 'LineWidth',1.5, 'MaxHeadSize',2,'AutoScale', 'on');
            end
            hold off;
        end
    end
    methods(Access=private)
        function createFoodMask(obj)
            x = obj.af.coordinatesFood(:,1);
            y = obj.af.coordinatesFood(:,2);
            obj.foodMask = poly2mask(x, y, size(obj.baseImage,1), size(obj.baseImage,2));
        end
        function getHoles(obj)
            % binarizing the holes under the food patch only
            maskedPixels = obj.baseImage(obj.foodMask);
            thresh = graythresh(maskedPixels)*obj.OtsuThreshFactor;
            
            % Create a binary image, applying threshold only within the mask
            obj.bw = false(size(obj.baseImage));      % Initialize as false
            obj.bw(obj.foodMask) = obj.baseImage(obj.foodMask) > thresh;
            
            % Now extract region properties from the binary image.
            % If you want intensity measurements from obj.af, pass it as the second argument.
            obj.holes = regionprops(obj.bw, obj.baseImage, 'Area', 'MeanIntensity', 'Centroid', 'PixelList', 'BoundingBox');
            % add holes elongations (width / height)
            bb = vertcat(obj.holes.BoundingBox);    % Nx4: [x y width height]
            h = bb(:,4);
            h(h == 0) = eps;                        % avoid divide-by-zero (or set to NaN)
            elong = bb(:,3) ./ h;                   % width / height
            C = num2cell(elong);
            [obj.holes.elongation] = C{:};          % assign as new field
        end
        function assortHoles(obj)
            obj.separateBorderHoles();
            obj.assortHolesByArea();
        end
        function separateBorderHoles(obj)
            % removeBorderHoles filters out holes for which more than 15% of the
            % hole's boundary touches the border of the foodMask.
            %
            % Returns:
            %   filteredHoles - structure array of holes that meet the criteria
            %
            % Note:
            %   This is a private method. It operates on obj.holes created earlier by
            %   getHoles() and uses obj.foodMask to define the border.
            
            % Compute the perimeter of the food mask.
            foodPerim = bwperim(obj.foodMask);
            
            % Initialize the array for filtered holes.
            filteredHoles = obj.holes([]);  % empty structure array of same type
            obj.bordersHoles = obj.holes([]);  % empty structure array of same type
            %obj.wormNetworkOnFoodArea = nnz(obj.foodMask);
            % Loop over each hole in obj.holes.
            for i = 1:length(obj.holes)
                % Create a binary image for the hole region.
                regionMask = false(size(obj.foodMask));
                % Convert the PixelList coordinates to linear indices.
                xCoords = obj.holes(i).PixelList(:,1);
                yCoords = obj.holes(i).PixelList(:,2);
                idx = sub2ind(size(obj.foodMask), yCoords, xCoords);
                regionMask(idx) = true;
                
                % Extract the boundary of the hole.
                boundaries = bwboundaries(regionMask, 'noholes');
                if isempty(boundaries)
                    % If no boundary is found, skip this hole.
                    continue;
                end
                % Use the first boundary (if there are several).
                boundary = boundaries{1};
                
                % Get linear indices for boundary pixels.
                % Note: boundary columns are [row, column] (i.e., [y, x])
                idxBoundary = sub2ind(size(obj.foodMask), boundary(:,1), boundary(:,2));
                
                % Count how many boundary pixels coincide with the food mask's border.
                nBoundaryPoints = numel(idxBoundary);
                nBorderTouching = sum(foodPerim(idxBoundary));
                
                % Compute fraction of boundary touching the border.
                fraction = nBorderTouching / nBoundaryPoints;
                
                % If 15% or less of the boundary touches the border, retain the hole.
                if fraction <= 0.15
                    filteredHoles(end+1) = obj.holes(i); %#ok<AGROW>
                else
                    obj.bordersHoles(end+1) = obj.holes(i);
                end
            end
            obj.holes = filteredHoles;
        end
        function assortHolesByArea(obj)
            % Extract the area values from each hole
            areas = [obj.holes.Area];
            
            % Find indices for holes that are larger than the upper bound
            idxBig = areas > obj.holesAreaUpperBound;
            % Find indices for holes that are smaller than the lower bound
            idxSmall = areas < obj.holesAreaLowerBound;
            
            % Assign the holes to new properties
            obj.bigHoles = obj.holes(idxBig);
            obj.smallHoles = obj.holes(idxSmall);
            
            % Remove the big and small holes from the original holes property
            % Keep only the holes that are neither big nor small
            idxKeep = ~(idxBig | idxSmall);
            obj.holes = obj.holes(idxKeep);
        end
        function createWormsOnFoodMask(obj)
            
            % 1) Find all connected components (8-conn by default for 2D)
            %CC = bwconncomp(obj.foodMask);
            CC = bwconncomp(~obj.bw & obj.foodMask);
            % 2) Measure the size of each component
            numPixels = cellfun(@numel, CC.PixelIdxList);
            
            % 3) Identify the largest component
            [~, largestIdx] = max(numPixels);
            
            % 4) Allocate a new logical mask (all false)
            obj.wormsOnFoodMask = false(size(obj.foodMask));
            
            % 5) Turn on only the pixels in the largest component
            obj.wormsOnFoodMask(CC.PixelIdxList{largestIdx}) = true;
            
            % Now largestComponentMask is a logical of the same size,
            % containing only the single largest connected region.
            
            %obj.wormsOnFoodMask = obj.foodMask;
            allBorderPixels = vertcat(obj.bordersHoles.PixelList);
            
            if ~isempty(allBorderPixels)
                % Convert (x, y) coordinates to (row, col) for logical indexing
                rows = allBorderPixels(:,2);
                cols = allBorderPixels(:,1);
                ind = sub2ind(size(obj.foodMask), rows, cols);
                obj.wormsOnFoodMask(ind) = false;
            end
            % todo think if I want the holes on this mask. if so, function removeHoles
            allHolesPixels = vertcat(obj.holes.PixelList);
            
            if ~isempty(allHolesPixels)
                % Convert (x, y) coordinates to (row, col) for logical indexing
                rows = allHolesPixels(:,2);
                cols = allHolesPixels(:,1);
                ind = sub2ind(size(obj.foodMask), rows, cols);
                obj.wormsOnFoodMask(ind) = false;
            end
            stats = regionprops(obj.wormsOnFoodMask, 'BoundingBox');
            obj.wormsOnFoodBB = stats.BoundingBox;
        end
        
        function applyLeftCrop(obj)
            % P2 MIR bias-cancelling: exclude the leftmost fraction of the food patch
            % (the seeded front band in the start-as-front control) from foodMask, so all
            % downstream metrics (holes, MIR) are computed on the developed wave only.
            if isempty(obj.leftCropFraction)
                return
            end
            cols = find(any(obj.foodMask, 1));
            if isempty(cols)
                return
            end
            patchWidth = cols(end) - cols(1) + 1;
            cutTo = cols(1) + round(obj.leftCropFraction * patchWidth) - 1;
            obj.foodMask(:, 1:min(cutTo, size(obj.foodMask, 2))) = false;
        end
        function areasSkel = updateSkelHolesProps(obj)
            obj.createSkelFromHoles();
            %obj.skel = bwskel(obj.wormsOnFoodMask, "MinBranchLength", 9999999); % all branches
            
            % Treat skeleton as barriers, interior as background
            inv = ~obj.skel;
            
            % Remove regions connected to the image border
            inside = imclearborder(inv, 4);
            % Label enclosed regions (compartments)
            cc = bwconncomp(inside, 4);
            
            % Compute areas (pixel counts)
            stats = regionprops(cc, "Area");
            areasSkel = [stats.Area];
            areasSkel(areasSkel< obj.holesAreaLowerBound) = [];
            obj.areasSkel = areasSkel;
            if ~isempty(areasSkel)
                obj.largeHoleArea1 = areasSkel(min(length(areasSkel),1))/obj.pxPerMM^2;
                areasSkel = sort(areasSkel,"descend");
                obj.meanSkelHoleArea = mean(areasSkel)/obj.pxPerMM^2;
                obj.medianSkelHoleArea = median(areasSkel)/obj.pxPerMM^2;
                obj.largeSkelHoleArea1 = areasSkel(min(length(areasSkel),1))/obj.pxPerMM^2;
                obj.largeSkelHoleArea3 = areasSkel(min(length(areasSkel),3))/obj.pxPerMM^2;
                obj.largeSkelHoleArea5 = areasSkel(min(length(areasSkel),5))/obj.pxPerMM^2;
                obj.largeSkelHoleArea7 = areasSkel(min(length(areasSkel),7))/obj.pxPerMM^2;
                obj.largeSkelHoleArea10 = areasSkel(min(length(areasSkel),10))/obj.pxPerMM^2;
                obj.largeSkelHoleArea15 = areasSkel(min(length(areasSkel),15))/obj.pxPerMM^2;
            else
                obj.meanSkelHoleArea = 0;
                obj.medianSkelHoleArea = 0;
                obj.largeSkelHoleArea1 = 0;
                obj.largeSkelHoleArea3 = 0;
                obj.largeSkelHoleArea5 = 0;
                obj.largeSkelHoleArea7 = 0;
                obj.largeSkelHoleArea10 = 0;
                obj.largeSkelHoleArea15 = 0;
            end
        end
        function createSkelFromHoles(obj)
            % % Build mask: fill original holes, then recreate holes from obj.holes / obj.smallHoles
            % mask0 = obj.wormsOnFoodMask;
            % mask_filled = imfill(mask0, "holes");
            %
            % % Recreate holes mask from structs
            % new_holes = false(size(mask0));
            % allH = [obj.holes(:); obj.smallHoles(:)];
            % for k = 1:numel(allH)
            %     h = allH(k);
            %     if isempty(h), continue; end
            %     if isfield(h, "PixelIdxList") && ~isempty(h.PixelIdxList)
            %         new_holes(h.PixelIdxList) = true;
            %     elseif isfield(h, "PixelList") && ~isempty(h.PixelList)
            %         pl = round(h.PixelList);
            %         valid = pl(:,2)>=1 & pl(:,2)<=size(mask0,1) & pl(:,1)>=1 & pl(:,1)<=size(mask0,2);
            %         if any(valid)
            %             inds = sub2ind(size(mask0), pl(valid,2), pl(valid,1));
            %             new_holes(inds) = true;
            %         end
            %     elseif isfield(h, "Centroid") && ~any(isnan(h.Centroid))
            %         c = round(h.Centroid);
            %         if c(2)>=1 && c(2)<=size(mask0,1) && c(1)>=1 && c(1)<=size(mask0,2)
            %             new_holes(c(2), c(1)) = true;
            %         end
            %     end
            % end
            %
            % % Use the filled mask as base and carve out recreated holes
            % mask = mask_filled;
            % mask(new_holes) = false;
            %
            % % Clean up holes: remove SMALL ones (increased threshold to avoid loops)
            % new_holes = bwareaopen(new_holes, 10);  % Increased from 3 to 10 pixels
            %
            % % Relabel after cleanup
            % holeLabels = bwlabel(new_holes, 8);
            % if max(holeLabels(:)) == 0
            %     obj.skel = bwskel(mask, "MinBranchLength", int64(30));
            %     return
            % end
            %
            % % Voronoi between holes: use distance transform
            % seeds = new_holes;
            % [D, idx] = bwdist(seeds);
            %
            % % Propagate labels
            % seedLabelAt = zeros(size(mask), 'like', holeLabels);
            % seedLabelAt(seeds) = holeLabels(seeds);
            % seedLabelAt(~seeds) = holeLabels(idx(~seeds));
            %
            % % Detect boundaries where nearest-hole label changes
            % voronoiBoundaries = false(size(mask));
            % voronoiBoundaries(2:end-1, 2:end-1) = ...
            %     (seedLabelAt(1:end-2, 2:end-1) ~= seedLabelAt(2:end-1, 2:end-1)) | ...
            %     (seedLabelAt(3:end, 2:end-1) ~= seedLabelAt(2:end-1, 2:end-1)) | ...
            %     (seedLabelAt(2:end-1, 1:end-2) ~= seedLabelAt(2:end-1, 2:end-1)) | ...
            %     (seedLabelAt(2:end-1, 3:end) ~= seedLabelAt(2:end-1, 2:end-1));
            %
            % % Restrict to original mask
            % voronoiBoundaries = voronoiBoundaries & mask;
            %
            % % Remove boundaries adjacent to holes
            % holes_dilated = imdilate(new_holes, strel('disk', 2));
            % voronoiBoundaries = voronoiBoundaries & ~holes_dilated;
            %
            % % Add mask perimeter to skeleton (for external holes)
            % mask_perim = bwperim(mask);
            % voronoiBoundaries = voronoiBoundaries | mask_perim;
            %
            % % Thin to skeleton
            % sk = bwmorph(voronoiBoundaries, "thin", Inf);
            %
            % % Remove tiny isolated components
            % sk = bwareaopen(sk, 8);
            %
            % % Prune short spurs
            % sk = bwmorph(sk, "spur", 5);
            %
            % % Keep only largest connected component
            % cc = bwconncomp(sk);
            % if cc.NumObjects > 1
            %     numPixels = cellfun(@numel, cc.PixelIdxList);
            %     [~, idx] = max(numPixels);
            %     sk_largest = false(size(sk));
            %     sk_largest(cc.PixelIdxList{idx}) = true;
            %     sk = sk_largest;
            % end
            %
            % obj.skel = sk;
            %             return;
            %             % skeletonLoopsFromHoles  -> loop-only skeleton from a full-true image minus holes
            %             %   baseImage : any matrix (size used only); values ignored, only size used
            %             %   holes     : struct array with field PixelList (Nx2 [x y])
            %             %   BWloops   : logical image with skeleton pixels that belong to closed loops
            %
            %             % 1) build mask: true everywhere except inside holes
            %             mask = obj.wormsOnFoodMask;
            %
            %             %% - no need as the minHole is irrelevant ???????
            %             % fill the holes - n
            %             mask = imfill(mask, 'holes');
            %             for k = 1:numel(obj.holes)
            %                 % make the centroids flase
            %                 c = round(obj.holes(k).Centroid);   % [x y], must round
            %                 if any(isnan(c)), continue; end
            %                 mask(c(2), c(1)) = false;           % row = y, col = x
            %             end
            %             for k = 1:numel(obj.smallHoles)
            %                 % make the centroids flase
            %                 c = round(obj.smallHoles(k).Centroid);   % [x y], must round
            %                 if any(isnan(c)), continue; end
            %                 mask(c(2), c(1)) = false;           % row = y, col = x
            %             end
            %             % 2) skeletonize the foreground (the region outside holes)
            %            obj.skel =  bwskel(mask, "MinBranchLength", int64(numel(mask)));
            obj.skel =  bwskel(obj.wormsOnFoodMask, "MinBranchLength", int64(numel(obj.wormsOnFoodMask)));
            return;
            sk = bwskel(mask);  % one-pixel-wide medial axis
            
            % 3a) recommended: iteratively remove endpoints until none remain (keeps only closed loops)
            BWloops = sk;
            while true
                ep = bwmorph(BWloops, "endpoints");
                if ~any(ep(:)), break; end
                BWloops(ep) = false;
            end
            obj.skel = BWloops;
            % 3b) alternative (your suggested heuristic): single call with a huge MinBranchLength
            % Uncomment to use instead of the loop above:
            % BWloops = bwskel(mask, "MinBranchLength", int64(numel(mask)));
            
        end
        
        % function updateHoleProperties(obj)
        %     % updateHoleProperties computes and updates a variety of properties
        %     % for each hole stored in obj.holes. These properties characterize
        %     % the hole’s grayscale uniformity, shape, and geometry.
        %     %
        %     % The following properties are computed and added to each hole:
        %     %
        %     %   Uniformity: Variance of grayscale values (from obj.af) for hole pixels.
        %     %   Cleanliness: Ratio of the number of pixels (PixelList) to the full
        %     %                shape area (estimated via polyarea of the boundary).
        %     %   EdgeSmoothness: (Perimeter^2 / Area) computed via regionprops.
        %     %   Roundness: Filled shape area (number of pixels) divided by the area of
        %     %              the "blocking" circle (circle with radius equal to the
        %     %              maximum distance from the centroid to a hole pixel).
        %     %
        %     %   Additional suggested properties:
        %     %   Circularity: 4*pi*(Area)/(Perimeter^2) (near 1 for a perfect circle).
        %     %   Solidity:    Ratio of Area to the area of the convex hull.
        %     %   Extent:      Ratio of the Area to the area of the bounding box.
        %     %   Eccentricity: Shape elongation (from regionprops).
        %     %   Orientation: Angle of the major axis (from regionprops).
        %
        %     for k = 1:length(obj.holes)
        %         dispi(k,100,length(obj.holes),"getting holes properties", obj.afPath);
        %         %--------------------------------------------------------------------------
        %         % 1. Build a binary mask for the current hole from its PixelList.
        %         % Note: PixelList columns are [x, y] but image indexing is (row, col)
        %         regionMask = false(size(obj.baseImage));
        %         idx = sub2ind(size(obj.baseImage), obj.holes(k).PixelList(:,2), obj.holes(k).PixelList(:,1));
        %         regionMask(idx) = true;
        %
        %         %--------------------------------------------------------------------------
        %         % 2. Compute region properties using regionprops.
        %         % We obtain properties such as Perimeter, Area, BoundingBox, Solidity,
        %         % Eccentricity, Orientation, and Centroid.
        %         rp = regionprops(regionMask, obj.baseImage, 'Perimeter', 'Area', 'BoundingBox', ...
        %             'Solidity', 'Eccentricity', 'Orientation', 'Centroid');
        %         if isempty(rp) || rp.Area == 0
        %             warning('Hole %d: No regionprops data or zero area.', k);
        %             continue;
        %         end
        %
        %         %--------------------------------------------------------------------------
        %         % 3. Compute boundary-based full shape area using bwboundaries.
        %         boundaries = bwboundaries(regionMask, 'noholes');
        %         if ~isempty(boundaries)
        %             boundary = boundaries{1};
        %             fullShapeArea = polyarea(boundary(:,2), boundary(:,1));
        %         else
        %             fullShapeArea = NaN;
        %         end
        %
        %         %--------------------------------------------------------------------------
        %         % 4. Uniformity: Variance of the grayscale intensities within the hole.
        %         pixelValues = obj.baseImage(idx);
        %         uniformity = var(double(pixelValues));
        %
        %         %--------------------------------------------------------------------------
        %         % 5. Cleanliness: Ratio of actual pixel count to full shape area.
        %         numPixels = numel(pixelValues);
        %         cleanliness = numPixels / fullShapeArea;
        %
        %         %--------------------------------------------------------------------------
        %         % 6. EdgeSmoothness: (Perimeter^2) / Area.
        %         edgeSmoothness = (rp.Perimeter^2) / rp.Area;
        %
        %         %--------------------------------------------------------------------------
        %         % 7. Roundness: Filled area (pixel count) divided by the area of the
        %         % blocking circle, defined by the maximum distance from the centroid.
        %         % Use the stored Centroid if available, otherwise use regionprops Centroid.
        %         if isfield(obj.holes(k), 'Centroid')
        %             centroid = obj.holes(k).Centroid;
        %         else
        %             centroid = rp.Centroid;
        %         end
        %         distances = sqrt((obj.holes(k).PixelList(:,1) - centroid(1)).^2 + ...
        %             (obj.holes(k).PixelList(:,2) - centroid(2)).^2);
        %         maxRadius = max(distances);
        %         blockingCircleArea = pi * (maxRadius^2);
        %         roundness = numPixels / blockingCircleArea;
        %
        %         %--------------------------------------------------------------------------
        %         % 8. Additional Suggested Properties:
        %         %    - Circularity: 4*pi*Area / (Perimeter^2)
        %         circularity = 4 * pi * rp.Area / (rp.Perimeter^2);
        %
        %         %    - Extent: Ratio of Area to the area of the bounding box.
        %         bbox = rp.BoundingBox; % [x, y, width, height]
        %         bboxArea = bbox(3) * bbox(4);
        %         extent = rp.Area / bboxArea;
        %
        %         %    - Solidity: Directly from regionprops.
        %         solidity = rp.Solidity;
        %
        %         %    - Eccentricity and Orientation: Directly from regionprops.
        %         eccentricity = rp.Eccentricity;
        %         orientation = rp.Orientation;
        %
        %         %--------------------------------------------------------------------------
        %         % 9. Update the hole structure with all the computed properties.
        %         obj.holes(k).Uniformity       = uniformity;
        %         obj.holes(k).Cleanliness      = cleanliness;
        %         obj.holes(k).EdgeSmoothness   = edgeSmoothness;
        %         obj.holes(k).Roundness        = roundness; % todo maybe like circularity
        %         obj.holes(k).Circularity      = circularity;
        %         obj.holes(k).Solidity         = solidity;
        %         obj.holes(k).Extent           = extent;
        %         obj.holes(k).Eccentricity     = eccentricity;
        %         obj.holes(k).Orientation      = orientation;
        %     end
        % end
        
        function calculateHolesMeansAndSDs(obj)
            % Extract field names from the struct array
            fieldNames = fieldnames(obj.holes);
            
            % Initialize output structs
            obj.holesMeans = struct();
            obj.holesSDs = struct();
            
            % Loop through each field
            for i = 1:numel(fieldNames)
                field = fieldNames{i};
                
                % Extract values as a cell array
                valuesCell = {obj.holes.(field)};
                
                % Check if all entries are scalars
                if all(cellfun(@(x) isnumeric(x) && isscalar(x), valuesCell))
                    values = cell2mat(valuesCell); % Convert to numeric array
                    obj.holesMeans.(field) = mean(values);
                    obj.holesSDs.(field) = std(values);
                end
            end
        end
        function updateGlobalProperties(obj)
            obj.holesDensityNumber = length(obj.holes)/nnz(obj.wormsOnFoodMask);% todo: is it not inverted?
            areas = [obj.holes.Area];
            obj.holesDensityArea =sum(areas)/nnz(obj.wormsOnFoodMask);% obj.wormNetworkOnFoodArea;
            areas = sort(areas, "descend");
            if ~isempty(areas)
                obj.largeHoleArea1 = areas(min(length(areas),1))/obj.pxPerMM^2;
                obj.largeHoleArea3 = areas(min(length(areas),3))/obj.pxPerMM^2;
                obj.largeHoleArea5 = areas(min(length(areas),5))/obj.pxPerMM^2;
                obj.largeHoleArea7 = areas(min(length(areas),7))/obj.pxPerMM^2;
                obj.largeHoleArea10 = areas(min(length(areas),10))/obj.pxPerMM^2;
                obj.largeHoleArea15 = areas(min(length(areas),15))/obj.pxPerMM^2;
            else
                obj.largeHoleArea1 = 0;
                obj.largeHoleArea3 = 0;
                obj.largeHoleArea5 = 0;
                obj.largeHoleArea7 = 0;
                obj.largeHoleArea10 = 0;
                obj.largeHoleArea15 = 0;
            end
            % Combine all PixelList arrays into one (each row is [x y])
            allPixels = vertcat(obj.holes.PixelList);
            if ~isempty(allPixels)
                % Convert [x y] coordinates to row, col (row = y, col = x)
                rows = allPixels(:,2);
                cols = allPixels(:,1);
                
                % Convert subscripts to linear indices based on the size of the image
                holeIdx = sub2ind(size(obj.baseImage), rows, cols);
                
                % Create a binary mask for hole pixels without a loop
                holeMask = false(size(obj.baseImage));
                holeMask(holeIdx) = true;
                
                % Convert image to double precision for variance calculation
                imgDouble = double(obj.baseImage);
                
                % Calculate the variance for pixels in the hole regions
                obj.holesBrightnessVar = var(imgDouble(holeMask));
                
                % Calculate the variance for pixels in the complementary (non-hole) regions
                obj.noHolesBrightnessVar = var(imgDouble(~holeMask));
                brightnessVals = imgDouble(holeMask);
                sortedBrightnessVals = sort(brightnessVals(:));
                decilesInds = round((1:10) * (length(sortedBrightnessVals)/10));
                obj.pixleBrightnessDeciles = sortedBrightnessVals(decilesInds);
            else % no holes
                obj.holesBrightnessVar = 0;
                obj.noHolesBrightnessVar = 0;
                obj.pixleBrightnessDeciles = zeros(10,1);
            end
            %obj.largestSquare = SquareBasedAnalyzer.getLargestSquare(obj.wormsOnFoodMask,0.01); % can be very low tolerance as I already cleaned the holes.
            %obj.largestSquareArea = double((obj.largestSquare(3) * obj.largestSquare(4)))/obj.pxPerMM^2;
            [obj.largestDiscCenter,obj.largestDiscRadius] = maxInscribedDisk(obj.wormsOnFoodMask, obj.holesAreaLowerBound);
            obj.largestDiscRadius = obj.largestDiscRadius/obj.pxPerMM;
            %[bimMap, obj.bimScore] = residualBimSimple(obj.baseImage, obj.foodMask, wSmall, "median");
            [bimMap, obj.bimScore] = residualBimSimple(obj.baseImage, obj.wormsOnFoodMask, 9, "median");
            %obj.bimScore = mean(max(obj.baseImage(obj.wormsOnFoodMask), 1 - obj.baseImage(obj.wormsOnFoodMask)));
        end
        
        function computeWaveFrames(obj)
            % get mask coords & values
            [rows, cols] = find(obj.wormsOnFoodMask);
            vals = obj.af.minFramesInds(obj.wormsOnFoodMask);
            if isempty(vals)
                error('No values found under wormsOnFoodMask.');
            end
            
            % compute 1st and 99th percentile of the column positions
            c1 = prctile(cols, 1);
            c99 = prctile(cols, 99);
            
            % select left‐group: all pixels in the left 1%
            leftMask  = cols <= c1;
            leftRows  = rows(leftMask);
            leftCols  = cols(leftMask);
            leftVals  = vals(leftMask);
            
            % select right‐group: all pixels in the right 1%
            rightMask = cols >= c99;
            rightRows = rows(rightMask);
            rightCols = cols(rightMask);
            rightVals = vals(rightMask);
            
            % compute common frame‐index in each group
            obj.waveStartFrame = mode(leftVals);
            obj.waveEndFrame   = mode(rightVals);
            
            % find the one pixel in each group whose frame‐index is closest
            % to that common value
            [~, li] = min(abs(leftVals  - obj.waveStartFrame));
            [~, ri] = min(abs(rightVals - obj.waveEndFrame));
            
            % store their [row, col]
            obj.waveStartCoord = [ leftRows(li),  leftCols(li) ]; % todo switch the start and the end (shouldn't matter for the computation)
            obj.waveEndCoord   = [ rightRows(ri), rightCols(ri) ];
            if obj.isManualFilter && ~isempty(obj.waveStartFrameManual) % todo better
                obj.waveStartFrame = obj.waveStartFrameManual;
                obj.waveEndFrame = obj.waveEndFrameManual;
                obj.waveStartCoord = obj.waveEndCoordManual; % todo: start and end flipped for consistency. change when fix 5 lines above
                obj.waveEndCoord = obj.waveStartCoordManual;
                obj.waveSpeedTotal = obj.waveSpeedManual;
            end
            if nargin >= 6 && ~isempty(leftCropFraction)
                obj.leftCropFraction = leftCropFraction;
            end
            distPX = obj.waveEndCoord(2) - obj.waveStartCoord(2);
            framesDiff = obj.waveEndFrame - obj.waveStartFrame;
            fps = 0.1; % todo better
            obj.waveSpeedTotal = (distPX / obj.pxPerMM) * fps / framesDiff * 3600;
            
            % obj.waveSpeedTotal = (obj.waveEndCoord(2) - obj.waveStartCoord(2)) / ...
            %     (obj.waveEndFrame - obj.waveStartFrame); % todo convert to real units with pxPerMM and fps
        end
        
        function plotPropertiesValues(obj)
            % Ensure means and SDs are calculated
            % if isempty(obj.holesMeans) || isempty(obj.holesSDs)
            %     [obj.holesMeans, obj.holesSDs] = obj.calculateHolesMeansAndSDs();
            % end
            %
            % Convert struct fields to cell arrays for displaying
            fieldNames = fieldnames(obj.holesMeans);
            numFields = numel(fieldNames);
            
            textLines = cell(numFields, 1);
            for i = 1:numFields
                field = fieldNames{i};
                meanVal = obj.holesMeans.(field);
                sdVal = obj.holesSDs.(field);
                
                if isnumeric(meanVal) && isnumeric(sdVal)
                    textLines{i} = sprintf('%s: %.2f ± %.2f', field, meanVal, sdVal);
                else
                    textLines{i} = sprintf('%s: N/A', field);
                end
            end
            
            % Define position and size of the annotation box
            xPos = 0.02; % Relative to figure width (normalized)
            yPos = 0.98; % Start from top
            width = 0.3;
            height = min(0.05 * numFields, 0.4); % Scale with content, max height 40%
            
            % Create annotation box
            annotation('textbox', [xPos, yPos - height, width, height], ...
                'String', textLines, ...
                'FitBoxToText', 'on', ...
                'EdgeColor', 'none', ...
                'BackgroundColor', [1, 1, 1, 0.7], ... % White with 70% opacity
                'FontSize', 10);
        end
        
    end
end