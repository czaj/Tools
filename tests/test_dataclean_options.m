function test_dataclean_options
% DataCleanDCE, DataCleanDCE2, DataCleanDCE_MDCEV and DataCleanVCE keep the
% options given by the user and take an empty value as not given. Also: the
% constants-only model, unavailable alternatives, respondents without an
% answer, one choice task per respondent, budgets. The functions estimate a
% constants-only model with MNL or MDCEV of the DCE package, so the test skips
% itself without DCE on the path.
if exist('MNL','file') ~= 2 || exist('MDCEV','file') ~= 2
    fprintf('DATACLEAN_OPTIONS_TESTS_SKIPPED (the DCE package is not on the path)\n');
    return
end
fmt = format; figs = findall(0,'Type','figure');
global B_backup %#ok<GVMIS>
restore = onCleanup(@() cleanup(fmt,figs,B_backup)); %#ok<NASGU>
B_backup = [];
for id = {'hessianInverse:InvalidInference','hessianInverse:IllConditioned','hessianInverse:NonFinite','hessianDiagnostics:InformationMatrixEquality'}
    s = warning('query',id{1}); stateBefore.(strrep(id{1},':','_')) = s.state;
end

% choice data: 40 respondents x 3 tasks x 3 alternatives
rng(11); NP = 40; NCT = 3; NAlt = 3; n = NP*NCT*NAlt;
Xa = [randn(n,1),randi(4,n,1)];
U = reshape(Xa*[0.8;-0.5],NAlt,[])-log(-log(rand(NAlt,NP*NCT)));
[~,ch] = max(U,[],1); Y = zeros(NAlt,NP*NCT); Y(sub2ind(size(Y),ch,1:NP*NCT)) = 1;
I = struct('Y',Y(:),'Xa',Xa);
E0 = struct('NP',NP,'NCT',NCT,'NAlt',NAlt,'Display',0,'SaveTxtOutput',0,'OutputDir',tempdir,'ProjectName','tools_test');
E = E0; E.StepTolerance = 1e-9; E.FunctionTolerance = 1e-10; E.OptimalityTolerance = 1e-8;
E.Draws = 3; E.NSdSim = 500; E.HessEstFix = 4; E.RealMin = 2;
Eempty = E0; Eempty.NumGrad = []; Eempty.HessEstFix = []; Eempty.ApproxHess = []; Eempty.RealMin = []; Eempty.ConstVarActive = [];
Evector = E0; Evector.NumGrad = [0 1]; Evector.HessEstFix = [1 2]; Evector.ApproxHess = [0 1]; Evector.RealMin = [0 1];
for f = {@DataCleanDCE,@DataCleanDCE2}
    name = func2str(f{1});
    [~,~,R,Eo,O] = evalc('f{1}(I,E0)');
    assert(isfinite(R.MNL0.LL) && Eo.Draws == 6 && Eo.NRep == 1024 && Eo.NSdSim == 1e4 && Eo.HessEstFix == 5 && Eo.RobustStd == 0 && Eo.NumGrad == 0,'%s: defaults.',name);
    for h = {1,[],5;0,[],5;1,3,3;0,0,0;1,1,1}' % the Hessian of the standard errors: 5 unless the user gives a value
        Eh = E0; Eh.NumGrad = h{1}; Eh.HessEstFix = h{2}; [~,~,~,Eo] = evalc('f{1}(I,Eh)'); assert(Eo.HessEstFix == h{3},'%s: HessEstFix %d with NumGrad = %d.',name,Eo.HessEstFix,h{1});
    end
    assert(strcmp(O.Algorithm,'quasi-newton') && O.SpecifyObjectiveGradient,'%s: default optimizer options.',name);
    assert(abs(R.MNL0.LL-sum(sum(Y,2).*log(sum(Y,2)/(NP*NCT)))) < 1e-5,'%s: MNL0.LL is not the log-likelihood of the observed shares.',name);
    [~,~,~,Eo,O] = evalc('f{1}(I,E)');
    assert(O.StepTolerance == 1e-9 && O.FunctionTolerance == 1e-10 && O.OptimalityTolerance == 1e-8,'%s: tolerances.',name);
    assert(Eo.Draws == 3 && Eo.NRep == 1000 && Eo.NSdSim == 500 && Eo.HessEstFix == 4 && Eo.RealMin == 2,'%s: options given by the user were replaced.',name);
    [~,~,~,Eo,O] = evalc('f{1}(I,Eempty)'); % an empty value counts as not given, one that is not a scalar as not valid
    assert(Eo.NumGrad == 0 && Eo.HessEstFix == 5 && Eo.ApproxHess == 1 && Eo.RealMin == 0 && Eo.ConstVarActive == 0 && isa(O,'optim.options.Fminunc'),'%s: empty option values.',name);
    [~,~,~,Eo] = evalc('f{1}(I,Evector)');
    assert(Eo.NumGrad == 0 && Eo.HessEstFix == 5 && Eo.ApproxHess == 1 && Eo.RealMin == 0,'%s: option values that are not scalars.',name);
    % ExpB (exponentiated parameters) is meant for the model of the user, not for the constants-only model
    for expB = {[0;1],[0;0;1]} % as many elements as constants, another number of them
        Eexp = E0; Eexp.ExpB = expB{1};
        [~,~,Re,Eo] = evalc('f{1}(I,Eexp)');
        assert(isequal(Re.MNL0.LL,R.MNL0.LL) && isequal(Eo.ExpB,expB{1}),'%s: ExpB was applied to the constants-only model (LL %.4f instead of %.4f).',name,Re.MNL0.LL,R.MNL0.LL);
    end
    % the constants-only model does not start from what an earlier model left in the global B_backup, and leaves it there
    B_backup = [900;0.01]; % as after a model in WTP-space with small units; it stopped the function
    [~,~,Re] = evalc('f{1}(I,E0)');
    assert(isequal(Re.MNL0.bhat,R.MNL0.bhat) && isequal(B_backup,[900;0.01]),'%s: the constants-only model depends on the global B_backup, or changes it.',name);
    B_backup = [];
    % nobody chose the third alternative: warnings about the constants-only model would carry the name of the model of the user
    Y3 = Y; Y3(1,:) = Y3(1,:)+Y3(3,:); Y3(3,:) = 0; J = I; J.Y = Y3(:); s = sum(Y3(1:2,:),2);
    [txt,~,Re] = evalc('f{1}(J,E0)');
    assert(~contains(txt,'Warning') && abs(Re.MNL0.LL-s'*log(s/sum(s))) < 1e-3,'%s: message about the constants-only model: %s',name,txt);
    % one choice task per respondent, two respondents without an answer
    E1 = E0; E1.NP = NP*NCT; E1.NCT = 1; J = I; J.Y([1:NAlt,2*NAlt+(1:NAlt)]) = NaN;
    [~,Jo,~,Eo] = evalc('f{1}(I,E1)');
    assert(isequal(Jo.TIMES,ones(NP*NCT,1)) && Eo.NObs == NP*NCT,'%s: INPUT.TIMES with one choice task per respondent.',name);
    [~,Jo,~,Eo] = evalc('f{1}(J,E1)');
    assert(Eo.NP == NP*NCT-2 && isequal(Jo.TIMES,ones(Eo.NP,1)) && isequal(Jo.Y,I.Y([NAlt+1:2*NAlt,3*NAlt+1:end])),'%s: respondents without an answer, one choice task per respondent.',name);
end
% DataCleanDCE2: names of the attributes that cannot be the names of table columns; the figure of the user is left alone
mine = figure('Visible','off'); ax = axes('Parent',mine);
for names = {{'Cost (EUR)';'Cost [EUR]'},{'Y';'cost'},{'only one name'},{"quality","cost"},{'Properties','Row'},['a ';'bc']}
    En = E0; En.NamesA = names{1};
    [~,~,R] = evalc('DataCleanDCE2(I,En)');
    assert(width(R.GeneralStatistics.tableStatistics_all) == 3 && abs(R.GeneralStatistics.tableStatistics_all{'mean',1}-mean(I.Xa(:,1))) < 1e-12,'DataCleanDCE2: names of the attributes %s.',strjoin(string(names{1}),', '));
end
assert(isvalid(ax),'DataCleanDCE2 replaced the content of the current figure.');
for nct = [NCT 1] % a single respondent
    K = I; K.Y(NAlt*nct+1:end) = NaN; E1 = E0; E1.NCT = nct; E1.NP = NP*NCT/nct; [~,~,R] = evalc('DataCleanDCE2(K,E1)'); G = R.GeneralStatistics; ch1 = ch(1:nct);
    assert(isequal(G.num_choices,sum(ch1' == 1:NAlt,1)) && isequal(G.always_choosing,double(all(ch1' == 1:NAlt,1))) && isequal(G.facingCT,double(1:nct == nct)) && isequal(G.facingAlt,double(1:NAlt == NAlt)),'DataCleanDCE2: one respondent with %d choice tasks.',nct);
end
assert(isequal(sort(get(setdiff(findall(0,'Type','figure'),figs),'Tag')),{'';'DataCleanDCE2'}),'Three calls of DataCleanDCE2 left more than one figure.');
K = I; K.MissingInd = zeros(n,1); K.MissingInd(1:NAlt) = 1; % one task marked as missing
[~,K,~,Eo] = evalc('DataCleanDCE(K,E0)');
assert(Eo.NObs == NP*NCT-1 && K.TIMES(1) == NCT-1 && all(isnan(K.Y(1:NAlt))),'DataCleanDCE: a task marked in INPUT.MissingInd.');
% alternatives that were not available, marked by NaN in Y only (in two of the tasks they are not the last
% alternative): INPUT.MissingInd is completed and the result is the same as with the indicator given
flag = false(NAlt,NP*NCT); for t = [2 7 20], flag(find(Y(:,t) == 0,1),t) = true; end
Kn = I; Kn.Y(flag(:)) = NaN;
Kr = Kn; Kr.Xa(flag(:),:) = NaN; Kr.MissingInd = double(flag(:));
Yn = Y; Yn(flag) = NaN; % the constants-only model has one constant per alternative, also in the tasks that are sorted
negLL = @(c) -sum(arrayfun(@(t) [c;0]'*(Yn(:,t) == 1)-log(sum(exp([c;0]).*~isnan(Yn(:,t)))),1:NP*NCT));
c = fminsearch(negLL,[0;0],optimset('TolX',1e-10,'TolFun',1e-12,'MaxFunEvals',1e5,'MaxIter',1e5));
for f = {@DataCleanDCE,@DataCleanDCE2}
    name = func2str(f{1});
    [~,Jn,Rn,En] = evalc('f{1}(Kn,E0)');
    [~,Jr,Rr] = evalc('f{1}(Kr,E0)');
    Y3 = reshape(Jn.Y,NAlt,NCT,NP);
    assert(isequal(Jn.MissingInd == 1,isnan(Jn.Y)) && isequal(all(isnan(Jn.Xa),2),isnan(Jn.Y)) && sum(isnan(Jn.Y)) == 3,'%s: INPUT.MissingInd for unavailable alternatives.',name);
    assert(isequaln(Jn.Y,Jr.Y) && isequaln(Jn.Xa,Jr.Xa) && isequal(Jn.MissingInd,Jr.MissingInd) && isequal(Rn.MNL0.LL,Rr.MNL0.LL) && isfinite(Rn.MNL0.LL),'%s: NaN in Y and INPUT.MissingInd give different results.',name);
    assert(En.NObs == NP*NCT && isequal(En.MissingAlt,isnan(Y3)) && ~any(isnan(Y3(1:NAlt-1,:,:)),'all'),'%s: unavailable alternatives are not the last ones.',name);
    assert(abs(Rn.MNL0.LL+negLL(c)) < 1e-4,'%s: MNL0.LL %.6f, constants-only maximum with one constant per alternative %.6f.',name,Rn.MNL0.LL,-negLL(c));
    % fields with one row for each respondent (the coordinates of GWMNL) are not sorted, and are cut when a respondent is removed
    Kc = Kn; Kc.Crds = [(1:NP)',-(1:NP)']; Kc.Crds2 = 10*(1:NP)'; Kc.Y(4*NAlt*NCT+(1:NAlt*NCT)) = NaN; % the fifth respondent did not answer
    [~,Jc,~,Ec] = evalc('f{1}(Kc,E0)'); left = [1:4,6:NP]';
    assert(Ec.NP == NP-1 && isequal(Jc.Crds,[left,-left]) && isequal(Jc.Crds2,10*left) && numel(Jc.Y) == n-NAlt*NCT,'%s: INPUT.Crds and Crds2.',name);
    % EstimOpt.MissingIndMea marks missing answers in INPUT.Xmea (here with the code -99) and is cut together with it, in both of its formats
    gone = double(mod((1:NP)'+[0 3],7) == 0); mea = 1+mod((1:NP)'.*[2 3],5); mea(gone == 1) = -99; long = @(M) kron(M,ones(NAlt*NCT,1));
    Km = I; Km.Y = Kc.Y; Km.Xmea = long(mea);
    for given = {long(gone),gone}
        Em = E0; Em.MissingIndMea = given{1};
        [txt,Jm,~,Em] = evalc('f{1}(Km,Em)'); M = double(Em.MissingIndMea);
        if size(M,1) == NP-1, M = long(M); end
        assert(isequal(M,long(gone(left,:))) && ~any(Jm.Xmea(M == 0) == -99) && ~contains(txt,'incompatible size'),'%s: EstimOpt.MissingIndMea with %d rows after a respondent was removed.',name,size(given{1},1));
    end
end
% DataCleanDCE2 counts the choices by alternative, not by position, where the alternatives of a task were sorted (here the first one was not available)
Kn = I; flag = false(NAlt,NP*NCT); flag(1,Y(1,:) == 0 & mod(1:NP*NCT,2) == 0) = true; Kn.Y(flag(:)) = NaN;
[~,~,Rn] = evalc('DataCleanDCE2(Kn,E0)'); h = findall(gcf,'Type','histogram');
C = reshape(ch,NCT,NP); always = arrayfun(@(a) sum(all(C == a,1)),1:NAlt); shares = arrayfun(@(a) mean(C == a,'all'),1:NAlt);
assert(isequal(Rn.GeneralStatistics.num_choices,sum(Y,2)') && isequal(Rn.GeneralStatistics.always_choosing,always),'DataCleanDCE2: choices by alternative %s, true %s; always the same alternative %s, true %s.',mat2str(Rn.GeneralStatistics.num_choices),mat2str(sum(Y,2)'),mat2str(Rn.GeneralStatistics.always_choosing),mat2str(always));
assert(numel(h) == NAlt && max(abs(sort(arrayfun(@(k) mean(k.Data),h(:)'))-sort(shares))) < 1e-12,'DataCleanDCE2: histogram of the choice frequencies.');
fmtNow = format; assert(~strcmp(fmtNow.NumericFormat,'bank'),'DataCleanDCE2 left the numeric display format at bank.'); % the models of DCE set shortG

% MDCEV data: 30 respondents x 3 tasks x 3 goods, the third one always consumed
N = 90; Q = repmat([.7 0 .5;0 .8 .6;1 1.2 1],1,N/3); P = [ones(1,N);1.2+.1*sin(1:N);2*ones(1,N)];
X = reshape(.2*sin(1:3*N*3),3*N,3); X(3:3:end,1) = 1;
I = struct('Y',Q(:),'priceMat',P(:),'I',2000*ones(3*N,1),'Xa',X);
E0 = struct('NP',30,'NCT',3,'NAlt',3,'Display',0,'SaveTxtOutput',0,'OutputDir',tempdir,'ProjectName','tools_test');
E = E0; E.StepTolerance = 1e-9; E.Draws = 3; E.NSdSim = 500; E.Profile = 2;
J = I; J.Xu = ones(numel(J.Y)-1,1);
for f = {@DataCleanDCE_MDCEV,@DataCleanVCE}
    name = func2str(f{1});
    [txt,~,R,Eo] = evalc('f{1}(I,E0)');
    assert(~contains(txt,'Warning'),'%s: message about the constants-only model: %s',name,txt);
    assert(isfinite(R.MDCEV0.LL) && Eo.Draws == 6 && Eo.NSdSim == 1e4 && Eo.Profile == 1 && Eo.HessEstFix == 5,'%s: defaults.',name);
    Eh = E0; Eh.NumGrad = 1; [~,~,~,Eo] = evalc('f{1}(I,Eh)'); assert(Eo.HessEstFix == 5,'%s: HessEstFix %d with a numerical gradient.',name,Eo.HessEstFix);
    Eh.HessEstFix = 0; [~,~,~,Eo] = evalc('f{1}(I,Eh)'); assert(Eo.HessEstFix == 0,'%s: HessEstFix = 0 was replaced.',name);
    [~,~,R,Eo,O] = evalc('f{1}(I,E)');
    assert(isfinite(R.MDCEV0.LL) && O.StepTolerance == 1e-9,'%s: StepTolerance.',name);
    assert(Eo.Draws == 3 && Eo.NSdSim == 500 && Eo.Profile == 2,'%s: options given by the user were replaced.',name);
    Eb = E0; Eb.BActive = [1 1 1 1 1 1 0]; % constraints of the full model (3 attributes, 3 profile parameters, scale)
    [~,~,R,Eo] = evalc('f{1}(I,Eb)');
    assert(isfinite(R.MDCEV0.LL) && isequal(Eo.BActive,Eb.BActive),'%s: BActive given before the call.',name);
    txt = evalc('try, f{1}(J,E0); failed = false; catch, failed = true; end');
    assert(failed && contains(txt,'INPUT.Xu has incorrect length') && count(txt,'incorrect length') == 1,'%s: message for a field of wrong length.',name);
    Eempty = E0; Eempty.NumGrad = []; Eempty.HessEstFix = []; Eempty.ApproxHess = []; Eempty.RealMin = []; Eempty.ConstVarActive = [];
    [~,~,~,Eo] = evalc('f{1}(I,Eempty)');
    assert(Eo.NumGrad == 0 && Eo.HessEstFix == 5 && Eo.ApproxHess == 1 && Eo.RealMin == 0 && Eo.ConstVarActive == 0,'%s: empty option values.',name);
    % the whole budget spent on one good: price*quantity may exceed the budget by rounding, which is not an expenditure above the budget
    K = I; r = find(K.Y > 0,1); K.I(r) = K.Y(r)*K.priceMat(r)*(1-eps);
    [~,~,R] = evalc('f{1}(K,E0)');
    assert(isfinite(R.MDCEV0.LL),'%s: an expenditure equal to the budget up to rounding was refused.',name);
    K.I(r) = K.Y(r)*K.priceMat(r)*0.999; failed = false;
    try, evalc('f{1}(K,E0)'); catch ME, failed = contains(ME.message,'income (INPUT.I)'); end
    assert(failed,'%s: an expenditure above the budget was accepted, or the message does not name INPUT.I.',name);
    [~,~,R] = evalc('f{1}(I,E0)'); B_backup = R.MDCEV0.bhat+1; % not used as starting values
    [~,~,Re] = evalc('f{1}(I,E0)');
    assert(isequal(Re.MDCEV0.bhat,R.MDCEV0.bhat) && isequal(B_backup,R.MDCEV0.bhat+1),'%s: the constants-only model depends on the global B_backup, or changes it.',name);
    B_backup = [];
    % one choice task per respondent, one of them without quantities; empty fields count as not given
    E1 = E0; E1.NP = N; E1.NCT = 1; K = I; K.Y(4:6) = 0; K.Xm = []; K.MissingInd = [];
    [~,Ko,R,Eo] = evalc('f{1}(K,E1)');
    assert(Eo.NP == N-1 && isequal(Ko.TIMES,ones(N-1,1)) && isequal(Ko.Y,I.Y([1:3,7:end])) && isfinite(R.MDCEV0.LL),'%s: respondent without quantities, one choice task per respondent.',name);
end
for id = {'hessianInverse:InvalidInference','hessianInverse:IllConditioned','hessianInverse:NonFinite','hessianDiagnostics:InformationMatrixEquality'}
    s = warning('query',id{1}); assert(strcmp(s.state,stateBefore.(strrep(id{1},':','_'))),'The state of the warning %s was not put back.',id{1});
end

fprintf('DATACLEAN_OPTIONS_TESTS_PASS\n');
end

function cleanup(fmt,figs,backup)
global B_backup %#ok<GVMIS>
B_backup = backup;
format(fmt);
delete(setdiff(findall(0,'Type','figure'),figs));
end
