function EstimOpt = setupDceOutputDefaults(EstimOpt)
% setupDceOutputDefaults detects the calling script and keeps one script diary.
%
% Called by DataCleanDCE, DataCleanDCE2, DataCleanDCE_MDCEV and the CDM data
% functions. It fills in, unless the user has set them:
%   SourceScript  - the file from which the estimation was started: the outermost
%                   file on the call stack that is neither MATLAB's own (e.g. run.m)
%                   nor one of the functions listed in inferSourceScript below.
%                   Not set if there is none (commands typed in the Command
%                   Window or given to matlab -batch).
%   OutputDir     - the folder for the output files: output next to SourceScript,
%                   or output in the current folder if there is no script. The
%                   folder is created. If it cannot be created or written to, the
%                   output goes, with a warning, to output in the current folder
%                   or to DCE_output in the temporary folder.
%   OutputLogFile - full path of the text file to which the screen output is saved
%                   (a diary): <script name>_<yyyyMMdd_HHmmss>.txt in OutputDir
%                   ('DCE' if there is no script; _2, _3, ... is added if another
%                   MATLAB session has taken the name). A diary started by the
%                   user is kept and used instead. EstimOpt.SaveTxtOutput = 0: no
%                   diary is started. If the diary cannot be started a warning is
%                   issued and the estimation goes on without it.
%                   An existing log is never replaced: if the file that the user
%                   named in OutputLogFile exists, (1), (2), ... is added to the
%                   name, as for the results files. A log that is on for this
%                   name goes on. A name
%                   filled in here is marked in EstimOpt.OutputLogFileAuto: when
%                   the options are used again after that diary was closed, the
%                   earlier log is kept and a new one is started.
% The diary stays on after the estimation, so later output of the session is
% saved in the same file until the next call starts a new diary or diary off.

if nargin < 1 || isempty(EstimOpt)
    EstimOpt = struct();
end

if ~isfield(EstimOpt,'SourceScript') || isempty(EstimOpt.SourceScript)
    sourceScript = inferSourceScript();
    if ~isempty(sourceScript)
        EstimOpt.SourceScript = sourceScript;
    end
else
    sourceScript = char(string(EstimOpt.SourceScript));
end

if ~isfield(EstimOpt,'OutputDir') || isempty(EstimOpt.OutputDir)
    if ~isempty(sourceScript) && exist(sourceScript,'file') == 2
        EstimOpt.OutputDir = fullfile(fileparts(sourceScript),'output');
    else
        EstimOpt.OutputDir = fullfile(pwd,'output');
    end
end
EstimOpt.OutputDir = usableOutputDir(EstimOpt.OutputDir);

currentDiary = currentDiaryFile();
% A log name that an earlier call of this function filled in (the options are
% used again) is not a name chosen by the user. Unless that log is the active
% diary it is left as it is and this call starts or adopts a log as for new
% options; a name chosen by the user is replaced, see below. The same when no
% log is wanted any more: the active one is then closed below.
noLog = isfield(EstimOpt,'SaveTxtOutput') && isequal(EstimOpt.SaveTxtOutput,0);
if isfield(EstimOpt,'OutputLogFile') && ~isempty(EstimOpt.OutputLogFile) && ...
        isfield(EstimOpt,'OutputLogFileAuto') && ~isempty(EstimOpt.OutputLogFileAuto) && ...
        strcmpi(absolutePath(EstimOpt.OutputLogFile),absolutePath(EstimOpt.OutputLogFileAuto)) && ...
        (noLog || ~strcmpi(absolutePath(EstimOpt.OutputLogFile),absolutePath(currentDiary)))
    EstimOpt.OutputLogFile = '';
end
if ~isempty(currentDiary)
    if isfield(EstimOpt,'OutputLogFile') && ~isempty(EstimOpt.OutputLogFile)
        requestedDiary = absolutePath(char(string(EstimOpt.OutputLogFile)));
        numbered = isAutoDiary(currentDiary) && isappdata(0,'DCEAutoDiaryRequested') && strcmpi(getappdata(0,'DCEAutoDiaryRequested'),requestedDiary);
        if (strcmpi(absolutePath(currentDiary),requestedDiary) || numbered) && ~(noLog && isAutoDiary(currentDiary))
            if numbered
                EstimOpt.OutputLogFile = absolutePath(currentDiary); % the log that was started for this name, with a number
            end
            return
        end
        diary off;
    elseif isAutoDiary(currentDiary)
        diary off;
    else
        EstimOpt.OutputLogFile = absolutePath(currentDiary);
        EstimOpt.OutputLogFileAuto = EstimOpt.OutputLogFile; % filled in here, not chosen in the options
        return
    end
end

if noLog
    return
end

namedByUser = isfield(EstimOpt,'OutputLogFile') && ~isempty(EstimOpt.OutputLogFile);
if namedByUser
    logFile = absolutePath(EstimOpt.OutputLogFile);
    requestedLog = logFile;
    [logDir,logBase,logExt] = fileparts(logFile);
    if ~isempty(logDir)
        [~,~] = mkdir(logDir);
    end
    k = 0;
    while ~reserveName(logFile) && k < 10000 % an existing file is kept
        k = k + 1;
        logFile = fullfile(logDir,sprintf('%s(%d)%s',logBase,k,logExt));
    end
else
    requestedLog = '';
    if ~isempty(sourceScript) && exist(sourceScript,'file') == 2
        [~,scriptBase] = fileparts(sourceScript);
    else
        scriptBase = 'DCE';
    end
    logBase = [safeFileName(scriptBase) '_' char(datetime('now','Format','yyyyMMdd_HHmmss'))];
    logFile = absolutePath(fullfile(EstimOpt.OutputDir,[logBase '.txt']));
    % A log of this name may have been started within the same second. The log
    % of this session is continued; a name taken by another MATLAB session,
    % also one that starts at this very moment, is left alone.
    k = 1;
    while ~isAutoDiary(logFile) && ~reserveName(logFile) && k < 100
        k = k + 1;
        logFile = absolutePath(fullfile(EstimOpt.OutputDir,sprintf('%s_%d.txt',logBase,k)));
    end
end

try
    logDir = fileparts(logFile);
    if ~isempty(logDir)
        [~,~] = mkdir(logDir);
    end
    diary(logFile);
    diary on;
catch diaryError
    % an estimation does not stop because its screen output cannot be saved
    warning('setupDceOutputDefaults:Diary','The screen output is not being saved to %s: %s',logFile,diaryError.message);
    return
end
EstimOpt.OutputLogFile = logFile;
if ~namedByUser
    EstimOpt.OutputLogFileAuto = logFile; % filled in here, not chosen in the options
end
setappdata(0,'DCEAutoDiaryFile',logFile);
setappdata(0,'DCEAutoDiaryRequested',requestedLog);
fprintf('DCE screen output is being saved to: %s\n',logFile);
end

function outputDir = usableOutputDir(outputDir)
% Creates the output folder and checks that a file can be written to it. An
% estimation does not stop because the folder cannot be used: the output then
% goes, with a warning, to output in the current folder or to DCE_output in the
% temporary folder.
[ok,msg] = canWriteTo(outputDir);
if ok
    return
end
requested = char(string(outputDir));
fallback = {fullfile(pwd,'output'),fullfile(tempdir,'DCE_output')};
for i = 1:numel(fallback)
    if canWriteTo(fallback{i})
        warning('setupDceOutputDefaults:OutputDir', ...
            'The output folder %s cannot be used (%s). The output goes to %s instead.',requested,msg,fallback{i});
        outputDir = fallback{i};
        return
    end
end
warning('setupDceOutputDefaults:OutputDir', ...
    'The output folder %s cannot be used (%s). The results will be returned but not saved in files.',requested,msg);
end

function [ok,msg] = canWriteTo(folder)
% creates the folder if needed, then writes and deletes a small file in it
[ok,msg] = mkdir(folder); % with outputs: no error, and none if the folder exists
msg = strtrim(msg);
if ~ok
    return
end
probe = [tempname(char(string(folder))) '.tmp'];
[fid,msg] = fopen(probe,'w');
ok = fid >= 0;
if ok
    fclose(fid);
    quiet = warning('off','MATLAB:DELETE:Permission'); % e.g. a synchronising program holds the file for a moment
    delete(probe);
    warning(quiet);
end
end

function tf = reserveName(filePath)
% True if no file of this name exists and this session is the one that takes
% the name; the empty file is then created. exist() alone cannot tell: two
% sessions that start at the same moment both find the name free. mkdir creates
% a folder for one caller only (the other is told that it exists), so a marker
% folder next to the file decides who takes the name.
tf = false;
if exist(filePath,'file') == 2
    return
end
marker = [filePath '.lock'];
[made,~,id] = mkdir(marker);
if made && ~isempty(id)
    return % MATLAB:MKDIR:DirectoryExists: another session is taking the name now
end
if exist(filePath,'file') ~= 2 % not taken in the meantime
    fid = fopen(filePath,'a');
    if fid >= 0
        fclose(fid);
    end
    tf = true; % also if the file or the marker cannot be created: starting the diary will say why
end
if made
    [~,~] = rmdir(marker);
end
end

function tf = isAutoDiary(filePath)
tf = false;
try
    if isappdata(0,'DCEAutoDiaryFile')
        tf = strcmpi(absolutePath(filePath),absolutePath(getappdata(0,'DCEAutoDiaryFile')));
    end
catch
    tf = false;
end
end

function filePath = currentDiaryFile()
filePath = '';
try
    if strcmpi(get(0,'Diary'),'on')
        filePath = char(get(0,'DiaryFile'));
        if ~isempty(filePath)
            [folder,~,~] = fileparts(filePath);
            if isempty(folder)
                filePath = fullfile(pwd,filePath);
            end
        end
    end
catch
    filePath = '';
end
end

function filePath = absolutePath(filePath)
% completes a relative name with the current folder
filePath = char(string(filePath));
if ispc
    isRelative = isempty(regexp(filePath,'^([A-Za-z]:|[\\/])','once'));
else
    isRelative = ~strncmp(filePath,'/',1);
end
if isRelative && ~isempty(filePath)
    filePath = fullfile(pwd,filePath);
end
end

function sourceScript = inferSourceScript()
sourceScript = '';
stack = dbstack('-completenames');
skipFiles = {'setupDceOutputDefaults.m','DataCleanDCE.m','DataCleanDCE2.m', ...
    'DataCleanDCE_MDCEV.m','DataCleanCDM.m','CDM.m','CDM_hurdle.m','CDM_post.m','writeResultsXlsx.m','genOutput.m','genOutput_LCMXL.m', ...
    'DataCleanCDM_hybrid.m','CDM_hybrid.m','CDM_hybrid_output.m', ... % the estimators: called without a script they are not the script
    'MNL.m','MXL.m','GMXL.m','LC.m','LCMXL.m','LML.m','HMNL.m','HMXL.m','HLC.m','MIMIC.m','MDCEV.m','MMDCEV.m'};
for i = numel(stack):-1:1
    filePath = stack(i).file;
    if isempty(filePath) || exist(filePath,'file') ~= 2
        continue
    end
    if strncmpi(filePath,[matlabroot filesep],numel(matlabroot)+1)
        continue % MATLAB's own files, e.g. run.m when a script is started with run('script.m')
    end
    [~,fileName,ext] = fileparts(filePath);
    if any(strcmpi([fileName ext],skipFiles))
        continue
    end
    sourceScript = filePath;
    return
end
end

function fileBase = safeFileName(fileBase)
fileBase = char(string(fileBase));
fileBase = regexprep(fileBase,'[\r\n\t]+',' ');
fileBase = regexprep(fileBase,'[<>:"/\\|?*]+',' - ');
fileBase = regexprep(fileBase,'\s+',' ');
fileBase = regexprep(strtrim(fileBase),'[\. ]+$','');
if isempty(fileBase)
    fileBase = 'DCE';
end
end
