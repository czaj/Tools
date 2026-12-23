function test_dceQuasiDraws
E=dceSimulationDefaults(struct('NP',3));
assert(E.Draws==6 && E.NRep==1024 && E.HaltonSkip==0 && E.HaltonLeap==0 && strcmp(E.SobolLayout,'respondent'));
E.NRep=32;E.Seed1=317;before=rng;U=dceQuasiDraws(E,4);assert(isequal(before,rng));
E.NRep=64;V=dceQuasiDraws(E,4);
for n=1:3
    u=U((n-1)*32+(1:32),:);assert(isequal(u,V((n-1)*64+(1:32),:)));
    for j=1:4,assert(all(histcounts(u(:,j),(0:32)/32)==1));end
end
assert(~isequal(U(1:32,:),U(33:64,:)));
assert(isequal(dceQuasiDraws(E,4,[3 1]),[V(129:192,:);V(1:64,:)]));
E.NP=4;W=dceQuasiDraws(E,4);assert(isequal(V,W(1:192,:)));
E.Seed1=318;assert(~isequal(W,dceQuasiDraws(E,4)));
E.NRep=1000;explicit=dceSimulationDefaults(E);assert(explicit.NRep==1000);
assert(isequal(size(dceQuasiDraws(E,2)),[4000 2]));
for type=[3 4 5 6]
    e=struct('NP',3,'NRep',16,'Draws',type,'Seed1',17,'HaltonSkip',1,'HaltonLeap',0,'SobolLayout','global');
    rng(e.Seed1);
    if type<5,h=haltonset(3,'Skip',1);else,h=sobolset(3,'Skip',1);end
    if type==4,h=scramble(h,'RR2');elseif type==6,h=scramble(h,'MatousekAffineOwen');end
    old=net(h,48);assert(isequal(old,dceQuasiDraws(e,3)));
    assert(isequal(old(17:32,:),dceQuasiDraws(e,3,2)));
end
E.Draws=5;E.NRep=32;E.HaltonSkip=0;
U=dceQuasiDraws(E,3);assert(all(U>0 & U<1,'all') && all(isfinite(norminv(U)),'all'));
assert(isequal(U(1:32,:),U(33:64,:)) && U(1,1)==eps/2);
E=dceSimulationDefaults(struct('Draws',3));assert(E.NRep==1000 && E.HaltonSkip==1 && E.HaltonShift==0);
% Randomized Halton: a seeded shift per dimension, modulo 1; the global stream is untouched.
for type=[3 4]
    e=struct('NP',5,'NRep',40,'Draws',type,'Seed1',101,'HaltonSkip',15,'HaltonLeap',0);
    plain=dceQuasiDraws(e,6);e.HaltonShift=1;
    before=rng;S=dceQuasiDraws(e,6);
    s=rand(RandStream('mrg32k3a','Seed',101),1,6);
    expected=mod(plain+s,1);expected(expected==0)=eps/2;
    assert(max(abs(S-expected),[],'all')<1e-15 && ~isequal(S,plain));
    assert(isequal(S,dceQuasiDraws(e,6)) && isequal(S(81:120,:),dceQuasiDraws(e,6,3)));
    e.Seed1=102;T=dceQuasiDraws(e,6);assert(~isequal(S,T));
    d=T-S;d=mod(d,1);assert(max(abs(d-d(1,:)),[],'all')<1e-12);   % same net, other shift
    rng(before);
end
e=struct('NP',2,'NRep',8,'Draws',6,'Seed1',5,'HaltonShift',1);
e0=e;e0.HaltonShift=0;assert(isequal(dceQuasiDraws(e,3),dceQuasiDraws(e0,3)));   % Sobol unaffected
fprintf('QMC_HALTON_SHIFT_TESTS_PASS\n');
% MLHS (Draws = 7): one point per stratum, one shift per respondent and
% dimension, respondent substreams, seed-dependent, global stream untouched.
e=struct('NP',6,'NRep',50,'Draws',7,'Seed1',2027);
before=rng;rand(3,1);mid=rng;M=dceQuasiDraws(e,4);assert(isequal(rng,mid));rng(before);
assert(isequal(size(M),[300 4]) && all(M>0 & M<1,'all'));
for n=1:6
    m=M((n-1)*50+(1:50),:);
    for j=1:4
        k=floor(m(:,j)*50);assert(isequal(sort(k)',0:49));
        off=m(:,j)*50-k;assert(max(abs(off-off(1)))<1e-12);
    end
end
assert(~isequal(M(1:50,:),M(51:100,:)) && ~issorted(M(1:50,1)));
assert(isequal(M,dceQuasiDraws(e,4)) && isequal(M(151:200,:),dceQuasiDraws(e,4,4)));
assert(isequal(dceQuasiDraws(e,4,[5 2]),[M(201:250,:);M(51:100,:)]));
e2=e;e2.NP=9;W=dceQuasiDraws(e2,4);assert(isequal(W(1:300,:),M));
e2=e;e2.Seed1=2028;assert(~isequal(M,dceQuasiDraws(e2,4)));
e2=e;e2.HaltonShift=1;e2.HaltonSkip=15;assert(isequal(M,dceQuasiDraws(e2,4)));
E=dceSimulationDefaults(struct('Draws',7));assert(E.NRep==1000);
fprintf('QMC_MLHS_TESTS_PASS\n');
fprintf('QMC_DEFAULTS_PREFIX_BALANCE_SEED_BLOCK_LEGACY_ENDPOINT_TESTS_PASS\n');
end
