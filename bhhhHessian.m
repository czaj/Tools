function H = bhhhHessian(J,W)
% BHHHHESSIAN Hessian of a weighted log-likelihood from the scores (BHHH).
%
%   H = bhhhHessian(J,W)
%
% Inputs:
%    J - scores multiplied by the weights, one row for each observation (or
%        respondent), as the models keep them in Results.jacobian
%    W - the weights, one for each row of J, or 1 for all
%
% H is the sum of w*g*g', where g = J(n,:)'/w is the score without the weight.
% It estimates the Hessian of the weighted negative log-likelihood, in which the
% weight stands once, too: an observation with the weight 2 counts as two
% observations.
%
% J'*J, the sum of w^2*g*g', is something else: the middle of the robust
% (sandwich) covariance matrix. Its inverse was used here until December 2026
% and gave standard errors that were mostly too small when the weights differ, by
% a factor of about 1/sqrt(mean(W.^2)) for weights with the mean 1. Without
% weights the two matrices are the same.

W = W(:);
W(W <= 0) = realmin; % the score of an observation with the weight 0 is 0
J = J./sqrt(W);
H = J'*J;
end
