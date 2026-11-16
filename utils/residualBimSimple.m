function [bimMap, score] = residualBimSimple(img, mask, windowSize, method)
arguments
    img double
    mask logical
    windowSize (1,1) double {mustBePositive} = 5
    method (1,:) char {mustBeMember(method, {'mean','median'})} = 'mean'
end

% normalize
img = (img - min(img(:))) / (max(img(:)) - min(img(:)));
img = min(max(img,0),1);
w = windowSize;

% prediction map
switch method
    case 'mean'
        kern = ones(w); c = ceil(w/2); kern(c,c)=0; kern = kern/sum(kern(:));
        pred = imfilter(img, kern, "replicate", "same");
    case 'median'
        pred = medfilt2(img,[w w],"symmetric");
end

% simple bimodality metric: high near 0 or 1, low near 0.5
bimMap = 1 - 4*pred.*(1-pred);
bimMap = min(max(bimMap,0),1); % clamp 0-1

% aggregate
if any(mask(:))
    score = median(bimMap(mask),'omitnan');
else
    score = NaN;
end
end
