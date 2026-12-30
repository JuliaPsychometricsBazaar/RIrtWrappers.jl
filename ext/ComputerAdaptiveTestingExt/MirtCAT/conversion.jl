using ..ComputerAdaptiveTestingExt: logistic_parameters

# Pass through raw R models.
prepare_item_bank_params(model) = model

function prepare_item_bank_params(item_bank::AbstractItemBank)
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
    ensure_r_library_loaded()
    return R"""
        mat <- $mat
        colnames(mat) <- $cols
        generate.mirt_object(mat, $model)
    """
end
