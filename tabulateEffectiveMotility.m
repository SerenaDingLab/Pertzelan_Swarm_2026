function T = tabulateEffectiveMotility()
%TABULATEEFFECTIVEMOTILITY Supp Table 5 (R2-minor-8, R1-5): effective speed, the
% log-log slope d ln v / d ln rho, and mean bout durations vs local density, from
% the switching rule. Replaces the former Supp Fig 7. No simulation data.
%
% Every quantity depends on density only through rel = d(rho)/PD, so all rows are
% PD-invariant: computed once in units of PD, reported alongside the absolute
% density for each simulated strain. Row positions are closed-form feature
% locations, not grid samples.

s   = Sim();
fps = Sim.STEPS_PER_SEC_N2;                          % 4 steps/s (both strains)
P   = struct('fps', fps, ...
             'vRoam', 3600 * fps / s.pxPerMM, ...    % 720 mm/h while roaming
             'bR', 1 / s.avgRoamingSteps, ...
             'bD', 1 / s.avgDwellingSteps);

pds    = [6 12];
names  = ["N2", "npr-1"];                            % display labels (not StrainDataset.name)
logger = StatisticsLogger();
ref    = "TabS_effectiveMotility";

% ---- closed-form feature locations, in units of PD ------------------------
xDwellFloorOn  = 0.75;                               % dwelling prob meets its floor
xPD            = 1;                                  % threefold over-dense penalty begins
xDwellFloorOff = 1 + 0.25/3;                         % ~1.0833: dwelling prob leaves floor
xRelOne        = 4/3;                                % rule crosses linear -> exponential
xBoutCross     = 1 + (1 + log(1 + P.bR - P.bD))/3;   % ~1.3367: dwell bout = roam bout
xRoamFloorOn   = 1 + (1 + log(4))/3;                 % ~1.7954: roaming prob meets its floor

% ---- (a) speed and bout durations at the features ------------------------
xa = [0.25 0.50 xDwellFloorOn xPD xDwellFloorOff xRelOne xRoamFloorOn 3.00];
note = ["-"; "-"; "dwelling floor reached; spinodal upper edge"; ...
        "PD: v minimal, dwelling maximal, roaming minimal"; ...
        "dwelling floor released; upper end of 100 s band"; ...
        "rel = 1; linear-to-exponential crossover"; ...
        "roaming floor reached"; "roaming ceiling"];
[v, dw, ro, rl] = arrayfun(@(x) quantitiesAt(x, P), xa);
T = table(xa(:), 6*xa(:), 12*xa(:), rl(:), v(:), dw(:), ro(:), note, ...
    'VariableNames', {'x_over_PD','rho_PD6','rho_PD12','rel','v_mmph','dwell_s','roam_s','feature'});
disp('(a) Effective speed and mean bout durations'); disp(T);

% ---- (b) spinodal diagnostic on the sub-optimal branch -------------------
xLower = fzero(@(x) logSlope(x, P) + 1, [0.05 0.70]);   % lower band edge, exact
xb = [0.10 xLower 0.20 0.30 0.50 0.70 xDwellFloorOn xDwellFloorOn xPD];
side = [0 0 0 0 0 0 -1 +1 -1];                          % 0 central, -1/+1 one-sided at kink
sl = arrayfun(@(x, sd) logSlope(x, P, sd), xb, side);
Tb = table(xb(:), 6*xb(:), 12*xb(:), side(:), sl(:), sl(:) < -1, ...
    'VariableNames', {'x_over_PD','rho_PD6','rho_PD12','side','dlnv_dlnrho','met'});
disp('(b) Spinodal diagnostic'); disp(Tb);

% Above PD the effective speed increases with density, so the slope is positive
% by inspection; the sub-optimal branch is selected by that fact, not by a mask.
assert(all(logSlope([1.05 1.2 1.5 2 3], P) > 0), 'slope not positive above PD');

% ---- logging: every value quoted in the SI or the letter -----------------
[vPD, dwMax, roMin] = quantitiesAt(xPD, P);
[vTop, dwMin, roMax] = quantitiesAt(3.00, P);
logger.logDescriptive(ref, "v", "v at PD, v at 3PD", vPD, vTop, "mm/h", ...
    "steady-state roaming fraction x roaming speed; PD-invariant");
logger.logDescriptive(ref, "boutsAtPD", "max dwell, min roam (both at PD)", ...
    dwMax, roMin, "s", "mean bout = 1/p at fixed density");
logger.logDescriptive(ref, "boutsOverDense", "min dwell, max roam (both at 3PD)", ...
    dwMin, roMax, "s", "the two bounds quoted in Methods and R1-5, previously unlogged");
[~, dwCross] = quantitiesAt(xBoutCross, P);
logger.logDescriptive(ref, "boutCrossover", "x/PD, bout at crossover", ...
    xBoutCross, dwCross, "PD units / s", ...
    "dwelling bout exceeds roaming below this density and falls below it above");
logger.logDescriptive(ref, "kinksBelowPD", "dwell floor, PD", ...
    xDwellFloorOn, xPD, "PD units", "closed-form slope discontinuities");
logger.logDescriptive(ref, "kinksAbovePD", "rel = 1, roam floor", ...
    xRelOne, xRoamFloorOn, "PD units", "closed-form slope discontinuities; baseline bouts at rel = 1");
logger.logDescriptive(ref, "spinodalBand", "x lower, x upper", ...
    xLower, xDwellFloorOn, "PD units", ...
    "dlnv/dlnrho < -1; exact edges, PD-invariant");
for k = 1:numel(pds)
    lo = max(1, xLower * pds(k));                    % clipped at rho = 1 if unattainable
    logger.logDescriptive(ref, "spinodalBand_" + names(k), "rho lower, upper", ...
        lo, xDwellFloorOn * pds(k), "segments/px", ...
        "lower bound clipped at rho = 1 where the band edge is unattainable");
end
[vQ, dwQ, roQ] = quantitiesAt(0.25, P);
[v2, dw2, ro2] = quantitiesAt(2, P);
logger.logDescriptive(ref, "vQuarterTwice", "v at PD/4, v at 2PD", vQ, v2, "mm/h", "quoted in the SI");
logger.logDescriptive(ref, "boutsQuarterPD", "dwell, roam (both at PD/4)", dwQ, roQ, "s", "mean bout = 1/p at fixed density");
logger.logDescriptive(ref, "boutsTwicePD", "dwell, roam (both at 2PD)", dw2, ro2, "s", "mean bout = 1/p at fixed density");
logger.logDescriptive(ref, "slopeHalfPD", "x/PD, dlnv/dlnrho", 0.5, logSlope(0.5, P), "PD units", "spinodal diagnostic");
end

% -------------------------------------------------------------------------
function rl = relOf(x)
% Normalised mismatch; over-dense pixels penalised threefold (Supp Methods, Sec 3).
rl = abs((x <= 1) .* (1 - x) + (x > 1) .* 3 .* (x - 1));
end

function [v, dwell, roam, rl] = quantitiesAt(x, P)
rl = relOf(x);
[pR, pD] = Sim.switchProbabilities(rl, P.bR, P.bD);   % floor applied inside
v     = P.vRoam * pD ./ (pR + pD);
dwell = 1 ./ (pD * P.fps);
roam  = 1 ./ (pR * P.fps);
end

function sl = logSlope(x, P, side)
% d ln v / d ln rho by finite difference. side = -1 or +1 takes the one-sided
% limit, needed either side of the kink at 0.75 PD where the slope is discontinuous.
if nargin < 3, side = 0; end
h = 1e-7;
sl = zeros(size(x));
for i = 1:numel(x)
    switch side(min(i, numel(side)))
        case -1, a = x(i)*(1 - 2*h); b = x(i)*(1 - h);
        case +1, a = x(i)*(1 + h);   b = x(i)*(1 + 2*h);
        otherwise, a = x(i)*(1 - h); b = x(i)*(1 + h);
    end
    sl(i) = (log(quantitiesAt(b, P)) - log(quantitiesAt(a, P))) / (log(b) - log(a));
end
end