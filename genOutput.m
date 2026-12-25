function [ResultsOut,fullSaveName,logFile] = genOutput(EstimOpt,Results,Head,Tail,Names,Template1,Template2,Heads,ST,Type,Statistics)
% genOutput prints the results table of an estimated model (if EstimOpt.Display
% is not 0) and saves it as an .xlsx file (always; see writeResultsXlsx).
%
% Outputs:
%   ResultsOut   - the table as a cell array (stored by the models in Results.R_out)
%   fullSaveName - full path of the .xlsx file that was written, '' if writing
%                  failed (Results.OutputFile)
%   logFile      - full path of the text file to which the screen output is
%                  being saved (the active diary, see setupDceOutputDefaults),
%                  '' if it is not being saved (Results.OutputLog)
%
% The file goes to EstimOpt.OutputDir (the current folder if not set) and is
% named EstimOpt.OutputFilePrefix if given, otherwise
% <model name>_results_<EstimOpt.ProjectName>, or <model name>_results without
% a project name. The model name is EstimOpt.OutputModelName, which a model sets
% when its title in the table is not fit for a file name, otherwise the title
% (Head{1,1}). An existing file is kept, and (1), (2), ... is added to the new
% name; EstimOpt.xlsOverwrite = 1 replaces it, and so does a run that continues
% the previous run of the same model with other settings of the optimizer (see
% writeResultsXlsx).
% If EstimOpt.Display is not 0 the last lines printed are (see printOutputLinks)
%   Results saved to: <fullSaveName>
%   Screen output saved to: <logFile>
% and before them a line that names the file that was kept or replaced, if any.

if nargin < 10
    Type = 0;
end

% save tmp1

for name = fieldnames(Names)' % names given as strings after the DataClean function (dceCleanOptions converts the others)
    if isstring(Names.(name{1}))
        Names.(name{1}) = cellstr(Names.(name{1}));
    end
end
for name = fieldnames(Heads)' % names of covariates in the headings
    if isstring(Heads.(name{1}))
        Heads.(name{1})(ismissing(Heads.(name{1}))) = "";
        Heads.(name{1}) = cellstr(Heads.(name{1}));
    end
end

head1 = {'var.', 'dist.', 'coef.','sign.' ,'st.err.' , 'p-value'};
head2 = {'coef.','sign.' ,'st.err.' , 'p-value'};
head3 = {'var.', '', 'coef.','sign.' ,'st.err.' , 'p-value'};
Coords = struct;
Dim1 = size(Template1,1);
Dim2 = size(Template1,2);
DimA = size(Template2,1);

Block = Results.(Template1{1,1});
RowOut = num2cell(Block);

for l = 1:(size(Block,2)/4)
    RowOut(:,(l-1)*4+2) = star_sig_cell(Block(:,l*4));
end
if ismember(Template1{1,1},ST)
    fixed = 1;
else
    fixed = 0;
end
if strcmp(Type,'lml')
    distCol = distType(Results.Dist,fixed,size(Block,1),Type);
    distCol = [char(distCol),repmat(' (',[size(Block,1),1]),repmat(num2str(EstimOpt.NOrder),[size(Block,1),1]),repmat(')',[size(Block,1),1])];
    RowOut = [Names.(Template1{1,1}), cellstr(distCol), RowOut];
else
    RowOut = [Names.(Template1{1,1}), distType(Results.Dist, fixed, size(Block,1), Type), RowOut];
end
if fixed == 0
    RowOut = [[head1(1:2) ,repmat(head2,1,size(Block,2)/4)];RowOut];
else
    RowOut = [[head3(1:2) ,repmat(head2,1,size(Block,2)/4)];RowOut];
end

headssize = size(Heads.(Template1{1,1}),2);
HeadsTmp = cell(headssize,4*size(Heads.(Template1{1,1}),1)-2);
for s=1:headssize
    indxh = find(~cellfun(@isempty,Heads.(Template1{1,1})(:,s)));
    indxh = indxh(end);
    for m=1:indxh-1
        HeadsTmp(s,4*m-1) = Heads.(Template1{1,1})(m,s);
    end
end
%HeadsTmp(1,3) = Heads.(Template1{1,1});
RowOut = [HeadsTmp; RowOut];

ResultsOut = [];               
for i = 1:Dim1
    for j = 2:Dim2
        if ~isempty(Template1{i,j})
           Block = Results.(Template1{i,j});
           HeadsTmp = [];
           if size(Block,2) == 4
               ResultsTmp = num2cell(Block);
               ResultsTmp(:,2) = star_sig_cell(Block(:,4));
               ResultsTmp = [head2;ResultsTmp];
               headssize = size(Heads.(Template1{i,j}),2);%zakaz dawania roznej wielkosci headsow do rzedu blokow
               HeadsTmp = cell(headssize,4);
               for s=1:headssize
                   HeadsTmp(s,1) = Heads.(Template1{i,j})(1,s);
               end
               ResultsTmp = [HeadsTmp; ResultsTmp];
               %HeadsTmp = [HeadsTmp, Heads.(Template1{i,j})];
           else % This is for Xm, and other similar
               ResultsTmp = num2cell(Block);
               headssize = size(Heads.(Template1{i,j}),2);
               HeadsTmp = cell(headssize,size(Block,2));
               for l = 1:(size(Block,2)/4)
                   ResultsTmp(:,(l-1)*4+2) = star_sig_cell(Block(:,l*4));
               end               
               for s=1:headssize
                   indxh = find(~cellfun(@isempty,Heads.(Template1{i,j})(:,s)));
                   indxh = indxh(end);
                   for l = 1:indxh-1
                       HeadsTmp(s,4*l-3) = Heads.(Template1{i,j})(l,s);
                   end
               end
               ResultsTmp = [repmat(head2,1,size(Block,2)/4);ResultsTmp];
               ResultsTmp = [HeadsTmp; ResultsTmp];
               %HeadsTmp = [HeadsTmp, Heads.(Template1{i,j})'];
           end
           if size(RowOut,1) < size(ResultsTmp,1)
               RowOuttmp = cell(size(ResultsTmp,1),size(RowOut,2));
               RowOuttmp(size(ResultsTmp,1) - size(RowOut,1)+1:end,:) = RowOut;
               RowOut = [RowOuttmp, ResultsTmp];
               %Heads_tmp = cell(size(Heads.(Template1{i,1}),1),max(size(Heads.(Template1{i,1}),2),size(Heads.(Template1{i,j}),2)));
               %Heads_tmp(:,1:size(Heads.(Template1{i,1}),2)) = Heads.(Template1{i,1});
               %Heads.(Template1{i,1}) = Heads_tmp;
               Coords.(Template1{i,1})(1) = 1; Coords.(Template1{i,1})(2) = 0;
           elseif size(RowOut,1) > size(ResultsTmp,1)
               Results_tmp = cell(size(RowOut,1),size(ResultsTmp,2));
               Results_tmp(size(RowOut,1)-size(ResultsTmp,1)+1:end,:) = ResultsTmp;
               RowOut = [RowOut, Results_tmp];
           else
               RowOut = [RowOut, ResultsTmp];
           end   
           %HeadsOut = [HeadsOut, HeadsTmp];          

        end
    end
    
    MinVal = min(size(ResultsOut,2), size(RowOut,2));
    MaxVal = max(size(ResultsOut,2), size(RowOut,2));
    if MinVal == size(ResultsOut,2)
        ResTemp = cell(size(ResultsOut,1), MaxVal);
        ResTemp(:,1:MinVal) = ResultsOut;
        ResultsOut = [ResTemp; RowOut];
    else
        ResTemp = cell(size(RowOut,1), MaxVal);
        ResTemp(:,1:MinVal) = RowOut;
        ResultsOut = [ResultsOut; ResTemp];
    end
    if i ~= Dim1
        Block = Results.(Template1{i+1,1});
        if ismember(Template1{i+1,1},ST)
            fixed = 1;
        else
            fixed = 0;
        end
        % EstimOpt.NoSigRows.<BlockName> lists rows whose null hypothesis is not the
        % one a significance star suggests (e.g. ln(alpha) = 0 is not the Poisson
        % boundary). Inf blanks the whole block, which also drops the column headers.
        noSig = [];
        if isfield(EstimOpt,'NoSigRows') && isfield(EstimOpt.NoSigRows,Template1{i+1,1})
            noSig = EstimOpt.NoSigRows.(Template1{i+1,1});
        end
        noSigAll = any(isinf(noSig));
        if noSigAll
            noSig = 1:size(Block,1);
        end

        RowOut = num2cell(Block);
        for s=1:size(Block,2)/4
            RowOut(:,4*s-2) = star_sig_cell(Block(:,s*4));
            if ~isempty(noSig)
                RowOut(noSig,4*s-2) = cellstr('');
                RowOut(noSig,4*s) = cellstr('');
            end
        end
        RowOut = [Names.(Template1{i+1,1}), distType(Results.Dist, fixed, size(Block,1), Type), RowOut]; %it will crash if size of the block and number of variables will differ
        if fixed == 0
            if size(Block,2)/4 >1
                headn1 = [head1, repmat(head2, 1, size(Block,2)/4 - 1)];
            else
                headn1 = head1;
            end
        else
            if size(Block,2)/4 >1
                headn1 = [head3, repmat(head2, 1, size(Block,2)/4 - 1)];
            else
                headn1 = head3;
            end
        end
        if noSigAll % nothing in the block is tested - drop the sign./p-value headers
            headn1(strcmp(headn1,'sign.') | strcmp(headn1,'p-value')) = {''};
        end
                
        RowOut = [headn1;RowOut];
        
        headssize = size(Heads.(Template1{i+1,1}),2);
        HeadsTmp = cell(headssize,2+size(Block,2));
        for s=1:headssize
            indxh = find(~cellfun(@isempty,Heads.(Template1{i+1,1})(:,s)));
            indxh = indxh(end);
            for m=1:indxh-1
                HeadsTmp(s,4*m-1) = Heads.(Template1{i+1,1})(m,s);
            end
        end
        RowOut = [HeadsTmp;RowOut];

    end
end


Changed = struct;

for i = 1:Dim1
    for j = 1:Dim2
       if ~isempty(Template1{i,j})
            if j>=2
                Blockh = Results.(Template1{i,j-1});
                Coords.(Template1{i,j}) = [Coords.(Template1{i,j-1})(1),Coords.(Template1{i,j-1})(2) + size(Blockh,2)];
            else
                if i>=2
                    Blockv = Results.(Template1{i-1,j});
                    Coords.(Template1{i,j}) = [Coords.(Template1{i-1,j})(1)+size(Blockv,1)+2,4*j-1];
                    if size(Heads.(Template1{i,j}),2) > 1
                        Coords.(Template1{i,j})(1) = Coords.(Template1{i,j})(1) + size(Heads.(Template1{i,j}),2) - 1;
                    end
                else
                    if isfield(Coords, Template1{i,j}) && ~isempty(Coords.(Template1{i,j}))
                        Coords.(Template1{i,j}) = [Coords.(Template1{i,j})(1)+2+i,Coords.(Template1{i,j})(2)+4*j-1];
                    else
                        Coords.(Template1{i,j}) = [2+i,4*j-1];
                    end
                    
                    if size(Heads.(Template1{i,j}),2) > 1
                        Coords.(Template1{i,j})(1) = Coords.(Template1{i,j})(1) + size(Heads.(Template1{i,j}),2) - 1;
                    end
                end 
            end
        end
    end
end

% save tmp1

%ResultsOut(1+size(Results.(Template1{1,1}),1):end,:) =[ResultsOut(1+size(Results.(Template1{1,1}),1):end,1) cellstr(repmat(' ',size(ResultsOut,1) -size(Results.(Template1{1,1}),1) ,1)) ResultsOut(1+size(Results.(Template1{1,1}),1):end,2:end)];

if EstimOpt.Display ~= 0
    spacing = 2;
    precision = 4;
    
    
fprintf('\n')
fprintf('__________________________________________________________________________________________________________________')
fprintf('\n')
fprintf('\n')
cprintf('*Black',[Head{1,1},' ']);
cprintf('*Black',strcat(Head{1,2}, '\n'));

for i=1:DimA
    FirstBlock = Coords.(Template2{i,1})(1);
    [~,CWt] = CellColumnWidth(ResultsOut(FirstBlock:FirstBlock+size(Results.(Template2{i,1}),1)-1,:));
    if i>1
        CW(CWt >= CW) = CWt(CWt >= CW);
    else
        CW = CWt;
    end
    indx = find(~cellfun(@isempty,Template2(i,:)));
    indx = indx(end);
    for c =1:indx
        Y = Coords.(Template2{i,c})(2);
        if ~strcmp(Template2{i,c}, 'NULL')
            indxh = find(~cellfun(@isempty,Heads.(Template2{i,c})(:,1)));
            if ~isempty(indxh)
            	indxh = indxh(end);
            else
                    indxh = 1;
            end
        end
        if ~strcmp(Template2{i,c}, 'NULL')
            method = Heads.(Template2{i,c}){indxh,1};
        else
            method = 'lc';
        end
        if strcmp(method,'lc') | strcmp(method,'lb')
            if strcmp(Template2{i,c},'NULL')
                name = ' '; 
            else
                name = Heads.(Template2{i,c}){1,1};
            end
        else
            name = ' '; 
        end
        if length(name) > (CW(1)+spacing+CW(2)+4+CW(Y))
            CW(2) = length(name)-(CW(1)+spacing+CW(2)+4+CW(Y))+spacing;
        end
    end
end

for i=1:DimA
%     FirstBlock = Coords.(Template2{i,1})(1);
%     [~,CW] = CellColumnWidth(ResultsOut(FirstBlock:FirstBlock+size(Results.(Template2{i,1}),1)-1,:));
    indx = find(~cellfun(@isempty,Template2(i,:)));
    indx = indx(end);
    %UPPERHEADER
    for c =1:indx
        headssize = size(Heads.(Template2{i,c}),2);
        for s = 1:headssize
            Y = Coords.(Template2{i,c})(2);
            indxh = find(~cellfun(@isempty,Heads.(Template2{i,c})(:,s)));
            if ~isempty(indxh)
                indxh = indxh(end);
            else
                indxh = 1;
            end
            %for m=1:size(Results.(Template2{i,c}),2)/4
            method = Heads.(Template2{i,c}){indxh,s};
            if strcmp(method,'lc')
                name = Heads.(Template2{i,c}){1,s};
                fprintf('%-*s',CW(1)+spacing*2+CW(2)+4+CW(Y),name)
                for m = 2:indxh-1
                    name = Heads.(Template2{i,c}){m,s};
                    fprintf('%-*s',sum(CW(Y+(m-1)*4+2:Y+(m-1)*4+3)) + precision*3 + 18 + CW(Y+m*4), name)
               end
            elseif strcmp(method,'tb') || strcmp(method,'lb') || strcmp(method,'tc')
                if method(1) == 't'
                    fprintf('%*s',CW(1)+spacing*2+CW(2)+4,' ')
                end
                for m = 1:indxh-1
                    name = Heads.(Template2{i,c}){m,s};
                    if m~=(indxh-1)
                        fprintf('%-*s',sum(CW(Y+(m-1)*4+2:Y+(m-1)*4+3)) + precision*3 + 16 + CW(Y+m*4), name)
                    else
                        fprintf('%-*s',sum(CW(Y+(m-1)*4+2:Y+(m-1)*4+3)) + precision*3 + 16+1, name)
                    end
                end
            end
            if method(2) == 'b'
                fprintf('\n')
            end
        end
    end

    
    %fprintf('\n')
    %\UPPERHEADER
    %HEADER
        fprintf('%-*s%-*s',CW(1)+spacing+1,ResultsOut{Coords.(Template2{i,1})(1) - 1,1},CW(2)+ 3, ResultsOut{Coords.(Template2{i,1})(1) - 1,2})
        for c =1:indx
            X = Coords.(Template2{i,c})(1);
            Y = Coords.(Template2{i,c})(2);
                for m=1:size(Results.(Template2{i,c}),2)/4
                    fprintf('%1s%*s%*s%*s%s',' ',CW(Y+(m-1)*4)+spacing+precision,ResultsOut{X-1,Y+(m-1)*4}, CW(Y+(m-1)*4+2)+spacing+precision+4,ResultsOut{X-1,Y+(m-1)*4+2}, CW(Y+(m-1)*4+3)+spacing+precision+2,ResultsOut{X-1,Y+(m-1)*4+3},'   ')
                end
        end
        fprintf('\n')
    %\HEADER
    %VALUES
        if isfield (Changed, Template2(i,1))
            for k=1:size(Changed.(Template2{i,1}),2)
                d = Changed.(Template2{i,1})(k);
                fprintf('%-*s%-*s', CW(1)+spacing+1,ResultsOut{Coords.(Template2{i,1})(1) + d - 1,1},CW(2)+3, ResultsOut{Coords.(Template2{i,1})(1) + d - 1,2})
                for c =1:indx
                    for m=1:size(Results.(Template2{i,c}),2)/4
                        X = Coords.(Template2{i,c})(1);
                        Y = Coords.(Template2{i,c})(2);
                        fprintf('% *.*f%-3s% *.*f% *.*f%s', CW(Y+(m-1)*4)+spacing+precision+1,precision,ResultsOut{X+d-1,Y+(m-1)*4}, ResultsOut{X+d-1,Y+1+(m-1)*4}, CW(Y+(m-1)*4+2)+spacing+precision+1,precision,ResultsOut{X+d-1,Y+2+(m-1)*4}, CW(Y+3+(m-1)*4)+spacing+precision+2,precision,ResultsOut{X+d-1,Y+3+(m-1)*4},'   ')
                    end
                end
                fprintf('\n')
            end
        else
            for d=1:size(Results.(Template2{i,1}),1)
                fprintf('%-*s%-*s', CW(1)+spacing+1,ResultsOut{Coords.(Template2{i,1})(1) + d - 1,1}, CW(2)+3, ResultsOut{Coords.(Template2{i,1})(1) + d - 1,2})
                for c =1:indx
                    for m=1:size(Results.(Template2{i,c}),2)/4
                        X = Coords.(Template2{i,c})(1);
                        Y = Coords.(Template2{i,c})(2);
                        fprintf('% *.*f%-3s% *.*f% *.*f%s', CW(Y+(m-1)*4)+spacing+precision+1,precision,ResultsOut{X+d-1,Y+(m-1)*4}, ResultsOut{X+d-1,Y+1+(m-1)*4}, CW(Y+(m-1)*4+2)+spacing+precision+1,precision,ResultsOut{X+d-1,Y+2+(m-1)*4}, CW(Y+3+(m-1)*4)+spacing+precision+2,precision,ResultsOut{X+d-1,Y+3+(m-1)*4},'   ')
                    end
                end
                fprintf('\n')
            end
        end
        disp(' ');        
end
    %\VALUES
    cprintf('*Black', 'Model diagnostics: \n')
    if ~isempty(Results.stats)
        [~,CWm] = CellColumnWidth(num2cell(Results.stats));
        fprintf('%-29s%*.*f\n', 'LL at convergence:',CWm(1)+spacing+precision+1,precision, Results.stats(1))
        fprintf('%-29s%*.*f\n', 'LL at constant(s) only:',CWm(1)+spacing+precision+1,precision, Results.stats(2))
        fprintf('%-29s%*.*f\n', strcat('McFadden''s pseudo-R',char(178),':'),CWm(1)+spacing+precision+1,precision, Results.stats(3))
        if ~isnan(Results.stats(4)) % not defined for every model (e.g. count data)
            fprintf('%-29s%*.*f\n', strcat('Ben-Akiva-Lerman''s pseudo-R',char(178),':'),CWm(1)+spacing+precision+1,precision, Results.stats(4))
        end
        fprintf('%-29s%*.*f\n','AIC/n:',CWm(1)+spacing+precision+1,precision, Results.stats(5))
        fprintf('%-29s%*.*f\n','BIC/n:',CWm(1)+spacing+precision+1,precision, Results.stats(6))
        fprintf('%-29s%*.*f\n','n (observations):',CWm(1)+spacing,0, Results.stats(7))
        fprintf('%-29s%*.*f\n','r (respondents):',CWm(1)+spacing,0, Results.stats(8))
        fprintf('%-29s%*.*f\n','k (parameters):',CWm(1)+spacing,0, Results.stats(9))
    end
    disp(' ')
    for i = 13:size(Tail,1)
        % A Tail wider than two columns carries a table (e.g. descriptive
        % statistics); rows that only fill the first two keep the label/value form.
        if size(Tail,2) > 2 && any(~cellfun(@isempty,Tail(i,3:end)))
            label = Tail{i,1};
            if isempty(label)
                label = '';
            end
            line = [char(label),blanks(max(0,23-length(char(label))))];
            for c = 2:size(Tail,2)
                value = Tail{i,c};
                if isempty(value)
                    txt = '';
                elseif isnumeric(value)
                    txt = sprintf('%.*f',precision,value);
                else
                    txt = char(value);
                end
                line = [line,blanks(max(1,12+precision-length(txt))),txt]; %#ok<AGROW>
            end
            fprintf('%s\n',line)
        else
            fprintf('%-23s%-s\n', Tail{i,1}, Tail{i,2})
        end
    end

    disp(' ')

end


% Adding head and tail

Indx = size(ResultsOut,2);
if size(Tail,2) > Indx % a wide Tail (e.g. descriptive statistics) needs more columns
    ResultsOut = [ResultsOut, cell(size(ResultsOut,1),size(Tail,2)-Indx)];
    Indx = size(Tail,2);
end
HeadOut = cell(size(Head,1), Indx);
HeadOut(:,1:2) = Head;
ResultsOut = [HeadOut; ResultsOut];
TailOut = cell(size(Tail,1), Indx);
TailOut(:,1:size(Tail,2)) = Tail;
ResultsOut = [ResultsOut; TailOut];

% Adding statistics if available
if nargin == 11 
    if isstring(EstimOpt.NamesA) % given after the DataClean function, as above
        EstimOpt.NamesA = cellstr(EstimOpt.NamesA);
    end
    Stats = [{''};{'var.'};EstimOpt.NamesA];

    if isfield(Statistics, 'Bounds')
        StatsTmp = {'Lower Bound','Upper Bound';'value','value'};
        StatsTmp = [StatsTmp;num2cell(Statistics.Bounds)];
        Stats = [Stats,StatsTmp];
    end

    if isfield(Statistics, 'Mean')
        StatsTmp = cell(2,4);
        StatsTmp(1,1) = {'Mean'};
        StatsTmp(2,:) = {'value','','s.e.','p.value'};
        StatsTmp = [StatsTmp;num2cell(Statistics.Mean)];
        StatsTmp(3:end,2) = star_sig_cell(Statistics.Mean(:,4));
        Stats = [Stats,StatsTmp];
    end

    if isfield(Statistics, 'Sd')
        StatsTmp = cell(2,4);
        StatsTmp(1,1) = {'St.dev.'};
        StatsTmp(2,:) = {'value','','s.e.','p.value'};
        StatsTmp = [StatsTmp;num2cell(Statistics.Sd)];
        StatsTmp(3:end,2) = star_sig_cell(Statistics.Sd(:,4));
        Stats = [Stats,StatsTmp];
    end

    if isfield(Statistics, 'Quantile')
        StatsTmp = [Heads.StatisticsQ;repmat({'value'},1,size(Heads.StatisticsQ,2))];
        StatsTmp = [StatsTmp;num2cell(Statistics.Quantile)];
        Stats = [Stats,StatsTmp];
    end

    statTypes = EstimOpt.StatTypes;
    if EstimOpt.Display ~= 0   
    %%printing
    [~,CWs] = CellColumnWidth(Stats(3:end,:));
    headStats = Stats(1,:);
    valuesStats = Stats(2,:);
    fprintf('%*s',CWs(1)+spacing,' ')
    
    i = 2;
    while i <= length(headStats)
        name = headStats{i};
        statType = statTypes(i-1);
        if statType == 'b'
            CWs(i) = length(name);
            fprintf('%*s%*s',CWs(i), name, spacing,'')
            i = i + 1;
        elseif statType == 'm'
            fprintf('%*s%*s%*s%s',CWs(i)+spacing+precision+1,name,CWs(i+2)+spacing+precision+4,headStats{i+2}, CWs(i+3)+spacing+precision+1,headStats{i+3},' ')
            i = i + 4;
        elseif statType == 'q'
            fprintf('%*s%*s',CWs(i)+spacing+precision+1, name, spacing,'')
            i = i + 1;
        end
    end
    
    
    fprintf('\n')
    fprintf('%-*s',CWs(1)+spacing,Stats{2,1})
    
    i = 2;
    while i <= length(valuesStats)
        name = valuesStats{i};
        statType = statTypes(i-1);
        if statType == 'b'
            fprintf('%*s%*s',CWs(i), name, spacing,'')
            i = i + 1;
        elseif statType == 'm'
            fprintf('%*s%*s%*s%s',CWs(i)+spacing+precision+1,name,CWs(i+2)+spacing+precision+4,valuesStats{i+2}, CWs(i+3)+spacing+precision+1,valuesStats{i+3},' ')
            i = i + 4;
        elseif statType == 'q'
            fprintf('%*s%*s',CWs(i)+spacing+precision+1, name, spacing,'')
            i = i + 1;
        end
    end
    fprintf('\n')
    for j=1:size(Stats,1)-2
        StatsRow = Stats(j+2,:);
        fprintf('%-*s',CWs(1)+spacing,Stats{j+2,1})
        i = 2;
        while i <= length(valuesStats)
            value = StatsRow{i};
            statType = statTypes(i-1);
            if statType == 'b'
                fprintf('%*.*f%*s',CWs(i),precision+1, value, spacing,'')
                i = i + 1;
            elseif statType == 'm'
                fprintf('% *.*f%-3s% *.*f% *.*f%s', CWs(i)+spacing+precision+1,precision,value,StatsRow{i+1},CWs(i+2)+spacing+precision+1,precision,StatsRow{i+2},CWs(i+3)+spacing+precision+1,precision,StatsRow{i+3},' ')
                i = i + 4;
            elseif statType == 'q'
                fprintf('%*.*f%*s',CWs(i)+spacing+precision+1,precision, value, spacing,'')
                i = i + 1;
            end
        end
        fprintf('\n')
    end
        
  
    end
        
    Stats = [cell(2,size(Stats,2));Stats];
    Stats(2,1) = {'Statistics'};
    if Indx > size(Stats,2)
        StatsOut = cell(size(Stats,1), Indx);
        StatsOut(:,1:size(Stats,2)) = Stats;
    else
        ResultsOuttmp = cell(size(ResultsOut,1),size(Stats,2));
        ResultsOuttmp(:,1:size(ResultsOut,2)) = ResultsOut;
        ResultsOut = ResultsOuttmp;
        StatsOut = Stats;
    end

    ResultsOut = [ResultsOut;StatsOut];
        
end

if EstimOpt.Display ~= 0
        disp(' ')
        clocknote = clock;
        if isfield(Results,'EstimationSeconds')
            tocnote = Results.EstimationSeconds;
        else
            tocnote = toc;
        end
        [~,DayName] = weekday(now,'long');
        if isfinite(tocnote)
            disp(['Estimation completed on ' DayName ', ' num2str(clocknote(1)) '-' sprintf('%02.0f',clocknote(2)) '-' sprintf('%02.0f',clocknote(3)) ' at ' sprintf('%02.0f',clocknote(4)) ':' sprintf('%02.0f',clocknote(5)) ':' sprintf('%02.0f',clocknote(6))])
            disp(['Estimation took ' num2str(tocnote) ' seconds ('  num2str(floor(tocnote/(60*60))) ' hours ' num2str(floor(rem(tocnote,60*60)/60)) ' minutes ' num2str(rem(tocnote,60)) ' seconds).']);
        end
end 

% excel

if isfield(EstimOpt,'OutputDir') && ~isempty(EstimOpt.OutputDir)
    saveDir = EstimOpt.OutputDir;
else
    saveDir = pwd;
end

modelName = Head{1,1};
if isfield(EstimOpt,'OutputModelName') && ~isempty(EstimOpt.OutputModelName)
    modelName = char(string(EstimOpt.OutputModelName));
end

if isfield(EstimOpt,'OutputFilePrefix') && ~isempty(EstimOpt.OutputFilePrefix)
    fileBase = char(string(EstimOpt.OutputFilePrefix));
elseif isfield(EstimOpt,'ProjectName') && ~isempty(EstimOpt.ProjectName)
    projectName = char(string(EstimOpt.ProjectName));
    fileBase = [modelName '_results_' projectName];
else
    fileBase = [modelName '_results'];
end

fileBase = safeExcelFileBase(fileBase);
[fullSaveName,note] = writeResultsXlsx(EstimOpt,Results,ResultsOut,fileBase,saveDir);
if EstimOpt.Display ~= 0 && ~isempty(note)
    disp(note)
end

% the last lines of the output say where the results are
[fullSaveName,logFile] = printOutputLinks(fullSaveName,'',EstimOpt.Display ~= 0);

end

function fileBase = safeExcelFileBase(fileBase)
    fileBase = char(string(fileBase));

    % Remove line breaks and tabs.
    fileBase = regexprep(fileBase,'[\r\n\t]+',' ');

    % Replace Windows-forbidden filename characters and path separators.
    fileBase = regexprep(fileBase,'[<>:"/\\|?*]+',' - ');

    % Normalize whitespace.
    fileBase = regexprep(fileBase,'\s+',' ');
    fileBase = strtrim(fileBase);

    % Windows/Excel do not like filenames ending with dots or spaces.
    fileBase = regexprep(fileBase,'[\. ]+$','');

    if isempty(fileBase)
        fileBase = 'results';
    end

    % Keep names reasonably short for old Excel/COM path handling.
    maxLen = 150;
    if length(fileBase) > maxLen
        fileBase = strtrim(fileBase(1:maxLen));
        fileBase = regexprep(fileBase,'[\. ]+$','');
    end
end
