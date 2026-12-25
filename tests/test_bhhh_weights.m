function test_bhhh_weights
% Weights in the BHHH matrix (bhhhHessian, dceHessDiagnostics): an observation with
% the weight 2 is the same as two observations. Reference: the data of a binary
% logit with every row repeated as often as its weight says.
rng(3); n = 400; X = [ones(n,1),randn(n,2)]; w = randi(3,n,1); b = [.2;-.7;.4];
y = double(rand(n,1) < 1./(1+exp(-X*b))); mu = 1./(1+exp(-X*b)); g = X.*(mu-y); r = repelem((1:n)',w);
H = bhhhHessian(w.*g,w); ref = g(r,:)'*g(r,:);
assert(max(max(abs(H./ref-1))) < 1e-12,'Weighted BHHH matrix: %s times the one of the repeated rows.',mat2str(H./ref,4));
assert(isequal(bhhhHessian(g,ones(n,1)),g'*g) && isequal(bhhhHessian(g,1),g'*g),'Without weights the matrix has changed.');
z = w; z(1:50) = 0; assert(isequal(size(bhhhHessian(z.*g,z)),[3 3]) && max(max(abs(bhhhHessian(z.*g,z)./bhhhHessian(w(51:end).*g(51:end,:),w(51:end))-1))) < 1e-12,'Observations with the weight 0.');
s = sqrt(diag(inv(H)))./sqrt(diag(inv((w.*g)'*(w.*g)))); assert(all(s > 1.3),'The test data do not show the difference to squared weights (%s).',mat2str(s',3));

% the ratio SE(BHHH)/SE(H) in the diagnostics, from the jacobian of the model and from the likelihood
curvature = @(X,mu,w) X'*(X.*(w.*mu.*(1-mu))); E = struct('HessEstFix',5,'NumGrad',0,'BActive',[1 1 1]);
A = curvature(X,mu,w); R = struct('hess',A,'ihess',inv(A),'g',zeros(3,1),'bhat',b); % the diagnostics of the weighted data ...
B = curvature(X(r,:),mu(r),1); Q = struct('hess',B,'ihess',inv(B),'g',zeros(3,1),'bhat',b); % ... and of the repeated rows
D0 = dceHessDiagnostics(Q,E,1,'unit',@(b) deal([],g(r,:)));
D1 = dceHessDiagnostics(R,E,w,'unit',@(b) deal([],g)); R.jacobian = w.*g; D2 = dceHessDiagnostics(R,E,w,'unit');
assert(abs(D1.MedianSERatioBHHH/D0.MedianSERatioBHHH-1) < 1e-10 && abs(D2.MedianSERatioBHHH/D0.MedianSERatioBHHH-1) < 1e-10,'SE(BHHH)/SE(H) with weights %.4f and %.4f, with repeated rows %.4f.',D1.MedianSERatioBHHH,D2.MedianSERatioBHHH,D0.MedianSERatioBHHH);
fprintf('BHHH_WEIGHTS_TESTS_PASSED\n');
end
