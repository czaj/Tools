function Y = VarNorm(X)
if isinteger(X), X = double(X); end % integer classes round the result
X = X - nanmean(X);
X = X ./ nanstd(X);
Y = X;

