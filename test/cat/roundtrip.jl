using ComputerAdaptiveTesting: Stateful
using Distributions: Logistic, Normal
using FittedItemBanks: CdfItemBank, GuessAndSlipItemBank, LogItemBank
using RIrtWrappers: require_mirtcat, require_catr

@testset "mirtCAT round trip" for fitter in mirt_dich_fits
    bank, _, _ = fitter(dich_df; fit_options...)
    model = require_mirtcat().prepare_item_bank_params(bank)
    check_probabilities(bank, model)
end

@testset "logistic parameterizations and asymptotes" begin
    base = CdfItemBank(Logistic(0.2, 0.75);
        intercepts = [-0.5, 0.25, 0.7, -0.3], slopes = [1.3, 0.8, 1.5, 1.0])
    for bank in (base, GuessAndSlipItemBank(base; slips = 0.15),
            GuessAndSlipItemBank(GuessAndSlipItemBank(base; guesses = 0.2); slips = 0.1),
            LogItemBank(GuessAndSlipItemBank(base; guesses = 0.2, slips = [0.1, 0.0, 0.05, 0.2])))
        model = require_mirtcat().prepare_item_bank_params(bank)
        cat = require_catr().StatefulCatR(bank; criterion = "MFI", method = "EAP")
        for i in eachindex(bank), θ in (-1.0, 0.0, 1.0)
            expected = Float64.(resp_vec(ItemResponse(bank, i), θ))
            @test Mirt.probtrace(model, i, θ) ≈ expected
            @test Stateful.item_response_functions(cat, i, θ) ≈ expected
        end
    end

    probit = CdfItemBank(Normal(), base.predictor)
    @test_throws ArgumentError require_mirtcat().prepare_item_bank_params(probit)
    @test_throws ArgumentError require_catr().prepare_item_bank_params(probit)
end

@testset "mirtCAT vector abilities" for dims in (1, 2)
    bank, _, _ = Mirt.fit_mirt_2pl(dich_df, dims; fit_options...)
    model = require_mirtcat().prepare_item_bank_params(bank)
    check_probabilities(bank, model, [zeros(dims), [0.4, -1.2][1:dims]])
    if dims == 2
        @test_throws ArgumentError require_catr().prepare_item_bank_params(bank)
    end
end
