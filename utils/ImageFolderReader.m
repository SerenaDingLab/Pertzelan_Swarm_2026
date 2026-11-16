classdef ImageFolderReader < handle
    properties
        sampSize = 100;
        imgSize;
        NumFrames;
        isAcutallyAVI = false;
        sampInds;
    end
    properties(Access=private)
        folderOrFilName;
        
        folderName;
        imageFiles;
        imgType = ["tif", "png", "jpg"];    
    end
    properties (Transient)
        vr;    % VideoReader handle - transient so not saved in .mat files
    end
    methods
        function obj = ImageFolderReader(folderOrFilName)
            obj.folderOrFilName = folderOrFilName;
            
            [~,~,ext]  = fileparts(folderOrFilName);
            if ext == ".avi"
                obj.isAcutallyAVI = true;
            end
            if obj.isAcutallyAVI
                obj.vr = VideoReader(obj.folderOrFilName);
                if isempty(obj.vr)
                    obj.NumFrames = 0;
                    return;
                end
                obj.NumFrames = obj.vr.NumFrames;
            else
                obj.folderName = folderOrFilName;
                %obj.imageFiles = dir(fullfile(obj.folderName, "*"+obj.imgType)); % Get list of TIF images
                obj.imageFiles = dir(fullfile(obj.folderName, "*." + obj.imgType));
                if any(startsWith({obj.imageFiles.name}, '._'))
                    error(obj.folderName + " has files start with ._");
                end
                if isempty(obj.imageFiles)
                    obj.NumFrames = 0;
                    return;
                end
                obj.NumFrames = numel(obj.imageFiles);
            end
            chunkSize = floor(obj.NumFrames/obj.sampSize);
            obj.sampInds = chunkSize:floor(obj.NumFrames/obj.sampSize):obj.NumFrames-chunkSize;% first and lart frames may be problematic
            img = obj.read(1);
            obj.imgSize = size(img);
        end
        function val = isempty(obj)
            val = obj.NumFrames == 0;
        end
        function img = read(obj,i)
            if obj.isAcutallyAVI
                img = toGray(obj.vr.read(i));
            else
                try
                    img = rgb2gray(imread(fullfile(obj.folderName, obj.imageFiles(i).name)));
                catch
                    img = uint8(zeros(obj.imgSize)+255);%todo hardcoding white frame as I use it for the "min" based allFrames function
                end
            end
        end
    end
    methods (Static)
        function obj = loadobj(obj)
            if obj.isAcutallyAVI
                try
                    obj.vr = VideoReader(obj.folderOrFilName);
                catch
                    obj.vr = [];
                    obj.NumFrames = 0;
                end
            end
        end
    end
    
end