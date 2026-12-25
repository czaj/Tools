function stop = outputf(x,optimvalues,state)
persistent x_last LL_backup IterTime

% outputf prints per-iteration optimizer progress and keeps the current
% parameters in the global B_backup, for the case that the estimation is
% interrupted. EstimOpt.UseBackup = 1 makes the next model start from them
% (startFromBackup).
% The copy in B_backup differs from the parameters in the last digit of one
% element (keepBackup). By this startFromBackup can tell what an estimation left
% there from the same values put there by the user (B_backup =
% Results.MXL_d.bhat). x, and so the estimates, the standard errors and the
% results file, are not changed.
% Date/time is the wall-clock time at which the row was printed.

stop = false;

if nargin < 3
    return
end

switch state
    case 'init'
        disp('')
        fprintf('%6s %6s %15s %15s %19s %15s %19s %10s   %19s\n', ...
            'Iter.','Eval.','max|dB|','Step','f(x)','df prev','Opt. Cond.','Iter sec','Date/time');
        LL_backup = NaN;
        keepBackup(x);
        x_last = x;
        IterTime = tic;

    case 'iter'
        if isempty(IterTime)
            IterTocNote = NaN;
        else
            IterTocNote = toc(IterTime);
        end

        iteration = get_optim_field(optimvalues,'iteration',NaN);
        funccount = get_optim_field(optimvalues,'funccount',NaN);
        stepsize = get_optim_field(optimvalues,'stepsize',NaN);
        fval = get_optim_field(optimvalues,'fval',NaN);
        firstorderopt = get_optim_field(optimvalues,'firstorderopt',NaN);
        nowstr = char(datetime('now','Format','yyyy-MM-dd HH:mm:ss'));

        if iteration == 0 || isempty(x_last) || any(size(x_last) ~= size(x))
            dB = NaN;
            df = NaN;
        else
            dB = max(abs(x(:) - x_last(:)));
            df = LL_backup - fval;
        end

        fprintf('%6d %6d %15.10f %15.10f %19.10f %15.10f %19.10f %10.4f   %19s\n', ...
            iteration,funccount,dB,stepsize,fval,df,firstorderopt,IterTocNote,nowstr);

        keepBackup(x);
        x_last = x;
        LL_backup = fval;
        IterTime = tic;

    case 'done'
        IterTime = [];
end
end

function value = get_optim_field(s,field,defaultValue)
if isstruct(s) && isfield(s,field) && ~isempty(s.(field))
    value = s.(field);
else
    value = defaultValue;
end
end
