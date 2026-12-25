function INPUT = dceCheckData(INPUT,EstimOpt,caller,choices)
%DCECHECKDATA Checks that the data have the format the DataClean functions assume.
%
%   INPUT = dceCheckData(INPUT,EstimOpt,caller) is called by DataCleanDCE and
%   DataCleanDCE2 before they do anything with the data ("help DataCleanDCE"
%   describes the format). The models take the respondent and the choice
%   task of a row from its position, so data in another order, or with a
%   wrong EstimOpt.NAlt or EstimOpt.NCT, used to be estimated without a
%   message. The function stops with an error that names the problem, the
%   numbers involved and the expected format when
%
%     DCE:Data:Dimensions        EstimOpt.NAlt, NCT or NP is missing or not a
%                                positive whole number
%     DCE:Data:MissingField      INPUT.Y or INPUT.Xa is missing
%     DCE:Data:NotNumeric        a field of INPUT is a table, a cell array or
%                                something else that is not made of numbers
%     DCE:Data:RowCount          INPUT.Y, Xa, Xm, Xs, Xt, Xc, Xstr, Xmea, Xmea_exp,
%                                W or MissingInd do not have NAlt*NCT*NP rows, or
%                                INPUT.ID, CT or ALT have a missing value in a row
%                                that is used
%     DCE:Data:Weights           INPUT.W has NaN, Inf or a negative weight in the
%                                first row of a respondent that is used
%     DCE:Data:MissingInd        INPUT.MissingInd has values other than 0 and 1
%     DCE:Data:YCoding           INPUT.Y has values other than 0, 1 and NaN in
%                                rows that are not marked in INPUT.MissingInd
%     DCE:Data:MultipleChoices   a choice task has more than one chosen alternative
%     DCE:Data:TasksWithoutChoice  INPUT.MissingInd is used, and a choice task
%                                without a chosen alternative is not marked in it
%     DCE:Data:NoObservations    no choice task has a chosen alternative
%     DCE:Data:RespondentOrder   INPUT.ID is given and is not one value for each
%                                block of NAlt*NCT rows, different between blocks
%                                (in rows that are not used a value may be missing;
%                                with NCT = 1 the blocks may have the same value)
%     DCE:Data:TaskOrder         INPUT.CT is given and is not one value for each
%                                block of NAlt rows, different within a respondent
%     DCE:Data:AlternativeOrder  INPUT.ALT is given and a value is repeated
%                                within a choice task
%
%   and it warns, without changing what is done, when
%
%     DCE:Data:TasksWithoutChoice  INPUT.MissingInd is not used and choice tasks
%                                have INPUT.Y = 0 in all rows: they are treated as
%                                tasks without an answer (as before)
%     DCE:Data:RowCount          INPUT.ID, CT or ALT do not have NAlt*NCT*NP
%                                elements (ID may have NP, one for each respondent):
%                                the order of the rows is not checked against them
%     DCE:Data:RespondentOrder   NCT = 1 and INPUT.ID has the same value in several
%                                choice tasks: they are treated as choice tasks of
%                                different respondents
%     DCE:Data:AlternativeOrder  INPUT.ALT has the same values in every choice
%                                task, but not in the same order: the estimates do
%                                not depend on it, the log-likelihood at constants
%                                and McFadden's pseudo-R2 do
%     DCE:Data:VariesWithinRespondent  INPUT.Xc, Xstr, Xmea, Xmea_exp, Xt or W,
%                                which are read from the first row of each
%                                respondent that is used, have another value in a
%                                later row that is used
%     DCE:Data:XaNotFinite       INPUT.Xa has NaN or Inf in a row that is used
%
%   INPUT.ID, INPUT.CT and INPUT.ALT are optional identifiers of the respondent,
%   the choice task and the alternative of each row (numbers, strings or
%   categories). They are used for these checks only. Identifiers that are not
%   numeric are returned as numbers (1 for the first value met, 2 for the
%   second, ...), because the DataClean functions convert every field of INPUT
%   to double. INPUT.Y, W, MissingInd, ID, CT, ALT, priceMat and I are returned
%   as columns when they are given as rows. Nothing else in INPUT is changed.
%
%   dceCheckData(INPUT,EstimOpt,caller,false) is the form for DataCleanDCE_MDCEV
%   and DataCleanVCE, whose INPUT.Y holds quantities. INPUT.priceMat and INPUT.I
%   are required as well. DCE:Data:YCoding means a negative quantity and
%   DCE:Data:TasksWithoutChoice a choice task without a positive quantity, which
%   MDCEV and MMDCEV do not support (a respondent with only such tasks is removed
%   by the DataClean function). Another order of the alternatives is an error,
%   because these models have parameters for each position, and so is an identifier
%   without NAlt*NCT*NP elements, because these functions accept no such field.
%   The other warnings are not issued.
%
%   A warning is switched off with warning('off',identifier).
%
%   See also DataCleanDCE, dceCheckOptions.

if nargin < 3 || isempty(caller)
    caller = 'DataCleanDCE';
end
if nargin < 4 || isempty(choices)
    choices = true;
end
order = 'The data need one row for every alternative of every choice task of every respondent, sorted by respondent, then by choice task, then by alternative; a choice task without an answer keeps its rows (NaN in INPUT.Y or 1 in INPUT.MissingInd).';

%% EstimOpt.NAlt, NCT, NP
dims = {'NAlt','alternatives in a choice task';'NCT','choice tasks of a respondent';'NP','respondents'};
for i = 1:3
    name = dims{i,1};
    if ~isfield(EstimOpt,name) || isempty(EstimOpt.(name))
        error('DCE:Data:Dimensions','EstimOpt.%s (the number of %s) is not set. %s needs EstimOpt.NAlt, EstimOpt.NCT and EstimOpt.NP.',name,dims{i,2},caller)
    end
    v = EstimOpt.(name);
    if ~(isnumeric(v) || islogical(v)) || ~isscalar(v) || ~(v >= 1) || v ~= round(v)
        if (isnumeric(v) || islogical(v)) && isscalar(v)
            given = sprintf('%.10g',double(v));
        else
            given = sprintf('a %s of size %s',class(v),mat2str(size(v)));
        end
        error('DCE:Data:Dimensions','EstimOpt.%s (the number of %s) must be a positive whole number; it is %s. %s',name,dims{i,2},given,order)
    end
end
NAlt = double(EstimOpt.NAlt); NCT = double(EstimOpt.NCT); NP = double(EstimOpt.NP);
N = NAlt*NCT*NP;

%% the fields of INPUT: present, made of numbers, one row for every alternative
needed = {'Y','Xa'};
byRow = {'Xm','Xs','Xt','Xc','Xstr','Xmea','Xmea_exp','W'};
if ~choices
    needed = {'Y','Xa','priceMat','I'};
    byRow = [{'priceMat','I'},byRow];
end
for i = 1:numel(needed)
    if ~isfield(INPUT,needed{i}) || (i > 2 && isempty(INPUT.(needed{i})))
        error('DCE:Data:MissingField','INPUT.%s is missing. %s needs INPUT.%s. %s',needed{i},caller,strjoin(needed,', INPUT.'),order)
    end
end
fields = setdiff(fieldnames(INPUT),{'ID','CT','ALT'},'stable');
for i = 1:numel(fields)
    v = INPUT.(fields{i});
    if ~isnumeric(v) && ~islogical(v)
        try
            double(v);
        catch
            error('DCE:Data:NotNumeric','INPUT.%s is a %s, which cannot be converted to numbers. Every field of INPUT must be a numeric array with one row for every row of the data (for a table T, for example, INPUT.Y = T.choice and INPUT.Xa = T{:,{''cost'',''quality''}}).',fields{i},class(v))
        end
    end
end
for name = {'Y','W','MissingInd','ID','CT','ALT','priceMat','I'} % a row vector is turned into a column
    if ~isfield(INPUT,name{1}) || numel(INPUT.(name{1})) ~= N
        continue
    elseif isrow(INPUT.(name{1})) || (ismember(name{1},{'ID','CT','ALT'}) && ~ischar(INPUT.(name{1}))) % another order than that of the rows is found by the check of the identifiers
        INPUT.(name{1}) = reshape(INPUT.(name{1}),[],1);
    elseif ~iscolumn(INPUT.(name{1})) && ~ischar(INPUT.(name{1})) % for example one column for each choice task: the order of its elements is not known
        error('DCE:Data:RowCount','INPUT.%s is an array of size %s; it has to be one column with a value for every row of the data (%d). %s',name{1},mat2str(size(INPUT.(name{1}))),N,order)
    end
end
if size(INPUT.Xa,1) ~= N || numel(INPUT.Y) ~= N
    error('DCE:Data:RowCount','INPUT.Xa has %d rows and INPUT.Y has %d elements, but EstimOpt.NAlt*EstimOpt.NCT*EstimOpt.NP = %d*%d*%d = %d. %s',size(INPUT.Xa,1),numel(INPUT.Y),NAlt,NCT,NP,N,order)
end
for i = 1:numel(byRow)
    name = byRow{i};
    if ~isfield(INPUT,name) || isempty(INPUT.(name)) || size(INPUT.(name),1) == N || (strcmp(name,'W') && numel(INPUT.W) == N)
        continue
    end
    again = '';
    if strcmp(name,'W') && numel(INPUT.W) == NP
        again = 'If these are the weights that a DataClean function has returned: it has to be called with the original data, not with the INPUT that it returns. ';
    end
    error('DCE:Data:RowCount','INPUT.%s has %d rows; it needs one for every row of the data (EstimOpt.NAlt*EstimOpt.NCT*EstimOpt.NP = %d*%d*%d = %d). The value of a variable that describes the respondent or the choice task is repeated in all of its rows. %s%s',name,size(INPUT.(name),1),NAlt,NCT,NP,N,again,order)
end

%% INPUT.MissingInd
M = false(N,1);
useM = false;
if isfield(INPUT,'MissingInd') && ~isempty(INPUT.MissingInd)
    if numel(INPUT.MissingInd) ~= N
        error('DCE:Data:RowCount','INPUT.MissingInd has %d elements; it needs one for every row of the data (%d).',numel(INPUT.MissingInd),N)
    end
    Mv = double(INPUT.MissingInd(:));
    bad = ~(Mv == 0 | Mv == 1);
    if any(bad)
        r = find(bad,1);
        error('DCE:Data:MissingInd','INPUT.MissingInd must be 1 in the rows that are not used (all rows of a choice task without an answer, the row of an alternative that was not available) and 0 in the other rows. It has other values in %d rows; the first is row %d with the value %g.',sum(bad),r,Mv(r))
    end
    M = Mv == 1;
    useM = any(M);
end

%% choices: coding of INPUT.Y, one chosen alternative in a choice task
used = ~M & ~isnan(double(INPUT.Y(:))); % the rows that are used: completed below by the choice tasks
if choices
    Y = double(INPUT.Y(:));
    bad = ~M & ~(Y == 0 | Y == 1 | isnan(Y));
    if any(bad)
        r = find(bad,1);
        error('DCE:Data:YCoding','INPUT.Y must be 1 in the row of the chosen alternative and 0 in the rows of the other alternatives of the choice task (NaN: an alternative that was not available, or no answer). It has other values in %d of %d rows; the first is row %d with the value %g. If the data hold the number of the chosen alternative, recode them, for example INPUT.Y = double(alternative == chosen).',sum(bad),N,r,Y(r))
    end
    Ym = reshape(Y,NAlt,NCT*NP);
    Mm = reshape(M,NAlt,NCT*NP);
    skipped = all(Mm,1); % choice tasks that the user marked as missing
    chosen = sum(Ym == 1 & ~Mm,1);
    causes = sprintf('A choice task is a block of EstimOpt.NAlt = %d rows with INPUT.Y = 1 in exactly one of them. The usual causes are rows that are not sorted by respondent, choice task and alternative, an EstimOpt.NAlt or EstimOpt.NCT that is not that of the data, and a different coding of INPUT.Y.',NAlt);
    multi = chosen > 1 & ~skipped;
    if any(multi)
        t = find(multi,1);
        error('DCE:Data:MultipleChoices','%d of %d choice tasks have more than one chosen alternative; the first is choice task %d of respondent %d (rows %d to %d). %s If the format is right and only a few choice tasks have two answers, mark all of their rows in INPUT.MissingInd: they are then not used.',sum(multi),NCT*NP,t-NCT*(ceil(t/NCT)-1),ceil(t/NCT),(t-1)*NAlt+1,t*NAlt,causes)
    end
    if ~any(chosen == 1 & ~skipped)
        error('DCE:Data:NoObservations','No choice task has a chosen alternative (INPUT.Y = 1 in a row that is not marked in INPUT.MissingInd), so there is nothing to estimate. %s',causes)
    end
    none = chosen == 0 & ~skipped;
    if useM
        if any(none)
            t = find(none,1);
            error('DCE:Data:TasksWithoutChoice','%d of %d choice tasks have no chosen alternative among the alternatives that are not marked in INPUT.MissingInd, and are not marked there as choice tasks without an answer (1 in all rows of the task); the first is choice task %d of respondent %d (rows %d to %d). When INPUT.MissingInd is used it has to mark all such tasks. %s',sum(none),NCT*NP,t-NCT*(ceil(t/NCT)-1),ceil(t/NCT),(t-1)*NAlt+1,t*NAlt,causes)
        end
    else
        none = none & any(Ym == 0,1); % a task with NaN in all rows is coded as missing
        if any(none)
            t = find(none,1);
            warning('DCE:Data:TasksWithoutChoice','%d of %d choice tasks have no chosen alternative (INPUT.Y is not 1 in any of their rows); the first is choice task %d of respondent %d (rows %d to %d). They are treated as choice tasks without an answer and are not used. If that is intended, mark them in INPUT.MissingInd or with NaN in INPUT.Y. If not: %s',sum(none),NCT*NP,t-NCT*(ceil(t/NCT)-1),ceil(t/NCT),(t-1)*NAlt+1,t*NAlt,causes)
        end
    end
    used = used & repelem(chosen(:) == 1 & ~skipped(:),NAlt);
end

%% quantities: not negative, a positive one in every choice task
if ~choices
    Ym = reshape(double(INPUT.Y(:)),NAlt,NCT*NP);
    Mm = reshape(M,NAlt,NCT*NP);
    bad = Ym(:) < 0 & ~M;
    if any(bad)
        r = find(bad,1);
        error('DCE:Data:YCoding','INPUT.Y holds the quantities of the alternatives, which cannot be negative. It is negative in %d of %d rows; the first is row %d with the value %g.',sum(bad),N,r,Ym(r))
    end
    none = ~any(Ym > 0 & ~Mm,1);
    used = used & repelem(~none(:),NAlt);
    if all(none)
        error('DCE:Data:NoObservations','No choice task has a positive quantity (INPUT.Y > 0 in a row that is not marked in INPUT.MissingInd), so there is nothing to estimate.')
    end
    missing = none; % the choice tasks that the DataClean function treats as missing
    if useM, missing = all(Mm,1); end
    none = none & ~repelem(all(reshape(missing,NCT,NP),1),1,NCT); % it removes the respondents who have no other tasks
    if any(none)
        t = find(none,1);
        error('DCE:Data:TasksWithoutChoice','%d of %d choice tasks have no positive quantity in INPUT.Y or are marked in INPUT.MissingInd; the first is choice task %d of respondent %d (rows %d to %d). MDCEV and MMDCEV need at least one consumed alternative in every choice task and do not support missing choice tasks. Leave them out of the data: for MDCEV, which treats the choice tasks as independent, by using EstimOpt.NCT = 1 and EstimOpt.NP = the number of choice tasks that remain; for MMDCEV leave out the respondents who have such tasks.',sum(none),NCT*NP,t-NCT*(ceil(t/NCT)-1),ceil(t/NCT),(t-1)*NAlt+1,t*NAlt)
    end
end

%% the row from which the variables that describe a respondent are read: the first one that is used
[~,first] = max(reshape(used,NAlt*NCT,NP),[],1);
first = first(:) + (0:NP-1)'*NAlt*NCT;

%% weights
if isfield(INPUT,'W') && ~isempty(INPUT.W)
    w = double(INPUT.W(first)); % the row that is read
    bad = (~isfinite(w(:)) | w(:) < 0) & used(first); % respondents without an answer are removed
    if any(bad)
        k = find(bad,1);
        error('DCE:Data:Weights','INPUT.W must hold finite weights that are not negative. The weight of %d of %d respondents (the value in the first row of each that is used) is not; the first is respondent %d (row %d) with the value %g.',sum(bad),NP,k,first(k),w(k))
    end
end

%% identifiers, if given
ids = {'ID','CT','ALT'};
hasId = [isfield(INPUT,'ID') && ~isempty(INPUT.ID), isfield(INPUT,'CT') && ~isempty(INPUT.CT), isfield(INPUT,'ALT') && ~isempty(INPUT.ALT)];
g = cell(1,3);
purpose = 'INPUT.ID, CT and ALT are used for these checks only: one that has another meaning can be left out.';
for i = find(hasId)
    name = ids{i};
    v = INPUT.(name);
    if ischar(v)
        v = cellstr(v); % one text in each row
    end
    if ~(isnumeric(v) || islogical(v) || isstring(v) || iscellstr(v) || iscategorical(v))
        error('DCE:Data:NotNumeric','INPUT.%s is a %s; it must be a vector of numbers, strings or categories with one element for every row of the data. %s',name,class(v),purpose)
    end
    v = v(:);
    x = NaN(numel(v),1);
    [~,~,x(~ismissing(v))] = unique(v(~ismissing(v)),'stable');
    if ~(isnumeric(v) || islogical(v))
        INPUT.(name) = x; % the DataClean functions convert every field to double
    end
    if strcmp(name,'ID') && choices && numel(x) == NP
        x = repelem(x,NAlt*NCT,1); % one identifier for each respondent, as in INPUT.Crds
        INPUT.ID = INPUT.ID(:);
    elseif numel(x) ~= N && choices % the models do not read it, so it does not stop an estimation
        warning('DCE:Data:RowCount','INPUT.%s has %d elements; it needs one for every row of the data (%d). The order of the rows is not checked against it. %s',name,numel(x),N,purpose)
        continue
    elseif numel(x) ~= N
        error('DCE:Data:RowCount','INPUT.%s has %d elements; it needs one for every row of the data (%d). %s',name,numel(x),N,purpose)
    end
    gone = isnan(x); % allowed in rows that are not used, for example those that ExtendData adds
    if any(gone & used)
        error('DCE:Data:RowCount','INPUT.%s has %d missing values (NaN, <missing> or <undefined>) in rows that are used; the first is in row %d.',name,sum(gone & used),find(gone & used,1))
    end
    g{i} = x;
end
if ~isempty(g{1}) % respondents: one value in each block of NAlt*NCT rows, different between the blocks
    G = reshape(g{1},NAlt*NCT,NP);
    values = numel(unique(g{1}(~isnan(g{1}))));
    k = find(max(G,[],1) > min(G,[],1),1);
    if ~isempty(k)
        error('DCE:Data:RespondentOrder','INPUT.ID has %d different values in rows %d to %d, which are the rows of respondent number %d when every respondent has EstimOpt.NAlt*EstimOpt.NCT = %d*%d = %d rows (INPUT.ID has %d different values, EstimOpt.NP = %d). %s %s',numel(unique(G(~isnan(G(:,k)),k))),(k-1)*NAlt*NCT+1,k*NAlt*NCT,k,NAlt,NCT,NAlt*NCT,values,NP,order,purpose)
    end
    G = max(G,[],1);
    [~,ia] = unique(G,'stable'); % NaN (a respondent without any identifier) is never the same as another value
    if numel(ia) < NP && NCT == 1 % the choice tasks of a respondent as independent observations: a choice of the user, and the way to leave out tasks for MDCEV
        if choices
            warning('DCE:Data:RespondentOrder','INPUT.ID has %d different values and EstimOpt.NP is %d: with EstimOpt.NCT = 1 the choice tasks of a respondent are treated as those of different respondents. If that is not intended, EstimOpt.NCT is not the number of choice tasks of a respondent.',values,NP)
        end
    elseif numel(ia) < NP
        k2 = setdiff(1:NP,ia); k2 = k2(1); k1 = find(G == G(k2),1);
        error('DCE:Data:RespondentOrder','The same value of INPUT.ID is found in rows %d to %d and in rows %d to %d, which are the rows of respondents number %d and %d when every respondent has EstimOpt.NAlt*EstimOpt.NCT = %d rows (INPUT.ID has %d different values, EstimOpt.NP = %d). %s If the same person answered twice, as in two surveys, give each block of rows an identifier of its own. %s',(k1-1)*NAlt*NCT+1,k1*NAlt*NCT,(k2-1)*NAlt*NCT+1,k2*NAlt*NCT,k1,k2,NAlt*NCT,values,NP,order,purpose)
    end
end
if ~isempty(g{2}) % choice tasks: one value in each block of NAlt rows, different within a respondent
    C = reshape(g{2},NAlt,NCT*NP);
    t = find(max(C,[],1) > min(C,[],1),1);
    if ~isempty(t)
        error('DCE:Data:TaskOrder','INPUT.CT has %d different values in rows %d to %d, which are the rows of choice task %d of respondent %d when every choice task has EstimOpt.NAlt = %d rows. %s %s',numel(unique(C(~isnan(C(:,t)),t))),(t-1)*NAlt+1,t*NAlt,t-NCT*(ceil(t/NCT)-1),ceil(t/NCT),NAlt,order,purpose)
    end
    C = sort(reshape(max(C,[],1),NCT,NP),1);
    k = find(any(diff(C,1,1) == 0,1),1);
    if ~isempty(k)
        error('DCE:Data:TaskOrder','The same value of INPUT.CT is found in two choice tasks of respondent %d (rows %d to %d) when every respondent has EstimOpt.NCT = %d choice tasks of EstimOpt.NAlt = %d rows. %s %s',k,(k-1)*NAlt*NCT+1,k*NAlt*NCT,NCT,NAlt,order,purpose)
    end
end
if ~isempty(g{3}) % alternatives: no value twice in a choice task, the same order in all choice tasks
    A = reshape(g{3},NAlt,NCT*NP);
    S = sort(A,1);
    t = find(any(diff(S,1,1) == 0,1),1);
    if ~isempty(t)
        error('DCE:Data:AlternativeOrder','The same value of INPUT.ALT is found twice in rows %d to %d, which are the rows of choice task %d of respondent %d when every choice task has EstimOpt.NAlt = %d rows. %s %s',(t-1)*NAlt+1,t*NAlt,t-NCT*(ceil(t/NCT)-1),ceil(t/NCT),NAlt,order,purpose)
    end
    full = find(~any(isnan(A),1));
    if ~isempty(full) && all(S(:,full) == S(:,full(1)),'all') % the same alternatives in every choice task (otherwise their order says nothing)
        t = full(find(any(A(:,full) ~= A(:,full(1)),1),1));
        if ~isempty(t)
            txt = sprintf('The alternatives are not in the same order in all choice tasks: INPUT.ALT in rows %d to %d has another order than in rows %d to %d.',(t-1)*NAlt+1,t*NAlt,(full(1)-1)*NAlt+1,full(1)*NAlt);
            if choices
                warning('DCE:Data:AlternativeOrder','%s The estimates do not depend on the order, but the constants-only model takes the alternative from the position of the row in the choice task: its log-likelihood (Results.MNL0) and McFadden''s pseudo-R2 of all models will not be those of a model with one constant for each alternative. Sort the rows of each choice task by alternative.',txt)
            else
                error('DCE:Data:AlternativeOrder','%s MDCEV and MMDCEV take the alternative from the position of the row in the choice task (each has its own profile parameter). %s',txt,order)
            end
        end
    end
end

%% choices: what is read once for each respondent, and INPUT.Xa
if choices
    fields = {'Xc','Xstr','Xmea','Xmea_exp','Xt','W'};
    txt = '';
    for i = 1:numel(fields)
        name = fields{i};
        if ~isfield(INPUT,name) || isempty(INPUT.(name)) || ~(isnumeric(INPUT.(name)) || islogical(INPUT.(name)))
            continue
        end
        v = double(INPUT.(name));
        if isvector(v) && numel(v) == N
            v = v(:);
        end
        if size(v,1) ~= N || ~ismatrix(v)
            continue
        end
        B = reshape(v,NAlt*NCT,NP,[]);
        differs = any(any(B ~= reshape(v(first,:),1,NP,[]) & ~isnan(B) & reshape(used,NAlt*NCT,NP),1),3); % a row that is used has another value than the first of them
        if any(differs)
            k = find(differs,1);
            txt = sprintf('%s INPUT.%s: %d of %d respondents, the first is respondent %d (rows %d to %d).',txt,name,sum(differs),NP,k,(k-1)*NAlt*NCT+1,k*NAlt*NCT);
        end
    end
    if ~isempty(txt)
        warning('DCE:Data:VariesWithinRespondent','Variables that are read from one row of each respondent, the first that is used, differ between the rows of a respondent.%s Either they are not characteristics of the respondent, or the rows are not sorted by respondent, or EstimOpt.NAlt*EstimOpt.NCT = %d is not the number of rows of a respondent.',txt,NAlt*NCT)
    end
    bad = used & any(~isfinite(double(INPUT.Xa)),2);
    if any(bad)
        r = find(bad,1);
        warning('DCE:Data:XaNotFinite','INPUT.Xa has NaN or Inf in %d rows of alternatives that are used; the first is row %d, column %d. Depending on the model such an alternative is left out of the choice task without a message, or the likelihood is not defined. An alternative that was not available is marked with NaN in INPUT.Y or 1 in INPUT.MissingInd.',sum(bad),r,find(~isfinite(double(INPUT.Xa(r,:))),1))
    end
end
