using CondaPkg

CondaPkg.activate!(ENV)

using Test
using ComputerAdaptiveTesting: require_testext
using FittedItemBanks.DummyData: dummy_item_bank
using FittedItemBanks: ItemBank3PL, ItemBank4PL
using Random: Xoshiro
using RIrtWrappers: require_mirtcat, require_catr

MirtCAT = require_mirtcat()
CatR = require_catr()
TestExt = require_testext()

rng = Xoshiro(42)

item_bank = dummy_item_bank(rng, ItemBank3PL, 4)

@testset "MirtCAT" begin
    cat = MirtCAT.StatefulMirtCatWithRollbacks(MirtCAT.make_mirtcat(
        item_bank;
        criteria="MEPV",
        method="EAP",
        start_item=1
    )[1])

    @testset "Item bank" begin
        TestExt.test_stateful_cat_item_bank_1d_dich_ib(cat, item_bank)
    end

    TestExt.test_stateful_cat_1d_dich_ib(
        cat,
        4
    )
end

@testset "CatR" begin
    cat = CatR.StatefulCatR(
        item_bank;
        start_item=1,
        criterion="MEPV",
        method="EAP",
    )

    @testset "Item bank" begin
        TestExt.test_stateful_cat_item_bank_1d_dich_ib(cat, item_bank)
    end

    TestExt.test_stateful_cat_1d_dich_ib(
        cat,
        4;
        supports_ranked_and_criteria = false
    )
end

@testset "Extra item bank tests" begin
    extra_item_bank = dummy_item_bank(rng, ItemBank4PL, 10)

    @testset "MirtCAT" begin
        cat = MirtCAT.StatefulMirtCatWithRollbacks(MirtCAT.make_mirtcat(
            extra_item_bank;
            criteria="MEPV",
            method="EAP",
            start_item=1
        )[1])
        TestExt.test_stateful_cat_item_bank_1d_dich_ib(cat, extra_item_bank)
    end

    @testset "CatR" begin
        cat = CatR.StatefulCatR(
            extra_item_bank;
            start_item=1,
            criterion="MEPV",
            method="EAP",
        )
        TestExt.test_stateful_cat_item_bank_1d_dich_ib(cat, extra_item_bank)
    end

    item_bank_2d = dummy_item_bank(rng, ItemBank3PL, 4, 2)

    @testset "MirtCAT 2D item bank" begin
        cat = MirtCAT.StatefulMirtCatWithRollbacks(MirtCAT.make_mirtcat(
            item_bank_2d;
            criteria="Drule",
            method="EAP",
            start_item=1
        )[1])

        points = [-0.78, 0.0, 0.78]
        points = [[x, y] for x in points for y in points]
        TestExt.test_stateful_cat_item_bank_1d_dich_ib(
            cat,
            item_bank_2d,
            points
        )
    end
end
