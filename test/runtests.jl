using Test
using CondaPkg

CondaPkg.activate!(ENV)

@testset "aqua" begin
    include("./aqua.jl")
end

@testset "jet" begin
    include("./jet.jl")
end

@testset "irt" begin
    include("./irt.jl")
end

# Run the extension tests when a compatible ComputerAdaptiveTesting is available.
if Base.find_package("ComputerAdaptiveTesting") !== nothing
    using ComputerAdaptiveTesting
    include("./cat/roundtrip.jl")

    @testset "cat basic" begin
        include("./cat/basic.jl")
    end

    @testset "cat ability" begin
        include("./cat/ability.jl")
    end

    @testset "cat criteria" begin
        include("./cat/criteria.jl")
    end
end
