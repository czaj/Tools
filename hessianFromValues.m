function [H,HessEstFix] = hessianFromValues(fun,b,BActive,repeat)
% HESSIANFROMVALUES Hessian as central differences of the function itself.
%
% Syntax:   [H,HessEstFix] = hessianFromValues(fun,b,BActive,repeat)
%
% Inputs:
%    fun     - handle returning the objective function, the negative
%              log-likelihood, at a parameter vector
%    b       - the solution, where the Hessian is evaluated
%    BActive - (optional) indicator of active parameters; rows and columns
%              of inactive parameters are set to zero
%    repeat  - (optional, default true) what to do when the result is not
%              finite or has a negative curvature: true - say so and calculate
%              it with hessian.m, which takes many more evaluations. Not when
%              it is singular up to rounding errors: then the parameters are
%              not identified, and the sign of the smallest eigenvalue, which
%              decides about standard errors, would be chance in hessian.m, too
%
% Outputs:
%    H          - the Hessian. A parameter without effect on the function has a
%                 row and a column of zeros
%    HessEstFix - 5, or 3 when hessian.m had to be used
%
% The models take the standard errors from it (EstimOpt.HessEstFix = 5) when
% they have no analytical gradient that hessianFromGradient could use.
%
% The step of each parameter depends on the curvature: it is 0.005/sqrt(H_jj),
% half a percent of the standard error that the parameter would have if the
% others were known, whatever the units of the variable. In a weakly identified
% model small errors of the Hessian are large ones of the standard errors: with
% 2 percent they were off by up to 36 percent in a GMXL whose scaled Hessian has
% an eigenvalue of 0.001, with half a percent by 1.4. In large samples, with a
% log-likelihood above 16,000, the steps are longer, 1 percent at 100,000 and 3 at
% a million: the rounding errors grow with it, while the function comes closer to
% a quadratic one. With the usual step of
% eps^(1/4)*max(|b_j|,1), which fminunc takes, the standard error of the
% coefficient of a variable with values of 1e4 and more is wrong. The number of
% evaluations is about n^2+4n for n parameters; hessian.m takes ten to twenty
% times as many. Not for functions with kinks, such as the simulated likelihood
% with censored coefficients (Dist = 2).

b = b(:);
n = numel(b);
if nargin < 3 || isempty(BActive), BActive = ones(n,1); end
if nargin < 4, repeat = true; end
HessEstFix = 5;
H = zeros(n);
f0 = fun(b);
noise = 1e3*eps(max(abs(f0),1));
target = max(0.005^2,1e4*noise); % size of the second difference; the noise counts from a log-likelihood of 16384 on
step = zeros(n,1);
f1 = zeros(n,1); % sum of the values on both sides
for j = find(BActive(:) ~= 0)'
    longest = max(abs(b(j)),1);
    h = eps^(1/4)*longest;
    for trial = 1:12
        [f1(j),d] = sides(fun,b,f0,j,h);
        if ~isfinite(d)
            longest = h/2;
            next = h/10;
        elseif abs(d) <= noise
            next = min(100*h,longest);
        elseif d > 0
            next = min(h*sqrt(target/d),longest);
        else
            next = h; % no maximum here
        end
        if trial == 12 || next == h || (abs(d) > noise && next/h > 0.5 && next/h < 2)
            break
        end
        h = next;
    end
    if ~(abs(d) <= noise)
        step(j) = h;
        H(j,j) = d/h^2;
    end % otherwise no effect: zero
end
free = find(step > 0)';
for j = free
    for i = free(free < j)
        e = zeros(n,1);
        e([i j]) = step([i j]);
        H(i,j) = (fun(b+e) + fun(b-e) - f1(i) - f1(j) + 2*f0)/(2*step(i)*step(j));
        H(j,i) = H(i,j);
    end
end
if repeat && ~plausible(H(free,free))
    cprintf(rgb('DarkOrange'),'WARNING: Changing EstimOpt.HessEstFix from 5 to 3 - central differences of the log-likelihood gave no positive definite Hessian; the numerical Hessian (hessian.m) is calculated, which can take long \n')
    HessEstFix = 3;
    H = hessian(fun,b);
end
end

function [f1,d] = sides(fun,b,f0,j,h)
up = b;
up(j) = b(j)+h;
down = b;
down(j) = b(j)-h;
f1 = fun(up)+fun(down);
d = f1-2*f0;
end

function ok = plausible(H)
% Finite and no negative curvature. The eigenvalues after scaling to a unit diagonal do not depend on the units (as in hessianInverse).
s = sqrt(diag(H));
ok = isempty(H) || (all(isfinite(H),'all') && isreal(s) && min(eig(H./(s*s'))) > -1e-5);
end
