function test_option_names
% dceOptionNames agrees with the sources of Tools and, when they are on the
% path, of DCE and CDM; scanOptionNames tells code, comments and text apart.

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

% the stored lists against the sources
toolsRoot = fileparts(fileparts(mfilename('fullpath')));
roots = {toolsRoot}; label = 'Tools';
dceRoot = fileparts(fileparts(which('MNL')));
cdmRoot = fileparts(which('CDM'));
if ~isempty(dceRoot), roots{end+1} = dceRoot; label = [label,', DCE']; end
if ~isempty(cdmRoot), roots{end+1} = cdmRoot; label = [label,', CDM']; end
S = scanOptionNames(roots);
for k = 1:3
    missing = setdiff(S.(kinds{k}),names.(kinds{k}));
    assert(isempty(missing),['dceOptionNames is out of date: the sources (%s) use %s.{%s}, which the list does not have. ', ...
        'Run updateOptionNames with Tools, DCE and CDM on the path.'],label,kinds{k},strjoin(missing(:)',', '));
    if numel(roots) == 3
        stale = setdiff(names.(kinds{k}),S.(kinds{k}));
        assert(isempty(stale),['dceOptionNames is out of date: no source file uses %s.{%s} any more. ', ...
            'Run updateOptionNames with Tools, DCE and CDM on the path.'],kinds{k},strjoin(stale(:)',', '));
    end
end

fprintf('OPTION_NAMES_TESTS_PASS (compared with the sources of %s)\n',label);
end
