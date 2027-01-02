function [b,continuedFile] = startFromBackup(EstimOpt,sizes,model,Results_old,INPUT,sizeOfb0)
% STARTFROMBACKUP Starting values from the global variable B_backup, or [].
%
%   b = startFromBackup(EstimOpt,sizes)
%   [b,EstimOpt.ContinuedFile] = startFromBackup(EstimOpt,sizes,model,Results_old,INPUT)
%
% Every model calls it once, with at least five arguments, before it looks for
% other starting values.
%
% Inputs:
%    EstimOpt    - options of the model. UseBackup, Display and xlsOverwrite are
%                  read when present; all options are compared with those of
%                  the previous run
%    sizes       - number of parameters of the model, a vector if several
%                  numbers are right, or {[r c]} for a matrix of r rows and c
%                  columns
%    model       - field of Results in which the model looks for starting
%                  values, e.g. 'MXL_d'
%    Results_old - the results that the user gave to the model
%    INPUT       - the data
%    sizeOfb0    - (optional) number of elements that Results_old.<model>.b0 has
%                  to have, if that is not one of sizes (GMXL: the fixed gamma is
%                  in b0, but not among the parameters)
%
% Outputs:
%    b - the values of B_backup as a column (a matrix as it is), or [] when
%        there are none that fit, when they are left aside, or when the user
%        gave starting values in Results_old.<model>.b0, which come first
%    continuedFile - the results file that the previous run has written, if this
%        run continues it (see below) and nothing but settings of the optimizer
%        differs, otherwise ''. writeResultsXlsx replaces this file; every
%        other existing file is kept. Also '' when the user has set
%        EstimOpt.xlsOverwrite = 0: then this file is kept, too
%
% Values that the user put into B_backup are always used, for example
% B_backup = [0.16;0.49;0.61], B_backup = Results.MXL_d.bhat or a changed copy
% of what was in it.
%
% Values that an estimation left there (outputf keeps the parameters of every
% iteration in it, see keepBackup) are used
%  - when the same model is estimated again with the same data and the same
%    specification, no other model has been estimated since, and Results has the
%    results of the first run. The second run then continues from the first one,
%    and a line says so. For example with another algorithm:
%       OptimOpt.Algorithm = 'trust-region'; OptimOpt.Hessian = 'user-supplied';
%       Results.MXL_d = MXL(INPUT,Results,EstimOpt,OptimOpt);
%       OptimOpt.Algorithm = 'quasi-newton'; OptimOpt.Hessian = 'off';
%       Results.MXL_d = MXL(INPUT,Results,EstimOpt,OptimOpt);
%    Options of the optimizer, the draws, the standard errors and the output
%    may differ;
%  - on request, with EstimOpt.UseBackup = 1: always when they fit. This is the
%    way to go on after an interrupted estimation.
% Otherwise they are left aside, and one line says so and how to use them: the
% starting values of a model do not depend on what else was estimated before
% it. With EstimOpt.UseBackup = 0 they are never used. A script that catches an
% error and calls the model again to go on from the last iteration ("try again
% with the last B_backup") has to set EstimOpt.UseBackup = 1.
%
% How the two kinds are told apart: keepBackup stores the parameters twice, in
% B_backup and in B_backup_auto, and changes the last digit of one element in
% B_backup (by 1e-16 of its value). As long as B_backup is this copy, nobody has
% put anything into it. Without the changed digit B_backup = Results.MXL_d.bhat,
% written right after that model, would look the same as what the model has left
% there, and would be ignored. Only the copy in B_backup is changed: the
% estimates (bhat), their standard errors and the results file are not, and a
% model that starts from what an estimation left gets the unchanged values from
% B_backup_auto. What cannot be recognized as the user's: the values of B_backup
% itself, put back (x = B_backup; ... B_backup = x) or typed in again with 17 or
% more digits, with no estimation in between.
%
% Which run has left them is in a third global, B_backup_run: startFromBackup
% notes there the model, the data and the options of the run that starts (now),
% keepBackup that this run has left its parameters, writeResultsXlsx the name of
% its results file. A run that stops before its first iteration leaves nothing:
% what is in B_backup then still belongs to the run before it (source).
%
% Auxiliary models (constants only, starting values) run in dceWithoutBackup. It
% sets B_backup = [] and B_backup_auto = 'aside': as long as B_backup_auto is a
% text, startFromBackup returns [] and notes nothing.

global B_backup B_backup_auto B_backup_run %#ok<GVMIS>
b = []; continuedFile = '';
if ischar(B_backup_auto)
    if isempty(B_backup), return, end % called by dceWithoutBackup
    B_backup_auto = []; % left so by an auxiliary model that was interrupted; the user has put values into B_backup since then
end
if nargin < 3 || isempty(model), model = '<model>'; end
if nargin < 6, sizeOfb0 = sizes; end
again = false; previousFile = '';
if nargin >= 5
    options = fingerprint(EstimOpt);
    this = struct('model',{{model,fingerprint(INPUT),withoutOptions(options,'technical')}},'way',withoutOptions(options,'optimizer'),'left',false,'file','');
    source = [];
    if ~isempty(B_backup_run)
        source = B_backup_run.source;
        if B_backup_run.now.left, source = B_backup_run.now; end
    end
    B_backup_run = struct('now',this,'source',source);
    if ~isempty(source) && isequaln(source.model,this.model) && inResults(Results_old,B_backup_auto)
        again = true;
        keepAll = isfield(EstimOpt,'xlsOverwrite') && isequal(EstimOpt.xlsOverwrite,0); % set by the user: the default is not filled in
        if isequaln(source.way,this.way) && ~keepAll, previousFile = source.file; end
    end
    if isfield(Results_old,model) && isfield(Results_old.(model),'b0') && any(numel(Results_old.(model).b0) == prodSize(sizeOfb0))
        return
    end
end
if iscell(sizes)
    fits = isequal(size(B_backup),sizes{1});
else
    fits = isvector(B_backup) && any(numel(B_backup) == sizes(:));
end
if isempty(B_backup) || ~fits
    return
end
show = ~isfield(EstimOpt,'Display') || ~isequal(EstimOpt.Display,0);
request = []; if isfield(EstimOpt,'UseBackup'), request = EstimOpt.UseBackup; end
b = B_backup;
text = 'Using the starting values from Backup';
if isequaln(B_backup,keepBackup(B_backup_auto)) % left by an estimation
    b = B_backup_auto;
    if again && ~isequal(request,0)
        text = 'This run continues from the previous run of the same model: its estimates are the starting values (Backup)';
        continuedFile = previousFile;
    elseif ~isequal(request,1)
        b = [];
        text = 'The parameters that an earlier estimation left in B_backup would fit this model, but are not used as starting values. To use them: EstimOpt.UseBackup = 1';
        if any(numel(B_backup) == prodSize(sizeOfb0)), text = [text,' or Results.',model,'.b0 = B_backup']; end
    end
end
if ~iscell(sizes)
    b = b(:);
end
if isempty(b), b = []; end
if show
    disp(text)
end
end

function n = prodSize(sizes)
if iscell(sizes), n = prod(sizes{1}); else, n = sizes(:); end
end

function found = inResults(R,b)
% Are these the estimates of one of the results that the user passes on?
found = false;
if ~isstruct(R) || ~isscalar(R) || isempty(b), return, end
for f = fieldnames(R)'
    r = R.(f{1});
    if isstruct(r) && isscalar(r) && isfield(r,'bhat') && isnumeric(r.bhat) && any(numel(r.bhat) == numel(b)+[0 1]) && ... % GMXL adds a fixed gamma at the end
            all(abs(reshape(r.bhat(1:numel(b)),[],1)-b(:)) <= 1e-9*max(1,abs(b(:)))) % bhat may have been calculated in other units
        found = true; return
    end
end
end

function E = withoutOptions(E,kind)
% 'optimizer': without the options that change nothing but the start, the way to the maximum and what is printed on it.
% 'technical': also without those of the draws, the standard errors and the output. What is left is the model.
names = fieldnames(E);
out = ismember(names,{'UseBackup','ContinuedFile','Display','eps','MaxAbsB','StopOnExtremeB','ProgressOutputFcn', ...
    'HybridOptimize','HybridStartHessian','SpikeStart','StartMatFull'}) | ~cellfun(@isempty,regexp(names,'^EM|Tolerance$','once'));
if strcmp(kind,'technical')
    out = out | ismember(names,{'NumGrad','ApproxHess','HessEstFix','RobustStd','RealMin','ConstVarActive','GPU','Draws','NRep','SobolLayout','AlignDraws','CorrelationCheck','IndicatorReliability', ...
        'Seed1','Seed2','Drawskeep','NSdSim','EffectiveMoments','ImportanceSampling','Scores','ClassScores','R2type','NoOutput','NoSigRows', ...
        'ProjectName','DataFile','SourceScript','ScriptFile','ScriptPath','SaveTxtOutput','LogFile','DiaryFile','xlsOverwrite','XlsxEngine'}) | ...
        ~cellfun(@isempty,regexp(names,'^(Hybrid|Halton|IS|LMLSearch|Check|Separation|Names|Output|Plot)','once'));
end
E = rmfield(E,names(out));
end

function s = fingerprint(S)
% Small values as they are; of large arrays the size and some sums of the elements. The weights w have no pattern: with the number of
% the row as the weight, two samples of 100 choice tasks with the same attributes and other choices had the same sums in 4 cases of 100.
s = struct;
if ~isstruct(S), return, end
for f = fieldnames(S)'
    x = S(1).(f{1});
    if (isnumeric(x) || islogical(x)) && numel(x) > 1000
        d = size(x);
        if ~ismatrix(x) || d(1) < d(2), x = x(:); end
        w = round(1e6*sin((1:size(x,1))')); % whole numbers: the sums of whole numbers have no rounding errors
        sums = zeros(5,size(x,2));
        for k = 1:size(x,2)
            v = double(full(x(:,k)));
            missing = double(~isfinite(v));
            v(missing == 1) = 0;
            sums(:,k) = [sum(v);sum(v.^2);w'*v;sum(missing);w'*missing];
        end
        x = {d,sums};
    elseif ~isnumeric(x) && ~islogical(x) && numel(x) > 1000
        x = size(x);
    end
    s.(f{1}) = x;
end
end
