function test_option_values
% A value of NumGrad, HessEstFix, ApproxHess, RealMin or Draws that is not
% allowed is replaced by the default as before, now with one warning each
% (DCE:InvalidOptionValue) that names the option, the value given and the
% value used. Values of the wrong type (texts, vectors) are treated in the same
% way, and an empty value counts as not given. The DataClean part needs the DCE
% package on the path.
state = warning; restore = onCleanup(@() warning(state)); %#ok<NASGU>
warning('on','DCE:InvalidOptionValue');

% the message
lastwarn('');
txt = evalc('dceWarnOptionValue(struct(''Draws'',9),''Draws'',6)');
[msg,id] = lastwarn;
assert(strcmp(id,'DCE:InvalidOptionValue') && strcmp(msg,'EstimOpt.Draws = 9 is not a valid value - using 6.') && count(txt,'Warning:') == 1);
lastwarn('');
evalc('dceWarnOptionValue(struct(''Draws'',''sobol''),''Draws'',6)');
assert(strcmp(lastwarn,'EstimOpt.Draws = ''sobol'' is not a valid value - using 6.'));
evalc('dceWarnOptionValue(struct(''HessEstFix'',[1 2]),''HessEstFix'',0)');
assert(strcmp(lastwarn,'EstimOpt.HessEstFix = [1 2] is not a valid value - using 0.'));
% nothing when the field is missing or empty, with Display = 0, or switched off
lastwarn('');
txt = [evalc('dceWarnOptionValue(struct(),''Draws'',6)'),evalc('dceWarnOptionValue(struct(''Draws'',[]),''Draws'',6)'), ...
    evalc('dceWarnOptionValue(struct(''Draws'',9,''Display'',0),''Draws'',6)')];
assert(isempty(txt) && isempty(lastwarn));
warning('off','DCE:InvalidOptionValue');
assert(isempty(evalc('dceWarnOptionValue(struct(''Draws'',9),''Draws'',6)')));
warning('on','DCE:InvalidOptionValue');
assert(isempty(evalc('dceWarnOptionValue(''text'',''Draws'',6)'))); % never an error

% values of the wrong type and empty values
E = struct('NP',5,'Draws',"sobol",'HessEstFix',"3",'NumGrad',[0 1],'RealMin',{{1}},'ApproxHess',[],'eps',[],'NoScalingW',[],'RobustStd',[],'StepTolerance',1e-9);
[txt,Eo] = evalc('dceCleanOptions(E)');
assert(isequal(Eo,struct('NP',5,'StepTolerance',1e-9)) && count(txt,'is not a valid value') == 4 && contains(txt,'EstimOpt.Draws = "sobol" is not a valid value - using 6.') && contains(txt,'EstimOpt.HessEstFix = "3" is not a valid value - using 0.'));
E = struct('Display','off','Draws',[3 4]);
[txt,Eo] = evalc('dceCleanOptions(E)');
assert(isempty(fieldnames(Eo)) && contains(txt,'EstimOpt.Display = ''off'' is not a valid value - using 1.') && contains(txt,'EstimOpt.Draws = [3 4] is not a valid value - using 6.'));
E = struct('Display',0,'Draws',9);
[txt,Eo] = evalc('dceCleanOptions(E)');
assert(isequal(Eo,struct('Display',0)) && isempty(txt)); % replaced all the same with Display = 0
E = struct('Display',false,'Draws',3,'HessEstFix',5,'NumGrad',true,'ConstVarActive',1,'eps',1e-9,'NoScalingW',1);
assert(isequal(dceCleanOptions(E),E));
Eo = dceCleanOptions(struct('NAlt',uint8(3),'NCT',int32(4),'NP',single(5)));
assert(isa(Eo.NAlt,'double') && isa(Eo.NCT,'double') && isa(Eo.NP,'double') && isequal(Eo,struct('NAlt',3,'NCT',4,'NP',5)));
% names as strings or in a char array
Eo = dceCleanOptions(struct('NamesA',["a","b c"],'NamesM',['x ';'yz'],'NamesS',{{"s",'t'}},'NamesC',{{'c';'d'}},'NamesStr','','NamesSites',"x"));
assert(iscellstr(Eo.NamesA) && iscellstr(Eo.NamesS) && isequal(Eo,struct('NamesA',{{'a','b c'}},'NamesM',{{'x';'yz'}},'NamesS',{{'s','t'}},'NamesC',{{'c';'d'}},'NamesStr','','NamesSites',"x")) && isstring(Eo.NamesSites)); %#ok<ISCLSTR>
[txt,Eo] = evalc('dceCleanOptions(struct(''ConstVarActive'',2))');
assert(isempty(fieldnames(Eo)) && contains(txt,'EstimOpt.ConstVarActive = 2 is not a valid value - using 0.'));

if exist('MNL','file') ~= 2 || exist('MDCEV','file') ~= 2
    fprintf('OPTION_VALUES_TESTS_PASS (DataClean functions skipped, DCE is not on the path)\n');
    return
end
fmt = format; figs = findall(0,'Type','figure');
tidy = onCleanup(@() cleanup(fmt,figs)); %#ok<NASGU>
rng(11); NP = 40; NCT = 3; NAlt = 3; n = NP*NCT*NAlt;
Xa = [randn(n,1),randi(4,n,1)];
U = reshape(Xa*[0.8;-0.5],NAlt,[])-log(-log(rand(NAlt,NP*NCT)));
[~,ch] = max(U,[],1); Y = zeros(NAlt,NP*NCT); Y(sub2ind(size(Y),ch,1:NP*NCT)) = 1;
N = 90; Q = repmat([.7 0 .5;0 .8 .6;1 1.2 1],1,N/3); P = [ones(1,N);1.2+.1*sin(1:N);2*ones(1,N)];
X = reshape(.2*sin(1:3*N*3),3*N,3); X(3:3:end,1) = 1;
data = {struct('Y',Y(:),'Xa',Xa),struct('Y',Q(:),'priceMat',P(:),'I',2000*ones(3*N,1),'Xa',X)};
opts = {struct('NP',NP,'NCT',NCT,'NAlt',NAlt),struct('NP',30,'NCT',3,'NAlt',3)};
% function, data set, a HessEstFix value it does not allow
cleaners = {@DataCleanDCE,1,7;@DataCleanDCE2,1,7;@DataCleanDCE_MDCEV,2,4;@DataCleanVCE,2,4};
for k = 1:size(cleaners,1)
    f = cleaners{k,1}; name = func2str(f); I = data{cleaners{k,2}}; E0 = opts{cleaners{k,2}};
    E0.SaveTxtOutput = 0; E0.OutputDir = tempdir; E0.ProjectName = 'tools_test';
    % allowed values: no warning
    E = E0; E.NumGrad = 1; E.HessEstFix = 1; E.ApproxHess = 0; E.RealMin = 1; E.Draws = 3;
    txt = evalc('f(I,E);');
    assert(~contains(txt,'is not a valid value'),'%s: warning for allowed values.',name);
    % values that are not allowed
    E = E0; E.NumGrad = 3; E.HessEstFix = cleaners{k,3}; E.ApproxHess = 2; E.RealMin = 9; E.Draws = 9;
    [txt,~,~,Eo] = evalc('f(I,E)');
    assert(Eo.NumGrad == 0 && Eo.HessEstFix == 0 && Eo.ApproxHess == 1 && Eo.RealMin == 0 && Eo.Draws == 6,'%s: the values used have changed.',name);
    expected = {'EstimOpt.NumGrad = 3 is not a valid value - using 0.',sprintf('EstimOpt.HessEstFix = %d is not a valid value - using 0.',cleaners{k,3}), ...
        'EstimOpt.ApproxHess = 2 is not a valid value - using 1.','EstimOpt.RealMin = 9 is not a valid value - using 0.','EstimOpt.Draws = 9 is not a valid value - using 6.'};
    for i = 1:numel(expected)
        assert(count(txt,expected{i}) == 1,'%s: expected once "%s".',name,expected{i});
    end
    assert(count(txt,'is not a valid value') == 5,'%s: %d warnings instead of 5.',name,count(txt,'is not a valid value'));
    E.Display = 0;
    txt = evalc('f(I,E);');
    assert(~contains(txt,'is not a valid value'),'%s: warning although Display = 0.',name);
    % a value that is not a scalar is not valid; an empty one means "not given"
    E = E0; E.NumGrad = [0 1]; E.HessEstFix = [];
    [txt,~,~,Eo] = evalc('f(I,E)');
    assert(count(txt,'EstimOpt.NumGrad = [0 1] is not a valid value - using 0.') == 1 && count(txt,'is not a valid value') == 1 && Eo.NumGrad == 0 && Eo.HessEstFix == 0,'%s: vector and empty values.',name);
    E = E0; for n = {'Display','eps','FunctionTolerance','StepTolerance','OptimalityTolerance','NoScalingW','RobustStd'}, E.(n{1}) = []; end
    Iw = I; Iw.W = 2*ones(numel(I.Y),1);
    [txt,Jo,~,Eo,O] = evalc('f(Iw,E)');
    assert(Eo.Display == 1 && Eo.RobustStd == 0 && O.StepTolerance == 1e-6 && O.FunctionTolerance == 1e-6 && all(Jo.W == 1) && ~contains(txt,'is not a valid value'),'%s: empty values of Display, the tolerances, NoScalingW and RobustStd.',name);
    E = E0; E.Draws = "sobol"; E.Display = 'off'; % the defaults are those of the draws that are used
    [txt,~,~,Eo] = evalc('f(I,E)');
    assert(Eo.Draws == 6 && Eo.NRep == 1024 && Eo.HaltonSkip == 0 && Eo.Display == 1 && count(txt,'is not a valid value') == 2,'%s: texts instead of numbers.',name);
end

% names of the attributes given as strings, before DataCleanDCE or before the model: the model stopped after the estimation, when the table was built
work = tempname; mkdir(work); tidyWork = onCleanup(@() rmdir(work,'s')); %#ok<NASGU>
for names = {["quality";"cost"],["quality","cost"],{"quality","cost"},['quality';'cost   ']}
    E = opts{1}; E.SaveTxtOutput = 0; E.OutputDir = work; E.ProjectName = 'names'; E.NamesA = names{1};
    [~,Jo,R,Eo,O] = evalc('DataCleanDCE(data{1},E)'); Eo.HessEstFix = 1; [txt,M] = evalc('MNL(Jo,R,Eo,O)');
    assert(iscellstr(Eo.NamesA) && any(strcmp(M.R_out(:,1),'cost')) && contains(txt,'quality'),'MNL with names of class %s.',class(names{1})); %#ok<ISCLSTR>
    if isstring(names{1}) % also the names of covariates, which are in the headings
        Jo.Xm = repelem(mod((1:NP)',2),NCT*NAlt,1); Eo.NamesM = {'even'}; [~,M] = evalc('MNL(Jo,R,Eo,O)');
        Eo.NamesA = names{1}; Eo.NamesM = "even"; [~,M2] = evalc('MNL(Jo,R,Eo,O)');
        assert(isequal(M2.R_out(:,1),M.R_out(:,1)) && isequaln(M2.R_out(1:4,:),M.R_out(1:4,:)) && any(strcmp(M2.R_out,'even'),'all'),'MNL with string names given after DataCleanDCE.'); % names and headings
    end
end

fprintf('OPTION_VALUES_TESTS_PASS (4 DataClean functions)\n');
end

function cleanup(fmt,figs)
format(fmt);
delete(setdiff(findall(0,'Type','figure'),figs));
end
