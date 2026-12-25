function test_derivest_saturation
% derivest (used by gradest and hessian) and jacobianest of DERIVESTsuite
% evaluate the function at up to 100 times the parameter away from it. A
% function with a floor or a limit - log(max(p,eps)), or the likelihood of
% a mixture in which one class stops contributing - has the same value on
% both sides there. The central differences of such steps are exactly 0,
% their Romberg estimate is 0 with a predicted error of 0, and it used to be
% returned: scores of exactly 0 from jacobianest (BHHH, HessEstFix = 2) and
% mixed second derivatives of exactly 0 from hessian (HessEstFix = 3,
% standard errors as if the parameters were not correlated). The steps at
% which the function is saturated are now left out. Needs no toolbox.

%% 1. one variable, a quadratic with a floor
g = @(x) -400*(x-1).^2 + 3*x;
% (a) on the slope: 0, 5, 6, 7 and 9 of the largest steps are flat on both sides
x0 = 1.2; d1 = -800*(x0-1)+3;
steps = x0*100*2.0000001.^(0:-1:-25);
for nflat = [0 5 6 7 8 10 12]
    if nflat == 0, flo = -Inf; else, flo = (g(x0+steps(nflat))+g(x0+steps(nflat+1)))/2; end
    f = @(x) max(g(x),flo);
    [d,~,del] = derivest(f,x0,'deriv',1,'vectorized','yes','methodorder',2);
    dn = derivest(f,x0,'deriv',1,'vectorized','no','methodorder',2);
    dj = jacobianest(f,x0);
    d2 = derivest(f,x0,'deriv',2);
    assert(abs(d-d1) < 1e-6*abs(d1) && isequal(d,dn) && abs(dj-d1) < 1e-6*abs(d1) && abs(d2+800) < 1e-4, ...
        'Floor %g: derivest %g, jacobianest %g instead of %g; second derivative %g instead of -800.',flo,d,dj,d1,d2);
    assert(del < 20*x0,'Floor %g: derivest reports the step %g, which is in the flat part.',flo,del);
end
% (b) close to a maximum: 8, 12, 16 and 20 of the 26 steps are flat on both sides
x0 = 1.2; d1 = 1e-5;
g = @(x) -(x-x0).^2 + d1*(x-x0);
steps = x0*100*2.0000001.^(0:-1:-25);
for nflat = [8 12 16 20]
    flo = -steps(nflat)*steps(nflat+1);
    f = @(x) max(g(x),flo);
    assert(sum(cumprod(double(f(x0+steps) == f(x0-steps)))) == nflat);
    d = derivest(f,x0,'deriv',1,'vectorized','yes','methodorder',2);
    dj = jacobianest(f,x0);
    assert(abs(d-d1) < 1e-6*abs(d1) && abs(dj-d1) < 1e-6*abs(d1),'%d flat steps: derivest %g, jacobianest %g instead of %g.',nflat,d,dj,d1);
end
% (c) the same value on both sides at every step: an even or a constant function stays as it was
assert(derivest(@(x) cos(x),0,'deriv',1,'methodorder',2) == 0 && derivest(@(x) 5+0*x,2,'deriv',1,'methodorder',2) == 0);
Jc = jacobianest(@(x) [cos(x(1)); x(1)^2+x(2); 7],[0 2]);
assert(max(max(abs(Jc-[0 0; 0 1; 0 0]))) < 1e-10);

%% 2. a regression with normal errors, log-likelihood with a floor on the density
rng(3); n = 200; x = 2 + rand(n,1); y = 20 - 3*x + randn(n,1);
th = ([ones(n,1),x]\y)';
llobs = @(t,flo) log(max(exp(-(y-t(1)-t(2)*x).^2/2)/sqrt(2*pi),flo));
res = y - th(1) - th(2)*x;
Htrue = [n, sum(x); sum(x), sum(x.^2)];
Strue = -[res, res.*x];
for flo = [0 eps realmin]
    H = hessian(@(t) -sum(llobs(t,flo)),th);
    J = jacobianest(@(t) -llobs(t,flo),th);
    % with a floor the steps of the mixed difference can reach it for some observations: accuracy about 1e-5 instead of 1e-9
    assert(max(abs(H(:)-Htrue(:))./abs(Htrue(:))) < 1e-9 + 1e-4*(flo > 0), ...
        'Floor %g: hessian returns [%g %g; %g %g] instead of [%g %g; %g %g].',flo,H(1,1),H(1,2),H(2,1),H(2,2),Htrue(1,1),Htrue(1,2),Htrue(2,1),Htrue(2,2));
    assert(max(abs(J(:)-Strue(:))) < 1e-6,'Floor %g: %d of %d scores of jacobianest are wrong, %d are exactly 0.',flo,sum(abs(J(:)-Strue(:)) >= 1e-6),numel(J),sum(J(:) == 0));
end
% with the third argument of jacobianest (BActive)
J = jacobianest(@(t) -llobs(t,eps),th,[0 1]);
assert(all(J(:,1) == 0) && max(abs(J(:,2)-Strue(:,2))) < 1e-6);

%% 3. a mixture of two logit classes, no floor: scores of each respondent against the formula
rng(9); NP = 300; T = 8; X = randn(NP,T,2); cls = rand(NP,1) < 0.45;
b = [1.4 -0.6 -1.1 2.0 -0.2]; % class 1, class 2, logit of the share of class 1
V = X(:,:,1).*(cls*b(1)+(~cls)*b(3)) + X(:,:,2).*(cls*b(2)+(~cls)*b(4));
Y = rand(NP,T) < 1./(1+exp(-V));
Pc = @(b1,b2) 1./(1+exp(-(X(:,:,1)*b1+X(:,:,2)*b2)));
Lc = @(b1,b2) prod(Y.*Pc(b1,b2) + (1-Y).*(1-Pc(b1,b2)),2);
f = @(b) -log(Lc(b(1),b(2))./(1+exp(-b(5))) + Lc(b(3),b(4))./(1+exp(b(5))));
p = 1/(1+exp(-b(5))); L1 = Lc(b(1),b(2)); L2 = Lc(b(3),b(4)); mix = p*L1 + (1-p)*L2;
d1 = [sum((Y-Pc(b(1),b(2))).*X(:,:,1),2), sum((Y-Pc(b(1),b(2))).*X(:,:,2),2)];
d2 = [sum((Y-Pc(b(3),b(4))).*X(:,:,1),2), sum((Y-Pc(b(3),b(4))).*X(:,:,2),2)];
S = -[p*L1.*d1./mix, (1-p)*L2.*d2./mix, p*(1-p)*(L1-L2)./mix];
J = jacobianest(f,b);
assert(max(abs(J(:)-S(:))) < 1e-6,'Mixture: %d of %d scores of jacobianest are wrong (largest error %g), %d are exactly 0.',sum(abs(J(:)-S(:)) >= 1e-6),numel(J),max(abs(J(:)-S(:))),sum(J(:) == 0));

%% 4. smooth functions: the accuracy of the suite as it was
rb = @(x) 100*(x(2)-x(1)^2)^2 + (1-x(1))^2 + exp(0.3*x(3))*x(1) - log(1+x(3)^2)*x(2);
xs = [0.7 1.3 -0.4];
Ht = [1200*xs(1)^2-400*xs(2)+2, -400*xs(1), 0.3*exp(0.3*xs(3)); -400*xs(1), 200, -2*xs(3)/(1+xs(3)^2); ...
    0.3*exp(0.3*xs(3)), -2*xs(3)/(1+xs(3)^2), 0.09*exp(0.3*xs(3))*xs(1)-xs(2)*(2-2*xs(3)^2)/(1+xs(3)^2)^2];
gt = [-400*xs(1)*(xs(2)-xs(1)^2)-2*(1-xs(1))+exp(0.3*xs(3)), 200*(xs(2)-xs(1)^2)-log(1+xs(3)^2), 0.3*exp(0.3*xs(3))*xs(1)-2*xs(3)*xs(2)/(1+xs(3)^2)];
assert(max(max(abs(hessian(rb,xs)-Ht))) < 1e-7 && max(abs(gradest(rb,xs)-gt)) < 1e-9);
xd = (0:.1:1)'; c = [1.2 1.8 0.7];
Jt = [ones(11,1), exp(c(3)*xd), c(2)*xd.*exp(c(3)*xd)];
assert(max(max(abs(jacobianest(@(c) c(1)+c(2)*exp(c(3)*xd),c)-Jt))) < 1e-9);
assert(abs(derivest(@(x) exp(x),1)-exp(1)) < 1e-12 && abs(derivest(@(x) sin(x).*x.^2,2,'deriv',2)-(2*sin(2)+8*cos(2)-4*sin(2))) < 1e-9);

%% 5. NaN or Inf at the largest steps, the floor at the next ones; second derivative with a floor
x0 = 1.2; d1 = -800*(x0-1)+3;
for far = [NaN -Inf Inf]
    f = @(x) outside(max(-400*(x-1).^2+3*x,-1000),abs(x-x0) > 30,far); % the two largest of the 26 steps are not finite, the next four are flat
    d = derivest(f,x0,'deriv',1,'vectorized','no','methodorder',2);
    dj = jacobianest(f,x0);
    assert(abs(d-d1) < 1e-6*abs(d1) && abs(dj-d1) < 1e-6*abs(d1),'%g outside the flat part: derivest %g, jacobianest %g instead of %g.',far,d,dj,d1);
end
f = @(x) max(-(x-2020).^2/(2*0.05^2),-35)-1e5; % 40000 standard deviations from 0
d2 = derivest(f,2020,'deriv',2,'vectorized','no');
assert(abs(d2+400) < 1e-4,'Second derivative of a function with a floor: %g instead of -400.',d2);

%% 6. a normal regression with a constant and a slope that are large relative to the noise. The steps found for the
% first derivatives, at which nearly all observations are at the floor, must not be used for the mixed derivatives
for seed = [7 19 24 34 49]
    rng(seed); n = 40; x = randn(n,1); y = 2000 + 300*x + randn(n,1); X = [ones(n,1),x];
    b = X\y; e = y - X*b; s = sqrt(mean(e.^2)); th = [b;log(s)];
    Ht = [X'*X/s^2, 2*X'*e/s^2; 2*e'*X/s^2, 2*sum(e.^2)/s^2]; se = sqrt(diag(inv(Ht)));
    for flo = [0 eps realmin]
        H = hessian(@(t) -sum(log(max(exp(-((y-X*t(1:2))/exp(t(3))).^2/2)/sqrt(2*pi)/exp(t(3)),flo))),th);
        assert(max(abs(sqrt(diag(inv(H)))./se-1)) < 1e-6,'Regression, data set %d, floor %g: standard errors %s instead of %s.',seed,flo,mat2str(sqrt(diag(inv(H)))',4),mat2str(se',4));
    end
end

fprintf('DERIVEST_SATURATION_TESTS_PASS\n');
end

function y = outside(y,where,value)
y(where) = value;
end
