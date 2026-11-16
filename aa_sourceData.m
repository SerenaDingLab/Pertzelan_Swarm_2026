%% aa_sourceData.m — Source Data and the full table of statistics
% Source_Data.xlsx: one sheet per figure with graphs, built from the same data as the
% figures; every value it shares with the text is checked against the locked file.
% statsFile: the full table of statistics (the locked manuscript_statistics.csv as logged,
% with the place of each row in the paper) and its key. Logs nothing and never writes the
% statistics file. Run after aa_analysis.m in the same session to reuse its objects (never
% its Statistics cell), or on its own (slower).

file      = "Source_Data.xlsx";
statsFile = "Supplementary_Data_1.xlsx";   % statsFile = file puts the statistics into the Source Data workbook
stats  = readtable("manuscript_statistics.csv", TextType="string");
locked = lockedValues(stats);
if isfile(file), delete(file); end
if isfile(statsFile), delete(statsFile); end
dm = DataManager();

% place of each statistics row in the paper; later lines override earlier ones
ref = stats.FigureRef;
place = strings(height(stats), 1);
place(startsWith(ref, "FigElongation")) = "Fig. 3b";
place(startsWith(ref, "Fig4_")) = "Fig. 4c";
place(startsWith(ref, "Fig4_wave")) = "Fig. 4a";
% if the Mann–Whitney rows leave Supplementary Table 2: place(startsWith(ref, "Fig4_") & endsWith(ref, "_mw")) = "not reported in the paper";
place(startsWith(ref, "Fig5a_")) = "Fig. 5a";
place(startsWith(ref, "SuppFig_sensitivity")) = "Supplementary Fig. 5";
place(startsWith(ref, "SuppFig_sensitivity") & endsWith(ref, ["_largeHoleArea5", "_MIR"])) = "Fig. 5b, Supplementary Fig. 5";
place(startsWith(ref, "SuppFig_sensitivity_axis")) = "Fig. 5b";
place(startsWith(ref, "FigS_waveDefinition")) = "Supplementary Fig. 1";
place(startsWith(ref, "SuppFig_networkReemergence")) = "Supplementary Fig. 4";
place(startsWith(ref, "SuppFig_networkReemergence") & contains(stats.Metric, "onFood")) = "not reported in the paper";
place(startsWith(ref, "FigS2_duration")) = "Supplementary Fig. 7";
place(startsWith(ref, "FigS3_sensitivity")) = "Supplementary Fig. 8";
place(startsWith(ref, "FigS4_holeRanking")) = "Supplementary Fig. 9";
place(contains(ref, "effectiveMotility")) = "Supplementary Methods, Effective speed and bout durations";
if any(place == ""), warning("no place in the paper for: " + join(unique(ref(place == "")), ", ")); end

fam = stats.AdjustmentFamily;
fam(ismissing(fam)) = "";
for f = unique(fam(fam ~= ""))'
    i = fam == f;
    if any(abs(stats.PValueAdjusted(i) - min(stats.PValue(i) * nnz(i), 1)) > 1e-6)
        warning("PValueAdjusted is not Bonferroni in " + f);
    end
end

M = ["Wave speed (mm/h)", "Wave bulkiness (mm)", "Large hole area (mm²)", "TCI bulkiness (mm)"];

if ~exist("scExp", "var"), scExp = StrainComparison("exp"); end
if ~exist("scSim", "var"), scSim = StrainComparison("sim"); end
if ~exist("saeElongated", "var"), saeElongated = SimAnalyzerElongation(false, false); saeElongated.analyzeVDs(); end
if ~exist("saeRound", "var"), saeRound = SimAnalyzerElongation(true, false); saeRound.analyzeVDs(); end
if ~exist("nr", "var"), nr = NetworkReemergence(); end

%% Fig. 3b: approach and departure angles
[binsE, rE, nE] = angleBins(saeElongated);
[binsR, rR, nR] = angleBins(saeRound);
checkLocked(locked, [rE rR], "Fig. 3b, mean resultant length");
note = ["Fig. 3b. Approach (before) and departure (after) angles of pairwise interactions between simulated agents."
    "Binned values are fractions of interactions per bin, as plotted; for elongated agents the counts are corrected for geometric sampling bias (Supplementary Methods, Nematic alignment analysis). Angles per interaction are uncorrected."];
writeSheet(file, "Fig. 3", note, [blk("b, elongated agents (n = " + nE + " interactions)", binsE), ...
    blk("b, round agents (n = " + nR + " interactions)", binsR), ...
    blk("b, angles per interaction", [angleTable(saeElongated, "elongated"); angleTable(saeRound, "round")])]);

%% Front kinematics (Fig. 4b(ii), Supplementary Fig. 1), collected as in validateWaveDefinition
P1 = table(); K1 = table(); S1 = table();
for sc = [scExp, scSim]
    ds = "simulation";
    if sc.mode == "exp", ds = "experiment"; end
    for sd = [sc.sdN2, sc.sdDA609]
        [t, fk] = sc.collectFronts(sd, WaveProperties.FRONT_INTERVAL);
        [~, shown] = min(abs(t.speed - median(t.speed, "omitnan")));   % representative replicate, as in validateWaveDefinition
        rep = replicateIds(sd);
        n = height(t);
        P1 = [P1; table(repmat(ds, n, 1), repmat(sd.label, n, 1), rep, t.speed, t.r2, t.widthMean, t.widthCV, ...
            t.widthDrift, t.widthChange, t.traverse, t.resolved, (1:n)' == shown, VariableNames=["Dataset", "Strain", ...
            "Replicate", "Front speed (mm/h)", "R² of the linear fit", "Mean front width (mm)", "CV of front width", ...
            "Spearman's ρ of front width against time", "Fitted change in front width across the traverse (%)", ...
            "Traverse ratio (distance advanced / mean front width)", "Fraction of frames with both edges detected", ...
            "Shown in panel a"])];
        for k = 1:n
            K1 = [K1; frontFrames(fk(k), ds, sd.label, rep(k), k == shown)];
        end
        S1 = [S1; frontSummary(t, extractBefore(ds, 4) + ". " + sd.label, shown)];
        if ds == "experiment" && sd.label == "npr-1", kymo = fk(shown); end
    end
end
checkLocked(locked, S1{:, ["Value 1", "Value 2"]}, "Supplementary Fig. 1, summary");   % S1, S4, S8: the logged summaries, recomputed as checks only

%% Fig. 4a,c: metrics per replicate; b(ii): kymograph
R = [replicateTable(scExp, "experiment"); replicateTable(scSim, "simulation")];
checkLocked(locked, groupStats(R, M), "Fig. 4, group mean or s.d.");
F4 = R(:, ["Dataset", "Strain", "Replicate", M]);
for m = M
    v = F4.(m);
    for ds = ["experiment", "simulation"]
        i = F4.Dataset == ds;
        v(i) = (v(i) - min(v(i))) / (max(v(i)) - min(v(i)));
    end
    F4.(extractBefore(m, " (") + ", normalized as plotted") = v;
end
note = ["Fig. 4a,c. Wave metrics (a) and coverage geometry metrics (c), one row per replicate. Normalized values are as plotted: min–max normalized over both strains, separately for experiments and for simulations."
    "Wave speed uses annotated start and end positions in the experiments and automatically detected ones in the simulations (Methods)."
    "Fig. 4b(ii). Leading and trailing edges of the front in the npr-1 experiment shown, with the linear fit of the leading edge."];
writeSheet(file, "Fig. 4", note, [blk("a, c", F4), blk("b(ii)", frontEdges(kymo))]);

%% Fig. 5a: scatter per replicate
A5 = [scatterTable(R, "experiment"); scatterTable(R, "simulation")];
chk = [];
for ds = ["experiment", "simulation"]
    T = A5(A5.Dataset == ds, :);
    ok = all(isfinite(T{:, 4:5}), 2);
    iN2 = ok & T.Strain == "N2";
    iNp = ok & T.Strain == "npr-1";
    chk = [chk, std(T{iN2, 4}) / std(T{iNp, 4}), std(T{iN2, 5}) / std(T{iNp, 5}), ...
        corr(T{iN2, 4}, T{iN2, 5}, Type="Spearman"), corr(T{iNp, 4}, T{iNp, 5}, Type="Spearman")];
end
checkLocked(locked, chk, "Fig. 5a, s.d. ratio or Spearman's ρ");

%% Sensitivity analysis (Fig. 5b, Supplementary Fig. 5), read as in SensitivityAnalysis.analyze
sa = SensitivityAnalysis(dm.ROOT_SENSITIVITY);
conds  = ["default", reshape([sa.Names + "_minus20"; sa.Names + "_plus20"], 1, [])];
labels = ["default", reshape([sa.Labels + " −20%"; sa.Labels + " +20%"], 1, [])];
SP = table();
for i = 1:numel(conds)
    sdi = StrainDataset(dm.ROOT_SENSITIVITY + "/" + conds(i), "sim");
    d = sdi.dataTableExp;
    SP = [SP; table(repmat(labels(i), height(d), 1), (1:height(d))', d.waveSpeedTotal, d.waveMeanMIRs, ...
        d.largeHoleArea5, d.MIR, VariableNames=["Condition", "Replicate", M])];
end
D = SP{SP.Condition == "default", M};
SS = table();
for j = 1:numel(M)
    d0 = D(isfinite(D(:, j)), j);
    for i = 2:numel(labels)
        v = SP{SP.Condition == labels(i), M(j)};
        v = v(isfinite(v));
        z = (mean(v) - mean(d0)) / sqrt(var(v) / numel(v) + var(d0) / numel(d0));
        SS = [SS; table(extractBefore(M(j), " ("), labels(i), numel(v), 100 * (mean(v) - mean(d0)) / mean(d0), ...
            100 * std(v) / mean(d0), z, abs(z) > 2, VariableNames=["Metric", "Perturbation", "n", ...
            "Mean deviation from default (%)", "s.d. (% of default mean)", "z", "Filled marker (|z| > 2)"])];
    end
end
D0 = table(extractBefore(M, " (")', ["mm/h"; "mm"; "mm²"; "mm"], mean(D, "omitnan")', std(D, "omitnan")', ...
    sum(isfinite(D))', 100 * (std(D, "omitnan") ./ mean(D, "omitnan"))', VariableNames=["Metric", "Unit", ...
    "Default mean", "Default s.d.", "n", "Default s.d. (% of mean; gray shading)"]);
checkLocked(locked, [SS{:, 4}; SS{:, 5}; D0{:, 3}; D0{:, 4}], "Supplementary Fig. 5, deviation, s.d. or default");

H = SS(SS.Metric == "Large hole area", :);
B = SS(SS.Metric == "TCI bulkiness", :);
F5 = table(H.Perturbation, H{:, 4}, B{:, 4}, H.z, B.z, H{:, 7} & B{:, 7}, VariableNames=["Perturbation", ...
    "Large hole area, deviation from default (%)", "TCI bulkiness, deviation from default (%)", ...
    "z, large hole area", "z, TCI bulkiness", "Filled marker (|z| > 2 in both)"]);
X = F5{:, 2:3};
X = X(all(isfinite(X), 2), :);
[V, E] = eig(X' * X);
[~, iMax] = max(diag(E));
ax5 = table(V(2, iMax) / V(1, iMax), E(iMax, iMax) / trace(E), VariableNames=[ ...
    "Slope (TCI bulkiness against large hole area)", "Fraction of the total sum of squares"]);
checkLocked(locked, ax5{1, :}, "Fig. 5b, principal axis");

note = ["Fig. 5a. Large hole area and TCI bulkiness per replicate, (i) experiments and (ii) simulations. Plotted coordinates are deviations from the npr-1 mean in units of the npr-1 s.d. of the same panel."
    "Fig. 5b. Mean deviation of the two coverage geometry metrics from the default parameterization for each ±20% perturbation, and the principal axis through the origin; values per replicate are in the Supplementary Fig. 5 sheet."];
writeSheet(file, "Fig. 5", note, [blk("a(i), a(ii)", A5), blk("b", F5), blk("b, principal axis", ax5)]);

%% Supplementary Fig. 1
note = ["Supplementary Fig. 1. Front kinematics measured from the raw image series."
    "Per replicate: the quantities of b(iv), b(v), c(iv) and c(v), and the others summarized in the full table of statistics."
    "Per frame: leading and trailing edges and the linear fit of the leading edge (a, replicates marked as shown); front displacement (b(i), b(ii), c(i), c(ii)); normalized time and front width relative to the replicate mean (b(iii), c(iii))."];
writeSheet(file, "Supplementary Fig. 1", note, [blk("Per replicate", P1), blk("Per frame", K1)]);

%% Supplementary Fig. 4: with and without a network phase (PD = 12 shown; PD = 6 in the statistics)
N4 = table();
for c = ["standard", "front"]
    cond = "with network phase";
    if c == "front", cond = "without network phase"; end
    m = nr.res.(c).DA609;   % NetworkReemergence key of PD = 12
    n = numel(m.holeFull);
    N4 = [N4; table(repmat(cond, n, 1), (1:n)', m.holeFull(:), m.holeCrop(:), m.mirFull(:), m.mirCrop(:), ...
        VariableNames=["Condition", "Replicate", "Large hole area, whole patch (mm²)", ...
        "Large hole area, seeded strip excluded (mm²)", "TCI bulkiness, whole patch (mm)", ...
        "TCI bulkiness, seeded strip excluded (mm)"])];
end
S4 = table();
folders = ["DA609", "N2"];  pds = [12 6];   % NetworkReemergence keys
for i = 1:2
    g = "PD = " + pds(i);
    for reg = ["Full", "Crop"]
        where = "whole patch";
        if reg == "Crop", where = "seeded strip excluded"; end
        for met = ["hole", "mir"]
            name = "Large hole area";  unit = "mm²";
            if met == "mir", name = "TCI bulkiness"; unit = "mm"; end
            w = nr.res.standard.(folders(i)).(met + reg);
            o = nr.res.front.(folders(i)).(met + reg);
            S4 = [S4
                summaryRow(g, name + ", with network phase, " + where, "mean, s.d.", mean(w), std(w), unit)
                summaryRow(g, name + ", without network phase, " + where, "mean, s.d.", mean(o), std(o), unit)
                summaryRow(g, name + ", without / with network phase, " + where, "ratio of means", mean(o) / mean(w), NaN, "-")];
        end
    end
end
checkLocked(locked, S4{:, ["Value 1", "Value 2"]}, "Supplementary Fig. 4, summary");
writeSheet(file, "Supplementary Fig. 4", "Supplementary Fig. 4a. Large hole area and TCI bulkiness at PD = 12 " + ...
    "with and without a network phase, over the whole patch and with the seeded strip excluded, one row per replicate.", blk("a", N4));

%% Supplementary Fig. 5
note = ["Supplementary Fig. 5a. Response of each metric to ±20% perturbations of each parameter, one at a time, with all others at their defaults (PD = 12)."
    "Deviation and s.d. are percentages of the default mean; z is the shift divided by its standard error; filled markers, |z| > 2. Wave speed uses automatically detected start and end positions."];
writeSheet(file, "Supplementary Fig. 5", note, [blk("a, per perturbation", SS), ...
    blk("a, default parameterization", D0), blk("Per replicate", SP)]);

%% Supplementary Fig. 7: metrics against wave phase duration (experiments)
D7 = R(R.Dataset == "experiment", ["Strain", "Replicate", "Wave phase duration (min)", M]);
chk = [];
for s = ["N2", "npr-1"]
    i = D7.Strain == s;
    dur = D7{i, "Wave phase duration (min)"};
    chk = [chk, mean(dur, "omitnan"), std(dur, "omitnan")];
    for m = M
        chk(end + 1) = corr(dur, D7{i, m}, Type="Spearman", Rows="complete");
    end
end
checkLocked(locked, chk, "Supplementary Fig. 7, Spearman's ρ or duration");
writeSheet(file, "Supplementary Fig. 7", ...
    "Supplementary Fig. 7. Wave phase duration and the four metrics, one row per experimental replicate.", blk("a–d", D7));

%% Supplementary Fig. 8: TCI pipeline sensitivity
T8 = table(); S8 = table();
for sweep = ["res", "time"]
    d = TCISensitivity.loadData(sweep);
    panels = "a–b";
    if sweep == "time", panels = "c–d"; end
    for iC = 1:numel(d.caseNames)
        x = d.xData{iC}(:);
        T8 = [T8; table(repmat(panels, numel(x), 1), repmat(string(d.xLabel), numel(x), 1), ...
            repmat(string(d.caseLabels(iC)), numel(x), 1), x, d.yData{1, iC}(:), d.yData{2, iC}(:), x == d.defaultX, ...
            VariableNames=["Panels", "Swept setting", "Experiment", "Value of the setting", "Large hole area (mm²)", ...
            "TCI bulkiness (mm)", "Default"])];
    end
    S8 = [S8; tciSummary(d)];
end
checkLocked(locked, S8{:, ["Value 1", "Value 2"]}, "Supplementary Fig. 8, summary");
writeSheet(file, "Supplementary Fig. 8", "Supplementary Fig. 8a–d. Coverage geometry metrics of three " + ...
    "representative experiments at each TCI pipeline setting: subsamples per 10-minute buffer with the buffer duration " + ...
    "fixed (a–b), and buffer duration with six subsamples fixed (c–d).", blk("a–d", T8));

%% Supplementary Fig. 9: hole-rank stability (experiments), as in plotMergedHoleRanking
[~, cols, aN2] = scExp.sdN2.generateHoleRankingMatrix();
[~, ~, aNp]    = scExp.sdDA609.generateHoleRankingMatrix();
A = [aN2; aNp];
k = str2double(regexp(string(cols), "\d+$", "match", "once"));
Rk = nan(size(A));
for j = 1:size(A, 2)
    for i = 1:size(A, 1)
        if ~isnan(A(i, j)), Rk(i, j) = 1 + sum(A(:, j) > A(i, j)); end   % 1 = largest area
    end
end
j5 = find(k == 5, 1);
[~, order] = sort(Rk(:, j5));   % NaN last
rho9 = nan(size(k));  n9 = zeros(size(k));
for j = 1:numel(k)
    ok = ~isnan(A(:, j5)) & ~isnan(A(:, j));
    n9(j) = nnz(ok);
    rho9(j) = corr(A(ok, j5), A(ok, j), Type="Spearman");
end
checkLocked(locked, rho9(k ~= 5), "Supplementary Fig. 9, Spearman's ρ");
strain = [repmat("N2", size(aN2, 1), 1); repmat("npr-1", size(aNp, 1), 1)];
rep = [replicateIds(scExp.sdN2); replicateIds(scExp.sdDA609)];
T9 = table(strain(order), rep(order), VariableNames=["Strain", "Replicate"]);
for j = 1:numel(k)
    T9.("Rank at k = " + k(j)) = Rk(order, j);
end
C9 = table(k(:), rho9(:), n9(:), VariableNames=["k", "Spearman's ρ with the k = 5 ordering", "n"]);
note = ["Supplementary Fig. 9a. Rank of each experiment's k-th largest hole among all experiments (1 = largest area), ordered by the k = 5 column."
    "Supplementary Fig. 9b. Spearman's ρ between the k = 5 ordering and each k."];
writeSheet(file, "Supplementary Fig. 9", note, [blk("a", T9), blk("b", C9)]);

%% Full table of statistics (the locked file as logged) and its key
writetable(addvars(stats, place, Before=1, NewVariableNames="Location in the paper"), statsFile, Sheet="Statistics");
writetable(statsKey(sa), statsFile, Sheet="Statistics key");
disp(groupcounts(table(place, VariableNames="Location in the paper"), "Location in the paper"));
disp(sheetnames(file));
if statsFile ~= file, disp(sheetnames(statsFile)); end

%% ── local functions ─────────────────────────────────────────────────────────

function v = lockedValues(S)
v = double([S.Group1Mean; S.Group1SD; S.Group2Mean; S.Group2SD; S.TestStatistic; S.EffectSize]);
v = v(isfinite(v));
end

function key = statsKey(sa)
% the Statistics key sheet: the columns of the Statistics sheet, then the names the code uses
K = ["Location in the paper", "Figure or section that reports the row; ""not reported in the paper"" marks checks the paper does not use"
    "FigureRef", "Key of the analysis in the code; keys set before the final figure numbering (FigS2, FigS3, FigS4, FigElongation) do not give the figure number"
    "AnalysisType", "TwoGroup, Correlation, Descriptive or CircularStats"
    "Metric", "Quantity, as named in the code (see below)"
    "Group1Name, Group2Name", "Groups compared; in Descriptive rows, Group1Name names the two values in Group1Mean and Group1SD (for example ""median, IQR"")"
    "Group1Mean, Group1SD, Group1N, Group2Mean, Group2SD, Group2N", "Mean, s.d. and n of each group, or the two values named in Group1Name"
    "TestType", "Statistical test"
    "TestStatistic", "Spearman's ρ in Correlation rows; in the Rayleigh rows (Fig. 3b), the mean resultant length r after interaction, with r before interaction in Group1SD"
    "PValue", "Two-sided P value, unadjusted"
    "PValueAdjusted", "Bonferroni-adjusted P value of the eight primary comparisons, within the pair named in AdjustmentFamily"
    "AdjustmentFamily", "Pair adjusted together: wave or coverage geometry metrics, in experiments (exp) or simulations (sim)"
    "EffectSize", "Hedges' g"
    "Units, Notes, Timestamp", "Units; notes logged with the row; time the row was logged in the single seeded run"
    "exp, sim", "Experiments, simulations"
    "N2, DA609", "Strains; DA609 is the npr-1 strain. In the simulation-only rows of Supplementary Fig. 4 they stand for PD = 6 and PD = 12"
    "waveSpeedManual", "Wave speed from annotated start and end positions (experiments)"
    "waveSpeedTotal", "Wave speed from automatically detected start and end positions (simulations)"
    "waveMeanMIRs", "Wave bulkiness"
    "largeHoleArea5, hole", "Large hole area"
    "MIR, largestDiscRadius", "TCI bulkiness"
    "nematic_r", "Mean resultant length r of the doubled approach and departure angles (Fig. 3b)"
    "SD_ratio", "Ratio of the N2 to the npr-1 s.d. (Fig. 5a)"
    "PC1", "Principal axis of the coverage geometry responses: slope and fraction of the total sum of squares (Fig. 5b)"
    "frontSpeed, frontSpeedR2, frontWidth, frontWidthCV, frontWidthDrift, frontWidthChange, frontTraverse, frontResolved", "Front speed, R² of its linear fit, front width, its coefficient of variation within a replicate, Spearman's ρ of width against time, fitted change in width across the traverse, traverse ratio, fraction of frames with both edges detected (Supplementary Fig. 1)"
    "frontWidthCVMask", "The same coefficient of variation from the wave masks, a cross-check not reported in the paper"
    "standard, front, onFood", "With network phase; without network phase; agents spread over the whole patch, not reported in the paper"
    "full, crop", "Whole patch; seeded strip excluded"
    "holeRatio, MIRRatio", "Ratio of the condition means of large hole area and of TCI bulkiness, without over with network phase"
    "minus20, plus20", "Parameter at −20% and +20% of its default"
    "res, time", "TCI pipeline sweeps of subsamples per 10-minute buffer and of buffer duration (Supplementary Fig. 8)"
    "N2MIR, N2Hole", "The N2 experiments with high TCI bulkiness and with high large hole area (Supplementary Fig. 8)"
    "atMinX, atMaxX", "Value at the lowest and at the highest setting of a sweep"
    "k1 to k15", "Hole rank k (Supplementary Fig. 9)"
    "waveDuration", "Wave phase duration (Supplementary Fig. 7)"
    "mw", "Mann–Whitney test"];
K = [K; sa.Names(:), "Sensitivity analysis parameter: " + sa.Labels(:)];
key = array2table(K, VariableNames=["Name", "Meaning"]);
end

function checkLocked(v, x, what)
% each value must be one the locked run logged; the tolerance covers its 7-digit columns
x = x(isfinite(x));
nMiss = 0;
for xi = x(:)'
    if ~any(abs(v - xi) <= 1e-5 * max(1, abs(xi)))
        nMiss = nMiss + 1;
        warning(what + ": " + xi + " is not in the locked statistics file");
    end
end
disp(what + ": " + (numel(x) - nMiss) + " of " + numel(x) + " values found in the locked statistics file");
end

function b = blk(title, T)
b.title = string(title);
b.T = T;
end

function writeSheet(file, sheet, note, blocks)
writematrix(note(:), file, Sheet=sheet, Range="A1");
r = numel(note) + 2;
for b = blocks
    writematrix(b.title, file, Sheet=sheet, Range="A" + r);
    writetable(b.T, file, Sheet=sheet, Range="A" + (r + 1));
    r = r + height(b.T) + 4;
end
end

function id = replicateIds(sd)
[~, id] = fileparts(string(sd.pathsExps(:)));
end

function T = replicateTable(sc, dataset)
T = table();
for sd = [sc.sdN2, sc.sdDA609]
    d = sd.dataTableExp;
    speed = d.waveSpeedManual;
    if all(isnan(speed)), speed = d.waveSpeedTotal; end   % simulations, as in plotAllMetrics
    n = height(d);
    T = [T; table(repmat(dataset, n, 1), repmat(sd.label, n, 1), replicateIds(sd), speed, d.waveMeanMIRs, ...
        d.largeHoleArea5, d.MIR, d.waveDurationFrames / 6, VariableNames=["Dataset", "Strain", "Replicate", ...
        "Wave speed (mm/h)", "Wave bulkiness (mm)", "Large hole area (mm²)", "TCI bulkiness (mm)", ...
        "Wave phase duration (min)"])];
end
end

function v = groupStats(R, M)
v = [];
for ds = unique(R.Dataset)'
    for s = unique(R.Strain)'
        for m = M
            x = R{R.Dataset == ds & R.Strain == s, m};
            v = [v, mean(x, "omitnan"), std(x, "omitnan")];
        end
    end
end
end

function T = scatterTable(R, dataset)
T = R(R.Dataset == dataset, ["Dataset", "Strain", "Replicate", "Large hole area (mm²)", "TCI bulkiness (mm)"]);
x = T{:, 4};  y = T{:, 5};
ref = T.Strain == "npr-1" & isfinite(x) & isfinite(y);
T.("Large hole area, npr-1 s.d. from the npr-1 mean (as plotted)") = (x - mean(x(ref))) / std(x(ref));
T.("TCI bulkiness, npr-1 s.d. from the npr-1 mean (as plotted)") = (y - mean(y(ref))) / std(y(ref));
end

function [T, r, n] = angleBins(sae)
% the plotted rates and r of SimAnalyzerElongation.plotAngleDistributions
pre = mod(sae.anglesPreds(:), 2*pi);  pre = pre(isfinite(pre));
suc = mod(sae.anglesSucs(:), 2*pi);   suc = suc(isfinite(suc));
e = linspace(0, 2*pi, 19);
c = e(1:end-1) + diff(e) / 2;
nPre = histcounts(pre, e);
nSuc = histcounts(suc, e);
if ~sae.isRound   % cross-section correction for elongated agents (sides 1 and 20)
    cs = abs(cos(c)) + 20 * abs(sin(c));
    nPre = nPre ./ (cs / mean(cs));
    nSuc = nSuc ./ (cs / mean(cs));
end
r = [resultant(nPre(1:9), 2 * c(1:9)), resultant(nSuc(1:9), 2 * c(1:9))];
n = nnz(suc <= pi);
T = table(rad2deg(e(1:end-1))', rad2deg(e(2:end))', (nPre / sum(nPre))', (nSuc / sum(nSuc))', ...
    VariableNames=["Bin start (deg)", "Bin end (deg)", "Fraction before interaction", "Fraction after interaction"]);
end

function r = resultant(w, a)
w = w(:) / sum(w);
r = abs(sum(w .* exp(1i * a(:))));
end

function T = angleTable(sae, agents)
n = numel(sae.anglesPreds);
T = table(repmat(agents, n, 1), (1:n)', rad2deg(sae.anglesPreds(:)), rad2deg(sae.anglesSucs(:)), ...
    VariableNames=["Agents", "Interaction", "Angle before (deg)", "Angle after (deg)"]);
end

function T = frontFrames(f, ds, strain, rep, shown)
% one replicate per sampled frame, with the plotted transforms of StrainComparison.plotTrials
lead = f.frontMM(:);
i0 = find(isfinite(lead), 1);
if isempty(i0), T = table(); return; end   % no front detected, nothing plotted
x = f.tH(:);  w = f.widthMM(:);  m = numel(x);
T = table(repmat(ds, m, 1), repmat(strain, m, 1), repmat(rep, m, 1), repmat(shown, m, 1), x, lead, f.trailMM(:), w, ...
    lead - lead(i0), polyval(f.fit, x), (x - x(1)) / range(x), w / mean(w, "omitnan"), VariableNames=["Dataset", ...
    "Strain", "Replicate", "Shown in panel a", "Time (h)", "Leading edge (mm)", "Trailing edge (mm)", "Front width (mm)", ...
    "Front displacement (mm)", "Linear fit of the leading edge (mm)", "Normalized time", "Front width / replicate mean"]);
end

function T = frontEdges(f)
x = f.tH(:);
T = table(x, f.frontMM(:), f.trailMM(:), polyval(f.fit, x), VariableNames=["Time (h)", "Leading edge (mm)", ...
    "Trailing edge (mm)", "Linear fit of the leading edge (mm)"]);
end

function S = frontSummary(t, g, shown)
% the values logged by StrainComparison.logFronts
S = [summaryRow(g, "Front speed", "mean, s.d.", mean(t.speed, "omitnan"), std(t.speed, "omitnan"), "mm/h")
    summaryRow(g, "R² of the linear fit of leading-edge position against time", "median, IQR", median(t.r2, "omitnan"), iqr(t.r2), "-")
    summaryRow(g, "Front width", "mean, s.d.", mean(t.widthMean, "omitnan"), std(t.widthMean, "omitnan"), "mm")
    summaryRow(g, "Coefficient of variation of front width within a replicate", "median, IQR", median(t.widthCV, "omitnan"), iqr(t.widthCV), "-")
    summaryRow(g, "Spearman's ρ of front width against time", "median, IQR", median(t.widthDrift, "omitnan"), iqr(t.widthDrift), "-")
    summaryRow(g, "Fitted change in front width across the traverse", "median, IQR", median(t.widthChange, "omitnan"), iqr(t.widthChange), "%")
    summaryRow(g, "Traverse ratio (distance advanced / mean front width)", "median, IQR", median(t.traverse, "omitnan"), iqr(t.traverse), "-")
    summaryRow(g, "Fraction of frames with both edges detected", "median, IQR", median(t.resolved, "omitnan"), iqr(t.resolved), "-")
    summaryRow(g, "Kymograph shown in panel a", "front speed, R²", t.speed(shown), t.r2(shown), "mm/h, -")];
end

function T = summaryRow(group, quantity, statistic, v1, v2, unit, setting)
T = table(string(group), string(quantity), string(statistic), v1, v2, string(unit), ...
    VariableNames=["Group", "Quantity", "Statistic", "Value 1", "Value 2", "Unit"]);
if nargin > 6, T.Setting = string(setting); end
end

function S = tciSummary(d)
% the values logged by TCISensitivity.plot
names = ["Large hole area", "TCI bulkiness"];  units = ["mm²", "mm"];
S = table();
for iM = 1:2
    for iC = 1:numel(d.caseNames)
        x = d.xData{iC};  y = d.yData{iM, iC};  y0 = y(x == d.defaultX);
        g = string(d.caseLabels(iC));
        S = [S; summaryRow(g, names(iM), "value at default, max absolute deviation", y0, max(abs(y - y0)), units(iM), ...
            "default " + d.xLabel + " = " + d.defaultX)];
        if min(x) ~= d.defaultX
            y1 = y(x == min(x));
            S = [S; summaryRow(g, names(iM), "value at min x, fold-change from default", y1, y1 / y0, units(iM), ...
                "min " + d.xLabel + " = " + min(x))];
        end
        if d.mode == "time"
            y2 = y(x == max(x));
            S = [S; summaryRow(g, names(iM), "value at max x, fold-change from default", y2, y2 / y0, units(iM), ...
                "max " + d.xLabel + " = " + max(x))];
        end
    end
    if d.mode == "res"
        pct = 0;
        for iC = 1:numel(d.caseNames)
            x = d.xData{iC};  y = d.yData{iM, iC};  y0 = y(x == d.defaultX);
            pct = max(pct, 100 * max(abs(y(x > d.defaultX) - y0)) / abs(y0));
        end
        S = [S; summaryRow("All cases", names(iM), "max % deviation from default in plateau (x > default)", pct, NaN, "%", ...
            "plateau x > " + d.defaultX + "; " + numel(d.caseNames) + " cases")];
    end
end
end