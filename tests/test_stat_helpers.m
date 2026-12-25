function test_stat_helpers
% pv, star_sig, prop_test2, rakeWeights, RatioDeltaSE, RatioFiellerBounds,
% RatioQuantile, voung_test and waldtestx against independent computations;
% vlookup, VarNorm, norm_var and DummyVar with every form of their input.

% pv: two inputs or one two-column matrix
m = [1.96;-1;0]; s = [1;0.5;1]; ref = 2*(1-normcdf(abs(m)./s));
assert(isequal(pv(m,s),ref) && isequal(pv([m s]),ref));
try, pv(m); ok = false; catch ME, ok = contains(ME.message,'Input must include'); end
assert(ok,'pv: one column must raise the documented error.');
p = pv([1;2],[sqrt(-1);0.5]); assert(isnan(p(1)) && abs(p(2)-2*(1-normcdf(4))) < 1e-15);

% stars: *** p < 0.01, ** p < 0.05, * p < 0.10
P = [0.005;0.03;0.07;0.2;NaN];
assert(isequal(star_sig_cell(P),{'***';'** ';'*  ';'   ';'   '}) && isequal(strtrim(cellstr(star_sig(P))),strtrim(star_sig_cell(P))));

% prop_test2: Pearson chi-square test of homogeneity of the 2 x k table
rng(1); X1 = randi(3,200,1); X2 = [randi(3,150,1);3*ones(40,1)];
[~,chi2ref,pref] = crosstab([ones(200,1);2*ones(190,1)],[X1;X2]);
[h,p,chi2,df] = prop_test2(X1,X2);
assert(isscalar(chi2) && abs(chi2-chi2ref) < 1e-10 && abs(p-pref) < 1e-12 && df == 2 && h == 1);
[~,p,chi2] = prop_test2(X1',X2'); assert(abs(chi2-chi2ref) < 1e-10 && abs(p-pref) < 1e-12);
Y1 = double(rand(300,1) < 0.30); Y2 = double(rand(260,1) < 0.42);
pp = (sum(Y1)+sum(Y2))/560; z = (mean(Y1)-mean(Y2))/sqrt(pp*(1-pp)*(1/300+1/260));
[~,p,chi2,df] = prop_test2(Y1,Y2); assert(abs(chi2-z^2) < 1e-10 && abs(p-2*normcdf(-abs(z))) < 1e-12 && df == 1);
O = [sum(Y1==0) sum(Y2==0);sum(Y1==1) sum(Y2==1)]; Ex = sum(O,2)*sum(O,1)/560;
[~,~,chi2] = prop_test2(Y1,Y2,true); assert(abs(chi2-sum((abs(O(:)-Ex(:))-0.5).^2./Ex(:))) < 1e-10);
% one category only: not defined, and not a rejection
[h,p,chi2,df] = prop_test2(ones(10,1),ones(7,1)); assert(h == 0 && isnan(p) && isnan(chi2) && df == 0,'prop_test2: one category.');
% Yates' correction: not beyond |O-E| (identical samples give 0), and with two categories only
Z = [ones(50,1);zeros(50,1)]; [h,p,chi2] = prop_test2(Z,Z,true); assert(h == 0 && chi2 == 0 && p == 1,'prop_test2: correction larger than the difference.');
[txt,~,p,chi2] = evalc('prop_test2(X1,X2,true)'); assert(abs(chi2-chi2ref) < 1e-10 && abs(p-pref) < 1e-12 && contains(txt,'two categories only'),'prop_test2: correction with three categories.');

% rakeWeights: every margin matches its target, not only the last one
rng(2); N = 500; v = cell(1,3);
v{1} = randi(3,N,1); v{2} = double(rand(N,1) < 0.15+0.2*v{1})+1; v{3} = double(rand(N,1) < 0.3+0.2*(v{2}-1))+1;
t = {[0.5;0.3;0.2],[0.35;0.65],[0.6;0.4]};
[~,w] = evalc('rakeWeights({v{1},t{1};v{2},t{2};v{3},t{3}},N)');
assert(abs(mean(w)-1) < 1e-12 && all(w > 0));
for k = 1:3, assert(max(abs(accumarray(v{k},w)/N-t{k})) < 1e-5,'rakeWeights: margin %d does not match.',k); end
[~,w] = evalc('rakeWeights({v{1},t{1}},N)'); assert(max(abs(accumarray(v{1},w)/N-t{1})) < 1e-12);

% RatioDeltaSE and RatioFiellerBounds: numerator N(B), denominator D(B)
num = {@(b) b(1),@(b) b(1),@(b) exp(b(1)),@(b) exp(b(1)+b(2)^2/2),@(b) exp(b(1)+b(2)^2/2)};
den = {@(b) b(2),@(b) exp(b(2)),@(b) exp(b(2)),@(b) b(3),@(b) exp(b(3))};
V2 = [0.09 0.01;0.01 0.04]; V3 = [0.04 0.015 0.006;0.015 0.09 -0.012;0.006 -0.012 0.0225];
V3a = V3; V3a(3,3) = 1; V3b = V3; V3b(3,3) = 0.04;
cases = {0,[1.2;-0.9],V2; 0,[1.2;-0.1],V2; 1,[1.2;0.3],V2; 2,[0.2;0.3],V2; ...
    3,[0.8;0.6;-1.5],V3; 3,[0.8;-0.6;-1.5],V3; 3,[0.8;0.6;-5],V3a; 3,[0.8;0.6;-0.1],V3b; ...
    4,[0.8;0.6;0.4],V3; 4,[0.8;-0.6;0.4],V3};
z = norminv(0.975);
for i = 1:size(cases,1)
    c = cases{i,1}; b = cases{i,2}; V = cases{i,3};
    Nf = num{c+1}; Df = den{c+1}; gN = gradient_(Nf,b); gD = gradient_(Df,b);
    % delta method for N/D
    g = gN/Df(b)-Nf(b)*gD/Df(b)^2; se = sqrt(g'*V*g);
    assert(abs(RatioDeltaSE(b,V,c)-se) < 1e-7*se,'RatioDeltaSE: case %d, row %d.',c,i);
    % Fieller: {rho: (N-rho*D)^2 <= z^2*Var(N-rho*D)} = {qa*rho^2+qb*rho+qc <= 0}
    qa = Df(b)^2-z^2*(gD'*V*gD); qb = -2*(Nf(b)*Df(b)-z^2*(gN'*V*gD)); qc = Nf(b)^2-z^2*(gN'*V*gN);
    r = sort((-qb+[-1 1]*sqrt(qb^2-4*qa*qc))/(2*qa));
    if c < 3
        [a1,a2,a3,a4] = RatioFiellerBounds(b(1),b(2),sqrt(V(1,1)),sqrt(V(2,2)),V(1,2)/sqrt(V(1,1)*V(2,2)),c);
    else
        [a1,a2,a3,a4] = RatioFiellerBounds(b,V,c);
    end
    assert(isreal(r) && all(abs([a2 a3]-r) < 1e-6*max(1,abs(r))),'RatioFiellerBounds: roots, case %d, row %d.',c,i);
    if qa > 0 % bounded interval [a2,a3]
        assert(isnan(a1) && isnan(a4),'RatioFiellerBounds: case %d, row %d is bounded.',c,i);
    else % (-Inf,a2] and [a3,Inf)
        assert(a1 == -Inf && a4 == Inf,'RatioFiellerBounds: case %d, row %d is unbounded.',c,i);
    end
end

% RatioQuantile: with both means 0 the ratio is Cauchy with location r*s1/s2 and
% scale s1/s2*sqrt(1-r^2); with a denominator far from zero (here 30 s.d.) the 2.5%
% and 97.5% quantiles are the Fieller bounds and the median is m1/m2, in any units
pr = [0.025 0.3;0.5 0.975]; q = RatioQuantile(0,0,3,2,0.5,pr);
assert(isequal(size(q),[2 2]) && max(abs(q-(0.75+1.5*sqrt(0.75)*tan(pi*(pr-0.5)))),[],'all') < 1e-9,'RatioQuantile: Cauchy case.');
for k = [1e-4 1 1e4]
    [~,a2,a3] = RatioFiellerBounds(1.2*k,3,0.3*k,0.1,0.4); q = RatioQuantile(1.2*k,3,0.3*k,0.1,0.4,[0.025 0.5 0.975]);
    assert(max(abs(q-[a2 0.4*k a3])) < 1e-9*k,'RatioQuantile: ratio in units of %g.',k);
end
q = RatioQuantile(1,2,0.5,0.5,0.3,[0 1 NaN]); assert(q(1) == -Inf && q(2) == Inf && isnan(q(3)));
try, RatioQuantile(1,2,0.5,0.5,1,0.5); ok = false; catch ME, ok = strcmp(ME.identifier,'RatioQuantile:Input'); end
assert(ok,'RatioQuantile: r = 1 must raise RatioQuantile:Input.');

% a NaN among the inputs, such as a standard error that is not available: the result is not defined
bad = {{1.2,0.9,0.3,NaN,0},{1.2,NaN,0.3,0.2,0},{1.2,0.1,NaN,0.2,0},{NaN,0.1,0.3,0.2,0},{1.2,0.1,0.3,0.2,NaN},{1.2,0.9,0.3,NaN,0,1},{1.2,0.9,0.3,NaN,0,2}, ...
    {[0.8;0.6;-1.5],diag([0.04 0.09 NaN])},{[0.8;0.6;0.4],diag([0.04 0.09 NaN]),4}};
for i = 1:numel(bad)
    [a1,a2,a3,a4] = RatioFiellerBounds(bad{i}{:});
    assert(all(isnan([a1 a2 a3 a4])),'RatioFiellerBounds: input %d with NaN gives [%g %g %g %g].',i,a1,a2,a3,a4);
end
[a1,a2,a3,a4] = RatioFiellerBounds(0.2,0.1,0.3,0.2,0); assert(isequaln([a1 a2 a3 a4],[-Inf NaN NaN Inf]),'RatioFiellerBounds: the whole real line.');
for b = [1 NaN NaN;NaN 0.1 NaN]
    q = RatioQuantile(b(1),b(2),0.5,0.4,0.3,[0.025;0.975]); assert(isequal(size(q),[2 1]) && all(isnan(q)),'RatioQuantile: means %g and %g.',b(1),b(2));
end

% voung_test: columns or rows of individual log-likelihoods
rng(3); L1 = -1+0.3*randn(400,1); L2 = -1.05+0.3*randn(400,1); d = L1-L2;
ref = (sum(d)-(5-3)/2*log(400))/(sqrt(400)*std(d));
[~,T] = evalc('voung_test(L1,L2,5,3)'); assert(abs(T(1)-ref) < 1e-12 && abs(T(2)-2*normcdf(-abs(ref))) < 1e-12);
[~,T] = evalc('voung_test(L1'',L2'',5,3)'); assert(numel(T) == 2 && abs(T(1)-ref) < 1e-12);

% waldtestx: linear restrictions, hess is the inverse of the covariance matrix
Vb = [0.04 0.01 0;0.01 0.09 0.02;0 0.02 0.16]; bh = [1;2.4;3.5]; R = [1 -1 0;0 0 1]; hh = R*bh-[0;3];
[W,p,dF] = waldtestx(@(b) [b(1)-b(2);b(3)-3],bh,inv(Vb));
assert(abs(W-hh'*((R*Vb*R')\hh)) < 1e-8 && abs(p-(1-chi2cdf(W,2))) < 1e-12 && dF == 2);

% vlookup: one row for every identifier, given as a column or a row, NaN where it is not found
id = [101;102;103;104]; tab = [10 0;20 1;30 1;40 0];
for t = {[102;999;104],[102 999 104]}
    assert(isequaln(vlookup(t{1},id,tab),[20 1;NaN NaN;40 0]),'vlookup: identifiers of size %s.',mat2str(size(t{1})));
end
assert(isequaln(vlookup([102 104 999],id,tab),[20 1;40 0;NaN NaN]),'vlookup: the last identifier of a row is not found.');

% VarNorm, norm_var: integer classes are not rounded, single stays single
x = [31;44;58;67;23]; z = (x-mean(x))/std(x); u = (x-min(x))/(max(x)-min(x));
for c = {'uint8','int32','int64','double'}
    y = cast(x,c{1});
    assert(max(abs(double([VarNorm(y);norm_var(y);norm_var(y,1)])-[z;z;u])) < 1e-12,'VarNorm, norm_var: class %s.',c{1});
end
assert(isa(VarNorm(single(x)),'single') && isa(norm_var(single(x)),'single'));

% DummyVar: a cell array of texts is one grouping variable, like a string array; other cell arrays hold several
g = {'low';'mid';'low';'top'}; D = double(string(g) == ["low" "mid" "top"]);
for t = {g,g',string(g),categorical(g),{g}}
    assert(isequal(DummyVar(t{1}),D),'DummyVar: texts of class %s, size %s.',class(t{1}),mat2str(size(t{1})));
end
assert(isequal(DummyVar({'rural';'urban area';'rural'},1),[0;1;0]),'DummyVar: texts of different length, ColumnSkip.');
assert(isequal(DummyVar({[1;2;1;1],g}),[1 0 1 0 0;0 1 0 1 0;1 0 1 0 0;1 0 0 0 1]) && isequal(DummyVar({['F';'M';'F'],['a';'b';'b']}),[1 0 1 0;0 1 0 1;1 0 0 1]),'DummyVar: several grouping variables.');

fprintf('STAT_HELPERS_TESTS_PASS\n');
end

function g = gradient_(f,b)
g = zeros(numel(b),1);
for k = 1:numel(b)
    h = 1e-6*max(1,abs(b(k))); bp = b; bm = b; bp(k) = bp(k)+h; bm(k) = bm(k)-h;
    g(k) = (f(bp)-f(bm))/(2*h);
end
end
