function test_separation
% checkDCESeparation: parameters that are not identified because the
% differences between the alternatives are linearly dependent (they pass the
% rank test of the design itself), separation found by the linear programs, in
% the choices and in indicators of several levels, all categories in Xstr, and
% the names of the attributes in every form.
rng(7); NP = 60; NCT = 4; NAlt = 3; N = NP*NCT*NAlt;
E = struct('NP',NP,'NCT',NCT,'NAlt',NAlt,'Display',0);
x = [randi([0 1],N,1),randn(N,1),5*randi([1 6],N,1)];
[~,c] = max(reshape(x*[.5;.7;-.1],NAlt,[])-log(-log(rand(NAlt,NP*NCT))),[],1);
Y = double((1:NAlt)' == c); Y = Y(:);
I = struct('Y',Y,'Xa',x);

% an identified design, also with covariates of the means and with unavailable alternatives
male = repelem(randi([0 1],NP,1),NCT*NAlt,1);
D = checkDCESeparation(I,E); assert(D.NMessages == 0,'Identified design: %s',strjoin(D.Messages',' | '));
J = I; J.Xm = male; D = checkDCESeparation(J,E); assert(D.NMessages == 0,'Identified design with Xm: %s',strjoin(D.Messages',' | '));
gone = Y == 0 & repmat([0;0;1],NP*NCT,1) & rand(N,1) < 0.3;
J = I; J.Y(gone) = NaN; J.Xa(gone,:) = NaN; J.MissingInd = double(gone);
D = checkDCESeparation(J,E); assert(D.NMessages == 0,'Unavailable alternatives: %s',strjoin(D.Messages',' | '));

% a constant for every alternative, dummies for all levels, a characteristic of the respondent, all categories in Xm
J = I; J.Xa = [repmat(eye(NAlt),NP*NCT,1),x]; D = checkDCESeparation(J,E);
assert(D.NMessages == 1 && contains(D.Messages{1},'rank 5 for 6 parameters') && endsWith(D.Messages{1},'Linearly dependent: Xa1, Xa2, Xa3.'),'Constants for all alternatives: %s',strjoin(D.Messages',' | '));
level = randi(3,N,1); J.Xa = [x(:,2:3),double(level == 1:3)]; D = checkDCESeparation(J,E);
assert(D.NMessages == 1 && contains(D.Messages{1},'rank 4 for 5 parameters') && endsWith(D.Messages{1},'Linearly dependent: Xa3, Xa4, Xa5.'),'Dummies for all levels: %s',strjoin(D.Messages',' | '));
J.Xa = [x,repelem(randn(NP,1),NCT*NAlt,1)]; D = checkDCESeparation(J,E);
assert(D.NMessages == 1 && contains(D.Messages{1},'"Xa4" does not differ between the alternatives'),'Characteristic of the respondent: %s',strjoin(D.Messages',' | '));
J = I; J.Xm = [male,1-male]; D = checkDCESeparation(J,E);
assert(D.NMessages == 1 && contains(D.Messages{1},'rank 6 for 9 parameters'),'All categories in Xm: %s',strjoin(D.Messages',' | '));

% separation
J = I; J.Xa(:,2) = Y.*(1+rand(N,1)); D = checkDCESeparation(J,E);
assert(any(contains(D.Messages,'Complete linear separation')));
J = I; J.Xa(:,1) = 0; k = find(Y == 1); J.Xa(k(1:20),1) = 1; D = checkDCESeparation(J,E);
assert(any(contains(D.Messages,'Quasi linear separation')));

% indicators of several ordered levels (one row for each respondent): the slopes are common to all thresholds,
% so a group in which nobody has the rare lowest level separates nothing; a group that always has the highest does
n = 300; rng(3); Xe = [randn(n,1),double(rand(n,2) < [.5 .12])]; z = Xe*[.25;-.2;.1]+randn(n,1);
item = 1+sum(z > quantile(z,[.03 .15 .45 .80]),2); town = Xe(:,3) == 1; item(town & item == 1) = 2;
J = struct('Y',repmat([1;0],n,1),'Xmea',item,'Xmea_exp',Xe); E1 = struct('NP',n,'NCT',1,'NAlt',2,'Display',0);
D = checkDCESeparation(J,E1); assert(D.NMessages == 0,'Ordered indicator: %s',strjoin(D.Messages',' | '));
J.Xmea(town) = 5; D = checkDCESeparation(J,E1); assert(sum(contains(D.Messages,'linear separation in Xmea_exp -> measurement Xmea1 ')) == 1 && contains(D.Messages{end},'XmeaExp3=+1'),'A group with the highest level only: %s',strjoin(D.Messages',' | '));
J.Xmea = double(z > 0); J.Xmea(town) = 1; D = checkDCESeparation(J,E1); assert(any(contains(D.Messages,'linear separation in Xmea_exp -> measurement Xmea1, threshold 0')),'Two levels: %s',strjoin(D.Messages',' | '));
J.Xmea = item; E1.MeaSpecMatrix = 1; D = checkDCESeparation(J,E1); assert(any(contains(D.Messages,'measurement Xmea1, threshold 1')),'Multinomial logit has slopes for every category: %s',strjoin(D.Messages',' | '));

% all categories of a covariate in Xstr: with the constant implied by the latent variable of mean 0 they are dependent
J = struct('Y',repmat([1;0],n,1),'Xstr',[Xe(:,2),1-Xe(:,2)]); E1 = struct('NP',n,'NCT',1,'NAlt',2,'Display',0);
D = checkDCESeparation(J,E1); assert(D.NMessages == 1 && startsWith(D.Messages{1},'Xstr design is rank deficient'),'All categories in Xstr: %s',strjoin(D.Messages',' | '));
J.Xstr = Xe; D = checkDCESeparation(J,E1); assert(D.NMessages == 0,'Identified Xstr: %s',strjoin(D.Messages',' | '));

% names as a cell array, string array or char array, a column or a row, with Xm; printed as text
for names = {{'a';'b';'c'},{'a','b','c'},["a";"b";"c"],["a","b","c"],['a';'b';'c']}
    E1 = E; E1.NamesA = names{1}; J = I; J.Xm = male; J.Xa(:,3) = 1; D = checkDCESeparation(J,E1);
    assert(any(contains(D.Messages,'"c" does not differ')) && any(contains(D.Messages,'"c * Xm1" does not differ')),'Names of class %s, size %s.',class(names{1}),mat2str(size(names{1})));
end
E1 = E; E1.Display = 1; E1.NamesA = {'50%d','b\n','c'}; J = I; J.Xa(:,1) = 1;
txt = evalc('checkDCESeparation(J,E1);');
assert(contains(txt,'"50%d" does not differ between the alternatives of any choice task'));

fprintf('SEPARATION_TESTS_PASS\n');
end
