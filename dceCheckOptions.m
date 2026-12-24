function unknown = dceCheckOptions(INPUT,EstimOpt)
% DCECHECKOPTIONS Warn about fields of EstimOpt and INPUT that nothing reads.
%
%   dceCheckOptions(INPUT,EstimOpt)
%   unknown = dceCheckOptions(INPUT,EstimOpt)
%
% A field of EstimOpt whose name no function knows is ignored without any
% message by the estimation functions, so a misspelt option (HesEstFix,
% NamesMea_exp) silently leaves the default in force. This function compares
% the field names of the two structures with dceOptionNames and issues one
% warning that lists the unknown ones for which there is a similar known name:
%
%   Warning: EstimOpt.NamesMea_exp is not an option of the package - did you mean NamesMeaExp?
%   The field is ignored. warning('off','DCE:UnknownOption') switches this check off.
%
% Scripts also keep things of their own in EstimOpt and INPUT, such as the name
% of the data file. Unknown fields without a similar known name are therefore
% not a warning; they are listed in one line of text:
%
%   Fields that no function of the package reads: EstimOpt.fnameinput. That is fine if your script uses them itself.
%
% It is called at the start of DataCleanDCE, DataCleanDCE2, DataCleanDCE_MDCEV
% and DataCleanVCE. It only warns: the structures are not changed, the
% estimation goes on, and the function never raises an error.
%
% The warning has the identifier DCE:UnknownOption. Neither it nor the line of
% text is printed when EstimOpt.Display is 0 or after
%
%   warning('off','DCE:UnknownOption')
%
% unknown is a cell array with all the names found ('EstimOpt.Name',
% 'INPUT.Name'), whether or not something was printed.
%
% The known names are those that the Tools, DCE and CDM code reads or sets, so
% a structure that one of the functions returns (EstimOpt, INPUT,
% Results.MXL.EstimOpt, ...) can be passed in again. They are listed in
% dceOptionNames. A name that is not in the list is looked up in the sources of
% the packages on the MATLAB path (scanOptionNames) before the warning is
% issued: a list that is older than the code causes no false warning.

unknown = cell(0,1);
try
    quiet = isstruct(EstimOpt) && isfield(EstimOpt,'Display') && isequal(EstimOpt.Display,0);
    state = warning('query','DCE:UnknownOption');
    quiet = quiet || strcmp(state.state,'off');
    if quiet && nargout == 0
        return % neither the warning nor the names are wanted
    end
    known = dceOptionNames();
    lines = cell(0,1);
    others = cell(1,0);
    checked = {'EstimOpt','INPUT'};
    given = {EstimOpt,INPUT};
    kind = {'an option of the package','a field that the package reads'};
    missing = {cell(0,1),cell(0,1)};
    for s = 1:2
        if isstruct(given{s})
            names = fieldnames(given{s});
            missing{s} = names(~ismember(names,known.(checked{s})));
        end
    end
    if ~isempty([missing{1};missing{2}]) % rare: the list may be older than the code
        try
            used = scanOptionNames(packageSources(),[missing{1};missing{2}]);
            for s = 1:2
                missing{s} = missing{s}(~ismember(missing{s},used.(checked{s})));
            end
        catch
            % the sources cannot be read: the list decides
        end
    end
    for s = 1:2
        names = missing{s};
        for i = 1:numel(names)
            unknown{end+1,1} = [checked{s},'.',names{i}]; %#ok<AGROW>
            suggestion = nearestName(names{i},known.(checked{s}));
            if isempty(suggestion)
                others{end+1} = unknown{end}; %#ok<AGROW>
            else
                lines{end+1,1} = sprintf('%s is not %s - did you mean %s?',unknown{end},kind{s},suggestion); %#ok<AGROW>
            end
        end
    end
    if ~isempty(others) && ~quiet
        fprintf('Fields that no function of the package reads: %s. That is fine if your script uses them itself.\n',strjoin(others,', '));
    end
    if ~isempty(lines) && ~quiet
        if isscalar(lines)
            lines{end+1,1} = 'The field is ignored. warning(''off'',''DCE:UnknownOption'') switches this check off.';
        else
            lines{end+1,1} = 'These fields are ignored. warning(''off'',''DCE:UnknownOption'') switches this check off.';
        end
        backtrace = warning('off','backtrace'); % the message says where to look; no call stack
        restore = onCleanup(@() warning(backtrace)); %#ok<NASGU>
        warning('DCE:UnknownOption','%s',strjoin(lines,newline));
    end
catch
    % a check must never stop an estimation
end
end

function roots = packageSources()
% The sources of Tools, DCE and CDM on the MATLAB path, for scanOptionNames.
% Only the DCE repository is read with its subfolders: a copy of the functions
% in a folder of the user must not lead to a search through that folder.
roots = {fullfile(fileparts(mfilename('fullpath')),'*.m')};
model = which('MNL');
if isempty(model)
    model = which('MDCEV');
end
if ~isempty(model)
    folder = fileparts(model);
    dce = fileparts(folder);
    if exist(fullfile(dce,'MNL','MNL.m'),'file') == 2 && exist(fullfile(dce,'MXL','MXL.m'),'file') == 2
        roots{end+1} = dce;
    else
        roots{end+1} = fullfile(folder,'*.m');
    end
end
cdm = which('CDM');
if ~isempty(cdm)
    roots{end+1} = fullfile(fileparts(cdm),'*.m');
end
end

function best = nearestName(name,known)
% The known name with the smallest edit distance, letter case and underscores
% ignored, if it is close enough to be a likely misspelling. Among equally
% close names the one that is closest with case and underscores counts.
best = '';
a = lower(strrep(name,'_',''));
bestKey = [max(1,floor(numel(a)/3)),Inf];
for i = 1:numel(known)
    b = lower(strrep(known{i},'_',''));
    if abs(numel(a)-numel(b)) > bestKey(1)
        continue
    end
    d = editDistance(a,b);
    if d > bestKey(1) || d >= max(numel(a),numel(b)) % the second: not one letter in common, as with Z and I
        continue
    end
    key = [d,editDistance(name,known{i})];
    if key(1) < bestKey(1) || key(2) < bestKey(2)
        bestKey = key;
        best = known{i};
    end
end
end

function d = editDistance(a,b)
% Levenshtein distance between two character vectors.
previous = 0:numel(b);
for i = 1:numel(a)
    current = [i,zeros(1,numel(b))];
    for j = 1:numel(b)
        current(j+1) = min([previous(j+1)+1,current(j)+1,previous(j)+(a(i) ~= b(j))]);
    end
    previous = current;
end
d = previous(end);
end
