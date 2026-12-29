function test_se_bound
% dceSEBound: the smallest possible standard errors, for parameters and covariance matrices given
% by hand (DCE is not needed).
% - MXL with independent and correlated coefficients, a held mean, weights, a distribution without a bound.
% - LCMXL: the respondents of a class are its mean probability times N.
% - GMXL: the bound of the mean when the scale of every respondent is known, against its information by simulation.
% - Structural equations of the hybrid models: against the information of the density of an observed latent variable.
% - A standard error below its bound gives the warning and the row of the table; BHHH standard errors are not checked.
warnings = warning; restore = onCleanup(@() warning(warnings)); %#ok<NASGU>
warning('off','dceSEBound:TooSmall'); state = rng; back = onCleanup(@() rng(state)); %#ok<NASGU>
N = 200; names = {'a','b','c'};

% independent coefficients: SD/sqrt(N)
E = struct('NP',N,'NVarA',3,'FullCov',0,'Dist',[0 1 3],'NamesA',{names},'HessEstFix',5,'BActive',ones(1,6));
b = [1;2;3;-4;.5;2]; se = [.3;.03;.01;.1;.1;.1]; lastwarn('');
[D,rows] = dceSEBound(results(b,se),E,1,'MXL'); [~,id] = lastwarn;
assert(isequal(D.Name(:)',{'mean of a','mean of b'}) && max(abs(D.Bound-[4;.5]/sqrt(N))) < 1e-12 && max(abs(D.Ratio-se(1:2)./([4;.5]/sqrt(N)))) < 1e-12);
assert(D.NBelow == 1 && strcmp(id,'dceSEBound:TooSmall') && strcmp(rows{1},'SE / smallest possible') && contains(rows{2},'mean of b') && contains(rows{2},'not valid'));
lastwarn(''); [D,rows] = dceSEBound(results(b,10*se),E,1,'MXL'); [~,id] = lastwarn;
assert(D.NBelow == 0 && isempty(id) && ~contains(rows{2},'not valid'));
D = dceSEBound(results(b,se),E,4*ones(N,1),'MXL'); assert(max(abs(D.Bound-[4;.5]/sqrt(4*N))) < 1e-12);
E.BActive(1) = 0; D = dceSEBound(results(b,se),E,1,'MXL'); assert(isequal(D.Name(:)',{'mean of b'})); E.BActive(1) = 1;
E.HessEstFix = 1; [D,rows] = dceSEBound(results(b,se),E,1,'MXL'); assert(isempty(D.Ratio) && isempty(rows) && ~isempty(D.Note)); E.HessEstFix = 5;

% correlated coefficients: the SD of the coefficient; with the mean of another one held, the SD that is left when that coefficient is known
L = [1 0 0;.8 .6 0;-.5 .3 2]; O = L*L'; E.FullCov = 1; E.Dist = [0 0 0]; E.BActive = ones(1,9); b = [1;2;3;L(tril(true(3)))]; se = ones(9,1);
D = dceSEBound(results(b,se),E,1,'MXL'); assert(max(abs(D.Bound-sqrt(diag(O)/N))) < 1e-12);
E.BActive(1) = 0; D = dceSEBound(results(b,se),E,1,'MXL'); left = O(2:3,2:3)-O(2:3,1)*O(1,2:3)/O(1,1); assert(max(abs(D.Bound-sqrt(diag(left)/N))) < 1e-12);

% latent classes
C = struct('NP',N,'NVarA',2,'NClass',2,'FullCov',0,'Dist',[0 0 1 0],'NamesA',{names(1:2)},'BActive',ones(1,9));
D = dceSEBound(results([1:4,1 2 3 4,0]',ones(9,1)),C,1,'LCMXL',[],[.25 .75]);
assert(max(abs(D.Bound-[1;2;3;4]./sqrt(N*[.25;.25;.75;.75]))) < 1e-12 && strcmp(D.Name{3},'mean of a in class 2'));

% generalized mixed logit: b_n = s_n*b + (gamma+(1-gamma)*s_n)*SD*e_n, s_n = exp(-tau^2/2+tau*w_n)
tau = .6; gamma = .3; G = struct('NP',N,'NVarA',1,'FullCov',0,'Dist',0,'NamesA',{{'a'}},'BActive',ones(1,4));
D = dceSEBound(results([1;2;log(tau);log(gamma/(1-gamma))],ones(4,1)),G,1,'GMXL');
rng(1); s = exp(-tau^2/2+tau*randn(2e6,1)); information = N*mean((s./((gamma+(1-gamma)*s)*2)).^2);
assert(abs(D.Bound*sqrt(information)-1) < .01,'GMXL: bound %.4f, by simulation %.4f.',D.Bound,1/sqrt(information));

% structural equations: log density of z = (x*g+e-m)/s, m = mean(x*g), s^2 = 1+var(x*g), at the coefficients g
rng(2); X = randn(N,3)*[1 .5 0;0 1 .3;0 0 1]+[1 2 3]; W = .5+rand(N,1); g = [.7;-.4;.2]; H = zeros(3); h = 1e-4;
for i = 1:3, for j = 1:3, u = zeros(3,1); u(i) = h; v = zeros(3,1); v(j) = h; H(i,j) = -(value(u+v)-value(u-v)-value(v-u)+value(-u-v))/(4*h^2); end, end
S = struct('NP',N,'NLatent',1,'NVarStr',3,'NVarMea',2,'NVarcut',1,'FullCov',0,'NamesStr',{names},'NamesLV',{{'z'}},'BActive',ones(1,6));
D = dceSEBound(results([g;1;1;1],ones(6,1)),S,W,'MIMIC',X); smallest = sqrt(diag(inv(H)));
assert(isequal(D.Name(:)',{'z on a','z on b','z on c'}) && max(abs(D.Bound./smallest-1)) < .01,'Structural equation: bounds %s, from the density %s.',mat2str(D.Bound',4),mat2str(smallest',4));
fprintf('SE_BOUND_PASS\n');

    function e = value(d) % expectation over e of the log density at g+d when the latent variable was made with g
        c = g+d; z0 = X*g-mean(X*g); s0 = sqrt(1+var(X*g)); z1 = X*c-mean(X*c); s1 = sqrt(1+var(X*c));
        e = sum(W.*(log(s1)-.5*((s1/s0*z0-z1).^2+(s1/s0)^2)));
    end
end

function R = results(b,se)
R = struct('bhat',b(:),'ihess',diag(se(:).^2));
end
