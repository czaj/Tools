function test_start_from_backup
% The global B_backup as a source of starting values (startFromBackup, keepBackup,
% outputf, dceWithoutBackup): what the user put there is used, what an estimation
% left there only with EstimOpt.UseBackup = 1 or in a second run of the same model.
% The models of DCE have the same test (test_all_models_common, part 'backup').
global B_backup B_backup_auto B_backup_run %#ok<GVMIS>
kept = {B_backup,B_backup_auto,B_backup_run}; restore = onCleanup(@() putBack(kept)); %#ok<NASGU>
b = [0.16;-0.49;0]; E = struct('Display',1); quiet = struct('Display',0); request = struct('Display',1,'UseBackup',1);

% values of the user: a column or a row with the right number of elements, whatever UseBackup is
B_backup = []; B_backup_auto = []; B_backup_run = [];
assert(isempty(startFromBackup(E,3)),'Starting values from an empty B_backup.');
for v = {b,b',zeros(3,1),[1;2;3]}
    B_backup = v{1};
    for e = {E,quiet,request,struct()}
        [~,ok] = evalc('isequal(startFromBackup(e{1},3),v{1}(:)) && isequal(startFromBackup(e{1},[2 3]),v{1}(:)) && isempty(startFromBackup(e{1},4)) && isempty(startFromBackup(e{1},{[3 2]}))');
        assert(ok,'Values of the user in B_backup.');
    end
end
B_backup = ones(3,2); % one column for each respondent, as in GWMNL
assert(isempty(startFromBackup(quiet,6)) && isempty(startFromBackup(quiet,3)) && isequal(startFromBackup(quiet,{[3 2]}),ones(3,2)),'A matrix in B_backup.');
B_backup = b; [text,~] = evalc('startFromBackup(E,3)'); [silent,~] = evalc('startFromBackup(quiet,3)');
assert(contains(text,'Using the starting values from Backup') && isempty(silent),'Message: "%s", with Display = 0: "%s".',text,silent);

% values that outputf leaves: used on request only, and one line says so
for x = {b,zeros(3,1),b(:)*1e8,[1;NaN;2]}
    B_backup = []; evalc('outputf(x{1}*0,struct(''iteration'',0,''fval'',1),''init'')'); evalc('outputf(x{1},struct(''iteration'',1,''fval'',1),''iter'')'); outputf(x{1},struct('iteration',1,'fval',1),'done');
    assert(numel(B_backup) == 3 && ~isequal(B_backup,x{1}) && max(abs(B_backup-x{1})) <= 2*eps(max(abs(x{1}))) && isequaln(B_backup_auto,x{1}),'outputf keeps %s.',mat2str(B_backup,17));
    [text,used] = evalc('startFromBackup(E,3,''MXL_d'')'); lines = strsplit(strtrim(text),newline);
    assert(isempty(used) && isscalar(lines) && contains(text,'EstimOpt.UseBackup = 1') && contains(text,'Results.MXL_d.b0 = B_backup'),'Values left by an estimation: %d used, "%s".',numel(used),text);
    [silent,used] = evalc('startFromBackup(quiet,3)'); assert(isempty(used) && isempty(silent),'Values left by an estimation, Display = 0: "%s".',silent);
    [text,used] = evalc('startFromBackup(E,4)'); assert(isempty(used) && isempty(text),'Values that do not fit: "%s".',text);
    [~,used] = evalc('startFromBackup(request,3)'); assert(isequaln(used,x{1}),'EstimOpt.UseBackup = 1: %s.',mat2str(used,17));
    [~,used] = evalc('startFromBackup(struct(''UseBackup'',0),3)'); assert(isempty(used),'EstimOpt.UseBackup = 0: %s.',mat2str(used,17));
end

% what the user does with them: the estimates of the model that has just finished, a changed or a longer copy
evalc('outputf(b,struct(''iteration'',3,''fval'',1),''iter'')'); left = B_backup;
change = {b,'the estimates';-left,'the other sign';left.*[1;0;1],'a value set to zero';[left(1:2);7],'one element';b+1e-15,'digits lost in printing'};
for i = 1:size(change,1)
    evalc('outputf(b,struct(''iteration'',3,''fval'',1),''iter'')'); B_backup = change{i,1};
    [~,used] = evalc('startFromBackup(E,3)'); assert(isequal(used,change{i,1}),'B_backup changed by the user (%s): %s used.',change{i,2},mat2str(used,17));
end
evalc('outputf(b,struct(''iteration'',3,''fval'',1),''iter'')'); B_backup = [B_backup;0;0];
[~,used] = evalc('startFromBackup(E,5)'); assert(numel(used) == 5,'A longer copy of B_backup: %d values used.',numel(used));

% the same model again, with the results of the first run in Results: goes on from it, whatever changes in the optimizer, the draws or the output
data = struct('Y',repmat([0;1;1;0],500,1),'Xa',reshape(sin(1:4000),2000,2),'W',[]); spec = struct('NP',100,'NCT',10,'NAlt',2,'WTP_space',0,'Dist',[0 0],'Display',1,'HessEstFix',5,'NRep',100);
R = struct('MNL',struct('bhat',[1;2;3]),'mine',struct('bhat',b,'LL',-1)); % the field can have any name
again = spec; again.HessEstFix = 0; again.NRep = 1000; again.ProjectName = 'x'; again.StepTolerance = 1e-9; again.HaltonSkip = 5; again.NamesA = {'a';'b'};
other = spec; other.WTP_space = 1; held = spec; held.BActive = [1 0]; otherY = data; otherY.Y([1 2]) = [1;0]; twoY = data; twoY.Y(1:4) = [1;0;0;1]; otherX = data; otherX.Xa(7) = 0; more = data; more.Xm = ones(2000,1); swapped = data; swapped.Xa = data.Xa([2:2000,1],:);
never = again; never.UseBackup = 0; request.WTP_space = 1; same = struct('mine',struct('bhat',b)); changed = struct('mine',struct('bhat',b+1e-3)); same.mine.b0 = b;
c = {data,again,R,3,'the same model again';data,never,R,0,'UseBackup = 0';data,other,R,0,'another specification';data,held,R,0,'a parameter held';otherY,spec,R,0,'another choice';twoY,spec,R,0,'other choices in two tasks';otherX,spec,R,0,'another attribute'; ...
    more,spec,R,0,'one more field of INPUT';swapped,spec,R,0,'rows in another order';data,spec,changed,0,'results of another run';data,spec,struct,0,'no results passed on';data,spec,[],0,'Results empty';data,spec,same,0,'starting values in b0'; ...
    otherX,setfield(other,'UseBackup',1),struct,3,'UseBackup = 1'}; %#ok<SFLD>
for i = 1:size(c,1)
    B_backup = []; evalc('startFromBackup(spec,3,''mine'',struct,data)'); evalc('outputf(b,struct(''iteration'',3,''fval'',1),''iter'')'); % the first run
    [text,used] = evalc('startFromBackup(c{i,2},3,''mine'',c{i,3},c{i,1})');
    assert(numel(used) == c{i,4} && (isempty(used) || isequal(used,b)),'Second run (%s): %s used.',c{i,5},mat2str(used,17));
    assert(contains(text,'EstimOpt.UseBackup = 1') == (c{i,4} == 0 && ~strcmp(c{i,5},'starting values in b0')) && contains(text,'This run continues from the previous run of the same model') == (i == 1),'Second run (%s): "%s".',c{i,5},text);
end
evalc('startFromBackup(spec,3,''mine'',struct,data)'); evalc('outputf(b,struct(''iteration'',3,''fval'',1),''iter'')');
[~,used] = evalc('startFromBackup(again,3,''mine'',struct(''GMXL_d'',struct(''bhat'',[b;1])),data)'); assert(isequal(used,b),'Second run of GMXL, which adds the fixed gamma to bhat.');
% ... also when the functions were cleared from the memory between the runs, and when the starting values are a matrix with one column for each respondent
evalc('startFromBackup(spec,3,''mine'',struct,data)'); evalc('outputf(b,struct(''iteration'',3,''fval'',1),''iter'')'); clear startFromBackup keepBackup
[~,used] = evalc('startFromBackup(again,3,''mine'',R,data)'); assert(isequal(used,b),'Second run after clear functions.');
local = spec; local.StartMatFull = 0; evalc('startFromBackup(local,3,''GWMNL'',struct,data)'); keepBackup([b b]); local.StartMatFull = 1;
[~,used] = evalc('startFromBackup(local,{[3 2]},''GWMNL'',struct(''GWMNL'',struct(''bhat'',[b b])),data)'); assert(isequal(used,[b b]),'Second run of GWMNL with StartMatFull = 1.');
% ... and it replaces the results file of the first run (the name that writeResultsXlsx has noted) if nothing but settings of the optimizer differs
path = 'C:\out\x(1).xlsx';
way = spec; way.StepTolerance = 1e-9; way.FunctionTolerance = 1e-9; way.OptimalityTolerance = 1e-9; way.eps = 1e-9; way.MaxAbsB = 5; way.Display = 0;
c = {spec,path,'nothing';way,path,'tolerances, Display';setfield(spec,'UseBackup',1),path,'UseBackup = 1';setfield(spec,'UseBackup',0),'','UseBackup = 0';setfield(spec,'xlsOverwrite',0),'','xlsOverwrite = 0 set by the user'}; %#ok<SFLD>
for f = {'NRep',200;'Draws',3;'Seed1',7;'HaltonSkip',9;'HessEstFix',0;'RobustStd',1;'NumGrad',1;'RealMin',1;'NamesA',{'a';'b'};'ProjectName','y';'NSdSim',1e5}', c(end+1,:) = {setfield(spec,f{:}),'',f{1}}; end %#ok<SFLD,AGROW>
for i = 1:size(c,1)
    evalc('startFromBackup(spec,3,''mine'',struct,data)'); evalc('outputf(b,struct(''iteration'',3,''fval'',1),''iter'')'); S = R; B_backup_run.now.file = path;
    [~,used,S.EstimOpt.ContinuedFile] = evalc('startFromBackup(c{i,1},3,''mine'',R,data)');
    assert(strcmp(S.EstimOpt.ContinuedFile,c{i,2}) && isequal(isempty(used),i == 4),'Results file of the first run, %s changed: "%s".',c{i,3},S.EstimOpt.ContinuedFile);
end
evalc('startFromBackup(spec,3,''mine'',struct,data)'); evalc('outputf(b,struct(''iteration'',3,''fval'',1),''iter'')'); B_backup_run.now.file = path; B_backup = b;
[~,used,file] = evalc('startFromBackup(spec,3,''mine'',R,data)'); assert(isequal(used,b) && isempty(file),'Results file of the first run, start given by the user.');

evalc('startFromBackup(spec,3,''mine'',struct,data)'); evalc('outputf(b,struct(''iteration'',3,''fval'',1),''iter'')'); B_backup = -b; % values of the user come before the first run
[~,used] = evalc('startFromBackup(again,3,''mine'',R,data)'); assert(isequal(used,-b),'Second run with values of the user.');
evalc('startFromBackup(spec,3,''mine'',struct,data)'); evalc('outputf(b+1,struct(''iteration'',3,''fval'',1),''iter'')'); % another model was estimated in between
[~,used] = evalc('startFromBackup(again,3,''mine'',R,data)'); assert(isempty(used),'Second run after another model.');
% ... or with as many parameters as this one, as GMXL_d and LC with two classes: its estimates are in Results, too, but they are not those of the previous run of this model
evalc('startFromBackup(spec,3,''mine'',struct,data)'); evalc('outputf(b,struct(''iteration'',3,''fval'',1),''iter'')'); evalc('startFromBackup(spec,3,''LC'',R,data)'); evalc('outputf(b+1,struct(''iteration'',3,''fval'',1),''iter'')');
both = R; both.LC = struct('bhat',b+1); [text,used] = evalc('startFromBackup(spec,3,''mine'',both,data)'); assert(isempty(used) && ~contains(text,'continues'),'Second run after another model with as many parameters: "%s".',text);
% A run that stops before its first iteration leaves nothing behind: repeated, it does not continue from the estimates of the run before it, which had other options
for options = {other,spec} % other: the run that stopped
    evalc('startFromBackup(spec,3,''mine'',struct,data)'); evalc('outputf(b,struct(''iteration'',3,''fval'',1),''iter'')'); B_backup_run.now.file = path; evalc('startFromBackup(other,3,''mine'',R,data)');
    [text,used,file] = evalc('startFromBackup(options{1},3,''mine'',R,data)'); first = isequal(options{1},spec);
    assert(isempty(used) == ~first && contains(text,'continues') == first && strcmp(file,path) == first,'After a run without iterations: %s used, "%s", file "%s".',mat2str(used,17),text,file);
end
% ... and one that stops at its starting values, the estimates of another specification, has no results file that could be replaced
evalc('startFromBackup(spec,3,''mine'',struct,data)'); evalc('outputf(b,struct(''iteration'',3,''fval'',1),''iter'')'); B_backup_run.now.file = path; B_backup = b; evalc('startFromBackup(other,3,''mine'',R,data)'); evalc('outputf(b,struct(''iteration'',0,''fval'',1),''init'')');
[~,used,file] = evalc('startFromBackup(other,3,''mine'',R,data)'); assert(isequal(used,b) && isempty(file),'After a run that stopped at its starting values: %s used, file "%s".',mat2str(used,17),file);

evalc('startFromBackup(spec,3,''mine'',struct,data)'); dceWithoutBackup(@() startFromBackup(other,3,'mine',struct,data)); % an auxiliary run of the same model is not the previous run
evalc('outputf(b,struct(''iteration'',3,''fval'',1),''iter'')'); [~,used] = evalc('startFromBackup(again,3,''mine'',R,data)'); assert(isequal(used,b),'Second run after an auxiliary run of the same model.');

% b0 with more elements than parameters (the fixed gamma of GMXL) comes first as well, and the hint does not propose Results.<model>.b0 = B_backup
evalc('startFromBackup(spec,3,''mine'',struct,data)'); evalc('outputf(b,struct(''iteration'',3,''fval'',1),''iter'')'); same.mine.b0 = [b;0];
[text,used] = evalc('startFromBackup(spec,3,''mine'',same,data,4)'); assert(isempty(used) && isempty(text),'Starting values in b0 with a fixed gamma: %s used, "%s".',mat2str(used,17),text);
[text,used] = evalc('startFromBackup(spec,3,''mine'',struct,data,4)'); assert(isempty(used) && contains(text,'UseBackup = 1') && ~contains(text,'b0'),'Hint for a model with a fixed gamma: "%s".',text);

% the numbers of the table of iterations
rosenbrock = @(x) 100*(x(2)-x(1)^2)^2+(1-x(1))^2; steps = zeros(0,2); record = @(x,~,state) recordPoint(x,state);
o = optimoptions('fminunc','Display','off','Algorithm','quasi-newton','OutputFcn',{@outputf,record});
[text,best] = evalc('fminunc(rosenbrock,[-1;2],o)');
column = regexp(text,'^ *\d+ +\d+ +(\S+)','tokens','lineanchors'); dB = str2double([column{:}])';
assert(numel(dB) == size(steps,1) && numel(dB) > 5 && all(abs(dB(2:end)-max(abs(diff(steps)),[],2)) < 1e-9) && isnan(dB(1)),'The column max|dB| of outputf is not the change of the parameters.');
assert(max(abs(B_backup-best)) < 1e-15,'B_backup is not the last point.');

% dceWithoutBackup: the globals are empty in the function and come back, also after an error
request.Display = 0;
for left = {b,B_backup}
    B_backup = left{1}; before = {B_backup,B_backup_auto};
    n = dceWithoutBackup(@() [numel(startFromBackup(request,3)),numel(startFromBackup(request,2))]);
    assert(~any(n) && isequal(before,{B_backup,B_backup_auto}),'dceWithoutBackup.');
    stopped = false; try, dceWithoutBackup(@() ones(2)*ones(3)); catch, stopped = true; end
    assert(stopped && isequal(before,{B_backup,B_backup_auto}),'dceWithoutBackup after an error.');
end
% an auxiliary model that was interrupted (B_backup_auto = 'aside' has stayed) does not cost the user the values typed in afterwards
B_backup = b; B_backup_auto = 'aside'; [~,used] = evalc('startFromBackup(E,3)'); assert(isequal(used,b),'Values of the user after an interrupted auxiliary model.');
fprintf('START_FROM_BACKUP_TESTS_PASSED\n');

    function stop = recordPoint(x,state), stop = false; if strcmp(state,'iter'), steps(end+1,:) = x'; end, end
end

function putBack(kept)
global B_backup B_backup_auto B_backup_run %#ok<GVMIS>
B_backup = kept{1}; B_backup_auto = kept{2}; B_backup_run = kept{3};
end
