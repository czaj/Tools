function test_hessian_from_gradient
% hessianFromGradient (HessEstFix = 5, the default of the models): the standard
% errors do not depend on the units of the variables. The reference is the
% analytical Hessian of a binary logit and of a Poisson model.
rng(1); n = 500; x = rand(n,1); z = randn(n,1); v = 0.5-1.2*x+0.3*z;
y = {double(rand(n,1) < 1./(1+exp(-v))),sum(rand(n,200) < exp(v)/200,2)}; worst = 0;
for unit = 10.^(-3:9)
    X = [ones(n,1),x*unit,z]; D = [1;1/unit;1];
    for m = 1:2
        if m == 1, mu = @(b) 1./(1+exp(-X*b)); curvature = @(b) mu(b).*(1-mu(b)); else, mu = @(b) exp(X*b); curvature = mu; end
        b = [.5;-1.2/unit;.3]; for i = 1:30, H = X'*(X.*curvature(b)); b = b-D.*((D.*H.*D')\(D.*(X'*(mu(b)-y{m})))); end % Newton steps in units of 1
        H = X'*(X.*curvature(b)); se = sqrt(diag(inv(D.*H.*D'))); calls = 0;
        G = hessianFromGradient(@gradient,b); ratio = sqrt(diag(inv(D.*G.*D')))./se;
        worst = max(worst,max(abs(ratio-1)));
        assert(max(abs(ratio-1)) < 2e-6,'Unit %g, model %d: standard errors %s times the right ones.',unit,m,mat2str(ratio',6));
        if unit <= 1 % the step of variables of ordinary size is the one it always was, with two gradients for each parameter
            assert(calls == 6 && isequal(G,plain(@gradient,b)),'Unit %g, model %d: the Hessian of an ordinary model has changed (%d gradients).',unit,m,calls);
        end
    end
end
% a parameter that is held, one without effect (no curvature), one with a negative curvature: no search for another step
calls = 0; f = @(b) counted([2*b(1);0;-3*b(3);5*b(4)]); H = hessianFromGradient(f,[1;2;3;4],[1 1 1 0]);
assert(calls == 6 && max(max(abs(H-diag([2 0 -3 0])))) < 1e-8,'Parameters without curvature or held: %d gradients, %s.',calls,mat2str(H,3));
fprintf('HESSIAN_FROM_GRADIENT_TESTS_PASSED (largest relative error of a standard error %.1e)\n',worst);

    function g = gradient(b), calls = calls+1; g = X'*(mu(b)-y{m}); end
    function g = counted(g), calls = calls+1; end
end

function H = plain(g,b)
H = zeros(numel(b));
for j = 1:numel(b), s = eps^(1/3)*max(abs(b(j)),1); p = b; q = b; p(j) = b(j)+s; q(j) = b(j)-s; H(:,j) = (g(p)-g(q))/(p(j)-q(j)); end
H = (H+H')/2;
end
