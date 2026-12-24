function [W, p, dF] = waldtestx(hfun, b0, hess)
% WALDTESTX Wald test of (possibly nonlinear) restrictions h(b) = 0.
%
%   [W,p,dF] = waldtestx(hfun,b0,hess)
%
%   hfun - function handle returning the column vector h(b)
%   b0   - estimates (column vector)
%   hess - Hessian of the negative log-likelihood at b0, i.e. the inverse of
%          the covariance matrix of the estimates
%
% W = h'*inv(H*inv(hess)*H')*h, where H is the Jacobian of h at b0 (computed
% with jacobianest of DERIVESTsuite); p = 1-chi2cdf(W,dF) and dF is the
% number of restrictions.

% save tmp1

h = feval(@(b) hfun(b), b0);
dF = length(h);
H = jacobianest(@(b) hfun(b), b0);
if rank(H) < size(H,1), warning('waldtestx: H is rank-deficient'); end
W = h' * ((H*(hess\H')) \ h);
p =  1 - chi2cdf(W,dF);
