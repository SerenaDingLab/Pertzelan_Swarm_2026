function drawSigBracket(ax, pos1, pos2, data1, data2, yOverride)
% drawSigBracket  Draw a significance bracket + label between two groups.
%
%   drawSigBracket(ax, pos1, pos2, data1, data2)
%
%   ax          – axes handle
%   pos1, pos2  – scalar x-positions of the two groups
%   data1, data2 – column vectors (NaNs already removed by caller)
%
% Does nothing if either dataset is empty.

if isempty(data1) || isempty(data2)
    return;
end

% --- p-value (means) -------------------------------------------------
pVal = permTest(data1, data2);
if isnan(pVal)
    return;
end

% --- significance label with direction arrow -------------------------
% Arrow points toward the group with the higher mean.
% Only shown when significant — when n.s. the direction is noise.
if pVal < 0.05
    % if mean(data1) >= mean(data2)
    %     sigLbl = [char(8592) ' ' stars(pVal)];   % ← ***
    % else
    %     sigLbl = [stars(pVal) ' ' char(8594)];   % *** →
    % end
    sigLbl = stars(pVal);   % ***
else
    sigLbl = 'n.s.';
end

% --- vertical placement ----------------------------------------------
allY  = [data1; data2];
yMax  = max(allY);
yMin  = min(allY);
rng   = max(yMax - yMin, eps(class(yMax)));
tickH = 0.03 * rng;

if nargin >= 6 && ~isempty(yOverride)
    yLine = yOverride;
else
    yLine = yMax + 0.10 * rng;
end

try
    yl = ylim(ax);
    if yLine + 0.05*rng > yl(2)
        ylim(ax, [yl(1), yLine + 0.15*rng]);
    end
catch, end

% --- draw ------------------------------------------------------------
plot(ax, [pos1 pos2],       [yLine yLine],           'k-', 'LineWidth', 1.2);
plot(ax, [pos1 pos1],       [yLine yLine-tickH],     'k-', 'LineWidth', 1.2);
plot(ax, [pos2 pos2],       [yLine yLine-tickH],     'k-', 'LineWidth', 1.2);
text(ax, (pos1+pos2)/2,     yLine + 0.02*rng, sigLbl, ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', ...
    'FontSize', 12, 'FontWeight', 'bold');
end

% -----------------------------------------------------------------
% LOCAL HELPER – p-value to stars string (no arrow, no direction)
% -----------------------------------------------------------------
function s = stars(p)
if     p < 0.001,  s = '***';
elseif p < 0.01,   s = '**';
else,              s = '*';       % only called when p < 0.05
end
end
