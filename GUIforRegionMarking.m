function video_gui
    % Create a maximized figure window
    f = figure('Name','Video Region Marking','WindowState','maximized');
    handles.figure = f;
    
    % Create axes for image display (occupies most of the window except controls)
    handles.ax = axes('Parent', f, 'Units','normalized','Position',[0.05 0.25 0.9 0.70]);
    axis(handles.ax, 'image');
    
    %% Initialize videoData struct array
    % If videoData.mat exists, load it; otherwise, build a new struct array.
    if exist('videoData.mat', 'file')
        loadedData = load('videoData.mat', 'videoData');
        videoData = loadedData.videoData;
    else
        fileList = DatasetProcessor.collectFilesAndDirs(osPath('Assaf\mp4sFromTifs', Path.DATA), '.mp4');
        nVideos = length(fileList);
        videoData = repmat(struct('path','','coordinatesFood',[],'coordinatesReservoir',[], ...
                                  'isNoreservoir', false, 'isTooUnclear', false), nVideos, 1);
        for i = 1:nVideos
            videoData(i).path = fileList{i};
        end
    end
    handles.videoData = videoData;
    
    %% Create UI Controls
    
    % Popup (drop-down) for video selection.
    handles.popup = uicontrol('Parent', f, 'Style', 'popupmenu', 'Units', 'normalized',...
       'Position', [0.02, 0.15, 0.3, 0.06], 'Callback', @popupCallback);
    
    % Radio button group for classification: Food vs. Reservoir.
    handles.radioGroup = uibuttongroup('Parent', f, 'Title', 'Classification',...
        'Units','normalized','Position',[0.35, 0.10, 0.15, 0.12], 'SelectionChangedFcn', @radioCallback);
    handles.radioFood = uicontrol('Parent', handles.radioGroup, 'Style', 'radiobutton',...
        'String', 'Food', 'Units','normalized','Position',[0.1, 0.55, 0.8, 0.35], 'HandleVisibility','off');
    handles.radioReservoir = uicontrol('Parent', handles.radioGroup, 'Style', 'radiobutton',...
        'String', 'Reservoir', 'Units','normalized','Position',[0.1, 0.1, 0.8, 0.35], 'HandleVisibility','off');
    handles.radioGroup.SelectedObject = handles.radioFood;
    
    % "Save Selection" button saves both Food and Reservoir points plus the flags.
    handles.saveButton = uicontrol('Parent', f, 'Style', 'pushbutton', 'String', 'Save Selection',...
        'Units','normalized','Position', [0.52, 0.15, 0.15, 0.06], 'Callback', @saveSelectionCallback);
    
    % Two separate clear buttons.
    handles.clearFoodButton = uicontrol('Parent', f, 'Style', 'pushbutton', 'String', 'Clear Food',...
        'Units','normalized','Position', [0.70, 0.15, 0.1, 0.06], 'Callback', @clearFoodCallback);
    handles.clearReservoirButton = uicontrol('Parent', f, 'Style', 'pushbutton', 'String', 'Clear Reservoir',...
        'Units','normalized','Position', [0.82, 0.15, 0.1, 0.06], 'Callback', @clearReservoirCallback);
    
    % "Test Selection" button draws convex hulls for the current points.
    handles.testButton = uicontrol('Parent', f, 'Style', 'pushbutton', 'String', 'Test Selection',...
        'Units','normalized','Position', [0.88, 0.07, 0.1, 0.06], 'Callback', @testSelectionCallback);
    
    % "No Reservoir" checkbox (default unchecked).
    handles.noReservoirCheckbox = uicontrol('Parent', f, 'Style', 'checkbox', 'String', 'No Reservoir',...
        'Units','normalized','Position', [0.02, 0.07, 0.2, 0.06], 'Value', 0, 'Callback', @noReservoirCallback);
    
    % "Too Unclear" checkbox (default unchecked).
    handles.tooUnclearCheckbox = uicontrol('Parent', f, 'Style', 'checkbox', 'String', 'Too Unclear',...
        'Units','normalized','Position', [0.22, 0.07, 0.2, 0.06], 'Value', 0, 'Callback', @tooUnclearCallback);
    
    % Set mouse callback so that marking starts automatically on the displayed frame.
    set(f, 'WindowButtonDownFcn', @mouseButtonDown);
    
    % Initialize storage for marked points and graphics for each classification.
    handles.selectedPointsFood = [];
    handles.selectedPointsReservoir = [];
    handles.pointHandlesFood = [];
    handles.pointHandlesReservoir = [];
    handles.isDragging = false;
    handles.dragPoints = [];
    handles.dragLineHandle = [];
    
    guidata(f, handles);
    updateDropdownList();
    
    % Load the first video automatically.
    popupCallback();
    
    %% Callback and Helper Functions

    function updateDropdownList()
        videoData = handles.videoData;
        items = cell(length(videoData), 1);
        for i = 1:length(videoData)
            label = osPath(videoData(i).path, Path.LOCAL);
            % If the "Too Unclear" flag is set, mark with three stars.
            if isfield(videoData(i), 'isTooUnclear') && ~isempty(videoData(i).isTooUnclear) && videoData(i).isTooUnclear
                label = ['*** ' label];
            % Otherwise, if either Food is empty or (when reservoir is expected) Reservoir is empty, mark with one star.
            elseif isempty(videoData(i).coordinatesFood) || (~videoData(i).isNoreservoir && isempty(videoData(i).coordinatesReservoir))
                label = ['* ' label];
            end
            items{i} = label;
        end
        set(handles.popup, 'String', items);
    end

    function popupCallback(~, ~)
        idx = get(handles.popup, 'Value');
        videoData = handles.videoData;
        if idx < 1 || idx > length(videoData)
            return;
        end
        % Ensure the 'isTooUnclear' field exists.
        if ~isfield(videoData(idx), 'isTooUnclear')
            videoData(idx).isTooUnclear = false;
            handles.videoData = videoData;
        end
        % Update the "No Reservoir" and "Too Unclear" checkboxes.
        set(handles.noReservoirCheckbox, 'Value', videoData(idx).isNoreservoir);
        set(handles.tooUnclearCheckbox, 'Value', videoData(idx).isTooUnclear);
        
        % Load the first frame from the selected video.
        currentPath = osPath(videoData(idx).path);
        try
            vr = VideoReader(currentPath);
            vr.CurrentTime = 0;
            frame = readFrame(vr);
        catch
            errordlg('Unable to read video file.');
            return;
        end
        axes(handles.ax);
        imshow(frame);
        handles.frameImage = frame;
        
        % Restore stored points.
        handles.selectedPointsFood = videoData(idx).coordinatesFood;
        handles.selectedPointsReservoir = videoData(idx).coordinatesReservoir;
        
        % Clear and redraw markers.
        if isfield(handles, 'pointHandlesFood')
            for i = 1:length(handles.pointHandlesFood)
                if ishandle(handles.pointHandlesFood(i))
                    delete(handles.pointHandlesFood(i));
                end
            end
        end
        if isfield(handles, 'pointHandlesReservoir')
            for i = 1:length(handles.pointHandlesReservoir)
                if ishandle(handles.pointHandlesReservoir(i))
                    delete(handles.pointHandlesReservoir(i));
                end
            end
        end
        handles.pointHandlesFood = [];
        handles.pointHandlesReservoir = [];
        hold(handles.ax, 'on');
        for i = 1:size(handles.selectedPointsFood, 1)
            ph = plot(handles.ax, handles.selectedPointsFood(i,1), handles.selectedPointsFood(i,2), ...
                'o', 'Color', 'r', 'MarkerSize', 8, 'LineWidth', 2);
            handles.pointHandlesFood = [handles.pointHandlesFood; ph];
        end
        for i = 1:size(handles.selectedPointsReservoir, 1)
            ph = plot(handles.ax, handles.selectedPointsReservoir(i,1), handles.selectedPointsReservoir(i,2), ...
                'o', 'Color', 'b', 'MarkerSize', 8, 'LineWidth', 2);
            handles.pointHandlesReservoir = [handles.pointHandlesReservoir; ph];
        end
        hold(handles.ax, 'off');
        guidata(f, handles);
    end

    function radioCallback(~, ~)
        guidata(f, handles);
    end

    function mouseButtonDown(~, ~)
        cp = get(handles.ax, 'CurrentPoint');
        x = cp(1,1); y = cp(1,2);
        imgSize = size(handles.frameImage);
        if x < 1 || x > imgSize(2) || y < 1 || y > imgSize(1)
            return;
        end
        handles.isDragging = true;
        handles.dragPoints = [x, y];
        hold(handles.ax, 'on');
        currentClass = get(handles.radioGroup.SelectedObject, 'String');
        if strcmp(currentClass, 'Food')
            color = 'r';
        else
            color = 'b';
        end
        handles.dragLineHandle = plot(handles.ax, x, y, '-', 'Color', color, 'LineWidth', 2);
        hold(handles.ax, 'off');
        set(f, 'WindowButtonMotionFcn', @mouseMotion);
        set(f, 'WindowButtonUpFcn', @mouseButtonUp);
        guidata(f, handles);
    end

    function mouseMotion(~, ~)
        if ~handles.isDragging, return; end
        cp = get(handles.ax, 'CurrentPoint');
        x = cp(1,1); y = cp(1,2);
        imgSize = size(handles.frameImage);
        if x < 1 || x > imgSize(2) || y < 1 || y > imgSize(1)
            return;
        end
        handles.dragPoints = [handles.dragPoints; x, y];
        if ishandle(handles.dragLineHandle)
            set(handles.dragLineHandle, 'XData', handles.dragPoints(:,1), 'YData', handles.dragPoints(:,2));
        end
        guidata(f, handles);
    end

    function mouseButtonUp(~, ~)
        if ~handles.isDragging, return; end
        currentClass = get(handles.radioGroup.SelectedObject, 'String');
        if strcmp(currentClass, 'Food')
            pts = handles.selectedPointsFood;
            phArray = handles.pointHandlesFood;
            markerColor = 'r';
        else
            pts = handles.selectedPointsReservoir;
            phArray = handles.pointHandlesReservoir;
            markerColor = 'b';
        end
        
        % Single click: toggle point.
        if size(handles.dragPoints,1) == 1
            threshold = 10;
            x = handles.dragPoints(1,1); y = handles.dragPoints(1,2);
            removeIndex = [];
            for i = 1:size(pts, 1)
                if norm([x - pts(i,1), y - pts(i,2)]) < threshold
                    removeIndex = i;
                    break;
                end
            end
            if ~isempty(removeIndex)
                pts(removeIndex, :) = [];
                if length(phArray) >= removeIndex && ishandle(phArray(removeIndex))
                    delete(phArray(removeIndex));
                    phArray(removeIndex) = [];
                end
            else
                pts = [pts; x, y];
                hold(handles.ax, 'on');
                ph = plot(handles.ax, x, y, 'o', 'Color', markerColor, 'MarkerSize', 8, 'LineWidth', 2);
                hold(handles.ax, 'off');
                phArray = [phArray; ph];
            end
        else
            % Drag gesture: add all recorded points.
            pts = [pts; handles.dragPoints];
            hold(handles.ax, 'on');
            ph1 = plot(handles.ax, handles.dragPoints(1,1), handles.dragPoints(1,2), 'o', 'Color', markerColor, 'MarkerSize', 8, 'LineWidth', 2);
            ph2 = plot(handles.ax, handles.dragPoints(end,1), handles.dragPoints(end,2), 'o', 'Color', markerColor, 'MarkerSize', 8, 'LineWidth', 2);
            hold(handles.ax, 'off');
            phArray = [phArray; ph1; ph2];
        end
        
        if strcmp(currentClass, 'Food')
            handles.selectedPointsFood = pts;
            handles.pointHandlesFood = phArray;
        else
            handles.selectedPointsReservoir = pts;
            handles.pointHandlesReservoir = phArray;
        end
        
        handles.isDragging = false;
        handles.dragPoints = [];
        set(f, 'WindowButtonMotionFcn', '');
        set(f, 'WindowButtonUpFcn', '');
        guidata(f, handles);
    end

    function clearFoodCallback(~, ~)
        handles.selectedPointsFood = [];
        if isfield(handles, 'pointHandlesFood')
            for i = 1:length(handles.pointHandlesFood)
                if ishandle(handles.pointHandlesFood(i))
                    delete(handles.pointHandlesFood(i));
                end
            end
        end
        handles.pointHandlesFood = [];
        guidata(f, handles);
    end

    function clearReservoirCallback(~, ~)
        handles.selectedPointsReservoir = [];
        if isfield(handles, 'pointHandlesReservoir')
            for i = 1:length(handles.pointHandlesReservoir)
                if ishandle(handles.pointHandlesReservoir(i))
                    delete(handles.pointHandlesReservoir(i));
                end
            end
        end
        handles.pointHandlesReservoir = [];
        guidata(f, handles);
    end

    function saveSelectionCallback(~, ~)
        idx = get(handles.popup, 'Value');
        if idx < 1 || idx > length(handles.videoData)
            errordlg('Invalid video selection.');
            return;
        end
        % If "No Reservoir" is checked and reservoir points exist, prompt the user.
        noResChecked = get(handles.noReservoirCheckbox, 'Value');
        if noResChecked && ~isempty(handles.selectedPointsReservoir)
            choice = questdlg('No Reservoir is checked, but you have marked Reservoir coordinates. Please either uncheck or clear Reservoir coordinates.', ...
                'Conflict','Uncheck','Clear','Cancel','Cancel');
            switch choice
                case 'Uncheck'
                    set(handles.noReservoirCheckbox, 'Value', 0);
                    noResChecked = 0;
                case 'Clear'
                    clearReservoirCallback();
                otherwise
                    return;
            end
        end
        
        handles.videoData(idx).coordinatesFood = handles.selectedPointsFood;
        handles.videoData(idx).coordinatesReservoir = handles.selectedPointsReservoir;
        handles.videoData(idx).isNoreservoir = logical(get(handles.noReservoirCheckbox, 'Value'));
        handles.videoData(idx).isTooUnclear = logical(get(handles.tooUnclearCheckbox, 'Value'));
        updateDropdownList();
        videoData = handles.videoData; %#ok<NASGU>
        save('videoData.mat','videoData');
        msgbox('Selection saved.');
        guidata(f, handles);
    end

    function testSelectionCallback(~, ~)
        hold(handles.ax, 'on');
        % Visualize convex hull for Food points if at least 3 points exist.
        if ~isempty(handles.selectedPointsFood) && size(handles.selectedPointsFood,1) >= 3
            %kFood = convhull(handles.selectedPointsFood(:,1), handles.selectedPointsFood(:,2));
            %plot(handles.ax, handles.selectedPointsFood(kFood,1), handles.selectedPointsFood(kFood,2), 'r-', 'LineWidth', 2);
            x = handles.selectedPointsFood(:,1);
            y = handles.selectedPointsFood(:,2);
            plot([x; x(1)], [y; y(1)], 'r-', 'LineWidth', 2); % Close the loop
        end
        % Visualize convex hull for Reservoir points if at least 3 points exist.
        if ~isempty(handles.selectedPointsReservoir) && size(handles.selectedPointsReservoir,1) >= 3
            %kRes = convhull(handles.selectedPointsReservoir(:,1), handles.selectedPointsReservoir(:,2));
            %plot(handles.ax, handles.selectedPointsReservoir(kRes,1), handles.selectedPointsReservoir(kRes,2), 'b-', 'LineWidth', 2);
            x = handles.selectedPointsReservoir(:,1);
            y = handles.selectedPointsReservoir(:,2);
            plot([x; x(1)], [y; y(1)], 'b-', 'LineWidth', 2); % Close the loop
        end
        hold(handles.ax, 'off');
    end

    function noReservoirCallback(~, ~)
        idx = get(handles.popup, 'Value');
        if idx < 1 || idx > length(handles.videoData)
            return;
        end
        val = get(handles.noReservoirCheckbox, 'Value');
        handles.videoData(idx).isNoreservoir = logical(val);
        if val && ~isempty(handles.selectedPointsReservoir)
            warndlg('No Reservoir is checked. Please clear Reservoir coordinates or uncheck.');
        end
        updateDropdownList();
        guidata(f, handles);
    end

    function tooUnclearCallback(src, ~)
        idx = get(handles.popup, 'Value');
        if idx < 1 || idx > length(handles.videoData)
            return;
        end
        val = get(src, 'Value');
        handles.videoData(idx).isTooUnclear = logical(val);
        updateDropdownList();
        guidata(f, handles);
    end
end
