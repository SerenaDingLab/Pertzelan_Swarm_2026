function WavesSpeedGUI()
%   Main GUI for video analysis with interactive point selection

% Initialize data
gui = struct();
gui.rootFolder = osPath('Assaf\mp4sFromTifs\Dataset1_15_wurmuration\ProcessedVideos\BRIGHTFIELD_TIFF', Path.DATA);
gui.matFile = 'wavesSpeedsAnnotations.mat';
gui.pxPerMM = 30;
gui.fps = 0.1;
gui.defaultFramesDist = 500;

% Load or create results table
if exist(gui.matFile, 'file')
    load(gui.matFile, 'resultsTable');
    gui.resultsTable = resultsTable;
    gui.resultsTable.path = osPath(gui.resultsTable.path);
else
    gui.resultsTable = table('Size', [0 10], ...
        'VariableTypes', {'string', 'string', 'string', 'double', 'double', 'double', 'cell', 'cell', 'double', 'double'}, ...
        'VariableNames', {'path', 'strain', 'experiment', 'videoNumber', 'startFrame', 'endFrame', 'startCoord', 'endCoord', 'distance', 'speed'});
end

% Create figure
gui.fig = figure('Name', 'Waves Speed Analysis Tool', ...
    'NumberTitle', 'off', ...
    'Position', [100 100 1200 700], ...
    'CloseRequestFcn', @closeFigure);

% Create UI controls panel
controlPanel = uipanel(gui.fig, 'Position', [0.02 0.7 0.96 0.28]);

% Video selection dropdown
uicontrol(controlPanel, 'Style', 'text', ...
    'String', 'Select Video:', ...
    'Units', 'normalized', ...
    'Position', [0.02 0.75 0.15 0.15], ...
    'HorizontalAlignment', 'left');

gui.videoDropdown = uicontrol(controlPanel, 'Style', 'popupmenu', ...
    'String', {'Select a video...'}, ...
    'Units', 'normalized', ...
    'Position', [0.18 0.75 0.5 0.15], ...
    'Callback', @loadAndProcess);

gui.refreshBtn = uicontrol(controlPanel, 'Style', 'pushbutton', ...
    'String', 'Refresh List', ...
    'Units', 'normalized', ...
    'Position', [0.70 0.75 0.12 0.15], ...
    'Callback', @refreshVideoList);

% Frame controls
uicontrol(controlPanel, 'Style', 'text', ...
    'String', 'Start Frame:', ...
    'Units', 'normalized', ...
    'Position', [0.02 0.50 0.15 0.15], ...
    'HorizontalAlignment', 'left');

gui.startFrameEdit = uicontrol(controlPanel, 'Style', 'edit', ...
    'String', '1', ...
    'Units', 'normalized', ...
    'Position', [0.18 0.50 0.10 0.15]);

uicontrol(controlPanel, 'Style', 'text', ...
    'String', 'End Frame:', ...
    'Units', 'normalized', ...
    'Position', [0.30 0.50 0.15 0.15], ...
    'HorizontalAlignment', 'left');

gui.endFrameEdit = uicontrol(controlPanel, 'Style', 'edit', ...
    'String', '501', ...
    'Units', 'normalized', ...
    'Position', [0.46 0.50 0.10 0.15]);

gui.processBtn = uicontrol(controlPanel, 'Style', 'pushbutton', ...
    'String', 'Process Frames', ...
    'Units', 'normalized', ...
    'Position', [0.58 0.50 0.12 0.15], ...
    'Callback', @processFrames);

uicontrol(controlPanel, 'Style', 'text', ...
    'String', 'Total Frames:', ...
    'Units', 'normalized', ...
    'Position', [0.72 0.50 0.12 0.15], ...
    'HorizontalAlignment', 'left');

gui.totalFramesText = uicontrol(controlPanel, 'Style', 'text', ...
    'String', '-', ...
    'Units', 'normalized', ...
    'Position', [0.85 0.50 0.10 0.15], ...
    'HorizontalAlignment', 'left', ...
    'FontWeight', 'bold');

% Parameters
uicontrol(controlPanel, 'Style', 'text', ...
    'String', 'px/mm:', ...
    'Units', 'normalized', ...
    'Position', [0.02 0.25 0.10 0.15], ...
    'HorizontalAlignment', 'left');

gui.pxPerMMEdit = uicontrol(controlPanel, 'Style', 'edit', ...
    'String', num2str(gui.pxPerMM), ...
    'Units', 'normalized', ...
    'Position', [0.13 0.25 0.08 0.15]);

uicontrol(controlPanel, 'Style', 'text', ...
    'String', 'FPS:', ...
    'Units', 'normalized', ...
    'Position', [0.23 0.25 0.08 0.15], ...
    'HorizontalAlignment', 'left');

gui.fpsEdit = uicontrol(controlPanel, 'Style', 'edit', ...
    'String', num2str(gui.fps), ...
    'Units', 'normalized', ...
    'Position', [0.32 0.25 0.08 0.15]);

% Results display
uicontrol(controlPanel, 'Style', 'text', ...
    'String', 'Distance (px):', ...
    'Units', 'normalized', ...
    'Position', [0.02 0.02 0.15 0.12], ...
    'HorizontalAlignment', 'left');

gui.distText = uicontrol(controlPanel, 'Style', 'text', ...
    'String', '-', ...
    'Units', 'normalized', ...
    'Position', [0.18 0.02 0.10 0.12], ...
    'HorizontalAlignment', 'left', ...
    'FontWeight', 'bold');

uicontrol(controlPanel, 'Style', 'text', ...
    'String', 'Speed (mm/h):', ...
    'Units', 'normalized', ...
    'Position', [0.30 0.02 0.15 0.12], ...
    'HorizontalAlignment', 'left');

gui.speedText = uicontrol(controlPanel, 'Style', 'text', ...
    'String', '-', ...
    'Units', 'normalized', ...
    'Position', [0.46 0.02 0.10 0.12], ...
    'HorizontalAlignment', 'left', ...
    'FontWeight', 'bold');

gui.saveBtn = uicontrol(controlPanel, 'Style', 'pushbutton', ...
    'String', 'Save Result', ...
    'Units', 'normalized', ...
    'Position', [0.70 0.02 0.12 0.18], ...
    'Callback', @saveResult, ...
    'Enable', 'off');

% Status line
gui.statusText = uicontrol(controlPanel, 'Style', 'text', ...
    'String', 'Ready', ...
    'Units', 'normalized', ...
    'Position', [0.02 -0.15 0.96 0.12], ...
    'HorizontalAlignment', 'left', ...
    'FontSize', 9, ...
    'ForegroundColor', [0 0.5 0]);

% Image display axes
gui.ax = axes(gui.fig, 'Position', [0.05 0.08 0.9 0.57]);

% Initialize variables
gui.vr = [];
gui.currentVideo = '';
gui.c1 = [];
gui.c2 = [];
gui.h1 = [];
gui.h2 = [];
gui.hLine = [];
gui.dragging = false;
gui.dragPoint = 0;

% Helper function to update status
    function updateStatus(msg, isError)
        if nargin < 2
            isError = false;
        end
        set(gui.statusText, 'String', msg);
        if isError
            set(gui.statusText, 'ForegroundColor', [0.8 0 0]);
        else
            set(gui.statusText, 'ForegroundColor', [0 0.5 0]);
        end
        drawnow;
    end

% Populate video list
refreshVideoList();

% Auto-load and process first video if available
videoList = get(gui.videoDropdown, 'String');
if ~isempty(videoList) && ~strcmp(videoList{1}, 'No videos found')
    set(gui.videoDropdown, 'Value', 1);
    loadAndProcess();
end

% Nested callback functions
    function refreshVideoList(~, ~)
        % Store current selection
        currentIdx = get(gui.videoDropdown, 'Value');
        
        % Get all mp4 files including subfolders
        files = dir(fullfile(gui.rootFolder, '**', '*.mp4'));
        
        if isempty(files)
            set(gui.videoDropdown, 'String', {'No videos found'});
            return;
        end
        
        % Store file info and compute video metadata
        gui.fileList = files;
        gui.fileMetadata = cell(length(files), 1);
        
        for i = 1:length(files)
            fullPath = fullfile(files(i).folder, files(i).name);
            
            % Extract metadata
            metadata = extractVideoMetadata(fullPath);
            gui.fileMetadata{i} = metadata;
        end
        
        % Check which files are processed
        videoList = cell(length(files), 1);
        for i = 1:length(files)
            fullPath = fullfile(files(i).folder, files(i).name);
            isProcessed = any(strcmp(gui.resultsTable.path, fullPath));
            
            % Create relative path for display
            relativePath = strrep(fullPath, [gui.rootFolder filesep], '');
            
            if isProcessed
                videoList{i} = ['* ' relativePath];
            else
                videoList{i} = relativePath;
            end
        end
        
        % Restore selection or set to 1 if out of bounds
        if currentIdx > length(videoList)
            currentIdx = 1;
        end
        
        set(gui.videoDropdown, 'String', videoList, 'Value', currentIdx);
    end

    function metadata = extractVideoMetadata(fullPath)
        % Extract strain, experiment, and video number from path
        metadata = struct();
        
        % Extract strain (N2 or DA609) from path
        if contains(fullPath, 'N2', 'IgnoreCase', true)
            metadata.strain = 'N2';
        elseif contains(fullPath, 'DA609', 'IgnoreCase', true)
            metadata.strain = 'DA609';
        else
            metadata.strain = 'Unknown';
        end
        
        % Extract experiment (last subfolder before the file)
        [parentFolder, ~, ~] = fileparts(fullPath);
        [~, experimentName, ~] = fileparts(parentFolder);
        metadata.experiment = experimentName;
        
        % Get all videos in the same experiment folder for numbering
        expVideos = dir(fullfile(parentFolder, '*.mp4'));
        [~, sortIdx] = sort({expVideos.name});
        
        % Find the video number (position in sorted list)
        [~, fileName, ~] = fileparts(fullPath);
        videoIdx = find(strcmp({expVideos(sortIdx).name}, [fileName '.mp4']));
        if ~isempty(videoIdx)
            metadata.videoNumber = videoIdx;
        else
            metadata.videoNumber = 0;
        end
    end

    function loadAndProcess(~, ~)
        idx = get(gui.videoDropdown, 'Value');
        videoList = get(gui.videoDropdown, 'String');
        
        if idx < 1 || idx > length(videoList) || ~isfield(gui, 'fileList')
            return;
        end
        
        % Get full path from stored file list
        gui.currentVideo = fullfile(gui.fileList(idx).folder, gui.fileList(idx).name);
        gui.currentMetadata = gui.fileMetadata{idx};
        
        try
            gui.vr = VideoReader(gui.currentVideo);
            
            % Update total frames display
            set(gui.totalFramesText, 'String', num2str(gui.vr.NumFrames));
            
            % Check if this video is already in the results table
            existingIdx = find(strcmp(gui.resultsTable.path, gui.currentVideo));
            
            if ~isempty(existingIdx)
                % Load existing values from table
                row = gui.resultsTable(existingIdx(1), :);
                set(gui.startFrameEdit, 'String', num2str(row.startFrame));
                set(gui.endFrameEdit, 'String', num2str(row.endFrame));
                
                updateStatus(sprintf('Loaded existing annotation for: %s', gui.fileList(idx).name));
                
                % Process frames (this will display the image)
                processFrames();
                
                % Override the detected points with saved coordinates
                gui.c1 = row.startCoord{1};
                gui.c2 = row.endCoord{1};
                
                % Update visual elements
                set(gui.h1, 'XData', gui.c1(1), 'YData', gui.c1(2));
                set(gui.h2, 'XData', gui.c2(1), 'YData', gui.c2(2));
                set(gui.hLine, 'XData', [gui.c1(1) gui.c2(1)], ...
                    'YData', [gui.c1(2) gui.c2(2)]);
                
                updateResults();
            else
                % New video - set default end frame and process
                endFrame = min(gui.defaultFramesDist + 1, gui.vr.NumFrames);
                set(gui.endFrameEdit, 'String', num2str(endFrame));
                
                updateStatus(sprintf('Loaded video: %s (Total frames: %d)', gui.fileList(idx).name, gui.vr.NumFrames));
                
                % Automatically process frames
                processFrames();
            end
            
        catch ME
            updateStatus(['Error loading video: ' ME.message], true);
            fprintf('Error loading video:\n');
            disp(getReport(ME, 'extended', 'hyperlinks', 'on'));
        end
    end

    function processFrames(~, ~)
        if isempty(gui.vr)
            updateStatus('Please select a video first', true);
            return;
        end
        
        startFrame = str2double(get(gui.startFrameEdit, 'String'));
        endFrame = str2double(get(gui.endFrameEdit, 'String'));
        
        % Validate and correct frame numbers
        framesCorrected = false;
        if isnan(startFrame) || startFrame < 1
            startFrame = 1;
            framesCorrected = true;
        end
        if isnan(endFrame) || endFrame > gui.vr.NumFrames
            endFrame = gui.vr.NumFrames;
            framesCorrected = true;
        end
        if endFrame <= startFrame
            endFrame = min(startFrame + 1, gui.vr.NumFrames);
            framesCorrected = true;
        end
        
        % Update UI with corrected values
        if framesCorrected
            set(gui.startFrameEdit, 'String', num2str(startFrame));
            set(gui.endFrameEdit, 'String', num2str(endFrame));
            updateStatus(sprintf('Frame range corrected to [%d, %d]', startFrame, endFrame));
        end
        
        try
            % Read frames
            f1 = read(gui.vr, startFrame);
            f2 = read(gui.vr, endFrame);
            
            % Process
            gf1 = rgb2gray(f1);
            gf2 = rgb2gray(f2);
            fDiff = abs(im2double(gf2) - im2double(gf1));
            bw = imbinarize(fDiff);
            props = regionprops(bw, "Area", "Centroid");
            
            if length(props) < 2
                updateStatus('Could not find two distinct regions', true);
                return;
            end
            
            [~, idx] = sort([props.Area], "descend");
            gui.c1 = props(idx(1)).Centroid;
            gui.c2 = props(idx(2)).Centroid;
            
            % Display
            cla(gui.ax);
            imshow(fDiff, [], 'Parent', gui.ax);
            hold(gui.ax, 'on');
            
            % Draw line and points
            gui.hLine = plot(gui.ax, [gui.c1(1) gui.c2(1)], [gui.c1(2) gui.c2(2)], ...
                'y-', 'LineWidth', 2);
            gui.h1 = plot(gui.ax, gui.c1(1), gui.c1(2), 'ro', ...
                'MarkerSize', 12, 'LineWidth', 2, 'MarkerFaceColor', 'r');
            gui.h2 = plot(gui.ax, gui.c2(1), gui.c2(2), 'go', ...
                'MarkerSize', 12, 'LineWidth', 2, 'MarkerFaceColor', 'g');
            
            % Set up dragging
            set(gui.h1, 'ButtonDownFcn', @(~,~)startDrag(1));
            set(gui.h2, 'ButtonDownFcn', @(~,~)startDrag(2));
            set(gui.fig, 'WindowButtonMotionFcn', @dragPoint);
            set(gui.fig, 'WindowButtonUpFcn', @stopDrag);
            
            updateResults();
            set(gui.saveBtn, 'Enable', 'on');
            
            if ~framesCorrected
                updateStatus('Frames processed successfully');
            end
            
        catch ME
            updateStatus(['Error processing frames: ' ME.message], true);
            fprintf('Error processing frames:\n');
            disp(getReport(ME, 'extended', 'hyperlinks', 'on'));
        end
    end

    function startDrag(pointNum)
        gui.dragging = true;
        gui.dragPoint = pointNum;
    end

    function dragPoint(~, ~)
        if ~gui.dragging
            return;
        end
        
        pt = get(gui.ax, 'CurrentPoint');
        x = pt(1,1);
        y = pt(1,2);
        
        % Update coordinates
        if gui.dragPoint == 1
            gui.c1 = [x, y];
            set(gui.h1, 'XData', x, 'YData', y);
        else
            gui.c2 = [x, y];
            set(gui.h2, 'XData', x, 'YData', y);
        end
        
        % Update line
        set(gui.hLine, 'XData', [gui.c1(1) gui.c2(1)], ...
            'YData', [gui.c1(2) gui.c2(2)]);
        
        updateResults();
    end

    function stopDrag(~, ~)
        gui.dragging = false;
        gui.dragPoint = 0;
    end

    function updateResults()
        % Update parameters from UI
        gui.pxPerMM = str2double(get(gui.pxPerMMEdit, 'String'));
        gui.fps = str2double(get(gui.fpsEdit, 'String'));
        
        % Calculate
        distPX = sqrt(sum((gui.c1 - gui.c2).^2));
        startFrame = str2double(get(gui.startFrameEdit, 'String'));
        endFrame = str2double(get(gui.endFrameEdit, 'String'));
        framesDiff = endFrame - startFrame;
        speed = (distPX / gui.pxPerMM) * gui.fps / framesDiff * 3600;
        
        % Update display
        set(gui.distText, 'String', sprintf('%.2f', distPX));
        set(gui.speedText, 'String', sprintf('%.3f', speed));
        title(gui.ax, sprintf('Frames %d-%d | Dist: %.2f px | Speed: %.3f mm/h', ...
            startFrame, endFrame, distPX, speed));
    end

    function saveResult(~, ~)
        if isempty(gui.c1) || isempty(gui.c2)
            updateStatus('No data to save', true);
            return;
        end
        
        startFrame = str2double(get(gui.startFrameEdit, 'String'));
        endFrame = str2double(get(gui.endFrameEdit, 'String'));
        framesDiff = endFrame - startFrame;
        distPX = sqrt(sum((gui.c1 - gui.c2).^2));
        speed = (distPX / gui.pxPerMM) * gui.fps / framesDiff * 3600;
        
        % Get metadata for current video
        strain = gui.currentMetadata.strain;
        experiment = gui.currentMetadata.experiment;
        videoNumber = gui.currentMetadata.videoNumber;
        
        % Check if this video already exists in the table
        existingIdx = find(strcmp(gui.resultsTable.path, gui.currentVideo));
        
        try
            if ~isempty(existingIdx)
                % Update existing row
                gui.resultsTable.strain(existingIdx(1)) = strain;
                gui.resultsTable.experiment(existingIdx(1)) = experiment;
                gui.resultsTable.videoNumber(existingIdx(1)) = videoNumber;
                gui.resultsTable.startFrame(existingIdx(1)) = startFrame;
                gui.resultsTable.endFrame(existingIdx(1)) = endFrame;
                gui.resultsTable.startCoord{existingIdx(1)} = gui.c1;
                gui.resultsTable.endCoord{existingIdx(1)} = gui.c2;
                gui.resultsTable.distance(existingIdx(1)) = distPX;
                gui.resultsTable.speed(existingIdx(1)) = speed;
                updateStatus('Result updated successfully!');
            else
                % Create new row
                newRow = {gui.currentVideo, strain, experiment, videoNumber, startFrame, endFrame, ...
                    {gui.c1}, {gui.c2}, distPX, speed};
                
                % Add to table
                gui.resultsTable = [gui.resultsTable; newRow];
                updateStatus('Result saved successfully!');
            end
            
            % Save to mat file
            resultsTable = gui.resultsTable; %#ok<NASGU>
            save(gui.matFile, 'resultsTable');
            
            % Refresh video list to show asterisk but maintain current selection
            refreshVideoList();
            
        catch ME
            updateStatus(['Error saving result: ' ME.message], true);
            fprintf('Error saving result:\n');
            disp(getReport(ME, 'extended', 'hyperlinks', 'on'));
        end
    end

    function closeFigure(~, ~)
        % Save results before closing
        if ~isempty(gui.resultsTable)
            resultsTable = gui.resultsTable; %#ok<NASGU>
            save(gui.matFile, 'resultsTable');
        end
        delete(gui.fig);
    end
end