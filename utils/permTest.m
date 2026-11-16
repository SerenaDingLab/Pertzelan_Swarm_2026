function p = permTest(A, B, numPerms, statFn)
% permTest  Two-sample permutation test on the difference of a statistic.
%
%   p = permTest(A, B)                  tests means, 10 000 perms
%   p = permTest(A, B, 50000)           tests means, custom perm count
%   p = permTest(A, B, [], @var)        tests variances, 10 000 perms
%   p = permTest(A, B, 50000, @std)     tests SDs, custom perm count
%
% statFn  – function handle applied to each permuted group to produce
%           the scalar that is compared.  Default: @mean
%
% Returns NaN when either input is empty after NaN removal.

    if nargin < 3 || isempty(numPerms)
        numPerms = 10000;
    end
    if nargin < 4 || isempty(statFn)
        statFn = @mean;
    end

    A = A(~isnan(A));
    B = B(~isnan(B));

    if isempty(A) || isempty(B)
        p = NaN;
        return;
    end

    obs  = statFn(A) - statFn(B);
    pool = [A; B];
    nA   = numel(A);
    n    = numel(pool);

    permDiffs = zeros(numPerms, 1);
    for k = 1:numPerms
        idx = randperm(n, nA);
        permDiffs(k) = statFn(pool(idx)) - statFn(pool(setdiff(1:n, idx)));
    end

    p = (sum(abs(permDiffs) >= abs(obs)) + 1) / (numPerms + 1);  % add-1 correction
end
