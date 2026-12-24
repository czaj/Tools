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
%     DCE:Data:RowCount          INPUT.Xa, INPUT.Y, INPUT.MissingInd, INPUT.ID,
%                                INPUT.CT or INPUT.ALT do not have NAlt*NCT*NP rows
%     DCE:Data:MissingInd        INPUT.MissingInd has values other than 0 and 1
%     DCE:Data:YCoding           INPUT.Y has values other than 0, 1 and NaN in
%                                rows that are not marked in INPUT.MissingInd
%     DCE:Data:MultipleChoices   a choice task has more than one chosen alternative
%     DCE:Data:TasksWithoutChoice  INPUT.MissingInd is used, and a choice task
%                                without a chosen alternative is not marked in it
%     DCE:Data:NoObservations    no choice task has a chosen alternative
%     DCE:Data:RespondentOrder   INPUT.ID is given and is not one value for each
%                                block of NAlt*NCT rows, different between blocks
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
%     DCE:Data:VariesWithinRespondent  INPUT.Xc, Xstr, Xmea, Xmea_exp, Xt or W,
%                                which the models read from the first row of each
%                                respondent, differ between the rows of a respondent
%     DCE:Data:XaNotFinite       INPUT.Xa has NaN or Inf in a row that is used
%
%   INPUT.ID, INPUT.CT and INPUT.ALT are optional identifiers of the respondent,
%   the choice task and the alternative of each row (numbers, strings or
%   categories). They are used for these checks only. Identifiers that are not
%   numeric are returned as numbers (1 for the first value met, 2 for the
%   second, ...), because the DataClean functions convert every field of INPUT
%   to double. Nothing else in INPUT is changed.
%
%   dceCheckData(INPUT,EstimOpt,caller,false) is the form for DataCleanDCE_MDCEV
%   and DataCleanVCE, whose INPUT.Y holds quantities: only the dimensions, the
%   number of rows, INPUT.MissingInd and the identifiers are checked.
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

%% INPUT.Y, INPUT.Xa and the number of rows
if ~isfield(INPUT,'Y') || ~isfield(INPUT,'Xa')
    if ~isfield(INPUT,'Y'), name = 'Y'; else, name = 'Xa'; end
    error('DCE:Data:MissingField','INPUT.%s is missing. %s needs INPUT.Y and INPUT.Xa. %s',name,caller,order)
end
if size(INPUT.Xa,1) ~= N || numel(INPUT.Y) ~= N
    error('DCE:Data:RowCount','INPUT.Xa has %d rows and INPUT.Y has %d elements, but EstimOpt.NAlt*EstimOpt.NCT*EstimOpt.NP = %d*%d*%d = %d. %s',size(INPUT.Xa,1),numel(INPUT.Y),NAlt,NCT,NP,N,order)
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
        error('DCE:Data:MultipleChoices','%d of %d choice tasks have more than one chosen alternative; the first is choice task %d of respondent %d (rows %d to %d). %s',sum(multi),NCT*NP,t-NCT*(ceil(t/NCT)-1),ceil(t/NCT),(t-1)*NAlt+1,t*NAlt,causes)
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
end

%% identifiers, if given
ids = {'ID','CT','ALT'};
hasId = [isfield(INPUT,'ID') && ~isempty(INPUT.ID), isfield(INPUT,'CT') && ~isempty(INPUT.CT), isfield(INPUT,'ALT') && ~isempty(INPUT.ALT)];
g = cell(1,3);
for i = find(hasId)
    name = ids{i};
    v = INPUT.(name);
    if numel(v) ~= N || ~(isnumeric(v) || islogical(v) || isstring(v) || iscellstr(v) || iscategorical(v) || ischar(v)) || (ischar(v) && N > 1)
        error('DCE:Data:RowCount','INPUT.%s must be a vector of numbers, strings or categories with one element for every row of the data (%d); it is a %s of size %s.',name,N,class(v),mat2str(size(v)))
    end
    v = v(:);
    if any(ismissing(v))
        error('DCE:Data:RowCount','INPUT.%s has %d missing values (NaN, <missing> or <undefined>); the first is in row %d. Every row needs its identifier.',name,sum(ismissing(v)),find(ismissing(v),1))
    end
    [~,~,g{i}] = unique(v,'stable');
    if ~(isnumeric(INPUT.(name)) || islogical(INPUT.(name)))
        INPUT.(name) = g{i}; % the DataClean functions convert every field to double
    end
end
if ~isempty(g{1}) % respondents: one value in each block of NAlt*NCT rows, different between the blocks
    G = reshape(g{1},NAlt*NCT,NP);
    k = find(any(G ~= G(1,:),1),1);
    if ~isempty(k)
        error('DCE:Data:RespondentOrder','INPUT.ID has %d different values in rows %d to %d, which are the rows of respondent number %d when every respondent has EstimOpt.NAlt*EstimOpt.NCT = %d*%d = %d rows (INPUT.ID has %d different values, EstimOpt.NP = %d). %s',numel(unique(G(:,k))),(k-1)*NAlt*NCT+1,k*NAlt*NCT,k,NAlt,NCT,NAlt*NCT,max(g{1}),NP,order)
    end
    [~,ia] = unique(G(1,:),'stable');
    if numel(ia) < NP
        k2 = setdiff(1:NP,ia); k2 = k2(1); k1 = find(G(1,:) == G(1,k2),1);
        error('DCE:Data:RespondentOrder','The same value of INPUT.ID is found in rows %d to %d and in rows %d to %d, which are the rows of respondents number %d and %d when every respondent has EstimOpt.NAlt*EstimOpt.NCT = %d rows (INPUT.ID has %d different values, EstimOpt.NP = %d). %s',(k1-1)*NAlt*NCT+1,k1*NAlt*NCT,(k2-1)*NAlt*NCT+1,k2*NAlt*NCT,k1,k2,NAlt*NCT,max(g{1}),NP,order)
    end
end
if ~isempty(g{2}) % choice tasks: one value in each block of NAlt rows, different within a respondent
    C = reshape(g{2},NAlt,NCT*NP);
    t = find(any(C ~= C(1,:),1),1);
    if ~isempty(t)
        error('DCE:Data:TaskOrder','INPUT.CT has %d different values in rows %d to %d, which are the rows of choice task %d of respondent %d when every choice task has EstimOpt.NAlt = %d rows. %s',numel(unique(C(:,t))),(t-1)*NAlt+1,t*NAlt,t-NCT*(ceil(t/NCT)-1),ceil(t/NCT),NAlt,order)
    end
    C = sort(reshape(C(1,:),NCT,NP),1);
    k = find(any(diff(C,1,1) == 0,1),1);
    if ~isempty(k)
        error('DCE:Data:TaskOrder','The same value of INPUT.CT is found in two choice tasks of respondent %d (rows %d to %d) when every respondent has EstimOpt.NCT = %d choice tasks of EstimOpt.NAlt = %d rows. %s',k,(k-1)*NAlt*NCT+1,k*NAlt*NCT,NCT,NAlt,order)
    end
end
if ~isempty(g{3}) % alternatives: no value twice in a choice task
    A = sort(reshape(g{3},NAlt,NCT*NP),1);
    t = find(any(diff(A,1,1) == 0,1),1);
    if ~isempty(t)
        error('DCE:Data:AlternativeOrder','The same value of INPUT.ALT is found twice in rows %d to %d, which are the rows of choice task %d of respondent %d when every choice task has EstimOpt.NAlt = %d rows. %s',(t-1)*NAlt+1,t*NAlt,t-NCT*(ceil(t/NCT)-1),ceil(t/NCT),NAlt,order)
    end
end

%% choices: what the models read once for each respondent, and INPUT.Xa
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
        differs = any(max(B,[],1,'omitnan') > min(B,[],1,'omitnan'),3);
        if any(differs)
            k = find(differs,1);
            txt = sprintf('%s INPUT.%s: %d of %d respondents, the first is respondent %d (rows %d to %d).',txt,name,sum(differs),NP,k,(k-1)*NAlt*NCT+1,k*NAlt*NCT);
        end
    end
    if ~isempty(txt)
        warning('DCE:Data:VariesWithinRespondent','Variables that the models read from the first row of each respondent differ between the rows of a respondent.%s Either they are not characteristics of the respondent, or the rows are not sorted by respondent, or EstimOpt.NAlt*EstimOpt.NCT = %d is not the number of rows of a respondent.',txt,NAlt*NCT)
    end
    used = ~M & ~isnan(Y) & reshape(repmat(chosen == 1 & ~skipped,NAlt,1),N,1);
    bad = used & any(~isfinite(double(INPUT.Xa)),2);
    if any(bad)
        r = find(bad,1);
        warning('DCE:Data:XaNotFinite','INPUT.Xa has NaN or Inf in %d rows of alternatives that are used; the first is row %d, column %d. The likelihood of the models is not defined for such a row. An alternative that was not available is marked with NaN in INPUT.Y or 1 in INPUT.MissingInd.',sum(bad),r,find(~isfinite(double(INPUT.Xa(r,:))),1))
    end
end
