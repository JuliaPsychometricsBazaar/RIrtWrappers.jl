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
