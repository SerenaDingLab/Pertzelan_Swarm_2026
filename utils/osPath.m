function fixedPath = osPath(path, mode)
% if nargin > 1
%     obj = Path(path,mode);
% else
%     obj = Path(path);
% end
% fixedPath = obj.getPath();
if nargin < 2
    mode = 1; % Default to DATA mode (1)
end
path = string(path);

% Define base paths
baseDataPC  = "\\kn-ceph-gw.top.ab.mpg.de\mpiab\science\mprg_ding\data\";
baseDataMac = "/Volumes/mprg_ding/data/";
baseFinalPC = "\\kn-ceph-gw.top.ab.mpg.de\mpiab\science\mprg_ding\finalDatasets\";
baseFinalMac = "/Volumes/mprg_ding/finalDatasets/";

% Remove existing network prefixes if present
prefixes = [baseDataPC, baseDataMac, baseFinalPC, baseFinalMac];
for pfx = prefixes
    idx = startsWith(path, pfx);
    if any(idx)
        path(idx) = extractAfter(path(idx), strlength(pfx));
    end
end

% Prepend correct base path based on mode and OS
if mode == 1 % DATA
    if ispc, path = fullfile(baseDataPC, path); else, path = fullfile(baseDataMac, path); end
elseif mode == 2 % FINAL_DATASETS
    if ispc, path = fullfile(baseFinalPC, path); else, path = fullfile(baseFinalMac, path); end
end

% Standardize slashes for the current OS
if ispc
    fixedPath = strrep(path, "/", "\");
else
    fixedPath = strrep(path, "\", "/");
end
end