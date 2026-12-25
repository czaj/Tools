function varargout = dceWithoutBackup(fun)
% DCEWITHOUTBACKUP Call a function while the global variable B_backup is empty.
%
%   Results.MNL0 = dceWithoutBackup(@() MNL(INPUT_0,[],EstimOpt_0,OptimOpt_0))
%
% The estimators take the values that the user put into the global B_backup as
% starting values whenever there are as many of them as the model has
% parameters, and with EstimOpt.UseBackup = 1 also those that an estimation
% left there (startFromBackup). Both are meant for the model that the user is
% going to estimate. The DataClean functions estimate their constants-only
% model with this function, so that it does not start from them, and so do the
% models that need an auxiliary model for their starting values. B_backup, and
% B_backup_auto and B_backup_run that go with it, have their earlier values again
% afterwards, also after an error.
%
% The warnings about the Hessian are off during the call. Of the constants-only
% model only the log-likelihood is used, and the warnings would carry the name
% of the model that the user is going to estimate ("MNL: ...").

global B_backup B_backup_auto B_backup_run
saved = {B_backup,B_backup_auto,B_backup_run};
state = warning;
restore = onCleanup(@() restoreBackup(saved,state)); %#ok<NASGU>
B_backup = [];
B_backup_auto = 'aside'; % startFromBackup returns [], and does not take this run for the previous run of the model
B_backup_run = [];
for id = {'hessianInverse:InvalidInference','hessianInverse:IllConditioned','hessianInverse:NonFinite','hessianDiagnostics:InformationMatrixEquality'}
    warning('off',id{1});
end
[varargout{1:max(nargout,1)}] = fun();
end

function restoreBackup(saved,state)
global B_backup B_backup_auto B_backup_run
B_backup = saved{1};
B_backup_auto = saved{2};
B_backup_run = saved{3};
warning(state);
end
