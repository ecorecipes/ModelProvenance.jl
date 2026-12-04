module ModelProvenanceDecisionAnalysisExt

using Dates: Dates, DateTime
using DecisionAnalysis: DecisionAnalysis, DecisionProblem, Experiment, RobustVOI,
    VOIEstimate
using ModelProvenance: ModelProvenance, GapVOIRecord, ProvenanceVOIAudit,
    _check_ledger_protocol, _gap_axis, _gap_class, _gap_cost, _ledger_id

function _extract_voi_number(v)::Union{Nothing, Float64}
    v === nothing && return nothing
    if v isa VOIEstimate
        return Float64(v.value)
    elseif v isa RobustVOI
        return Float64(v.value)
    elseif v isa Real
        return Float64(v)
    end
    throw(
        ArgumentError(
            "expected Real, VOIEstimate, RobustVOI, or nothing in voi_summary; got $(typeof(v))"
        )
    )
end

function _normalize_sym_dict(d::AbstractDict)::Dict{Symbol, Any}
    out = Dict{Symbol, Any}()
    for (k, v) in pairs(d)
        out[Symbol(k)] = v
    end
    return out
end

function _lookup_prefixed(
        vs::Dict{Symbol, Any},
        prefixes::Tuple{Vararg{String}},
        candidates::Vector{Symbol}
    )::Tuple{Union{Nothing, Float64}, Union{Nothing, Symbol}}
    for cand in candidates
        for pref in prefixes
            k = Symbol(pref, cand)
            if haskey(vs, k)
                val = vs[k]
                if val === nothing || val isa Real || val isa VOIEstimate || val isa RobustVOI
                    return _extract_voi_number(val), k
                end
            end
        end
    end
    return nothing, nothing
end

function _extract_nested_field(obj, fields::Tuple{Vararg{Symbol}})::Union{Nothing, Float64}
    if obj isa AbstractDict
        for f in fields
            if haskey(obj, f)
                return _extract_voi_number(obj[f])
            elseif haskey(obj, String(f))
                return _extract_voi_number(obj[String(f)])
            end
        end
    elseif obj isa NamedTuple
        for f in fields
            if hasproperty(obj, f)
                return _extract_voi_number(getproperty(obj, f))
            end
        end
    end
    return nothing
end

function _classify_triage(
        evppi::Union{Nothing, Float64},
        evsi::Union{Nothing, Float64},
        enbs::Union{Nothing, Float64},
        tol::Float64
    )::Tuple{Union{Nothing, Bool}, Symbol}
    if evppi === nothing && evsi === nothing && enbs === nothing
        return nothing, :unpriced
    end
    dec_rel = if evppi !== nothing
        evppi > tol
    elseif evsi !== nothing
        evsi > tol
    else
        enbs !== nothing && enbs > tol
    end

    if enbs !== nothing && enbs > tol
        return true, :fund_study
    end
    if evppi !== nothing && evppi <= tol
        return false, :zero_voi_do_not_fund
    end
    if evppi === nothing && evsi !== nothing && evsi <= tol
        return false, :zero_voi_do_not_fund
    end
    if enbs !== nothing && enbs <= tol
        return dec_rel, :redesign_study
    end
    return true, :high_value_unstudied
end

function _audit_provenance_voi(
        ledger,
        voi_summary::AbstractDict;
        tol::Real = 1.0e-9,
        gap_map::AbstractDict = Dict{Symbol, Any}(),
        proxy_experiments::AbstractDict = Dict{Symbol, Any}(),
        reference_experiment::Union{Nothing, Experiment} = nothing,
        audited_at::DateTime = Dates.now()
    )::ProvenanceVOIAudit
    _check_ledger_protocol(ledger)
    tol_f = Float64(tol)
    (isfinite(tol_f) && tol_f >= 0.0) ||
        throw(ArgumentError("tol must be finite and nonnegative; got $tol"))

    vs = _normalize_sym_dict(voi_summary)
    gmap = _normalize_sym_dict(gap_map)
    pexps = _normalize_sym_dict(proxy_experiments)

    evpi_val = nothing
    for k in (:evpi, :evpi_total, :evpi_resilience_collapse, :evpi_trial_design)
        if haskey(vs, k)
            evpi_val = _extract_voi_number(vs[k])
            break
        end
    end

    records = GapVOIRecord[]
    sizehint!(records, length(ledger.knowledge_gaps))
    consumed_enbs_keys = Set{Symbol}()

    n_priced_evppi = 0
    n_zero_evppi = 0
    n_priced_evsi = 0
    n_zero_evsi = 0
    n_priced_enbs = 0
    zero_voi_high = 0
    neg_enbs = 0
    pos_enbs = 0
    unpriced = 0

    for g in ledger.knowledge_gaps
        gid = Symbol(g.id)
        param = Symbol(g.parameter)
        gclass = _gap_class(g)
        gaxis = _gap_axis(g)
        prio = Symbol(g.priority)
        cost = _gap_cost(g)

        cands = Symbol[]
        override = get(gmap, gid, nothing)
        if override isa Symbol || override isa AbstractString
            push!(cands, Symbol(override))
        end
        push!(cands, gid)
        if param !== :structural && !(param in cands)
            push!(cands, param)
        end

        evppi_v = nothing
        evsi_v = nothing
        enbs_v = nothing
        def_v = nothing

        if override isa NamedTuple || override isa AbstractDict
            evppi_v = _extract_nested_field(override, (:evppi,))
            evsi_v = _extract_nested_field(override, (:evsi,))
            enbs_v = _extract_nested_field(override, (:enbs,))
            def_v = _extract_nested_field(override, (:blackwell_deficiency, :deficiency))
            if cost === nothing
                cost = _extract_nested_field(override, (:estimated_study_cost, :study_cost, :cost))
            end
        end

        if haskey(vs, gid) && (vs[gid] isa NamedTuple || vs[gid] isa AbstractDict)
            nested = vs[gid]
            evppi_v === nothing && (evppi_v = _extract_nested_field(nested, (:evppi,)))
            evsi_v === nothing && (evsi_v = _extract_nested_field(nested, (:evsi,)))
            enbs_v === nothing && (enbs_v = _extract_nested_field(nested, (:enbs,)))
            def_v === nothing &&
                (def_v = _extract_nested_field(nested, (:blackwell_deficiency, :deficiency)))
            if cost === nothing
                cost = _extract_nested_field(nested, (:estimated_study_cost, :study_cost, :cost))
            end
        end

        if evppi_v === nothing
            evppi_v, _ = _lookup_prefixed(vs, ("evppi_",), cands)
        end
        if evsi_v === nothing
            evsi_v, _ = _lookup_prefixed(vs, ("evsi_",), cands)
        end
        if enbs_v === nothing
            enbs_v, ek = _lookup_prefixed(vs, ("enbs_",), cands)
            ek === nothing || push!(consumed_enbs_keys, ek)
        end
        if def_v === nothing
            def_v, _ = _lookup_prefixed(
                vs, ("blackwell_deficiency_", "deficiency_"), cands
            )
        end

        if def_v === nothing && reference_experiment !== nothing && haskey(pexps, gid)
            pexp = pexps[gid]
            pexp isa Experiment ||
                throw(
                ArgumentError(
                    "proxy_experiments[:$gid] must be a DecisionAnalysis.Experiment"
                )
            )
            def_v = Float64(DecisionAnalysis.deficiency(pexp, reference_experiment))
        end

        if enbs_v === nothing && evsi_v !== nothing && cost !== nothing
            enbs_v = evsi_v - cost
        end

        dec_rel, status = _classify_triage(evppi_v, evsi_v, enbs_v, tol_f)

        if evppi_v !== nothing
            n_priced_evppi += 1
            evppi_v <= tol_f && (n_zero_evppi += 1)
        end
        if evsi_v !== nothing
            n_priced_evsi += 1
            evsi_v <= tol_f && (n_zero_evsi += 1)
        end
        if enbs_v !== nothing
            n_priced_enbs += 1
            enbs_v < -tol_f && (neg_enbs += 1)
            enbs_v > tol_f && (pos_enbs += 1)
        end
        if status === :unpriced
            unpriced += 1
        end
        if prio === :high && dec_rel === false
            zero_voi_high += 1
        end

        push!(
            records,
            GapVOIRecord(
                gid, param, gclass, gaxis, prio, cost,
                evppi_v, evsi_v, enbs_v, def_v, dec_rel, status
            )
        )
    end

    # Also account for unmatched study-level `enbs_*` entries in `voi_summary`.
    for (k, v) in pairs(vs)
        startswith(String(k), "enbs_") || continue
        k in consumed_enbs_keys && continue
        if v isa Real || v isa VOIEstimate || v isa RobustVOI
            ev = _extract_voi_number(v)
            if ev !== nothing
                n_priced_enbs += 1
                ev < -tol_f && (neg_enbs += 1)
                ev > tol_f && (pos_enbs += 1)
            end
        end
    end

    return ProvenanceVOIAudit(
        _ledger_id(ledger),
        evpi_val,
        tol_f,
        records,
        length(records),
        n_priced_evppi,
        n_zero_evppi,
        n_priced_evsi,
        n_zero_evsi,
        n_priced_enbs,
        zero_voi_high,
        neg_enbs,
        pos_enbs,
        unpriced,
        audited_at
    )
end

function _audit_provenance_voi(
        ledger,
        dp::DecisionProblem;
        partitions::AbstractDict = Dict{Symbol, Any}(),
        experiments::AbstractDict = Dict{Symbol, Any}(),
        reference_experiment::Union{Nothing, Experiment} = nothing,
        tol::Real = 1.0e-9,
        audited_at::DateTime = Dates.now()
    )::ProvenanceVOIAudit
    _check_ledger_protocol(ledger)
    vs = Dict{Symbol, Any}(:evpi => Float64(DecisionAnalysis.evpi(dp)))
    for (k, part) in pairs(partitions)
        vs[Symbol("evppi_", k)] = Float64(DecisionAnalysis.evppi(dp, part))
    end
    pexps = Dict{Symbol, Experiment}()
    for (k, exp) in pairs(experiments)
        exp isa Experiment ||
            throw(ArgumentError("experiments[:$k] must be a DecisionAnalysis.Experiment"))
        ksym = Symbol(k)
        vs[Symbol("evsi_", ksym)] = Float64(DecisionAnalysis.evsi(dp, exp))
        vs[Symbol("enbs_", ksym)] = Float64(DecisionAnalysis.enbs(dp, exp))
        pexps[ksym] = exp
    end
    return _audit_provenance_voi(
        ledger, vs;
        tol, proxy_experiments = pexps, reference_experiment, audited_at
    )
end

end # module ModelProvenanceDecisionAnalysisExt
