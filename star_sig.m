function star_array = star_sig(P)
% STAR_SIG Significance stars for a vector of p-values, as a char matrix with
% one row of 6 characters per p-value: '***' p < 0.01, '**' p < 0.05,
% '*' p < 0.10, blank otherwise and for NaN. A p-value exactly at a threshold
% gets the star of that threshold (the comparisons are <=).

star_array = [];
for i = 1:length(P)
    if P(i) <= 0.01 
        star_array = [star_array; '***   '];
    elseif P(i) <= 0.05 
        star_array = [star_array; '**    '];
	elseif P(i) <= 0.1 
        star_array = [star_array; '*     '];
    else 
        star_array = [star_array; blanks(6)];
    end
end
