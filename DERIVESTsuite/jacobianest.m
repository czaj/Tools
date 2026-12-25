function [jac,err] = jacobianest(fun,x0,BActive)
% gradest: estimate of the Jacobian matrix of a vector valued function of n variables
% usage: [jac,err] = jacobianest(fun,x0)
%
% 
% arguments: (input)
%  fun - (vector valued) analytical function to differentiate.
%        fun must be a function of the vector or array x0.
% 
%  x0  - vector location at which to differentiate fun
%        If x0 is an nxm array, then fun is assumed to be
%        a function of n*m variables.
%
%
% arguments: (output)
%  jac - array of first partial derivatives of fun.
%        Assuming that x0 is a vector of length p
%        and fun returns a vector of length n, then
%        jac will be an array of size (n,p)
%
%  err - vector of error estimates corresponding to
%        each partial derivative in jac.
%
%
% Example: (nonlinear least squares)
%  xdata = (0:.1:1)';
%  ydata = 1+2*exp(0.75*xdata);
%  fun = @(c) ((c(1)+c(2)*exp(c(3)*xdata)) - ydata).^2;
%
%  [jac,err] = jacobianest(fun,[1 1 1])
%
%  jac =
%           -2           -2            0
%      -2.1012      -2.3222     -0.23222
%      -2.2045      -2.6926     -0.53852
%      -2.3096      -3.1176     -0.93528
%      -2.4158      -3.6039      -1.4416
%      -2.5225      -4.1589      -2.0795
%       -2.629      -4.7904      -2.8742
%      -2.7343      -5.5063      -3.8544
%      -2.8374      -6.3147      -5.0518
%      -2.9369      -7.2237      -6.5013
%      -3.0314      -8.2403      -8.2403
%
%  err =
%   5.0134e-15   5.0134e-15            0
%   5.0134e-15            0   2.8211e-14
%   5.0134e-15   8.6834e-15   1.5804e-14
%            0     7.09e-15   3.8227e-13
%   5.0134e-15   5.0134e-15   7.5201e-15
%   5.0134e-15   1.0027e-14   2.9233e-14
%   5.0134e-15            0   6.0585e-13
%   5.0134e-15   1.0027e-14   7.2673e-13
%   5.0134e-15   1.0027e-14   3.0495e-13
%   5.0134e-15   1.0027e-14   3.1707e-14
%   5.0134e-15   2.0053e-14   1.4013e-12
%
%  (At [1 2 0.75], jac should be numerically zero)
%
%
% See also: derivest, gradient, gradest
%
%
% Author: John D'Errico
% e-mail: woodchips@rochester.rr.com
% Release: 1.0
% Release date: 3/6/2007
%
% Modified in the Tools repository (github.com/czaj/Tools). The changes are
% marked "Tools modification" in the code below.
% 1. Third argument BActive (added before 2026): a vector with one element
%    for each element of x0; the columns of jac for the elements of x0
%    with BActive = 0 are not computed and are returned as 0.
% 2. December 2026: functions with a floor or a limit, such as
%    log(max(p,realmin)) or the likelihood of a mixture in which one
%    component stops contributing, have the same value on both sides of x0
%    at the largest steps (up to MaxStep = 100 times x0). The central
%    differences are then exactly 0 there, the Romberg extrapolation of four
%    such steps is 0 with a predicted error of 0, and the rule "lowest
%    predicted error" returned the derivative 0. Now, for each element of
%    fun, the largest steps at which it has one and the same finite value on
%    both sides of x0 are left out, if there are two or more of them and the
%    element is not constant at all steps, and as many smaller steps are
%    used instead. Still larger steps at which the element is NaN or Inf are
%    left out with them. For the elements without steps with one and the
%    same value on both sides the computation is the original one, to the
%    last bit.

% save tmp2

% get the length of x0 for the size of jac
nx = numel(x0);

if nargin < 3 || isempty(BActive)
  BActive = ones(nx,1);
end
BActive = BActive(:) ~= 0;           % logical column
if numel(BActive) ~= nx
  error('BActive must have length numel(x0).')
end
active_idx = find(BActive);


MaxStep = 100;
StepRatio = 2.0000001;

% was a string supplied?
if ischar(fun)
  fun = str2func(fun);
end

% get fun at the center point
f0 = fun(x0);
f0 = f0(:);
n = length(f0);
if n==0
  % empty begets empty
  jac = zeros(0,nx);
  err = jac;
  return
end

relativedelta = MaxStep*StepRatio .^(0:-1:-25);
nsteps = length(relativedelta);

% total number of derivatives we will need to take
jac = zeros(n,nx);
err = jac;
% for i = 1:nx
for ii = 1:numel(active_idx)
  i = active_idx(ii);

  x0_i = x0(i);
  if x0_i ~= 0
    delta = x0_i*relativedelta;
  else
    delta = relativedelta;
  end
  
  % evaluate at each step, centered around x0_i
  % difference to give a second order estimate
  fdel = zeros(n,nsteps);
  nsat = zeros(n,1); % Tools modification: number of steps to leave out, see below
  nsame = zeros(n,1);
  fsat = NaN(n,1);
  sat = true(n,1);
  for j = 1:nsteps
    fplus = fun(swapelement(x0,i,x0_i + delta(j)));
    fminus = fun(swapelement(x0,i,x0_i - delta(j)));
    fdif = fplus - fminus;
    
    fdel(:,j) = fdif(:);
    
    % Tools modification: count, for each element of fun, the largest
    % steps at which it has one and the same finite value (fsat) on both
    % sides, and the steps before them at which it is not finite
    first = isnan(fsat) & isfinite(fplus(:)) & isfinite(fminus(:));
    fsat(first) = fplus(first);
    same = fplus(:) == fsat & fminus(:) == fsat;
    sat = sat & (same | isnan(fsat));
    nsat = nsat + sat;
    nsame = nsame + (sat & same);
  end
  
  % Tools modification: an element with one and the same value at two or
  % more of these steps, but not at all steps, does not use them (see the
  % header); as many smaller steps are evaluated instead
  nsat(nsame < 2 | nsat == nsteps) = 0;
  if any(nsat)
    nextra = max(nsat);
    delta = [delta,delta(nsteps)*StepRatio.^(-(1:nextra))];
    fdel = [fdel,zeros(n,nextra)];
    for j = nsteps+(1:nextra)
      fdif = fun(swapelement(x0,i,x0_i + delta(j))) - ...
          fun(swapelement(x0,i,x0_i - delta(j)));
      
      fdel(:,j) = fdif(:);
    end
  end
  
  % these are pure second order estimates of the
  % first derivative, for each trial delta.
  derest = fdel.*repmat(0.5 ./ delta,n,1);
  
  % The error term on these estimates has a second order
  % component, but also some 4th and 6th order terms in it.
  % Use Romberg exrapolation to improve the estimates to
  % 6th order, as well as to provide the error estimate.
  
  % loop here, as rombextrap coupled with the trimming
  % will get complicated otherwise.
  for j = 1:n
    [der_romb,errest] = rombextrap(StepRatio,derest(j,nsat(j)+(1:nsteps)),[2 4]); % Tools modification: without the saturated steps
    
    % trim off 3 estimates at each end of the scale
    nest = length(der_romb);
    trim = [1:3, nest+(-2:0)];
    [der_romb,tags] = sort(der_romb);
    der_romb(trim) = [];
    tags(trim) = [];
    
    errest = errest(tags);
    
    % now pick the estimate with the lowest predicted error
    [err(j,i),ind] = min(errest);
    jac(j,i) = der_romb(ind);
  end
end

end % mainline function end

% =======================================
%      sub-functions
% =======================================
function vec = swapelement(vec,ind,val)
% swaps val as element ind, into the vector vec
vec(ind) = val;

end % sub-function end

% ============================================
% subfunction - romberg extrapolation
% ============================================
function [der_romb,errest] = rombextrap(StepRatio,der_init,rombexpon)
% do romberg extrapolation for each estimate
%
%  StepRatio - Ratio decrease in step
%  der_init - initial derivative estimates
%  rombexpon - higher order terms to cancel using the romberg step
%
%  der_romb - derivative estimates returned
%  errest - error estimates
%  amp - noise amplification factor due to the romberg step

srinv = 1/StepRatio;

% do nothing if no romberg terms
nexpon = length(rombexpon);
rmat = ones(nexpon+2,nexpon+1);
% two romberg terms
rmat(2,2:3) = srinv.^rombexpon;
rmat(3,2:3) = srinv.^(2*rombexpon);
rmat(4,2:3) = srinv.^(3*rombexpon);

% qr factorization used for the extrapolation as well
% as the uncertainty estimates
[qromb,rromb] = qr(rmat,0);

% the noise amplification is further amplified by the Romberg step.
% amp = cond(rromb);

% this does the extrapolation to a zero step size.
ne = length(der_init);
rhs = vec2mat(der_init,nexpon+2,ne - (nexpon+2));
rombcoefs = rromb\(qromb'*rhs);
der_romb = rombcoefs(1,:)';

% uncertainty estimate of derivative prediction
s = sqrt(sum((rhs - rmat*rombcoefs).^2,1));
rinv = rromb\eye(nexpon+1);
cov1 = sum(rinv.^2,2); % 1 spare dof
errest = s'*12.7062047361747*sqrt(cov1(1));

end % rombextrap


% ============================================
% subfunction - vec2mat
% ============================================
function mat = vec2mat(vec,n,m)
% forms the matrix M, such that M(i,j) = vec(i+j-1)
[i,j] = ndgrid(1:n,0:m-1);
ind = i+j;
mat = vec(ind);
if n==1
  mat = mat';
end

end % vec2mat



