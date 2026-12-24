function test_check_data
% dceCheckData, which the DataClean functions call first: data that cannot
% have the format the models assume stop with an error that has an
% identifier (DCE:Data:...) instead of being estimated, and correct data
% pass without a message. The part with the DataClean functions needs the
% DCE package on the path.
state = warning; restore = onCleanup(@() warning(state)); %#ok<NASGU>
ids = {'DCE:Data:TasksWithoutChoice','DCE:Data:VariesWithinRespondent','DCE:Data:XaNotFinite'};
for i = 1:3, warning('on',ids{i}); end
warning('off','backtrace');

NAlt = 3; NCT = 4; NP = 5; N = NAlt*NCT*NP;
rng(7);
ch = randi(NAlt,1,NCT*NP); ch(1:2) = [3 1]; ch(3:4) = [1 1];
Ym = zeros(NAlt,NCT*NP); Ym(sub2ind(size(Ym),ch,1:NCT*NP)) = 1;
I0 = struct('Y',Ym(:),'Xa',randn(N,2));
E0 = struct('NAlt',NAlt,'NCT',NCT,'NP',NP);
ID = kron((1:NP)',ones(NAlt*NCT,1)); CT = repmat(kron((1:NCT)',ones(NAlt,1)),NP,1); ALT = repmat((1:NAlt)',NCT*NP,1);

%% correct data pass without a message and unchanged, with and without identifiers
lastwarn('');
[txt,Io] = evalc('dceCheckData(I0,E0,''DataCleanDCE'')');
assert(isequal(Io,I0) && isempty(lastwarn) && isempty(txt));
I = I0; I.ID = ID; I.CT = CT; I.ALT = ALT; I.MissingInd = zeros(N,1); I.Xc = kron(randn(NP,2),ones(NAlt*NCT,1)); I.W = kron(rand(NP,1),ones(NAlt*NCT,1));
[txt,Io] = evalc('dceCheckData(I,E0)');
assert(isequal(Io,I) && isempty(lastwarn) && isempty(txt));
% identifiers that are not numbers are returned as numbers
I.ID = "r" + string(ID); I.ALT = categorical(ALT); I.CT = cellstr(num2str(CT));
Io = dceCheckData(I,E0);
assert(isequal(Io.ID,ID) && isequal(Io.ALT,ALT) && isequal(Io.CT,CT) && isempty(lastwarn));
% missing data as described in the help text of DataCleanDCE
I = I0; I.Y(1:NAlt) = NaN; I.Y(NAlt+find(I.Y(NAlt+1:2*NAlt) == 0,1)) = NaN; % a task without an answer, an alternative that was not available
[txt,Io] = evalc('dceCheckData(I,E0)');
assert(isequaln(Io,I) && isempty(lastwarn) && isempty(txt));
I = I0; I.Y(1:NAlt) = [9;9;9]; I.MissingInd = zeros(N,1); I.MissingInd(1:NAlt) = 1; % anything in rows that are marked
[txt,Io] = evalc('dceCheckData(I,E0)');
assert(isequal(Io,I) && isempty(lastwarn) && isempty(txt));

%% errors
E = rmfield(E0,'NAlt'); expectError(@() dceCheckData(I0,E),'DCE:Data:Dimensions','EstimOpt.NAlt');
E = E0; E.NP = 4.5; expectError(@() dceCheckData(I0,E),'DCE:Data:Dimensions','4.5');
E = E0; E.NCT = 0; expectError(@() dceCheckData(I0,E),'DCE:Data:Dimensions','EstimOpt.NCT');
expectError(@() dceCheckData(rmfield(I0,'Y'),E0),'DCE:Data:MissingField','INPUT.Y');
E = E0; E.NCT = 5; expectError(@() dceCheckData(I0,E),'DCE:Data:RowCount','3*5*5 = 75');
I = I0; I.MissingInd = zeros(N-1,1); expectError(@() dceCheckData(I,E0),'DCE:Data:RowCount','INPUT.MissingInd');
I = I0; I.MissingInd = zeros(N,1); I.MissingInd(4) = 2; expectError(@() dceCheckData(I,E0),'DCE:Data:MissingInd','row 4');
I = I0; I.Y = reshape(repmat(ch,NAlt,1),N,1); % the number of the chosen alternative in every row
expectError(@() dceCheckData(I,E0),'DCE:Data:YCoding','INPUT.Y must be 1 in the row of the chosen alternative');
I = I0; I.Y(7) = 0.5; expectError(@() dceCheckData(I,E0),'DCE:Data:YCoding','row 7 with the value 0.5');
I = I0; I.Y(1:NAlt) = [1;1;0]; expectError(@() dceCheckData(I,E0),'DCE:Data:MultipleChoices','choice task 1 of respondent 1 (rows 1 to 3)');
E = E0; E.NAlt = 4; E.NCT = 3; % a wrong NAlt and NCT with the right product
expectError(@() dceCheckData(I0,E),'DCE:Data:MultipleChoices','EstimOpt.NAlt = 4');
p = reshape(permute(reshape(1:N,NAlt,NCT,NP),[2 1 3]),N,1); % rows sorted by respondent, alternative, choice task
I = I0; I.Y = I0.Y(p); I.Xa = I0.Xa(p,:);
expectError(@() dceCheckData(I,E0),'DCE:Data:MultipleChoices','rows that are not sorted');
I = I0; I.Y(:) = 0; expectError(@() dceCheckData(I,E0),'DCE:Data:NoObservations','nothing to estimate');
I = I0; I.Y(1:NAlt) = 0; I.MissingInd = zeros(N,1); I.MissingInd(N-NAlt+1:N) = 1; % INPUT.MissingInd is used, but does not mark the first task
expectError(@() dceCheckData(I,E0),'DCE:Data:TasksWithoutChoice','choice task 1 of respondent 1');
I = I0; I.MissingInd = zeros(N,1); I.MissingInd(find(I.Y(1:NAlt) == 1)) = 1; %#ok<FNDSB> % the chosen alternative marked as not available
expectError(@() dceCheckData(I,E0),'DCE:Data:TasksWithoutChoice','not marked in INPUT.MissingInd');
% identifiers
I = I0; I.ID = repmat(kron((1:NP)',ones(NAlt,1)),NCT,1); % rows sorted by choice task, respondent, alternative
expectError(@() dceCheckData(I,E0),'DCE:Data:RespondentOrder','rows 1 to 12');
I = I0; I.ID = kron([1 2 3 1 5]',ones(NAlt*NCT,1)); expectError(@() dceCheckData(I,E0),'DCE:Data:RespondentOrder','rows 1 to 12 and in rows 37 to 48');
I = I0; I.ID = ID(1:N-1); expectError(@() dceCheckData(I,E0),'DCE:Data:RowCount','INPUT.ID');
I = I0; I.ID = ID; I.ID(5) = NaN; expectError(@() dceCheckData(I,E0),'DCE:Data:RowCount','missing values');
I = I0; I.CT = repmat(repmat((1:NCT)',NAlt,1),NP,1); expectError(@() dceCheckData(I,E0),'DCE:Data:TaskOrder','rows 1 to 3');
I = I0; I.CT = repmat(kron([1 1 2 3]',ones(NAlt,1)),NP,1); expectError(@() dceCheckData(I,E0),'DCE:Data:TaskOrder','two choice tasks of respondent 1');
I = I0; I.ALT = repmat([1;1;2],NCT*NP,1); expectError(@() dceCheckData(I,E0),'DCE:Data:AlternativeOrder','rows 1 to 3');

%% warnings: nothing is changed
I = I0; I.Y(1:NAlt) = 0; % a task with Y = 0 in all rows, INPUT.MissingInd not used
[txt,Io,id] = withWarning(@() dceCheckData(I,E0));
assert(strcmp(id,'DCE:Data:TasksWithoutChoice') && isequal(Io,I) && contains(txt,'1 of 20 choice tasks have no chosen alternative') && count(txt,'Warning:') == 1);
I = I0; I.Xc = randn(N,1); I.W = rand(N,1);
[txt,Io,id] = withWarning(@() dceCheckData(I,E0));
assert(strcmp(id,'DCE:Data:VariesWithinRespondent') && isequal(Io,I) && contains(txt,'INPUT.Xc: 5 of 5 respondents') && contains(txt,'INPUT.W: 5 of 5 respondents') && count(txt,'Warning:') == 1);
I = I0; I.Xc = kron((1:NP)',ones(NAlt*NCT,1)); I.Xc(2:5) = NaN; % NaN in some rows of a respondent is not a difference
[~,~,id] = withWarning(@() dceCheckData(I,E0));
assert(isempty(id));
I = I0; I.Xa(5,2) = NaN;
[txt,Io,id] = withWarning(@() dceCheckData(I,E0));
assert(strcmp(id,'DCE:Data:XaNotFinite') && isequaln(Io,I) && contains(txt,'row 5, column 2'));
I = I0; r = find(I.Y(4:6) == 0,1)+3; I.Xa(r,2) = NaN; I.Y(r) = NaN; % an alternative that was not available
[~,~,id] = withWarning(@() dceCheckData(I,E0));
assert(isempty(id));
warning('off','DCE:Data:XaNotFinite');
I = I0; I.Xa(5,2) = NaN;
assert(isempty(evalc('dceCheckData(I,E0)')));
warning('on','DCE:Data:XaNotFinite');

%% quantities (DataCleanDCE_MDCEV, DataCleanVCE): INPUT.Y is not checked, the rest is
I = I0; I.Y = 3*rand(N,1); I.ID = ID;
[txt,Io] = evalc('dceCheckData(I,E0,''DataCleanDCE_MDCEV'',false)');
assert(isequal(Io,I) && isempty(txt));
I.ID = ID(end:-1:1); I.ID(1:2) = I.ID([13 14]);
expectError(@() dceCheckData(I,E0,'DataCleanDCE_MDCEV',false),'DCE:Data:RespondentOrder','rows 1 to 12');
E = E0; E.NP = 6; expectError(@() dceCheckData(I,E,'DataCleanDCE_MDCEV',false),'DCE:Data:RowCount','3*4*6 = 72');

%% the help texts describe the format
names = {'DataCleanDCE','DataCleanDCE2','DataCleanDCE_MDCEV','DataCleanVCE'};
for i = 1:4
    h = help(names{i});
    assert(contains(h,'of every choice task') && contains(h,'INPUT') && ~contains(h,'tmp_DataCleanDCE'),'help %s does not describe the data.',names{i});
end

%% the DataClean functions
if exist('MNL','file') ~= 2 || exist('MDCEV','file') ~= 2
    fprintf('CHECK_DATA_TESTS_PASS (dceCheckData alone; the DCE package is not on the path)\n');
    return
end
fmt = format; figs = findall(0,'Type','figure');
restoreFormat = onCleanup(@() cleanup(fmt,figs)); %#ok<NASGU>
rng(11); NP = 40; NCT = 3; NAlt = 3; N = NP*NCT*NAlt;
Xa = [randn(N,1),randi(4,N,1)];
U = reshape(Xa*[0.8;-0.5],NAlt,[])-log(-log(rand(NAlt,NP*NCT)));
[~,ch] = max(U,[],1); ch(1:2) = [3 1]; Ym = zeros(NAlt,NP*NCT); Ym(sub2ind(size(Ym),ch,1:NP*NCT)) = 1;
I0 = struct('Y',Ym(:),'Xa',Xa);
E0 = struct('NP',NP,'NCT',NCT,'NAlt',NAlt,'Display',0,'SaveTxtOutput',0,'OutputDir',tempdir,'ProjectName','tools_test');
ID = kron((1:NP)',ones(NAlt*NCT,1));
for f = {@DataCleanDCE,@DataCleanDCE2}
    name = func2str(f{1});
    [~,~,R0,Eo] = evalc('f{1}(I0,E0)');
    assert(Eo.NObs == NP*NCT,'%s: correct data.',name);
    % identifiers change nothing
    I = I0; I.ID = "id" + string(ID); I.CT = repmat(kron((1:NCT)',ones(NAlt,1)),NP,1); I.ALT = repmat(["a";"b";"c"],NP*NCT,1);
    lastwarn('');
    [txt,Io,R] = evalc('f{1}(I,E0)');
    assert(abs(R.MNL0.LL-R0.MNL0.LL) < 1e-6 && isequal(Io.ID,ID) && isnumeric(Io.ALT) && ~contains(txt,'is not a field that the package reads'),'%s: data with identifiers.',name);
    % the number of the chosen alternative in every row: an error, not a model with LL = 0
    I = I0; I.Y = reshape(repmat(ch,NAlt,1),N,1);
    expectError(@() quiet(f{1},I,E0),'DCE:Data:YCoding','recode');
    % wrong NAlt and NCT with the right product: an error, not estimates from what is left
    E = E0; E.NAlt = 9; E.NCT = 1;
    expectError(@() quiet(f{1},I0,E),'DCE:Data:MultipleChoices','EstimOpt.NAlt = 9');
    % rows sorted by choice task first: found when INPUT.ID is given
    p = reshape(permute(reshape(1:N,NAlt,NCT,NP),[1 3 2]),N,1);
    I = I0; I.Y = I0.Y(p); I.Xa = I0.Xa(p,:); I.ID = ID(p);
    expectError(@() quiet(f{1},I,E0),'DCE:Data:RespondentOrder','INPUT.ID has 3 different values in rows 1 to 9');
    % a task with Y = 0 in all rows: treated as a task without an answer as before, now with a warning that says so
    I = I0; I.Y(1:NAlt) = 0;
    [txt,Io,~,Eo] = evalc('f{1}(I,E0)');
    assert(contains(txt,'1 of 120 choice tasks have no chosen alternative') && Eo.NObs == NP*NCT-1 && all(isnan(Io.Y(1:NAlt))) && ~contains(txt,'Dataset not complete'),'%s: a choice task with Y = 0 in all rows.',name);
    % the same task marked with NaN: no warning
    I.Y(1:NAlt) = NaN;
    [txt,~,~,Eo2] = evalc('f{1}(I,E0)');
    assert(~contains(txt,'no chosen alternative') && Eo2.NObs == NP*NCT-1,'%s: a choice task with NaN in all rows.',name);
end
for f = {@DataCleanDCE_MDCEV,@DataCleanVCE}
    I = I0; I.Y = rand(N,1); I.ID = ID(end:-1:1); I.ID(1:2) = I.ID([10 11]);
    expectError(@() quiet(f{1},I,E0),'DCE:Data:RespondentOrder','INPUT.ID');
    expectError(@() quiet(f{1},I0,rmfield(E0,'NP')),'DCE:Data:Dimensions','EstimOpt.NP');
end

fprintf('CHECK_DATA_TESTS_PASS (dceCheckData and 4 DataClean functions)\n');
end

function expectError(fun,id,part)
try
    fun();
catch ME
    assert(strcmp(ME.identifier,id),'Expected the error %s, got %s: %s',id,ME.identifier,ME.message);
    assert(contains(ME.message,part),'The message of %s does not contain "%s": %s',id,part,ME.message);
    return
end
error('test_check_data:noError','Expected the error %s, but nothing was raised.',id);
end

function [txt,out,id] = withWarning(fun)
lastwarn('');
[txt,out] = evalc('fun()');
[~,id] = lastwarn;
end

function quiet(f,I,E)
evalc('f(I,E)');
end

function cleanup(fmt,figs)
format(fmt);
delete(setdiff(findall(0,'Type','figure'),figs));
end
