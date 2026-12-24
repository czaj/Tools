function test_dataclean_options
% DataCleanDCE, DataCleanDCE2, DataCleanDCE_MDCEV and DataCleanVCE keep the
% options given by the user and take an empty value as not given. They estimate a constants-only model with MNL or
% MDCEV of the DCE package, so the test skips itself without DCE on the path.
if exist('MNL','file') ~= 2 || exist('MDCEV','file') ~= 2
    fprintf('DATACLEAN_OPTIONS_TESTS_SKIPPED (the DCE package is not on the path)\n');
    return
end
fmt = format; figs = findall(0,'Type','figure');
restore = onCleanup(@() cleanup(fmt,figs)); %#ok<NASGU>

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
    assert(isfinite(R.MNL0.LL) && Eo.Draws == 6 && Eo.NRep == 1024 && Eo.NSdSim == 1e4 && Eo.HessEstFix == 0 && Eo.RobustStd == 0 && Eo.NumGrad == 0,'%s: defaults.',name);
    assert(strcmp(O.Algorithm,'quasi-newton') && O.SpecifyObjectiveGradient,'%s: default optimizer options.',name);
    assert(abs(R.MNL0.LL-sum(sum(Y,2).*log(sum(Y,2)/(NP*NCT)))) < 1e-5,'%s: MNL0.LL is not the log-likelihood of the observed shares.',name);
    [~,~,~,Eo,O] = evalc('f{1}(I,E)');
    assert(O.StepTolerance == 1e-9 && O.FunctionTolerance == 1e-10 && O.OptimalityTolerance == 1e-8,'%s: tolerances.',name);
    assert(Eo.Draws == 3 && Eo.NRep == 1000 && Eo.NSdSim == 500 && Eo.HessEstFix == 4 && Eo.RealMin == 2,'%s: options given by the user were replaced.',name);
    [~,~,~,Eo,O] = evalc('f{1}(I,Eempty)'); % an empty value counts as not given, one that is not a scalar as not valid
    assert(Eo.NumGrad == 0 && Eo.HessEstFix == 0 && Eo.ApproxHess == 1 && Eo.RealMin == 0 && Eo.ConstVarActive == 0 && isa(O,'optim.options.Fminunc'),'%s: empty option values.',name);
    [~,~,~,Eo] = evalc('f{1}(I,Evector)');
    assert(Eo.NumGrad == 0 && Eo.HessEstFix == 0 && Eo.ApproxHess == 1 && Eo.RealMin == 0,'%s: option values that are not scalars.',name);
end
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
end
fmtNow = format; assert(~strcmp(fmtNow.NumericFormat,'bank'),'DataCleanDCE2 left the numeric display format at bank.'); % the models of DCE set shortG

% MDCEV data: 30 respondents x 3 tasks x 3 goods, the third one always consumed
N = 90; Q = repmat([.7 0 .5;0 .8 .6;1 1.2 1],1,N/3); P = [ones(1,N);1.2+.1*sin(1:N);2*ones(1,N)];
X = reshape(.2*sin(1:3*N*3),3*N,3); X(3:3:end,1) = 1;
I = struct('Y',Q(:),'priceMat',P(:),'I',2000*ones(3*N,1),'Xa',X);
E0 = struct('NP',30,'NCT',3,'NAlt',3,'Display',0,'SaveTxtOutput',0,'OutputDir',tempdir,'ProjectName','tools_test');
E = E0; E.StepTolerance = 1e-9; E.Draws = 3; E.NSdSim = 500; E.Profile = 2;
J = I; J.priceMat = J.priceMat(1:end-1);
for f = {@DataCleanDCE_MDCEV,@DataCleanVCE}
    name = func2str(f{1});
    [~,~,R,Eo] = evalc('f{1}(I,E0)');
    assert(isfinite(R.MDCEV0.LL) && Eo.Draws == 6 && Eo.NSdSim == 1e4 && Eo.Profile == 1 && Eo.HessEstFix == 0,'%s: defaults.',name);
    [~,~,R,Eo,O] = evalc('f{1}(I,E)');
    assert(isfinite(R.MDCEV0.LL) && O.StepTolerance == 1e-9,'%s: StepTolerance.',name);
    assert(Eo.Draws == 3 && Eo.NSdSim == 500 && Eo.Profile == 2,'%s: options given by the user were replaced.',name);
    Eb = E0; Eb.BActive = [1 1 1 1 1 1 0]; % constraints of the full model (3 attributes, 3 profile parameters, scale)
    [~,~,R,Eo] = evalc('f{1}(I,Eb)');
    assert(isfinite(R.MDCEV0.LL) && isequal(Eo.BActive,Eb.BActive),'%s: BActive given before the call.',name);
    txt = evalc('try, f{1}(J,E0); failed = false; catch, failed = true; end');
    assert(failed && contains(txt,'INPUT.priceMat has incorrect length') && count(txt,'incorrect length') == 1,'%s: message for a field of wrong length.',name);
    Eempty = E0; Eempty.NumGrad = []; Eempty.HessEstFix = []; Eempty.ApproxHess = []; Eempty.RealMin = []; Eempty.ConstVarActive = [];
    [~,~,~,Eo] = evalc('f{1}(I,Eempty)');
    assert(Eo.NumGrad == 0 && Eo.HessEstFix == 0 && Eo.ApproxHess == 1 && Eo.RealMin == 0 && Eo.ConstVarActive == 0,'%s: empty option values.',name);
end

fprintf('DATACLEAN_OPTIONS_TESTS_PASS\n');
end

function cleanup(fmt,figs)
format(fmt);
delete(setdiff(findall(0,'Type','figure'),figs));
end
