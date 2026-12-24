function run_tools_tests
% Runs every tests/test_*.m of Tools and reports PASS or FAIL for each file.
% An error is raised when a test fails, so that a batch run ends with a
% non-zero exit code:
%
%   matlab -batch "addpath(genpath('C:\path\to\Tools')); run_tools_tests"
%
% Tests of functions that call the DCE package (DataCleanDCE and its
% variants estimate a constants-only model with MNL or MDCEV) skip themselves
% when DCE is not on the path.

here = fileparts(mfilename('fullpath'));
files = dir(fullfile(here,'test_*.m'));
failed = {};
for i = 1:numel(files)
    name = files(i).name(1:end-2);
    try
        feval(name);
        fprintf('PASS %s\n',name);
    catch ME
        failed{end+1} = name; %#ok<AGROW>
        fprintf('FAIL %s: %s\n',name,ME.message);
    end
end
if ~isempty(failed)
    error('Tools:tests','%d of %d test files failed: %s.',numel(failed),numel(files),strjoin(failed,', '));
end
fprintf('All %d Tools test files passed.\n',numel(files));
end
