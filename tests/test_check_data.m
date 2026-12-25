function test_check_data
% dceCheckData, which the DataClean functions call first: data that cannot
% have the format the models assume stop with an error that has an
% identifier (DCE:Data:...) instead of being estimated, and correct data
% pass without a message. The part with the DataClean functions needs the
% DCE package on the path.
state = warning; restore = onCleanup(@() warning(state)); %#ok<NASGU>
ids = {'DCE:Data:TasksWithoutChoice','DCE:Data:VariesWithinRespondent','DCE:Data:XaNotFinite','DCE:Data:AlternativeOrder','DCE:Data:RespondentOrder','DCE:Data:RowCount'};
for i = 1:numel(ids), warning('on',ids{i}); end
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
I = I0; I.ID = ID; I.CT = CT; I.ALT = ALT; I.Crds = rand(NP,2); I.Crds2 = rand(NP,1); I.MissingInd = zeros(N,1); I.Xc = kron(randn(NP,2),ones(NAlt*NCT,1)); I.W = kron(rand(NP,1),ones(NAlt*NCT,1));
[txt,Io] = evalc('dceCheckData(I,E0)');
assert(isequal(Io,I) && isempty(lastwarn) && isempty(txt));
% identifiers that are not numbers are returned as numbers
I.ID = "r" + string(ID); I.ALT = categorical(ALT); I.CT = cellstr(num2str(CT));
Io = dceCheckData(I,E0);
assert(isequal(Io.ID,ID) && isequal(Io.ALT,ALT) && isequal(Io.CT,CT) && isempty(lastwarn));
I.ID = num2str(ID,'%03d'); I.ALT = repmat(['a';'b';'c'],NCT*NP,1); Io = dceCheckData(I,E0); % texts in a char array
assert(isequal(Io.ID,ID) && isequal(Io.ALT,ALT) && isempty(lastwarn),'%s',lastwarn);
% one identifier for each respondent, as in INPUT.Crds
I = I0; I.ID = 100+(1:NP)'; assert(isequal(dceCheckData(I,E0),I) && isempty(lastwarn),'%s',lastwarn);
% missing data as described in the help text of DataCleanDCE
I = I0; I.Y(1:NAlt) = NaN; I.Y(NAlt+find(I.Y(NAlt+1:2*NAlt) == 0,1)) = NaN; % a task without an answer, an alternative that was not available
[txt,Io] = evalc('dceCheckData(I,E0)');
assert(isequaln(Io,I) && isempty(lastwarn) && isempty(txt));
I = I0; I.Y(1:NAlt) = [9;9;9]; I.MissingInd = zeros(N,1); I.MissingInd(1:NAlt) = 1; % anything in rows that are marked
[txt,Io] = evalc('dceCheckData(I,E0)');
assert(isequal(Io,I) && isempty(lastwarn) && isempty(txt));
% an unbalanced panel filled up by ExtendData: the rows it adds are NaN in every column, also in the identifiers
D = [ID,CT,ALT,I0.Y,I0.Xa,kron(randn(NP,1),ones(NAlt*NCT,1))]; D((ID == 2 & CT > 2) | (ID == 4 & CT == 4),:) = [];
D = ExtendData(D,1);
I = struct('ID',D(:,1),'CT',D(:,2),'ALT',D(:,3),'Y',D(:,4),'Xa',D(:,5:6),'Xc',D(:,7));
[txt,Io] = evalc('dceCheckData(I,E0)');
assert(isequaln(Io,I) && sum(isnan(I.ID)) == 3*NAlt && isempty(lastwarn) && isempty(txt));
I.ID = string(I.ID); Io = dceCheckData(I,E0);
assert(isequaln(Io.ID,D(:,1)) && isempty(lastwarn));

% rows instead of columns: returned as columns
I = I0; I.Y = I0.Y'; I.W = ones(1,N); I.MissingInd = zeros(1,N); I.ID = ID'; I.ALT = ALT';
Io = dceCheckData(I,E0);
assert(isequal(Io,struct('Y',I0.Y,'Xa',I0.Xa,'W',ones(N,1),'MissingInd',zeros(N,1),'ID',ID,'ALT',ALT)) && isempty(lastwarn));
% other alternatives in every choice task: their order says nothing
I = I0; I.ALT = ALT; I.ALT(NAlt+1:2*NAlt) = [9 7 8];
assert(isequal(dceCheckData(I,E0),I) && isempty(lastwarn));
% the first choice task of a respondent has no answer and no values: what describes the respondent is read from the first row that is used
I = I0; I.Y(1:NAlt) = NaN; I.Xc = ID; I.W = 1+ID; I.Xc(1:NAlt) = NaN; I.W(1:NAlt) = NaN;
assert(isequaln(dceCheckData(I,E0),I) && isempty(lastwarn),'%s',lastwarn);
I = I0; I.MissingInd = double((1:N)' <= NAlt); I.Xc = ID; I.W = 1+ID; I.Xc(1:NAlt) = 0; I.W(1:NAlt) = 0;
assert(isequal(dceCheckData(I,E0),I) && isempty(lastwarn),'%s',lastwarn);

%% errors
E = rmfield(E0,'NAlt'); expectError(@() dceCheckData(I0,E),'DCE:Data:Dimensions','EstimOpt.NAlt');
E = E0; E.NP = 4.5; expectError(@() dceCheckData(I0,E),'DCE:Data:Dimensions','4.5');
E = E0; E.NCT = 0; expectError(@() dceCheckData(I0,E),'DCE:Data:Dimensions','EstimOpt.NCT');
expectError(@() dceCheckData(rmfield(I0,'Y'),E0),'DCE:Data:MissingField','INPUT.Y');
E = E0; E.NCT = 5; expectError(@() dceCheckData(I0,E),'DCE:Data:RowCount','3*5*5 = 75');
I = I0; I.Y = table(I0.Y,'VariableNames',{'choice'}); expectError(@() dceCheckData(I,E0),'DCE:Data:NotNumeric','INPUT.Y is a table');
I = I0; I.Xm = num2cell(ID); expectError(@() dceCheckData(I,E0),'DCE:Data:NotNumeric','INPUT.Xm is a cell');
for name = {'Xm','Xs','Xt','Xc','Xstr','Xmea','Xmea_exp','W'} % one row for each respondent instead of one for each row of the data
    I = I0; I.(name{1}) = randn(NP,1); expectError(@() dceCheckData(I,E0),'DCE:Data:RowCount',sprintf('INPUT.%s has 5 rows',name{1}));
    I.(name{1}) = []; assert(isequal(dceCheckData(I,E0),I)); % empty: not given
end
for name = {'Y','W','MissingInd'} % an array of another shape with the right number of elements
    I = I0; I.(name{1}) = reshape(I0.Y,NAlt,[]); expectError(@() dceCheckData(I,E0),'DCE:Data:RowCount',['INPUT.',name{1},' is an array of size [3 20]']);
end
I = I0; I.ID = reshape(ID,NAlt,[]); I.CT = reshape(CT,NAlt,[]); I.ALT = reshape(ALT,NAlt,NCT,NP); lastwarn(''); Io = dceCheckData(I,E0); % identifiers: their order is checked
assert(isequal(Io.ID,ID) && isequal(Io.CT,CT) && isequal(Io.ALT,ALT) && isempty(lastwarn),'%s',lastwarn);
I.CT = reshape(CT,NAlt,[])'; expectError(@() dceCheckData(I,E0),'DCE:Data:TaskOrder','INPUT.CT has');
I = I0; I.ID = char("respondent"+(1:NP)'+" "); assert(numel(I.ID) == N); Io = dceCheckData(I,E0); % one text for each respondent
assert(isequal(Io.ID,(1:NP)') && isempty(lastwarn),'%s',lastwarn);
I = I0; I.W = ones(NP,1); expectError(@() dceCheckData(I,E0),'DCE:Data:RowCount','has to be called with the original data');
I = I0; I.MissingInd = zeros(N-1,1); expectError(@() dceCheckData(I,E0),'DCE:Data:RowCount','INPUT.MissingInd');
I = I0; I.MissingInd = zeros(N,1); I.MissingInd(4) = 2; expectError(@() dceCheckData(I,E0),'DCE:Data:MissingInd','row 4');
I = I0; I.Y = reshape(repmat(ch,NAlt,1),N,1); % the number of the chosen alternative in every row
expectError(@() dceCheckData(I,E0),'DCE:Data:YCoding','INPUT.Y must be 1 in the row of the chosen alternative');
I = I0; I.Y(7) = 0.5; expectError(@() dceCheckData(I,E0),'DCE:Data:YCoding','row 7 with the value 0.5');
I = I0; I.Y(1:NAlt) = [1;1;0]; expectError(@() dceCheckData(I,E0),'DCE:Data:MultipleChoices','choice task 1 of respondent 1 (rows 1 to 3)');
I.MissingInd = double((1:N)' <= NAlt); assert(isequal(dceCheckData(I,E0),I)); % what the message recommends for a few choice tasks with two answers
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
I = I0; I.ID = repmat(datetime(2026,1,1),N,1); expectError(@() dceCheckData(I,E0),'DCE:Data:NotNumeric','INPUT.ID is a datetime');
I = I0; I.ID = ID; I.ID(5) = NaN; expectError(@() dceCheckData(I,E0),'DCE:Data:RowCount','missing values');
I = I0; I.CT = repmat(repmat((1:NCT)',NAlt,1),NP,1); expectError(@() dceCheckData(I,E0),'DCE:Data:TaskOrder','rows 1 to 3');
I = I0; I.CT = repmat(kron([1 1 2 3]',ones(NAlt,1)),NP,1); expectError(@() dceCheckData(I,E0),'DCE:Data:TaskOrder','two choice tasks of respondent 1');
I = I0; I.ALT = repmat([1;1;2],NCT*NP,1); expectError(@() dceCheckData(I,E0),'DCE:Data:AlternativeOrder','rows 1 to 3');

% weights
for w = {NaN,-1,Inf}
    I = I0; I.W = ones(N,1); I.W(13) = w{1}; expectError(@() dceCheckData(I,E0),'DCE:Data:Weights','respondent 2 (row 13)');
    I.Y(13:24) = NaN; assert(isequaln(dceCheckData(I,E0),I)); % a respondent without an answer is removed
    I = I0; I.W = ones(N,1); I.Y(13:15) = NaN; I.W(16) = w{1}; expectError(@() dceCheckData(I,E0),'DCE:Data:Weights','respondent 2 (row 16)'); % the first row that is used
end

%% warnings: nothing is changed
I = I0; I.ALT = ALT; I.ALT([13 14]) = I.ALT([14 13]); % another order of the alternatives in one choice task
[txt,Io,id] = withWarning(@() dceCheckData(I,E0));
assert(strcmp(id,'DCE:Data:AlternativeOrder') && isequal(Io,I) && contains(txt,'INPUT.ALT in rows 13 to 15 has another order than in rows 1 to 3') && count(txt,'Warning:') == 1);
E = E0; E.NCT = 1; E.NP = NCT*NP; I = I0; I.ID = ID; I.CT = CT; % choice tasks as independent observations: allowed
[txt,Io,id] = withWarning(@() dceCheckData(I,E));
assert(strcmp(id,'DCE:Data:RespondentOrder') && isequal(Io,I) && contains(txt,'INPUT.ID has 5 different values and EstimOpt.NP is 20') && count(txt,'Warning:') == 1);
for v = {ID(1:N-1),[ID,ID],"r"+string(1:3)} % the models do not read an identifier: one that cannot be used for the check does not stop the estimation
    I = I0; I.ID = v{1};
    [txt,Io,id] = withWarning(@() dceCheckData(I,E0));
    assert(strcmp(id,'DCE:Data:RowCount') && isequal(Io.Y,I0.Y) && isnumeric(Io.ID) && contains(txt,sprintf('INPUT.ID has %d elements',numel(v{1}))) && count(txt,'Warning:') == 1);
end
I = I0; I.Y(1:NAlt) = 0; % a task with Y = 0 in all rows, INPUT.MissingInd not used
[txt,Io,id] = withWarning(@() dceCheckData(I,E0));
assert(strcmp(id,'DCE:Data:TasksWithoutChoice') && isequal(Io,I) && contains(txt,'1 of 20 choice tasks have no chosen alternative') && count(txt,'Warning:') == 1);
I = I0; I.Xc = randn(N,1); I.W = rand(N,1);
[txt,Io,id] = withWarning(@() dceCheckData(I,E0));
assert(strcmp(id,'DCE:Data:VariesWithinRespondent') && isequal(Io,I) && contains(txt,'INPUT.Xc: 5 of 5 respondents') && contains(txt,'INPUT.W: 5 of 5 respondents') && count(txt,'Warning:') == 1);
I = I0; I.Xc = kron((1:NP)',ones(NAlt*NCT,1)); I.Xc(2:5) = NaN; % NaN in some rows of a respondent is not a difference
[~,~,id] = withWarning(@() dceCheckData(I,E0));
assert(isempty(id));
I.Xc(4:6) = 99; I.Y(4:6) = NaN; % nor is another value in rows that are not used
[~,~,id] = withWarning(@() dceCheckData(I,E0));
assert(isempty(id));
I.Xc(1) = NaN; % but a first row without the value is: that is the row the models read, because it is used
[txt,~,id] = withWarning(@() dceCheckData(I,E0));
assert(strcmp(id,'DCE:Data:VariesWithinRespondent') && contains(txt,'INPUT.Xc: 1 of 5 respondents'));
I = I0; I.Xa(5,2) = NaN;
[txt,Io,id] = withWarning(@() dceCheckData(I,E0));
assert(strcmp(id,'DCE:Data:XaNotFinite') && isequaln(Io,I) && contains(txt,'row 5, column 2'));
I = I0; r = find(I.Y(4:6) == 0,1)+3; I.Xa(r,2) = NaN; I.Y(r) = NaN; % an alternative that was not available
[~,~,id] = withWarning(@() dceCheckData(I,E0));
assert(isempty(id));
warning('off','DCE:Data:XaNotFinite');
I = I0; I.Xa(5,2) = NaN;
assert(isempty(evalc('dceCheckData(I,E0);')));
warning('on','DCE:Data:XaNotFinite');

%% quantities (DataCleanDCE_MDCEV, DataCleanVCE)
Iq = struct('Y',3*rand(N,1),'Xa',I0.Xa,'priceMat',ones(N,1),'I',100*ones(N,1),'ID',ID); Iq.Y(2:3:end) = 0;
check = @(I,E) dceCheckData(I,E,'DataCleanDCE_MDCEV',false);
[txt,Io] = evalc('check(Iq,E0)');
assert(isequal(Io,Iq) && isempty(txt));
I = Iq; I.Y(NAlt*NCT+(1:NAlt*NCT)) = 0; % a respondent without any quantity is left to the DataClean function, which removes such respondents
assert(isequal(check(I,E0),I));
I = Iq; I.MissingInd = zeros(N,1); I.MissingInd(1:NAlt*NCT) = 1; assert(isequal(check(I,E0),I));
I = Iq; I.ID = ID(end:-1:1); I.ID(1:2) = I.ID([13 14]); expectError(@() check(I,E0),'DCE:Data:RespondentOrder','rows 1 to 12');
E = E0; E.NP = 6; expectError(@() check(Iq,E),'DCE:Data:RowCount','3*4*6 = 72');
for name = {'priceMat','I'}
    expectError(@() check(rmfield(Iq,name{1}),E0),'DCE:Data:MissingField',['INPUT.',name{1},' is missing']);
    I = Iq; I.(name{1}) = ones(NP,1); expectError(@() check(I,E0),'DCE:Data:RowCount',['INPUT.',name{1},' has 5 rows']);
end
E = E0; E.NCT = 1; E.NP = NCT*NP; % choice tasks as independent observations, which the message on choice tasks without a quantity recommends
[txt,Io] = evalc('check(Iq,E)'); assert(isequal(Io,Iq) && isempty(txt));
I = Iq; I.ID = ID(1:N-1); expectError(@() check(I,E0),'DCE:Data:RowCount','INPUT.ID has 59 elements');
I = Iq; I.ALT = ALT; assert(isequal(check(I,E0),I));
I.ALT([13 14]) = I.ALT([14 13]); expectError(@() check(I,E0),'DCE:Data:AlternativeOrder','has another order than in rows 1 to 3'); % one profile parameter for each position
I = Iq; I.Y(4) = -1; expectError(@() check(I,E0),'DCE:Data:YCoding','row 4 with the value -1');
I = Iq; I.Y(4:6) = 0; expectError(@() check(I,E0),'DCE:Data:TasksWithoutChoice','choice task 2 of respondent 1 (rows 4 to 6)');
I.Y(4:6) = NaN; expectError(@() check(I,E0),'DCE:Data:TasksWithoutChoice','1 of 20 choice tasks');
I = Iq; I.MissingInd = zeros(N,1); I.MissingInd(4:6) = 1; expectError(@() check(I,E0),'DCE:Data:TasksWithoutChoice','marked in INPUT.MissingInd');
I = Iq; I.Y(:) = 0; expectError(@() check(I,E0),'DCE:Data:NoObservations','nothing to estimate');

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
    % choice tasks as independent observations, with the identifier of the respondent
    I = I0; I.ID = ID; E = E0; E.NCT = 1; E.NP = NP*NCT; [~,Io,R,Eo] = evalc('f{1}(I,E)');
    assert(Eo.NP == NP*NCT && isequal(Io.ID,ID) && abs(R.MNL0.LL-R0.MNL0.LL) < 1e-6,'%s: INPUT.ID with one choice task per respondent.',name);
    % one identifier for each respondent, one of whom is removed
    I = I0; I.ID = 1000+(1:NP)'; I.Y(ID == 5) = NaN; [txt,Io] = evalc('f{1}(I,E0)');
    assert(isequal(Io.ID,1000+[1:4,6:NP]') && ~contains(txt,'Warning:'),'%s: one identifier for each respondent.',name);
    % a task with Y = 0 in all rows: treated as a task without an answer as before, now with a warning that says so
    I = I0; I.Y(1:NAlt) = 0;
    [txt,Io,~,Eo] = evalc('f{1}(I,E0)');
    assert(contains(txt,'1 of 120 choice tasks have no chosen alternative') && Eo.NObs == NP*NCT-1 && all(isnan(Io.Y(1:NAlt))) && ~contains(txt,'Dataset not complete'),'%s: a choice task with Y = 0 in all rows.',name);
    % the same task marked with NaN: no warning
    I.Y(1:NAlt) = NaN;
    [txt,~,~,Eo2] = evalc('f{1}(I,E0)');
    assert(~contains(txt,'no chosen alternative') && Eo2.NObs == NP*NCT-1,'%s: a choice task with NaN in all rows.',name);
    % rows instead of columns, with a respondent without an answer
    I = I0; I.Y(1:NAlt*NCT) = NaN; [~,Ic,Rc] = evalc('f{1}(I,E0)');
    I.Y = I.Y'; I.W = ones(1,N); I.MissingInd = double(isnan(I.Y)); I.ID = ID'; [~,Ir,Rr] = evalc('f{1}(I,E0)');
    assert(isequal(Ir.Y,Ic.Y) && isequal(Rr.MNL0.LL,Rc.MNL0.LL) && isequal(Ir.ID,ID(NAlt*NCT+1:end)),'%s: rows instead of columns.',name);
    % the first choice task of some respondents has no answer and no values in the other columns, one respondent is removed
    w = .5+mod((1:NP)',4); long = @(x) kron(x,ones(NAlt*NCT,1)); gone = repmat((1:NAlt*NCT)' <= NAlt,NP,1) & mod(ID,3) == 0;
    I = I0; I.Y(gone) = NaN; I.Y(ID == 5) = NaN; I.W = long(w); [~,Ic,Rc] = evalc('f{1}(I,E0)');
    for none = [NaN 0]
        J = I; J.W(gone) = none; [txt,Io,R] = evalc('f{1}(J,E0)');
        assert(isequal(Io.W,Ic.W) && isequal(R.MNL0.LL,Rc.MNL0.LL) && ~contains(txt,'Warning:'),'%s: weights of respondents whose first choice task has no answer.',name);
    end
end
for f = {@DataCleanDCE_MDCEV,@DataCleanVCE}
    I = I0; I.Y = rand(N,1); I.priceMat = ones(N,1); I.I = 100*ones(N,1); I.ID = ID(end:-1:1); I.ID(1:2) = I.ID([10 11]);
    expectError(@() quiet(f{1},I,E0),'DCE:Data:RespondentOrder','INPUT.ID');
    expectError(@() quiet(f{1},I0,rmfield(E0,'NP')),'DCE:Data:Dimensions','EstimOpt.NP');
    expectError(@() quiet(f{1},I0,E0),'DCE:Data:MissingField','INPUT.priceMat');
    I.ID = ID; I.Y(1:NAlt) = 0; expectError(@() quiet(f{1},I,E0),'DCE:Data:TasksWithoutChoice','do not support missing choice tasks');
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
txt = regexprep(txt,'\s+',' '); % MATLAB breaks the text of a warning at the width of the command window, which changes during a session
[~,id] = lastwarn;
end

function quiet(f,I,E)
evalc('f(I,E)');
end

function cleanup(fmt,figs)
format(fmt);
delete(setdiff(findall(0,'Type','figure'),figs));
end
