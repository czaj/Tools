function test_hessian_inference
% When are standard errors valid? hessianInverse(H,label,true), hessianDiagnostics
% and dceHessDiagnostics on Hessians of a multinomial logit that are finite
% differences of its gradient, taken as fminunc does (HessEstFix = 0 in DCE) and
% as hessianFromGradient does (HessEstFix = 5); DCE is not needed.
% - Parameters that are not identified never get valid standard errors: the
%   eigenvalue that should be 0 is noise of either sign, and with a plain test
%   for positive curvature about half of such models passed.
% - Identified models are accepted in any units of the variables, and with nearly
%   collinear variables (a constant and the year of the survey).
state = warning; restore = onCleanup(@() warning(state)); %#ok<NASGU>
ids = {'hessianInverse:InvalidInference','hessianInverse:IllConditioned'}; for i = 1:2, warning('off',ids{i}); end
J = 3; N = 600; missed = 0; flagged = 0;
for seed = 1:10
    rng(seed); asc = repmat(eye(J),N,1); q = double(rand(N*J,1) < .5); p = randi(5,N*J,1); level = randi(3,N*J,1); year = repelem(randi([2018 2020],N,1),J,1); age = repelem(20+50*rand(N,1),J,1);
    [~,c] = max(reshape([asc(:,1:2),q,p]*[.3;-.2;.7;-.35],J,N)-log(-log(rand(J,N))),[],1); y = reshape((1:J)' == c,[],1);
    % not identified: a constant for every alternative, dummies for all levels, the same variable in two units, a characteristic of the respondent
    for X = {[asc,q,p],[asc(:,1:2),double(level == 1:3),p],[asc(:,1:2),q,p,4.3127*p],[asc(:,1:2),q,p,age]}
        for method = [0 5]
            [b,H,S] = fit(X{1},y,J,method); [iH,info] = hessianInverse(H,'unit',true); D = hessianDiagnostics(H,iH,sum(S,1)',S,ones(numel(b),1),'unit');
            missed = missed + (info.ValidInference && ~isequal(D.Identified,false));
            assert(info.ValidInference == all(isfinite(iH(:))) && (D.NNonFiniteSE == numel(b)) == ~(info.ValidInference && isequal(D.Identified,true)),'Flags and standard errors disagree.');
        end
    end
    % identified, the last two with nearly collinear variables: right standard errors, not refused
    for X = {[asc(:,1:2),q,p],[asc(:,1:2),q,p,q+1e-3*randn(N*J,1)],[asc(:,3),asc(:,3).*year,q,p]}
        for method = [0 5]
            [b,H,S,ref] = fit(X{1},y,J,method); [iH,info] = hessianInverse(H,'unit',true); D = hessianDiagnostics(H,iH,sum(S,1)',S,ones(numel(b),1),'unit');
            flagged = flagged + ~(info.ValidInference && isequal(D.Identified,true) && D.NNonFiniteSE == 0 && max(abs(sqrt(diag(iH))./ref-1)) < .05);
        end
    end
end
assert(missed == 0,'%d of 80 Hessians of models that are not identified passed as valid.',missed);
assert(flagged == 0,'%d of 60 identified models were refused, or their standard errors are wrong.',flagged);

% ... also with the exact Hessian and with the outer product of the scores, where rounding leaves a curvature of about 1e-28 for a variable without effect
for X = {[asc,q,p],[asc(:,1:2),q,p,age],[asc(:,1:2),q,p,1e3*age]}
    [~,~,S,~,H] = fit(X{1},y,J,5); [~,a] = hessianInverse(H,'unit',true); [~,c] = hessianInverse(S'*S,'unit',true); assert(~a.ValidInference && ~c.ValidInference,'Exact Hessian of a model that is not identified.');
end

% the units of the variables do not matter: 1e-4 to 1e4, with the exact Hessian
X = [asc(:,1:2),q,p]; [b,~,S,ref,H] = fit(X,y,J,5); g = sum(S,1)'+.1; iH = hessianInverse(H,'unit',true); [R,~] = chol((H+H')/2); C = R\(R'\eye(4));
assert(isequal(iH,(C+C')/2),'The covariance matrix of an ordinary model has changed.');
D = hessianDiagnostics(H,iH,g,S,ones(4,1),'unit');
for units = [1e4 1 1e-4 1;1e-4 1e4 1 1e4;1 1e-4 1e4 1e-3]'
    Hu = (units*units').*H; [iH,info] = hessianInverse(Hu,'unit',true); assert(info.ValidInference && max(abs(sqrt(diag(iH)).*units./ref-1)) < 1e-8,'Units %s: standard errors.',mat2str(units'));
    Du = hessianDiagnostics(Hu,iH,units.*g,units'.*S,ones(4,1),'unit');
    assert(Du.NNonFiniteSE == 0 && isequal(Du.Identified,true) && Du.MinEigHessian > 0 && abs(Du.MedianSERatioBHHH/D.MedianSERatioBHHH-1) < 1e-8 && abs(Du.MaxNewtonStepSE/D.MaxNewtonStepSE-1) < 1e-8,'Units %s: diagnostics.',mat2str(units'));
end

% noise that is large enough to pass for curvature: the scores show that it is not, and the message names the parameters
[b,~,S,~,H] = fit([asc,q,p],y,J,5); v = [1;1;1;0;0]; H = H+2e-7*H(1,1)*(v*v'); [iH,info] = hessianInverse(H,'unit',true); assert(info.ValidInference && info.isIllConditioned);
lastwarn(''); [D,Rows] = hessianDiagnostics(H,iH,zeros(5,1),S,ones(5,1),'unit'); [txt,id] = lastwarn;
assert(isequal(D.Identified,false) && D.NNonFiniteSE == 5 && strcmp(Rows{5,2},'5') && strcmp(id,ids{1}) && contains(txt,'the parameters 1, 2, 3:'),'%s: %s',id,txt);
D = hessianDiagnostics(H,iH,zeros(5,1),[],ones(5,1),'unit'); assert(isnan(D.Identified) && D.NNonFiniteSE == 0); % nothing to compare with
D = hessianDiagnostics(H,iH,zeros(5,1),'reason',ones(5,1),'unit'); assert(isnan(D.Identified) && strcmp(D.Note,'reason'));
% a large curvature is one also where all scores happen to be 0: log(sigma) of a linear equation for an indicator with 50% ones
e = repmat([1;-1],100,1); D = hessianDiagnostics(diag([200 400]),diag(1./[200 400]),[0;0],[e,1-e.^2],[1;1],'unit'); assert(isequal(D.Identified,true));

% dceHessDiagnostics: free parameters that the model reports without a standard error (BLimit), a parameter fixed by the user
X = [asc(:,1:2),q,p]; [b,H,S] = fit(X,y,J,5); r = struct('hess',H,'ihess',zeros(6),'g',zeros(6,1),'jacobian',[S,zeros(N,2)],'bhat',[b;0;0]); r.ihess(1:4,1:4) = hessianInverse(H,'unit',true);
E = struct('HessEstFix',5,'NumGrad',0,'BActive',[1 1 1 1 0 0],'BLimit',[0 0 0 0 1 0]);
[D,Rows] = dceHessDiagnostics(r,E,1,'unit'); assert(D.NNonFiniteSE == 1 && D.NFree == 5 && strcmp(Rows{strcmp(Rows(:,1),'Parameters without SE'),2},'1') && abs(D.MedianSERatioBHHH-1) < .2,'BLimit: %d parameters without a standard error, %d free.',D.NNonFiniteSE,D.NFree);
[D,Rows] = dceHessDiagnostics(r,rmfield(E,'BLimit'),1,'unit'); assert(D.NNonFiniteSE == 0 && D.NFree == 4 && strcmp(Rows{5,2},'0'));
% ... and an optimizer that was given J'*J as the Hessian: BHHH is not compared with itself
E.HessEstFix = 0; r.hess = S'*S; r.ihess(1:4,1:4) = hessianInverse(r.hess,'unit',true); [D,Rows] = dceHessDiagnostics(r,E,1,'unit');
assert(isnan(D.MedianSERatioBHHH) && startsWith(Rows{1,2},'not applicable') && D.NNonFiniteSE == 1,'J''*J from the optimizer: %s',Rows{1,2});
r.hess = H; r.ihess(1:4,1:4) = hessianInverse(H,'unit',true); D = dceHessDiagnostics(r,E,1,'unit'); assert(abs(D.MedianSERatioBHHH-1) < .2);

fprintf('HESSIAN_INFERENCE_TESTS_PASS\n');
end

function [b,H,S,ref,He] = fit(X,y,J,method)
% estimates by Newton's method, the Hessian by finite differences, scores, exact standard errors and the exact Hessian
b = zeros(size(X,2),1); s = max(abs(X),[],1)';
for i = 1:30
    [S,M] = logit(b,X,y,J); step = pinv(M./s')*(pinv((M./s')')*(sum(S,1)'./s)); b = b-step./s;
    if max(abs(step)) < 1e-10, break, end
end
[S,M] = logit(b,X,y,J); f = @(b) sum(logit(b,X,y,J),1)';
if method == 5
    H = hessianFromGradient(f,b);
else % as fminunc
    h = sqrt(eps)*max(abs(b),1).*(1-2*(b < 0)); H = zeros(numel(b)); g = f(b);
    for k = 1:numel(b), d = b; d(k) = d(k)+h(k); H(:,k) = (f(d)-g)/h(k); end
    H = (H+H')/2;
end
c = sqrt(sum(M.^2,1)); [~,R] = qr(M./c,0); ref = NaN(numel(b),1);
if rcond(R) > 1e-7, ref = sqrt(sum(inv(R).^2,2))./c'; end
He = M'*M;
end

function [S,M] = logit(b,X,y,J)
% scores of the negative log-likelihood (one row for each choice) and a matrix whose cross product is the Hessian
n = size(X,1)/J; k = size(X,2); V = reshape(X*b,J,n); P = exp(V-max(V,[],1)); P = P./sum(P,1);
A = reshape(X,J,n,k); A = A-sum(P.*A,1); M = reshape(sqrt(P).*A,J*n,k); A = reshape(A,J*n,k); S = -A(y,:);
end
