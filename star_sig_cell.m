function star_array = star_sig_cell(P)
% STAR_SIG_CELL Significance stars for a matrix of p-values, as a cell array
% of the same size with 3 characters per cell: '***' p < 0.01, '**' p < 0.05,
% '*' p < 0.10, blank otherwise and for NaN. A p-value exactly at a threshold
% gets the star of that threshold (the comparisons are <=).

star_array = cell(size(P));
    
for j = 1:size(P,2)
    for i = 1:size(P,1)
        if P(i,j) <= 0.01
            star_array(i,j) = {'***'};
        elseif P(i,j) <= 0.05
            star_array(i,j) = {'** '};
        elseif P(i,j) <= 0.1
            star_array(i,j) = {'*  '};
        else
            star_array(i,j) = {'   '};
        end
    end
end
