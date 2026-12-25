function test_output_statistics
% genOutput with a table of statistics below the footer (only LML has one). The
% sheets Word 2dp and Word 4dp hold the estimates and nothing else: with three or
% more groups of columns the table of statistics continued the columns of the
% estimates, and its p-values and quantiles were taken for estimates and
% standard errors. Names of the attributes given as strings stopped the function.
% The arguments are built as LML builds them; DCE is not needed.
work = tempname; mkdir(work); clean = onCleanup(@() rmdir(work,'s')); %#ok<NASGU>
names = {'Quality';'Access';'-Cost'}; K = 3; T = {'Details'};
head = {'LML_d','in preference-space'}; tail = cell(18,2); tail{2,1} = 'Model diagnostics'; tail(3:11,1) = {'LL at convergence'}; tail(3:11,2) = num2cell(1:9);
tail(13:18,1) = {'Estimation method'}; tail(13:18,2) = {'none'};
S = struct('Bounds',[-3 3;-3 3;.05 4],'Mean',[[.4;.3;1.2],zeros(K,1),[.1;.2;.3],[.0001;.13;.0001]],'Sd',[[.7;.6;.5],zeros(K,1),[.1;.1;.4],[.0001;.0001;.2]],'Quantile',(1:K)'+(1:7)/10);
types = ['bb',repmat('m',1,8),repmat('q',1,7)];
for G = 2:5 % groups of columns (EstimOpt.NOrder of LML, more with correlations)
    rng(G); b = randn(K,G); s = .1+rand(K,G); p = pv(b,s); D = zeros(K,4*G); D(:,1:4:end) = b; D(:,3:4:end) = s; D(:,4:4:end) = p;
    R = struct('Details',D,'Dist',[0 0 1],'stats',(1:9)','EstimationSeconds',1);
    H = struct('Details',{[compose('Segment %d',(1:G)');{'tb'}]},'StatisticsQ',{compose('q%d',1:7)});
    E = struct('Display',1,'NOrder',G,'OutputDir',work,'OutputFilePrefix',sprintf('lml%d',G),'SaveTxtOutput',0,'StatTypes',types,'NamesA',{names});
    [~,out,file] = evalc('genOutput(E,R,head,tail,struct(''Details'',{names}),T,T,H,{},''lml'',S)');
    stars = {'','*','**','***'}; expected = cell(K,G);
    for i = 1:K*G, expected{i} = sprintf('%.4f%s\n(%.4f)',b(i),stars{1+(p(i) <= .1)+(p(i) <= .05)+(p(i) <= .01)},s(i)); end
    words = readcell(file,'Sheet','Word 4dp');
    assert(isequal(words(:),expected(:)),'%d groups of columns: %d cells in the sheet Word 4dp for %d estimates.',G,numel(words),K*G);
    assert(size(readcell(file,'Sheet','Word 2dp'),1) == K*G && any(strcmp(out(:,1),'Statistics')),'%d groups of columns: sheet Word 2dp, table of statistics.',G);
end
% no standard errors: nothing for the Word sheets, although the statistics below the footer are numbers
R.Details(:,3:4:end) = NaN; R.Details(:,4:4:end) = NaN; [~,~,file] = evalc('genOutput(E,R,head,tail,struct(''Details'',{names}),T,T,H,{},''lml'',S)');
assert(~any(contains(cellstr(sheetnames(file)),'Word')),'Word sheets for a table without standard errors.');
% names given as strings after the DataClean function
R.Details = D; E.NamesA = string(names);
[~,outS] = evalc('genOutput(E,R,head,tail,struct(''Details'',string(names)),T,T,H,{},''lml'',S)'); assert(isequaln(outS,out),'Names given as strings.');
fprintf('OUTPUT_STATISTICS_TESTS_PASS\n');
end
