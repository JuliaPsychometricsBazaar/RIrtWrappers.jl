using ..ComputerAdaptiveTestingExt: logistic_parameters
using FittedItemBanks: DifficultyDiscrimination, domdims

# Accept a prebuilt R matrix and scaling constant as well.
prepare_item_bank_params(params) = params

function prepare_item_bank_params(item_bank::AbstractItemBank)
    domdims(item_bank) <= 1 || throw(ArgumentError("catR requires a unidimensional item bank"))
    (; predictor, D, asymptotes) = logistic_parameters(item_bank)
    p = convert(DifficultyDiscrimination, predictor)
    n = length(item_bank)
    g = get(asymptotes, :g, zeros(n))
    u = get(asymptotes, :u, ones(n))
    # catR expects a row per item, with the upper asymptote in the last column.
    return RCall.robject(hcat(vec(p.discriminations), p.difficulties, g, u)), D
end
