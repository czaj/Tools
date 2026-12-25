function [INPUT, Results, EstimOpt, OptimOpt] = DataCleanDCE(INPUT,EstimOpt)
%DATACLEANDCE Checks choice data, sets the defaults of the options and estimates the constants-only model.
%
%   [INPUT,Results,EstimOpt,OptimOpt] = DataCleanDCE(INPUT,EstimOpt) is the
%   first step for every choice model of the DCE package. Call it once and
%   pass its four outputs to the models, for example
%
%       Results.MNL = MNL(INPUT,Results,EstimOpt,OptimOpt);
%
%   THE DATA (fields of INPUT)
%   One row for every alternative of every choice task of every respondent
%   ("long" format), sorted by respondent, then by choice task, then by
%   alternative. Every respondent has EstimOpt.NCT choice tasks and every
%   choice task EstimOpt.NAlt alternatives, so that every field has
%   NAlt*NCT*NP rows (Crds and Crds2 excepted): rows 1 to NAlt are the first
%   choice task of the first respondent, the next NAlt rows are his or her
%   second choice task, and the second respondent begins after NAlt*NCT
%   rows. The respondent and the choice task of a row are taken from its
%   position, from nothing else.
%
%     Y           1 in the row of the chosen alternative, 0 in the rows of
%                 the other alternatives of the choice task (required)
%     Xa          attributes of the alternatives, one column for each
%                 parameter (required). Nothing is added: a constant of an
%                 alternative is a column of Xa.
%     Xm          covariates of the means of the parameters (interactions)
%     Xs          covariates of scale
%     Xt          covariates of the variance of scale (GMXL)
%     Xc          covariates of class membership (latent class models)
%     Xstr        variables of the structural equations (hybrid models)
%     Xmea        indicators of the measurement equations (hybrid models)
%     Xmea_exp    additional covariates of the measurement equations
%     W           weights (finite, not negative)
%     Crds, Crds2 coordinates of the respondents (GWMNL): the only fields
%                 with one row for each respondent
%     MissingInd  1 in the rows that are not used, 0 in the other rows
%     ID, CT, ALT identifiers of the respondent, the choice task and the
%                 alternative of each row. Optional and used for one purpose
%                 only: if they are given, the order of the rows is checked
%                 against them.
%
%   Xc, Xstr, Xmea, Xmea_exp, Xt and W describe the respondent: they are read
%   from the first row of each respondent that is used (the first choice task
%   with an answer).
%
%   Example, NAlt = 3, NCT = 2, NP = 2, one attribute (cost):
%
%       respondent  task  alternative   Y    Xa
%           1         1        1        0    10
%           1         1        2        1     5
%           1         1        3        0     0
%           1         2        1        1     5
%           1         2        2        0    10
%           1         2        3        0     0
%           2         1        1        0    10
%           2         1        2        0     5
%           2         1        3        1     0
%           2         2        1       NaN    5      the second respondent did
%           2         2        2       NaN   10      not answer his or her
%           2         2        3       NaN    0      second choice task
%
%   MISSING DATA
%   A choice task without an answer keeps its NAlt rows, with NaN in Y or 1
%   in MissingInd in all of them. An alternative that was not available in
%   a choice task has NaN in Y or 1 in MissingInd in its row; within a
%   choice task such alternatives are moved to the last rows. Respondents
%   without any answered choice task are removed and EstimOpt.NP is reduced.
%   If MissingInd is not used, a choice task with Y = 0 in all rows is
%   treated as a task without an answer, with a warning.
%
%   CHECKS
%   dceCheckData stops with an error (identifiers DCE:Data:...) when
%   EstimOpt.NAlt*NCT*NP is not the number of rows of a field, when a field
%   is a table or a cell array, when Y has values other than 0, 1 and NaN,
%   when a choice task has more than one chosen alternative, when a weight
%   is NaN or negative, or when ID, CT or ALT do not agree with the order of
%   the rows. It warns about data that are allowed but usually a mistake
%   ("help dceCheckData" lists them). checkDCESeparation
%   (Results.SeparationDiagnostics) prints a WARNING when parameters are not
%   identified, for example with a constant for every alternative, or when
%   the choices are separated.
%   dceCheckOptions warns about fields of EstimOpt and INPUT that no
%   function reads and that are similar to a known name
%   (DCE:UnknownOption, usually a misspelt option), and lists other
%   unknown fields. A value that is not allowed for Draws, HessEstFix,
%   NumGrad, ApproxHess, RealMin, ConstVarActive or Display is replaced by
%   the default with the warning DCE:InvalidOptionValue; an empty value
%   counts as not given.
%
%   OPTIONS (fields of EstimOpt), to be set before the call
%     NAlt, NCT, NP   alternatives in a choice task, choice tasks of a
%                     respondent, respondents (required)
%     Draws           6    1 pseudo-random, 2 Latin hypercube, 3 Halton,
%                          4 scrambled Halton, 5 Sobol, 6 scrambled Sobol,
%                          7 modified Latin hypercube
%     NRep            1024 for Sobol draws, 1000 otherwise: draws for each
%                          respondent
%     HaltonSkip, HaltonLeap  0 for Sobol draws (1 otherwise), 0
%     Seed1, Seed2    179424673, 7521436817
%     NumGrad         0    analytical gradient (1: numerical)
%     HessEstFix      5    how the Hessian for the standard errors is
%                          obtained: 5 central differences at the solution,
%                          of the analytical gradient or, where a model has
%                          none, of the log-likelihood; 3 numerical (slower,
%                          with extrapolation), 4 analytical, 0 from the
%                          optimizer, 1 BHHH, 2 BHHH with numerical scores
%                          of high precision
%     RobustStd       0    no robust (sandwich) standard errors
%     RealMin         0    1: probabilities are not allowed to fall below
%                          realmin; 2 and 3: further safeguards in the
%                          hybrid models
%     NSdSim          10000  draws for simulated standard deviations
%     Display         1    0: print no results
%     ConstVarActive  0    1: there are constraints on the parameters
%                          (fmincon is used)
%     CheckSeparation 1    0: do not run checkDCESeparation
%     NoScalingW      0    1: use the weights as given (otherwise they are
%                          scaled to the mean 1)
%     eps, FunctionTolerance, StepTolerance, OptimalityTolerance
%                          tolerances of the optimizer (MATLAB's defaults
%                          when not given)
%     OutputDir, ProjectName, SaveTxtOutput  where the results are written,
%                          see setupDceOutputDefaults
%
%   WHAT IS RETURNED
%     INPUT     the data as numbers of class double; Y and Xa are NaN in
%               rows that are not used, MissingInd is complete, TIMES is the
%               number of answered choice tasks of each respondent, W has
%               one weight for each respondent
%     Results   Results.MNL0, the multinomial logit model with constants
%               only (its log-likelihood is the "LL at constant(s) only" of
%               all models), and Results.SeparationDiagnostics
%     EstimOpt  the options with their defaults, NVarA (columns of Xa), NObs
%               (answered choice tasks) and the description of the missing
%               data that the models use (MissingAlt, MissingCT, NCTMiss,
%               NAltMiss)
%     OptimOpt  options of fminunc (quasi-newton, analytical gradient, at
%               most 10000 iterations), or of fmincon with ConstVarActive = 1
%
%   Needs MNL of the DCE package on the path.
%
%   See also dceCheckData, dceCheckOptions, checkDCESeparation,
%   dceSimulationDefaults, setupDceOutputDefaults, DataCleanDCE2,
%   DataCleanDCE_MDCEV.

EstimOptGiven = EstimOpt;
EstimOpt = setupDceOutputDefaults(EstimOpt); % first, so that the messages of the checks are in the log
dceCheckOptions(INPUT,EstimOptGiven); % warns about fields that nothing reads (misspelt options)
EstimOpt = dceCleanOptions(EstimOpt); % an empty value or one of the wrong type counts as not given
INPUT = dceCheckData(INPUT,EstimOpt,'DataCleanDCE'); % stops when the data cannot have the format described above

% global TolB
% save tmp_DataCleanDCE
% return

inputnames = fieldnames(INPUT);
for i=1:length(inputnames)
    INPUT.(inputnames{(i)}) = double(INPUT.(inputnames{(i)}));
end

EstimOpt.Rows = size(INPUT.Xa,1)/EstimOpt.NAlt;
if EstimOpt.Rows ~= EstimOpt.NP * EstimOpt.NCT
    error ('DCE:Data:RowCount','Dataset needs to include the same number of choice tasks and alternatives per person. Choice tasks or alternatives that are missing can be marked in INPUT.MissingInd or with NaN in INPUT.Y.')
end

if isfield(INPUT,'MissingInd') == 0 || isempty(INPUT.MissingInd)
    INPUT.MissingInd = zeros(size(INPUT.Y));
end

EstimOpt.MissingAlt = [];
EstimOpt.MissingCT = [];

% Sometimes there are no properly filled MissingInd vector
% Must be checked
if sum(INPUT.MissingInd) == 0
% if (sum(INPUT.TIMES) ~= nansum(INPUT.Y)) || any(isnan(INPUT.Y))
    % Check if there are NaNs instead of ones in the answers data
    % If yes, then the corresponding CT must be ommited
    INPUT.TIMES = EstimOpt.NCT * ones(EstimOpt.NP,1);
    if sum(INPUT.TIMES) ~= nansum(INPUT.Y)
        % choice tasks without a chosen alternative are treated as tasks without an answer; dceCheckData has warned about those with Y = 0 in all rows
        Y_tmp = reshape(INPUT.Y,[EstimOpt.NAlt,size(INPUT.Y,1)./EstimOpt.NAlt]);
%         INPUT.MissingInd = sum(Y_tmp,1) ~= 1;
        INPUT.MissingInd = nansum(Y_tmp,1) ~= 1;
        % Ommit whole CT
        INPUT.MissingInd = repmat(INPUT.MissingInd,[EstimOpt.NAlt,1]);
        INPUT.MissingInd = INPUT.MissingInd(:);
        Y_tmp = reshape(INPUT.Y,EstimOpt.NAlt,EstimOpt.NCT,EstimOpt.NP);
        INPUT.TIMES = reshape(sum(nansum(Y_tmp,1),2),[EstimOpt.NP,1]);
    end
    EstimOpt.NCTMiss = EstimOpt.NCT * ones(EstimOpt.NP,1);
    EstimOpt.NAltMiss = EstimOpt.NAlt * ones(EstimOpt.NP,1);
end

MissingInd_tmp = reshape(INPUT.MissingInd,EstimOpt.NAlt,EstimOpt.NCT,EstimOpt.NP);
MissingCT = sum(MissingInd_tmp,1) == EstimOpt.NAlt; % missing NCT
MissingP = sum(MissingCT,2) == EstimOpt.NCT; % respondents with all NCT missing

if sum(MissingP) > 0 % respondents with 0 NCTs - remove from INPUT
    MissingPrep = reshape(MissingP(ones(EstimOpt.NAlt,1,1),ones(1,EstimOpt.NCT,1),:),EstimOpt.NAlt*EstimOpt.NCT*EstimOpt.NP,1);
    %     INPUT_fields = fields(INPUT);
    INPUT_fields = fieldnames(INPUT);
    for i = 1:size(INPUT_fields,1)
        tmp = INPUT.(INPUT_fields{i});
        if isempty(tmp)
            continue
        elseif isequal(INPUT_fields{i},'TIMES') || size(tmp,1) == EstimOpt.NP % one row for each respondent: TIMES, Crds and Crds2 (GWMNL)
            if isscalar(tmp)
                continue
            else
                tmp(reshape(MissingP,[size(MissingP,3),1]),:) = [];
            end
        elseif size(tmp,1) == numel(MissingPrep) % a field with another number of rows is left as it is
            tmp(MissingPrep,:) = [];
        end
        INPUT.(INPUT_fields{i}) = tmp;
    end
    if isfield(EstimOpt,'MissingIndMea') && size(EstimOpt.MissingIndMea,1) == numel(MissingPrep) % belongs to INPUT.Xmea: the same rows are removed
        EstimOpt.MissingIndMea(MissingPrep,:) = [];
    elseif isfield(EstimOpt,'MissingIndMea') && size(EstimOpt.MissingIndMea,1) == EstimOpt.NP % given with one row for each respondent
        EstimOpt.MissingIndMea(MissingP(:),:) = [];
    end
    %cprintf(rgb('DarkOrange'), 'WARNING: Dataset includes %d respondents with 0 completed choice tasks. Adjusting NP from %d to %d .\n', sum(MissingP), EstimOpt.NP, EstimOpt.NP-sum(MissingP))
    cprintf(rgb('DarkOrange'), ['WARNING: Dataset includes ', num2str(sum(MissingP)), ' respondents with 0 completed choice tasks. Adjusting NP from ', num2str(EstimOpt.NP), ' to ',num2str(EstimOpt.NP-sum(MissingP)) ,'.\n'])
    EstimOpt.NP = EstimOpt.NP - sum(MissingP);
    EstimOpt.Rows = size(INPUT.Xa,1)/EstimOpt.NAlt;
    if EstimOpt.Rows ~= EstimOpt.NP * EstimOpt.NCT
        error ('DCE:Data:RowCount','Dataset needs to include the same number of choice tasks and alternatives per person. Choice tasks or alternatives that are missing can be marked in INPUT.MissingInd or with NaN in INPUT.Y.')
    end
    MissingInd_tmp = reshape(INPUT.MissingInd,EstimOpt.NAlt,EstimOpt.NCT,EstimOpt.NP);
    MissingCT = sum(MissingInd_tmp,1) == EstimOpt.NAlt;
end

Y_tmp = reshape(INPUT.Y,EstimOpt.NAlt,EstimOpt.NCT,EstimOpt.NP);
Y_tmp(MissingCT(ones(EstimOpt.NAlt,1,1),:,:)) = NaN;
Xa_tmp = reshape(INPUT.Xa,EstimOpt.NAlt,EstimOpt.NCT,EstimOpt.NP,size(INPUT.Xa,2));
Xa_tmp(MissingCT(ones(EstimOpt.NAlt,1,1,1),:,:,ones(1,1,1,size(Xa_tmp,4)))) = NaN;
if any(MissingCT(:)) > 0 % respondents with missing NCT - replace Xa and Y with NaN
    %cprintf ('text', 'The dataset contains %d choice tasks with missing responses (out of the total of %d choice tasks).\n', sum(sum(MissingCT)),numel(MissingCT))
    cprintf ('text', ['The dataset contains ',num2str(sum(sum(MissingCT))),' choice tasks with missing responses (out of the total of ',num2str(numel(MissingCT)) ,' choice tasks).\n'])
    INPUT.Y = Y_tmp(:);
    INPUT.Xa = reshape(Xa_tmp,[size(INPUT.Xa)]);
end
if sum(sum((nansum(Y_tmp,1) ~= 1) ~= MissingCT)) > 0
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
    %cprintf ('text', 'The dataset contains %d choice tasks with missing alternatives (out of the total of %d complete choice tasks).\n', sum(sum(MissingAltCT(1,:,:))),numel(MissingCT(1,:,:))-sum(sum(MissingCT)))
    cprintf ('text', ['The dataset contains ',num2str(sum(sum(MissingAltCT(1,:,:)))) ,' choice tasks with missing alternatives (out of the total of ', num2str(numel(MissingCT(1,:,:))-sum(sum(MissingCT))) ,' complete choice tasks).\n'])
    INPUT.Y = Y_tmp(:);
    INPUT.Xa = reshape(Xa_tmp,[size(INPUT.Xa)]);
    INPUT.MissingInd(MissingAlt(:)) = 1; % the models and the constants-only MNL below read INPUT.MissingInd, also for an alternative marked by NaN in Y only
end

alt_id = repmat((1:EstimOpt.NAlt)',[EstimOpt.NCT*EstimOpt.NP,1]); % the alternative in each row, for the constants-only model below
alt_sort = false;
for i = 1:EstimOpt.NAlt-1
    if squeeze(sum(sum(MissingAlt(EstimOpt.NAlt-i,:,:) == 1 & MissingAlt(EstimOpt.NAlt-i+1,:,:) == 0,2),3)) > 0        
        %         error('Missing alternatives must come last in the choice task')
        alt_sort = true;
    end
end

if alt_sort
    cprintf(rgb('DarkOrange'), ['WARNING: Missing alternatives must come last in the choice task - sorting each choice task \n'])
    % sort alternatives:
%     idx_missing_alt = INPUT.MissingInd;
    idx_missing_alt = reshape(MissingAlt, size(INPUT.MissingInd));
    fields = fieldnames(INPUT);    
    for i = 1:numel(fields) 
        if isequal(fields{i},'TIMES') || size(INPUT.(fields{i}),1) ~= EstimOpt.NAlt*EstimOpt.NCT*EstimOpt.NP % we do not sort TIMES and other fields that have no row for each alternative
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
    tmp = permute(reshape([alt_id,idx_missing_alt],[EstimOpt.NAlt,EstimOpt.NCT*EstimOpt.NP,2]),[1,3,2]);
    for j = 1:size(tmp,3)
        tmp(:,:,j) =  sortrows(tmp(:,:,j),2);
    end
    alt_id = reshape(permute(tmp(:,1,:),[1,3,2]),[EstimOpt.NAlt*EstimOpt.NCT*EstimOpt.NP,1]); % in the order of the sorted data
    
    % recreate indexes:
%     MissingAlt = reshape(INPUT.MissingInd,EstimOpt.NAlt,EstimOpt.NCT,EstimOpt.NP);
    MissingAlt = reshape(INPUT.MissingInd,EstimOpt.NAlt,EstimOpt.NCT,EstimOpt.NP) == 1; % as sorted above
    MissingCT = sum(MissingInd_tmp,1) == EstimOpt.NAlt;
    MissingAltCT = (sum(MissingAlt,1) > 0) & (sum(MissingAlt,1) < EstimOpt.NAlt);
    MissingAltCT = MissingAltCT(ones(EstimOpt.NAlt,1,1),:,:);
    MissingAlt = MissingAlt & MissingAltCT;
    Y_tmp = reshape(INPUT.Y,EstimOpt.NAlt,EstimOpt.NCT,EstimOpt.NP);
    Y_tmp(MissingCT(ones(EstimOpt.NAlt,1,1),:,:)) = NaN;
end

if sum(sum((nansum(Y_tmp,1) ~= 1) ~= MissingCT))
    error ('DCE:Data:MissingInd','Index for rows to skip (INPUT.MissingInd) not consistent with available observations (Y) - there are choice tasks with erroneously coded response variable.')
end

EstimOpt.MissingAlt = MissingAlt;
%     EstimOpt.MissingCT = squeeze(MissingCT);
EstimOpt.MissingCT = reshape(MissingCT,[EstimOpt.NCT,EstimOpt.NP]);
INPUT.TIMES = reshape(sum(nansum(Y_tmp,1),2),[EstimOpt.NP,1]);
EstimOpt.NCTMiss = EstimOpt.NCT - sum(EstimOpt.MissingCT,1)';
%     EstimOpt.NAltMiss = EstimOpt.NAlt - squeeze(sum(EstimOpt.MissingAlt(:,1,:),1));
EstimOpt.NAltMissIndExp = sum(MissingAlt == 0,1);
EstimOpt.NAltMissInd = reshape(EstimOpt.NAltMissIndExp,[EstimOpt.NCT,EstimOpt.NP]);
EstimOpt.NAltMissIndExp = reshape(EstimOpt.NAltMissIndExp(ones(EstimOpt.NAlt,1),:,:), EstimOpt.NAlt*EstimOpt.NCT, EstimOpt.NP);
EstimOpt.NAltMiss = EstimOpt.NAlt - squeeze(sum(sum(EstimOpt.MissingAlt,1),2)./(reshape(EstimOpt.NCTMiss,[1,1,EstimOpt.NP])));
% end

% INPUT.Xa(isnan(INPUT.MissingInd),:) = NaN; % exp(X*B) do not influence U_sum

EstimOpt.NObs = sum(INPUT.TIMES);

% Automatically detect missing measurement variables after all sample filters
% and respondent removals have been applied.  Users do not need to define
% EstimOpt.MissingIndMea in scripts; if they do, compatible indicators are
% combined with the NaN/Inf-based indicator.
if isfield(INPUT,'Xmea') && ~isempty(INPUT.Xmea)
    AutoMissingIndMea = ~isfinite(INPUT.Xmea);
    if isfield(EstimOpt,'MissingIndMea') && ~isempty(EstimOpt.MissingIndMea)
        UserMissingIndMea = EstimOpt.MissingIndMea ~= 0;
        if isequal(size(UserMissingIndMea),size(INPUT.Xmea))
            EstimOpt.MissingIndMea = UserMissingIndMea | AutoMissingIndMea;
        elseif size(INPUT.Xmea,1) == EstimOpt.NAlt*EstimOpt.NCT*EstimOpt.NP && isequal(size(UserMissingIndMea),[EstimOpt.NP,size(INPUT.Xmea,2)])
            RowPerP_tmp = EstimOpt.NAlt*EstimOpt.NCT;
            RespInd_tmp = ceil((1:size(INPUT.Xmea,1))'/RowPerP_tmp);
            EstimOpt.MissingIndMea = UserMissingIndMea(RespInd_tmp,:) | AutoMissingIndMea;
            clear RowPerP_tmp RespInd_tmp;
        else
            cprintf(rgb('DarkOrange'),'WARNING: EstimOpt.MissingIndMea has incompatible size after filtering - ignoring it and detecting missing Xmea from INPUT.Xmea.\n')
            EstimOpt.MissingIndMea = AutoMissingIndMea;
        end
        clear UserMissingIndMea;
    else
        EstimOpt.MissingIndMea = AutoMissingIndMea;
    end
    INPUT.Xmea(EstimOpt.MissingIndMea == 1) = NaN;
    clear AutoMissingIndMea;
end

if isfield(INPUT,'W') && ~isempty(INPUT.W)
    if any(size(INPUT.W(:)) ~= size(INPUT.Y(:)))
        error('DCE:Data:RowCount','Incorrect size of the weights vector')
    else
        INPUT.W = INPUT.W(:);
%         INPUT.W = INPUT.W(INPUT.Y(:)==1);
%         INPUT.W = INPUT.W(1:EstimOpt.NCT:end);
        [~,FirstRow] = max(reshape(INPUT.MissingInd,[EstimOpt.NAlt*EstimOpt.NCT,EstimOpt.NP]) == 0,[],1); % one weight for each respondent: from the first row that is used, as the models read the variables of the respondent
        INPUT.W = INPUT.W(FirstRow' + (0:EstimOpt.NP-1)'*EstimOpt.NAlt*EstimOpt.NCT);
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

EstimOpt.NVarA = size(INPUT.Xa,2); % Number of attributes

EstimOpt = dceSimulationDefaults(EstimOpt);

% Default seeds; user-provided seeds are kept.
if isfield(EstimOpt,'Seed1') == 0 || isempty(EstimOpt.Seed1)
    EstimOpt.Seed1 = 179424673;
end
if isfield(EstimOpt,'Seed2') == 0 || isempty(EstimOpt.Seed2)
    EstimOpt.Seed2 = 7521436817;
end

if isfield(EstimOpt,'ConstVarActive') == 0 || isempty(EstimOpt.ConstVarActive)
    EstimOpt.ConstVarActive = 0;
end
if isfield(EstimOpt,'Display') == 0
    EstimOpt.Display = 1;
end
if isfield(EstimOpt,'CheckSeparation') == 0 || isempty(EstimOpt.CheckSeparation)
    EstimOpt.CheckSeparation = 1;
end
if isfield(EstimOpt,'CheckLinearSeparation') == 0 || isempty(EstimOpt.CheckLinearSeparation)
    EstimOpt.CheckLinearSeparation = 1;
end
if isfield(EstimOpt,'SeparationTol') == 0 || isempty(EstimOpt.SeparationTol)
    EstimOpt.SeparationTol = 1e-8;
end
if isfield(EstimOpt,'SeparationMaxLevels') == 0 || isempty(EstimOpt.SeparationMaxLevels)
    EstimOpt.SeparationMaxLevels = 20;
end

if isfield(EstimOpt,'NumGrad') == 0 || ~isscalar(EstimOpt.NumGrad) || (EstimOpt.NumGrad ~= 0 && EstimOpt.NumGrad ~= 1)
    dceWarnOptionValue(EstimOpt,'NumGrad',0); % only when a value was given
    EstimOpt.NumGrad = 0; % 1 for numerical gradient, 0 for analytical
end

if isfield(EstimOpt,'HessEstFix') == 0 || ~isscalar(EstimOpt.HessEstFix) || ~ismember(EstimOpt.HessEstFix,0:5)
    dceWarnOptionValue(EstimOpt,'HessEstFix',5); % only when a value was given
    EstimOpt.HessEstFix = 5; % 5 = central differences at the solution of the analytical gradient, or of the log-likelihood where a model has none; 0 = Hessian of the optimizer, 1 = BHHH, 2 = high-precision BHHH, 3 = numerical Hessian, 4 = analytical Hessian (MNL, MXL)
end

if isfield(EstimOpt,'ApproxHess') == 0 || ~isscalar(EstimOpt.ApproxHess) || (EstimOpt.ApproxHess ~= 0 && EstimOpt.ApproxHess ~= 1)
    dceWarnOptionValue(EstimOpt,'ApproxHess',1); % only when a value was given
    EstimOpt.ApproxHess = 1;
end

if isfield(EstimOpt,'RealMin') == 0 || ~isscalar(EstimOpt.RealMin) || ~ismember(EstimOpt.RealMin,0:3)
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

Results.SeparationDiagnostics = [];
if EstimOpt.CheckSeparation ~= 0
    Results.SeparationDiagnostics = checkDCESeparation(INPUT,EstimOpt);
end


%% Estimate constants-only MNL model:

INPUT_0.Y = INPUT.Y;
INPUT_0.Xa = eye(EstimOpt.NAlt);
INPUT_0.Xa = INPUT_0.Xa(:,1:end-1);
INPUT_0.Xa = INPUT_0.Xa(alt_id,:); % one constant per alternative, also where the alternatives of a task were sorted
INPUT_0.Xs = double.empty(size(INPUT_0.Y,1),0);
INPUT_0.MissingInd = INPUT.MissingInd;
INPUT_0.W = INPUT.W; %ones(EstimOpt.NP,1);
EstimOpt_0 = EstimOpt;
EstimOpt_0.NLTVariables = [];
EstimOpt_0.ConstVarActive = 0;
EstimOpt_0.BActive = [];
EstimOpt_0.ExpB = [];
EstimOpt_0.NVarA = EstimOpt.NAlt - 1;
EstimOpt_0.NVarS = 0;
EstimOpt_0.OPTIM = 1;
EstimOpt_0.Display = 0;
EstimOpt_0.WTP_space = 0;
OptimOpt_0 = optimoptions('fminunc');
OptimOpt_0.Algorithm = 'quasi-newton';
OptimOpt_0.GradObj = 'off';
OptimOpt_0.Hessian = 'off';
OptimOpt_0.Display = 'off';
OptimOpt_0.FunValCheck= 'off';
OptimOpt_0.Diagnostics = 'off';
Results.MNL0 = dceWithoutBackup(@() MNL(INPUT_0,[],EstimOpt_0,OptimOpt_0)); % not started from an earlier model
% Results.MNL0.LL = 1;

% if exist('output','dir') == 0
% 	mkdir('output')
% end
% EstimOpt.fnameout = ('output\results');

% if isfield(EstimOpt,'Evaluate')==0
%     EstimOpt.Evaluate = 0;
% end
%
% if isfield(EstimOpt,'SCEXP')==0
%     EstimOpt.SCEXP = 1;
% end
