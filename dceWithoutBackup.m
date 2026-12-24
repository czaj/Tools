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

global B_backup
saved = B_backup;
restore = onCleanup(@() restoreBackup(saved)); %#ok<NASGU>
B_backup = [];
[varargout{1:max(nargout,1)}] = fun();
end

function restoreBackup(saved)
global B_backup
B_backup = saved;
end
