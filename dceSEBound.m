function [D,TailRows] = dceSEBound(Results,EstimOpt,W,label,Xstr,share)
%DCESEBOUND Are the standard errors larger than the smallest possible ones?
%
% Syntax:   [D,TailRows] = dceSEBound(Results,EstimOpt,W,label)
%           [D,TailRows] = dceSEBound(Results,EstimOpt,W,label,Xstr)
%           [D,TailRows] = dceSEBound(Results,EstimOpt,W,label,[],share)
%
% Inputs:
%    Results  - the module's Results: bhat and ihess, the inverse of the observed
%               Hessian (before a robust sandwich replaces it)
%    EstimOpt - the module's EstimOpt
%    W        - the weights of the respondents, [] or 1 for an unweighted model
%    label    - 'MXL', 'GMXL', 'LCMXL', 'HMXL', 'HMNL' or 'MIMIC', possibly followed
%               by more words, e.g. 'HMXL IS'
%    Xstr     - (hybrid models) respondents x covariates of the structural equations
%    share    - (LCMXL) mean probability of every class
%
% The mean of a normal coefficient with standard deviation s cannot be known better
% from the choices of N respondents than from their N coefficients themselves:
%     SE(mean) >= s/sqrt(N).
% The exact observed information obeys this at any point: it is the information of
% the complete data, N/s^2, minus the variance of the complete-data score given the
% choices (Louis, 1982). The same holds for the mean of the logarithm of a lognormal
% coefficient and for the coefficients of a structural equation. A smaller standard
% error is therefore an error of the simulation: the draws are too few for the
% likelihood of some respondents, the simulated function is rough, and its curvature
% is that of a bump at which the optimizer stopped. The estimates can then be one of
% many local maxima as well.
%
% D: Ratio (SE divided by its bound), Bound and Name of every parameter checked,
% MinRatio, NBelow (number below the bound, with a tolerance of 3 percent, or of 10
% percent where the bound is an approximation: GMXL, LCMXL and structural equations).
% The function changes nothing; with NBelow > 0 it gives the warning
% dceSEBound:TooSmall. HessEstFix 1 and 2 (BHHH) are not checked.

if nargin < 5, Xstr = []; end
if nargin < 6, share = []; end
D = struct('label',label,'Ratio',[],'Bound',[],'Name',{{}},'MinRatio',NaN,'NBelow',0,'Note','');
TailRows = cell(0,2);
model = strtok(label);
if ismember(optField(EstimOpt,'HessEstFix',5),[1 2])
    D.Note = 'not checked: the standard errors are BHHH';
    return
end
try
    b = Results.bhat(:);
    V = full(Results.ihess); V = diag(V); V(~isfinite(V) | V <= 0) = NaN;
    se = sqrt(V);
    if numel(se) ~= numel(b), D.Note = 'not checked: no covariance matrix of all parameters'; return, end
    held = optField(EstimOpt,'BActive',ones(numel(b),1)); held = held(:) == 0;
    se(held) = NaN;
    N = optField(EstimOpt,'NP',NaN);
    if nargin >= 3 && ~isempty(W) && ~isscalar(W), N = sum(W(:)); end
    [position,bound,tolerance,name] = deal([],[],[],{});
    if ismember(model,{'MXL','GMXL','HMXL','LCMXL'})
        [position,bound,name] = tasteBounds(b,held,EstimOpt,model,N,share);
        tolerance = .03+.07*ismember(model,{'GMXL','LCMXL'})*ones(size(bound));
    end
    if ismember(model,{'HMXL','HMNL','MIMIC'}) && ~isempty(Xstr) && optField(EstimOpt,'FullCov',0) < 2
        [p,s,n] = structuralBounds(b,held,EstimOpt,Xstr,W);
        position = [position;p]; bound = [bound;s]; name = [name;n]; tolerance = [tolerance;.1*ones(size(s))];
    end
    ok = isfinite(se(position)) & bound > 0 & isfinite(bound);
    D.Bound = bound(ok); D.Name = name(ok); D.Ratio = se(position(ok))./bound(ok); tolerance = tolerance(ok);
    if isempty(D.Ratio), return, end
    [D.MinRatio,worst] = min(D.Ratio);
    below = D.Ratio < 1-tolerance; D.NBelow = nnz(below);
    text = sprintf('min %.2f (%s)',D.MinRatio,D.Name{worst});
    if D.NBelow > 0, text = sprintf('%s - %d of %d below 1: these standard errors are not valid',text,D.NBelow,numel(D.Ratio)); end
    TailRows = {'SE / smallest possible',text};
    if D.NBelow > 0
        shown = D.Name(below); if numel(shown) > 4, shown = [shown(1:4);{'...'}]; end
        advice = 'Use more draws (EstimOpt.NRep)';
        if strcmp(label,'HMXL') || strcmp(label,'MXL'), advice = [advice,' or importance sampling (EstimOpt.ImportanceSampling)']; end
        if ~strcmp(label,model), advice = 'Use more draws (EstimOpt.ISNRep, ISNRepMax)'; end
        warning('dceSEBound:TooSmall',['%s: %d standard error(s) are smaller than possible with this number of respondents, down to %.2f of SD/sqrt(N) or its equivalent (%s). ', ...
            'The draws are too few for this model: its standard errors and significance stars are not valid, and it may be at a false local maximum. %s; see DRAWS.md.'], ...
            label,D.NBelow,D.MinRatio,strjoin(shown,', '),advice);
    end
catch ME
    D.Note = ['the check failed: ',ME.message];
end
end

function [position,bound,name] = tasteBounds(b,held,E,model,N,share)
% means of normal and lognormal coefficients (also of the normal behind a censored one)
K = E.NVarA; C = 1;
if strcmp(model,'LCMXL'), C = E.NClass; end
Dist = E.Dist; if isscalar(Dist), Dist = Dist*ones(K,C); end
Dist = reshape(Dist,K,C);
labels = cellstr(string(E.NamesA(:)));
position = (1:K*C)'; bound = NaN(K*C,1); name = cell(K*C,1);
full_ = optField(E,'FullCov',0);
for c = 1:C
    in = (c-1)*K+(1:K)';
    if full_ == 0
        Omega = diag(b(C*K+in).^2);
    else
        q = K*(K+1)/2; L = zeros(K);
        if full_ == 1
            L(tril(true(K))) = b(C*K+(c-1)*q+(1:q));
            Omega = L*L';
        else % HMXL with correlated latent variables: what is left when they are known
            J = K+E.NLatent; mask = tril(true(J)); mask(sub2ind([J J],K+1:J,K+1:J)) = false;
            A = eye(J); A(1:K,1:K) = 0; A(mask) = b(K+(1:nnz(mask)));
            S = A*A'; Omega = S(1:K,1:K)-S(1:K,K+1:J)*(S(K+1:J,K+1:J)\S(K+1:J,1:K));
        end
    end
    fixed = held(in); % with some means held the others are known better if they are correlated
    if any(fixed)
        Omega(~fixed,~fixed) = Omega(~fixed,~fixed)-Omega(~fixed,fixed)*pinv(Omega(fixed,fixed))*Omega(fixed,~fixed);
    end
    n = N; if C > 1, if numel(share) == C, n = N*share(c); else, n = NaN; end, end
    s = sqrt(max(diag(Omega),0)/n);
    if strcmp(model,'GMXL') % the scale of a respondent multiplies the mean, and the random part to the extent of 1-gamma
        if isfield(E,'Gamma0') && (E.Gamma0 == 0 || E.Gamma0 == 1), gamma = E.Gamma0; tau = exp(b(end)); else, gamma = 1/(1+exp(-b(end))); tau = exp(b(end-1)); end
        scale = exp(-tau^2/2-tau*sqrt(2)*erfcinv(2*((1:2000)'-.5)/2000));
        s(Dist(:,c) == 0) = s(Dist(:,c) == 0)/sqrt(mean((scale./(gamma+(1-gamma)*scale)).^2));
    end
    s(~ismember(Dist(:,c),[0 1 2])) = NaN;
    bound(in) = s; name(in) = strcat({'mean of '},strtrim(labels));
    if C > 1, name(in) = strcat(name(in),sprintf(' in class %d',c)); end
end
end

function [position,bound,name] = structuralBounds(b,held,E,X,W)
% Coefficients g of a latent variable z = (x*g+e-mean)/s, s^2 = 1+var(x*g), if z were observed.
D = E.NVarStr; L = E.NLatent; first = numel(b)-E.NVarMea-E.NVarcut-D*L;
position = first+(1:D*L)'; bound = NaN(D*L,1); name = cell(D*L,1);
X = X-mean(X,1); C = X'*X/max(1,size(X,1)-1); if isempty(W), W = 1; end
labels = cellstr(string(E.NamesStr(:))); latent = cellstr(string(E.NamesLV(:)));
for l = 1:L
    in = first+(l-1)*D+(1:D)'; g = b(in); a = C*g/(1+g'*C*g);
    R = X-(X*g).*a';
    I = (R.*W)'*R+2*sum(W.*ones(size(X,1),1))*(a*a');
    free = ~held(in) & diag(C) > 0; s = NaN(D,1);
    if any(free) && rcond(I(free,free)) > eps, s(free) = sqrt(diag(inv(I(free,free)))); end
    bound((l-1)*D+(1:D)) = s;
    name((l-1)*D+(1:D)) = strcat({[strtrim(latent{l}),' on ']},strtrim(labels));
end
end

function v = optField(S,name,default)
if isstruct(S) && isfield(S,name) && ~isempty(S.(name)), v = S.(name); else, v = default; end
end
