function saveparfor(filename, param, paramName)
    S.(paramName) = param; % a trick to keep the right name
    save(filename, "-struct", "S");
end