function test_R2_hybrid
% R2_hybrid (Ben-Akiva-Lerman pseudo-R2 of HMNL, HMXL and HLC) against plain
% loops over respondents, draws, choice tasks and classes: the three
% covariance structures of HMXL, covariates of the means per respondent and
% per choice task, scale covariates, WTP-space, unavailable alternatives and
% missing choice tasks.
try % R2_hybrid uses parfor: do not let it start a parallel pool here
    settings = parallel.Settings; previous = settings.Pool.AutoCreate;
    restore = onCleanup(@() setAutoCreate(settings,previous)); %#ok<NASGU>
    settings.Pool.AutoCreate = false;
catch
end

%% HMNL (type 0) and HMXL (type 2)
rng(3); NP = 5; NCT = 3; NAlt = 3; K = 3; L = 1; R = 12; D = 2; rows = NAlt*NCT;
d.Xa = randn(rows,K,NP);
d.Y = zeros(rows,NP);
for i = 1:NP, for t = 1:NCT, d.Y((t-1)*NAlt+randi(NAlt),i) = 1; end, end %#ok<ALIGN>
d.Xstr = randn(NP,D); d.E = randn(K+L,R*NP);
d.XmP = randn(1,NP); d.XmT = randn(rows,1,NP); d.Xs = 0.3*randn(rows*NP,1);
p.ba = [0.5;-0.8;0.3]; p.bm = [0.2;-0.1;0.15]; p.bl = [0.3;0.1;-0.2]; p.bstr = [0.4;-0.3];
p.bsX = 0.25; p.bsLV = -0.15;
bv = {[0.4;0.3;0.5],[0.4;0.1;-0.05;0.3;0.08;0.5],[0.4;0.1;-0.05;0.2;0.3;0.08;-0.25;0.5;0.15]}; % FullCov 0, 1, 2
% model, FullCov, Xm (0 none, 1 per respondent, 2 per task), Xs, ScaleLV, WTP-space, missing data
cases = [2 0 0 0 0 0 0; 2 1 1 1 1 0 0; 2 2 0 0 0 0 0; 2 2 1 1 1 0 1; 2 2 1 0 0 1 0; ...
    2 0 2 0 0 0 0; 2 1 2 1 1 0 1; 2 2 2 0 1 1 0; 2 2 2 1 0 0 1; ...
    0 0 0 0 0 0 0; 0 0 1 1 1 0 1; 0 0 2 0 0 1 0];
for c = 1:size(cases,1)
    k = cases(c,:); isMXL = k(1) == 2;
    Y = d.Y; Xa = d.Xa;
    if k(7) % respondent 1: last alternative of a task not available; respondent 3: first task missing
        t = find(Y((1:NCT)*NAlt,1) == 0,1); Y(t*NAlt,1) = NaN; Xa(t*NAlt,:,1) = NaN;
        Y(1:NAlt,3) = NaN; Xa(1:NAlt,:,3) = NaN;
    end
    o = struct('NP',NP,'NRep',R,'NAlt',NAlt,'NCT',NCT,'NVarA',K,'NLatent',L,'NVarStr',D,'FullCov',k(2), ...
        'NVarM',double(k(3) > 0),'mCT',double(k(3) == 2),'ScaleLV',k(5),'NVarS',k(4)+L*k(5), ...
        'Dist',[0 1 0],'WTP_space',0,'WTP_matrix',[]);
    if k(6), o.Dist = [0 0 1]; o.WTP_space = 1; o.WTP_matrix = [3 3]; end
    count = reshape(sum(~isnan(reshape(Y,NAlt,NCT,NP)),1),NCT,NP); missingCT = count == 0;
    o.NCTMiss = sum(~missingCT,1)'; o.NAltMiss = sum(count,1)'./o.NCTMiss;
    count(missingCT) = NAlt; o.NAltMissIndExp = repelem(count,NAlt,1);
    % the factor of [random parameters; latent variables] and the parameter vector
    F = zeros(K+L); F(K+1:end,K+1:end) = eye(L); B = p.ba;
    if isMXL
        v = bv{k(2)+1}; B = [B;v];
        if k(2) == 0, F(1:K,1:K) = diag(v);
        elseif k(2) == 1, T = zeros(K); T(tril(true(K))) = v; F(1:K,1:K) = T;
        else, mask = tril(true(K+L)); mask(end,end) = false; F(mask) = v; F(K+1:end,:) = F(K+1:end,:)/norm(F(K+1:end,:));
        end
    end
    Xm = zeros(0,NP); bm = zeros(K,0);
    if k(3) == 1, Xm = d.XmP; bm = p.bm; elseif k(3) == 2, Xm = d.XmT; bm = p.bm; end
    Xs = zeros(rows*NP,0); bsX = zeros(0,1); if k(4), Xs = d.Xs; bsX = p.bsX; end
    bsLV = zeros(0,1); if k(5), bsLV = p.bsLV; end
    B = [B;bm(:);p.bl;bsX;bsLV;p.bstr];
    % reference
    shock = F*d.E; if ~isMXL, shock(1:K,:) = 0; end
    LV = repelem((d.Xstr*p.bstr)',1,R)+shock(K+1:end,:); LV = (LV-mean(LV,2))./std(LV,0,2);
    prob = zeros(NP,1);
    for i = 1:NP
        for r = 1:R
            col = (i-1)*R+r; seq = 1;
            for t = 1:NCT
                row = (t-1)*NAlt+(1:NAlt); avail = ~isnan(Y(row,i));
                if ~any(avail), continue; end
                u = -Inf(NAlt,1);
                for j = row(avail)
                    b = p.ba+p.bl*LV(:,col)+shock(1:K,col);
                    if k(3) == 1, b = b+bm*Xm(:,i); elseif k(3) == 2, b = b+bm*Xm(j,:,i)'; end
                    b(o.Dist == 1) = exp(b(o.Dist == 1));
                    if k(6), b(1:2) = b(1:2)*b(3); end
                    if k(5), b = b*exp(bsLV*LV(:,col)); end
                    x = Xa(j,:,i); if k(4), x = x*exp(Xs((i-1)*rows+j)*bsX); end
                    u(j-row(1)+1) = x*b;
                end
                pr = exp(u-max(u)); pr = pr/sum(pr);
                seq = seq*pr(Y(row,i) == 1);
            end
            prob(i) = prob(i)+seq/R;
        end
    end
    ref = mean(prob.^(1./o.NCTMiss));
    missingInd = double(isnan(Y(:)));
    if isMXL
        R2 = R2_hybrid(Y,Xa,d.Xstr,[],Xm,Xs,missingInd,d.E,o,[B;0;0;0],2);
    else
        if k(3) < 2, Xm = Xm'; end % HMNL takes NP x NVarM
        R2 = R2_hybrid(Y,Xa,d.Xstr,[],Xm,Xs,missingInd,d.E(K+1:end,:),o,B,0);
    end
    assert(abs(R2-ref) < 1e-12,'%s',sprintf('R2_hybrid, type %d, FullCov %d, Xm %d, Xs %d, ScaleLV %d, WTP %d, missing %d: %.12f, reference %.12f.',k,R2,ref));
end

%% HLC (type 1)
rng(7); NP = 6; NCT = 4; NAlt = 3; K = 2; NClass = 2; NVarC = 2; L = 1; D = 2; R = 40;
Xa = randn(NAlt*NCT*NP,K); beta = [0.8 -0.4;-0.6 0.3];
Y = zeros(NAlt,NCT*NP); Y(sub2ind(size(Y),randi(NAlt,1,NCT*NP),1:NCT*NP)) = 1;
Xc = [ones(NP,1),randn(NP,1)]; Xstr = randn(NP,D); E = randn(L,R*NP);
bclass = [0.3;-0.5;0.7]; bstr = [0.4;-0.2];
o = struct('NP',NP,'NRep',R,'NAlt',NAlt,'NCT',NCT,'NVarA',K,'NLatent',L,'NVarStr',D,'NClass',NClass,'NVarC',NVarC,'WTP_space',0,'WTP_matrix',[]);
for missing = 0:1
    Yv = Y; Xv = Xa;
    if missing % respondent 1: last alternative of a task not available; respondent 3: first task missing
        t = find(Yv(NAlt,1:NCT) == 0,1); Yv(NAlt,t) = NaN; Xv(t*NAlt,:) = NaN;
        t = 2*NCT+1; Yv(:,t) = NaN; Xv((t-1)*NAlt+(1:NAlt),:) = NaN;
    end
    o.NCTMiss = NCT-sum(reshape(all(isnan(Yv),1),NCT,NP),1)';
    LV = repelem((Xstr*bstr)',1,R)+E; LV = (LV-mean(LV,2))./std(LV,0,2);
    prob = zeros(NP,1);
    for i = 1:NP
        seq = ones(1,NClass);
        for cl = 1:NClass
            for t = (i-1)*NCT+(1:NCT)
                avail = ~isnan(Yv(:,t));
                if ~any(avail), continue; end
                u = Xv((t-1)*NAlt+find(avail),:)*beta(:,cl); pr = exp(u-max(u)); pr = pr/sum(pr);
                seq(cl) = seq(cl)*pr(Yv(avail,t) == 1);
            end
        end
        for r = 1:R
            v = [Xc(i,:),LV(:,(i-1)*R+r)']*[reshape(bclass,NVarC+L,NClass-1),zeros(NVarC+L,1)];
            w = exp(v-max(v)); w = w/sum(w);
            prob(i) = prob(i)+w*seq'/R;
        end
    end
    ref = mean(prob.^(1./o.NCTMiss));
    YY = reshape(Yv(:,:,ones(NClass,1)),[NAlt,NCT*NP*NClass]);
    R2 = R2_hybrid(YY,Xv,Xstr,Xc,[],[],double(isnan(Yv(:))),E,o,[beta(:);bclass;bstr],1);
    assert(abs(R2-ref) < 1e-12,'R2_hybrid, HLC, missing data %d: %.12f, reference %.12f.',missing,R2,ref);
end

fprintf('R2_HYBRID_TESTS_PASS\n');
end

function setAutoCreate(settings,value)
settings.Pool.AutoCreate = value;
end
