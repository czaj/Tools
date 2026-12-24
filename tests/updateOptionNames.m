function updateOptionNames(dceRoot,cdmRoot)
% UPDATEOPTIONNAMES Write dceOptionNames.m again from the sources.
%
%   updateOptionNames                    DCE and CDM are found on the MATLAB
%                                        path (through MNL.m and CDM.m)
%   updateOptionNames(dceRoot,cdmRoot)   the two repositories are given
%
% From the command line:
%
%   matlab -batch "addpath(genpath('C:\path\to\Tools')); addpath(genpath('C:\path\to\DCE')); addpath('C:\path\to\CDM'); updateOptionNames"
%
% The Tools repository is the one this file belongs to. All three are read
% with scanOptionNames; the lists of field names of EstimOpt, INPUT and
% OptimOpt found there are written to dceOptionNames.m in the Tools folder,
% and the names that were added or removed are printed. Run it after an
% option was added, renamed or removed in one of the repositories, and commit
% the file. Until then nothing breaks: dceCheckOptions looks a name that is not
% in the list up in the sources before it warns. But an option that was removed
% is still accepted, a new one is not suggested for a misspelt name, and
% tests/test_option_names.m prints a note (for an option of Tools it fails).

toolsRoot = fileparts(fileparts(mfilename('fullpath')));
if nargin < 1 || isempty(dceRoot)
    dceRoot = fileparts(fileparts(which('MNL')));
end
if nargin < 2 || isempty(cdmRoot)
    cdmRoot = fileparts(which('CDM'));
end
if isempty(dceRoot) || isempty(cdmRoot) || exist(dceRoot,'dir') ~= 7 || exist(cdmRoot,'dir') ~= 7
    error('Tools:updateOptionNames','The DCE and CDM repositories are needed: put them on the path or give their folders.');
end

S = scanOptionNames({toolsRoot,dceRoot,cdmRoot});
target = fullfile(toolsRoot,'dceOptionNames.m');
old = struct('EstimOpt',{{}},'INPUT',{{}},'OptimOpt',{{}});
if exist(target,'file') == 2
    try
        old = dceOptionNames();
    catch
    end
end

kinds = {'EstimOpt','INPUT','OptimOpt'};
txt = sprintf('%s\n', ...
    'function names = dceOptionNames(structure)', ...
    '% DCEOPTIONNAMES Field names of EstimOpt, INPUT and OptimOpt that the code knows.', ...
    '%', ...
    '%   names = dceOptionNames() returns a structure with the fields EstimOpt,', ...
    '%   INPUT and OptimOpt, each a sorted cell array of the field names that the', ...
    '%   Tools, DCE and CDM code reads or sets: the options and the data a user', ...
    '%   gives, and the fields that the functions add themselves (NVarA, NObs, ...).', ...
    '%   names = dceOptionNames(''EstimOpt'') returns one of the lists.', ...
    '%', ...
    '% dceCheckOptions uses the lists to warn about a field that nothing reads,', ...
    '% which usually is a misspelt option.', ...
    '%', ...
    '% This file is written by tests/updateOptionNames.m from the sources of the', ...
    '% three repositories (scanOptionNames.m says what counts as a use of a name).', ...
    '% Do not edit the lists by hand: tests/test_option_names.m compares them with', ...
    '% the sources.', ...
    '', ...
    'names = struct();');
for k = 1:numel(kinds)
    txt = [txt,sprintf('names.%s = { ...\n',kinds{k}),wrapNames(S.(kinds{k})),sprintf('    }'';\n')]; %#ok<AGROW>
end
txt = [txt,sprintf('%s\n','if nargin > 0','    names = names.(structure);','end','end')];

fid = fopen(target,'w');
if fid < 0
    error('Tools:updateOptionNames','Cannot write %s.',target);
end
fwrite(fid,txt);
fclose(fid);
clear dceOptionNames % the function may be in memory with the old lists
rehash

fprintf('%s written: EstimOpt %d names, INPUT %d, OptimOpt %d (%d files read).\n', ...
    target,numel(S.EstimOpt),numel(S.INPUT),numel(S.OptimOpt),numel(S.files));
for k = 1:numel(kinds)
    added = setdiff(S.(kinds{k}),old.(kinds{k}));
    removed = setdiff(old.(kinds{k}),S.(kinds{k}));
    if ~isempty(added), fprintf('  %s, added: %s\n',kinds{k},strjoin(added(:)',', ')); end
    if ~isempty(removed), fprintf('  %s, removed: %s\n',kinds{k},strjoin(removed(:)',', ')); end
end
end

function txt = wrapNames(list)
% the quoted names, comma separated, in lines of at most 100 characters
txt = '';
line = '   ';
for i = 1:numel(list)
    item = [' ''',list{i},''''];
    if i < numel(list), item = [item,',']; end %#ok<AGROW>
    if numel(line)+numel(item) > 96
        txt = [txt,line,sprintf(' ...\n')]; %#ok<AGROW>
        line = '   ';
    end
    line = [line,item]; %#ok<AGROW>
end
txt = [txt,line,sprintf(' ...\n')];
end
