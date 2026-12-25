function marked = keepBackup(b)
% KEEPBACKUP Keep the current parameters of an estimation in the global B_backup.
%
%   keepBackup(b)
%   marked = keepBackup(b)   % changes nothing, returns the copy that would be kept
%
% outputf calls it at every iteration of the optimizer; the algorithms that do
% not use outputf (EM for LC, the local models of GWMNL) call it themselves.
% When an estimation is interrupted, by ctrl-c or by an error, its last
% parameters are in B_backup.
%
% The global B_backup_auto gets the same values: from it startFromBackup knows
% that what is in B_backup was left by an estimation and not put there by the
% user. In B_backup, and only there, the last digit of the largest element is
% changed (by 1e-16 of its value), so that the estimates themselves count as the
% user's:
%
%   Results.MXL_d = MXL(INPUT,Results,EstimOpt,OptimOpt);
%   B_backup = Results.MXL_d.bhat;    % starting values for the next model

global B_backup B_backup_auto %#ok<GVMIS>
marked = b;
if ~isempty(b)
    [~,k] = max(abs(b(:)));
    marked(k) = b(k) + eps(b(k));
end
if nargout == 0
    B_backup = marked;
    B_backup_auto = b;
    clear marked
end
end
