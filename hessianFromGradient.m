function H = hessianFromGradient(gradFun,b,BActive)
% HESSIANFROMGRADIENT Hessian as central differences of an analytical gradient.
%
% Syntax:   H = hessianFromGradient(gradFun,b)
%           H = hessianFromGradient(gradFun,b,BActive)
%
% Inputs:
%    gradFun - function handle returning the gradient of the objective
%              function (e.g. the negative log-likelihood) at a parameter
%              vector, as a vector of the same length
%    b       - parameter vector at which the Hessian is evaluated
%    BActive - (optional) indicator of active parameters; rows and columns
%              of inactive parameters are set to zero
%
% Each active parameter is perturbed by +/- eps^(1/3)*max(|b_j|,1); the
% result is symmetrized. Compared with second differences of the objective
% function (e.g. hessian.m), the error is of the order of the gradient
% precision and only 2 gradient evaluations per parameter are needed.
%
% This step is too long for the coefficient of a variable in large units (a cost
% in thousands): with values of about 1e5 its standard error was off by 1 to 2
% percent, with 1e6 by more than 100 percent. A step longer than 1/100 of
% 1/sqrt(H_jj), the standard error that the parameter would have if the others
% were known, is therefore shortened to that length and the two gradients are
% evaluated again.

b = b(:);
n = numel(b);
if nargin < 3 || isempty(BActive)
    BActive = ones(n,1);
end
active = BActive(:) ~= 0;
H = zeros(n);
for j = find(active)'
    step = eps^(1/3)*max(abs(b(j)),1);
    for trial = 1:10
        bp = b;
        bm = b;
        bp(j) = b(j) + step;
        bm(j) = b(j) - step;
        gp = gradFun(bp);
        gm = gradFun(bm);
        h = (gp(:) - gm(:))/(bp(j) - bm(j));
        longest = 0.01/sqrt(max(h(j),0)); % Inf without a positive curvature: the step stays as it is
        if any(~isfinite(h))
            longest = 0; % overflow: far too long
        end
        longest = max([longest,step/1000,1e4*eps(b(j))]);
        if step <= 1.5*longest
            break
        end
        step = longest;
    end
    H(:,j) = h;
end
H(~active,:) = 0;
H(:,~active) = 0;
H = (H + H')/2;
end
