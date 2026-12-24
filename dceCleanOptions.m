function EstimOpt = dceCleanOptions(EstimOpt)
% DCECLEANOPTIONS Remove option values that cannot be used, so that the default applies.
%
%   EstimOpt = dceCleanOptions(EstimOpt)
%
% The DataClean functions call it before they read the options. An empty value
% means "not given", and the field is removed. So is a value of Display,
% NumGrad, HessEstFix, ApproxHess, RealMin, ConstVarActive or Draws that is not
% a single number (a text such as 'sobol', a vector), a number that is not a
% type of draws, and a ConstVarActive other than 0 and 1: in these cases with
% the warning DCE:InvalidOptionValue, which gives the value and the default
% that is used instead (dceWarnOptionValue). A number that is not allowed for
% one of the other options is replaced, with the same warning, where the
% DataClean functions set the defaults.

for name = {'Display','RobustStd','NoScalingW','eps','FunctionTolerance','StepTolerance','OptimalityTolerance'}
    if isfield(EstimOpt,name{1}) && isempty(EstimOpt.(name{1}))
        EstimOpt = rmfield(EstimOpt,name{1});
    end
end
numbers = {'Display',1;'NumGrad',0;'HessEstFix',0;'ApproxHess',1;'RealMin',0;'ConstVarActive',0;'Draws',6}; % with their defaults
for i = 1:size(numbers,1)
    name = numbers{i,1};
    if ~isfield(EstimOpt,name)
        continue
    end
    value = EstimOpt.(name);
    valid = (isnumeric(value) || islogical(value)) && isscalar(value);
    if valid && strcmp(name,'Draws')
        valid = ismember(value,1:7); % checked here, so that NRep and HaltonSkip get the defaults of the draws that are used
    elseif valid && strcmp(name,'ConstVarActive')
        valid = ismember(value,[0 1]);
    end
    if ~valid
        dceWarnOptionValue(EstimOpt,name,numbers{i,2}); % nothing for an empty value
        EstimOpt = rmfield(EstimOpt,name);
    end
end
end
