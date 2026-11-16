classdef VDS < handle
    properties
        rootFolder string = osPath("Assaf\EmmaLowResVideos");
        dataset table;
        entropyMatrix single;
        entropyFramesInterval = 500; % 1 minute
        longerThanMaxVideoNumFrames = 22000*1.5;
        nFramesToSample;
        
        climateData;
        %autoCorrMatrix;
        
        unknownGroupsMethod = "avg"; %"takeHalf"; % "omit", "avg"
    end
    methods
        function obj = VDS(rootFolder,isForceNew, unknownGroupsMethod)
            if nargin > 0
                obj.rootFolder = osPath(rootFolder);
            end
            if nargin < 2
                isForceNew = false;
            end
            if nargin > 2
                obj.unknownGroupsMethod = unknownGroupsMethod;
            end
            if ~isForceNew
                load("VDS"+obj.unknownGroupsMethod+".mat");
                return;
            end
            %–– 1) Find all .mat files under rootFolder (recursive)
            % Use the '**' wildcard (R2016b+) to search subfolders
            fileInfo = dir(fullfile(obj.rootFolder, '**', '*.mat'));
            filePaths = fullfile({fileInfo.folder}, {fileInfo.name});
            numOfVDs = numel(filePaths);
            
            obj.climateData = readtable('celegans_climate_zones.csv');
            obj.climateData.strain_name = string(obj.climateData.strain_name);
            obj.climateData.climate_zone = string(obj.climateData.climate_zone);
            
            %% struct array for the talble rows to be ok with the par for
            obj.nFramesToSample = floor(obj.longerThanMaxVideoNumFrames/obj.entropyFramesInterval);
            tempDataset = repmat(struct('vdPath', [], 'strain', [], 'climateZone', [], 'totalWorms', [], ...
                'cluster3PerFrameMean', [], 'cluster3PerFrameMeanNegative', [], 'cluster3PerFrameMedian', [], ...
                'cluster3DurationMean', [], 'cluster3DurationMedian', [], ...
                'cluster4PerFrameMean', [], 'cluster4PerFrameMedian', [], ...
                'cluster4DurationMean', [], 'cluster4DurationMedian', [], ...
                'meanEntropy', []), ...
                numOfVDs, 1);
            entropyMatrix = single(nan(numOfVDs,obj.nFramesToSample));
            parfor idx = 1:numOfVDs
            %for idx = 1:numOfVDs
                try
                    dispi(idx,1,numOfVDs, "processing vd",filePaths{idx})
                    % suppress the "no VideoReader thing
                    warning('off','MATLAB:audiovideo:VideoReader:FileNotFound');
                    data = load(filePaths{idx}, 'vd');
                    warning('on','MATLAB:audiovideo:VideoReader:FileNotFound');
                    vd = data.vd;
                    vd = obj.fixSizes(vd);
                    tempDataset(idx) = obj.getDatasetRow(vd);
                    entropyMatrix(idx,:) = obj.getFramesEntropies(vd);
                    tempDataset(idx).meanEntropy = mean(entropyMatrix(idx,:),'omitnan');
                    if max(entropyMatrix(idx,:)) > 10
                        error("max entropy: "+max(entropyMatrix(idx,:))+" indx: "+idx);
                    end
                catch ex
                    warning("could not load "+ osPath(filePaths{idx},Path.LOCAL));
                end
            end
            T = struct2table(tempDataset);
            obj.dataset = T;
            obj.entropyMatrix = entropyMatrix; %parfor
            %obj.autoCorrMatrix = obj.computeAutoCorrMatrix();
            
            save("VDS"+obj.unknownGroupsMethod+".mat","obj");
            obj.writeFramesCSV(obj.entropyMatrix, "entopies_"+obj.unknownGroupsMethod+".csv", "Ent");
            %obj.writeFramesCSV(obj.autoCorrMatrix, "autoCorr.csv", "autoCorr");
        end
        function scatterStrains(obj, colXName, colYName, strainsToPlot, mode, totalWorms, colorBy)
            % scatterStrains - Visualizes strains with optional contour lines per climate zone or strain coloring.
            % Usage: obj.scatterStrains("framesMean(negative)", "durationMean", [], 2, 40, 'zone');
            
            if nargin < 5 || isempty(mode)
                mode = 1;
            end
            if nargin < 7 || isempty(colorBy)
                colorBy = 'zone';
            end
            
            % Load and merge climate zone data
            climateData = readtable('celegans_climate_zones.csv');
            climateData.strain_name = string(climateData.strain_name);
            data = innerjoin(obj.dataset, climateData, 'LeftKeys', 'strain', 'RightKeys', 'strain_name');
            data = data(data.totalWorms == totalWorms, :);
            
            % Filter specific strains
            if nargin > 3 && ~isempty(strainsToPlot)
                data = data(ismember(data.strain, strainsToPlot), :);
            end
            
            % Extract variables
            X = data.(colXName);
            Y = data.(colYName);
            strains = string(data.strain);
            zones = categorical(data.climate_zone);
            
            % Setup coloring
            switch lower(colorBy)
                case 'zone'
                    rawKeys = categories(zones);
                case 'strain'
                    rawKeys = unique(strains);
                otherwise
                    error("colorBy must be 'zone' or 'strain'.");
            end
            % Ensure keys is cell array of char
            keys = cellstr(string(rawKeys));
            colors = lines(numel(keys));
            cmap = containers.Map(keys, num2cell(colors,2));
            
            % Choose grouping variable
            switch lower(colorBy)
                case 'zone'
                    groupVar = cellstr(string(zones));
                case 'strain'
                    groupVar = cellstr(strains);
            end
            
            % Prepare figure
            figure; hold on;
            xlabel(colXName, 'Interpreter','none');
            ylabel(colYName, 'Interpreter','none');
            
            title(totalWorms+ " worms, "+ length(unique(strains))+" strains, "+ "color by "+colorBy);
            grid on;
            
            % Plot data
            if mode == 1
                % Individual points
                for i = 1:numel(X)
                    key = groupVar{i};
                    color = cmap(key);
                    scatter(X(i), Y(i), 50, color, 'filled');
                    text(X(i), Y(i), [' ' char(strains(i))], 'Color', color, 'FontSize',9, 'Interpreter','none');
                end
            elseif mode == 2
                % Ellipse and center per group
                for i = 1:numel(keys)
                    key = keys{i};
                    idx = strcmp(groupVar, key);
                    xi = X(idx); yi = Y(idx);
                    if numel(xi) < 2, continue; end
                    mu = [mean(xi), mean(yi)];
                    covm = cov(xi, yi);
                    color = cmap(key);
                    % error ellipse
                    obj.error_ellipse(covm, mu, 'style','-','conf',0.95,'linewidth',1.2,'color',color);
                    % center point
                    scatter(mu(1), mu(2), 60, color, 'filled');
                    text(mu(1), mu(2), [' ' key], 'Color', color, 'FontSize',10, 'FontWeight','bold', 'Interpreter','none');
                end
            else
                error('mode must be 1 or 2');
            end
            
            % Overlay contours & legend if zone coloring
            if false % todo parameter, or bring back with if strcmpi(colorBy,'zone')
                % contour grid
                xg = linspace(min(X), max(X), 100);
                yg = linspace(min(Y), max(Y), 100);
                [Xg, Yg] = meshgrid(xg, yg);
                for i = 1:numel(keys)
                    zoneKey = keys{i}; idx = strcmp(groupVar, zoneKey);
                    xi = X(idx); yi = Y(idx);
                    if numel(xi) < 5, continue; end
                    try
                        [density,~,~] = ksdensity([xi yi], [Xg(:) Yg(:)]);
                        densGrid = reshape(density, size(Xg));
                        contour(Xg, Yg, densGrid, 5, 'LineColor', cmap(zoneKey), 'LineStyle','--','LineWidth',1.5);
                    catch
                        warning('KDE failed for zone %s', zoneKey);
                    end
                end
            end
            % legend
            h = gobjects(numel(keys),1);
            for i = 1:numel(keys)
                h(i) = scatter(nan, nan, 50, colors(i,:), 'filled', 'DisplayName', keys{i});
            end
            legend(h, 'Location','best');
            hold off;
        end
        
        function scatterStrains_old(obj, colXName, colYName, strainsToPlot, mode, totalWorms)
            % usage obj.scatterStrains("framesMean(negative)", "durationMean", [], 2, 40);
            % scatterStrains - Visualizes strains with optional contour lines per climate zone.
            %
            % Parameters:
            %   colXName (string): Name of the column for X-axis values.
            %   colYName (string): Name of the column for Y-axis values.
            %   strainsToPlot (cell array of strings, optional): Specific strains to plot. If omitted, all strains are plotted.
            %   mode (integer, optional): Visualization mode. 1 = individual points; 2 = center with distribution ellipse.
            
            if nargin < 5 || isempty(mode)
                mode = 1;
            end
            
            % Load climate zone data
            % climateData = readtable('celegans_climate_zones.csv');
            % climateData.strain_name = string(climateData.strain_name);
            % % Merge climate data with the dataset based on strain names
            % mergedData = innerjoin(obj.dataset, climateData, ...
            %     'LeftKeys', 'strain', 'RightKeys', 'strain_name');
            fileteredData = fileteredData(fileteredData.totalWorms == totalWorms,:);
            % Filter strains if strainsToPlot is provided
            if nargin > 3 && ~isempty(strainsToPlot)
                fileteredData = fileteredData(ismember(fileteredData.strain, strainsToPlot), :);
            end
            
            % Extract X and Y data
            X = fileteredData.(colXName);
            Y = fileteredData.(colYName);
            strains = fileteredData.strain;
            climateZones = categorical(fileteredData.climate_zone);
            
            % Define unique climate zones and assign colors
            uniqueZones = categories(climateZones);
            numZones = numel(uniqueZones);
            colorMap = lines(numZones); % Generate distinct colors
            
            % Map each climate zone to a color
            zoneColorMap = containers.Map(uniqueZones, num2cell(colorMap, 2));
            
            figure;
            hold on;
            xlabel(colXName, 'Interpreter', 'none');
            ylabel(colYName, 'Interpreter', 'none');
            title('Strain Scatter Plot with Climate Zone Contours');
            grid on;
            
            % Determine plot limits
            xMin = min(X);
            xMax = max(X);
            yMin = min(Y);
            yMax = max(Y);
            xRange = linspace(xMin, xMax, 100);
            yRange = linspace(yMin, yMax, 100);
            [XGrid, YGrid] = meshgrid(xRange, yRange);
            
            % Plot data based on the selected mode
            switch mode
                case 1
                    % Plot every sample
                    pointColors = cell2mat(values(zoneColorMap, cellstr(climateZones)));
                    scatter(X, Y, 50, pointColors, 'filled');
                    
                    % Label each point
                    for i = 1:numel(X)
                        text(X(i), Y(i), [' ' strains{i}], ...
                            'Color', pointColors(i, :), 'FontSize', 9, 'Interpreter', 'none');
                    end
                    
                case 2
                    % One ellipse + center per strain
                    uniqueStrains = unique(strains);
                    for s = 1:numel(uniqueStrains)
                        str = uniqueStrains{s};
                        idx = strcmp(strains, str);
                        xi = X(idx);
                        yi = Y(idx);
                        mu = [mean(xi), mean(yi)];
                        covm = cov(xi, yi);
                        
                        % Draw error ellipse at 95% confidence
                        zone = fileteredData.climateZone(find(idx, 1));
                        c = zoneColorMap(char(zone));
                        obj.error_ellipse(covm, mu, ...
                            'style', '-', 'conf', 0.95, 'linewidth', 1.2, ...
                            'color', c);
                        
                        % Plot center point
                        scatter(mu(1), mu(2), 60, c, 'filled');
                        text(mu(1), mu(2), [' ' str], ...
                            'Color', c, 'FontSize', 10, 'FontWeight', 'bold', 'Interpreter', 'none');
                    end
                    
                otherwise
                    error('Mode must be 1 or 2.');
            end
            
            % Overlay contour lines for each climate zone
            for i = 1:numZones
                zone = uniqueZones{i};
                idx = strcmp(climateZones, zone);
                xi = X(idx);
                yi = Y(idx);
                
                if numel(xi) < 5
                    continue; % Skip if insufficient data points
                end
                
                % Perform kernel density estimation
                try
                    [density, xEdges, yEdges] = ksdensity([xi, yi], [XGrid(:), YGrid(:)]);
                    densityGrid = reshape(density, size(XGrid));
                    
                    % Plot contour lines
                    contour(XGrid, YGrid, densityGrid, 5, ...
                        'LineColor', zoneColorMap(zone), 'LineWidth', 1.5, 'LineStyle', '--');
                catch
                    warning('Kernel density estimation failed for climate zone: %s', zone);
                end
            end
            
            % Create legend entries for each climate zone
            legendHandles = gobjects(numZones, 1);
            for i = 1:numZones
                h = scatter(nan, nan, 50, colorMap(i, :), 'filled', ...
                    'DisplayName', uniqueZones{i});
                legendHandles(i) = h;
            end
            
            % Display legend
            legend(legendHandles, 'Location', 'best');
            hold off;
        end
        
        function writeFramesCSV(obj, M, csvName, valsNamesPerfix)
            % writeEntropiesCSV  Export vdPath, strain, and entropies to CSV
            %
            %   obj.writeEntropiesCSV(filename) writes a CSV file named
            %   filename containing the columns:
            %     vdPath, strain, Entropy1, Entropy2, ..., EntropyM
            %   where M = size(obj.entropyMatrix,2).
            
            % 1) Extract vdPath and strain from the dataset table
            T0 = obj.dataset(:, {'vdPath', 'strain', 'totalWorms'});
            
            % 2) Convert entropyMatrix to a table
            [nRows, nCols] = size(M);
            if nRows ~= height(T0)
                error('Number of rows in entropyMatrix (%d) does not match number of rows in dataset (%d).', ...
                    nRows, height(T0));
            end
            
            % Generate names Entropy1, Entropy2, ...
            varNames = strcat(valsNamesPerfix+"Sec", string((obj.entropyFramesInterval*(1:nCols))/(8+1/3)));
            varNames = matlab.lang.makeValidName(varNames);  %# ensure valid field names
            
            T1 = array2table(M, 'VariableNames', varNames);
            
            % 3) Concatenate
            Tout = [T0, T1];
            
            % 4) Write to CSV
            writetable(Tout, csvName);
        end
    end
    methods(Access=private)
        function row = getDatasetRow(obj, vd)
            % creating the dataset row
            row.vdPath = osPath(vd.vidName,Path.LOCAL);
            row.strain = vd.strain;
            row.climateZone = obj.climateData.climate_zone(obj.climateData.strain_name == row.strain);
            row.totalWorms = vd.totalWorms;
            
            [clusters3PerFrames, clusters3PerFramesNegative] = obj.getClustersWormsPerFrame(vd,3, row.totalWorms);% total per frame >= clusternum
            [clusters3Duration, weights3] = obj.getClustersDurations(vd,3);
            [clusters4PerFrames, clusters4PerFramesNegative] = obj.getClustersWormsPerFrame(vd,4,row.totalWorms);
            [clusters4Duration, weights4] = obj.getClustersDurations(vd,4);
            
            
            row.cluster3PerFrameMean = mean(clusters3PerFrames);
            row.cluster3PerFrameMeanNegative = mean(clusters3PerFramesNegative);
            row.cluster3PerFrameMedian = median(clusters3PerFrames);
            row.cluster3DurationMean = mean(clusters3Duration, Weights=weights3);
            row.cluster3DurationMean(isnan(row.cluster3DurationMean)) = 0;
            row.cluster3DurationMedian = median(clusters3Duration, Weights=weights3);
            row.cluster3DurationMedian(isnan(row.cluster3DurationMedian)) = 0;
            row.cluster4PerFrameMean = mean(clusters4PerFrames);
            row.cluster4PerFrameMedian = median(clusters3PerFrames);
            row.cluster4DurationMean = mean(clusters4Duration, Weights=weights4);
            row.cluster4DurationMean(isnan(row.cluster4DurationMean)) = 0;
            row.cluster4DurationMedian = median(clusters4Duration, Weights=weights4);
            row.cluster4DurationMedian(isnan(row.cluster4DurationMedian)) = 0;
            row.meanEntropy = -1; % todo better
        end
        function vd = fixSizes(obj,vd)
            switch obj.unknownGroupsMethod
                % unknown groups take half min half max (if some split then
                % one)
                case "takeHalf"
                    % is the max maybe, at least statistically)
                    isMax = rand(height(vd.GGroups.Nodes),1) > 0.5;
                    vd.GGroups.Nodes.Size(isMax) = vd.GGroups.Nodes.MaxSize(isMax);
                    vd.GGroups.Nodes.Size(~isMax) = vd.GGroups.Nodes.MinSize(~isMax);
                case "omit"
                    idxToRemove = vd.GGroups.Nodes.MinSize ~= vd.GGroups.Nodes.MaxSize;
                    nodesToRemove = find(idxToRemove);
                    % Remove those nodes from the graph
                    vd.GGroups = rmnode(vd.GGroups, nodesToRemove);
                case "avg"
                    vd.GGroups.Nodes.Size = floor((vd.GGroups.Nodes.MinSize+vd.GGroups.Nodes.MaxSize)/2);
                case "min"
                    vd.GGroups.Nodes.Size = vd.GGroups.Nodes.MinSize;
                case "max"
                    vd.GGroups.Nodes.Size = vd.GGroups.Nodes.MaxSize;
                otherwise
                    error("unknown unknowGroupsMethod");
            end
        end
        function [clustersWormsNums, clustersWormsNumsNegative] = getClustersWormsPerFrame(obj, vd, minClusterSize, totalWorms)
            ggnodes = vd.GGroups.Nodes;
            maxFrameInd = max(ggnodes.MaxFrameIndex);
            clustersWormsNums = zeros(maxFrameInd,1);
            clustersWormsNumsNegative = zeros(maxFrameInd,1); %totalWorms - <3
            for i = 1:maxFrameInd
                frameGroupsRows = ggnodes(i >= ggnodes.MinFrameIndex & i <= ggnodes.MaxFrameIndex,:);
                clustersWormsNums(i) = sum(frameGroupsRows.Size(frameGroupsRows.Size >= minClusterSize));
                clustersWormsNumsNegative(i) = totalWorms - sum(frameGroupsRows.Size(frameGroupsRows.Size < minClusterSize));
            end
        end
        function [clustersWormsDurations, weights] = getClustersDurations(obj, vd, minClusterSize)
            ggnodes = vd.GGroups.Nodes;
            clustersNodes = ggnodes(ggnodes.Size >= minClusterSize,:);
            %clustersWormsDurations = clustersNodes.NFrames;
            weights = clustersNodes.Size;
            maxFrameInd = max(ggnodes.MaxFrameIndex);
            if height(clustersNodes) > 10
                estEndTimes = obj.estimateEndTimes(clustersNodes, maxFrameInd);
                clustersWormsDurations = estEndTimes - clustersNodes.MinFrameIndex;
                clustersWormsDurations(isnan(clustersWormsDurations)) = 0;
            elseif ~isempty(clustersNodes) %small table
                clustersWormsDurations = clustersNodes.MaxFrameIndex - clustersNodes.MinFrameIndex;
                clustersWormsDurations(isnan(clustersWormsDurations)) = 0;
            else %empty table
                clustersWormsDurations = [];
            end
        end
        
        function estEndTimes = estimateEndTimes(obj, dataTable, experimentEndTime)
            % estimateEndTimes  Estimate group‐level end times under right‐censoring
            %
            % USAGE:
            %   estEndTimes = estimateEndTimes(obj, dataTable, experimentEndTime)
            %
            % INPUTS (all vectors of length nGroups):
            %   dataTable.groupSize       [n×1] double
            %   dataTable.MinFrameIndex   [n×1] double
            %   dataTable.MaxFrameIndex   [n×1] double (use NaN for groups still active)
            %   experimentEndTime         scalar double
            %
            % OUTPUT:
            %   estEndTimes               [n×1] double, one estimate per group
            
            % Number of groups
            nG = height(dataTable);
            
            % Pre‐allocate
            durations = zeros(nG,1);
            censored  = false(nG,1);
            freq      = dataTable.Size;
            
            % 1) Build per‐group summary (duration up to censoring + censor flag)
            for i = 1:nG
                t0      = dataTable.MinFrameIndex(i);
                tEndRaw = dataTable.MaxFrameIndex(i);
                % right‐censor if NaN or beyond experiment end
                isCens    = isnan(tEndRaw) || tEndRaw >= experimentEndTime;
                censored(i) = isCens;
                % observed time
                durations(i) = min(tEndRaw, experimentEndTime) - t0;
            end
            
            % 2) Fit Weibull parameters via weighted MLE with censoring
            %    'Frequency' weights each group by its size,
            %    'Censoring' marks right‐censored observations
            durations(durations<1)=1;
            parmHat = mle( durations, ...
                'Distribution','weibull', ...
                'Censoring',  censored, ...
                'Frequency',  freq );
            % parmHat(1)=scale A, parmHat(2)=shape B :contentReference[oaicite:0]{index=0}
            
            % 3) Compute Weibull mean duration μ = A * Γ(1 + 1/B)
            A  = parmHat(1);
            B  = parmHat(2);
            mu = A * gamma(1 + 1/B);
            
            % 4) Build one estimate per group
            estEndTimes = zeros(nG,1);
            for i = 1:nG
                if ~censored(i)
                    % uncensored: true MaxFrameIndex
                    estEndTimes(i) = dataTable.MaxFrameIndex(i);
                else
                    % censored: impute start + μ
                    estEndTimes(i) = dataTable.MinFrameIndex(i) + mu;
                end
            end
        end
        function error_ellipse(obj, C, mu, varargin)
            % ERROR_ELLIPSE plots an error ellipse based on covariance matrix C at center mu
            % Usage: error_ellipse(C, mu, 'conf', 0.95, 'style', '--', 'color', [0.5 0.5 0.5])
            
            p = inputParser;
            addParameter(p, 'conf', 0.95);
            addParameter(p, 'style', '-');
            addParameter(p, 'color', [0 0 0]);
            addParameter(p, 'linewidth', 1);
            parse(p, varargin{:});
            
            s = -2 * log(1 - p.Results.conf);
            
            % Ensure C is symmetric
            C = (C + C') / 2;
            
            [V, D] = eig(C * s);
            
            % Ensure eigenvalues are non-negative
            D = diag(D);
            D(D < 0) = 0;
            D = diag(D);
            
            t = linspace(0, 2 * pi, 100);
            a = (V * sqrt(D)) * [cos(t); sin(t)];
            
            plot(mu(1) + a(1, :), mu(2) + a(2, :), ...
                p.Results.style, 'Color', p.Results.color, 'LineWidth', p.Results.linewidth);
        end
        function framesEntropies = getFramesEntropies(obj,vd)
            framesEntropies = single(nan(1,obj.nFramesToSample));
            for i = 1:obj.nFramesToSample
                frameInd = i*obj.entropyFramesInterval;
                ggnodes = vd.GGroups.Nodes;
                frameGroupsRows = ggnodes(frameInd >= ggnodes.MinFrameIndex & frameInd <= ggnodes.MaxFrameIndex,:);
                if ~isempty(frameGroupsRows)
                    framesEntropies(i) = obj.getEntropy(frameGroupsRows.Size); %-sum(plogp)
                end
            end
        end
        function H = getEntropy(obj,vec)
            vec = vec(:);                % ensure column vector
            total = sum(vec);
            if total == 0
                H = 0;
                return;
            end
            p = vec / total;             % convert to probabilities
            p(p == 0) = [];              % remove zero entries to avoid log(0)
            H = -sum(p .* log2(p));      % entropy in bits
        end
    end
end