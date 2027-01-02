# MirtCAT

```@meta
CurrentModule = RIrtWrappers.require_mirtcat()
```

Wraps the [mirtCAT](https://cran.r-project.org/web/packages/mirtCAT/index.html) R package.

`make_mirtcat` accepts linear logistic dichotomous banks, logistic
`GRMItemBank`, `GPCMItemBank` and `NominalItemBank` with scalar or vector
abilities. For polytomous banks, supply and read responses as Julia category
numbers `1:K`, even when an item has only two categories. The adapter converts
them to zero-based mirt scores. Dichotomous banks use Boolean responses.

For example, to run a two-dimensional partial credit bank with D-optimal
selection and replay a response on item 1, use

```julia
using ComputerAdaptiveTesting: Stateful
using FittedItemBanks: GPCMItemBank
using FittedItemBanks.DummyData: dummy_item_bank
using RIrtWrappers: require_mirtcat
using Random: Xoshiro

mirt = require_mirtcat()
bank = dummy_item_bank(Xoshiro(42), GPCMItemBank, 10, 2)
design, model = mirt.make_mirtcat(bank; criteria = "Drule", method = "EAP")
cat = mirt.StatefulMirtCatWithRollbacks(design)
Stateful.add_response!(cat, 1, 2)
Stateful.next_item(cat)
```

Reuse `model` as the first argument to `make_mirtcat` to compare another
criterion on the same bank with a fresh response history.

```@docs
make_mirtcat
MirtCatDesign
StatefulMirtCat
StatefulMirtCatNoRollbacks
StatefulMirtCatWithRollbacks
```
