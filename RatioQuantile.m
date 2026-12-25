function Y = RatioQuantile(m1,m2,s1,s2,r,cen)

% Calculate percentile 'cen' of a ratio distribution X1/X2 where
% (X1,X2)~BVN(m1,m2;s1,s2;r).
%
% s1 > 0 and s2 > 0 are the standard deviations, abs(r) < 1 the correlation.
% cen is a probability or an array of probabilities; Y has the same size
% (-Inf for cen <= 0, Inf for cen >= 1, NaN for NaN; all NaN when m1 or m2 is).

% The quantile is the root of the distribution function of the ratio
% (Hinkley 1969), which is a sum of two bivariate normal probabilities
% (see ratioCdf at the end of the file), so nothing is integrated numerically.
% The expressions below are the density of the ratio in several notations;
% RatioDraw plots it.

% my solution using erf function
% f0 = @(w) sqrt(1-r^2)*s1*s2/(2*pi*K2)*exp(-(m1-w*m2)^2/(2*K2))*...
%     (sqrt(2*pi)/(s1*s2)*sqrt(K1)*erf(sqrt(K1)/(sqrt(2)*s1*s2))+...
%     2*exp(-K1/(2*s1^2*s2^2)));
%     K1 = ((m1*s2*(w*s2-r*s1)+m2*s1*(s1-w*r*s2))^2/((1-r^2)*K2));
%     K2 = (w^2*s2^2-2*w*r*s2*s1+s1^2);
% 
% f0 = @(w) sqrt(1-r.^2).*s1.*s2./(2.*pi.*(w.^2.*s2.^2-2.*w.*r.*s2.*s1+s1.^2)).*exp(-(m1-w.*m2).^2./(2.*(w.^2.*s2.^2-2.*w.*r.*s2.*s1+s1.^2))).*...
%     (sqrt(2.*pi)./(s1.*s2).*sqrt(((m1.*s2.*(w.*s2-r.*s1)+m2.*s1.*(s1-w.*r.*s2)).^2./((1-r.^2).*(w.^2.*s2.^2-2.*w.*r.*s2.*s1+s1.^2)))).*erf(sqrt(((m1.*s2.*(w.*s2-r.*s1)+m2.*s1.*(s1-w.*r.*s2)).^2./((1-r.^2).*(w.^2.*s2.^2-2.*w.*r.*s2.*s1+s1.^2))))./(sqrt(2).*s1.*s2))+...
%     2.*exp(-((m1.*s2.*(w.*s2-r.*s1)+m2.*s1.*(s1-w.*r.*s2)).^2./((1-r.^2).*(w.^2.*s2.^2-2.*w.*r.*s2.*s1+s1.^2)))./(2.*s1.^2.*s2.^2))); 
    
% Pham-Gia et al. (2006) - very slow
% f0 = @(w) (1./(2.*pi.*s1.*s2.*(1-r.^2).^0.5) .* exp (-(s2.^2.*m1.^2 - 2.*r.*s1.*s2.*m1.*m2+m2.^2.*s1.^2)./(2.*(1-r.^2).*s1.^2.*s2.^2))) .* (2.*(1-r.^2).*s1.^2.*s2.^2) ./ (s2.^2.*w.^2-2.*r.*s1.*s2.*w+s1.^2) .* hypergeom(1,0.5,((-s2.^2.*m1.*w+r.*s1.*s2.*(m2.*w+m1)-m2.*s1.^2).^2 ./ (2.*s1.^2.*s2.^2.*(1-r.^2).*(s2.^2.*w.^2-2.*r.*s1.*s2.*w+s1.^2))));

% Shanmugalingam(1982)
% f0 = @(w) ...
% K3*K4/(sqrt(2*pi)*s1*s2*K1^3) *...
% (normcdf(K3/(sqrt(1-r^2)*K1),0,1) - normcdf(-K3/(sqrt(1-r^2)*K1),0,1)) + ...
% sqrt(1-r^2)/(pi*s1*s2*K1^2)*...
% exp(-K2/(2*(1-r^2)));

% K1 = (sqrt(w.^2./s1.^2-2.*r.*w./(s1.*s2)+1./(s2).^2));
% K2 = (m1.^2./s1.^2-2.*r.*m1.*m2./(s1.*s2)+m2.^2./s2.^2);   
% K3 = ((m1./s1-r.*m2./s2).*w./s1 + (m2./s2-r.*m1./s1).*1./s2);
% K4 = (exp(1./(2.*(1-r.^2)).*(K3.^2./K1.^2-K2)));
% 
% f0 = @(w) ...
% ((m1./s1-r.*m2./s2).*w./s1 + (m2./s2-r.*m1./s1).*1./s2).*(exp(1./(2.*(1-r.^2)).*(((m1./s1-r.*m2./s2).*w./s1 + (m2./s2-r.*m1./s1).*1./s2).^2./(sqrt(w.^2./s1.^2-2.*r.*w./(s1.*s2)+1./(s2).^2)).^2-(m1.^2./s1.^2-2.*r.*m1.*m2./(s1.*s2)+m2.^2./s2.^2))))./(sqrt(2.*pi).*s1.*s2.*(sqrt(w.^2./s1.^2-2.*r.*w./(s1.*s2)+1./(s2).^2)).^3) .*...
% (normcdf(((m1./s1-r.*m2./s2).*w./s1 + (m2./s2-r.*m1./s1).*1./s2)./(sqrt(1-r.^2).*(sqrt(w.^2./s1.^2-2.*r.*w./(s1.*s2)+1./(s2).^2))),0,1) - normcdf(-((m1./s1-r.*m2./s2).*w./s1 + (m2./s2-r.*m1./s1).*1./s2)./(sqrt(1-r.^2).*(sqrt(w.^2./s1.^2-2.*r.*w./(s1.*s2)+1./(s2).^2))),0,1)) + ...
% sqrt(1-r.^2)./(pi.*s1.*s2.*(sqrt(w.^2./s1.^2-2.*r.*w./(s1.*s2)+1./(s2).^2)).^2).*...
% exp(-(m1.^2./s1.^2 - 2.*r.*m1.*m2./(s1.*s2)+ m2.^2./s2.^2)./(2.*(1-r.^2)));

% Hinkley (1969) - same as Shanmugalingam(1982), differences in notation
% f0 = @(w) ...
%      K3*K4 / (sqrt(2*pi)*s1*s2*K1^3)*...
%      (normcdf(K3/(sqrt(1-r^2)*K1),0,1) - normcdf(-K3/(sqrt(1-r^2)*K1),0,1))+...
%      sqrt(1-r^2)/(pi*s1*s2*K1^2)*...
%      exp(-K2/(2*(1-r^2)));
% 
% K1 = (sqrt(w^2/s1^2 - 2*r*w/(s1*s2) + 1/s2^2)); % dawniej a, tak samo
% K2 = (m1^2/s1^2 - 2*r*m1*m2/(s1*s2) + m2^2/s2^2); % dawniej c, tak samo
% K3 = (m1*w/s1^2 - r*(m1+m2*w)/(s1*s2) + m2/s2^2); % dawniej b, tak samo
% K4 = (exp((K3^2 - K2*K1^2) / (2*(1-r^2)*K1^2))); % dawniej d

% The density that was integrated numerically until December 2026 (from -1e6
% to x, the equation solved with fsolve from m1/m2). A density narrower than
% about 0.1 fell between the integration nodes, so that m1/m2 itself was
% returned for every cen; for very wide densities the probability below -1e6
% was left out.
% f0 = @(w) ...
%     (m1.*w./s1.^2 - r.*(m1+m2.*w)./(s1.*s2) + m2./s2.^2).*(exp(((m1.*w./s1.^2 - r.*(m1+m2.*w)./(s1.*s2) + m2./s2.^2).^2 - (m1.^2./s1.^2 - 2.*r.*m1.*m2./(s1.*s2) + m2.^2./s2.^2).*(sqrt(w.^2./s1.^2 - 2.*r.*w./(s1.*s2) + 1./s2.^2)).^2) ./ (2.*(1-r.^2).*(sqrt(w.^2./s1.^2 - 2.*r.*w./(s1.*s2) + 1./s2.^2)).^2))) ./ (sqrt(2.*pi).*s1.*s2.*(sqrt(w.^2./s1.^2 - 2.*r.*w./(s1.*s2) + 1./s2.^2)).^3).*...
%     (normcdf((m1.*w./s1.^2 - r.*(m1+m2.*w)./(s1.*s2) + m2./s2.^2)./(sqrt(1-r.^2).*(sqrt(w.^2./s1.^2 - 2.*r.*w./(s1.*s2) + 1./s2.^2))),0,1) - normcdf(-(m1.*w./s1.^2 - r.*(m1+m2.*w)./(s1.*s2) + m2./s2.^2)./(sqrt(1-r.^2).*(sqrt(w.^2./s1.^2 - 2.*r.*w./(s1.*s2) + 1./s2.^2))),0,1))+...
%     sqrt(1-r.^2)./(pi.*s1.*s2.*(sqrt(w.^2./s1.^2 - 2.*r.*w./(s1.*s2) + 1./s2.^2)).^2).*...
%     exp(-(m1.^2./s1.^2 - 2.*r.*m1.*m2./(s1.*s2) + m2.^2./s2.^2)./(2.*(1-r.^2)));


if ~(s1 > 0 && s2 > 0 && abs(r) < 1)
    error('RatioQuantile:Input','RatioQuantile needs s1 > 0, s2 > 0 and abs(r) < 1.')
end
if isnan(m1) || isnan(m2)
    Y = NaN(size(cen));
    return
end

% The root is searched in units of s1/s2, from m1/m2 (from r*s1/s2 when the
% denominator is not different from zero and m1/m2 can be far from the bulk)
if abs(m2) >= s2
    c = m1/m2;
else
    c = r*s1/s2;
end
step = s1/s2;
tol = statset('TolFun',1e-12);
F = @(u) ratioCdf(c + step*u,m1,m2,s1,s2,r,tol);

Y = NaN(size(cen));
for i = 1:numel(cen)
    p = cen(i);
    if isnan(p)
        continue
    elseif p <= 0
        Y(i) = -Inf;
        continue
    elseif p >= 1
        Y(i) = Inf;
        continue
    end
    % bracket with F(lo) <= p <= F(hi), widened in doubling steps
    lo = 0; d = 1;
    while F(lo) > p && isfinite(lo)
        lo = lo - d; d = 2*d;
    end
    hi = 0; d = 1;
    while F(hi) < p && isfinite(hi)
        hi = hi + d; d = 2*d;
    end
    if ~isfinite(lo) || ~isfinite(hi) % beyond the range of doubles
        u = lo + hi;
    elseif lo < hi
        u = fzero(@(u) F(u) - p,[lo hi]);
    else
        u = 0;
    end
    Y(i) = c + step*u;
end


function p = ratioCdf(w,m1,m2,s1,s2,r,tol)
% P(X1/X2 <= w) = P(X1 - w*X2 <= 0, X2 > 0) + P(X1 - w*X2 >= 0, X2 < 0)
%               = P(Z <= 0) + P(X2 <= 0) - 2*P(Z <= 0, X2 <= 0), Z = X1 - w*X2
if ~isfinite(w*s2) || ~isfinite(w*m2)
    p = double(w > 0);
    return
end
sz = hypot(s1*sqrt(1 - r^2),w*s2 - r*s1); % s.d. of Z
a = (w*m2 - m1)/sz;                       % P(Z <= 0) = normcdf(a)
b = -m2/s2;                               % P(X2 <= 0) = normcdf(b)
rho = (r*s1 - w*s2)/sz;                   % correlation of Z and X2
if min(a,b) < -38 % one of the two events has probability 0 in double precision
    both = 0;
elseif a > 38
    both = normcdf(b);
elseif b > 38
    both = normcdf(a);
elseif rho >= 1
    both = normcdf(min(a,b));
elseif rho <= -1
    both = max(0,normcdf(a) + normcdf(b) - 1);
else
    both = mvncdf([a b],[0 0],[1 rho;rho 1],tol);
end
p = normcdf(a) + normcdf(b) - 2*both;

