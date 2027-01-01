module CatR

using ComputerAdaptiveTesting: Stateful
using ComputerAdaptiveTesting.Responses: BareResponses, Response, add_response!, pop_response!
using FittedItemBanks: AbstractItemBank, BooleanResponse

using DocStringExtensions
using RCall
using StaticArrays: SVector, @SVector

include("./conversion.jl")

const r_library_loaded = Ref{Bool}(false)

function r_helpers()
    R"""
    extract_items <- function(item_bank, indices) {
        return (item_bank[indices,,drop=FALSE])
    }
    L <- function(th, it, x, D, model) {
        if (!length(x)) return(1)
        p <- Pi(th, it, D=D, model=model)$Pi
        if (is.null(model)) return(prod(p^x * (1-p)^(1-x)))
        prod(p[cbind(seq_along(x), x+1L)])
    }
    likelihood <- function(ths, it, x, D, model) {
        res<-NULL
        for (i in 1:length(ths)) res[i]<-L(ths[i],it,x,D,model)
        return(res)
    }
    posterior_likelihood <- function(priorDist, priorPar, ths, it, x, D, model) {
        res<-NULL
        for (i in 1:length(ths)) res[i]<-switch(
            priorDist,
            norm=dnorm(ths[i],priorPar[1],priorPar[2])*L(ths[i],it,x,D,model),
            unif=dunif(ths[i],priorPar[1],priorPar[2])*L(ths[i],it,x,D,model),
            Jeffreys=sqrt(sum(Ii(ths[i],it,D=D,model=model)$Ii))*L(ths[i],it,x,D,model)
        )
        return(res)
    }
    """
end

function ensure_r_library_loaded()
    if r_library_loaded[]
        return
    end
    R"library(catR)"
    r_helpers()
    r_library_loaded[] = true
end

"""
$(TYPEDEF)
```julia
function StatefulCatR(
    item_bank;
    start_item=1,
    criterion,
    method,
    prior_dist="norm",
    prior_par=@SVector(0.0, 1.0)
)
```

The `StatefulCatR` type implements the
[ComputerAdaptiveTesting.Stateful](@extref) interface using the functions
provided by the `catR` R package.

The `item_bank` can be any
supported implementation of [FittedItemBanks.AbstractItemBank](@extref) or a raw R
object supported by `catR`.

The `criterion`, `method`, `start_item` will be passed to `catR`'s `nextItem`
function, while `method` will be passed to `thetaEst`.
"""
@kwdef mutable struct StatefulCatR <: Stateful.StatefulCat
    item_bank::RObject
    model::Union{Nothing, String}
    counts::Union{Nothing, Vector{Int}}
    start_item::Int
    criterion::String # criterion for next item rule
    method::String # method for theta estimation
    d_constant::Float64
    prior_dist::String # prior distribution for likelihood
    prior_par::SVector{2, Float64} # parameters for prior distribution
    info_type::String # "observed" or "Fisher"
    responses::BareResponses
    theta::RObject # cached theta estimate
    lower::Float64 # lower bound for integration
    upper::Float64 # upper bound for integration
    nqp::Int # number of quadrature points for integration
end

function StatefulCatR(
    item_bank;
    start_item=1,
    criterion,
    method,
    prior_dist="norm",
    prior_par=@SVector[0.0, 1.0],
    info_type="observed",
    lower=-4.0,
    upper=4.0,
    nqp=33
)
    StatefulCatR(;
        prepare_bank(item_bank)...,
        start_item,
        criterion,
        method,
        prior_dist,
        prior_par,
        info_type,
        theta=R"NA",
        lower,
        upper,
        nqp
    )
end

function _get_par_int(config::StatefulCatR)
    return [
        config.lower,
        config.upper,
        config.nqp
    ]
end

function r_responses(config::StatefulCatR)
    values = config.responses.values
    return isnothing(config.counts) ? values : values .- 1
end

function _update_theta_est(config::StatefulCatR)
    ensure_r_library_loaded()
    config.theta = R"""
    thetaEst(
        extract_items($(config.item_bank), $(config.responses.indices)),
        $(r_responses(config)),
        D=$(config.d_constant), model=$(config.model),
        method=$(config.method),
        priorDist=$(config.prior_dist),
        priorPar=$(config.prior_par),
        parInt=$(_get_par_int(config))
    )
    """
end

function Stateful.next_item(config::StatefulCatR)
    ensure_r_library_loaded()
    if length(config.responses.indices) == 0
        return config.start_item
    else
        return rcopy(R"""
        nextItem(
            $(config.item_bank),
            theta=$(config.theta),
            out=$(config.responses.indices),
            x=$(r_responses(config)),
            D=$(config.d_constant), model=$(config.model),
            criterion=$(config.criterion),
            method=$(config.method),
            priorDist=$(config.prior_dist),
            priorPar=$(config.prior_par),
            infoType=$(config.info_type),
            parInt=$(_get_par_int(config))
        )$item
        """)
    end
end

function Stateful.add_response!(config::StatefulCatR, index, response)
    r_response(config.counts, index, response) # validate before mutating history
    add_response!(config.responses, Response(
        config.responses.rt,
        index,
        response
    ))
    _update_theta_est(config)
end

function Stateful.rollback!(config::StatefulCatR)
    pop_response!(config.responses)
    isempty(config.responses.indices) && return Stateful.reset!(config)
    _update_theta_est(config)
end

function Stateful.reset!(config::StatefulCatR)
    empty!(config.responses)
    config.theta = R"NA"
end

function Stateful.set_item_bank!(config::StatefulCatR, item_bank)
    bank = prepare_bank(item_bank)
    config.item_bank = bank.item_bank
    config.d_constant = bank.d_constant
    config.model = bank.model
    config.counts = bank.counts
    config.responses = bank.responses
    config.theta = R"NA"
end

function Stateful.get_responses(config::StatefulCatR)
    return config.responses
end

function Stateful.get_ability(config::StatefulCatR)
    return (rcopy(config.theta), nothing)
end

function Stateful.likelihood(config::StatefulCatR, ability)
    ensure_r_library_loaded()
    if config.method in ("EAP", "BM")
        rcopy(R"""
        posterior_likelihood(
            $(config.prior_dist),
            $(config.prior_par),
            $ability,
            extract_items($(config.item_bank), $(config.responses.indices)),
            x=$(r_responses(config)),
            D=$(config.d_constant), model=$(config.model)
        )
        """)
    else
        rcopy(R"""
        likelihood(
            $ability,
            extract_items($(config.item_bank), $(config.responses.indices)),
            x=$(r_responses(config)),
            D=$(config.d_constant), model=$(config.model)
        )
        """)
    end
end

function Stateful.item_bank_size(config::StatefulCatR)
    rcopy(R"""nrow($(config.item_bank))""")
end

function Stateful.item_response_functions(config::StatefulCatR, index, ability)
    ensure_r_library_loaded()
    prob = rcopy(R"""
    item <- $(config.item_bank)[$index,]
    Pi($ability, item, D=$(config.d_constant), model=$(config.model))$Pi
    """)
    isnothing(config.counts) || return prob[1:config.counts[index]]
    return [1 - prob, prob]
end

end
