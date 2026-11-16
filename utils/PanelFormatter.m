classdef PanelFormatter < handle
    % PanelFormatter  Format and export publication-ready figure panels.
    %
    % All sizing is width-driven.
    % Plot height = cellWidth / plotAspect. Image height from aspect ratio.
    %
    % Usage:
    %   pf = PanelFormatter();
    %
    %   myObj.plot();
    %   pf.label(gca, 1);                          % "a"
    %   pf.label(gca, [1 1]);                      % "a(i)"
    %   pf.label(gca, [1 2]);                      % "(ii)"
    %   pf.exportPlot("panels/fig3a", gcf, 1/3);
    %
    %   pf.exportImage(path, 1/3);                 % 1 image, no extras
    %   pf.exportImage(path, 1/3, 2, 20, [1 3]);  % nStack, pxPerMm, label
    %
    %   [img, rect]        = pf.interactiveCropImage("snap.png");
    %   [img, rect, frame] = pf.interactiveCropVidFrame("movie.mp4", 0);
    
    properties
        fmt    struct;
        target string = "double";
        scaleBarMM double = 5;
    end
    
    methods (Static)
        function f = NatComm()
            f.fontName      = "Arial";
            f.fontSize      = 7;
            f.labelFontSize = 8;
            f.lineWidth     = 0.75;
            f.singleColMM   = 88;
            f.doubleColMM   = 180;
            f.gapMM       = 2;
            f.rowHeightMM = 45;
            f.DPI           = 300;
            f.labelPosition = "northwest";
        end
    end
    
    methods
        function obj = PanelFormatter(formatName, target)
            if nargin < 1 || isempty(formatName), formatName = "NatComm"; end
            if nargin < 2 || isempty(target),     target     = "double";  end
            obj.fmt    = PanelFormatter.(formatName)();
            obj.target = target;
        end
        
        function apply(obj, fig)
            if nargin < 2, fig = gcf; end
            set(fig, 'Color','white');
            for ax = findall(fig, 'Type','axes')'
                if strcmpi(ax.Tag,'legend'), continue; end
                set(ax, 'FontName',  char(obj.fmt.fontName), ...
                    'FontSize',  obj.fmt.fontSize, ...
                    'LineWidth', obj.fmt.lineWidth, ...
                    'Color',    'white', ...
                    'XColor',   'black', ...
                    'YColor',   'black', ...
                    'ZColor',   'black');
                ax.Title.FontName  = char(obj.fmt.fontName);
                ax.XLabel.FontName = char(obj.fmt.fontName);
                ax.YLabel.FontName = char(obj.fmt.fontName);
            end
        end
        
        function label(obj, ax, hierarchy, position)
            % scalar  -> "a"
            % [p 1]   -> "a(i)"
            % [p s>1] -> "(ii)", "(iii)", ...
            if nargin < 4 || isempty(position), position = obj.fmt.labelPosition; end
            if numel(hierarchy) == 1
                str = PanelFormatter.letter(hierarchy);
                % elseif hierarchy(2) == 1
                %     str = PanelFormatter.letter(hierarchy(1)) + "(" + PanelFormatter.roman(1) + ")";
            else
                str = "(" + PanelFormatter.roman(hierarchy(2)) + ")";
            end
            coords = PanelFormatter.labelCoords(position);
            valign = "top";   if contains(position,"south"), valign = "bottom"; end
            halign = "left";  if contains(position,"east"),  halign = "right";  end
            text(ax, coords(1), coords(2), char(str), ...
                'Units','normalized', ...
                'FontName',    char(obj.fmt.fontName), ...
                'FontSize',    obj.fmt.labelFontSize, ...
                'FontWeight',  'bold', ...
                'VerticalAlignment',   char(valign), ...
                'HorizontalAlignment', char(halign), ...
                'Interpreter', 'none', ...
                'BackgroundColor', [1 1 1 0.65], ...
                'EdgeColor',   'none', ...
                'Margin',      2);
        end
        
        function exportPlot(obj, path, fig)
            if nargin < 3 || isempty(fig),     fig     = gcf; end
            wMM = obj.cellWidth();
            hMM = obj.fmt.rowHeightMM;
            wIn = wMM / 25.4;
            hIn = hMM / 25.4;
            obj.apply(fig);
            delete(findall(fig, 'Type','legend'));
            set(fig, 'Units','inches',      'Position',     [1 1 wIn hIn], ...
                'PaperUnits','inches', 'PaperSize',    [wIn hIn], ...
                'PaperPosition',[0 0 wIn hIn]);
            drawnow;
            path = PanelFormatter.addExt(char(path), '.png');
            PanelFormatter.ensureDir(path);
            print(fig, path, '-dpng', sprintf('-r%d', obj.fmt.DPI));
            close(fig);
        end
        
        function exportImage(obj, path, nStack, pxPerMm, hierarchy)
            % Resizes crop to fit cell width / nStack slot height, overwrites.
            % Always uses print() so DPI metadata is consistent with exportPlot.
            if nargin < 3 || isempty(nStack),     nStack    = 1;  end
            if nargin < 4,                        pxPerMm   = []; end
            if nargin < 5,                        hierarchy = []; end
            
            wMM_max  = obj.cellWidth();
            img      = imread(char(path));
            hPx_slot = round(obj.fmt.rowHeightMM / nStack / 25.4 * obj.fmt.DPI);
            wMM      = min(wMM_max, obj.fmt.rowHeightMM / nStack * (size(img,2)/size(img,1)));
            wPx      = round(wMM / 25.4 * obj.fmt.DPI);
            sc       = min(wPx/size(img,2), hPx_slot/size(img,1));
            img = imresize(img, sc);
            
            [rH, rW, ~] = size(img);
            wIn = rW / obj.fmt.DPI;
            hIn = rH / obj.fmt.DPI;
            fig = figure('Visible','off', 'Color','white', ...
                'PaperUnits','inches', 'PaperSize',[wIn hIn], ...
                'PaperPosition',[0 0 wIn hIn]);
            ax = axes(fig, 'Position',[0 0 1 1]);
            imshow(img, 'Parent', ax);
            
            if ~isempty(pxPerMm),   obj.drawScaleBar(ax, rW, rH, pxPerMm, sc, img); end
            if ~isempty(hierarchy), obj.label(ax, hierarchy); end
            
            path = PanelFormatter.addExt(char(path), '.png');
            print(fig, path, '-dpng', sprintf('-r%d', obj.fmt.DPI));
            close(fig);
        end
        
        function img = getCroppedImage(~, imgPath, rect)
            img = imcrop(imread(char(imgPath)), round(rect));
        end
        
        function crops = processImagesAndVideos(obj, defs, rects)
            if nargin < 3, rects = struct(); end
            fields = fieldnames(defs);
            crops  = struct();
            for i = 1:numel(fields)
                name = fields{i};
                dispi(i,1,numel(fields), "prcessing panel: ",name);
                d    = defs.(name);
                rect = obj.resolveNamedRect(d.rect, rects);
                saveAs = d.saveAs;
                if saveAs == "auto", saveAs = "panels/" + name + ".png"; end
                if isempty(rect)
                    disp("=== Interactive crop: " + name);
                    if d.type == "video"
                        [~, rect, d.frame] = obj.interactiveCropVidFrame(d.src, d.frame, saveAs);
                    else
                        [~, rect] = obj.interactiveCropImage(d.src, saveAs);
                    end
                    d.rect = rect;
                    defs.(name) = d;
                else
                    raw = obj.readSource(d);
                    if isstring(rect) && rect == "full", img = raw;
                    else, img = imcrop(raw, round(rect)); end
                    if saveAs ~= ""
                        PanelFormatter.ensureDir(char(saveAs));
                        imwrite(img, char(saveAs));
                    end
                end
                if saveAs ~= ""
                    obj.exportImage(saveAs, d.nStack, d.pxPerMm, d.hierarchy);
                    crops.(name) = saveAs;
                else
                    crops.(name) = img;
                end
            end
            obj.printCropDefs(defs);
        end
        
        function img = getCroppedVidFrame(~, vidPath, frameNum, rect)
            vr = VideoReader(char(vidPath));
            frameNum = max(1, min(frameNum, floor(vr.Duration * vr.FrameRate)));
            vr.CurrentTime = (frameNum-1) / vr.FrameRate;
            img = imcrop(readFrame(vr), round(rect));
        end
        
        function [cropImg, rect] = interactiveCropImage(~, imgPath, outFile)
            if nargin < 3 || isempty(outFile), outFile = "cropped_panel.png"; end
            assert(isfile(char(imgPath)), "File not found: %s", imgPath);
            I  = imread(char(imgPath));
            hf = figure('Name',"Crop: "+imgPath, ...
                'Units','normalized','Position',[0.05 0.1 0.9 0.8],'Color','k');
            ax = axes(hf,'Position',[0 0.08 1 0.92]);
            imshow(I,'Parent',ax);
            uicontrol(hf,'Style','text','BackgroundColor','k','ForegroundColor','w', ...
                'Units','normalized','Position',[0.01 0.01 0.78 0.06], ...
                'String','Adjust rectangle, then click Done.');
            uicontrol(hf,'Style','pushbutton','String','Done', ...
                'Units','normalized','Position',[0.8 0.01 0.19 0.06], ...
                'Callback',@(~,~) uiresume(hf));
            h = drawrectangle(ax);
            uiwait(hf);
            if ~isvalid(hf), error("Window closed before Done."); end
            rect    = round(h.Position);
            cropImg = imcrop(I, rect);
            PanelFormatter.saveImg(cropImg, outFile);
            disp("Saved -> " + outFile + "  rect=[" + num2str(rect) + "]");
            close(hf);
        end
        
        function [cropImg, rect, frameNum] = interactiveCropVidFrame(~, vidPath, frameNum, outFile)
            if nargin < 4 || isempty(outFile), outFile = "cropped_panel.png"; end
            vr = VideoReader(char(vidPath));
            totalFrames = floor(vr.Duration * vr.FrameRate);
            frameNum    = max(1, min(frameNum, totalFrames));
            curFrame    = frameNum;
            step1 = max(1, round(totalFrames/50));
            step2 = max(1, round(totalFrames/20));
            hf = figure('Name',"Browse & Crop: "+vidPath, ...
                'Units','normalized','Position',[0.05 0.1 0.9 0.8],'Color','k');
            ax = axes(hf,'Position',[0 0.11 1 0.89]);
            sld = uicontrol(hf,'Style','slider','Units','normalized', ...
                'Position',[0.12 0.055 0.44 0.04], ...
                'Min',1,'Max',totalFrames,'Value',frameNum, ...
                'SliderStep',[1/(totalFrames-1), 10/(totalFrames-1)]);
            lbl = uicontrol(hf,'Style','text','BackgroundColor','k','ForegroundColor','w', ...
                'Units','normalized','Position',[0.72 0.05 0.27 0.04], ...
                'String',sprintf('Frame %d / %d',curFrame,totalFrames));
            uicontrol(hf,'Style','pushbutton','String','<<','Units','normalized', ...
                'Position',[0.01 0.05 0.04 0.04],'Callback',@(~,~) stepFrame(-step2));
            uicontrol(hf,'Style','pushbutton','String','<','Units','normalized', ...
                'Position',[0.06 0.05 0.04 0.04],'Callback',@(~,~) stepFrame(-step1));
            uicontrol(hf,'Style','pushbutton','String','>','Units','normalized', ...
                'Position',[0.57 0.05 0.04 0.04],'Callback',@(~,~) stepFrame(+step1));
            uicontrol(hf,'Style','pushbutton','String','>>','Units','normalized', ...
                'Position',[0.62 0.05 0.04 0.04],'Callback',@(~,~) stepFrame(+step2));
            btnCrop = uicontrol(hf,'Style','pushbutton','String','Draw crop rectangle', ...
                'Units','normalized','Position',[0.01 0.01 0.25 0.04]);
            
            function img = readFrameN(n)
                vr2 = VideoReader(char(vidPath));
                vr2.CurrentTime = (n-1)/vr2.FrameRate;
                img = readFrame(vr2);
            end
            function showFrame(~,~)
                curFrame = round(get(sld,'Value'));
                imshow(readFrameN(curFrame),'Parent',ax);
                set(lbl,'String',sprintf('Frame %d / %d',curFrame,totalFrames));
                drawnow;
            end
            function stepFrame(d)
                set(sld,'Value',min(max(round(get(sld,'Value'))+d,1),totalFrames));
                showFrame();
            end
            
            set(sld,'Callback',@showFrame);
            showFrame();
            set(btnCrop,'Callback',@(~,~) uiresume(hf));
            uiwait(hf);
            if ~isvalid(hf), error("Window closed before cropping."); end
            imshow(readFrameN(curFrame),'Parent',ax); drawnow;
            h = drawrectangle(ax);
            set(btnCrop,'String','Done','Callback',@(~,~) uiresume(hf));
            uiwait(hf);
            if ~isvalid(hf), error("Window closed before Done."); end
            rect     = round(h.Position);
            cropImg  = imcrop(readFrameN(curFrame), rect);
            frameNum = curFrame;
            PanelFormatter.saveImg(cropImg, outFile);
            disp("Saved -> "+outFile+"  frame="+frameNum+"  rect=["+num2str(rect)+"]");
            close(hf);
        end
        
    end
    
    methods (Static)
        function s = letter(n)
            s = string(char('a' + n - 1));
        end
        
        function s = roman(n)
            tok = ["m","cm","d","cd","c","xc","l","xl","x","ix","v","iv","i"];
            val = [1000,900,500,400,100,90,50,40,10,9,5,4,1];
            s = "";
            for k = 1:numel(val)
                while n >= val(k), s = s + tok(k); n = n - val(k); end
            end
        end
    end
    
    methods (Access = private)
        
        function wMM = cellWidth(obj)
            wMM = obj.fmt.doubleColMM;
            if obj.target == "single", wMM = obj.fmt.singleColMM; end
        end
        
        function drawScaleBar(obj, ax, imgW, imgH, pxPerMm, resizeScale, img)
            barW = obj.scaleBarMM * pxPerMm * resizeScale;
            barH = max(4, round(imgH * 0.022));
            mg   = round(min(imgW, imgH) * 0.03);
            x1   = imgW - mg - barW;
            x2   = imgW - mg;
            yB   = imgH - mg;
            yT   = yB - barH;
            
            % Determine bar color from background brightness
            barColor = [1 1 1]; shadowColor = [0 0 0]; % defaults: white bar, black shadow
            if nargin >= 7 && ~isempty(img)
                r1c = max(1, round(yT)); r2c = min(imgH, round(yB));
                c1c = max(1, round(x1)); c2c = min(imgW, round(x2));
                if r2c >= r1c && c2c >= c1c
                    patch_region = double(img(r1c:r2c, c1c:c2c, :)) / 255;
                    lum = mean(0.299*patch_region(:,:,1) + 0.587*patch_region(:,:,2) + 0.114*patch_region(:,:,3), 'all');
                    if lum > 0.5  % bright background → use dark bar
                        barColor = [0 0 0]; shadowColor = [1 1 1];
                    end
                end
            end
            
            shadowOffset = 2;
            patch(ax, [x1 x2 x2 x1 x1] + shadowOffset, [yT yT yB yB yT] + shadowOffset, ...
                shadowColor, 'EdgeColor', 'none');
            patch(ax, [x1 x2 x2 x1 x1], [yT yT yB yB yT], ...
                barColor, 'EdgeColor', 'none');
        end
        function rect = resolveNamedRect(~, rect, rects)
            if (isstring(rect) || ischar(rect)) && string(rect) ~= "full"
                key = char(rect);
                if ~isfield(rects, key), error("Named rect not found: " + key); end
                rect = rects.(key);
            end
        end
        
        function raw = readSource(~, d)
            if d.type == "video"
                vr = VideoReader(char(d.src));
                vr.CurrentTime = (d.frame - 1) / vr.FrameRate;
                raw = readFrame(vr);
            else
                raw = imread(char(d.src));
            end
        end
        
        function printCropDefs(~, defs)
            disp("_____________________________________");
            fields = fieldnames(defs);
            for i = 1:numel(fields)
                n = fields{i};
                d = defs.(n);
                disp("DEFS." + n + " = entry(" + ...
                    PanelFormatter.fmtV(d.type)    + ", " + PanelFormatter.fmtV(string(d.src)) + ", " + ...
                    PanelFormatter.fmtV(d.frame)   + ", " + PanelFormatter.fmtV(d.rect)        + ", " + ...
                    PanelFormatter.fmtV(d.saveAs)  + ", " + PanelFormatter.fmtV(d.label)       + ", " + ...
                    PanelFormatter.fmtV(d.nStack)      + ", " + ...
                    PanelFormatter.fmtV(d.pxPerMm) + ", " + PanelFormatter.fmtV(d.hierarchy)   + ");");
            end
        end
    end
    
    methods (Static, Access = private)
        
        function c = labelCoords(pos)
            m = struct('northwest',[0.03 0.97],'northeast',[0.97 0.97], ...
                'southwest',[0.03 0.03],'southeast',[0.97 0.03]);
            c = m.(lower(char(pos)));
        end
        
        function path = addExt(path, ext)
            path = char(path);
            if isempty(regexp(path,['\' ext '$'],'once')), path = [path ext]; end
        end
        
        function ensureDir(path)
            d = fileparts(char(path));
            if ~isempty(d) && ~exist(d,'dir'), mkdir(d); end
        end
        
        function saveImg(img, outFile)
            d = fileparts(char(outFile));
            if ~isempty(d) && ~exist(d,'dir'), mkdir(d); end
            imwrite(img, char(outFile));
        end
        
        function s = fmtV(v)
            if isempty(v)
                s = "[]";
            elseif isstring(v) || ischar(v)
                s = """" + string(v) + """";
            elseif isscalar(v)
                for n = 2:8
                    if abs(v - 1/n) < 1e-10, s = "1/" + n; return; end
                end
                if v == round(v), s = string(int32(v)); else, s = string(v); end
            else
                s = "[" + strjoin(string(double(v(:)')), " ") + "]";
            end
        end
    end
end