classdef DatasetProcessor < handle
    properties
        rootSrc;
        rootDest;
        fileType;
        processFunctionHandle;
        fileList;
        nFiles;
        forceNew = false;
        sampSize = [];
    end
    methods
        function createProcessedDataset(obj, rootSrc, rootDest, fileType, processFunctionHandle)
            fileList = DatasetProcessor.collectFilesAndDirs(rootSrc, fileType);
            nFiles = length(fileList);
            
            %filePaths = strings(nFiles,1);%todo make the table from the file list
            %successes = false(nFiles,1);
            [~, lastFolderSrc, ~] = fileparts(rootSrc);
            [~, lastFolderDest, ~] = fileparts(rootDest);
            processedFileListName = "processed_" + lastFolderSrc+ "_" + lastFolderDest +".txt";
            
            if obj.forceNew && isfile(processedFileListName)
                delete(processedFileListName);
            end
            
            % Opens a pool if none exists
            pool = gcp('nocreate'); % Get current parallel pool, but don't create a new one
            if isempty(pool)
                %pool = parpool('local', 4);
                pool = parpool;
            end
            numWorkers = pool.NumWorkers;
            
            if isempty(obj.sampSize)
                filesInds = 1:nFiles;
                sampSize = length(filesInds);
            else
                sampSize = obj.sampSize;
                filesInds = sort(randperm(nFiles,sampSize));
            end
            disp("§§§§§§§§§§§§§§§§§§§§§§§§§§§");
            disp("trying to process "+sampSize+" files");
            disp("§§§§§§§§§§§§§§§§§§§§§§§§§§§");
            pause(1); % so I will see how many files
            
            % Initialize DataQueue for modern asynchronous client-side progress tracking
            dq = parallel.pool.DataQueue;
            progressCount = 0;
            afterEach(dq, @(~) updateProgress());
            
            parfor i = 1:sampSize
                if i <= numWorkers
                    pause((i-1)/2);
                end
                srcPath = fileList{filesInds(i)};
                
                [~, ~, ext] = fileparts(srcPath);
                if DatasetProcessor.isAlreadyProcessed(srcPath, processedFileListName)
                    send(dq, []); % Count skipped files toward progress
                    continue;
                end
                
                if strcmpi(ext, fileType)
                    relativePath = strrep(srcPath, rootSrc, '');
                    destinationDir = fullfile(rootDest, fileparts(relativePath));
                    if ~exist(destinationDir, 'dir')
                        mkdir(destinationDir);
                    end
                    destPath = fullfile(rootDest, relativePath);
                    
                    % Note: Workers cannot read the global client-side progress count synchronously.
                    % Pass 0 or a placeholder if processFunctionHandle strictly requires a 3rd argument.
                    processFunctionHandle(srcPath, destPath, 0);
                    
                    DatasetProcessor.addToFinishedFiles(srcPath, processedFileListName);
                end
                send(dq, []); % Notify client that an iteration has finished
            end
            fprintf("\n"); % Move cursor to next line after loop completion
            
            function updateProgress()
                progressCount = progressCount + 1;
                disp("Progress: " + round(100 * progressCount / sampSize) + "% done (" + progressCount + "/" + sampSize + ")");
                disp("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");
            end
            DatasetProcessor.deleteEmptyFolders(rootDest);
        end
    end
    methods (Static)
        function fileList = collectFilesAndDirs(currentSource, fileType)
            % Initialize the list
            fileList = {};
            
            % Get list of all files and folders in the current directory
            filesAndFolders = dir(currentSource);
            
            % Remove '.' and '..' from the list
            filesAndFolders = filesAndFolders(~ismember({filesAndFolders.name}, {'.', '..'}));
            
            % Loop through each item
            for i = 1:length(filesAndFolders)
                % Full path of the item
                fullPath = fullfile(currentSource, filesAndFolders(i).name);
                
                if filesAndFolders(i).isdir
                    % If the item is a folder, recurse into it
                    subFolderList = DatasetProcessor.collectFilesAndDirs(fullPath,fileType);
                    if fileType == "" %folder
                        fileList = [fileList; {fullPath}];
                    end
                    fileList = [fileList; subFolderList];
                else
                    [~, ~, ext] = fileparts(fullPath);
                    if strcmpi(ext, fileType) && ~contains(fullPath, '._') %todo better
                        
                        % If the item is a file, add it to the list
                        fileList = [fileList; {fullPath}];
                    end
                end
            end
        end
    end
    methods(Static, Access=private)
        function deleteEmptyFolders(dest)
            % Call the recursive function to delete empty folders
            DatasetProcessor.removeEmptyFoldersRecursively(dest);
        end
        function removeEmptyFoldersRecursively(folderPath)
            % List all subfolders
            subFolders = dir(folderPath);
            subFolders = subFolders([subFolders.isdir]);
            subFolders = subFolders(~ismember({subFolders.name}, {'.', '..'}));
            
            % Recursively call this function on all subfolders
            for k = 1:length(subFolders)
                DatasetProcessor.removeEmptyFoldersRecursively(fullfile(folderPath, subFolders(k).name));
            end
            
            % After checking subfolders, delete this folder if it is empty
            d=dir(fullfile(folderPath, '*'));
            d=d(~ismember({d.name},{'.','..'}));
            if isempty(d)
                rmdir(folderPath);
            end
        end
        function processed = isAlreadyProcessed(filename, processedFile)
            % Check if the processed file exists
            if ~isfile(processedFile)
                % If the file doesn't exist, return false (not processed)
                processed = false;
                return;
            end
            
            % Open the processed files list
            try
                fid = fopen(processedFile, 'r');
                if fid == -1
                    error('Could not open file: %s', processedFile);
                end
                
                % Read the entire list
                finishedFiles = textscan(fid, '%s', 'Delimiter', '\n');
                fclose(fid);
                
                % Check if the file is in the list
                finishedFiles = finishedFiles{1}; % Extract the cell array of file names
                processed = any(strcmp(finishedFiles, filename));
            catch ME
                warning("Error reading processed files list: "+ ME.message);
                if fid ~= -1
                    fclose(fid);
                end
                processed = false; % In case of an error, assume the file isn't processed
            end
        end
        function addToFinishedFiles(filename, processedFile)
            maxRetries = 600;   % large values are better here
            retryDelay = 0.5; % Delay between retries (in seconds)
            
            for attempt = 1:maxRetries
                try
                    % Open the file in append mode, create it if it does not exist
                    fid = fopen(processedFile, 'a');
                    if fid == -1
                        error('Could not open file: %s', processedFile);
                    end
                    
                    % Write the filename and close the file
                    fprintf(fid, '%s\n', filename);
                    fclose(fid);
                    return; % Success, exit the function
                catch ME
                    if fid ~= -1
                        fclose(fid);
                    end
                    % If file is in use by another worker, wait and retry
                    warning('Attempt %d: Error writing to file: %s. Retrying...', attempt, ME.message);
                    pause(retryDelay+rand);
                end
            end
            
            % If we exhausted retries, throw an error
            error('Failed to write to the file after %d attempts.', maxRetries);
        end
    end
end
