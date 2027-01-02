using FittedItemBanks
using Distributions: Logistic, params

function logistic_parameters(bank::AbstractItemBank)
    throw(ArgumentError("CAT conversion requires a linear logistic item bank, got $(typeof(bank))"))
end

function logistic_parameters(
        bank::CdfItemBank{<:Logistic, <:Union{DifficultyDiscrimination, SlopeIntercept}})
    location, scale = params(bank.response_function.distribution)
    predictor = bank.predictor
    if !iszero(location)
        p = convert(SlopeIntercept, predictor)
        predictor = SlopeIntercept(p.intercepts .+ location, p.slopes)
    end
    return (; predictor, D = inv(scale), asymptotes = (;))
end

logistic_parameters(bank::LogItemBank) = logistic_parameters(bank.inner_bank)

function logistic_parameters(bank::GuessAndSlipItemBank)
    inner = logistic_parameters(bank.inner_bank)
    lower, upper = bank.guesses, 1 .- bank.slips
    if !isempty(inner.asymptotes)
        # Apply the outer affine transformation to both inner endpoints.
        width = upper .- lower
        upper = lower .+ width .* get(inner.asymptotes, :u, 1)
        lower = lower .+ width .* get(inner.asymptotes, :g, 0)
    end
    # Omitted parameters and explicit zero asymptotes select different mirt models.
    p = item_params(bank, 1)
    guess = haskey(p, :guess) ? (; g = lower) : (;)
    slip = haskey(p, :slip) ? (; u = upper) : (;)
    return (; inner..., asymptotes = (; guess..., slip...))
end

# Keep one row per item. Both R packages ignore trailing NA/NaN parameters.
function category_matrix(rows)
    mat = fill(NaN, length(rows), maximum(length, rows))
    for (i, row) in enumerate(rows)
        mat[i, 1:length(row)] .= row
    end
    return mat
end

function category_counts(bank::AbstractItemBank)
    ResponseType(bank) isa MultinomialResponse || return nothing
    return [num_response_categories(ItemResponse(bank, i)) for i in eachindex(bank)]
end

# Julia uses 1:K for categorical responses, both R adapters use 0:(K-1).
r_response(::Nothing, index, value) = Int(Bool(value))
function r_response(counts, index, value)
    value in 1:counts[index] ||
        throw(ArgumentError("expected category 1:$(counts[index]) for item $index"))
    return Int(value) - 1
end

# Split the category predictor from its optional linear ability projection.
linear_scores(p::Union{Thresholds, NominalScores}) = (p, ones(length(p), 1))
function linear_scores(p::ComposedPredictor{<:Union{Thresholds, NominalScores}, <:LinearProjection})
    a = p.inner.weights
    return p.outer, a isa AbstractMatrix ? permutedims(a) : reshape(a, :, 1)
end
linear_scores(p) = throw(ArgumentError("expected linear category scores, got $(typeof(p))"))

polytomous_parameters(bank::LogItemBank) = polytomous_parameters(bank.inner_bank)
function polytomous_parameters(bank::ResponseItemBank{<:CumulativeCdf{<:Logistic}})
    steps, a = linear_scores(bank.predictor)
    location, scale = params(bank.response_function.distribution)
    return (; model = "GRM", slopes = a ./ scale,
        steps = (category_matrix(steps.thresholds) .+ location) ./ scale)
end

function polytomous_parameters(bank::ResponseItemBank{Softmax})
    p = bank.predictor
    if p isa ComposedPredictor{CumulativeScores}
        steps, slopes = linear_scores(p.inner)
        steps isa Thresholds || throw(ArgumentError("GPCM requires step thresholds"))
        return (; model = "GPCM", slopes, steps = category_matrix(steps.thresholds))
    end
    scores, slopes = linear_scores(p)
    scores isa NominalScores || throw(ArgumentError("expected nominal category scores"))
    ranks = category_matrix(scores.ranks)
    offsets = ranks .* category_matrix(scores.cut_points)
    # Subtract the first logit so category zero is the reference in R.
    return (; model = "NRM", slopes, ranks = ranks .- ranks[:, 1],
        offsets = offsets .- offsets[:, 1])
end

function polytomous_parameters(bank::AbstractItemBank)
    throw(ArgumentError("unsupported polytomous CAT bank: $(typeof(bank))"))
end
