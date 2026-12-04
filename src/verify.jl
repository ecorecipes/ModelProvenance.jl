# Fail-closed provenance verification over EvidenceLedger and duck-typed structs.

"""
    verify_provenance(ledger; require_gaps = true) -> NamedTuple

Audit internal evidentiary consistency of an [`EvidenceLedger`](@ref) or any duck-typed
struct exposing `.parameters`, `.knowledge_gaps`, and `.key_citations` (such as
`EcologicalCaseStudies.CaseStudySpec`).

Checks:
1. Unique parameter identifiers (`p.name`), valid evidence grades, valid uncertainty axes,
   finite ordered intervals (`lower <= value <= upper`), and at least one BibTeX citation
   key on every non-`:knowledge_gap` parameter.
2. Unique knowledge-gap identifiers (`g.id`), valid priorities, valid gap classes, valid
   uncertainty axes, and finite nonnegative `estimated_study_cost` when present.
3. Every parametric gap references an existing parameter name; non-parametric gaps target
   either a known parameter or one of `:structural`, `:observational_proxy`, or
   `:governance_value_frame`.
4. Every `:knowledge_gap` parameter is backed by at least one [`KnowledgeGap`](@ref).
5. When `require_gaps = true` (default), at least one explicit [`KnowledgeGap`](@ref) is
   documented.

Throws [`ProvenanceValidationError`](@ref) on any violation. Returns a `NamedTuple` with
`id`, `n_parameters`, `n_gaps`, `grade_counts`, `gap_class_counts`,
`uncertainty_axis_counts`, and `non_empirical_share` (preserving full backwards
compatibility with `EcologicalCaseStudies.verify_provenance`).
"""
function verify_provenance(ledger; require_gaps::Bool = true)
    _check_ledger_protocol(ledger)
    lid = _ledger_id(ledger)

    pnames = Set{Symbol}()
    for p in ledger.parameters
        pname = Symbol(p.name)
        if pname in pnames
            throw(
                ProvenanceValidationError(
                    lid, pname, "duplicate parameter :$pname in :$lid"
                )
            )
        end
        push!(pnames, pname)

        g = Symbol(p.grade)
        g in VALID_EVIDENCE_GRADES ||
            throw(
            ProvenanceValidationError(
                lid, pname,
                "parameter :$pname has invalid evidence grade :$g in :$lid"
            )
        )
        ax = _param_axis(p)
        ax in VALID_UNCERTAINTY_AXES ||
            throw(
            ProvenanceValidationError(
                lid, pname,
                "parameter :$pname has invalid uncertainty_axis :$ax in :$lid"
            )
        )
        vf, lf, uf = Float64(p.value), Float64(p.lower), Float64(p.upper)
        (isfinite(vf) && isfinite(lf) && isfinite(uf)) ||
            throw(
            ProvenanceValidationError(
                lid, pname, "parameter :$pname value/bounds must be finite in :$lid"
            )
        )
        lf <= vf <= uf ||
            throw(
            ProvenanceValidationError(
                lid, pname,
                "parameter :$pname must satisfy lower ($lf) <= value ($vf) <= upper ($uf) in :$lid"
            )
        )
        if g !== :knowledge_gap && isempty(p.citation_keys)
            throw(
                ProvenanceValidationError(
                    lid, pname,
                    "non-gap parameter :$pname must cite at least one BibTeX key in :$lid"
                )
            )
        end
    end

    gids = Set{Symbol}()
    gap_params = Set{Symbol}()
    for g in ledger.knowledge_gaps
        gid = Symbol(g.id)
        if gid in gids
            throw(
                ProvenanceValidationError(
                    lid, gid, "duplicate knowledge gap :$gid in :$lid"
                )
            )
        end
        push!(gids, gid)

        pr = Symbol(g.priority)
        pr in VALID_PRIORITIES ||
            throw(
            ProvenanceValidationError(
                lid, gid, "knowledge gap :$gid has invalid priority :$pr in :$lid"
            )
        )
        gc = _gap_class(g)
        gc in VALID_GAP_CLASSES ||
            throw(
            ProvenanceValidationError(
                lid, gid, "knowledge gap :$gid has invalid gap_class :$gc in :$lid"
            )
        )
        ax = _gap_axis(g)
        ax in VALID_UNCERTAINTY_AXES ||
            throw(
            ProvenanceValidationError(
                lid, gid, "knowledge gap :$gid has invalid uncertainty_axis :$ax in :$lid"
            )
        )
        cost = _gap_cost(g)
        if cost !== nothing && (!isfinite(cost) || cost < 0.0)
            throw(
                ProvenanceValidationError(
                    lid, gid,
                    "knowledge gap :$gid has invalid estimated_study_cost $cost in :$lid"
                )
            )
        end

        target_param = Symbol(g.parameter)
        push!(gap_params, target_param)
        if gc === :parametric && target_param in _NON_PARAMETRIC_TARGETS
            throw(
                ProvenanceValidationError(
                    lid, gid,
                    "parametric knowledge gap :$gid cannot use non-parametric target :$target_param in :$lid"
                )
            )
        end
        if !(target_param in _NON_PARAMETRIC_TARGETS) && !(target_param in pnames)
            throw(
                ProvenanceValidationError(
                    lid, gid,
                    "knowledge gap :$gid references unknown parameter :$target_param in :$lid"
                )
            )
        end
    end

    for p in ledger.parameters
        if Symbol(p.grade) === :knowledge_gap && !(Symbol(p.name) in gap_params)
            throw(
                ProvenanceValidationError(
                    lid, Symbol(p.name),
                    "parameter :$(p.name) has grade :knowledge_gap but no matching KnowledgeGap in :$lid"
                )
            )
        end
    end

    if require_gaps && isempty(ledger.knowledge_gaps)
        throw(
            ProvenanceValidationError(
                lid, lid, "ledger :$lid must document at least one explicit KnowledgeGap"
            )
        )
    end

    gcounts = grade_counts(ledger)
    ccounts = gap_class_counts(ledger)
    ucounts = uncertainty_axis_counts(ledger; scope = :all)
    nes = non_empirical_share(ledger)

    return (;
        id = lid,
        n_parameters = length(ledger.parameters),
        n_gaps = length(ledger.knowledge_gaps),
        grade_counts = gcounts,
        gap_class_counts = ccounts,
        uncertainty_axis_counts = ucounts,
        non_empirical_share = nes,
    )
end
