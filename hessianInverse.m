function [iH, diagnostics] = hessianInverse(H, label, forInference)
%HESSIANINVERSE Invert Hessian-like matrices with diagnostics.

% DCE requests covariance of a negative log-likelihood on free parameters.
% Other callers can still request the historical general matrix inverse.
%
% With forInference = true a covariance matrix is returned only when the
% curvature is numerically positive, otherwise NaN and the warning
% hessianInverse:InvalidInference. The Hessians of DCE are finite differences:
% for parameters that are not identified (a constant for every alternative,
% dummies for all categories) the eigenvalue that should be 0 is a small number
% of either sign. It is therefore judged against the curvature of the parameters
% themselves: diagnostics.minScaledEig is the smallest eigenvalue of the Hessian
% scaled to a unit diagonal, which does not depend on the units of the
% variables. Up to 1e-8 it cannot be told from 0. From there to 1e-6 lie
% identified models with nearly collinear variables (a constant and the year of
% the survey), but also some that are not identified, when the Hessian comes from
% the optimizer: they get the warning hessianInverse:IllConditioned, and
% hessianDiagnostics, which has the scores, tells the two apart. A parameter
% whose own curvature is below 1e-20 of the largest one has none: that is less
% than variables in units from 1e-5 to 1e5 can make, and what rounding leaves.
if nargin < 3, forInference = false; end
if nargin < 2 || isempty(label)
    label = 'Hessian';
end

diagnostics = struct( ...
    'label', label, ...
    'n', size(H,1), ...
    'rank', NaN, ...
    'rcond', NaN, ...
    'isSymmetric', false, ...
    'isIllConditioned', false, ...
    'usedPinv', false, ...
    'method', '');

if forInference
    diagnostics.ValidInference = false;
    diagnostics.minScaledEig = NaN;
end

if isempty(H)
    iH = H;
    diagnostics.method = 'empty';
    return
end

if size(H,1) ~= size(H,2)
    error('hessianInverse:NonSquare','%s must be square.', label);
end

if any(~isfinite(H(:)))
    warning('hessianInverse:NonFinite','%s contains NaN/Inf; returning NaN covariance.', label);
    iH = NaN(size(H));
    diagnostics.method = 'nonfinite';
    return
end

H = full(H);
n = size(H,1);
normH = norm(H,'fro');
symTol = 100 * eps(max(1,normH));
diagnostics.isSymmetric = norm(H - H','fro') <= symTol;
diagnostics.rcond = rcond(H);
diagnostics.rank = rank(H);
diagnostics.isIllConditioned = diagnostics.rank < n || diagnostics.rcond < 1e-12;

if forInference
    iH = NaN(n);
    diagnostics.method = 'invalid-curvature';
    s = 1./sqrt(max(diag(H),0)); % units in which every parameter has the curvature 1
    if all(isfinite(s))
        diagnostics.minScaledEig = min(eig((s*s').*((H+H')/2)));
    end
    diagnostics.isIllConditioned = diagnostics.isIllConditioned || ~(diagnostics.minScaledEig > 1e-6);
    if diagnostics.isSymmetric && diagnostics.minScaledEig > 1e-8 && min(diag(H)) > 1e-20*max(diag(H))
        units = ones(n);
        if diagnostics.rcond <= eps
            units = s*s'; % variables in units that differ by many orders of magnitude
        end
        [R,flag] = chol(units.*((H+H')/2));
        if flag == 0
            covariance = units.*(R \ (R' \ eye(n)));
            if all(isfinite(covariance),'all')
                iH = (covariance+covariance')/2;
                diagnostics.ValidInference = true;
                diagnostics.method = 'chol';
            end
        end
    end
    if ~diagnostics.ValidInference
        warning('hessianInverse:InvalidInference','%s: free curvature is not numerically positive definite. SEs are unavailable.',label);
    elseif diagnostics.isIllConditioned
        warning('hessianInverse:IllConditioned','%s: check sensitivity of SEs (rcond=%.3g, smallest eigenvalue of the scaled Hessian %.2g).',label,diagnostics.rcond,diagnostics.minScaledEig);
    end
    return
end

if diagnostics.isIllConditioned
    warning('hessianInverse:IllConditioned', ...
        '%s is rank deficient or ill-conditioned (rank=%d/%d, rcond=%.3g). Standard errors may be unreliable.', ...
        label, diagnostics.rank, n, diagnostics.rcond);
end

if diagnostics.rank < n
    diagnostics.method = 'pinv-rankdeficient';
    diagnostics.usedPinv = true;
    iH = pinv(H);
    if diagnostics.isSymmetric
        iH = (iH + iH')/2;
    end
    return
end

I = eye(n);

try
    if diagnostics.isSymmetric
        Hs = (H + H')/2;
        [R,p] = chol(Hs);
        if p == 0
            diagnostics.method = 'chol';
            iH = R \ (R' \ I);
        else
            [R,p] = chol(-Hs);
            if p == 0
                diagnostics.method = 'chol-negative';
                iH = -(R \ (R' \ I));
            else
                diagnostics.method = 'mldivide-symmetric';
                iH = Hs \ I;
            end
        end
        iH = (iH + iH')/2;
    else
        warning('hessianInverse:NonSymmetric','%s is not symmetric; using a nonsymmetric solve.', label);
        diagnostics.method = 'mldivide';
        iH = H \ I;
    end
catch ME
    warning('hessianInverse:SolveFailed','%s solve failed (%s); using pinv fallback.', label, ME.message);
    diagnostics.method = 'pinv';
    diagnostics.usedPinv = true;
    iH = pinv(H);
end

if any(~isfinite(iH(:)))
    warning('hessianInverse:NonFiniteInverse','%s inverse solve returned NaN/Inf; using pinv fallback.', label);
    diagnostics.method = 'pinv';
    diagnostics.usedPinv = true;
    iH = pinv(H);
end

if diagnostics.isSymmetric
    iH = (iH + iH')/2;
end

end
