function hScatter = drawViolinGroup(ax, xPos, data, color)
% drawViolinGroup  Draw one violin + jittered scatter + mean marker on ax.
%
%   hScatter = drawViolinGroup(ax, xPos, data, color)
%
%   ax      – axes handle to draw on (must already exist; caller manages hold)
%   xPos    – scalar x-position for this group
%   data    – column vector (NaNs already removed by caller)
%   color   – 1×3 RGB
%
%   Returns the scatter handle so the caller can attach click callbacks.

    hScatter = [];
    if isempty(data)
        return;
    end

    % --- violin ----------------------------------------------------------
    xGrp = xPos * ones(size(data));
    v = violinplot(xGrp, data);

    % Colour the violin and kill its hit-test
    try
        ch = findall(v, '-property', 'FaceColor');
        for cc = 1:numel(ch)
            try ch(cc).FaceColor = color; catch, end
        end
        ch2 = findall(v, '-property', 'HitTest');
        for cc = 1:numel(ch2)
            try ch2(cc).HitTest = 'off'; catch, end
        end
    catch, end

    % --- jittered scatter ------------------------------------------------
    jitterAmp = 0.08;
    xJ = xPos + (rand(size(data)) - 0.5) * jitterAmp;
    hScatter = scatter(ax, xJ, data, 96, 'filled', ...
        'MarkerFaceColor', color, 'MarkerFaceAlpha', 0.7, ...
        'MarkerEdgeColor', 'k', 'LineWidth', 0.15, ...
        'HitTest', 'on', 'PickableParts', 'all');

    % hScatter = scatter(ax, xJ, data, 7, 'filled', ...
    %     'MarkerFaceColor', color, 'MarkerFaceAlpha', 0.7, ...
    %     'MarkerEdgeColor', 'k', 'LineWidth', 0.15, ...
    %     'HitTest', 'on', 'PickableParts', 'all');

    % --- mean line + hollow marker ---------------------------------------
    m = mean(data, 'omitnan');
    %plot(ax, [xPos-0.15, xPos+0.15], [m m], 'k-', 'LineWidth', 2);
    plot(ax, xPos, m, 'ko', 'MarkerFaceColor', 'w');
    plot(ax, xPos, m, 'ko', 'MarkerSize', 1 , 'MarkerFaceColor', 'w');
end
