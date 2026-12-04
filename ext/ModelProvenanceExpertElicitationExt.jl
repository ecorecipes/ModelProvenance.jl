module ModelProvenanceExpertElicitationExt

using ExpertElicitation: ExpertElicitation, ElicitationProtocolCard, FittedElicitation,
    IDEAScorecard, IDEASummary, IDEATargetComparison, LinearPool, LogarithmicPool,
    MedianPool
using ModelProvenance: ModelProvenance, LiteratureParameter

const _VALID_IDEA_WEIGHTINGS = (:performance, :equal_mean, :median, :trimmed_mean)

function _extract_target_triple(tc::IDEATargetComparison, weighting::Symbol)::Tuple{Float64, Float64, Float64}
    weighting in _VALID_IDEA_WEIGHTINGS ||
        throw(
        ArgumentError(
            "weighting must be one of $_VALID_IDEA_WEIGHTINGS; got :$weighting"
        )
    )
    lo, best, hi = if weighting === :performance
        (tc.perf_weighted_low, tc.perf_weighted_best, tc.perf_weighted_high)
    elseif weighting === :equal_mean
        (tc.equal_mean_low, tc.equal_mean_best, tc.equal_mean_high)
    elseif weighting === :median
        (tc.median_low, tc.median_best, tc.median_high)
    else
        (tc.trimmed_mean_low, tc.trimmed_mean_best, tc.trimmed_mean_high)
    end
    # Ensure exact interval order in case of floating-point rounding
    lo_f = min(Float64(lo), Float64(best), Float64(hi))
    hi_f = max(Float64(lo), Float64(best), Float64(hi))
    best_f = clamp(Float64(best), lo_f, hi_f)
    return best_f, lo_f, hi_f
end

function _extract_estimate_triple(est, ci::Float64)::Tuple{Float64, Float64, Float64}
    if est isa IDEASummary
        return Float64(est.group_best), Float64(est.group_low), Float64(est.group_high)
    elseif est isa IDEATargetComparison
        return _extract_target_triple(est, :performance)
    elseif est isa FittedElicitation
        alpha = 0.5 * (1.0 - ci)
        qfn = ExpertElicitation.Distributions.quantile
        lo = Float64(qfn(est.distribution, alpha))
        mid = Float64(qfn(est.distribution, 0.5))
        hi = Float64(qfn(est.distribution, 1.0 - alpha))
        return mid, lo, hi
    elseif est isa Union{LinearPool, LogarithmicPool, MedianPool}
        alpha = 0.5 * (1.0 - ci)
        qfn = ExpertElicitation.Distributions.quantile
        lo = Float64(qfn(est, alpha))
        mid = Float64(qfn(est, 0.5))
        hi = Float64(qfn(est, 1.0 - alpha))
        return mid, lo, hi
    elseif est isa NamedTuple
        lo = hasproperty(est, :lower) ? Float64(est.lower) :
            (
                hasproperty(est, :low) ? Float64(est.low) :
                throw(ArgumentError("estimate NamedTuple must provide :lower or :low"))
            )
        hi = hasproperty(est, :upper) ? Float64(est.upper) :
            (
                hasproperty(est, :high) ? Float64(est.high) :
                throw(ArgumentError("estimate NamedTuple must provide :upper or :high"))
            )
        val = hasproperty(est, :value) ? Float64(est.value) :
            (
                hasproperty(est, :best) ? Float64(est.best) :
                (
                    hasproperty(est, :median) ? Float64(est.median) :
                    throw(ArgumentError("estimate NamedTuple must provide :value, :best, or :median"))
                )
            )
        return val, lo, hi
    elseif est isa Tuple{Real, Real, Real}
        lo, val, hi = Float64(est[1]), Float64(est[2]), Float64(est[3])
        return val, lo, hi
    end
    throw(
        ArgumentError(
            "unsupported estimate type $(typeof(est)); expected IDEASummary, " *
                "IDEATargetComparison, FittedElicitation, opinion pool, NamedTuple, or (lower, value, upper) Tuple"
        )
    )
end

function _card_note(card::ElicitationProtocolCard, extra_note::AbstractString)::String
    parts = String[
        "protocol=:$(card.protocol)",
        "study=:$(card.study_name)",
        "$(length(card.experts)) experts",
        "$(card.n_rounds) round(s)",
        "$(card.n_seed_questions) seed(s)",
        "aggregation=:$(card.aggregation_method)",
    ]
    isempty(card.facilitator) || push!(parts, "facilitator=$(card.facilitator)")
    base = "Structured elicitation (" * join(parts, ", ") * ")"
    isempty(card.notes) || (base *= "; " * card.notes)
    isempty(extra_note) || (base *= "; " * String(extra_note))
    return base
end

function _parameter_from_idea_scorecard(
        scorecard::IDEAScorecard,
        question_id::Union{Symbol, AbstractString};
        weighting::Symbol = :performance,
        units::AbstractString = "dimensionless",
        label::Union{Nothing, AbstractString} = nothing,
        citation_keys::AbstractVector{<:AbstractString} = String["Hemming2018PLOS"],
        source_system::AbstractString = scorecard.workshop_title,
        uncertainty_axis::Symbol = :epistemic,
        transfer_bias_note::AbstractString = "",
        notes::AbstractString = ""
    )::LiteratureParameter
    qid = Symbol(question_id)
    tc_match = nothing
    for tc in scorecard.target_comparisons
        if tc.question_id === qid
            tc_match = tc
            break
        end
    end
    tc_match === nothing &&
        throw(
        ArgumentError(
            "target question :$qid not found in IDEAScorecard \"$(scorecard.workshop_title)\""
        )
    )
    val, lo, hi = _extract_target_triple(tc_match, weighting)
    lbl = label === nothing ? tc_match.prompt : String(label)
    ci_pct = Int(round(100.0 * tc_match.target_confidence))
    dm_cal = round(scorecard.cooke_result.dm_calibration; digits = 4)
    auto_note = "IDEA scorecard \"$(scorecard.workshop_title)\" (round=$(scorecard.round), " *
        "$(length(scorecard.expert_scores)) experts, $(scorecard.n_seeds) seeds, " *
        "weighting=:$weighting, $(ci_pct)% CI, family=:$(tc_match.distribution_family), " *
        "Cooke DM cal=$dm_cal)"
    full_note = isempty(notes) ? auto_note : auto_note * "; " * String(notes)
    return LiteratureParameter(
        qid,
        lbl,
        val,
        lo,
        hi,
        units,
        :expert_elicitation,
        citation_keys,
        source_system,
        full_note;
        uncertainty_axis,
        transfer_bias_note
    )
end

function _parameter_from_idea_scorecard(
        scorecard::IDEAScorecard;
        kwargs...
    )::LiteratureParameter
    length(scorecard.target_comparisons) == 1 ||
        throw(
        ArgumentError(
            "IDEAScorecard has $(length(scorecard.target_comparisons)) target questions; specify question_id explicitly"
        )
    )
    return _parameter_from_idea_scorecard(
        scorecard, scorecard.target_comparisons[1].question_id; kwargs...
    )
end

function _parameter_from_idea_scorecard(
        tc::IDEATargetComparison;
        weighting::Symbol = :performance,
        units::AbstractString = "dimensionless",
        label::Union{Nothing, AbstractString} = nothing,
        citation_keys::AbstractVector{<:AbstractString} = String["Hemming2018PLOS"],
        source_system::AbstractString = "IDEA expert elicitation panel",
        uncertainty_axis::Symbol = :epistemic,
        transfer_bias_note::AbstractString = "",
        notes::AbstractString = ""
    )::LiteratureParameter
    val, lo, hi = _extract_target_triple(tc, weighting)
    lbl = label === nothing ? tc.prompt : String(label)
    ci_pct = Int(round(100.0 * tc.target_confidence))
    auto_note = "IDEA target comparison (weighting=:$weighting, $(ci_pct)% CI, " *
        "scale=:$(tc.scale), family=:$(tc.distribution_family))"
    full_note = isempty(notes) ? auto_note : auto_note * "; " * String(notes)
    return LiteratureParameter(
        tc.question_id,
        lbl,
        val,
        lo,
        hi,
        units,
        :expert_elicitation,
        citation_keys,
        source_system,
        full_note;
        uncertainty_axis,
        transfer_bias_note
    )
end

function _from_elicitation_card(
        card::ElicitationProtocolCard,
        target::Symbol,
        value::Real,
        lower::Real,
        upper::Real;
        label::AbstractString = String(target),
        units::AbstractString = "dimensionless",
        citation_keys::AbstractVector{<:AbstractString} = String[String(card.study_name)],
        source_system::AbstractString = "Elicitation panel ($(card.study_name))",
        uncertainty_axis::Symbol = :epistemic,
        transfer_bias_note::AbstractString = "",
        notes::AbstractString = ""
    )::LiteratureParameter
    return LiteratureParameter(
        target,
        label,
        value,
        lower,
        upper,
        units,
        :expert_elicitation,
        citation_keys,
        source_system,
        _card_note(card, notes);
        uncertainty_axis,
        transfer_bias_note
    )
end

function _from_elicitation_card(
        card::ElicitationProtocolCard,
        summary::IDEASummary;
        label::AbstractString = String(summary.variable),
        units::AbstractString = "dimensionless",
        citation_keys::AbstractVector{<:AbstractString} = String[String(card.study_name)],
        source_system::AbstractString = "Elicitation panel ($(card.study_name))",
        uncertainty_axis::Symbol = :epistemic,
        transfer_bias_note::AbstractString = "",
        notes::AbstractString = ""
    )::LiteratureParameter
    ci_pct = Int(round(100.0 * summary.target_confidence))
    extra = "IDEA $(ci_pct)% CI, scale=:$(summary.scale), method=:$(summary.method)"
    full_extra = isempty(notes) ? extra : extra * "; " * String(notes)
    return _from_elicitation_card(
        card,
        summary.variable,
        summary.group_best,
        summary.group_low,
        summary.group_high;
        label,
        units,
        citation_keys,
        source_system,
        uncertainty_axis,
        transfer_bias_note,
        notes = full_extra
    )
end

function _from_elicitation_card(
        card::ElicitationProtocolCard,
        scorecard::IDEAScorecard;
        weighting::Symbol = :performance,
        units::AbstractDict = Dict{Symbol, String}(),
        labels::AbstractDict = Dict{Symbol, String}(),
        citation_keys::AbstractVector{<:AbstractString} = String[String(card.study_name)],
        source_system::AbstractString = scorecard.workshop_title,
        uncertainty_axis::Symbol = :epistemic,
        transfer_bias_note::AbstractString = "",
        notes::AbstractString = ""
    )::Vector{LiteratureParameter}
    tc_map = Dict{Symbol, IDEATargetComparison}(
        tc.question_id => tc for tc in scorecard.target_comparisons
    )
    target_order = Symbol[v for v in card.target_variables if haskey(tc_map, v)]
    if isempty(target_order)
        target_order = Symbol[tc.question_id for tc in scorecard.target_comparisons]
    end
    isempty(target_order) &&
        throw(ArgumentError("IDEAScorecard contains no target questions to convert"))
    out = LiteratureParameter[]
    sizehint!(out, length(target_order))
    card_ctx = _card_note(card, notes)
    for qid in target_order
        u = get(units, qid, get(units, String(qid), "dimensionless"))
        lbl = haskey(labels, qid) ? String(labels[qid]) :
            (haskey(labels, String(qid)) ? String(labels[String(qid)]) : nothing)
        push!(
            out,
            _parameter_from_idea_scorecard(
                scorecard,
                qid;
                weighting,
                units = String(u),
                label = lbl,
                citation_keys,
                source_system,
                uncertainty_axis,
                transfer_bias_note,
                notes = card_ctx
            )
        )
    end
    return out
end

function _from_elicitation_card(
        card::ElicitationProtocolCard,
        estimates::AbstractDict;
        ci::Real = 0.8,
        units::AbstractDict = Dict{Symbol, String}(),
        labels::AbstractDict = Dict{Symbol, String}(),
        citation_keys::AbstractVector{<:AbstractString} = String[String(card.study_name)],
        source_system::AbstractString = "Elicitation panel ($(card.study_name))",
        uncertainty_axis::Symbol = :epistemic,
        transfer_bias_note::AbstractString = "",
        notes::AbstractString = ""
    )::Vector{LiteratureParameter}
    ci_f = Float64(ci)
    (isfinite(ci_f) && 0.0 < ci_f < 1.0) ||
        throw(ArgumentError("ci must lie strictly in (0, 1); got $ci"))
    est_map = Dict{Symbol, Any}(Symbol(k) => v for (k, v) in pairs(estimates))
    order = Symbol[v for v in card.target_variables if haskey(est_map, v)]
    for k in sort!(collect(keys(est_map)))
        k in order || push!(order, k)
    end
    isempty(order) && throw(ArgumentError("estimates dictionary is empty"))
    out = LiteratureParameter[]
    sizehint!(out, length(order))
    for v in order
        val, lo, hi = _extract_estimate_triple(est_map[v], ci_f)
        u = get(units, v, get(units, String(v), "dimensionless"))
        lbl = get(labels, v, get(labels, String(v), String(v)))
        push!(
            out,
            _from_elicitation_card(
                card, v, val, lo, hi;
                label = String(lbl),
                units = String(u),
                citation_keys,
                source_system,
                uncertainty_axis,
                transfer_bias_note,
                notes
            )
        )
    end
    return out
end

function _from_elicitation_card(
        card::ElicitationProtocolCard;
        kwargs...
    )::Vector{LiteratureParameter}
    if haskey(card.diagnostics, :estimates) && card.diagnostics[:estimates] isa AbstractDict
        return _from_elicitation_card(card, card.diagnostics[:estimates]; kwargs...)
    end
    found = Dict{Symbol, Any}()
    for v in card.target_variables
        if haskey(card.diagnostics, v)
            found[v] = card.diagnostics[v]
        end
    end
    isempty(found) &&
        throw(
        ArgumentError(
            "ElicitationProtocolCard :$(card.study_name) has no numeric estimates in " *
                "diagnostics; pass an IDEAScorecard, IDEASummary, estimates Dict, or (target, value, lower, upper)"
        )
    )
    return _from_elicitation_card(card, found; kwargs...)
end

end # module ModelProvenanceExpertElicitationExt
