function D = checkDCESeparation(INPUT,EstimOpt)
% Fast pre-estimation diagnostics for obvious DCE separation/non-identification.

D = struct('Messages',{{}},'NMessages',0);

maxLevels = optNumber(EstimOpt,'SeparationMaxLevels',20);
maxPrint = optNumber(EstimOpt,'SeparationMaxWarnings',40);
showOutput = optNumber(EstimOpt,'Display',1) ~= 0;
checkLinear = optNumber(EstimOpt,'CheckLinearSeparation',1) ~= 0;
tol = optNumber(EstimOpt,'SeparationTol',1e-8);
hasLinprog = exist('linprog','file') == 2;
if checkLinear && ~hasLinprog
    D = addIssue(D,'Linear separation LP test skipped because linprog is not available.');
end

Y = INPUT.Y(:);
validChoice = isfinite(Y);
if isfield(INPUT,'MissingInd') && ~isempty(INPUT.MissingInd)
    validChoice = validChoice & INPUT.MissingInd(:) == 0;
end
utilityX = [];
utilityNames = {};

if isfield(INPUT,'Xa') && ~isempty(INPUT.Xa)
    namesA = optNames(EstimOpt,'NamesA',size(INPUT.Xa,2),'Xa');
    D = matrixChecks(D,'Xa',INPUT.Xa,namesA,validChoice,false);
    D = separationChecks(D,'choice Y','Xa',Y,INPUT.Xa,namesA,validChoice,maxLevels);
    utilityX = INPUT.Xa;
    utilityNames = namesA;
end

if isfield(INPUT,'Xs') && ~isempty(INPUT.Xs)
    namesS = optNames(EstimOpt,'NamesS',size(INPUT.Xs,2),'Xs');
    v = validRowsFor(INPUT.Xs,validChoice);
    D = matrixChecks(D,'Xs',INPUT.Xs,namesS,v,false);
    D = separationChecks(D,'choice Y','Xs',Y,INPUT.Xs,namesS,v,maxLevels);
end

if isfield(INPUT,'Xm') && ~isempty(INPUT.Xm)
    namesM = optNames(EstimOpt,'NamesM',size(INPUT.Xm,2),'Xm');
    v = validRowsFor(INPUT.Xm,validChoice);
    D = matrixChecks(D,'Xm',INPUT.Xm,namesM,v,false);
    if isfield(INPUT,'Xa') && size(INPUT.Xm,1) == size(INPUT.Xa,1)
        [Xam,namesAM] = interactionMatrix(INPUT.Xa,INPUT.Xm,namesA,namesM);
        D = matrixChecks(D,'Xa.*Xm',Xam,namesAM,v,false);
        D = separationChecks(D,'choice Y','Xa.*Xm',Y,Xam,namesAM,v,maxLevels);
        utilityX = [utilityX,Xam];
        utilityNames = [utilityNames;namesAM];
    end
end
if ~isempty(utilityX)
    A = choiceDifferences(Y,utilityX,validChoice,EstimOpt);
    D = differenceRank(D,A,utilityNames);
    if checkLinear && hasLinprog
        D = lpSeparation(D,'choice utility',A,utilityNames,tol);
    end
end

[Xmea,missingMea] = respondentMatrix(getField(INPUT,'Xmea'),EstimOpt,getField(EstimOpt,'MissingIndMea'),validChoice);
[XmeaExp,~] = respondentMatrix(getField(INPUT,'Xmea_exp'),EstimOpt,[],validChoice);
[Xstr,~] = respondentMatrix(getField(INPUT,'Xstr'),EstimOpt,[],validChoice);

if ~isempty(Xstr)
    namesStr = optNames(EstimOpt,'NamesStr',size(Xstr,2),'Xstr');
    D = matrixChecks(D,'Xstr',Xstr,namesStr,true(size(Xstr,1),1),true); % with a constant: the latent variable has the mean 0
end

if ~isempty(XmeaExp)
    namesMeaExp = optNames(EstimOpt,'NamesMeaExp',size(XmeaExp,2),'XmeaExp');
    D = matrixChecks(D,'Xmea_exp',XmeaExp,namesMeaExp,true(size(XmeaExp,1),1),true);
end

if ~isempty(Xmea)
    namesMea = optNames(EstimOpt,'NamesMea',size(Xmea,2),'Xmea');
    types = getField(EstimOpt,'MeaSpecMatrix'); % usually set later, and then not known here
    if isscalar(types)
        types = repmat(types,1,size(Xmea,2));
    end
    for i = 1:size(Xmea,2)
        nominal = isnumeric(types) && numel(types) == size(Xmea,2) && types(i) == 1; % multinomial logit: slopes for every category
        y = Xmea(:,i);
        v = isfinite(y);
        if ~isempty(missingMea) && size(missingMea,1) == size(Xmea,1)
            v = v & missingMea(:,i) == 0;
        end
        if numel(unique(y(v))) < 2
            D = addIssue(D,sprintf('Xmea "%s" has fewer than two observed levels.',namesMea{i}));
        end
        if ~isempty(XmeaExp)
            D = separationChecks(D,['measurement ' namesMea{i}],'Xmea_exp',y,XmeaExp,namesMeaExp,v,maxLevels);
            if checkLinear && hasLinprog
                D = outcomeLinearSeparation(D,['measurement ' namesMea{i}],'Xmea_exp',y,XmeaExp,namesMeaExp,v,maxLevels,tol,nominal);
            end
        end
        if ~isempty(Xstr)
            D = separationChecks(D,['measurement ' namesMea{i}],'Xstr',y,Xstr,namesStr,v,maxLevels);
            if checkLinear && hasLinprog
                D = outcomeLinearSeparation(D,['measurement ' namesMea{i}],'Xstr',y,Xstr,namesStr,v,maxLevels,tol,nominal);
            end
        end
    end
end

if showOutput && D.NMessages > 0
    warnLine('Potential pre-estimation separation/identification issues detected:');
    n = min(D.NMessages,maxPrint);
    for i = 1:n
        warnLine(D.Messages{i});
    end
    if D.NMessages > maxPrint
        warnLine(sprintf('%d more issue(s) not printed; see Results.SeparationDiagnostics.Messages.',D.NMessages-maxPrint));
    end
end
end

function A = choiceDifferences(y,X,valid,EstimOpt)
A = zeros(0,size(X,2));
if size(X,1) ~= numel(y)
    return
end
NAlt = EstimOpt.NAlt;
NTask = EstimOpt.NCT*EstimOpt.NP;
if numel(y) ~= NAlt*NTask
    return
end
% rows of A: x(chosen) - x(other available alternative), for every choice task
% with exactly one chosen and at least two available alternatives. Built
% without growing A in a loop (quadratic time for large data); the order of
% the rows does not matter for the linear programs.
Y3 = reshape(y,NAlt,NTask);
V3 = reshape(valid,NAlt,NTask);
avail = V3 & isfinite(Y3);
chosen = avail & Y3 == 1;
use = find(sum(chosen,1) == 1 & sum(avail,1) >= 2)';
[chosenAlt,~] = find(chosen(:,use)); % one chosen alternative per task, in task order
rowChosen = (use-1)*NAlt + chosenAlt;
parts = cell(NAlt,1);
for a = 1:NAlt
    k = avail(a,use)' & chosenAlt ~= a;
    parts{a} = X(rowChosen(k),:) - X((use(k)-1)*NAlt + a,:);
end
A = vertcat(parts{:});
end

function D = differenceRank(D,A,names)
% The choices depend on the differences between the alternatives of a choice
% task only. A variable that is the same for all alternatives, a constant for
% every alternative and dummies for all levels of an attribute pass the rank
% test of the design itself, but their parameters are not identified.
A = A(all(isfinite(A),2),:);
if isempty(A)
    return
end
scale = max(abs(A),[],1);
for j = find(scale == 0)
    D = addIssue(D,sprintf('"%s" does not differ between the alternatives of any choice task: its parameter is not identified.',names{j}));
end
A = A(:,scale > 0)./scale(scale > 0);
names = names(scale > 0);
p = size(A,2);
if p < 2
    return
end
[~,R] = qr(A,0);
[~,~,V] = svd(R);
s = svd(R);
r = sum(s > max(size(A))*eps(max(s)));
if r < p
    involved = names(any(abs(V(:,r+1:p)) > 1e-6,2));
    D = addIssue(D,sprintf('The utility design is not identified: the differences between the alternatives have rank %d for %d parameters. Linearly dependent: %s.',r,p,strjoin(involved(:)',', ')));
end
end

function D = outcomeLinearSeparation(D,outcomeName,block,y,X,names,valid,maxLevels,tol,nominal)
if isempty(X) || size(X,1) ~= numel(y)
    return
end
valid = validRowsFor(X,valid) & isfinite(y(:));
y = y(:);
Xv = X(valid,:);
yv = y(valid);
uy = unique(yv);
if numel(uy) < 2 || numel(uy) > maxLevels
    return
end
if numel(uy) > 2 && ~nominal
    % Ordered categories: the slopes are the same for all thresholds, so that a
    % group which never has the lowest answer, for example, separates nothing.
    % One linear program: an observation of category k is above threshold k-1
    % and below threshold k.
    K = numel(uy);
    [~,k] = ismember(yv,uy);
    lower = find(k > 1);
    upper = find(k < K);
    A = [Xv(lower,:),-full(sparse((1:numel(lower))',k(lower)-1,1,numel(lower),K-1)); ...
        -Xv(upper,:),full(sparse((1:numel(upper))',k(upper),1,numel(upper),K-1))];
    thresholds = arrayfun(@(x) ['threshold ' valueLabel(x)],uy(1:K-1),'UniformOutput',false);
    D = lpSeparation(D,[block ' -> ' outcomeName],A,[names(:);thresholds(:)],tol);
    return
end
Xv = [ones(size(Xv,1),1),Xv];
names = [{'constant'};names(:)];
for k = 1:numel(uy)-1
    z = yv > uy(k);
    if all(z) || ~any(z)
        continue
    end
    s = 2*double(z) - 1;
    A = Xv.*s(:,ones(1,size(Xv,2)));
    label = sprintf('%s, threshold %s',outcomeName,valueLabel(uy(k)));
    D = lpSeparation(D,[block ' -> ' label],A,names,tol);
end
end

function D = lpSeparation(D,label,A,names,tol)
A = A(all(isfinite(A),2),:);
keep = any(abs(A) > tol,1);
A = A(:,keep);
names = names(keep);
if isempty(A) || size(A,1) == 0 || size(A,2) == 0
    return
end
[ok,margin,beta] = completeLP(A,tol);
if ok
    D = addIssue(D,sprintf('Complete linear separation in %s (margin %.3g). Direction: %s.',label,margin,betaLabel(beta,names,tol)));
    return
end
[ok,gain,beta] = quasiLP(A,tol);
if ok
    D = addIssue(D,sprintf('Quasi linear separation in %s (gain %.3g). Direction: %s.',label,gain,betaLabel(beta,names,tol)));
end
end

function [ok,margin,beta] = completeLP(A,tol)
p = size(A,2);
f = [zeros(p,1);-1];
Aineq = [-A,ones(size(A,1),1)];
bineq = zeros(size(A,1),1);
lb = [-ones(p,1);-1];
ub = [ones(p,1);1];
[x,~,exitflag] = linprog(f,Aineq,bineq,[],[],lb,ub,linprogOptions());
ok = exitflag > 0 && x(end) > tol;
margin = NaN;
beta = zeros(p,1);
if exitflag > 0
    beta = x(1:p);
    margin = x(end);
end
end

function [ok,gain,beta] = quasiLP(A,tol)
p = size(A,2);
f = -sum(A,1)';
Aineq = -A;
bineq = zeros(size(A,1),1);
lb = -ones(p,1);
ub = ones(p,1);
[beta,fval,exitflag] = linprog(f,Aineq,bineq,[],[],lb,ub,linprogOptions());
gain = -fval;
ok = exitflag > 0 && gain > tol;
if exitflag <= 0
    beta = zeros(p,1);
    gain = NaN;
end
end

function opts = linprogOptions()
opts = optimoptions('linprog','Display','none');
end

function s = betaLabel(beta,names,tol)
[~,idx] = sort(abs(beta),'descend');
idx = idx(abs(beta(idx)) > tol);
idx = idx(1:min(5,numel(idx)));
parts = cell(numel(idx),1);
for i = 1:numel(idx)
    parts{i} = sprintf('%s=%+.3g',names{idx(i)},beta(idx(i)));
end
if isempty(parts)
    s = 'n/a';
else
    s = strjoin(parts,', ');
end
end

function D = matrixChecks(D,block,X,names,valid,withIntercept)
if isempty(X) || size(X,2) == 0
    return
end
valid = validRowsFor(X,valid);
Xv = X(valid,:);
for j = 1:size(Xv,2)
    x = Xv(:,j);
    if isempty(x) || numel(unique(x(isfinite(x)))) < 2
        D = addIssue(D,sprintf('%s "%s" is constant or empty after filtering.',block,names{j}));
    end
end
Xv = Xv(all(isfinite(Xv),2),:);
if withIntercept && ~isempty(Xv)
    Xv = [ones(size(Xv,1),1),Xv];
end
if ~isempty(Xv) && size(Xv,2) > 1
    r = rank(Xv);
    if r < size(Xv,2)
        D = addIssue(D,sprintf('%s design is rank deficient (rank=%d/%d).',block,r,size(Xv,2)));
    end
end
end

function D = separationChecks(D,outcomeName,block,y,X,names,valid,maxLevels)
if isempty(X) || size(X,1) ~= numel(y)
    return
end
valid = validRowsFor(X,valid) & isfinite(y(:));
y = y(:);
for j = 1:size(X,2)
    x = X(:,j);
    v = valid & isfinite(x);
    xv = x(v);
    yv = y(v);
    if numel(unique(yv)) < 2
        continue
    end
    ux = unique(xv);
    if numel(ux) < 2 || numel(ux) > maxLevels
        continue
    end
    for k = 1:numel(ux)
        idx = xv == ux(k);
        uy = unique(yv(idx));
        if isscalar(uy)
            D = addIssue(D,sprintf('%s "%s" value %s only appears with %s=%s (n=%d).',block,names{j},valueLabel(ux(k)),outcomeName,valueLabel(uy(1)),sum(idx)));
        end
    end
end
end

function [X,names] = interactionMatrix(A,M,namesA,namesM)
nA = size(A,2);
nM = size(M,2);
X = zeros(size(A,1),nA*nM);
names = cell(nA*nM,1);
k = 0;
for j = 1:nA
    for m = 1:nM
        k = k + 1;
        X(:,k) = A(:,j).*M(:,m);
        names{k} = [namesA{j} ' * ' namesM{m}];
    end
end
end

function [X,missing] = respondentMatrix(Xin,EstimOpt,missingIn,used)
X = [];
missing = [];
if isempty(Xin)
    return
end
rowPerP = EstimOpt.NAlt*EstimOpt.NCT;
usedLong = false;
if size(Xin,1) == EstimOpt.NP
    X = Xin;
elseif size(Xin,1) == rowPerP*EstimOpt.NP
    idx = (1:rowPerP:size(Xin,1))';
    if numel(used) == size(Xin,1)
        [~,first] = max(reshape(used,rowPerP,[]),[],1); % the first row of each respondent that is used, as in the models
        idx = idx + first(:) - 1;
    end
    X = Xin(idx,:);
    usedLong = true;
else
    X = Xin;
end
if ~isempty(missingIn)
    if usedLong && size(missingIn,1) == size(Xin,1)
        missing = missingIn(idx,:);
    elseif size(missingIn,1) == size(X,1)
        missing = missingIn;
    end
end
end

function valid = validRowsFor(X,validIn)
if nargin < 2 || isempty(validIn) || isscalar(validIn)
    valid = true(size(X,1),1);
elseif numel(validIn) == size(X,1)
    valid = validIn(:);
else
    valid = true(size(X,1),1);
end
valid = valid & all(isfinite(X),2);
end

function names = optNames(EstimOpt,field,n,prefix)
if isfield(EstimOpt,field) && numel(EstimOpt.(field)) == n
    raw = EstimOpt.(field);
    if iscell(raw)
        names = raw(:);
    elseif isnumeric(raw)
        names = cellstr(num2str(raw(:)));
    else
        names = reshape(cellstr(raw),[],1);
    end
else
    names = strcat(prefix,cellstr(num2str((1:n)')));
end
for i = 1:numel(names)
    if ~ischar(names{i})
        names{i} = char(string(names{i}));
    end
end
end

function value = optNumber(s,field,defaultValue)
if isstruct(s) && isfield(s,field) && ~isempty(s.(field))
    value = s.(field);
else
    value = defaultValue;
end
end

function value = getField(s,field)
if isstruct(s) && isfield(s,field)
    value = s.(field);
else
    value = [];
end
end

function D = addIssue(D,msg)
D.NMessages = D.NMessages + 1;
D.Messages{D.NMessages,1} = msg;
end

function s = valueLabel(x)
s = num2str(x,12);
end

function warnLine(msg)
if exist('cprintf','file') == 2 && exist('rgb','file') == 2
    cprintf(rgb('DarkOrange'),'WARNING: %s\n',msg) % msg is text, not a format: names may hold % or \
else
    fprintf(2,'WARNING: %s\n',msg);
end
end
