function U = dceQuasiDraws(E,dimension,ids)
% Uniform QMC draws: NRep consecutive rows per requested respondent.
% Sobol respondent scrambles use fixed substreams, independent of NRep/NP.
% SobolLayout='global' restores the historical single-sequence block layout.
E=dceSimulationDefaults(E);
validateattributes(dimension,{'numeric'},{'scalar','integer','positive','finite'});
validateattributes(E.NP,{'numeric'},{'scalar','integer','positive','finite'});
validateattributes(E.NRep,{'numeric'},{'scalar','integer','positive','finite'});
validateattributes(E.Seed1,{'numeric'},{'scalar','integer','nonnegative','<',2^32,'finite'});
validateattributes(E.HaltonSkip,{'numeric'},{'scalar','integer','nonnegative','finite'});
validateattributes(E.HaltonLeap,{'numeric'},{'scalar','integer','nonnegative','finite'});
assert(isscalar(E.HaltonShift) && ismember(double(E.HaltonShift),[0 1]),'DCE:Draws:Shift','HaltonShift must be 0 or 1.');
assert(isscalar(E.Draws) && ismember(E.Draws,3:7),'DCE:Draws:Type','QMC Draws must be 3, 4, 5, 6 or 7.');
assert((ischar(E.SobolLayout) || isstring(E.SobolLayout)) && ...
    ismember(string(E.SobolLayout),["respondent","global"]),'DCE:Draws:Layout','SobolLayout must be respondent or global.');
if nargin<3,ids=1:E.NP;end
validateattributes(ids,{'numeric'},{'vector','integer','positive','<=',E.NP,'finite'});
ids=ids(:)';R=E.NRep;
if E.Draws==7
    % Modified Latin hypercube sampling (Hess, Train and Polak 2006), as
    % MLHS in Biogeme: for each respondent and dimension, the R points
    % (r-1+xi)/R, r = 1..R, with one uniform shift xi, in random order.
    % Respondent i uses substream i of a stream seeded by Seed1, so the
    % draws do not depend on NP or on the requested subset of respondents,
    % and different seeds give independent draw sets. Skip, leap and
    % HaltonShift do not apply; the global stream is untouched.
    stream=RandStream('mrg32k3a','Seed',E.Seed1);
    U=zeros(numel(ids)*R,dimension);grid=(0:R-1)';
    for k=1:numel(ids)
        stream.Substream=ids(k);
        xi=rand(stream,1,dimension);
        [~,order]=sort(rand(stream,R,dimension),1);
        U((k-1)*R+(1:R),:)=(grid(order)+xi)/R;
    end
elseif E.Draws<5 || strcmp(E.SobolLayout,'global')
    % Retain the old randomization and stream advancement for reproducibility.
    rng(E.Seed1);
    if E.Draws<5
        h=haltonset(dimension,'Skip',E.HaltonSkip,'Leap',E.HaltonLeap);
        if E.Draws==4,h=scramble(h,'RR2');end
    else
        h=sobolset(dimension,'Skip',E.HaltonSkip,'Leap',E.HaltonLeap);
        if E.Draws==6,h=scramble(h,'MatousekAffineOwen');end
    end
    if isequal(ids,1:E.NP),U=net(h,E.NP*R);
    else,indices=(1:R)'+(ids-1)*R;U=h(indices(:),:);end
else
    h=sobolset(dimension,'Skip',E.HaltonSkip,'Leap',E.HaltonLeap);
    if E.Draws==5
        % An explicitly unscrambled rule uses a common deterministic net.
        U=repmat(net(h,R),numel(ids),1);
    else
        previous=RandStream.getGlobalStream;
        restore=onCleanup(@() RandStream.setGlobalStream(previous)); %#ok<NASGU>
        stream=RandStream('mrg32k3a','Seed',E.Seed1);
        RandStream.setGlobalStream(stream);
        U=zeros(numel(ids)*R,dimension);
        for k=1:numel(ids)
            stream.Substream=ids(k);
            randomNet=scramble(h,'MatousekAffineOwen');
            U((k-1)*R+(1:R),:)=net(randomNet,R);
        end
    end
end
if E.Draws<5 && E.HaltonShift
    % Randomized Halton (Cranley-Patterson rotation): one uniform shift per
    % dimension, modulo 1, from its own stream seeded by Seed1. Draw sets
    % with different seeds are then independent randomized nets of the same
    % Halton (or RR2) sequence, as in Czajkowski and Budzinski (2019).
    shift=rand(RandStream('mrg32k3a','Seed',E.Seed1),1,dimension);
    U=mod(U+shift,1);
end
assert(all(isfinite(U),'all') && all(U>=0 & U<=1,'all'),'DCE:Draws:Range','Invalid uniform QMC points.');
% Do not drop a Sobol point to avoid infinite inverse-CDF values.
U(U==0)=eps/2;U(U==1)=1-eps/2;
end
