# These tests should be in ComputerAdaptiveTesting.jl really...

using CondaPkg
CondaPkg.activate!(ENV)

using ComputerAdaptiveTesting.Compat: MirtCAT as MirtCATCompat, CatR as CatRCompat
using FittedItemBanks.DummyData: dummy_item_bank
using FittedItemBanks: ItemBank4PL
using Random: Xoshiro
using RIrtWrappers: require_mirtcat, require_catr
using ComputerAdaptiveTesting: Stateful, require_testext


MirtCAT = require_mirtcat()
CatR = require_catr()
TestExt = require_testext()

rng = Xoshiro(42)

item_bank = dummy_item_bank(rng, ItemBank4PL, 10)

@testset "MirtCAT 1 dim $method" for method in ["EAP", "ML", "MAP"]
    mirtcat = MirtCAT.StatefulMirtCatNoRollbacks(MirtCAT.make_mirtcat(
        item_bank;
        criteria="MEPV",
        method,
        start_item=1
    )[1])
    compatcat = Stateful.StatefulCatRules(
        MirtCATCompat.assemble_rules(; criteria="MEPV", method, start_item=1),
        item_bank
    )
    TestExt.test_ability(mirtcat, compatcat, 10)
end

@testset "CatR 1 dim $method" for method in ["BM", "ML", "EAP"]
    catr = CatR.StatefulCatR(
        item_bank;
        start_item=1,
        criterion="MEPV",
        method=method,
    )
    compatcat = Stateful.StatefulCatRules(
        CatRCompat.assemble_rules(; criterion="MEPV", method, start_item=1),
        item_bank
    )
    TestExt.test_ability(catr, compatcat, 10)
end

item_bank_2d = dummy_item_bank(rng, ItemBank4PL, 10, 2)

# "EAP", "ML", "MAP"
@testset "MirtCAT 2 dim $method" for method in ["MAP"]
    mirtcat = MirtCAT.StatefulMirtCatNoRollbacks(MirtCAT.make_mirtcat(
        item_bank_2d;
        criteria="Drule",
        method,
        start_item=1
    )[1])
    compatcat = Stateful.StatefulCatRules(
        MirtCATCompat.assemble_rules(; criteria="Drule", method, start_item=1, ncomp=2),
        item_bank_2d
    )
    TestExt.test_ability(mirtcat, compatcat, 10)
end
