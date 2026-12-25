function test_check_options
% dceCheckOptions: one warning (DCE:UnknownOption) for the fields of EstimOpt
% and INPUT that nothing reads and that have a similar known name; a line of
% text, no warning, for the others, which usually belong to the script; nothing
% for known fields, with Display = 0 or with the warning switched off. A
% field that the code uses is never reported, also when the list in
% dceOptionNames.m is older than the code. The demo scripts of DCE and CDM set
% no unknown field. With DCE on the path: the DataClean functions issue the
% warning and give the same results.
state = warning; restore = onCleanup(@() warning(state)); %#ok<NASGU>
warning('on','DCE:UnknownOption');

% unknown fields
E = struct('NP',10,'NCT',4,'NAlt',3,'NamesMea_exp',{{'a'}},'HesEstFix',1,'Xyz',1,'display',1);
I = struct('Y',1,'Xa',1,'XMea',1);
lastwarn('');
[txt,unknown] = evalc('dceCheckOptions(I,E)');
[msg,id] = lastwarn;
assert(strcmp(id,'DCE:UnknownOption') && count(txt,'Warning:') == 1,'one warning with the identifier DCE:UnknownOption.');
assert(isequal(unknown,{'EstimOpt.NamesMea_exp';'EstimOpt.HesEstFix';'EstimOpt.Xyz';'EstimOpt.display';'INPUT.XMea'}));
assert(contains(msg,'EstimOpt.NamesMea_exp is not an option of the package - did you mean NamesMeaExp?'));
assert(contains(msg,'EstimOpt.HesEstFix is not an option of the package - did you mean HessEstFix?'));
assert(~contains(msg,'Xyz') && count(txt,'Fields that no function of the package reads: EstimOpt.Xyz. That is fine') == 1); % no similar known name: no warning
assert(contains(msg,'EstimOpt.display is not an option of the package - did you mean Display?'));
assert(contains(msg,'INPUT.XMea is not a field that the package reads - did you mean Xmea?'));
assert(contains(msg,'warning(''off'',''DCE:UnknownOption'')'));
lastwarn('');
[txt,unknown] = evalc('dceCheckOptions(struct(''Y'',1),struct(''Drws'',3))');
assert(isequal(unknown,{'EstimOpt.Drws'}) && count(txt,'Warning:') == 1 && contains(lastwarn,'did you mean Draws?'));

% fields of the user's own only: no warning
lastwarn('');
[txt,unknown] = evalc('dceCheckOptions(struct(''Y'',1,''W_for_CT'',1,''Z'',1),struct(''NP'',1,''fnameinput'',''data.mat'',''CovariatesFile'',''x''))');
assert(isequal(unknown,{'EstimOpt.fnameinput';'EstimOpt.CovariatesFile';'INPUT.W_for_CT';'INPUT.Z'}) && isempty(lastwarn) && count(txt,newline) == 1 && contains(txt,'EstimOpt.fnameinput, EstimOpt.CovariatesFile, INPUT.W_for_CT, INPUT.Z'));
% fields of existing scripts that resemble a known name (ID, Xa, NamesStr, DataFile, BActive, Seed1) and are not a misspelt one
own = struct('NP',1,'NamesSites',1,'DATAFile','x.mat','BActive1',1,'Seed3',1);
[~,unknown] = evalc('dceCheckOptions(struct(''Y'',1,''gid'',1,''X'',1,''Xa2'',1,''altern'',1),own)');
assert(numel(unknown) == 8 && isempty(lastwarn),'%s',lastwarn);
% misspelt names: letters left out, added, replaced or exchanged; a field of the other structure
for c = {'NumGard','NumGrad';'NSDSIM','NSdSim';'SaveXlsx','SaveXLS';'Order','NOrder';'RobustSE','RobustStd';'NRpe','NRep';'MissingInd','INPUT.MissingInd'}'
    lastwarn(''); evalc('dceCheckOptions(struct(''Y'',1),struct(''NP'',1,c{1},1))');
    assert(contains(lastwarn,sprintf('EstimOpt.%s is not an option of the package - did you mean %s?',c{1},c{2})),'EstimOpt.%s: %s',c{1},lastwarn);
end
lastwarn(''); evalc('dceCheckOptions(struct(''Y'',1,''MissingInd'',0),struct(''NP'',1,''MissingInd'',1))'); assert(isempty(lastwarn)); % INPUT has it, too

% known fields, also those that the functions add themselves
K = struct('NP',10,'NCT',4,'NAlt',3,'Draws',6,'NamesA',{{'a'}},'NObs',40,'Rows',40,'MissingAlt',[],'OutputDir','x','ProjectName','p');
lastwarn('');
[txt,unknown] = evalc('dceCheckOptions(struct(''Y'',1,''Xa'',1,''TIMES'',1,''W'',1,''MissingInd'',0),K)');
assert(isempty(unknown) && isempty(txt) && isempty(lastwarn));

% no warning with Display = 0 or when it is switched off; the names are still returned
E.Display = 0; lastwarn('');
[txt,unknown] = evalc('dceCheckOptions(I,E)');
assert(isempty(txt) && isempty(lastwarn) && numel(unknown) == 5);
E.Display = 1; warning('off','DCE:UnknownOption');
[txt,unknown] = evalc('dceCheckOptions(I,E)');
assert(isempty(txt) && numel(unknown) == 5);
warning('on','DCE:UnknownOption');

% never an error
[txt,unknown] = evalc('dceCheckOptions([],''text'')');
assert(isempty(unknown) && isempty(txt));

% a list that is older than the code: the names are found in the sources, a misspelt one is still reported
[~,short] = shortList(); %#ok<ASGLU> % dceOptionNames returns seven names until short is cleared
assert(numel(dceOptionNames('EstimOpt')) == 4);
[txt,unknown] = evalc('dceCheckOptions(struct(''Y'',1,''MissingInd'',0,''TIMES'',1,''xa'',1),struct(''NP'',1,''NObs'',1,''OutputLogFileAuto'',''x'',''NAltMissInd'',1,''HesEstFix'',1))');
txt = regexprep(txt,'\s+',' '); % MATLAB breaks the text of a warning at the width of the command window
assert(isequal(unknown,{'EstimOpt.HesEstFix';'INPUT.xa'}) && count(txt,' is not a') == 2 && contains(txt,'did you mean HessEstFix?'),'a list that is older than the code: %s',strjoin(unknown',', '));
clear short
assert(numel(dceOptionNames('EstimOpt')) > 100);

% the demo scripts set only known fields
demos = cell(0,1);
dceRoot = fileparts(fileparts(which('MNL')));
if ~isempty(dceRoot)
    d = dir(fullfile(dceRoot,'DCE_demo','*.m'));
    demos = [demos; fullfile({d.folder},{d.name})'];
end
cdmRoot = fileparts(which('CDM'));
if ~isempty(cdmRoot)
    d = dir(fullfile(cdmRoot,'CDM_demo*.m'));
    demos = [demos; fullfile({d.folder},{d.name})'];
end
for i = 1:numel(demos)
    S = scanOptionNames(demos{i});
    E = struct(); for j = 1:numel(S.EstimOpt), E.(S.EstimOpt{j}) = 1; end
    I = struct(); for j = 1:numel(S.INPUT), I.(S.INPUT{j}) = 1; end
    [txt,unknown] = evalc('dceCheckOptions(I,E)');
    assert(isempty(unknown) && isempty(txt),'%s sets a field that nothing reads: %s',demos{i},strjoin(unknown',', '));
end

% the DataClean functions
if exist('MNL','file') ~= 2 || exist('MDCEV','file') ~= 2
    fprintf('CHECK_OPTIONS_TESTS_PASS (%d demo scripts; DataClean functions skipped, DCE is not on the path)\n',numel(demos));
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
cleaners = {@DataCleanDCE,1,'MNL0';@DataCleanDCE2,1,'MNL0';@DataCleanDCE_MDCEV,2,'MDCEV0';@DataCleanVCE,2,'MDCEV0'};
for k = 1:size(cleaners,1)
    f = cleaners{k,1}; name = func2str(f); I = data{cleaners{k,2}}; E0 = opts{cleaners{k,2}};
    E0.SaveTxtOutput = 0; E0.OutputDir = tempdir; E0.ProjectName = 'tools_test';
    lastwarn('');
    [~,J,R0,Eo,O] = evalc('f(I,E0)');
    [~,id] = lastwarn;
    assert(~strcmp(id,'DCE:UnknownOption'),'%s: warning for a correct call.',name);
    [txt,unknown] = evalc('dceCheckOptions(J,Eo)'); % the structures it returns can be passed in again
    assert(isempty(unknown) && isempty(txt),'%s returns a field that dceOptionNames does not have: %s',name,strjoin(unknown',', '));
    if cleaners{k,2} == 1 % so can those of a model, whatever the age of the list
        E1 = Eo; E1.Display = 0; % no output files
        [~,M] = evalc('MNL(J,R0,E1,O)');
        [~,short] = shortList(); %#ok<ASGLU>
        unknown = dceCheckOptions(M.INPUT,M.EstimOpt);
        clear short
        assert(isempty(unknown),'MNL returns a field that is reported as unknown: %s',strjoin(unknown',', '));
    end
    E1 = E0; E1.HesEstFix = 1; I1 = I; I1.xa = I.Xa;
    lastwarn('');
    [txt,~,R1,Eo] = evalc('f(I1,E1)'); txt = regexprep(txt,'\s+',' ');
    assert(count(txt,'did you mean HessEstFix?') == 1 && count(txt,'did you mean Xa?') == 1,'%s: no warning for misspelt fields.',name);
    assert(isequal(R1.(cleaners{k,3}).LL,R0.(cleaners{k,3}).LL) && Eo.HessEstFix == 5 && Eo.HesEstFix == 1,'%s: the warning changed something.',name);
    E1.Display = 0;
    txt = evalc('f(I1,E1);');
    assert(~contains(txt,'did you mean'),'%s: warning although Display = 0.',name);
end

fprintf('CHECK_OPTIONS_TESTS_PASS (%d demo scripts, 4 DataClean functions)\n',numel(demos));
end

function [folder,restore] = shortList()
% puts a dceOptionNames.m with a few names only in front of the path, until restore is cleared
folder = tempname; mkdir(folder);
fid = fopen(fullfile(folder,'dceOptionNames.m'),'w');
fprintf(fid,'%s\n','function names = dceOptionNames(structure)', ...
    'names = struct(''EstimOpt'',{{''HessEstFix'';''NAlt'';''NCT'';''NP''}},''INPUT'',{{''Xa'';''Y''}},''OptimOpt'',{{''Display''}});', ...
    'if nargin > 0, names = names.(structure); end','end');
fclose(fid);
addpath(folder,'-begin'); clear dceOptionNames
restore = onCleanup(@() fullList(folder));
end

function fullList(folder)
rmpath(folder); rmdir(folder,'s'); clear dceOptionNames
end

function cleanup(fmt,figs)
format(fmt);
delete(setdiff(findall(0,'Type','figure'),figs));
end
