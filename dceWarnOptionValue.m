function dceWarnOptionValue(EstimOpt,name,used)
% DCEWARNOPTIONVALUE Warn that an invalid value of an option is replaced.
%
%   dceWarnOptionValue(EstimOpt,name,used)
%
% The DataClean functions replace a value of EstimOpt.(name) that is not one
% of the allowed ones by the default. They call this function just before
% they do so; it says which option, which value was given and which value is
% used instead:
%
%   Warning: EstimOpt.Draws = 9 is not a valid value - using 6.
%
% Nothing is printed when the field is missing or empty (that means "not
% given", and the default is simply set) or when EstimOpt.Display is 0. The warning has the identifier
% DCE:InvalidOptionValue and can be switched off with
% warning('off','DCE:InvalidOptionValue'). The function changes nothing and
% never raises an error.

try
    if ~isstruct(EstimOpt) || ~isfield(EstimOpt,name) || isempty(EstimOpt.(name))
        return
    end
    if isfield(EstimOpt,'Display') && isequal(EstimOpt.Display,0)
        return
    end
    backtrace = warning('off','backtrace'); % the message is complete without the call stack
    restore = onCleanup(@() warning(backtrace)); %#ok<NASGU>
    warning('DCE:InvalidOptionValue','EstimOpt.%s = %s is not a valid value - using %s.', ...
        name,valueText(EstimOpt.(name)),valueText(used));
catch
    % a message must never stop an estimation
end
end

function txt = valueText(value)
if ischar(value) && (isrow(value) || isempty(value))
    txt = ['''',value,''''];
elseif isstring(value) && isscalar(value)
    txt = ['"',char(value),'"'];
elseif (isnumeric(value) || islogical(value)) && numel(value) <= 10
    txt = mat2str(double(value),6);
else
    txt = sprintf('a %s %s',strjoin(arrayfun(@num2str,size(value),'UniformOutput',false),'x'),class(value));
end
end
