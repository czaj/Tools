function varargout = dceWithoutBackup(fun)
% DCEWITHOUTBACKUP Call a function while the global variable B_backup is empty.
%
%   Results.MNL0 = dceWithoutBackup(@() MNL(INPUT_0,[],EstimOpt_0,OptimOpt_0))
%
% The estimators take the global B_backup, in which outputf keeps the last
% parameters of an estimation, as starting values whenever it has as many
% elements as they have parameters. That is meant for continuing an
% interrupted estimation. The DataClean functions estimate their
% constants-only model with this function, so that it does not start from the
% estimates of another model that was estimated earlier in the session: its
% log-likelihood would then depend on what was done before. B_backup has its
% earlier value again afterwards, also after an error.
%
% The warnings about the Hessian are off during the call. Of the constants-only
% model only the log-likelihood is used, and the warnings would carry the name
% of the model that the user is going to estimate ("MNL: ...").

global B_backup
saved = B_backup;
state = warning;
restore = onCleanup(@() restoreBackup(saved,state)); %#ok<NASGU>
B_backup = [];
for id = {'hessianInverse:InvalidInference','hessianInverse:IllConditioned','hessianInverse:NonFinite','hessianDiagnostics:InformationMatrixEquality'}
    warning('off',id{1});
end
[varargout{1:max(nargout,1)}] = fun();
end

function restoreBackup(saved,state)
global B_backup
B_backup = saved;
warning(state);
end
