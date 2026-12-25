function [D,TailRows] = hessianDiagnostics(H,iH,g,J,BActive,label,Bounds)
% HESSIANDIAGNOSTICS Quality checks for the covariance matrix of an estimate.
%
% Syntax:   D = hessianDiagnostics(H,iH,g,J,BActive,label)
%           [D,TailRows] = hessianDiagnostics(H,iH,g,J,BActive,label,Bounds)
%
% Inputs:
%    H       - observed Hessian of the negative log-likelihood, restricted to
%              the parameters the covariance matrix was computed for
%    iH      - covariance matrix (inverse of H); either restricted like H or
%              expanded to all parameters, as returned by direcXpnd
%    g       - gradient at the estimate; all parameters or restricted
%    J       - observation-level jacobian of the negative log-likelihood
%              (rows = observations or respondents, columns = parameters;
%              all parameters or restricted). Pass [] when it is not
%              available cheaply - the BHHH comparison is then skipped.
%              A char string instead of a matrix skips the comparison too
%              and is reported as the reason
%    BActive - indicator of the parameters H refers to, one entry per
%              parameter of the model
%    label   - model name used in printed messages (e.g. 'MXL')
%    Bounds  - (optional) warning interval for the median standard error
%              ratio, default [0.8 1.25]
%
% Outputs:
%    D        - struct of diagnostics (fields listed below)
%    TailRows - n-by-2 cell array of label/value pairs for the Tail of the
%               toolbox output, so that the numbers are printed next to the
%               'Hessian' row and saved in the .xlsx file
%
% Diagnostics (the checklist of section 7.3 of the standard error report of
% 14.11.2026, natural_england/outputs/DCE_se_diagnosis_v2_2026-11-14/):
%    MedianSERatioBHHH - median over parameters of SE(BHHH)/SE(Hessian).
%              Descriptive comparison of two curvature estimates. Finite samples,
%              model specification and numerical integration can all affect it.
%    MinEigHessian   - smallest eigenvalue of the observed Hessian; it has
%              to be positive at a maximum.
%    MaxAbsGradient  - largest absolute gradient element at the estimate.
%    MaxNewtonStepSE - largest Newton step |(H\g)_j| expressed in standard
%              errors of the same parameter; small means that the reported
%              point and the reported curvature agree with each other.
%    NNonFiniteSE    - number of free parameters without a finite standard
%              error.
%    Identified      - false when the scores show that the likelihood does not
%              change along a combination of the parameters: the small positive
%              curvature of the Hessian there is an error of the finite
%              differences, not information. The standard errors are then not
%              valid (NNonFiniteSE counts all of them, with the warning
%              hessianInverse:InvalidInference), and the caller has to withhold
%              them. true when the scores support the curvature, NaN when it was
%              not checked (no scores, or no valid covariance matrix).
%
% The function never changes an estimate - it only reads matrices the
% toolbox has already computed. Failures are reported as NaN diagnostics
% rather than errors, so that no model is lost because of a check.

if nargin < 6 || isempty(label)
    label = 'Hessian';
end
if nargin < 7 || isempty(Bounds)
    Bounds = [0.8 1.25];
end

D = struct( ...
    'label', label, ...
    'NParams', NaN, ...
    'NFree', NaN, ...
    'MedianSERatioBHHH', NaN, ...
    'SERatioSource', 'not available', ...
    'MinEigHessian', NaN, ...
    'MaxAbsGradient', NaN, ...
    'MaxNewtonStepSE', NaN, ...
    'NNonFiniteSE', NaN, ...
    'Identified', NaN, ...
    'Bounds', Bounds, ...
    'SERatioOutsideBounds', false, ...
    'Note', '');

if nargin >= 4 && (ischar(J) || isstring(J))
    D.Note = char(J);
    J = [];
end

try
    H = full(H);
    if isempty(H) || size(H,1) ~= size(H,2)
        D.Note = 'Hessian missing or not square';
        TailRows = diagnosticsTail(D);
        return
    end
    n = size(H,1);

    if nargin < 5 || isempty(BActive)
        BActive = ones(n,1);
    end
    active = BActive(:) ~= 0;
    D.NParams = numel(active);
    D.NFree = n;
    if sum(active) ~= n
        % H does not follow BActive - treat every row of H as a free
        % parameter and leave the vectors unrestricted
        active = true(n,1);
        D.NParams = n;
    end

    Hs = (H + H')/2;
    if all(isfinite(Hs(:)))
        D.MinEigHessian = min(real(eig(Hs)));
    end

    units = ones(n,1);
    valid = isfinite(D.MinEigHessian) && D.MinEigHessian > 0 && rcond(Hs) > eps;
    if ~valid && isInverseInUnits(Hs,iH,active,n)
        % variables in units that differ by many orders of magnitude: everything
        % below is computed in units in which every parameter has the curvature 1
        valid = true;
        units = 1./sqrt(diag(Hs));
        D.MinEigHessian = 1/max(real(eig(restrictMatrix(iH,active,n))));
        Hs = (units*units').*Hs;
    end
    if valid
        se = seFromCov(iH,active,n);
    else
        se = NaN(n,1);
    end
    if ~any(isfinite(se)) % also when hessianInverse has refused a covariance matrix
        D.Note = 'Free curvature is indefinite, singular or nonfinite; inference unavailable';
    end
    Jm = restrictColumns(J,active,n);
    if all(isfinite(se)) && size(Jm,2) == n
        [D.Identified,involved] = supportedByScores(Hs,Jm.*units');
        if isequal(D.Identified,false)
            se = NaN(n,1);
            D.Note = 'The likelihood does not change along a combination of the parameters (not identified); inference unavailable';
            position = find(active);
            warning('hessianInverse:InvalidInference','%s: the likelihood does not change along a combination of the parameters %s: they are not identified, and the SEs are not valid.', ...
                label,strjoin(cellstr(num2str(position(involved),'%-d'))',', '));
        end
    end
    D.NNonFiniteSE = sum(~isfinite(se) | se <= 0);

    if ~isempty(g)
        gv = restrictVector(g(:),active,n);
        D.MaxAbsGradient = max(abs(gv));
        if numel(gv) == n && all(isfinite(se))
            step = quietSolve(Hs,units.*gv);
            if ~isempty(step)
                stepSE = abs(step)./(se./units);
                if any(isfinite(stepSE))
                    D.MaxNewtonStepSE = max(stepSE(isfinite(stepSE)));
                end
            end
        end
    end

    if ~isempty(J) && any(isfinite(se))
        if size(Jm,2) == n && all(isfinite(Jm(:)))
            Jm = Jm.*units';
            seB = units.*seFromInfo(Jm'*Jm);
            ok = isfinite(seB) & isfinite(se) & seB > 0 & se > 0;
            if any(ok)
                D.MedianSERatioBHHH = median(seB(ok)./se(ok));
                D.SERatioSource = sprintf('BHHH outer product, %d of %d parameters',sum(ok),n);
            else
                D.Note = 'BHHH standard errors not computable';
            end
        else
            D.Note = 'jacobian not conformable with the Hessian';
        end
    end

    if isfinite(D.MedianSERatioBHHH)
        D.SERatioOutsideBounds = D.MedianSERatioBHHH < Bounds(1) || D.MedianSERatioBHHH > Bounds(2);
    end

    TailRows = diagnosticsTail(D);

    if D.SERatioOutsideBounds
        warning('hessianDiagnostics:InformationMatrixEquality', ...
            ['%s: median SE(BHHH)/SE(Hessian) = %.3g falls outside the descriptive range [%.2f, %.2f]. ', ...
            'Inspect curvature and local convergence. For simulated models also compare independent refits.'], ...
            label,D.MedianSERatioBHHH,Bounds(1),Bounds(2));
    end
catch ME
    D.Note = ['diagnostics failed: ',ME.message];
    TailRows = diagnosticsTail(D);
end

end


function v = restrictVector(v,active,n)
% Keep the entries of a full-length vector that the Hessian refers to.
if numel(v) == numel(active) && sum(active) ~= numel(active) && numel(v) ~= n
    v = v(active);
end
end


function J = restrictColumns(J,active,n)
% Keep the columns of the jacobian that the Hessian refers to.
if size(J,2) == numel(active) && sum(active) ~= numel(active) && size(J,2) ~= n
    J = J(:,active);
end
end


function A = restrictMatrix(A,active,n)
% Keep the part of a covariance matrix that the Hessian refers to; [] if there is none.
A = full(A);
if size(A,1) == size(A,2) && size(A,1) == numel(active) && sum(active) ~= numel(active) && size(A,1) ~= n
    A = A(active,active);
end
if size(A,1) ~= n || size(A,2) ~= n
    A = [];
end
end


function tf = isInverseInUnits(H,iH,active,n)
% True if H is positive definite and iH its inverse when both are expressed in
% units in which every parameter has the curvature 1.
tf = false;
iH = restrictMatrix(iH,active,n);
if isempty(iH) || any(~isfinite(iH(:))) || any(~isfinite(H(:))) || any(diag(H) <= 0)
    return
end
s = 1./sqrt(diag(H));
H = (s*s').*H;
[~,flag] = chol(H);
tf = flag == 0 && norm(H*(iH./(s*s'))-eye(n)) < 1e-6;
end


function [tf,involved] = supportedByScores(H,J)
% Is the curvature of the likelihood supported by the scores? In a direction in
% which the likelihood does not change every score is 0, while finite differences
% leave a small curvature in H. For an identified model the outer product of the
% scores and H are about equal in every direction (information matrix equality;
% weights, repeated choices and misspecification make a factor of a few).
%  tf       - false: not identified; true: supported; NaN: no scores
%  involved - the parameters that take part in such a direction
n = size(H,1);
tf = NaN;
involved = false(n,1);
if size(J,1) < n || any(~isfinite(J(:)))
    return
end
tf = true;
% a parameter without any effect: its curvature is rounding error (and small for each observation)
d = diag(H);
involved = sum(J.^2,1)' < 1e-14*d & d < 1e-4*size(J,1);
% nearly flat directions: only these are looked at, in units in which every parameter has the curvature 1
s = 1./sqrt(d);
[V,L] = eig((s*s').*H,'vector');
flat = find(L < 1e-4 & L > 0);
if ~isempty(flat)
    Z = ((J.*s')*V(:,flat))./sqrt(L(flat))';
    [C,ratio] = eig(Z'*Z,'vector'); % curvature of the scores relative to that of H, 1 when they agree
    C = C(:,ratio < 1e-2);
    if ~isempty(C)
        W = V(:,flat)*(C./sqrt(L(flat)));
        involved = involved | any(abs(W) > 1e-3*max(abs(W),[],1),2);
    end
end
if any(involved)
    tf = false;
end
end


function se = seFromCov(A,active,n)
% Standard errors from a covariance matrix, restricted when it is expanded.
se = NaN(n,1);
A = restrictMatrix(A,active,n);
if isempty(A)
    return
end
d = diag(A);
d(~isfinite(d) | d <= 0) = NaN;
se = sqrt(d);
end


function se = seFromInfo(A)
% Standard errors from an information matrix (here the BHHH outer product).
n = size(A,1);
se = NaN(n,1);
iA = quietInverse(A);
if isempty(iA)
    return
end
d = diag(iA);
d(~isfinite(d) | d <= 0) = NaN;
se = sqrt(d);
end


function iA = quietInverse(A)
% Inverse without the mldivide ill-conditioning warnings.
iA = [];
A = (A + A')/2;
if any(~isfinite(A(:)))
    return
end
if rcond(A) < 1e-15
    return
end
[R,p] = chol(A);
if p == 0
    iA = R \ (R' \ eye(size(A,1)));
    iA = (iA + iA')/2;
end
end


function x = quietSolve(A,b)
% Solve A*x = b without the mldivide ill-conditioning warnings.
x = [];
A = (A + A')/2;
if any(~isfinite(A(:))) || any(~isfinite(b(:)))
    return
end
if rcond(A) < 1e-15
    x = pinv(A)*b;
    return
end
[R,p] = chol(A);
if p == 0
    x = R \ (R' \ b);
else
    x = pinv(A)*b;
end
end


function TailRows = diagnosticsTail(D)
% Label/value pairs printed next to the 'Hessian' row and saved to .xlsx.
TailRows = { ...
    'Median SE(BHHH)/SE(H)', ratioText(D); ...
    'Min eigenvalue of H',   numText(D.MinEigHessian,'%.4g'); ...
    'Max abs. gradient',     numText(D.MaxAbsGradient,'%.4g'); ...
    'Max Newton step (SE)',  numText(D.MaxNewtonStepSE,'%.4g'); ...
    'Parameters without SE', numText(D.NNonFiniteSE,'%d')};
end


function txt = ratioText(D)
if isfinite(D.MedianSERatioBHHH)
    txt = sprintf('%.4g',D.MedianSERatioBHHH);
    if D.SERatioOutsideBounds
        txt = sprintf('%s   (outside [%.2f, %.2f] - check curvature and stability)', ...
            txt,D.Bounds(1),D.Bounds(2));
    end
elseif ~isempty(D.Note)
    txt = D.Note;
else
    txt = 'not available';
end
end


function txt = numText(x,fmt)
if isempty(x) || ~isfinite(x)
    txt = 'n/a';
elseif strcmp(fmt,'%d')
    txt = sprintf('%d',round(x));
else
    txt = sprintf(fmt,x);
end
end
