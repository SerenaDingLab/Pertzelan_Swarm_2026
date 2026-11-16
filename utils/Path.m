classdef Path < handle
    properties(Constant)
        LOCAL = 0;
        DATA = 1;
        FINAL_DATASETS = 2;
        % baseDataPathPC = '\\kn-ceph-gw.top.ab.mpg.de\mpiab\science\mprg_ding\data\';
        % baseDataPathMac = '/Volumes/mprg_ding/data/';
        % baseFinalDatasetsPathPC = '\\kn-ceph-gw.top.ab.mpg.de\mpiab\science\mprg_ding\finalDatasets\';
        % baseFinalDatasetsPathMac = '/Volumes/mprg_ding/finalDatasets/';
    end
    % properties
    %     path;
    %     mode;
    % end
    % methods
    %     function obj = Path(p,mode)
    %         if nargin < 2
    %             mode = obj.DATA;
    %         end
    %         obj.mode = mode;
    %         % remove prefixes
    %         if startsWith(p, obj.baseDataPathPC)
    %             p = eraseBetween(p, 1, strlength(obj.baseDataPathPC));
    %         end
    %         if startsWith(p, obj.baseDataPathMac)
    %             p = eraseBetween(p, 1, strlength(obj.baseDataPathMac));
    %         end
    %         if startsWith(p, obj.baseFinalDatasetsPathPC)
    %             p = eraseBetween(p, 1, strlength(obj.baseFinalDatasetsPathPC));
    %         end
    %         if startsWith(p, obj.baseFinalDatasetsPathMac)
    %             p = eraseBetween(p, 1, strlength(obj.baseFinalDatasetsPathMac));
    %         end
    %         obj.path = p;
    %         % if nargin < 2
    %         %     obj.mode = obj.DATA;
    %         % end
    %         % % remove the network locations if they are there
    %         % if startsWith(p, obj.baseDataPathPC)
    %         %     if nargin >= 2 && mode ~=obj.DATA
    %         %         error(" path mode related to the 'data' folder but the path is "+p);
    %         %     end
    %         %     p = eraseBetween(p, 1, strlength(obj.baseDataPathPC));
    %         %     obj.mode = obj.DATA;% if not provided
    %         % end
    %         % if startsWith(p, obj.baseDataPathMac)
    %         %     if nargin >= 2 && mode ~=obj.DATA
    %         %         error(" path mode related to the 'data' folder butthe path is "+p);
    %         %     end
    %         %     p = eraseBetween(p, 1, strlength(obj.baseDataPathMac));
    %         %     obj.mode = obj.DATA;% if not provided
    %         % end
    %         % if startsWith(p, obj.baseFinalDatasetsPathPC)
    %         %     if nargin >= 2 && mode ~=obj.FINAL_DATASETS
    %         %         error(" path mode related to the 'finalDatasets' folder butthe path is "+p);
    %         %     end
    %         %     p = eraseBetween(p, 1, strlength(obj.baseFinalDatasetsPathPC));
    %         %     obj.mode = obj.FINAL_DATASETS;% if not provided
    %         % end
    %         % if startsWith(p, obj.baseFinalDatasetsPathMac)
    %         %     if nargin >= 2 && mode ~=obj.FINAL_DATASETS
    %         %         error(" path mode related to the 'finalDatasets' folder butthe path is "+p);
    %         %     end
    %         %     p = eraseBetween(p, 1, strlength(obj.baseFinalDatasetsPathMac));
    %         %     obj.mode = obj.FINAL_DATASETS;% if not provided
    %         % end
    %         % obj.path = p;
    %         % if nargin >= 2
    %         %     obj.mode = mode;
    %         % end
    %     end
    %     function fixedPath = getPath(obj)
    %         % Check if the path is from storage data
    %         if obj.mode == obj.DATA
    %             if ismac
    %                 obj.path = fullfile(obj.baseDataPathMac, obj.path);
    %             elseif ispc
    %                 obj.path = fullfile(obj.baseDataPathPC, obj.path);
    %             else
    %                 error('Unsupported operating system');
    %             end
    %         elseif obj.mode == obj.FINAL_DATASETS
    %             if ismac
    %                 obj.path = fullfile(obj.baseFinalDatasetsPathMac, obj.path);
    %             elseif ispc
    %                 obj.path = fullfile(obj.baseFinalDatasetsPathPC, obj.path);
    %             else
    %                 error('Unsupported operating system');
    %             end
    %         end
    % 
    %         % Adjust path format based on the operating system
    %         if ismac
    %             % For macOS, replace backslashes with forward slashes
    %             fixedPath = strrep(obj.path, '\', '/');
    %         elseif ispc
    %             % For Windows, ensure backslashes are used
    %             fixedPath = strrep(obj.path, '/', '\');
    %         else
    %             error('Unsupported operating system');
    %         end
    %     end
    % end
end