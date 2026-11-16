classdef StatisticsLogger < handle
    % StatisticsLogger - Centralized statistics logging for manuscript
    %
    % The table schema is defined once, in defaultRow(). Each log* method
    % sets only the fields it knows; everything else takes the default.
    %
    % Usage:
    %   logger = StatisticsLogger();
    %   logger.logTwoGroup("Fig4_waveSpeed", "waveSpeedManual", ...
    %       "exp N2", 16.45, 2.96, 14, "exp npr-1", 10.43, 3.93, 8, ...
    %       "Permutation", 0.007, "mm/h", "", "exp_wave");
    %   logger.applyBonferroni();
    %   logger.exportToCSV();
    
    properties
        statsTable table
        filepath string = "manuscript_statistics.mat"
    end
    
    methods
        function obj = StatisticsLogger(filepath)
            if nargin > 0
                obj.filepath = filepath;
            end
            
            if isfile(obj.filepath)
                loaded = load(obj.filepath);
                obj.statsTable = loaded.statsTable;
                disp("Loaded existing statistics table: " + height(obj.statsTable) + " rows");
            else
                obj.statsTable = StatisticsLogger.createEmptyTable();
                disp("Created new statistics table");
            end
        end
        
        function logTwoGroup(obj, figRef, metric, ...
                group1Name, group1Mean, group1SD, group1N, ...
                group2Name, group2Mean, group2SD, group2N, ...
                testType, pValue, units, notes, family, effectSize)
            % Two-group comparison (e.g. N2 vs npr-1).
            % family tags rows that are Holm-adjusted together; "" = not adjusted.
            if nargin < 14, units = ""; end
            if nargin < 15, notes = ""; end
            if nargin < 16, family = ""; end
            if nargin < 17, effectSize = NaN; end
            
            r.FigureRef = string(figRef);
            r.AnalysisType = "TwoGroup";
            r.Metric = string(metric);
            r.Group1Name = string(group1Name);
            r.Group1Mean = group1Mean;
            r.Group1SD = group1SD;
            r.Group1N = group1N;
            r.Group2Name = string(group2Name);
            r.Group2Mean = group2Mean;
            r.Group2SD = group2SD;
            r.Group2N = group2N;
            r.TestType = string(testType);
            r.PValue = pValue;
            r.AdjustmentFamily = string(family);
            r.EffectSize = effectSize;
            r.Units = string(units);
            r.Notes = string(notes);
            obj.addRow(r);
            
            disp("Logged: " + figRef + " | " + group1Name + " vs " + group2Name + " | p = " + pValue);
        end
        
        function logCorrelation(obj, figRef, metric1, metric2, ...
                rho, pValue, n, units1, units2, notes, family, testType)
            if nargin < 8, units1 = ""; end
            if nargin < 9, units2 = ""; end
            if nargin < 10, notes = ""; end
            if nargin < 11, family = ""; end
            if nargin < 12, testType = "Spearman"; end
            
            r.FigureRef = string(figRef);
            r.AnalysisType = "Correlation";
            r.Metric = string(metric1) + " vs " + string(metric2);
            r.Group1Name = string(metric1);
            r.Group1N = n;
            r.Group2Name = string(metric2);
            r.TestType = string(testType);
            r.TestStatistic = rho;
            r.PValue = pValue;
            r.AdjustmentFamily = string(family);
            r.Units = string(units1) + " vs " + string(units2);
            r.Notes = string(notes);
            obj.addRow(r);
            
            disp("Logged: " + figRef + " | " + metric1 + " vs " + metric2 + ...
                " | rho = " + rho + ", p = " + pValue);
        end
        
        function logDescriptive(obj, figRef, metric, description, ...
                value1, value2, units, notes, pValue)
            if nargin < 7, units = ""; end
            if nargin < 8, notes = ""; end
            if nargin < 9, pValue = NaN; end
            
            r.FigureRef = string(figRef);
            r.AnalysisType = "Descriptive";
            r.Metric = string(metric);
            r.Group1Name = string(description);
            r.Group1Mean = value1;
            r.Group1SD = value2;
            r.TestType = "N/A";
            r.PValue = pValue;
            r.Units = string(units);
            r.Notes = string(notes);
            obj.addRow(r);
            
            disp("Logged: " + figRef + " | " + metric + " | " + description);
        end
        
        function logExceptionalTrends(obj, figRef, xMetric, yMetric, ...
                totalN, exceptionalN, group1Name, group2Name, units, notes)
            if nargin < 9, units = ""; end
            if nargin < 10, notes = ""; end
            
            r.FigureRef = string(figRef);
            r.AnalysisType = "ExceptionalTrends";
            r.Metric = string(xMetric) + " vs " + string(yMetric);
            r.Group1Name = string(group1Name) + " total";
            r.Group1N = totalN;
            r.Group2Name = string(group1Name) + " exceptional";
            r.Group2N = exceptionalN;
            r.TestType = "ExceptionalTrends";
            r.TestStatistic = exceptionalN / totalN;
            r.Units = string(units);
            r.Notes = string(notes) + " | Baseline: " + string(group2Name);
            obj.addRow(r);
            
            disp("Logged: " + figRef + " | " + exceptionalN + "/" + totalN + " exceptional");
        end
        
          function applyBonferroni(obj)
            % Bonferroni-adjust p-values within each AdjustmentFamily. Idempotent.
            fams = unique(obj.statsTable.AdjustmentFamily);
            fams(fams == "") = [];
            for f = fams.'
                idx = obj.statsTable.AdjustmentFamily == f;
                p = obj.statsTable.PValue(idx);
                if any(isnan(p))
                    error("family " + f + " contains a NaN p-value");
                end
                obj.statsTable.PValueAdjusted(idx) = min(p * numel(p), 1);
            end
            obj.save();
            disp("Bonferroni applied to " + numel(fams) + " families");
          end

        function exportToCSV(obj, filepath)
            if nargin < 2
                filepath = "manuscript_statistics.csv";
            end
            writetable(obj.statsTable, filepath);
            disp("Exported to: " + filepath);
        end
        
        function displaySummary(obj)
            disp("=== STATISTICS SUMMARY ===");
            disp("Total entries: " + height(obj.statsTable));
            disp(groupcounts(obj.statsTable, "AnalysisType"));
            disp(groupcounts(obj.statsTable, "FigureRef"));
        end
        
        function T = getByFigure(obj, figRef)
            T = obj.statsTable(obj.statsTable.FigureRef == figRef, :);
        end
        
        function save(obj)
            statsTable = obj.statsTable; %#ok<NASGU>
            save(obj.filepath, "statsTable", "-v7.3");
        end
    end
    
    methods (Access = private)
        function addRow(obj, fields)
            % Merge the given fields onto the default row, then append or update.
            row = StatisticsLogger.defaultRow();
            for n = string(fieldnames(fields)).'
                row.(n) = fields.(n);
            end
            row.Timestamp = datetime("now");
            row = struct2table(row);
            
            matchIdx = find(obj.statsTable.FigureRef == row.FigureRef & ...
                obj.statsTable.Metric == row.Metric, 1);
            
            if isempty(matchIdx)
                obj.statsTable = [obj.statsTable; row];
            else
                obj.statsTable(matchIdx, :) = row;
                disp("  (Updated existing entry)");
            end
            obj.save();
        end
    end
    
    methods (Static)
        function row = defaultRow()
            % Single source of truth for the table schema.
            row.FigureRef = "";
            row.AnalysisType = "";
            row.Metric = "";
            row.Group1Name = "";
            row.Group1Mean = NaN;
            row.Group1SD = NaN;
            row.Group1N = NaN;
            row.Group2Name = "";
            row.Group2Mean = NaN;
            row.Group2SD = NaN;
            row.Group2N = NaN;
            row.TestType = "";
            row.TestStatistic = NaN;
            row.PValue = NaN;
            row.PValueAdjusted = NaN;
            row.AdjustmentFamily = "";
            row.EffectSize = NaN;
            row.Units = "";
            row.Notes = "";
            row.Timestamp = NaT;
        end
        
        function T = createEmptyTable()
            T = struct2table(StatisticsLogger.defaultRow());
            T = T([], :);
        end
        
      
        function g = hedgesG(a, b)
            a = a(isfinite(a)); b = b(isfinite(b));
            na = numel(a); nb = numel(b);
            sp = sqrt(((na-1)*var(a) + (nb-1)*var(b)) / (na + nb - 2));
            g = (mean(a) - mean(b)) / sp * (1 - 3/(4*(na + nb) - 9));
        end
    end
end