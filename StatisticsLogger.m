classdef StatisticsLogger < handle
    % StatisticsLogger - Centralized statistics logging for manuscript
    %
    % Usage:
    %   logger = StatisticsLogger();  % Creates/loads stats table
    %   logger.logTwoGroup('Fig3a_waveSpeed', 'waveSpeedManual', ...
    %       'exp N2', 16.45, 2.96, 10, 'exp DA609', 10.43, 3.93, 10, ...
    %       'Permutation', 0.0006, '[VERIFY]');
    %   logger.logCorrelation('Fig4a_popSize', 'largestDiscRadius', ...
    %       'nWorms', 0.9727, 1.23e-06, 11);
    %   logger.exportToCSV('statistics_table.csv');
    
    properties
        statsTable table
        filepath string = "manuscript_statistics.mat"
    end
    
    methods
        function obj = StatisticsLogger(filepath)
            % Constructor - loads existing table or creates new one
            if nargin > 0
                obj.filepath = filepath;
            end
            
            if isfile(obj.filepath)
                loaded = load(obj.filepath);
                obj.statsTable = loaded.statsTable;
                fprintf('Loaded existing statistics table: %d rows\n', height(obj.statsTable));
            else
                obj.statsTable = obj.createEmptyTable();
                fprintf('Created new statistics table\n');
            end
        end
        
        function logTwoGroup(obj, figRef, metric, ...
                group1Name, group1Mean, group1SD, group1N, ...
                group2Name, group2Mean, group2SD, group2N, ...
                testType, pValue, units, notes)
            % Log two-group comparison (e.g., N2 vs DA609)
            %
            % Example:
            %   logger.logTwoGroup('Fig3a_waveSpeed', 'waveSpeedManual', ...
            %       'exp N2', 16.45, 2.96, 10, 'exp DA609', 10.43, 3.93, 10, ...
            %       'Permutation', 0.0006, 'μm/s', '');
            
            if nargin < 14, units = ""; end
            if nargin < 15, notes = ""; end
            
            % Create row as struct, then convert to table
            newRow = struct();
            newRow.FigureRef = string(figRef);
            newRow.AnalysisType = "TwoGroup";
            newRow.Metric = string(metric);
            newRow.Group1Name = string(group1Name);
            newRow.Group1Mean = double(group1Mean);
            newRow.Group1SD = double(group1SD);
            newRow.Group1N = double(group1N);
            newRow.Group2Name = string(group2Name);
            newRow.Group2Mean = double(group2Mean);
            newRow.Group2SD = double(group2SD);
            newRow.Group2N = double(group2N);
            newRow.TestType = string(testType);
            newRow.TestStatistic = NaN;
            newRow.PValue = double(pValue);
            newRow.EffectSize = NaN;
            newRow.Units = string(units);
            newRow.Notes = string(notes);
            newRow.Timestamp = datetime('now');
            
            % Convert struct to table
            newRow = struct2table(newRow);
            
            obj.addOrUpdateRow(newRow);
            obj.save();
            
            fprintf('✓ Logged: %s | %s vs %s | p = %.4g\n', ...
                figRef, group1Name, group2Name, pValue);
        end
        
        function logCorrelation(obj, figRef, metric1, metric2, ...
                rho, pValue, n, units1, units2, notes)
            % Log correlation analysis (e.g., gradient effects)
            %
            % Example:
            %   logger.logCorrelation('Fig4a_popSize', 'largestDiscRadius', ...
            %       'nWorms', 0.9727, 1.23e-06, 11, 'pixels', 'worms');
            
            if nargin < 8, units1 = ""; end
            if nargin < 9, units2 = ""; end
            if nargin < 10, notes = ""; end
            
            % Create row as struct, then convert to table
            newRow = struct();
            newRow.FigureRef = string(figRef);
            newRow.AnalysisType = "Correlation";
            newRow.Metric = string(metric1) + " vs " + string(metric2);
            newRow.Group1Name = string(metric1);
            newRow.Group2Name = string(metric2);
            newRow.Group1Mean = NaN;
            newRow.Group1SD = NaN;
            newRow.Group1N = double(n);
            newRow.Group2Mean = NaN;
            newRow.Group2SD = NaN;
            newRow.Group2N = NaN;
            newRow.TestType = "Spearman";
            newRow.TestStatistic = double(rho);
            newRow.PValue = double(pValue);
            newRow.EffectSize = NaN;
            newRow.Units = string(units1) + " vs " + string(units2);
            newRow.Notes = string(notes);
            newRow.Timestamp = datetime('now');
            
            % Convert struct to table
            newRow = struct2table(newRow);
            
            obj.addOrUpdateRow(newRow);
            obj.save();
            
            fprintf('✓ Logged: %s | %s vs %s | ρ = %.4f, p = %.4g\n', ...
                figRef, metric1, metric2, rho, pValue);
        end
        
        function logDescriptive(obj, figRef, metric, description, ...
                value1, value2, units, notes, pValue)
            % Log descriptive statistics (e.g., angular distributions)
            %
            % Example:
            %   logger.logDescriptive('Fig2c_angular_elongated', ...
            %       'nematic_alignment', 'Before/After r-value', ...
            %       0.021, 0.512, 'mean resultant length', ...
            %       'Elongated agents, n=10234 interactions');
            
            if nargin < 7, units = ""; end
            if nargin < 8, notes = ""; end
            if nargin < 9, pValue = NaN; end           % add this
            
            % Create row as struct, then convert to table
            newRow = struct();
            newRow.FigureRef = string(figRef);
            newRow.AnalysisType = "Descriptive";
            newRow.Metric = string(metric);
            newRow.Group1Name = string(description);
            newRow.Group1Mean = double(value1);
            newRow.Group1SD = double(value2);
            newRow.Group1N = NaN;
            newRow.Group2Name = "";
            newRow.Group2Mean = NaN;
            newRow.Group2SD = NaN;
            newRow.Group2N = NaN;
            newRow.TestType = "N/A";
            newRow.TestStatistic = NaN;
            newRow.PValue = double(pValue);
            newRow.EffectSize = NaN;
            newRow.Units = string(units);
            newRow.Notes = string(notes);
            newRow.Timestamp = datetime('now');
            
            % Convert struct to table
            newRow = struct2table(newRow);
            
            obj.addOrUpdateRow(newRow);
            obj.save();
            
            fprintf('✓ Logged: %s | %s | %s\n', figRef, metric, description);
        end
        
        function logExceptionalTrends(obj, figRef, xMetric, yMetric, ...
                totalN, exceptionalN, group1Name, group2Name, units, notes)
            % Log exceptional trends analysis
            %
            % Example:
            %   logger.logExceptionalTrends('Fig3c_holeVsMIR', ...
            %       'largeHoleArea5', 'MIR', 10, 5, 'N2', 'DA609', ...
            %       'mm² vs pixels', 'N2 shows bimodal pattern');
            
            if nargin < 9, units = ""; end
            if nargin < 10, notes = ""; end
            
            % Create row as struct, then convert to table
            newRow = struct();
            newRow.FigureRef = string(figRef);
            newRow.AnalysisType = "ExceptionalTrends";
            newRow.Metric = string(xMetric) + " vs " + string(yMetric);
            newRow.Group1Name = string(group1Name) + " total";
            newRow.Group1Mean = NaN;
            newRow.Group1SD = NaN;
            newRow.Group1N = double(totalN);
            newRow.Group2Name = string(group1Name) + " exceptional";
            newRow.Group2Mean = NaN;
            newRow.Group2SD = NaN;
            newRow.Group2N = double(exceptionalN);
            newRow.TestType = "ExceptionalTrends";
            newRow.TestStatistic = double(exceptionalN) / double(totalN); % Fraction exceptional
            newRow.PValue = NaN;
            newRow.EffectSize = NaN;
            newRow.Units = string(units);
            newRow.Notes = string(notes) + sprintf(" | Baseline: %s", group2Name);
            newRow.Timestamp = datetime('now');
            
            % Convert struct to table
            newRow = struct2table(newRow);
            
            obj.addOrUpdateRow(newRow);
            obj.save();
            
            fprintf('✓ Logged: %s | %d/%d exceptional (%.1f%%)\n', ...
                figRef, exceptionalN, totalN, 100*exceptionalN/totalN);
        end
        
        function exportToCSV(obj, filepath)
            % Export statistics table to CSV for easy viewing
            if nargin < 2
                filepath = "manuscript_statistics.csv";
            end
            writetable(obj.statsTable, filepath);
            fprintf('✓ Exported to: %s\n', filepath);
        end
        
        function displaySummary(obj)
            % Display summary of logged statistics
            fprintf('\n=== STATISTICS SUMMARY ===\n');
            fprintf('Total entries: %d\n', height(obj.statsTable));
            fprintf('\nBy analysis type:\n');
            types = groupcounts(obj.statsTable, 'AnalysisType');
            disp(types);
            fprintf('\nBy figure:\n');
            figs = groupcounts(obj.statsTable, 'FigureRef');
            disp(figs);
            fprintf('=========================\n\n');
        end
        
        function T = getByFigure(obj, figRef)
            % Get all rows for a specific figure
            T = obj.statsTable(obj.statsTable.FigureRef == figRef, :);
        end
        
        function save(obj)
            % Save table to MAT file
            statsTable = obj.statsTable; %#ok<NASGU>
            save(obj.filepath, 'statsTable', '-v7.3');
        end
    end
    
    methods (Access = private)
        function T = createEmptyTable(obj)
            % Create empty table with proper structure
            T = table();
            T.FigureRef = string.empty(0,1);
            T.AnalysisType = string.empty(0,1);
            T.Metric = string.empty(0,1);
            T.Group1Name = string.empty(0,1);
            T.Group1Mean = double.empty(0,1);
            T.Group1SD = double.empty(0,1);
            T.Group1N = double.empty(0,1);
            T.Group2Name = string.empty(0,1);
            T.Group2Mean = double.empty(0,1);
            T.Group2SD = double.empty(0,1);
            T.Group2N = double.empty(0,1);
            T.TestType = string.empty(0,1);
            T.TestStatistic = double.empty(0,1);
            T.PValue = double.empty(0,1);
            T.EffectSize = double.empty(0,1);
            T.Units = string.empty(0,1);
            T.Notes = string.empty(0,1);
            T.Timestamp = NaT(0,1);
        end
        
        function addOrUpdateRow(obj, newRow)
            % Add new row or update existing row with same FigureRef + Metric
            matchIdx = find(obj.statsTable.FigureRef == newRow.FigureRef & ...
                obj.statsTable.Metric == newRow.Metric, 1);
            
            if isempty(matchIdx)
                % Append new row
                obj.statsTable = [obj.statsTable; newRow];
            else
                % Update existing row
                obj.statsTable(matchIdx, :) = newRow;
                fprintf('  (Updated existing entry)\n');
            end
        end
    end
end