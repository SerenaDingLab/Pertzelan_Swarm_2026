function [center, radius] = maxInscribedDisk(bw, minHoleArea)
%MAXINSCRIBEDDISK Compute the maximally-inscribed disk inside a binary region.
%
%   INPUTS:
%       bw           - logical 2D matrix
%       minHoleArea  - area threshold used previously with bwareaopen/fill
%
%   OUTPUTS:
%       center  - [row, col] of the disk center
%       radius  - radius of the largest inscribed disk (in pixels)
%       distMap - bwdist distance transform used

    arguments
        bw {mustBeNumericOrLogical}
        minHoleArea (1,1) double {mustBePositive}
    end

    % --- 1) Choose closing radius from minHoleArea ---
    %
    % Hole area A ~ π r^2  →  r ≈ sqrt(A / π)
    % Use that as morphological closing radius.
    closeRadius = ceil(sqrt(minHoleArea / pi)/2);

    se = strel("disk", closeRadius);

    % --- 2) Close the image (fills features of that scale) ---
    bwClosed = imclose(bw, se);

    % --- 3) Compute distance transform inside the closed region ---
    distMap = bwdist(~bwClosed);

    % --- 4) Largest inscribed disk ---
    [radius, linearIdx] = max(distMap(:));
    [row, col] = ind2sub(size(distMap), linearIdx);
    center = [row, col];
end
