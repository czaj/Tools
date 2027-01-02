# Tools

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25133482.svg)](https://doi.org/10.5281/zenodo.25133482)

MATLAB utilities for choice modelling and statistical inference. Tools is the shared helper library of the packages published at [github.com/czaj](https://github.com/czaj): data preparation and default options for discrete choice models, quasi-random draws, numerical derivatives, checks of the Hessian and of the simulation error, formatted output (screen and `.xlsx`), and a set of small statistical functions.

On its own, Tools is for power users who write their own estimators in MATLAB: its quasi-random draws, numerical derivatives and checks of the Hessian also work with your own likelihood function.

## Which packages need it

| Package | What it takes from Tools |
|---|---|
| [DCE](https://github.com/czaj/DCE) | `DataCleanDCE` and its variants, `startFromBackup`, draws, Hessian and simulator diagnostics, `genOutput`, `writeResultsXlsx`, numerical derivatives, DERIVESTsuite |
| [CDM](https://github.com/czaj/CDM) | `genOutput`, `writeResultsXlsx`, `setupDceOutputDefaults`, `startFromBackup`, `hessianFromGradient` and the other Hessian helpers, `numdiff`, `pv`, `dstats`, `voung_test`, `nearestSPD`, DERIVESTsuite |
| [DistFit](https://github.com/czaj/DistFit) | `cprintf`, `rgb`, `numdiff`, `outputf`, `pv`, `CellColumnWidth`, DERIVESTsuite |
| [BoxCox](https://github.com/czaj/BoxCox) | `cprintf`, `rgb`, `numdiff`, `outputf`, `pv`, `star_sig`, `star_sig_cell`, DERIVESTsuite |
| [BTtools](https://github.com/czaj/BTtools) | `cprintf`, `rgb`, `outputf` |

These packages do not carry their own copies of the functions, so Tools has to be on the MATLAB path whenever one of them is used. Update Tools together with the package: the packages are developed against the current Tools.

## Requirements and installation

- MATLAB with the Statistics and Machine Learning Toolbox and the Optimization Toolbox (tested with R2026b).
- Nothing has to be compiled. The functions the packages call are plain MATLAB code.

```matlab
addpath(genpath('C:\path\to\Tools'))   % genpath: DERIVESTsuite and the other subfolders are needed too
```

The library is used in batch runs as well (`matlab -batch`, a remote session, a cluster job): without the MATLAB desktop the coloured messages (`cprintf`) are printed as plain text.

## Functions by purpose

The list covers the code written for this library. `help <function>` shows the help text of the functions that have one, for example `help pv`.

### Data preparation and options of choice models

| Function | Purpose |
|---|---|
| `DataCleanDCE` | `[INPUT,Results,EstimOpt,OptimOpt] = DataCleanDCE(INPUT,EstimOpt)`: checks the size of the data (`NAlt*NCT*NP` rows), handles missing choice tasks and alternatives (`NaN` in `INPUT.Y` or `INPUT.MissingInd`), removes respondents without any completed task, scales weights to mean 1 (kept as given with `EstimOpt.NoScalingW = 1`), fills in the defaults of `EstimOpt`, builds `OptimOpt`, runs `checkDCESeparation` and estimates the constants-only MNL (`Results.MNL0`). Needs `MNL` of the DCE package. |
| `DataCleanDCE2` | Variant of `DataCleanDCE` that also prints descriptive statistics of the choices and the attributes (`Results.GeneralStatistics`) and draws a histogram of choice frequencies; it does not run the separation check. |
| `DataCleanDCE_MDCEV` | The same preparation for MDCEV and MMDCEV (needs `INPUT.priceMat` and `INPUT.I`); estimates the constants-only MDCEV (`Results.MDCEV0`). Needs `MDCEV` of the DCE package. |
| `DataCleanVCE` | As `DataCleanDCE_MDCEV`, with the weights repeated for every choice task and without the output-file defaults of `setupDceOutputDefaults`. |
| `checkDCESeparation` | Fast checks before estimation for obvious separation or non-identification: parameters that are not identified because the differences between the alternatives are linearly dependent (a constant for every alternative, dummies for all levels of an attribute, a variable that is the same for all alternatives), and linear-programming tests of complete and quasi-complete separation. Switched off with `EstimOpt.CheckSeparation = 0` (the linear programs alone with `EstimOpt.CheckLinearSeparation = 0`). Result in `Results.SeparationDiagnostics`. |
| `dceCheckData` | Called by the DataClean functions before anything else: stops with an error (`DCE:Data:...`) when the data cannot have the format described below, and warns about things that are allowed but usually a mistake (table there). |
| `dceCheckOptions` | Called by the DataClean functions: one warning (`DCE:UnknownOption`) that lists the fields of `EstimOpt` and `INPUT` which no function reads and which are similar to a known name, each with that name. Other unknown fields, usually the script's own, are listed in a line of text ("Fields that no function of the package reads: ..."). It changes nothing and never stops an estimation; it also returns the names. Fields that the packages use themselves are never reported: a name that is not in `dceOptionNames` is looked up in the sources first. |
| `dceCleanOptions` | Called by the DataClean functions: takes out empty option values and values of the wrong type (a text or a vector where a number is needed), so that the default applies. |
| `dceOptionNames` | The field names of `EstimOpt`, `INPUT` and `OptimOpt` that the Tools, DCE and CDM code reads or sets (generated from the sources by `tests/updateOptionNames.m`). |
| `scanOptionNames` | Finds these names in the source files; used by `dceCheckOptions` and `updateOptionNames`. |
| `dceWarnOptionValue` | The warning (`DCE:InvalidOptionValue`) of the DataClean functions when they replace a value that is not allowed by the default. |
| `dceSimulationDefaults` | Defaults of the simulation settings (`Draws`, `NRep`, `HaltonSkip`, `HaltonLeap`, `HaltonShift`, `SobolLayout`, `Seed1`); values given by the user are kept. |
| `startFromBackup` | Starting values of a model from the global `B_backup`, or `[]`: values that the user put there, and values that an estimation left there if the same model is estimated again or `EstimOpt.UseBackup` is 1 (see "Starting values from `B_backup`"). The models of DCE call it. |
| `keepBackup` | Keeps the current parameters of an estimation in `B_backup`; called by `outputf` and by the algorithms that do not use it. |
| `dceWithoutBackup` | Calls a function that neither reads nor changes `B_backup`: the constants-only model of the DataClean functions and the auxiliary models that some estimators need for their starting values. |
| `setupDceOutputDefaults` | Finds the calling script, sets `EstimOpt.OutputDir` (default: the folder `output` next to that script, or in the current folder if no script is found) and starts the text log of the screen output (`EstimOpt.SaveTxtOutput = 0` switches the log off). |
| `ExtendData` | Pads a data matrix with rows of `NaN` so that every respondent has the same number of rows (choice tasks without an answer, see "Format of the data"). |

### Draws

| Function | Purpose |
|---|---|
| `dceQuasiDraws` | Uniform quasi-random draws, `NRep` rows per respondent: Halton (`Draws = 3`), Halton with reverse-radix scrambling (4), Sobol (5), Sobol with Matousek-affine-Owen scrambling (6), modified Latin hypercube sampling (7). |

### Derivatives, Hessian and simulator checks

| Function | Purpose |
|---|---|
| `numdiff` | Forward or central finite-difference Jacobian, with fixed parameters skipped (`BActive`). |
| `hessianFromGradient` | Hessian as central differences of an analytical gradient. |
| `hessianFromValues` | Hessian as central differences of the function itself, with steps that follow the curvature, for models without an analytical gradient; about n^2+4n evaluations for n parameters. When the result has a negative curvature, `hessian` of DERIVESTsuite is used instead, with a message. |
| `bhhhHessian` | Hessian from the weighted scores of the observations (BHHH). The weights enter once: an observation with the weight 2 counts as two observations. |
| `hessianInverse` | Inverse of a Hessian with diagnostics (rank, conditioning, method). With the third argument `true` it returns a covariance matrix only if the Hessian is numerically positive definite, otherwise `NaN` and a warning. The decision does not depend on the units of the variables: the smallest eigenvalue of the Hessian scaled to a unit diagonal (`minScaledEig`) has to be above 1e-8, and below 1e-6 there is a warning to check the standard errors. |
| `hessianDiagnostics`, `dceHessDiagnostics` | Quality checks of the covariance matrix of an estimate (among them the ratio of BHHH to Hessian standard errors and the smallest eigenvalue). They also compare the Hessian with the scores: `Identified` is `false`, with the warning `hessianInverse:InvalidInference`, when the likelihood does not change along a combination of the parameters and the small curvature there is only an error of the finite differences. |
| `simDiagnostics`, `dceSimDiagnostics` | Checks whether the number of draws is sufficient for the reported estimates. |
| `dceSEBound` | Checks whether a standard error is smaller than possible with the number of respondents (SD/√N for the mean of a random coefficient), which too few draws can cause. |
| `outputf` | Output function of the optimizer: prints one line per iteration and keeps the current parameters in the global `B_backup` (see "Starting values from `B_backup`"). |
| `direcXpnd` | Expands a vector over the free parameters to all parameters, with zeros for the fixed ones. |
| `sdtri` | Standard deviations of random parameters from a Cholesky factor, with delta-method standard errors and p-values; optionally their correlations. Until 18 November 2026 it returned the mean and the standard deviation of 10,000 simulated values instead, which is too large when a standard deviation is small or imprecise. This concerns the printed standard deviations of all models with correlated coefficients (`FullCov = 1`); the [CHANGELOG of DCE](https://github.com/czaj/DCE/blob/master/CHANGELOG.md) (table B) shows how to recompute them from saved results. |
| `hybridLatentMoments`, `R2_hybrid`, `mdcevDemand` | Helpers of the hybrid choice models and of MDCEV demand prediction in DCE. |

### Output

| Function | Purpose |
|---|---|
| `genOutput`, `genOutput_LCMXL` | Build the results table of a model, print it and save it; the second and the third output are the full paths of the results file and of the log. |
| `writeResultsXlsx` | Writes the results as an `.xlsx` file with the sheets Results, Script, Log, Word 2dp and Word 4dp. The default `EstimOpt.XlsxEngine = 'native'` needs no Excel and works on all platforms; `'excel'` uses Excel on Windows. |
| `printOutputLinks` | Prints the last lines of an estimation, which say where the results are (see "Results file and log"). |
| `pv` | Two-sided p-values of z statistics: `pv(m,s)` or `pv([m s])`. |
| `star_sig`, `star_sig_cell` | Significance stars: `***` p < 0.01, `**` p < 0.05, `*` p < 0.10. |
| `distType`, `model_name`, `CellColumnWidth` | Labels of distribution and model codes and column widths for the tables. |

### Statistical functions

| Function | Purpose |
|---|---|
| `waldtestx` | Wald test of linear or nonlinear restrictions `h(b) = 0`. |
| `voung_test` | Vuong test of two non-nested models from their individual log-likelihood contributions. |
| `prop_test2` | Chi-square test that two samples have the same distribution over their categories; for two categories the test of equal proportions. |
| `RatioDeltaSE` | Delta-method standard error of a ratio of coefficients (willingness to pay), also with an exponentiated cost coefficient and a log-normally distributed numerator. |
| `RatioFiellerBounds` | Fieller 95% confidence set of the same ratios; it also reports whether the set is a bounded interval. |
| `RatioQuantile`, `RatioDraw` | Quantile and plot of the exact distribution of a ratio of two correlated normal variables. |
| `rakeWeights` | Raking (iterative proportional fitting) weights that match the sample to population shares on several margins. |
| `dstats` | Table of descriptive statistics of the columns of a matrix. |

### Small utilities

`ReplicateRows`, `reprc` (repeat rows or columns), `matInt` (products of the columns of two matrices), `vlookup` (match rows by an identifier), `VarNorm`, `norm_var` (standardize variables), `DummyVar` (dummy coding), `ByteSize` (memory used by a variable), `playFile` (plays a sound stored in a `.mat` file).

## Results file and log

With `EstimOpt.Display` other than 0 the last lines that an estimation prints are

```
Results saved to: C:\full\path\output\MNL_results_demo.xlsx
Screen output saved to: C:\full\path\output\myscript_20261224_141500.txt
```

each with the full path and nothing after it; the second line is there only while the screen output is being saved. In the MATLAB desktop on Windows the paths are links that open the files, everywhere else plain text. The estimators of DCE and CDM return the same paths in `Results.OutputFile` (`''` if the file could not be written, which gives a warning and does not stop the estimation) and `Results.OutputLog` (`''` without a log). With `EstimOpt.Display = 0` they print no table and write no results file, and do not return the two fields.

The files go to `EstimOpt.OutputDir`, by default the folder `output` next to the script that was started. The results file is `<model>_results_<EstimOpt.ProjectName>.xlsx`, or `EstimOpt.OutputFilePrefix` when that is set.

**An existing results file is not replaced**: `(1)`, `(2)`, ... is added to the name of the new one, and the output names both. `EstimOpt.xlsOverwrite = 1` replaces the file (the default until December 2026); in a loop, `EstimOpt.Display = 0` writes none. There is one exception. When a model is estimated in stages, for example with trust-region and then with quasi-newton, and the second run continues from the first one (next section) with nothing but settings of the optimizer or `Display` changed, its file replaces that of the first run, and the output says so: `This run replaces the file of the previous stage: ...`. `EstimOpt.xlsOverwrite = 0`, set by you, keeps this file as well. When the draws, the seed, `HessEstFix`, `RobustStd` or another option that changes estimates, standard errors or the table is different, both files stay.

The log is a MATLAB diary, `<script>_<date>_<time>.txt`, started by the DataClean function (`setupDceOutputDefaults`); `EstimOpt.OutputLogFile` names it, `EstimOpt.SaveTxtOutput = 0` switches it off, and a diary that is already on is used instead. An existing log is never replaced either.

## Starting values from `B_backup`

`outputf` keeps the parameters of every iteration in the global variable `B_backup`, so that an interrupted estimation is not lost. What the next model does with `B_backup` depends on who filled it (`startFromBackup`; before December 2026 every model with as many parameters started from it):

- **Values that you put there** are the starting values of the next model with as many parameters: `B_backup = [0.16;0.49;0.61]`, `B_backup = Results.MXL_d.bhat`, or a changed copy of what was in it.
- **Values that an estimation left there** are used when the next estimation is a second run of the same model, with the same data and the same specification, and `Results` with the first run is passed on. The second run then continues from the first one, and the output says `This run continues from the previous run of the same model: its estimates are the starting values (Backup)`. The optimizer, the draws, the standard errors and the output may differ between the runs.
- In every other case the values that an estimation left are not used, and a line says so if they would fit: the starting values of a model do not depend on what was estimated before it. `EstimOpt.UseBackup = 1` uses them. **This is the way to go on after an interrupted estimation**, and scripts that catch an error and call the model again ("try again with the last B_backup") need it, too. Take the option out before the next model: with it every model starts from what the one before it has left, if the number of parameters is the same. `EstimOpt.UseBackup = 0` never uses them.

Starting values in `Results.<model>.b0` come before all of these. To tell the two kinds apart, the copy in `B_backup` differs from the parameters of the estimation in the last digit of one element (`help startFromBackup`); the estimates themselves are not changed.

## Format of the data

`help DataCleanDCE` has the full description; in short:

- One row for every alternative of every choice task of every respondent, sorted by respondent, then by choice task, then by alternative. Every field of `INPUT` has `EstimOpt.NAlt*EstimOpt.NCT*EstimOpt.NP` rows, except the coordinates `Crds` and `Crds2` of GWMNL, which have one row for each respondent. The models take the respondent and the choice task of a row from its position and from nothing else.
- `INPUT.Y` is 1 in the row of the chosen alternative and 0 in the other rows of the choice task; `INPUT.Xa` holds the attributes, one column for each parameter (no constant is added). `INPUT.Xm`, `Xs`, `Xt`, `Xc`, `Xstr`, `Xmea`, `Xmea_exp` and `W` are optional.
- A choice task without an answer keeps its rows, with `NaN` in `INPUT.Y` or 1 in `INPUT.MissingInd` in all of them; an alternative that was not available has `NaN` in `INPUT.Y` or 1 in `INPUT.MissingInd` in its row.
- `INPUT.ID`, `INPUT.CT` and `INPUT.ALT` (identifiers of the respondent, the choice task and the alternative of each row; numbers, strings or categories) are optional. If they are given, the order of the rows is checked against them (a value may be missing in rows that are not used). Without them a data set sorted by choice task first cannot be told from a correct one.

`dceCheckData` runs these checks at the start of every DataClean function:

| Identifier | Raised when |
|---|---|
| `DCE:Data:Dimensions` (error) | `EstimOpt.NAlt`, `NCT` or `NP` is missing or not a positive whole number |
| `DCE:Data:MissingField`, `DCE:Data:RowCount` (errors) | `INPUT.Y` or `INPUT.Xa` is missing; one of the fields listed above, other than `ID`, `CT` and `ALT`, does not have `NAlt*NCT*NP` rows |
| `DCE:Data:NotNumeric` (error) | a field is a table, a cell array or something else that is not made of numbers |
| `DCE:Data:MissingInd` (error) | `INPUT.MissingInd` has values other than 0 and 1 |
| `DCE:Data:YCoding` (error) | `INPUT.Y` has values other than 0, 1 and `NaN`, for example the number of the chosen alternative |
| `DCE:Data:MultipleChoices` (error) | a choice task has more than one chosen alternative: the usual sign of a wrong order of the rows or a wrong `NAlt` or `NCT`. If the format is right and only a few choice tasks have two answers, mark all of their rows in `INPUT.MissingInd`: they are then not used |
| `DCE:Data:NoObservations` (error) | no choice task has a chosen alternative |
| `DCE:Data:TasksWithoutChoice` | a choice task has no chosen alternative and is not marked as missing: an error when `INPUT.MissingInd` is used, otherwise a warning (the task is treated as not answered, as before) |
| `DCE:Data:RespondentOrder`, `DCE:Data:TaskOrder`, `DCE:Data:AlternativeOrder` (errors) | `INPUT.ID`, `INPUT.CT` or `INPUT.ALT` is given and does not agree with the order of the rows |
| `DCE:Data:AlternativeOrder` (warning) | `INPUT.ALT` shows that the alternatives are not in the same order in all choice tasks. The estimates do not depend on it, but the constants-only model takes the alternative from the position of the row, so the log-likelihood at constants and McFadden's pseudo-R2 of all models do |
| `DCE:Data:RowCount` (warning) | `INPUT.ID`, `CT` or `ALT` does not have one value for every row of the data (`ID` may have one for every respondent): the order of the rows is not checked against it |
| `DCE:Data:RespondentOrder` (warning) | `EstimOpt.NCT` is 1 and `INPUT.ID` has the same value in several choice tasks: they are treated as choice tasks of different respondents |
| `DCE:Data:Weights` (error) | `INPUT.W` is `NaN`, infinite or negative for a respondent |
| `DCE:Data:VariesWithinRespondent` (warning) | `INPUT.Xc`, `Xstr`, `Xmea`, `Xmea_exp`, `Xt` or `W`, which are read from the first row of each respondent that is used (the first choice task with an answer), have another value in a later row that is used |
| `DCE:Data:XaNotFinite` (warning) | `INPUT.Xa` has `NaN` or `Inf` in a row that is used |

For `DataCleanDCE_MDCEV` and `DataCleanVCE`, whose `INPUT.Y` holds quantities, `INPUT.priceMat` and `INPUT.I` are required too, `DCE:Data:YCoding` means a negative quantity, `DCE:Data:TasksWithoutChoice` (always an error) a choice task without a positive quantity, which MDCEV and MMDCEV do not support, `DCE:Data:AlternativeOrder` is always an error (these models have parameters for each position), and so is an identifier with another number of elements, and `DCE:Data:Budget` means an expenditure above the budget. `DCE:Data:MultipleChoices` and the warnings about `NCT = 1`, about variables that differ between the rows of a respondent and about `INPUT.Xa` do not apply.

## Defaults set by `DataCleanDCE`

Options are fields of `EstimOpt`. Set the ones listed here before `DataCleanDCE` is called: it fills in the missing ones and builds `OptimOpt` from them. A field whose name no function knows is ignored. `DataCleanDCE` and its variants issue the warning `DCE:UnknownOption` when it is similar to a known name (usually a misspelt option), with that name, and list the other unknown fields in a line of text. The main defaults:

| Field | Default | Meaning |
|---|---|---|
| `Draws` | 6 | 1 pseudo-random, 2 Latin hypercube, 3 Halton, 4 scrambled Halton, 5 Sobol, 6 scrambled Sobol, 7 modified Latin hypercube |
| `NRep` | 1024 (1000 if `Draws` is not 5 or 6) | number of draws per respondent |
| `HaltonSkip`, `HaltonLeap` | 0 for Sobol draws (1 otherwise), 0 | skip and leap of the sequence |
| `Seed1`, `Seed2` | 179424673, 7521436817 | seeds |
| `NumGrad` | 0 | analytical gradient (1: numerical) |
| `HessEstFix` | 5 | how the Hessian for the standard errors is obtained: 5 central differences at the solution, of the analytical gradient or, where a model has none, of the log-likelihood; 3 numerical (slower, more exact than differences of the log-likelihood), 4 analytical, 0 kept from the optimizer (the default until December 2026), 1 and 2 BHHH |
| `RobustStd` | 0 | no robust (sandwich) standard errors |
| `NSdSim` | 10000 | draws for simulating standard deviations |
| `Display` | 1 | print results (0: silent) |
| `ConstVarActive` | 0 | 1 if there are constraints on parameters (then `fmincon` is used) |
| `CheckSeparation` | 1 | run `checkDCESeparation` |
| `xlsOverwrite` | 0 | 1: an existing results file is replaced |
| `UseBackup` | not set | 1: start from the values that an estimation has left in `B_backup`; 0: never |

`OptimOpt` is an `optimoptions` object for `fminunc` (quasi-newton) with the analytical gradient, at most 10000 iterations, `outputf` as the output function and MATLAB's default tolerances (1e-6). `EstimOpt.FunctionTolerance`, `EstimOpt.StepTolerance` and `EstimOpt.OptimalityTolerance` set the tolerances one by one; `EstimOpt.eps` sets those not given. A value outside the allowed set of `Draws`, `HessEstFix`, `NumGrad`, `ApproxHess`, `RealMin` or `ConstVarActive`, and a `Display` that is not a number, is replaced by the default, with the warning `DCE:InvalidOptionValue` that gives the value and the default used; an empty value (`[]`) counts as not given. The names of variables (`NamesA`, `NamesM`, ...) can be a cell array of texts, a string array or a char array. Both warnings are silent with `EstimOpt.Display = 0` and can be switched off with `warning('off',...)`.

## Tests

```
matlab -batch "addpath(genpath('C:\path\to\Tools')); run_tools_tests"
```

`tests/run_tools_tests.m` runs every `tests/test_*.m`, prints PASS or FAIL for each file and ends with an error (a non-zero exit code of `matlab -batch`) if one fails. The tests of the DataClean functions (`test_dataclean_options`, parts of `test_check_data`, `test_check_options` and `test_option_values`) need the DCE package on the path as well and skip themselves without it. `test_option_names` compares the list in `dceOptionNames.m` with the sources of Tools, and prints a note when DCE or CDM on the path are newer than the list. After an option was added, renamed or removed in one of the three repositories, this command writes the list again:

```
matlab -batch "addpath(genpath('C:\path\to\Tools')); addpath(genpath('C:\path\to\DCE')); addpath('C:\path\to\CDM'); updateOptionNames"
```

## Code written by others

| Component | Author | Used by the packages | Licence |
|---|---|---|---|
| `DERIVESTsuite/` | John D'Errico (MATLAB File Exchange, submission 13490) | `jacobianest`, `hessian` (DCE, CDM, DistFit, BoxCox), `waldtestx` | `DERIVESTsuite/license.txt` (BSD). `derivest.m`, `jacobianest.m` and `hessian.m` are modified, see below |
| `cprintf.m` | Yair Altman | all packages | statement in the file |
| `rgb.m` | Kristján Jónasson | all packages | none stated in the file |
| `nearestSPD.m` | John D'Errico (MATLAB File Exchange; the file itself names only the method of Higham) | CDM | none stated in the file |
| `histcn.m` | Bruno Luong | not used | none stated in the file |
| `mmx_package/` | Yuval, James Tursa | not used | `mmx_package/license.txt` |
| `mtimesx/` | James Tursa | not used | `mtimesx/license.txt` |
| `bubbleplot/` | The MathWorks, Inc. | not used | `bubbleplot/license.txt` |
| `Ordered_Probit/` | Ian Gregory | not used | none stated in the files |

`mmx_package` and `mtimesx` contain compiled MEX files for 64-bit Windows only; the packages do not call them.

### Changes to DERIVESTsuite

`DERIVESTsuite/derivest.m` (used by `gradest`, `hessdiag` and `hessian`), `DERIVESTsuite/jacobianest.m` and `DERIVESTsuite/hessian.m` are not the files of the original suite. The changes are marked "Tools modification" in the code and described in the file headers:

1. `jacobianest(fun,x0,BActive)` has a third argument: the columns of the parameters with `BActive = 0` are not computed.
2. Steps at which the function is saturated are left out. The suite evaluates the function at up to 100 times the parameter away from it. A function with a floor or a limit, such as `log(max(p,realmin))` or the likelihood of a latent class model far from one class, has one and the same value on both sides there. The central differences of such steps are exactly 0, the estimate extrapolated from four of them is 0 with a predicted error of 0, and the rule of the suite (take the estimate with the lowest predicted error) returned it: scores of exactly 0 from `jacobianest` (`HessEstFix = 2`: wrong BHHH standard errors), and from `hessian` mixed second derivatives of exactly 0 (`HessEstFix = 3`: standard errors as if the parameters were not correlated). Now the largest steps at which the function has the same finite value on both sides are not used, if there are at least two of them and the function is not constant at all steps, and as many smaller steps are used instead; still larger steps at which the function is `NaN` or `Inf` are left out with them.
3. `hessian` computes the mixed second derivatives with the steps that `gradest` found best for the first derivatives. In a sum with a floor such a step can lie where most terms are already at the floor, or two parameters moved together can reach it. A step at which the second difference is far from the second derivative is now replaced by the step found for the second derivative, and a mixed derivative with a large predicted error is computed again with smaller steps.

For a function without a floor or a limit the results are those of the original files. `tests/test_derivest_saturation.m` has the cases.

The suite is distributed through the MATLAB Central File Exchange under a BSD licence with two conditions (copyright 2014, John D'Errico), which allows the redistribution of modified versions when the copyright notice and the licence text are kept: `DERIVESTsuite/license.txt`.

## How to cite

Czajkowski, M., & Budziński, W. (2027). *Tools: MATLAB utilities for choice modelling and statistical inference* (Version v1.3.0) [Computer software]. Zenodo. [https://doi.org/10.5281/zenodo.25133482](https://doi.org/10.5281/zenodo.25133482)

Give the version you used and the year of its release. The DOI above covers all versions and resolves to the latest one; the DOI of each release is listed on its Zenodo page. If you used code between releases, give the commit permalink. Source code: [czaj/Tools](https://github.com/czaj/Tools).

- **RatioFiellerBounds: confidence sets for ratios of coefficients.** Fieller (1954). [Some Problems in Interval Estimation](https://doi.org/10.1111/j.2517-6161.1954.tb00159.x).

- **RatioQuantile, RatioDraw: distribution of a ratio of two correlated normal variables.** Hinkley (1969). [On the ratio of two correlated normal random variables](https://doi.org/10.1093/biomet/56.3.635).

- **Simulation diagnostics: assessing Monte Carlo error in discrete choice estimation.** Czajkowski & Budziński (2019). [Simulation error in maximum likelihood estimation of discrete choice models](https://doi.org/10.1016/j.jocm.2019.04.003).

When using a bundled third-party routine, also retain the attribution supplied with that routine. For example, DERIVESTsuite includes John D’Errico’s numerical differentiation utilities.

## Licence

The code written for this library is licensed under CC BY 4.0 (see `LICENSE`). Files written by others remain under their authors' licences.
