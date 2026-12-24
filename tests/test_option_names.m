function test_option_names
% dceOptionNames has every name that the sources of Tools use; scanOptionNames
% tells code, comments and text apart. The list is also compared with DCE and
% CDM when they are on the path. A difference there is printed as a note and is
% not a failure: the packages change independently of each other, and
% dceCheckOptions looks a name that is not in the list up in the sources.

kinds = {'EstimOpt','INPUT','OptimOpt'};
names = dceOptionNames();
for k = 1:3
    list = names.(kinds{k});
    assert(iscellstr(list) && iscolumn(list) && isequal(list,unique(list)), ...
        'dceOptionNames: %s is not a sorted column of unique names.',kinds{k});
    assert(isequal(dceOptionNames(kinds{k}),list));
end
assert(all(ismember({'NAlt','NCT','NP','Draws','NRep','HessEstFix','RobustStd','Display','OutputDir','NamesA','NamesMeaExp','NObs'},names.EstimOpt)));
assert(all(ismember({'Y','Xa','Xm','Xs','Xmea','Xmea_exp','MissingInd','W','TIMES'},names.INPUT)));
assert(~any(ismember({'NamesMea_exp','HesEstFix','Estimopt'},names.EstimOpt)));

% the scanner on a file written for the purpose
folder = tempname; mkdir(folder); remove = onCleanup(@() rmdir(folder,'s'));
code = { ...
    'function f(INPUT,EstimOpt,opt,O)'
    '% EstimOpt.InComment = 1;'
    'x = EstimOpt.Direct1; y = INPUT.Xdirect''; % EstimOpt.AfterTranspose'
    'fprintf(''100%% of EstimOpt.InText and INPUT.InText\n''); z = opt.Direct2;'
    'if isfield(EstimOpt,''Asked1'') && isfield(EstimOpt, {''Asked2'',''Asked3''}), end'
    'v = optNumber(EstimOpt,''Asked4'',1); w = getField(INPUT,''Xasked''); OptimOpt.MaxIter = 5; ... EstimOpt.AfterDots'
    'EstimOpt_0 = EstimOpt; EstimOpt_0.Copy1 = Results.EstimOpt.Nested1; s = "EstimOpt.InString";'
    'for name = {''Loop1'',''Loop2''}'
    '    q = O.(name{1});'
    'end'
    'for name = {''NotAnOption''}'
    '    disp(name{1})'
    'end'
    '%{'
    'EstimOpt.InBlock = 1;'
    '%}'
    'end'};
fid = fopen(fullfile(folder,'f.m'),'w'); fprintf(fid,'%s\n',code{:}); fclose(fid);
mkdir(fullfile(folder,'tests'));
fid = fopen(fullfile(folder,'tests','t.m'),'w'); fprintf(fid,'EstimOpt.InTests = 1;\n'); fclose(fid);
S = scanOptionNames(folder);
assert(isequal(S.EstimOpt,{'Asked1';'Asked2';'Asked3';'Asked4';'Copy1';'Direct1';'Direct2';'Loop1';'Loop2';'Nested1'}), ...
    'scanOptionNames, EstimOpt: %s',strjoin(S.EstimOpt',' '));
assert(isequal(S.INPUT,{'Xasked';'Xdirect'}) && isequal(S.OptimOpt,{'MaxIter'}) && isscalar(S.files) && isscalar(S.dynamic));
S1 = scanOptionNames(fullfile(folder,'f.m')); % a single file
assert(isequal(S1.EstimOpt,S.EstimOpt));
S1 = scanOptionNames(fullfile(folder,'*.m')); % a pattern
assert(isequal(S1.EstimOpt,S.EstimOpt));
% the quick form for a few names: files without them and scripts are left out
fid = fopen(fullfile(folder,'g.m'),'w'); fprintf(fid,'%% EstimOpt.Direct1 in a comment\nEstimOpt.Misspelt = 1; x = Direct1;\n'); fclose(fid);
S1 = scanOptionNames(folder,{'Direct1','Misspelt','InComment','Loop'});
assert(numel(S1.files) == 1 && ismember('Direct1',S1.EstimOpt) && ~any(ismember({'Misspelt','InComment','Loop'},S1.EstimOpt)));
S1 = scanOptionNames(folder,{'Misspelt'});
assert(isempty(S1.files) && isempty(S1.EstimOpt) && isempty(S1.INPUT));

% the stored lists against the sources: this repository
toolsRoot = fileparts(fileparts(mfilename('fullpath')));
S = scanOptionNames(toolsRoot);
for k = 1:3
    missing = setdiff(S.(kinds{k}),names.(kinds{k}));
    assert(isempty(missing),['dceOptionNames is out of date: the sources of Tools use %s.{%s}, which the list does not have. ', ...
        'Run updateOptionNames with Tools, DCE and CDM on the path.'],kinds{k},strjoin(missing(:)',', '));
end
% and the packages that use it
roots = {toolsRoot}; label = 'Tools';
dceRoot = fileparts(fileparts(which('MNL')));
cdmRoot = fileparts(which('CDM'));
if ~isempty(dceRoot), roots{end+1} = dceRoot; label = [label,', DCE']; end
if ~isempty(cdmRoot), roots{end+1} = cdmRoot; label = [label,', CDM']; end
S = scanOptionNames(roots);
note = '';
for k = 1:3
    missing = setdiff(S.(kinds{k}),names.(kinds{k}));
    if ~isempty(missing), note = sprintf('%s Not in the list: %s.{%s}.',note,kinds{k},strjoin(missing(:)',', ')); end
    if numel(roots) == 3
        stale = setdiff(names.(kinds{k}),S.(kinds{k}));
        if ~isempty(stale), note = sprintf('%s No longer used: %s.{%s}.',note,kinds{k},strjoin(stale(:)',', ')); end
    end
end
if ~isempty(note)
    fprintf('NOTE dceOptionNames.m is older than the sources of %s.%s Run updateOptionNames with Tools, DCE and CDM on the path.\n',label,note);
end

fprintf('OPTION_NAMES_TESTS_PASS (compared with the sources of %s)\n',label);
end
