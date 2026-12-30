using CondaPkg

CondaPkg.activate!(ENV)

using DataFrames
using FittedItemBanks: AbstractItemBank, ItemResponse, resp_vec, domdims,
                       MonotonicPolynomial, BSplinePredictor, SlopeIntercept,
                       ItemBank4PL, GPCMItemBank
using FittedItemBanks.DummyData: dummy_full
using Random
using RIrtWrappers: KernSmoothIRT, Mirt
using Test

rng = Xoshiro(42)
_, _, dich_responses = dummy_full(rng, ItemBank4PL; num_questions = 8, num_testees = 500)
const dich_df = DataFrame(Int.(permutedims(dich_responses)), :auto)
# The tests compare probabilities at the fitted coefficients. A coarse EM
# tolerance keeps the fits short without changing the comparison tolerance.
const fit_options = (; return_raw = true, verbose = false, TOL = 0.01)
const mirt_dich_fits = [Mirt.fit_2pl, Mirt.fit_3pl, Mirt.fit_4pl]

function check_probabilities(bank, model, points = (-1.4, -0.5, 0.0, 1.4))
    for i in eachindex(bank), θ in points
        @test resp_vec(ItemResponse(bank, i), θ) ≈ Mirt.probtrace(model, i, θ)
    end
end

@testset "mirt dichotomous fits" for fitter in mirt_dich_fits
    bank, labels, model = fitter(dich_df; fit_options...)
    @test labels == names(dich_df)
    @test domdims(bank) == 0
    check_probabilities(bank, model)
end

@testset "mirt nonlinear fits" for (fitter, predictor) in
        ((Mirt.fit_monopoly, MonotonicPolynomial), (Mirt.fit_spline, BSplinePredictor))
    bank, labels, model = fitter(dich_df; fit_options...)
    @test labels == names(dich_df)
    @test bank.predictor isa predictor
    check_probabilities(bank, model)
end

@testset "mirt vector abilities" for dims in (1, 2)
    bank, labels, model = Mirt.fit_mirt_2pl(dich_df, dims; fit_options...)
    @test labels == names(dich_df)
    @test bank.predictor isa SlopeIntercept
    @test domdims(bank) == dims
    check_probabilities(bank, model, [zeros(dims), [0.4, -1.2][1:dims]])
end

@testset "mirt ordinal models" begin
    _, _, responses = dummy_full(rng, GPCMItemBank; num_questions = 8, num_testees = 500)
    df = DataFrame(permutedims(responses) .- 1, :auto)
    @test !allequal(length.(unique.(eachcol(df))))
    bank, labels, model = Mirt.fit_gpcm(df; fit_options...)
    @test labels == names(df)
    @test domdims(bank) == 0
    check_probabilities(bank, model)
end

@testset "ksirt dichotomous fit" begin
    @test KernSmoothIRT.fit_ks_dichotomous(dich_df)[1] isa AbstractItemBank
end
