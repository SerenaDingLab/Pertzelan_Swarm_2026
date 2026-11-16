function dispi(i, divisor, total, message, filepath)
    persistent lastMin secOffset
    
    % Initialize on the very first iteration
    if i == 1 || isempty(lastMin)
        c = clock;
        secOffset = (c(5) * 60) + c(6) - toc;
        lastMin = c(5);
    end
    
    % Only check the system timer at divisor intervals
    if mod(i, divisor) == 0
        currentMin = mod(floor((toc + secOffset) / 60), 60);
        
        if currentMin ~= lastMin
            lastMin = currentMin;
            timeStr = string(datetime('now', 'Format', 'HH:mm'));
            message = timeStr + ", " + i + "/" + total + " " + message;
            
            if nargin > 4
                message = message + ", " + osPath(filepath, Path.LOCAL);
            end
            disp(message);
        end
    end
end