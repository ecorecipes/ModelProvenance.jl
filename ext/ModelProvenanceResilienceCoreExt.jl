module ModelProvenanceResilienceCoreExt

using ModelProvenance: ModelProvenance, EvidenceLedger, _check_ledger_protocol, _gap_axis,
    _gap_class, _gap_cost, _ledger_id, _ledger_system, _ledger_title, _param_axis,
    _param_transfer_note, provenance_summary
using ResilienceCore: ResilienceCore, DerivationEvent, ModelLedger

function _grade_to_verification(grade::Symbol)::Symbol
    if grade === :empirical || grade === :meta_analysis
        return :checked_runtime
    elseif grade === :proxy_taxon || grade === :expert_elicitation
        return :heuristic
    end
    return :unverified
end

function _to_derivation_events(ledger; include_gaps::Bool = true)::Vector{DerivationEvent}
    _check_ledger_protocol(ledger)
    lid = _ledger_id(ledger)
    evs = DerivationEvent[]
    sizehint!(
        evs, length(ledger.parameters) + (include_gaps ? length(ledger.knowledge_gaps) : 0)
    )

    for p in ledger.parameters
        g = Symbol(p.grade)
        ax = _param_axis(p)
        bias = _param_transfer_note(p)
        cites = String[String(k) for k in p.citation_keys]
        inputs = Symbol[Symbol(k) for k in cites]
        witness = Dict{Symbol, Any}(
            :record_type => :literature_parameter,
            :ledger_id => lid,
            :grade => g,
            :uncertainty_axis => ax,
            :value => Float64(p.value),
            :lower => Float64(p.lower),
            :upper => Float64(p.upper),
            :units => String(p.units),
            :citation_keys => cites,
            :source_system => String(p.source_system),
            :transfer_bias_note => bias,
        )
        note = "$(p.label) = $(round(Float64(p.value); sigdigits = 4)) " *
            "[$(round(Float64(p.lower); sigdigits = 4)), $(round(Float64(p.upper); sigdigits = 4))] " *
            "$(p.units) (grade=:$g, axis=:$ax)"
        push!(
            evs,
            DerivationEvent(
                :parameterize,
                Symbol(p.name);
                inputs = inputs,
                witness = witness,
                verification = _grade_to_verification(g),
                error_bound = nothing,
                note = note,
            )
        )
    end

    if include_gaps
        for gap in ledger.knowledge_gaps
            gc = _gap_class(gap)
            ax = _gap_axis(gap)
            cost = _gap_cost(gap)
            witness = Dict{Symbol, Any}(
                :record_type => :knowledge_gap,
                :ledger_id => lid,
                :parameter => Symbol(gap.parameter),
                :gap_class => gc,
                :uncertainty_axis => ax,
                :priority => Symbol(gap.priority),
                :estimated_study_cost => cost,
                :how_modelled => String(gap.how_modelled),
                :closure_study => String(gap.closure_study),
            )
            note = "KnowledgeGap (:$gc, priority=:$(gap.priority), axis=:$ax): $(gap.description)"
            push!(
                evs,
                DerivationEvent(
                    :parameterize,
                    Symbol(gap.id);
                    inputs = Symbol[Symbol(gap.parameter)],
                    witness = witness,
                    verification = :unverified,
                    error_bound = nothing,
                    note = note,
                )
            )
        end
    end

    return evs
end

function _record_provenance!(
        model_ledger::ModelLedger, ledger; include_gaps::Bool = true
    )::ModelLedger
    evs = _to_derivation_events(ledger; include_gaps)
    append!(model_ledger.events, evs)
    summary = provenance_summary(ledger)
    model_ledger.metadata[:provenance_id] = summary.id
    model_ledger.metadata[:provenance_title] = _ledger_title(ledger)
    sys = _ledger_system(ledger)
    isempty(sys) || (model_ledger.metadata[:provenance_system] = sys)
    model_ledger.metadata[:n_provenance_parameters] = summary.n_parameters
    model_ledger.metadata[:n_provenance_gaps] = summary.n_gaps
    model_ledger.metadata[:non_empirical_share] = summary.non_empirical_share
    return model_ledger
end

function ResilienceCore.derivation_events(
        ledger::EvidenceLedger; include_gaps::Bool = true
    )
    return _to_derivation_events(ledger; include_gaps)
end

function ResilienceCore.derivation_ledger(
        ledger::EvidenceLedger; include_gaps::Bool = true
    )
    ml = ModelLedger(ledger.id)
    return _record_provenance!(ml, ledger; include_gaps)
end

end # module ModelProvenanceResilienceCoreExt
