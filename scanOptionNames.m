function S = scanOptionNames(roots,only)
% SCANOPTIONNAMES Field names of EstimOpt, INPUT and OptimOpt used in the sources.
%
%   S = scanOptionNames(roots) reads the .m files given in the cell array
%   roots, each entry a folder (read with its subfolders), a single file or
%   a pattern such as 'C:\folder\*.m', and returns
%
%     S.EstimOpt, S.INPUT, S.OptimOpt - sorted cell arrays of the field names
%                 that the code reads or sets
%     S.files   - the files that were read (full names)
%     S.dynamic - the files that reach a field of EstimOpt or INPUT through a
%                 variable, as in EstimOpt.(name)
%
%   S = scanOptionNames(roots,only) analyses only the files that have one of
%   the names in the cell array only, and of these only functions: a script
%   sets options, so a misspelt name in a script kept in the folder of a
%   package does not count as used. dceCheckOptions uses this form to look up
%   the few names that are not in dceOptionNames.m.
%
% Folders named tests, the folders of code written by others (DERIVESTsuite,
% Ordered_Probit, mmx_package, mtimesx, bubbleplot) and the unused MIMICx.m
% are skipped. dceOptionNames.m holds the result for the Tools, DCE and CDM
% repositories; tests/updateOptionNames.m writes it again after the code has
% changed, and tests/test_option_names.m compares it with the sources.
%
% What counts as a use of a name (comments are ignored, and so is the text
% of messages for the first pattern):
%   - EstimOpt.Name, also for the copies EstimOpt_0, EstimOpt0, ... and for
%     the short variable names that helper functions give to the same
%     structure (E, EO, O, o, opt, Opt); INPUT.Name (and I.Name, the name
%     DataCleanCDM_hybrid uses); OptimOpt.Name
%   - isfield(EstimOpt,'Name') and isfield(EstimOpt,{'Name1','Name2'})
%   - any call f(EstimOpt,'Name',...) or f(EstimOpt,{'Name1','Name2'},...):
%     this is how local helpers such as optNumber, optField or getOptionFile
%     read an option by its name
%   - the names of a loop "for v = {'Name1','Name2'}" when one of the six
%     lines after it reaches a field through a variable, as in O.(v{1})
% The same patterns are applied to INPUT. A name that is read through a
% variable in any other way is not found.

if ischar(roots) || isstring(roots)
    roots = cellstr(roots);
end
wanted = '';
if nargin > 1 && ~isempty(only)
    wanted = ['[.''](?:',strjoin(only(:)','|'),')(?!\w)']; % the name as a field or as a text
end
skipFolders = {'tests','DERIVESTsuite','Ordered_Probit','mmx_package','mtimesx','bubbleplot'};
skipFiles = {'MIMICx.m'}; % called by nothing; its field names are misspelt (DISPLAY, Latent, NVarCut)
alias = struct( ...
    'EstimOpt','(?:(?<![\w])EstimOpt\w*|(?<![\w.])(?:E|EO|O|o|opt|Opt))', ...
    'INPUT','(?:(?<![\w])INPUT\w*|(?<![\w.])I)', ...
    'OptimOpt','(?:(?<![\w])OptimOpt\w*)');
kinds = fieldnames(alias);

names = struct('EstimOpt',{{}},'INPUT',{{}},'OptimOpt',{{}});
files = {};
dynamic = {};
for r = 1:numel(roots)
    if exist(roots{r},'dir') == 7
        list = dir(fullfile(roots{r},'**','*.m'));
        here = dir(roots{r});
        rootLength = numel(here(1).folder); % the full name of the root
    else
        list = dir(roots{r});
        rootLength = Inf;
    end
    for k = 1:numel(list)
        folder = list(k).folder;
        below = strsplit(folder(min(rootLength,numel(folder))+1:end),filesep); % the folders below the root
        if any(ismember(lower(below),lower(skipFolders))) || any(strcmpi(list(k).name,skipFiles))
            continue
        end
        file = fullfile(folder,list(k).name);
        txt = fileread(file);
        if ~isempty(wanted) && isempty(regexp(txt,wanted,'once'))
            continue
        end
        [code,bare] = stripComments(txt); % bare: the same without the text between quotes
        if ~isempty(wanted) && isempty(regexp(code,'^\s*function\>','once'))
            continue
        end
        files{end+1,1} = file; %#ok<AGROW>
        isDynamic = false;
        for q = 1:numel(kinds)
            kind = kinds{q};
            names.(kind) = [names.(kind); fieldsOf(code,bare,alias.(kind))];
            if ~strcmp(kind,'OptimOpt')
                found = loopNames(code,alias.(kind));
                names.(kind) = [names.(kind); found];
                isDynamic = isDynamic || ~isempty(regexp(bare,[alias.(kind),'\.\('],'once'));
            end
        end
        if isDynamic
            dynamic{end+1,1} = file; %#ok<AGROW>
        end
    end
end
S = struct('EstimOpt',{unique(names.EstimOpt)},'INPUT',{unique(names.INPUT)}, ...
    'OptimOpt',{unique(names.OptimOpt)},'files',{files},'dynamic',{dynamic});
end

function found = fieldsOf(code,bare,alias)
% names after "alias." (not inside a text) and names passed as text right
% after the structure
t = regexp(bare,[alias,'\.([A-Za-z]\w*)'],'tokens');
found = cellfun(@(c) c{1},t(:),'UniformOutput',false);
t = regexp(code,['\w+\(\s*',alias,'\s*,\s*''([A-Za-z]\w*)'''],'tokens');
found = [found; cellfun(@(c) c{1},t(:),'UniformOutput',false)];
t = regexp(code,['\w+\(\s*',alias,'\s*,\s*\{([^}]*)\}'],'tokens');
for i = 1:numel(t)
    found = [found; quotedNames(t{i}{1})]; %#ok<AGROW>
end
end

function found = loopNames(code,alias)
% names listed in "for v = {...}" when a field is reached through a variable
% in one of the six lines that follow
found = {};
lines = regexp(code,'\n','split');
for k = 1:numel(lines)
    t = regexp(lines{k},'^\s*for\s+\w+\s*=\s*\{([^}]*)\}','tokens','once');
    if isempty(t)
        continue
    end
    next = strjoin(lines(k:min(k+6,numel(lines))),newline);
    if ~isempty(regexp(next,[alias,'\.\('],'once'))
        found = [found; quotedNames(t{1})]; %#ok<AGROW>
    end
end
end

function found = quotedNames(txt)
q = regexp(txt,'''([A-Za-z]\w*)''','tokens');
found = cellfun(@(c) c{1},q(:),'UniformOutput',false);
end

function [code,bare] = stripComments(txt)
% code: the text without % comments, block comments and what follows a
% continuation (...); bare: the same with the contents of character vectors
% and strings replaced by spaces.
lines = regexp(txt,'\r?\n','split');
bareLines = lines;
inBlock = false;
for k = 1:numel(lines)
    s = lines{k};
    trimmed = strtrim(s);
    if inBlock
        if strcmp(trimmed,'%}'), inBlock = false; end
        lines{k} = '';
        bareLines{k} = '';
        continue
    elseif strcmp(trimmed,'%{')
        inBlock = true;
        lines{k} = '';
        bareLines{k} = '';
        continue
    elseif isempty(regexp(s,'[%''"]|\.\.\.','once'))
        continue % no comment and no text in this line
    end
    b = s;
    quote = ''; % the quote character of the text we are in, or empty
    cut = numel(s)+1;
    i = 1;
    while i <= numel(s)
        c = s(i);
        if ~isempty(quote)
            if c == quote
                if i < numel(s) && s(i+1) == quote
                    b(i:i+1) = '  ';
                    i = i+1; % doubled quote inside the text
                else
                    quote = '';
                end
            else
                b(i) = ' ';
            end
        elseif c == '%'
            cut = i;
            break
        elseif c == '.' && i+2 <= numel(s) && strcmp(s(i:i+2),'...')
            cut = i;
            break
        elseif c == '"'
            quote = '"';
        elseif c == '''' && ~isTranspose(s,i)
            quote = '''';
        end
        i = i+1;
    end
    lines{k} = s(1:cut-1);
    bareLines{k} = b(1:cut-1);
end
code = strjoin(lines,newline);
bare = strjoin(bareLines,newline);
end

function tf = isTranspose(s,i)
% A quote that directly follows a name, a number, a closing bracket, a dot or
% another transpose is a transpose; any other quote starts a character vector.
tf = i > 1 && ~isempty(regexp(s(i-1),'[\w\)\]\}\.'']','once'));
end
