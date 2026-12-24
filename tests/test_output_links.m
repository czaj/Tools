function test_output_links
% The place of the output files and how it is reported: printOutputLinks, the
% saving block of genOutput, writeResultsXlsx and setupDceOutputDefaults.
% Fast, self-contained; works in batch mode and in the desktop.
here = pwd;
work = tempname; mkdir(work);
hadDiary = strcmpi(get(0,'Diary'),'on'); oldDiary = get(0,'DiaryFile');
hadAuto = isappdata(0,'DCEAutoDiaryFile'); oldAuto = '';
if hadAuto, oldAuto = getappdata(0,'DCEAutoDiaryFile'); end
oldWarn = warning; oldPath = path;
restore = onCleanup(@() cleanUp(here,work,hadDiary,oldDiary,hadAuto,oldAuto,oldWarn,oldPath)); %#ok<NASGU>
diary off
cd(work); work = pwd;
quote = '''';
odd = ['za' char([380 243 322 263]) ' d' quote 'Art'];   % a space, an apostrophe, letters outside ASCII
mkdir(fullfile(work,odd));

%% printOutputLinks: the two lines, full paths, nothing after the path
f = fullfile(work,odd,'MXL results.xlsx'); l = fullfile(work,odd,'log.txt');
[txt,a,b] = evalc('printOutputLinks(f,l,1,''plain'')');
assert(isequal(printedLines(txt),{['Results saved to: ' f];['Screen output saved to: ' l]}),'Wrong lines: %s',txt);
assert(ischar(a) && ischar(b) && strcmp(a,f) && strcmp(b,l));
[txt,a,b] = evalc('printOutputLinks(string(f),{l},1,''plain'')');          % string and one-cell input
assert(isequal(printedLines(txt),{['Results saved to: ' f];['Screen output saved to: ' l]}) && strcmp(a,f) && strcmp(b,l));
[txt,a,b] = evalc('printOutputLinks(f,l,0)');                             % show = 0: names only
assert(isempty(txt) && strcmp(a,f) && strcmp(b,l));
txt = evalc('printOutputLinks(f,l,1,''plain'')');                         % no outputs, no semicolon: no "ans = ..."
assert(isequal(printedLines(txt),{['Results saved to: ' f];['Screen output saved to: ' l]}),'Wrong lines: %s',txt);
% a relative name is completed with the current folder
[txt,a] = evalc('printOutputLinks(fullfile(''sub'',''r.xlsx''),'''',1,''plain'')');
assert(strcmp(a,fullfile(work,'sub','r.xlsx')) && isequal(printedLines(txt),{['Results saved to: ' a]}));
if ispc
    [~,a] = evalc('printOutputLinks(''sub\..\other\.\r.xlsx'','''',0)');
    assert(strcmp(a,fullfile(work,'other','r.xlsx')),'%s',a);
    [~,a] = evalc('printOutputLinks(''sub/r.xlsx'','''',0)');
    assert(strcmp(a,fullfile(work,'sub','r.xlsx')),'%s',a);
    [~,a] = evalc('printOutputLinks(''\top\r.xlsx'','''',0)');
    assert(strcmp(a,[work(1:2) '\top\r.xlsx']),'%s',a);
    [~,a] = evalc('printOutputLinks(''\\server\share\a\..\r.xlsx'','''',0)');
    assert(strcmp(a,'\\server\share\r.xlsx'),'%s',a);
    [~,a] = evalc('printOutputLinks(''C:\a b\r.xlsx'','''',0)');           % a full path is not touched
    assert(strcmp(a,'C:\a b\r.xlsx'),'%s',a);
end
% no results file: no first line; nothing at all without a log
[txt,a,b] = evalc('printOutputLinks('''','''',1,''plain'')');
assert(isempty(txt) && ischar(a) && isempty(a) && ischar(b) && isempty(b));
[txt,a,b] = evalc('printOutputLinks('''',l,1,''plain'')');
assert(isequal(printedLines(txt),{['Screen output saved to: ' l]}) && isempty(a) && strcmp(b,l));
% input that is not a name never stops the caller
bad = {[],42,struct('a',1),@sin,string(missing),["a","b"],{'a','b'},['ab';'cd'],{}};
for i = 1:numel(bad)
    x = bad{i}; %#ok<NASGU>
    [txt,a,b] = evalc('printOutputLinks(x,x,x,x)');
    assert(ischar(a) && isempty(a) && ischar(b) && isempty(b),'Input %d.',i);
end
[txt,a] = evalc('printOutputLinks(f)');                                   % one argument, no diary
assert(strcmp(a,f) && numel(printedLines(txt)) == 1);
% hyperlinks (Windows desktop): apostrophes doubled; plain text if the link could be altered
txt = evalc('printOutputLinks(f,l,1,''link'');'); L = printedLines(txt);
assert(strcmp(L{1},['Results saved to: <a href="matlab:winopen(''' strrep(f,quote,[quote quote]) ''')">' f '</a>']),'%s',L{1});
assert(strcmp(L{2},['Screen output saved to: <a href="matlab:winopen(''' strrep(l,quote,[quote quote]) ''')">' l '</a>']));
p = fullfile(work,'100%25 R&D','r.xlsx');
txt = evalc('printOutputLinks(p,'''',1,''link'');');
assert(isequal(printedLines(txt),{['Results saved to: ' p]}));
if ~(ispc && usejava('desktop'))
    txt = evalc('printOutputLinks(f,l);');                                  % batch mode: plain text by itself
    assert(isequal(printedLines(txt),{['Results saved to: ' f];['Screen output saved to: ' l]}));
end
% the log is the active diary
d1 = fullfile(work,odd,'diary one.txt');
diary(d1);
[txt,~,b] = evalc('printOutputLinks(f,'''',1,''plain'')');
assert(strcmp(b,d1) && isequal(printedLines(txt),{['Results saved to: ' f];['Screen output saved to: ' d1]}));
diary off
[txt,~,b] = evalc('printOutputLinks(f,'''',1,''plain'')');
assert(isempty(b) && numel(printedLines(txt)) == 1);
diary('rel diary.txt');                                                   % a relative diary name
[~,~,b] = evalc('printOutputLinks(f,'''',0)');
assert(strcmp(b,fullfile(work,'rel diary.txt')),'%s',b);
cd(fullfile(work,odd));                                                   % ... is not guessed after cd
[~,~,b] = evalc('printOutputLinks(f,'''',0)');
assert(isempty(b),'%s',b);
diary off; cd(work);
fprintf('test_output_links: printOutputLinks passed.\n');

%% genOutput: third output, full paths, last lines, overwriting, a folder that cannot be created
R = struct('DetailsA',[1,0,.2,.001;-.4,0,.1,.02],'Dist',[-1;-1],'stats',[],'EstimationSeconds',NaN);
N = struct('DetailsA',{{'Constant';'Cost'}}); H = struct('DetailsA',{{'';'tb'}});
head = {'Tiny','model'}; tail = cell(16,2); tail(13:16,:) = repmat({'Estimation method','none'},4,1);
call = '[C,xf,lf] = genOutput(O,R,head,tail,N,{''DetailsA''},{''DetailsA''},H,{''DetailsA''});';
O = struct('Display',1,'OutputDir','rel out','OutputFilePrefix','tiny','SaveTxtOutput',0);   % relative folder
diary(d1);
txt = evalc(call); L = printedLines(txt);
assert(strcmp(xf,fullfile(work,'rel out','tiny.xlsx')) && exist(xf,'file') == 2,'%s',xf);
assert(strcmp(lf,d1) && iscell(C) && strcmp(L{end-1},['Results saved to: ' plainOrLink(xf)]) && ...
    strcmp(L{end},['Screen output saved to: ' plainOrLink(lf)]),'Last lines: %s | %s',L{end-1},L{end});
diary off
O.Display = 0;                                                            % quiet: same names, nothing printed
txt = evalc(call);
assert(isempty(strtrim(txt)) && strcmp(xf,fullfile(work,'rel out','tiny.xlsx')) && isempty(lf));
O.Display = 1; O.xlsOverwrite = 0;                                        % keep the file: the new name is reported
txt = evalc(call); L = printedLines(txt);
assert(strcmp(xf,fullfile(work,'rel out','tiny(1).xlsx')) && exist(xf,'file') == 2 && ...
    strcmp(L{end},['Results saved to: ' plainOrLink(xf)]),'%s',xf);
% ... also when another session takes the next name at this moment (its marker folder is there): the
% name is not shared; a marker left behind by a session that died delays the next save but does not block it
mkdir(fullfile(work,'rel out','tiny(2).xlsx.lock'));
t0 = tic; evalc(call); waited = toc(t0);
assert(strcmp(xf,fullfile(work,'rel out','tiny(2).xlsx')) && exist(xf,'file') == 2 && waited > 1,'%s after %.1f s',xf,waited);
rmdir(fullfile(work,'rel out','tiny(2).xlsx.lock'));
d = dir(fullfile(work,'rel out')); d = d(~[d.isdir]);
assert(all([d.bytes] > 0) && isempty(dir(fullfile(work,'rel out','*.lock'))),'A taken name was left unwritten, or a marker was left.');
fid = fopen(fullfile(work,'a file'),'w'); fclose(fid);
O.OutputDir = fullfile(work,'a file','below');                            % cannot be created: no error, no line
warning('off','writeResultsXlsx:ExportFailed'); lastwarn('');
txt = evalc(call); [~,id] = lastwarn;
assert(isempty(xf) && ischar(xf) && strcmp(id,'writeResultsXlsx:ExportFailed') && ~contains(txt,'saved to:'),'%s',txt);
% SaveTxtOutput = 0 and no diary: another text file of the folder is not taken for the log
fid = fopen(fullfile(work,'rel out','notes.txt'),'w'); fprintf(fid,'not a log\n'); fclose(fid);
O = struct('Display',0,'OutputDir',fullfile(work,'rel out'),'OutputFilePrefix','nolog','SaveTxtOutput',0);
evalc(call);
assert(~any(strcmp(cellstr(sheetnames(xf)),'Log')),'An unrelated text file became the Log sheet.');
fprintf('test_output_links: genOutput and writeResultsXlsx passed.\n');

%% setupDceOutputDefaults
% the script is not one of MATLAB's own files (run.m when started with run('script.m'))
e = setupDceOutputDefaults(struct('OutputDir',fullfile(work,'s1'),'SaveTxtOutput',0));
assert(isfield(e,'SourceScript') && ~strncmpi(e.SourceScript,[matlabroot filesep],numel(matlabroot)+1),'%s',e.SourceScript);
st = dbstack('-completenames');
assert(any(strcmpi(e.SourceScript,{st.file})));
% an output folder that cannot be created does not stop the estimation
warning('off','setupDceOutputDefaults:OutputDir'); lastwarn('');
e = setupDceOutputDefaults(struct('OutputDir',fullfile(work,'a file','below'),'SaveTxtOutput',0));
[~,id] = lastwarn;
assert(strcmp(id,'setupDceOutputDefaults:OutputDir') && strcmp(e.OutputDir,fullfile(work,'output')) && exist(e.OutputDir,'dir') == 7,'%s',e.OutputDir);
% nor does a log that cannot be started
warning('off','setupDceOutputDefaults:Diary'); lastwarn('');
evalc('e = setupDceOutputDefaults(struct(''OutputDir'',fullfile(work,''s1''),''OutputLogFile'',fullfile(work,''a file'',''log.txt'')));');
[~,id] = lastwarn;
assert(strcmp(id,'setupDceOutputDefaults:Diary') && strcmpi(get(0,'Diary'),'off'));
% two calls within one second: the first log is continued, not deleted
evalc('e1 = setupDceOutputDefaults(struct(''OutputDir'',fullfile(work,''s2'')));');
fprintf('MARKER ONE\n');
evalc('e2 = setupDceOutputDefaults(struct(''OutputDir'',fullfile(work,''s2'')));');
fprintf('MARKER TWO\n');
diary off
logs = dir(fullfile(work,'s2','*.txt')); all2 = '';
for i = 1:numel(logs), all2 = [all2 fileread(fullfile(work,'s2',logs(i).name))]; end %#ok<AGROW>
assert(contains(all2,'MARKER ONE') && contains(all2,'MARKER TWO'),'A log was deleted.');
assert(exist(e1.OutputLogFile,'file') == 2 && exist(e2.OutputLogFile,'file') == 2);
% a log of another session with the same name is left alone
evalc('e3 = setupDceOutputDefaults(struct(''OutputDir'',fullfile(work,''s3'')));'); diary off
fid = fopen(e3.OutputLogFile,'a'); fprintf(fid,'OTHER SESSION\n'); fclose(fid);
rmappdata(0,'DCEAutoDiaryFile');                                          % as if that log were not of this session
evalc('e4 = setupDceOutputDefaults(struct(''OutputDir'',fullfile(work,''s3'')));'); diary off
assert(contains(fileread(e3.OutputLogFile),'OTHER SESSION') && ~strcmp(e3.OutputLogFile,e4.OutputLogFile),'Two sessions share one log.');
% ... nor is a name that another session is taking at this very moment (its marker folder is there)
[~,scriptName] = fileparts(e4.SourceScript); now7 = datetime('now');
for s = 0:3   % the names of this and the next seconds
    mkdir(fullfile(work,'s7',[scriptName '_' char(now7 + seconds(s),'yyyyMMdd_HHmmss') '.txt.lock']));
end
rmappdata(0,'DCEAutoDiaryFile');
evalc('e7 = setupDceOutputDefaults(struct(''OutputDir'',fullfile(work,''s7'')));'); diary off
assert(~isempty(regexp(e7.OutputLogFile,'_\d{8}_\d{6}_2\.txt$','once')) && exist(e7.OutputLogFile,'file') == 2,'%s',e7.OutputLogFile);
assert(isempty(dir(fullfile(work,'s2','*.lock'))) && isempty(dir(fullfile(work,'s3','*.lock'))),'A marker folder was left.');
% a relative output folder with the name of a folder on the MATLAB path; full path of the log
mkdir(fullfile(work,'onpath','zz_out_dir')); addpath(fullfile(work,'onpath','zz_out_dir'));
evalc('e5 = setupDceOutputDefaults(struct(''OutputDir'',''zz_out_dir''));'); diary off
rmpath(fullfile(work,'onpath','zz_out_dir'));
assert(exist(fullfile(work,'zz_out_dir'),'dir') == 7 && strncmp(e5.OutputLogFile,fullfile(work,'zz_out_dir'),numel(fullfile(work,'zz_out_dir'))) && exist(e5.OutputLogFile,'file') == 2,'%s',e5.OutputLogFile);
% the diary of the user is kept
ud = fullfile(work,'user diary.txt'); diary(ud);
evalc('e6 = setupDceOutputDefaults(struct(''OutputDir'',fullfile(work,''s6'')));');
assert(strcmpi(get(0,'Diary'),'on') && strcmpi(get(0,'DiaryFile'),ud) && strcmpi(e6.OutputLogFile,ud));
fprintf('USER DIARY LINE\n');
diary off
% ... also when the options that adopted it are used again after it was closed
evalc('e6 = setupDceOutputDefaults(e6);'); diary off
assert(contains(fileread(ud),'USER DIARY LINE') && ~strcmpi(e6.OutputLogFile,ud),'The diary of the user was replaced.');
% options used again after their log was closed: that log is kept and a new one is started
evalc('e8 = setupDceOutputDefaults(struct(''OutputDir'',fullfile(work,''s8'')));'); fprintf('FIRST RUN TEXT\n'); diary off
evalc('e9 = setupDceOutputDefaults(e8);'); fprintf('SECOND RUN TEXT\n'); diary off
assert(contains(fileread(e8.OutputLogFile),'FIRST RUN TEXT') && contains(fileread(e9.OutputLogFile),'SECOND RUN TEXT'),'The log of an earlier run was replaced.');
% ... whereas a log named by the user is replaced
named = fullfile(work,'s8','named.txt');
evalc('eu = setupDceOutputDefaults(struct(''OutputDir'',fullfile(work,''s8''),''OutputLogFile'',named));'); fprintf('NAMED ONE\n'); diary off
evalc('eu = setupDceOutputDefaults(eu);'); fprintf('NAMED TWO\n'); diary off
txt = fileread(named);
assert(strcmp(eu.OutputLogFile,named) && ~contains(txt,'NAMED ONE') && contains(txt,'NAMED TWO'),'A log named by the user must be replaced.');
fprintf('test_output_links: setupDceOutputDefaults passed.\n');
end

function L = printedLines(txt)
% printed lines without the final line break
L = regexp(regexprep(txt,'\r?\n$',''),'\r?\n','split')';
if isscalar(L) && isempty(L{1})
    L = cell(0,1);
end
end

function txt = plainOrLink(filePath)
% what genOutput prints for a path here: plain text, or a hyperlink in the Windows desktop
txt = filePath;
if ispc && usejava('desktop') && isequal(feature('hotlinks'),true)
    txt = ['<a href="matlab:winopen(''' strrep(filePath,'''','''''') ''')">' filePath '</a>'];
end
end

function cleanUp(here,work,hadDiary,oldDiary,hadAuto,oldAuto,oldWarn,oldPath)
diary off
cd(here);
path(oldPath);
warning(oldWarn);
if isappdata(0,'DCEAutoDiaryFile'), rmappdata(0,'DCEAutoDiaryFile'); end
if hadAuto, setappdata(0,'DCEAutoDiaryFile',oldAuto); end
if hadDiary, diary(oldDiary); end
[~,~] = rmdir(work,'s');
end
