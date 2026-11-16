classdef FlatFieldCorrector < handle
    properties(Constant)
        MODE_IMG = 0;
        MODE_VID = 1;
    end
    properties
        mode = FlatFieldCorrector.MODE_IMG;
        ifr;%todo mode for video
        vidname;
        
        illuminationMask
        maskThresh = 20;
        
        
    end
    methods
        function obj = FlatFieldCorrector(folderOrVidName, mode)
            if nargin > 1 && mode == obj.MODE_VID
                obj.mode = mode;
                obj.vidname = folderOrVidName;
            else
                obj.ifr = ImageFolderReader(folderOrVidName);
            end
            obj.createIlluminationMask();
        end
        function f = flattenFrame(obj,f)
            f = double(f) ./ obj.illuminationMask; % Flatten illumination
            f(isinf(f)) = max(f(~isinf(f) & ~isnan(f)));% when illuminationMask is zero
        end
    end
    
    methods(Access = private)
        function createIlluminationMask(obj)
            if obj.mode == obj.MODE_IMG
                obj.createIlluminationMaskImg();
            else
                obj.createIlluminationMaskVid();
            end
        end
        function createIlluminationMaskImg(obj)
            if obj.ifr.isempty()
                obj.illuminationMask = zeros(obj.ifr.sampSize);
                return;
            end
            % create empty frame (named maxs. max brightness as worms are dark)
            maxs = uint8(-inf(obj.ifr.imgSize));
            for i = obj.ifr.sampInds
                dispi(i,1,obj.ifr.NumFrames, "sampling for illumination mask " + obj.vidname);
                img = obj.ifr.read(i);
                try
                maxs = max(maxs,img);
                catch me
                    disp("aa");
                end
            end
            % make the mask. frame will be (element) divided by the mask
            obj.illuminationMask = double(maxs) / max(double(maxs(:))); % Normalize to make it between 0 and 1
        end
        function createIlluminationMaskVid(obj)
            vr = VideoReader(obj.vidname);
            f = vr.read(1);
            f = rgb2gray(f);
            % create empty frame (named maxs. max brightness as worms are dark)
            maxs = uint8(-inf(size(f)));
            for i = 1:vr.NumFrames
                dispi(i,10,vr.NumFrames, "sampling for illumination mask");
                img = rgb2gray(vr.read(i));
                maxs = max(maxs,img);
            end
            % make the mask. frame will be (element) divided by the mask
            obj.illuminationMask = double(maxs) / max(double(maxs(:))); % Normalize to make it between 0 and 1
        end
    end
end