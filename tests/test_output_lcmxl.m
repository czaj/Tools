function test_output_lcmxl
% genOutput_LCMXL prints for every coefficient of every class the label of its own
% distribution, the one that is in the returned table. Classes 2, 3, ... had the label
% of the first attribute in all rows of the screen output.
% The arguments are built as LCMXL builds them (three classes, four attributes, one
% covariate of the class probabilities); DCE is not needed.
work = tempname; mkdir(work); clean = onCleanup(@() rmdir(work,'s')); %#ok<NASGU>
NClass = 3; names = {'Alpha';'Beta';'Gamma';'Delta'};
labels = {'n','l','f','S';'l','n','S','f';'f','f','n','l'}; % classes in rows, attributes in columns
R = struct('Dist',[0 1 -1 2;1 0 2 -1;-1 -1 0 1],'stats',[-100;-120;.17;.4;1.2;1.3;400;100;10]);
E = struct('Display',1,'OutputDir',work,'OutputFilePrefix','lcmxl','SaveTxtOutput',0);
H = struct; N = struct; ST = {}; T = cell(3,2*NClass);
for i = 1:NClass
    k = sprintf('Class%d',i); T{1,i} = k; N.(k) = names;
    R.(k) = repmat([i+(1:4)'/10,zeros(4,1),.2*ones(4,1),.5*ones(4,1)],1,2); % means and standard deviations; p = 0.5: no stars
    H.(k) = {sprintf('Class %d',i),'Means';'','Std. Deviations';'lc','lc'};
    for j = 2:3
        kinds = {'','DetailsC','PClass'}; k = sprintf('%s%d',kinds{j},i); T(j,2*i-1:2*i) = {k,'NULL'}; ST{end+1} = k; %#ok<AGROW>
        N.(k) = {'Cons'}; R.(k) = [i/10,0,.2,.5]; H.(k) = {'',sprintf('Class %d',i);'lc','lc'};
    end
end
H.Class1(3,:) = {'tc','tc'}; H.Class3(3,:) = {'lb','lb'};
H.DetailsC1 = {'Probability model','Class 1';'lc','tc'}; H.PClass1 = {'Average class probabilities','Class 1';'lc','tc'};
head = {'LCMXL_d','in preference-space'}; tail = cell(14,2); tail(13:14,:) = repmat({'Estimation method','none'},2,1);
tic
[txt,out] = evalc('genOutput_LCMXL(E,R,head,tail,N,T,T,H,ST)');
lines = strtrim(splitlines(txt));
for d = 1:4
    row = out(strcmp(out(:,1),names{d}),:);
    assert(isequal(row([2 11 20]),labels(:,d)'),'Labels of %s in the returned table: %s.',names{d},strjoin(row([2 11 20]),' '));
    words = strsplit(lines{startsWith(lines,names{d})}); % name; label, 3 numbers of the mean, 3 of the standard deviation for each class
    assert(numel(words) == 1+7*NClass && isequal(words(2:7:end),labels(:,d)'),'Labels of %s on the screen: %s; in the returned table: %s.',names{d},strjoin(words(2:7:end),' '),strjoin(labels(:,d)',' '));
    assert(isequal(str2double(words(3:7:end)),(1:NClass)+d/10),'Coefficients of %s on the screen.',names{d});
end
% names given as strings
S = N; for k = fieldnames(N)', S.(k{1}) = string(N.(k{1})); end
[~,outS] = evalc('genOutput_LCMXL(E,R,head,tail,S,T,T,H,ST)'); assert(isequaln(outS,out),'Names given as strings.');
% names of any length are followed by a space: the headings of the lower blocks made the first column narrower than the names (Deltadeltadeltan)
for n = 6:3:24
    long = [names(1:3);{repmat('d',1,n)}]; for i = 1:NClass, N.(sprintf('Class%d',i)) = long; end
    lines = strtrim(splitlines(evalc('genOutput_LCMXL(E,R,head,tail,N,T,T,H,ST);')));
    for d = 1:4
        words = strsplit(lines{find(startsWith(lines,long{d}),1)});
        assert(numel(words) == 1+7*NClass && strcmp(words{1},long{d}),'A name of %d letters on the screen: %s',n,strjoin(words(1:2),' '));
    end
end
fprintf('OUTPUT_LCMXL_TESTS_PASS\n');
end
