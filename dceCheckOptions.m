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
% warning that lists the unknown ones, each with the most similar known name:
%
%   Warning: EstimOpt.NamesMea_exp is not an option of the package - did you mean NamesMeaExp?
%   The field is ignored. warning('off','DCE:UnknownOption') switches this check off.
%
% It is called at the start of DataCleanDCE, DataCleanDCE2, DataCleanDCE_MDCEV
% and DataCleanVCE. It only warns: the structures are not changed, the
% estimation goes on, and the function never raises an error.
%
% The warning has the identifier DCE:UnknownOption. It is not issued when
% EstimOpt.Display is 0, and it is switched off altogether with
%
%   warning('off','DCE:UnknownOption')
%
% unknown is a cell array with the names found ('EstimOpt.Name', 'INPUT.Name'),
% whether or not the warning was printed. The known names are those that the
% Tools, DCE and CDM code reads or sets (see dceOptionNames), so a structure
% returned by one of the functions can be passed in again.

unknown = cell(0,1);
try
    known = dceOptionNames();
    lines = cell(0,1);
    checked = {'EstimOpt','INPUT'};
    given = {EstimOpt,INPUT};
    kind = {'an option of the package','a field that the package reads'};
    for s = 1:2
        if ~isstruct(given{s})
            continue
        end
        names = fieldnames(given{s});
        names = names(~ismember(names,known.(checked{s})));
        for i = 1:numel(names)
            unknown{end+1,1} = [checked{s},'.',names{i}]; %#ok<AGROW>
            lines{end+1,1} = sprintf('%s.%s is not %s',checked{s},names{i},kind{s}); %#ok<AGROW>
            suggestion = nearestName(names{i},known.(checked{s}));
            if isempty(suggestion)
                lines{end} = [lines{end},'.'];
            else
                lines{end} = [lines{end},' - did you mean ',suggestion,'?'];
            end
        end
    end
    quiet = isstruct(EstimOpt) && isfield(EstimOpt,'Display') && isequal(EstimOpt.Display,0);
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
    if d > bestKey(1)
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
