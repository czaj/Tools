function [D,TailRows] = dceHessDiagnostics(Results,EstimOpt,W,label,llFun,robustApplied)
%DCEHESSDIAGNOSTICS Hessian quality diagnostics for an estimated model.
%
% Syntax:   [D,TailRows] = dceHessDiagnostics(Results,EstimOpt,W,label)
%           [D,TailRows] = dceHessDiagnostics(Results,EstimOpt,W,label,llFun)
%           [D,TailRows] = dceHessDiagnostics(Results,EstimOpt,W,label,llFun,robustApplied)
%
% Inputs:
%    Results - the module's Results, with Results.hess already restricted to
%              the free parameters and Results.ihess computed from it, and
%              before any robust sandwich is applied to Results.ihess
%    EstimOpt - the module's EstimOpt; HessEstFix, NumGrad, BActive, BLimit
%              and RobustStd are read when present
%    W       - the weights of the likelihood, one for each row of the
%              jacobian; [] or 1 for an unweighted model. As in bhhhHessian
%              they enter the BHHH matrix once, not squared
%    label   - model name used in printed messages, e.g. 'LC'
%    llFun   - (optional) handle @(b) LL(b) returning the negative
%              log-likelihood per observation (or per respondent) and its
%              analytical jacobian as a second output. It is called once, at
%              Results.bhat, only when the module has no jacobian at hand and
%              EstimOpt.NumGrad is 0; that costs one gradient evaluation.
%    robustApplied - (optional) true when the module turns Results.ihess into
%              a robust sandwich afterwards, so that the output says the
%              diagnostics describe the model-based covariance instead. Pass
%              EstimOpt.RobustStd == 1 from the modules that do it; the modules
%              that ignore RobustStd leave it out. Default false.
%
% Outputs as in hessianDiagnostics: the struct of diagnostics and the
% label/value rows for the Tail of the toolbox output.
%
% This is the bookkeeping that every module shares around
% hessianDiagnostics: where the BHHH comparison matrix comes from, and why it
% is unavailable when it is. Nothing here changes an estimate or a standard
% error - all of it reads matrices the module has already computed.
%
% The module's own jacobian is reused only for HessEstFix 0 and 5, where the
% modules store a genuine observation-level jacobian. For 1 and 2 the reported
% standard errors are the BHHH ones, so the comparison is reported as not
% applicable instead of a meaningless 1; so it is for 0 when the optimizer was
% given J'*J as the Hessian (trust-region with a user-supplied Hessian). For
% the remaining settings the jacobian is recomputed from llFun.
%
% A free parameter without any curvature (EstimOpt.BLimit) has been taken out
% of BActive and of Results.hess by the module. It counts in D.NFree and in the
% number of parameters without a standard error.

if nargin < 3 || isempty(W)
    W = 1;
end
if nargin < 4 || isempty(label)
    label = 'Hessian';
end

HessEstFix = optField(EstimOpt,'HessEstFix',0);
NumGrad = optField(EstimOpt,'NumGrad',0);
BActive = optField(EstimOpt,'BActive',[]);

if HessEstFix == 1 || HessEstFix == 2
    J = 'not applicable - the reported standard errors are BHHH';
elseif (HessEstFix == 0 || HessEstFix == 5) && isfield(Results,'jacobian') && ...
        ~isempty(Results.jacobian) && ismatrix(Results.jacobian) && ...
        size(Results.jacobian,1) > size(Results.jacobian,2)
    W = W(:);
    W(W <= 0) = realmin;
    J = Results.jacobian./sqrt(W);             % the module has multiplied it by the weights
elseif NumGrad ~= 0
    J = 'not available with a numerical gradient (EstimOpt.NumGrad = 1)';
elseif nargin >= 5 && ~isempty(llFun) && isfield(Results,'bhat')
    try
        [~,J] = llFun(Results.bhat);
        J = J.*sqrt(W);
    catch ME
        J = ['not available - analytical jacobian failed (',ME.message,')'];
    end
else
    J = 'not available for this model';
end

if HessEstFix == 0 && ~ischar(J)
    H = full(getField(Results,'hess'));
    Jfree = J;
    if size(Jfree,2) == numel(BActive) && size(Jfree,2) ~= size(H,1)
        Jfree = Jfree(:,BActive(:) ~= 0);
    end
    if size(Jfree,2) == size(H,1) && norm(H-Jfree'*Jfree,'fro') <= 1e-8*norm(H,'fro')
        J = 'not applicable - the reported standard errors are BHHH (user-supplied Hessian of the optimizer)';
    end
end

[D,TailRows] = hessianDiagnostics(getField(Results,'hess'),getField(Results,'ihess'), ...
    getField(Results,'g'),J,BActive,label);

BLimit = optField(EstimOpt,'BLimit',[]);
if numel(BLimit) == numel(BActive) && any(BLimit(:) == 1) && isfinite(D.NNonFiniteSE)
    D.NFree = D.NFree + sum(BLimit(:) == 1);
    D.NNonFiniteSE = D.NNonFiniteSE + sum(BLimit(:) == 1);
    TailRows{strcmp(TailRows(:,1),'Parameters without SE'),2} = sprintf('%d',D.NNonFiniteSE);
end

if nargin >= 6 && ~isempty(robustApplied) && robustApplied
    D.Note = 'model-based covariance (inverse Hessian), not the reported robust standard errors';
    TailRows = [TailRows; ...
        {'Diagnostics refer to','the model-based covariance (inverse Hessian), not the reported robust standard errors'}];
end

end


function v = optField(S,name,default)
if isstruct(S) && isfield(S,name) && ~isempty(S.(name))
    v = S.(name);
else
    v = default;
end
end


function v = getField(S,name)
if isstruct(S) && isfield(S,name)
    v = S.(name);
else
    v = [];
end
end
