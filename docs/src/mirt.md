# Mirt

Wraps the [mirt](https://cran.r-project.org/web/packages/mirt/index.html) R package.

## Evaluating fitted items

Each fit returns an item bank and the item labels in column order. Use
`ItemResponse` and `resp_vec` from FittedItemBanks to evaluate an item.

```julia
using RIrtWrappers.Mirt, FittedItemBanks

bank, labels = fit_2pl(df)
probabilities = resp_vec(ItemResponse(bank, 1), 0.5)

multidimensional, labels = fit_mirt_2pl(df, 2)
probabilities = resp_vec(ItemResponse(multidimensional, 1), [0.5, -0.2])
```

Banks from `fit_mirt_2pl` expect a vector ability even for one dimension. The
`SlopeIntercept` predictor subtracts its intercept, so the value stored in
`multidimensional.predictor.intercepts` has the opposite sign to the corresponding `mirt`
coefficient `d`.

Banks from `fit_gpcm` expect a scalar ability. For an item with K categories, the returned
probability vector has K entries in the same order as `mirt`. FittedItemBanks
numbers these categories from 1 to K.

## Fitting functions

```@autodocs
Modules = [RIrtWrappers.Mirt]
```
