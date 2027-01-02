using ..ComputerAdaptiveTestingExt: logistic_parameters, polytomous_parameters,
                                   r_response

# Pass through raw R models.
prepare_item_bank_params(model) = model

function prepare_item_bank_params(item_bank::AbstractItemBank)
    if ResponseType(item_bank) isa MultinomialResponse
        return polytomous_model(polytomous_parameters(item_bank))
    end
    (; predictor, D, asymptotes) = logistic_parameters(item_bank)
    p = convert(SlopeIntercept, predictor)
    slopes = p.slopes isa AbstractMatrix ? permutedims(p.slopes) : p.slopes

    # mirt adds d and uses a unit-scale logistic response.
    mat = hcat(-D .* p.intercepts, D .* slopes, values(asymptotes)...)
    cols = ["d", ["a$n" for n in 1:size(slopes, 2)]..., String.(keys(asymptotes))...]
    model = if haskey(asymptotes, :g)
        haskey(asymptotes, :u) ? "4PL" : "3PL"
    else
        haskey(asymptotes, :u) ? "3PLu" : "2PL"
    end
    return generate_model(mat, cols, model)
end

function polytomous_model(p)
    mat = p.slopes
    cols = ["a$i" for i in axes(mat, 2)]
    if p.model == "GRM"
        append!(cols, ["d$i" for i in axes(p.steps, 2)])
        return generate_model(hcat(mat, -p.steps), cols, "graded")
    elseif p.model == "GPCM"
        # mirt expects cumulative category intercepts, including d0.
        offsets = hcat(zeros(size(mat, 1)), -cumsum(p.steps; dims = 2))
        append!(cols, ["d$(i-1)" for i in axes(offsets, 2)])
        return generate_model(hcat(mat, offsets), cols, "gpcm")
    else
        append!(cols, ["ak$(i-1)" for i in axes(p.ranks, 2)])
        append!(cols, ["d$(i-1)" for i in axes(p.offsets, 2)])
        return generate_model(hcat(mat, p.ranks, p.offsets), cols, "nominal")
    end
end

function generate_model(mat, cols, model)
    ensure_r_library_loaded()
    return R"""
        mat <- $mat
        colnames(mat) <- $cols
        generate.mirt_object(mat, $model)
    """
end
