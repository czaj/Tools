function [INPUT, Results, EstimOpt, OptimOpt] = DataCleanDCE_MDCEV(INPUT,EstimOpt)
%DATACLEANDCE_MDCEV Checks data on quantities, sets the defaults of the options and estimates the constants-only MDCEV model.
%
%   [INPUT,Results,EstimOpt,OptimOpt] = DataCleanDCE_MDCEV(INPUT,EstimOpt)
%   is the first step for MDCEV and MMDCEV of the DCE package (multiple
%   discrete-continuous choices). Call it once and pass its outputs to the
%   models.
%
%   THE DATA (fields of INPUT)
%   One row for every alternative (good) of every choice task of every
%   respondent, sorted by respondent, then by choice task, then by
%   alternative: NAlt*NCT*NP rows in every field. The respondent and the
%   choice task of a row are taken from its position.
%
%     Y           quantity of the alternative that was chosen in the choice
%                 task, 0 if none (required, not negative). Every choice
%                 task needs at least one positive quantity.
%     Xa          attributes of the alternatives (required)
%     priceMat    price of the alternative (required)
%     I           budget (income), a value in every row (required); the
%                 expenditure on an alternative, Y.*priceMat, must not
%                 exceed it
%     Xu          covariates of the utility profile (alpha and gamma)
%     Xm, W, MissingInd  as for DataCleanDCE (but see below)
%     ID, CT, ALT identifiers of the respondent, the choice task and the
%                 alternative of each row. Optional: if they are given, the
%                 order of the rows is checked against them (dceCheckData).
%
%   The options (fields of EstimOpt: NAlt, NCT and NP are required) and
%   their defaults are those of DataCleanDCE; in addition EstimOpt.Profile
%   and EstimOpt.SpecProfile choose the utility profile of MDCEV (Profile:
%   1 alpha profile, the default; 2 gamma profile), and HessEstFix = 4 is
%   not available.
%
%   MDCEV and MMDCEV support neither choice tasks without an answer nor
%   alternatives that were not available. Respondents without any positive
%   quantity are removed and EstimOpt.NP is reduced; a respondent who has
%   some choice tasks without one stops the function with the error
%   DCE:Data:TasksWithoutChoice, which says how to leave them out.
%
%   Returned: INPUT as numbers of class double, Results.MDCEV0 (the model
%   with constants only), EstimOpt with the defaults, OptimOpt (options of
%   the optimizer). Needs MDCEV of the DCE package on the path.
%
%   See also DataCleanDCE, DataCleanVCE, dceCheckData, dceCheckOptions.

EstimOptGiven = EstimOpt;
EstimOpt = setupDceOutputDefaults(EstimOpt); % first, so that the messages of the checks are in the log
dceCheckOptions(INPUT,EstimOptGiven); % warns about fields that nothing reads (misspelt options)
EstimOpt = dceCleanOptions(EstimOpt); % an empty value or one of the wrong type counts as not given
INPUT = dceCheckData(INPUT,EstimOpt,'DataCleanDCE_MDCEV',false); % stops when the data cannot have the format described above

if nansum(INPUT.Y<0)
    cprintf(rgb('DarkOrange'),'WARNING: There are negatives values in INPUT.Y. At the moment DataCleanDCE_MDCEV is not customized for such event. Try to check and adjust data manually.\n')
end

inputnames = fieldnames(INPUT);
for i=1:length(inputnames)
    INPUT.(inputnames{(i)}) = double(INPUT.(inputnames{(i)}));
end

EstimOpt.Rows = size(INPUT.Xa,1)/EstimOpt.NAlt;
if EstimOpt.Rows ~= EstimOpt.NP * EstimOpt.NCT
    error ('DCE:Data:RowCount','Dataset needs to include the same number of choice tasks and alternatives per person.')
end

for i=1:length(inputnames)
    if ~isempty(INPUT.(inputnames{(i)})) && size(INPUT.(inputnames{(i)}),1) ~= EstimOpt.NP*EstimOpt.NAlt*EstimOpt.NCT % an empty field counts as not given
        fprintf('\nWarning: INPUT.%s has incorrect length\n', inputnames{(i)})
        error('DCE:Data:RowCount','Warning: Please check if each vector in INPUT has the same length (NAlt*NCT*NP)')
    end
end

if isfield(INPUT,'MissingInd') == 0 || isempty(INPUT.MissingInd)
    INPUT.MissingInd = zeros(size(INPUT.Y));
end

EstimOpt.MissingAlt = [];
EstimOpt.MissingCT = [];

if sum(INPUT.MissingInd) == 0
    INPUT.TIMES = EstimOpt.NCT * ones(EstimOpt.NP,1);
    Y_tmp = reshape(INPUT.Y,[EstimOpt.NAlt,size(INPUT.Y,1)./EstimOpt.NAlt]);
    if sum(INPUT.TIMES) ~= sum(nansum(Y_tmp)>0)
        % only respondents without any quantity are left here (dceCheckData stops for a single choice task without one); they are removed below
        INPUT.MissingInd = (nansum(Y_tmp,1) <= 0);
        % Ommit whole CT
        INPUT.MissingInd = repmat(INPUT.MissingInd,[EstimOpt.NAlt,1]);
        INPUT.MissingInd = INPUT.MissingInd(:);
        Y_tmp = reshape(INPUT.Y,EstimOpt.NAlt,EstimOpt.NCT,EstimOpt.NP);
        INPUT.TIMES = reshape(sum(nansum(Y_tmp,1)>0,2),[EstimOpt.NP,1]);
    end
    %WZ: EstimOpt.NCTMiss = EstimOpt.NCT * ones(EstimOpt.NP,1);
    %WZ: EstimOpt.NAltMiss = EstimOpt.NAlt * ones(EstimOpt.NP,1);
end

MissingInd_tmp = reshape(INPUT.MissingInd,EstimOpt.NAlt,EstimOpt.NCT,EstimOpt.NP);
MissingCT = sum(MissingInd_tmp,1) == EstimOpt.NAlt; % missing NCT
MissingP = sum(MissingCT,2) == EstimOpt.NCT; % respondents with all NCT missing

if sum(MissingP) > 0 % respondents with 0 NCTs - remove from INPUT
    MissingPrep = reshape(MissingP(ones(EstimOpt.NAlt,1,1),ones(1,EstimOpt.NCT,1),:),EstimOpt.NAlt*EstimOpt.NCT*EstimOpt.NP,1);
    INPUT_fields = fieldnames(INPUT);
    for i = 1:size(INPUT_fields,1)
        tmp = INPUT.(INPUT_fields{i});
        if isempty(tmp)
            continue
        elseif isequal(INPUT_fields{i},'TIMES') % || isequal(INPUT_fields{i},'W')
            if isscalar(tmp)
                continue
            else
                tmp(reshape(MissingP,[size(MissingP,3),1]),:) = [];
            end
        else
            tmp(MissingPrep,:) = [];
        end
        INPUT.(INPUT_fields{i}) = tmp;
    end
    cprintf(rgb('DarkOrange'), ['WARNING: Dataset includes ', num2str(sum(MissingP)), ' respondents with 0 completed choice tasks. Adjusting NP from ', num2str(EstimOpt.NP), ' to ',num2str(EstimOpt.NP-sum(MissingP)) ,'.\n'])
    EstimOpt.NP = EstimOpt.NP - sum(MissingP);
    EstimOpt.Rows = size(INPUT.Xa,1)/EstimOpt.NAlt;
    if EstimOpt.Rows ~= EstimOpt.NP * EstimOpt.NCT
        error ('DCE:Data:RowCount','Dataset needs to include the same number of choice tasks and alternatives per person.')
    end
    MissingInd_tmp = reshape(INPUT.MissingInd,EstimOpt.NAlt,EstimOpt.NCT,EstimOpt.NP);
    MissingCT = sum(MissingInd_tmp,1) == EstimOpt.NAlt;
end

Y_tmp = reshape(INPUT.Y,EstimOpt.NAlt,EstimOpt.NCT,EstimOpt.NP);
Y_tmp(MissingCT(ones(EstimOpt.NAlt,1,1),:,:)) = NaN;
Xa_tmp = reshape(INPUT.Xa,EstimOpt.NAlt,EstimOpt.NCT,EstimOpt.NP,size(INPUT.Xa,2));
Xa_tmp(MissingCT(ones(EstimOpt.NAlt,1,1,1),:,:,ones(1,1,1,size(Xa_tmp,4)))) = NaN;
if any(MissingCT(:)) > 0 % respondents with missing NCT - replace Xa and Y with NaN
    cprintf ('text', ['The dataset contains ',num2str(sum(sum(MissingCT))),' choice tasks with missing responses (out of the total of ',num2str(numel(MissingCT)) ,' choice tasks).\n'])
    INPUT.Y = Y_tmp(:);
    INPUT.Xa = reshape(Xa_tmp,[size(INPUT.Xa)]);
end
if sum(sum((nansum(Y_tmp,1) < 0) ~= MissingCT)) > 0
    error ('DCE:Data:MissingInd','Index for rows to skip (INPUT.MissingInd) not consistent with available observations (Y) - there are choice tasks with erroneously coded response variable.')
end
% Check if there are missing alternatives (NaNs in the CT which don't
% replace ones)
MissingAlt = MissingInd_tmp;
MissingAlt(isnan(Y_tmp)) = 1; % missing alternatives need to have NaN as a response variable
MissingAltCT = (sum(MissingAlt,1) > 0) & (sum(MissingAlt,1) < EstimOpt.NAlt);
MissingAltCT = MissingAltCT(ones(EstimOpt.NAlt,1,1),:,:);
MissingAlt = MissingAlt & MissingAltCT;

if sum(sum(sum(MissingAlt))) > 0 % respondents with missing ALT - replace Xa and Y with NaN
    Y_tmp(MissingAlt) = NaN;
    Xa_tmp(MissingAlt(:,:,:,ones(1,1,1,size(Xa_tmp,4)))) = NaN;
    cprintf ('text', ['The dataset contains ',num2str(sum(sum(MissingAltCT(1,:,:)))) ,' choice tasks with missing alternatives (out of the total of ', num2str(numel(MissingCT(1,:,:))-sum(sum(MissingCT))) ,' complete choice tasks).\n'])
    INPUT.Y = Y_tmp(:);
    INPUT.Xa = reshape(Xa_tmp,[size(INPUT.Xa)]);
end

alt_sort = false;
for i = 1:EstimOpt.NAlt-1
    if squeeze(sum(sum(MissingAlt(EstimOpt.NAlt-i,:,:) == 1 & MissingAlt(EstimOpt.NAlt-i+1,:,:) == 0,2),3)) > 0        
        alt_sort = true;
    end
end

if alt_sort
    cprintf(rgb('DarkOrange'), ['WARNING: Missing alternatives must come last in the choice task - sorting each choice task \n'])
    % sort alternatives:
    idx_missing_alt = reshape(MissingAlt, size(INPUT.MissingInd));
    fields = fieldnames(INPUT);    
    for i = 1:numel(fields) 
        if isequal(fields{i},'TIMES') % we do not sort  TIMES     
            continue
        else
            tmp = [INPUT.(fields{i}),idx_missing_alt];
            size_tmp = size(tmp);
            tmp = reshape(tmp,[EstimOpt.NAlt,EstimOpt.NCT*EstimOpt.NP,size_tmp(2)]);
            tmp = permute(tmp,[1,3,2]);
            for j = 1:size(tmp,3)
                tmp(:,:,j) =  sortrows(tmp(:,:,j),size_tmp(2));
            end
            tmp = permute(tmp,[1,3,2]);
            INPUT.(fields{i}) = reshape(tmp(:,:,1:end-1),[size_tmp(1),size_tmp(2)-1]);
        end
    end
    
    % recreate indexes:
    MissingAlt = reshape(MissingAlt,EstimOpt.NAlt,EstimOpt.NCT,EstimOpt.NP);
    MissingCT = sum(MissingInd_tmp,1) == EstimOpt.NAlt;
    MissingAltCT = (sum(MissingAlt,1) > 0) & (sum(MissingAlt,1) < EstimOpt.NAlt);
    MissingAltCT = MissingAltCT(ones(EstimOpt.NAlt,1,1),:,:);
    MissingAlt = MissingAlt & MissingAltCT;
    Y_tmp = reshape(INPUT.Y,EstimOpt.NAlt,EstimOpt.NCT,EstimOpt.NP);
    Y_tmp(MissingCT(ones(EstimOpt.NAlt,1,1),:,:)) = NaN;
end

if sum(sum((nansum(Y_tmp,1) <0) ~= MissingCT))
    error ('DCE:Data:MissingInd','Index for rows to skip (INPUT.MissingInd) not consistent with available observations (Y) - there are choice tasks with erroneously coded response variable.')
end

EstimOpt.MissingAlt = MissingAlt;
EstimOpt.MissingCT = reshape(MissingCT,[EstimOpt.NCT,EstimOpt.NP]);
INPUT.TIMES = reshape(sum(nansum(Y_tmp,1)>0,2),[EstimOpt.NP,1]);
EstimOpt.NCTMiss = EstimOpt.NCT - sum(EstimOpt.MissingCT,1)';
EstimOpt.NAltMissIndExp = sum(MissingAlt == 0,1);
EstimOpt.NAltMissInd = reshape(EstimOpt.NAltMissIndExp,[EstimOpt.NCT,EstimOpt.NP]);
EstimOpt.NAltMissIndExp = reshape(EstimOpt.NAltMissIndExp(ones(EstimOpt.NAlt,1),:,:), EstimOpt.NAlt*EstimOpt.NCT, EstimOpt.NP);
EstimOpt.NAltMiss = EstimOpt.NAlt - squeeze(sum(sum(EstimOpt.MissingAlt,1),2)./(reshape(EstimOpt.NCTMiss,[1,1,EstimOpt.NP])));

EstimOpt.NObs = sum(INPUT.TIMES);

if isfield(INPUT,'W') && ~isempty(INPUT.W)
    if any(size(INPUT.W(:)) ~= size(INPUT.Y(:)))
        error('DCE:Data:RowCount','Incorrect size of the weights vector')
    else
        INPUT.W = INPUT.W(:);
        INPUT.W = INPUT.W(1:EstimOpt.NCT.*EstimOpt.NAlt:end);
        if (sum(INPUT.W) ~= EstimOpt.NP) && (~isfield(EstimOpt,'NoScalingW') || EstimOpt.NoScalingW == 0)
            cprintf(rgb('DarkOrange'), ['WARNING: Scaling weights for unit mean. \n'])
            INPUT.W = INPUT.W.*size(INPUT.W,1)./sum(INPUT.W);
        end
    end
else
    INPUT.W = ones(EstimOpt.NP,1);
end

if isfield(EstimOpt,'RobustStd') == 0
    EstimOpt.RobustStd = 0; % do not use robust standard errors
end

expenses = INPUT.Y .* INPUT.priceMat;
income = INPUT.I;
if sum(expenses > income.*(1+1e-12)) % the tolerance allows for rounding: a quantity computed as budget/price can give price*quantity one bit above the budget
    error ('DCE:Data:Budget','In some cases expenses (INPUT.Y.*INPUT.priceMat) are bigger than income (INPUT.I). Adjust or reject those observations.')
end

EstimOpt.NVarA = size(INPUT.Xa,2); % Number of attributes

EstimOpt = dceSimulationDefaults(EstimOpt);

if ~isfield(EstimOpt,'Seed1') || isempty(EstimOpt.Seed1),EstimOpt.Seed1 = 179424673;end
if ~isfield(EstimOpt,'Seed2') || isempty(EstimOpt.Seed2),EstimOpt.Seed2 = 7521436817;end

if isfield(EstimOpt,'ConstVarActive') == 0 || isempty(EstimOpt.ConstVarActive)
    EstimOpt.ConstVarActive = 0;
end
if isfield(EstimOpt,'Display') == 0
    EstimOpt.Display = 1;
end

if isfield(EstimOpt,'NumGrad') == 0 || ~isscalar(EstimOpt.NumGrad) || (EstimOpt.NumGrad ~= 0 && EstimOpt.NumGrad ~= 1)
    dceWarnOptionValue(EstimOpt,'NumGrad',0); % only when a value was given
    EstimOpt.NumGrad = 0; % 1 for numerical gradient, 0 for analytical
end

if ~isfield(EstimOpt,'HessEstFix') || ~isscalar(EstimOpt.HessEstFix) || ~ismember(EstimOpt.HessEstFix,[0 1 2 3 5])
    dceWarnOptionValue(EstimOpt,'HessEstFix',5); % only when a value was given
    EstimOpt.HessEstFix = 5; % 5 = central differences at the solution of the analytical gradient, or of the log-likelihood where a model has none; 0 = Hessian of the optimizer, 1 = BHHH, 2 = high-precision BHHH, 3 = numerical Hessian
end

if isfield(EstimOpt,'ApproxHess') == 0 || ~isscalar(EstimOpt.ApproxHess) || (EstimOpt.ApproxHess ~= 0 && EstimOpt.ApproxHess ~= 1)
    dceWarnOptionValue(EstimOpt,'ApproxHess',1); % only when a value was given
    EstimOpt.ApproxHess = 1;
end

if isfield(EstimOpt,'RealMin') == 0 || ~isscalar(EstimOpt.RealMin) || (EstimOpt.RealMin ~= 0 && EstimOpt.RealMin ~= 1)
    dceWarnOptionValue(EstimOpt,'RealMin',0); % only when a value was given
    EstimOpt.RealMin = 0;
end

if ~ismember(EstimOpt.Draws,1:7)
    dceWarnOptionValue(EstimOpt,'Draws',6); % only when a value was given
    EstimOpt.Draws = 6; % 1 - pseudo-random, 2 - Latin Hypercube, 3 - Halton, 4 - Halton RR scrambled, 5 - Sobol, 6 - Sobol MAO scrambled, 7 - modified Latin hypercube (MLHS)
end
if isfield(EstimOpt,'NSdSim') == 0 || isempty(EstimOpt.NSdSim)
    EstimOpt.NSdSim = 1e4; % number of draws for simulating standard deviations
end

if isfield(EstimOpt,'Profile') == 0 || isempty(EstimOpt.Profile)
    EstimOpt.Profile = 1; % 1 - alpha-profile (default), 2 - gamma-profile; EstimOpt.SpecProfile takes precedence
end
%  EstimOpt.SpecProfile = [1 1 1; 1 1 1]; % First row for Alphas, second for gamma  

%% OptimOpt

if isfield(EstimOpt, 'ConstVarActive') == 0 || EstimOpt.ConstVarActive == 0 % no contstaints on parameters
    OptimOpt = optimoptions('fminunc');
    OptimOpt.Algorithm = 'quasi-newton'; %'trust-region';
elseif EstimOpt.ConstVarActive == 1 % there are some constraints on parameters
    OptimOpt = optimoptions('fmincon');
    OptimOpt.Algorithm = 'interior-point'; %'sqp'; 'active-set'; 'trust-region-reflective';
end

OptimOpt.GradObj = 'on'; %'off';
% OptimOpt.FinDiffType = 'central'; % ('forward')
% OptimOpt.Hessian = 'user-supplied'; % ('off'), only used by trust-region

if isfield(EstimOpt,'FunctionTolerance')
    OptimOpt.FunctionTolerance = EstimOpt.FunctionTolerance; % df / gradient precision level
elseif isfield(EstimOpt,'eps')
    OptimOpt.FunctionTolerance = EstimOpt.eps;
end
if isfield(EstimOpt,'StepTolerance')
    OptimOpt.StepTolerance = EstimOpt.StepTolerance; % step precision level
elseif isfield(EstimOpt,'eps')
    OptimOpt.StepTolerance = EstimOpt.eps;
end
if isfield(EstimOpt,'OptimalityTolerance')
    OptimOpt.OptimalityTolerance = EstimOpt.OptimalityTolerance; % dB precision level
elseif isfield(EstimOpt,'eps')
    OptimOpt.OptimalityTolerance = EstimOpt.eps;
end

OptimOpt.MaxIter = 1e4;
OptimOpt.FunValCheck = 'on';
OptimOpt.Diagnostics = 'off';
OptimOpt.MaxFunEvals = 1e5*size(INPUT.Xa,2); %Maximum number of function evaluations allowed (1000)
OptimOpt.OutputFcn = @outputf;


%% Estimate constants-only MDCEV model:

INPUT_0.Y = INPUT.Y;
INPUT_0.Xa = eye(EstimOpt.NAlt);
INPUT_0.Xa = INPUT_0.Xa(:,1:end-1);
INPUT_0.Xa = INPUT_0.Xa((1:size(INPUT_0.Xa,1))' * ones(1,EstimOpt.NP*EstimOpt.NCT), (1:size(INPUT_0.Xa,2))');
INPUT_0.Xs = double.empty(size(INPUT_0.Y,1),0);
INPUT_0.MissingInd = INPUT.MissingInd;
INPUT_0.W = INPUT.W; %ones(EstimOpt.NP,1);
INPUT_0.I = INPUT.I;
INPUT_0.priceMat = INPUT.priceMat;
EstimOpt_0 = EstimOpt;
EstimOpt_0.NLTVariables = [];
EstimOpt_0.ConstVarActive = 0;
if isfield(EstimOpt_0,'BActive') % constraints of the full model do not apply to the constants-only model (MDCEV does not accept an empty BActive)
    EstimOpt_0 = rmfield(EstimOpt_0,'BActive');
end
EstimOpt_0.NVarA = EstimOpt.NAlt - 1;
EstimOpt_0.NVarS = 0;
EstimOpt_0.OPTIM = 1;
EstimOpt_0.Display = 0;
EstimOpt_0.WTP_space = 0;
EstimOpt_0.ApproxHess = 1;
OptimOpt_0 = optimoptions('fminunc');
OptimOpt_0.Algorithm = 'trust-region';
OptimOpt_0.GradObj = 'on';
OptimOpt_0.Hessian = 'off';
OptimOpt_0.Display = 'off';
OptimOpt_0.FunValCheck= 'off';
OptimOpt_0.Diagnostics = 'off';
Results.MDCEV0 = dceWithoutBackup(@() MDCEV(INPUT_0,EstimOpt_0,OptimOpt_0)); % not started from an earlier model
