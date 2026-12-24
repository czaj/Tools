function test_check_options
% dceCheckOptions: one warning (DCE:UnknownOption) for the fields of EstimOpt
% and INPUT that nothing reads, with the most similar known name; nothing
% for known fields, with Display = 0 or with the warning switched off. The
% demo scripts of DCE and CDM set no unknown field. With DCE on the path:
% the DataClean functions issue the warning and give the same results.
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
assert(contains(msg,['EstimOpt.Xyz is not an option of the package.',newline]));
assert(contains(msg,'EstimOpt.display is not an option of the package - did you mean Display?'));
assert(contains(msg,'INPUT.XMea is not a field that the package reads - did you mean Xmea?'));
assert(contains(msg,'warning(''off'',''DCE:UnknownOption'')'));
lastwarn('');
[txt,unknown] = evalc('dceCheckOptions(struct(''Y'',1),struct(''Drws'',3))');
assert(isequal(unknown,{'EstimOpt.Drws'}) && count(txt,'Warning:') == 1 && contains(lastwarn,'did you mean Draws?'));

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
    [~,J,R0,Eo] = evalc('f(I,E0)');
    [~,id] = lastwarn;
    assert(~strcmp(id,'DCE:UnknownOption'),'%s: warning for a correct call.',name);
    [txt,unknown] = evalc('dceCheckOptions(J,Eo)'); % the structures it returns can be passed in again
    assert(isempty(unknown) && isempty(txt),'%s returns a field that dceOptionNames does not have: %s',name,strjoin(unknown',', '));
    E1 = E0; E1.HesEstFix = 1; I1 = I; I1.xa = I.Xa;
    lastwarn('');
    [txt,~,R1,Eo] = evalc('f(I1,E1)');
    assert(count(txt,'did you mean HessEstFix?') == 1 && count(txt,'did you mean Xa?') == 1,'%s: no warning for misspelt fields.',name);
    assert(isequal(R1.(cleaners{k,3}).LL,R0.(cleaners{k,3}).LL) && Eo.HessEstFix == 0 && Eo.HesEstFix == 1,'%s: the warning changed something.',name);
    E1.Display = 0;
    txt = evalc('f(I1,E1);');
    assert(~contains(txt,'did you mean'),'%s: warning although Display = 0.',name);
end

fprintf('CHECK_OPTIONS_TESTS_PASS (%d demo scripts, 4 DataClean functions)\n',numel(demos));
end

function cleanup(fmt,figs)
format(fmt);
delete(setdiff(findall(0,'Type','figure'),figs));
end
