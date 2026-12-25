# Tools: instructions for AI coding agents

## What this repository is

Tools is the shared MATLAB helper library of the packages at github.com/czaj. DCE, CDM, DistFit, BoxCox and BTtools call its functions and carry no copies of them, so a change here changes all of them. The README lists the functions by purpose, the defaults set by `DataCleanDCE` and the code written by others.

## Running code and tests

- Put Tools on the path with `addpath(genpath('<Tools>'))` (the subfolders are needed). Functions that estimate a model (`DataCleanDCE` and its variants call `MNL` or `MDCEV`) need the DCE package on the path too.
- Run all tests in batch; the exit code is non-zero if one fails:

      matlab -batch "addpath(genpath('<Tools>')); run_tools_tests"

  Add `addpath(genpath('<DCE>')); addpath('<CDM>');` to include the tests of the DataClean functions and the full comparison of the option names; without them these parts skip themselves.
- After a change to a function that DCE or CDM calls, run the tests of those packages as well (`DCE/tests`, `CDM/tests`).
- In batch runs give `EstimOpt.OutputDir` (where result files go) explicitly; `EstimOpt.SaveTxtOutput = 0` switches the text log of the screen output off; `EstimOpt.Display = 0` suppresses the printed results tables and with them the results file.
- Without the MATLAB desktop `cprintf` prints plain text, so the coloured messages of the packages (most of them start with `WARNING:`) are ordinary lines of the log. MATLAB warnings (`warning(...)`) are printed as `Warning: ...`.

## Results of an estimation

After you estimate a model for the user, always tell the user where the results are: give a link to the results file (the path on the line `Results saved to:` at the end of the output, also in `Results.OutputFile`) and, when the user may want the full screen output, to the log (`Screen output saved to:`, `Results.OutputLog`). Quote estimates from that file or from the returned struct, with standard errors and significance stars (*** p<0.01, ** p<0.05, * p<0.10).

The two lines are printed by `printOutputLinks`, which `genOutput` calls last (README, "Results file and log"). A new function that writes a results file ends with the same call, stores the two paths in `Results.OutputFile` and `Results.OutputLog`, and prints nothing after them. The labels are read by programs: do not change them.

## Conventions (do not change them)

- Standard errors come from the inverse of the observed Hessian. Robust (sandwich) standard errors are off by default (`EstimOpt.RobustStd = 0` in every DataClean function) and are reported only when the user asks for them. `hessianInverse(H,label,true)` returns `NaN` with a warning instead of a covariance matrix when the Hessian is not numerically positive definite; do not replace that by a pseudo-inverse. The Hessians are finite differences, so for parameters that are not identified the eigenvalue that should be 0 is noise of either sign: a positive one is no evidence of identification. `hessianDiagnostics` compares it with the scores; a function that reports standard errors has to withhold them when `diagnostics.Identified` is `false`. `tests/test_hessian_inference.m` has the cases.
- Significance stars: `***` p < 0.01, `**` p < 0.05, `*` p < 0.10 (`star_sig`, `star_sig_cell`, `starsFromP` in `writeResultsXlsx`); p-values are two-sided normal (`pv`). When you report estimates, give standard errors and stars and keep the non-significant ones.
- Defaults, option names, output formats and file names are part of the interface that users' scripts and stored results depend on. Propose such changes to the owner; do not make them on your own.
- The Hessian for the standard errors is calculated at the solution (`HessEstFix = 5`: `hessianFromGradient`, or `hessianFromValues` where a model has no analytical gradient) unless the user gives another value. Weights enter the BHHH matrix once (`bhhhHessian`) and the middle of the robust covariance matrix squared.
- An existing results file is never replaced without a request (`EstimOpt.xlsOverwrite = 1`), an existing log never. The one exception, the second stage of the same estimation, is decided in `startFromBackup` and applied in `writeResultsXlsx`.
- The starting values of a model do not depend on what was estimated before it. An estimator reads the global `B_backup` only through `startFromBackup`, writes it only through `keepBackup`, and calls auxiliary models through `dceWithoutBackup`. When you go on with an interrupted estimation, set `EstimOpt.UseBackup = 1` and check the line that says where the starting values come from.
- Function and file names are used by the other repositories; do not rename them (this includes the historical spelling `voung_test`).

## Working in the code

- Options are fields of `EstimOpt`. A field with a name that no function reads is ignored: the DataClean functions warn about it when a known name is similar (`DCE:UnknownOption`, with that name), and about a value that they replace by the default (`DCE:InvalidOptionValue`). When you write or run a script for the user, treat either warning in the output as a mistake in the script: correct the name or the value and run again. Other unknown fields are listed in a line of text, `Fields that no function of the package reads: ...`: usually they are the script's own (the name of a data file), but an option you meant to set must not be among them. `EstimOpt.Display = 0` silences all three.
- The DataClean functions first check the format of the data (`dceCheckData`; README, "Format of the data"; `help DataCleanDCE`). An error `DCE:Data:...` means that the data, `EstimOpt.NAlt`, `NCT` or `NP` are not what the models assume: correct the data or the three numbers. Do not get past it by marking rows in `INPUT.MissingInd` (the one exception: the format is right and a few choice tasks have two chosen alternatives), and pass `INPUT.ID` (the respondent of each row) whenever the data have such a column, because a wrong order of the rows cannot be seen without it.
- The known names are in `dceOptionNames.m`, which is generated from the sources of Tools, DCE and CDM. After you add, rename or remove an option in any of the three, write it again with

      matlab -batch "addpath(genpath('<Tools>')); addpath(genpath('<DCE>')); addpath('<CDM>'); updateOptionNames"

  and commit the file. An outdated list causes no false warning, because a name that is not in it is looked up in the sources; but an option that was removed stays accepted and a new one is not suggested. `tests/test_option_names.m` prints a note when DCE or CDM are newer than the list, and fails when an option of Tools itself is missing.
- `DataCleanDCE2`, `DataCleanDCE_MDCEV` and `DataCleanVCE` are copies of `DataCleanDCE` with additions. A correction to one of them usually belongs in the others too; `tests/test_dataclean_options.m` covers all four.
- `genOutput_LCMXL` is an older copy of `genOutput` for LCMXL; the two are not kept in step automatically.
- Add a test in `tests/` (a function `test_<name>` that raises an error on failure and prints a line when it passes) for every corrected defect; `run_tools_tests` picks it up by its name.
- Keep changes minimal and in the style of the file. The repository stores text files with LF line endings (`* text=auto` in `.gitattributes`) and a Windows checkout normally has CRLF; check `git diff --stat` before committing: a diff that touches every line means the line endings or the encoding were changed.

## Code written by others: do not edit

`DERIVESTsuite/`, `mmx_package/`, `mtimesx/`, `bubbleplot/`, `Ordered_Probit/`, `cprintf.m`, `rgb.m`, `histcn.m`, `nearestSPD.m`. Of these the packages call only `jacobianest` and `hessian` (DERIVESTsuite), `cprintf`, `rgb` and `nearestSPD`.

One exception exists and has to be kept: `DERIVESTsuite/derivest.m`, `DERIVESTsuite/jacobianest.m` and `DERIVESTsuite/hessian.m` carry changes marked "Tools modification" (the argument `BActive`, and the treatment of steps at which a function with a floor is flat; README, "Changes to DERIVESTsuite"). Without the second kind `HessEstFix = 2` and `3` return wrong standard errors for likelihoods with a floor and for latent class models. If the suite is ever replaced by a newer release, carry the marked blocks over and run `tests/test_derivest_saturation.m`.
