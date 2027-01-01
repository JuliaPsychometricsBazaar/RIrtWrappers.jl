using ..ComputerAdaptiveTestingExt: logistic_parameters, polytomous_parameters,
                                   category_counts, r_response
using FittedItemBanks: DifficultyDiscrimination, domdims, MultinomialResponse

# Accept a prebuilt dichotomous R matrix and scaling constant as well.
prepare_item_bank_params(params) = params

function prepare_item_bank_params(item_bank::AbstractItemBank)
    domdims(item_bank) <= 1 || throw(ArgumentError("catR requires a unidimensional item bank"))
    counts = category_counts(item_bank)
    if counts !== nothing
        p = polytomous_parameters(item_bank)
        a = vec(p.slopes)
        if p.model == "NRM"
            # catR interleaves slope and intercept for each non-reference category.
            mat = similar(p.ranks, length(a), 2 * (size(p.ranks, 2) - 1))
            mat[:, 1:2:end] .= a .* p.ranks[:, 2:end]
            mat[:, 2:2:end] .= p.offsets[:, 2:end]
        else
            any(iszero, a) && throw(ArgumentError("catR requires nonzero step discriminations"))
            mat = hcat(a, p.steps ./ a)
        end
        return RCall.robject(mat), 1.0, p.model, counts
    end
    (; predictor, D, asymptotes) = logistic_parameters(item_bank)
    p = convert(DifficultyDiscrimination, predictor)
    n = length(item_bank)
    g = get(asymptotes, :g, zeros(n))
    u = get(asymptotes, :u, ones(n))
    # catR expects a row per item, with the upper asymptote in the last column.
    return RCall.robject(hcat(vec(p.discriminations), p.difficulties, g, u)), D
end

function prepare_bank(item_bank)
    params = prepare_item_bank_params(item_bank)
    matrix, D, model, counts = length(params) == 2 ? (params..., nothing, nothing) : params
    responses = BareResponses(isnothing(counts) ? BooleanResponse() : MultinomialResponse())
    return (; item_bank = matrix, d_constant = D, model, counts, responses)
end
