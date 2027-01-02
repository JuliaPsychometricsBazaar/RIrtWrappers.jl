# CatR

```@meta
CurrentModule = RIrtWrappers.require_catr()
```

Wraps the [catR](https://cran.r-project.org/web/packages/catR/index.html) R package.

For unidimensional banks, `StatefulCatR` accepts linear logistic dichotomous
models, logistic `GRMItemBank`, `GPCMItemBank` and `NominalItemBank`. The latter
three use catR's GRM, GPCM and NRM models respectively. GRM and GPCM require
nonzero discriminations because catR expresses steps on the ability scale.

Use Julia category numbers `1:K` for polytomous responses. Each item can have
its own `K`. The adapter translates to catR's zero-based scores for estimation,
selection and likelihood evaluation. Dichotomous banks use Boolean responses.

```julia
using ComputerAdaptiveTesting: Stateful
using FittedItemBanks: GRMItemBank
using FittedItemBanks.DummyData: dummy_item_bank
using RIrtWrappers: require_catr
using Random: Xoshiro

bank = dummy_item_bank(Xoshiro(42), GRMItemBank, 10)
cat = require_catr().StatefulCatR(bank; criterion = "MFI", method = "EAP")
Stateful.add_response!(cat, 1, 2)
Stateful.next_item(cat)
```

```@docs
StatefulCatR
```
