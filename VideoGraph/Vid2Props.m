classdef Vid2Props < handle
    methods (Static)
        function processVideo(vd)
            %disp(vd.vidName);
            vd.vr = VideoReader(vd.vidName);
            vd.propsArray = cell(numel(vd.vr.NumFrames), 1);
            backgroundMask = Vid2Props.getBackgroundMask(vd);% maybe remove
            for frameIndex = 1:vd.vr.NumFrames
                dispi(frameIndex,1000,vd.vr.NumFrames,"processing video," + vd.vidFileOnlyName);
                %binaryFrame = Vid2Props.getBinaryFrame(vd,frameIndex,backgroundMask);
                f = vd.vr.read(frameIndex);
                switch vd.vidType
                    case VidData.VID_TYPE_GRAY
                        binaryFrame = FB.binarizeEmma(f,backgroundMask);
                    case VidData.VID_TYPE_GREEN_TAGS
                        binaryFrame = FB.binarizeGreen(f, vd.tagLength, vd.tagIntensitySDs);
                    case VidData.VID_TYPE_SIM
                        binaryFrame = FB.binarizeSim(f);
                    otherwise
                        error("unknown vidType: "+vd.vidType+", " + vd.vidName);
                end
                stats = regionprops(binaryFrame, 'Area', 'BoundingBox', 'Centroid', "PixelIdxList");
                stats = stats([stats.Area] >= vd.minSingleArea); %% maybe remove
                [stats.FrameIndex] = deal(frameIndex);
                vd.propsArray{frameIndex} = stats;
            end
        end
    end
    methods(Static, Access=private)
        function backgroundMask = getBackgroundMask(vd) % bright in 90% of the frames (sub sampled)
            if ~vd.useBackgroundMask
                backgroundMask = false([vd.vr.Height, vd.vr.Width]);
                return;
            end
            sampSize = 100;
            span = int32(vd.vr.NumFrames/sampSize);
            if span == 0
                span = 1;
            end
            %sumFrames = zeros([vd.vr.Width,vd.vr.Height]);
            sumFrames = zeros([vd.vr.Height, vd.vr.Width]);
            inds = span:span:vd.vr.NumFrames;
            for i = inds
                dispi(i,1,vd.vr.NumFrames, "generating background mask for " + vd.vidFileOnlyName);
                f = vd.vr.read(i);
                fGray = toGray(f);
                bw = fGray > VidData.EMMA_THRESHOLD;
                sumFrames = sumFrames + double(bw);
            end
            backgroundMask = sumFrames > 0.9*sampSize;
            se = strel('disk', 3);
            backgroundMask = imdilate(backgroundMask, se);
        end
    end
end

