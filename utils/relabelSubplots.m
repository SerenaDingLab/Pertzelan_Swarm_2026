function relabelSubplots(xLabels, yLabels)
    % Finds all axes in the current figure and updates labels in subplot order
    allAxes = findobj(gcf, 'Type', 'axes');
    
    % Sort axes by position: Top-to-Bottom, then Left-to-Right
    pos = vertcat(allAxes.Position);
    [~, idx] = sortrows(pos, [-2, 1]); 
    ax = allAxes(idx);

    % Apply labels using modern string array indexing
    for i = 1:min(length(ax), length(xLabels))
        ax(i).XLabel.String = xLabels(i);
        ax(i).YLabel.String = yLabels(i);
    end
end