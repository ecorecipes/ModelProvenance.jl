# VOI provenance audit result types and zero-overwrite weak-dependency extension stubs.

"""
    GapVOIRecord

Decision-theoretic pricing and triage record pairing a single [`KnowledgeGap`](@ref) with
its optional Expected Value of Partial Perfect Information (`evppi`), Expected Value of
Sample Information (`evsi`), Expected Net Benefit of Sampling (`enbs`), and Blackwell
experiment deficiency (`blackwell_deficiency`).
"""
struct GapVOIRecord
    gap_id::Symbol
    parameter::Symbol
    gap_class::Symbol
    uncertainty_axis::Symbol
    priority::Symbol
    estimated_study_cost::Union{Nothing, Float64}
    evppi::Union{Nothing, Float64}
    evsi::Union{Nothing, Float64}
    enbs::Union{Nothing, Float64}
    blackwell_deficiency::Union{Nothing, Float64}
    decision_relevant::Union{Nothing, Bool}
    triage_status::Symbol
end

function Base.:(==)(a::GapVOIRecord, b::GapVOIRecord)
    return a.gap_id === b.gap_id &&
        a.parameter === b.parameter &&
        a.gap_class === b.gap_class &&
        a.uncertainty_axis === b.uncertainty_axis &&
        a.priority === b.priority &&
        a.estimated_study_cost == b.estimated_study_cost &&
        a.evppi == b.evppi &&
        a.evsi == b.evsi &&
        a.enbs == b.enbs &&
        a.blackwell_deficiency == b.blackwell_deficiency &&
        a.decision_relevant == b.decision_relevant &&
        a.triage_status === b.triage_status
end

function Base.hash(r::GapVOIRecord, h::UInt)
    h = hash(r.gap_id, h)
    h = hash(r.parameter, h)
    h = hash(r.gap_class, h)
    h = hash(r.uncertainty_axis, h)
    h = hash(r.priority, h)
    h = hash(r.estimated_study_cost, h)
    h = hash(r.evppi, h)
    h = hash(r.evsi, h)
    h = hash(r.enbs, h)
    h = hash(r.blackwell_deficiency, h)
    h = hash(r.decision_relevant, h)
    return hash(r.triage_status, h)
end

function Base.show(io::IO, r::GapVOIRecord)
    print(
        io, "GapVOIRecord(:", r.gap_id, ", priority=:", r.priority,
        ", evppi=", r.evppi === nothing ? "nothing" : round(r.evppi; sigdigits = 4),
        ", evsi=", r.evsi === nothing ? "nothing" : round(r.evsi; sigdigits = 4),
        ", enbs=", r.enbs === nothing ? "nothing" : round(r.enbs; sigdigits = 4),
        ", status=:", r.triage_status, ")"
    )
    return nothing
end

"""
    ProvenanceVOIAudit

Structured triage audit produced by [`audit_provenance_voi`](@ref) (via the
`DecisionAnalysis` weak-dependency extension), pairing every [`KnowledgeGap`](@ref) in an
[`EvidenceLedger`](@ref) with decision-theoretic EVPPI, EVSI, ENBS, and Blackwell
deficiency diagnostics.

Implements `Tables.jl` row and column interfaces over `records`. The wall-clock timestamp
`audited_at` is excluded from `==` and `hash`.

# Key Fields
- `ledger_id::Symbol`: audited ledger identifier.
- `evpi::Union{Nothing, Float64}`: headline Expected Value of Perfect Information when
  present in `voi_summary`.
- `tol::Float64`: numerical threshold distinguishing zero from positive VOI.
- `records::Vector{GapVOIRecord}`: per-gap VOI and triage classifications.
- `zero_voi_high_priority_gaps::Int`: count of pre-VOI `:high`-priority gaps whose priced
  EVPPI (or EVSI when EVPPI is absent) collapses to `<= tol`.
- `negative_enbs_studies::Int`: count of costed studies with `enbs < -tol`.
- `positive_enbs_studies::Int`: count of costed studies with `enbs > tol`.
- `unpriced_gaps::Int`: count of gaps lacking any matched VOI metric.
"""
struct ProvenanceVOIAudit
    ledger_id::Symbol
    evpi::Union{Nothing, Float64}
    tol::Float64
    records::Vector{GapVOIRecord}
    n_gaps::Int
    n_priced_evppi::Int
    n_zero_evppi::Int
    n_priced_evsi::Int
    n_zero_evsi::Int
    n_priced_enbs::Int
    zero_voi_high_priority_gaps::Int
    negative_enbs_studies::Int
    positive_enbs_studies::Int
    unpriced_gaps::Int
    audited_at::DateTime
end

Base.length(a::ProvenanceVOIAudit) = length(a.records)
Base.isempty(a::ProvenanceVOIAudit) = isempty(a.records)

function Base.:(==)(a::ProvenanceVOIAudit, b::ProvenanceVOIAudit)
    return a.ledger_id === b.ledger_id &&
        a.evpi == b.evpi &&
        a.tol == b.tol &&
        a.records == b.records &&
        a.n_gaps == b.n_gaps &&
        a.n_priced_evppi == b.n_priced_evppi &&
        a.n_zero_evppi == b.n_zero_evppi &&
        a.n_priced_evsi == b.n_priced_evsi &&
        a.n_zero_evsi == b.n_zero_evsi &&
        a.n_priced_enbs == b.n_priced_enbs &&
        a.zero_voi_high_priority_gaps == b.zero_voi_high_priority_gaps &&
        a.negative_enbs_studies == b.negative_enbs_studies &&
        a.positive_enbs_studies == b.positive_enbs_studies &&
        a.unpriced_gaps == b.unpriced_gaps
end

function Base.hash(a::ProvenanceVOIAudit, h::UInt)
    h = hash(a.ledger_id, h)
    h = hash(a.evpi, h)
    h = hash(a.tol, h)
    h = hash(a.records, h)
    h = hash(a.zero_voi_high_priority_gaps, h)
    h = hash(a.negative_enbs_studies, h)
    return hash(a.positive_enbs_studies, h)
end

function Base.show(io::IO, a::ProvenanceVOIAudit)
    evpi_str = a.evpi === nothing ? "nothing" : string(round(a.evpi; sigdigits = 4))
    print(
        io, "ProvenanceVOIAudit(:", a.ledger_id, ", evpi=", evpi_str, ", gaps=", a.n_gaps,
        ", zero_voi_high=", a.zero_voi_high_priority_gaps, ", neg_enbs=",
        a.negative_enbs_studies, ", pos_enbs=", a.positive_enbs_studies, ")"
    )
    return nothing
end

const _VOI_AUDIT_COLS = (
    :gap_id, :parameter, :gap_class, :uncertainty_axis, :priority,
    :estimated_study_cost, :evppi, :evsi, :enbs, :blackwell_deficiency,
    :decision_relevant, :triage_status,
)

const _VOI_AUDIT_TYPES = (
    Symbol, Symbol, Symbol, Symbol, Symbol,
    Union{Nothing, Float64}, Union{Nothing, Float64}, Union{Nothing, Float64},
    Union{Nothing, Float64}, Union{Nothing, Float64}, Union{Nothing, Bool}, Symbol,
)

Tables.istable(::Type{ProvenanceVOIAudit}) = true
Tables.rowaccess(::Type{ProvenanceVOIAudit}) = true
Tables.columnaccess(::Type{ProvenanceVOIAudit}) = true
Tables.schema(::ProvenanceVOIAudit) = Tables.Schema(_VOI_AUDIT_COLS, _VOI_AUDIT_TYPES)

function Tables.columns(a::ProvenanceVOIAudit)
    n = length(a.records)
    gids = Vector{Symbol}(undef, n)
    params = Vector{Symbol}(undef, n)
    classes = Vector{Symbol}(undef, n)
    axes = Vector{Symbol}(undef, n)
    prios = Vector{Symbol}(undef, n)
    costs = Vector{Union{Nothing, Float64}}(undef, n)
    evppis = Vector{Union{Nothing, Float64}}(undef, n)
    evsis = Vector{Union{Nothing, Float64}}(undef, n)
    enbss = Vector{Union{Nothing, Float64}}(undef, n)
    defs = Vector{Union{Nothing, Float64}}(undef, n)
    rels = Vector{Union{Nothing, Bool}}(undef, n)
    stats = Vector{Symbol}(undef, n)
    for (i, r) in enumerate(a.records)
        gids[i] = r.gap_id
        params[i] = r.parameter
        classes[i] = r.gap_class
        axes[i] = r.uncertainty_axis
        prios[i] = r.priority
        costs[i] = r.estimated_study_cost
        evppis[i] = r.evppi
        evsis[i] = r.evsi
        enbss[i] = r.enbs
        defs[i] = r.blackwell_deficiency
        rels[i] = r.decision_relevant
        stats[i] = r.triage_status
    end
    return NamedTuple{_VOI_AUDIT_COLS}(
        (
            gids, params, classes, axes, prios, costs, evppis, evsis, enbss, defs, rels, stats,
        )
    )
end

function Tables.rows(a::ProvenanceVOIAudit)
    n = length(a.records)
    out = Vector{NamedTuple{_VOI_AUDIT_COLS, Tuple{_VOI_AUDIT_TYPES...}}}(undef, n)
    for (i, r) in enumerate(a.records)
        out[i] = NamedTuple{_VOI_AUDIT_COLS}(
            (
                r.gap_id, r.parameter, r.gap_class, r.uncertainty_axis, r.priority,
                r.estimated_study_cost, r.evppi, r.evsi, r.enbs, r.blackwell_deficiency,
                r.decision_relevant, r.triage_status,
            )
        )
    end
    return out
end

# ==============================================================================
# Zero-overwrite weak-dependency extension stubs (`Base.get_extension`)
# ==============================================================================

"""
    to_derivation_events(ledger; include_gaps = true) -> Vector{ResilienceCore.DerivationEvent}

Convert every parameter (and optionally every [`KnowledgeGap`](@ref)) in `ledger` into
immutable `:parameterize` `ResilienceCore.DerivationEvent` records carrying evidence
grade, uncertainty axis, bounds, citations, and verification tier.

Requires `using ResilienceCore` (extension `ModelProvenanceResilienceCoreExt`).
"""
function to_derivation_events(args...; kwargs...)
    ext = Base.get_extension(ModelProvenance, :ModelProvenanceResilienceCoreExt)
    ext === nothing &&
        throw(MissingProvenanceExtensionError(:to_derivation_events, :ResilienceCore))
    return ext._to_derivation_events(args...; kwargs...)
end

"""
    record_provenance!(model_ledger, ledger; include_gaps = true) -> ResilienceCore.ModelLedger

Append `:parameterize` derivation events produced by [`to_derivation_events`](@ref) into
`model_ledger` in place, update `model_ledger.metadata` with provenance summary fields,
and return `model_ledger`.

Requires `using ResilienceCore` (extension `ModelProvenanceResilienceCoreExt`).
"""
function record_provenance!(args...; kwargs...)
    ext = Base.get_extension(ModelProvenance, :ModelProvenanceResilienceCoreExt)
    ext === nothing &&
        throw(MissingProvenanceExtensionError(:record_provenance!, :ResilienceCore))
    return ext._record_provenance!(args...; kwargs...)
end

"""
    audit_provenance_voi(ledger, voi_summary::AbstractDict; tol = 1e-9,
                         gap_map = Dict{Symbol, Any}(),
                         proxy_experiments = Dict{Symbol, Any}(),
                         reference_experiment = nothing) -> ProvenanceVOIAudit
    audit_provenance_voi(ledger, dp::DecisionAnalysis.DecisionProblem;
                         partitions = Dict{Symbol, Any}(),
                         experiments = Dict{Symbol, Any}(),
                         reference_experiment = nothing,
                         tol = 1e-9) -> ProvenanceVOIAudit

Pair every [`KnowledgeGap`](@ref) in `ledger` with its decision-theoretic `EVPPI`, `EVSI`,
`ENBS`, and optional Blackwell experiment deficiency, flagging zero-VOI high-priority
gaps (`zero_voi_high_priority_gaps`) and negative net-benefit studies
(`negative_enbs_studies`), and returning a `Tables.jl`-compatible
[`ProvenanceVOIAudit`](@ref).

Requires `using DecisionAnalysis` (extension `ModelProvenanceDecisionAnalysisExt`).
"""
function audit_provenance_voi(args...; kwargs...)
    ext = Base.get_extension(ModelProvenance, :ModelProvenanceDecisionAnalysisExt)
    ext === nothing &&
        throw(MissingProvenanceExtensionError(:audit_provenance_voi, :DecisionAnalysis))
    return ext._audit_provenance_voi(args...; kwargs...)
end

"""
    from_elicitation_card(card, estimates_or_scorecard; kwargs...) -> Vector{LiteratureParameter}
    from_elicitation_card(card, target::Symbol, value, lower, upper; kwargs...) -> LiteratureParameter
    from_elicitation_card(card, summary::ExpertElicitation.IDEASummary; kwargs...) -> LiteratureParameter
    from_elicitation_card(card; kwargs...) -> Vector{LiteratureParameter}

Convert a calibrated `ExpertElicitation.ElicitationProtocolCard` (paired with an
`IDEAScorecard`, `IDEASummary`, estimate dictionary, explicit `(value, lower, upper)`
triple, or `card.diagnostics[:estimates]`) into grade-`:expert_elicitation`
[`LiteratureParameter`](@ref) records carrying full workshop provenance.

Requires `using ExpertElicitation` (extension `ModelProvenanceExpertElicitationExt`).
"""
function from_elicitation_card(args...; kwargs...)
    ext = Base.get_extension(ModelProvenance, :ModelProvenanceExpertElicitationExt)
    ext === nothing &&
        throw(MissingProvenanceExtensionError(:from_elicitation_card, :ExpertElicitation))
    return ext._from_elicitation_card(args...; kwargs...)
end

"""
    parameter_from_idea_scorecard(scorecard, question_id; weighting = :performance,
                                  units = "dimensionless", label = nothing,
                                  citation_keys = ["Hemming2018PLOS"],
                                  source_system = scorecard.workshop_title,
                                  uncertainty_axis = :epistemic,
                                  transfer_bias_note = "", notes = "") -> LiteratureParameter
    parameter_from_idea_scorecard(scorecard; kwargs...) -> LiteratureParameter
    parameter_from_idea_scorecard(target_comparison; kwargs...) -> LiteratureParameter

Convert a calibrated target entry from an `ExpertElicitation.IDEAScorecard` (or
`IDEATargetComparison`) directly into a grade-`:expert_elicitation`
[`LiteratureParameter`](@ref), selecting Cooke performance-weighted (`:performance`,
default), equal-weighted mean (`:equal_mean`), median (`:median`), or trimmed-mean
(`:trimmed_mean`) rescaled quantiles.

Requires `using ExpertElicitation` (extension `ModelProvenanceExpertElicitationExt`).
"""
function parameter_from_idea_scorecard(args...; kwargs...)
    ext = Base.get_extension(ModelProvenance, :ModelProvenanceExpertElicitationExt)
    ext === nothing &&
        throw(
        MissingProvenanceExtensionError(
            :parameter_from_idea_scorecard, :ExpertElicitation
        )
    )
    return ext._parameter_from_idea_scorecard(args...; kwargs...)
end
