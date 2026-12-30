# RIrtWrappers.jl

```@meta
CurrentModule = RIrtWrappers
```

This package wraps some R packages for fitting IRT models and running CATs.

## Fitting IRT models

The [KernSmoothIRT](@ref) and [Mirt](@ref) modules wrap R libraries for fitting IRT models.

The models are
returned as item banks as in
[FittedItemBanks.jl](https://github.com/JuliaPsychometricsBazaar/FittedItemBanks.jl).
The inputs are response matrices, in the same format as provided by
[ItemResponseDatasets.jl](https://github.com/JuliaPsychometricsBazaar/ItemResponseDatasets.jl).
In particular a `DataFrames.DataFrame` with questions as columns and respondents as rows,
with outcomes 0-based integer coded.

For example:

```
4×4 DataFrame
   Row │ Q1     Q2     Q3     Q4
       │ Int64  Int64  Int64  Int64
───────┼───────────────────────────
     1 │     1      1      0      0
     2 │     1      0      1      0
     3 │     1      1      1      1
     4 │     1      1      0      1
```

## Running CATs

The [MirtCAT](@ref) and [CatR](@ref) modules wrap R libraries for simulating and administering CATs.
Load `ComputerAdaptiveTesting` to enable these adapters.

Both adapters accept linear logistic banks with `DifficultyDiscrimination` or
`SlopeIntercept` predictors, including banks wrapped in `GuessAndSlipItemBank`
or `LogItemBank`. Use `MirtCAT` for multidimensional banks. `CatR` accepts
one dimension and converts the predictor to discrimination and difficulty.

```julia
using RIrtWrappers, ComputerAdaptiveTesting, FittedItemBanks

bank = ItemBank3PL([-0.5, 0.0, 0.5], [1.2, 1.0, 0.8], 0.2)
cat = require_catr().StatefulCatR(bank; criterion = "MFI", method = "EAP")
first_item = Stateful.next_item(cat)
```

```@docs
require_mirtcat
require_catr
```

The main objects from these always implement the
[ComputerAdaptiveTesting.Stateful](@extref) interface.

## Index

```@index
```
