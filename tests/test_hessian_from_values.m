function test_hessian_from_values
% hessianFromValues, the Hessian for models without an analytical gradient, against the
% analytical Hessian of a logit: variables in units from 1e-4 to 1e6 (with the steps of
% fminunc the standard errors are wrong there), held parameters, a parameter without any
% effect, one whose effect is below the rounding errors, points that are not finite, a model
% that is only weakly identified, the rounding errors of a large sample, and what happens when
% the Hessian is not positive definite.
rng(5); n = 1500; X = [ones(n,1),randn(n,3)]; b = [.3;-.8;.5;.2]; y = rand(n,1) < 1./(1+exp(-X*b)); count = 0;
b = b+[.004;-.006;.005;.003]; worst = [0 0]; f = @(b,X) sum(log(1+exp(-(2*y-1).*(X*b)))); exact = @(b,X) X'*(X.*(1./(1+exp(-X*b)).*(1-1./(1+exp(-X*b)))));
for units = {[1 1 1 1],[1 1e2 1e4 1e6],[1e-2 1e-4 1 1e5]}
    Z = X.*units{1}; c = b./units{1}'; H = hessianFromValues(@(b) counted(f(b,Z)),c); se = sqrt(diag(inv(H))); right = sqrt(diag(inv(exact(c,Z))));
    worst(1) = max(worst(1),max(abs(se./right-1))); h = eps^(1/4)*max(abs(c),1); plain = zeros(4); e = diag(h); % the steps of fminunc
    for i = 1:4, for j = 1:4, plain(i,j) = (f(c+e(:,i)+e(:,j),Z)-f(c+e(:,i),Z)-f(c+e(:,j),Z)+f(c,Z))/(h(i)*h(j)); end, end
    worst(2) = max(worst(2),max(abs(sqrt(abs(diag(inv(plain))))./right-1)));
end
assert(worst(1) < 1e-3,'Standard errors from the values differ by %.2g from the analytical ones.',worst(1));
assert(worst(2) > .01,'The test has no variable in large units: with the steps of fminunc the standard errors differ by %.2g only.',worst(2));
assert(count <= 3*(1+4*6+4*3),'%d evaluations for three models with 4 parameters.',count);

% held parameters, parameters without effect
g = @(b) f(b(1:4),X)+1e-14*b(5)^2; c = [b;0;7]; H = hessianFromValues(g,c,[1 0 1 1 1 1]); K = exact(b,X); K = K([1 3 4],[1 3 4]);
assert(isequal(find(any(H))',[1;3;4]') || isequal(find(any(H)),[1 3 4]),'Rows with entries: %s.',mat2str(find(any(H)))); assert(max(abs(H([1 3 4],[1 3 4])./K-1),[],'all') < .02 && issymmetric(H),'With held parameters: %s.',mat2str(H,4));

% a limit close to the solution: the steps stay inside
g = @(x) (x(1)-1)^2*50+(x(2)-2)^2*200+limit(x(1),1.004); H = hessianFromValues(g,[1;2]); assert(max(abs(H-diag([100 400])),[],'all') < 1e-3,'Next to a limit: %s.',mat2str(H,6));

% weakly identified (eigenvalues 2 and 0.0018) and far from a quadratic function: with steps of 2 percent the standard errors were 34 percent off
g = @(x) cosh(2*(x(1)+x(2)))/4+.00045*(x(1)-x(2))^2; [H,used] = hessianFromValues(g,[0;0]); right = sqrt(diag(inv([1.0009 .9991;.9991 1.0009]))); gap = max(abs(sqrt(diag(inv(H)))./right-1));
assert(used == 5 && gap < .02,'Weakly identified: used %d, standard errors off by %.2g.',used,gap);

% rounding errors of a large sample (a log-likelihood of a million): a model that is not identified is not taken for a saddle
far = 0; for i = 1:40, [text,H,used] = evalc('hessianFromValues(@(x) 1e6+(x(1)+x(2))^2+x(3)^2,[i/7;-i/7;0])'); assert(used == 5 && isempty(text),'Large sample, not identified: used %d, "%s".',used,text); far = max(far,max(abs(H-[2 2 0;2 2 0;0 0 2]),[],'all')); end
assert(far < 3e-6,'Large sample: the Hessian is off by %.2g.',far);

% not positive definite: hessian.m instead, with a message, or not
g = @(x) x(1)^2-x(2)^2+x(1)*x(2)/4; [text,H,used] = evalc('hessianFromValues(g,[0;0])'); [silent,Q,kept] = evalc('hessianFromValues(g,[0;0],[1 1],false)');
assert(used == 3 && contains(text,'Changing EstimOpt.HessEstFix from 5 to 3') && kept == 5 && ~contains(silent,'Changing') && max(abs([H Q]-[2 .25 2 .25;.25 -2 .25 -2]),[],'all') < 1e-6,'A saddle: used %d and %d, "%s".',used,kept,text);
[text,H,used] = evalc('hessianFromValues(@(x) (x(1)+x(2))^2+x(3)^2,[1;-1;0])'); assert(used == 5 && isempty(text) && abs(min(eig(H))) < 1e-6,'Not identified: used %d, eigenvalues %s.',used,mat2str(eig(H)',3));
[~,H,used] = evalc('hessianFromValues(@(b) f(b,X),b)'); assert(used == 5 && all(eig(H) > 0),'A proper maximum: used %d.',used);
fprintf('HESSIAN_FROM_VALUES_TESTS_PASSED (largest relative error of a standard error %.1e, with the steps of fminunc %.1e)\n',worst);

    function v = counted(v), count = count+1; end
end

function v = limit(x,most)
v = 0; if x > most, v = Inf; end
end
