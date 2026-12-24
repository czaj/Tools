function [outputFile,logFile] = printOutputLinks(outputFile,logFile,show,linkMode)
% printOutputLinks reports where an estimation saved its results. Called at the
% end of an estimation, it prints as the last lines of the output
%
%   Results saved to: C:\full\path\MXL_results_demo.xlsx
%   Screen output saved to: C:\full\path\myscript_20261224_141500.txt
%
% each on its own line, with nothing after the path, so that a person or a
% program reading the output finds the files. The first line is left out if
% outputFile is empty (no results file was written), the second if the screen
% output is not being saved.
%
%   outputFile - the results file that was written ('' if none)
%   logFile    - the text log of the screen output; if omitted or empty, the
%                file of the active diary (see setupDceOutputDefaults), and
%                none if no diary is on
%   show       - 0 prints nothing and only returns the names (default 1)
%
% [outputFile,logFile] = printOutputLinks(...) returns both names as full paths
% (char, '' if there is none): a relative name is completed with the current
% folder. Called without outputs it only prints.
%
% Examples, as the last statement of an estimation function:
%   printOutputLinks(xlsxName)                     % the log is the active diary
%   [Results.OutputFile,Results.OutputLog] = printOutputLinks(xlsxName,'',EstimOpt.Display ~= 0);
% A package that does not need Tools can call it only if it is there:
%   if exist('printOutputLinks','file') == 2, printOutputLinks(xlsxName); end
%
% In the MATLAB desktop on Windows the paths are hyperlinks that open the files;
% everywhere else (matlab -batch, -nodesktop, other systems) they are plain
% text. linkMode ('auto' by default, 'plain' or 'link') overrides this choice;
% it exists for tests.
%
% The function never stops with an error: reporting where the output is must
% not be able to break an estimation.

if nargin < 2
    logFile = '';
end
if nargin < 3 || isempty(show)
    show = 1;
end
if nargin < 4
    linkMode = 'auto';
end

try
    outputFile = fullPath(pathText(outputFile));
catch
    outputFile = '';
end
try
    logFile = pathText(logFile);
    if isempty(logFile)
        logFile = activeDiary();
    else
        logFile = fullPath(logFile);
    end
catch
    logFile = '';
end

try
    if ~isequal(show,0)
        asLink = useLinks(linkMode);
        if ~isempty(outputFile)
            fprintf('%s\n',['Results saved to: ' linkText(outputFile,asLink)]);
        end
        if ~isempty(logFile)
            fprintf('%s\n',['Screen output saved to: ' linkText(logFile,asLink)]);
        end
    end
catch
end
if nargout == 0
    clear outputFile logFile % a call without outputs and without a semicolon must not add "ans = ..." after the lines
end
end

function txt = pathText(value)
% char row vector from a char row, a string scalar or a one-element cellstr
txt = '';
if ischar(value)
    if isrow(value)
        txt = value;
    end
elseif isstring(value)
    if isscalar(value) && ~ismissing(value)
        txt = char(value);
    end
elseif iscellstr(value) && isscalar(value)
    txt = pathText(value{1});
end
if isempty(txt)
    txt = '';
end
end

function filePath = activeDiary()
% full path of the file of the active diary, '' if no diary is on
filePath = '';
if ~strcmpi(get(0,'Diary'),'on')
    return
end
name = pathText(get(0,'DiaryFile'));
if isempty(name)
    return
end
filePath = fullPath(name);
% MATLAB keeps writing to the file it opened when the diary was started. A
% relative diary name therefore no longer says where the file is once the
% current folder has changed: do not report a file that is not there.
if ~strcmp(filePath,name) && exist(filePath,'file') ~= 2
    filePath = '';
end
end

function filePath = fullPath(filePath)
% Completes a relative name with the current folder. On Windows '.' and '..'
% are removed as the system removes them; elsewhere they are left, because
% there '..' after a link is not the folder above in the name.
if isempty(filePath)
    filePath = '';
    return
end
here = pwd;
if ~ispc
    if filePath(1) ~= '/'
        filePath = fullfile(here,filePath);
    end
    return
end
filePath = strrep(filePath,'/','\');
if ~isempty(regexp(filePath,'^[A-Za-z]:\\','once')) || strncmp(filePath,'\\',2)
    % already full: C:\folder\file or \\server\share\file
elseif ~isempty(regexp(filePath,'^[A-Za-z]:','once'))
    % C:file is relative to the current folder of that drive
    if strncmpi(filePath,here,2)
        filePath = fullfile(here,filePath(3:end));
    else
        filePath = [filePath(1:2) '\' filePath(3:end)];
    end
elseif filePath(1) == '\'
    % \folder\file starts at the root of the current drive or share
    filePath = [regexp(here,'^([A-Za-z]:|\\\\[^\\]+\\[^\\]+)','match','once') filePath];
else
    filePath = fullfile(here,filePath);
end
if ~isempty(regexp(filePath,'\\\.{1,2}(\\|$)','once'))
    root = regexp(filePath,'^([A-Za-z]:\\|\\\\[^\\]+\\[^\\]+\\?)','match','once');
    parts = regexp(filePath(numel(root)+1:end),'\\','split');
    keep = cell(1,0);
    for i = 1:numel(parts)
        if strcmp(parts{i},'..')
            keep = keep(1:max(numel(keep)-1,0));
        elseif ~isempty(parts{i}) && ~strcmp(parts{i},'.')
            keep{end+1} = parts{i}; %#ok<AGROW>
        end
    end
    filePath = [root strjoin(keep,'\')];
end
end

function tf = useLinks(linkMode)
linkMode = lower(pathText(linkMode));
if strcmp(linkMode,'link')
    tf = true;
elseif strcmp(linkMode,'plain')
    tf = false;
else
    tf = ispc && usejava('desktop') && isequal(feature('hotlinks'),true);
end
end

function txt = linkText(filePath,asLink)
% A hyperlink that opens the file. Plain text if the path has a character that
% a matlab: link could change (%, &) or that would end the link.
if asLink && isempty(regexp(filePath,'[%&"<>\x00-\x1F]','once'))
    txt = ['<a href="matlab:winopen(''' strrep(filePath,'''','''''') ''')">' filePath '</a>'];
else
    txt = filePath;
end
end
