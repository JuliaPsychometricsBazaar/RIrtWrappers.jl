using ComputerAdaptiveTesting: Stateful, Sim
using Distributions: Logistic, Normal, pdf
using FittedItemBanks: GRMItemBank, GPCMItemBank, NominalItemBank, Thresholds,
                       BooleanResponse, MultinomialResponse, ItemBank2PL,
                       ItemResponse, LogItemBank, num_response_categories, resp_vec
using FittedItemBanks.DummyData: dummy_item_bank
using Random: Xoshiro
using RIrtWrappers: require_mirtcat, require_catr
using Test

function check_categories(cat, bank, points)
    for i in eachindex(bank), θ in points
        expected = Float64.(resp_vec(ItemResponse(bank, i), θ))
        @test Stateful.item_response_functions(cat, i, θ) ≈ expected
    end
end

function check_replay(cat, bank)
    counts = [num_response_categories(ItemResponse(bank, i)) for i in eachindex(bank)]
    @test !allequal(counts)
    i, j = argmax(counts), argmin(counts)
    @test_throws ArgumentError Stateful.add_response!(cat, i, 0)
    @test_throws ArgumentError Stateful.add_response!(cat, j, counts[j] + 1)
    @test isempty(Stateful.get_responses(cat).indices)

    Stateful.add_response!(cat, i, counts[i])
    first_ability = first(Stateful.get_ability(cat))
    Stateful.add_response!(cat, j, 1)
    history = Stateful.get_responses(cat)
    @test history.rt isa MultinomialResponse
    @test history.indices == [i, j]
    @test history.values == [counts[i], 1]
    @test Stateful.next_item(cat) in setdiff(eachindex(bank), [i, j])
    if cat isa require_catr().StatefulCatR
        for θ in (-0.6, 0.3)
            expected = pdf(Normal(), θ) * resp_vec(ItemResponse(bank, i), θ)[end] *
                       resp_vec(ItemResponse(bank, j), θ)[1]
            @test Stateful.likelihood(cat, θ) ≈ expected
        end
    end
    Stateful.rollback!(cat)
    @test Stateful.get_responses(cat).values == [counts[i]]
    @test first(Stateful.get_ability(cat)) ≈ first_ability
    Stateful.rollback!(cat)
    @test isempty(Stateful.get_responses(cat).values)
    Stateful.add_response!(cat, i, 2)
    Stateful.reset!(cat)
    @test isempty(Stateful.get_responses(cat).values)
end

@testset "Categorical CAT adapters" for model in (GRMItemBank, GPCMItemBank, NominalItemBank)
    mirt = require_mirtcat()
    bank = dummy_item_bank(Xoshiro(42), model, 10)
    catr = require_catr().StatefulCatR(bank; criterion = "MFI", method = "EAP")
    design, _ = mirt.make_mirtcat(bank; criteria = "MI", method = "EAP")
    for cat in (catr, mirt.StatefulMirtCatWithRollbacks(design))
        check_categories(cat, bank, (-1.0, 0.0, 0.6))
        check_replay(cat, bank)
    end
    for (dims, rule) in ((2, "Drule"), (3, "Trule"))
        multi = dummy_item_bank(Xoshiro(42), model, 10, dims)
        @test_throws ArgumentError require_catr().prepare_item_bank_params(multi)
        design, _ = mirt.make_mirtcat(multi; criteria = rule, method = "EAP", quadpts = 7)
        cat = mirt.StatefulMirtCatWithRollbacks(design)
        check_categories(cat, multi, (zeros(dims), [0.2, -0.5, 0.8][1:dims]))
        check_replay(cat, multi)
    end
end

@testset "Changing response types" begin
    mirt = require_mirtcat()
    binary = dummy_item_bank(Xoshiro(42), ItemBank2PL, 6)
    steps = Thresholds([[-0.2, 0.6] for _ in 1:6])
    bank = LogItemBank(GRMItemBank(steps; distribution = Logistic(0.3, 0.7)))
    design, _ = mirt.make_mirtcat(binary; criteria = "MI", method = "EAP")
    for cat in (require_catr().StatefulCatR(binary; criterion = "MFI", method = "EAP"),
            mirt.StatefulMirtCatNoRollbacks(design))
        Stateful.add_response!(cat, 1, true)
        Stateful.set_item_bank!(cat, bank)
        check_categories(cat, bank, (-0.2, 0.4))
        Stateful.add_response!(cat, 2, 3)
        @test Stateful.get_responses(cat).values == [3]
        Stateful.set_item_bank!(cat, binary)
        Stateful.add_response!(cat, 3, false)
        @test Stateful.get_responses(cat).rt isa BooleanResponse
        @test Stateful.get_responses(cat).values == [false]
    end
    probit = GRMItemBank(steps; distribution = Normal())
    @test_throws ArgumentError mirt.prepare_item_bank_params(probit)
    @test_throws ArgumentError require_catr().prepare_item_bank_params(probit)
end

@testset "Graded mirtCAT criteria" begin
    mirt = require_mirtcat()
    bank = dummy_item_bank(Xoshiro(42), GRMItemBank, 8)
    model = mirt.prepare_item_bank_params(bank)
    for criteria in ("MEPV", "MEI", "MLWI", "MPWI")
        design, _ = mirt.make_mirtcat(model; criteria, method = "EAP", quadpts = 19)
        cat = mirt.StatefulMirtCatNoRollbacks(design)
        Stateful.add_response!(cat, 1, 2)
        @test all(isfinite, Stateful.item_criteria(cat)[2:end])
        @test Stateful.next_item(cat) in 2:length(bank)
    end
    # Two-category graded items still use 1:2, including via a raw mirt model.
    binary_steps = GRMItemBank(Thresholds([[0.1] for _ in 1:6]))
    raw = mirt.prepare_item_bank_params(binary_steps)
    design, _ = mirt.make_mirtcat(raw; criteria = "MI", method = "MAP", design = (; max_items = 2))
    loop = Sim.CatLoop(; rules = design, get_response = (i, label) -> 2)
    history, _ = Sim.run_cat(loop)
    @test history.rt isa MultinomialResponse
    @test history.values == [2, 2]
end
