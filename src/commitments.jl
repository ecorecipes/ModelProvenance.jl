# Machine-auditable normative and conceptual commitment ledgers (Newman & Peres-Neto,
# 2026, Ecological Monographs, doi:10.1002/ecm.70098, Table 4 & Box 4), symmetric to the
# epistemic EvidenceLedger.

"""
    VALID_COMMITMENT_LAYERS

Allowed commitment layers separating normative, operational, and technical choices for
essentially contested ecological concepts (Newman & Peres-Neto, 2026, *Ecological
Monographs*, pp. 12–13):

- `:substantive` — normative or conceptual choices specifying *what matters* (focal
  ecological properties, values, system boundaries, or assessment purposes); not
  resolvable by empirical data alone.
- `:representational` — mathematical formalisation and operationalisation choices
  bridging substantive concepts to model quantities (element weighting, scale
  representation, aggregation form, or utility curvature); not resolvable by empirical
  data alone.
- `:technical` — statistical, computational, or estimation choices conditional on fixed
  substantive and representational commitments; resolvable in principle via empirical
  data or value-of-information analysis.
"""
const VALID_COMMITMENT_LAYERS = (:substantive, :representational, :technical)

"""
    VALID_CONTESTATION_DIMENSIONS

Allowed contestation dimensions for [`ConceptualCommitment`](@ref), covering all eight
dimensions of Newman & Peres-Neto (2026, *Ecological Monographs*, Table 4) together with
decision-theoretic `:utility_curvature`:

- `:element_weighting` — relative weighting of species, traits, habitats, or system
  elements (for example Hill-number order `q` or rarity weighting).
- `:spatial_scale` — spatial grain, extent, or landscape neighbourhood over which the
  concept is evaluated.
- `:scale_representation` — how spatial, temporal, or hierarchical scaling is combined
  or partitioned (for example additive vs multiplicative alpha/beta/gamma partitioning).
- `:biological_dimension` — taxonomic, functional, phylogenetic, or ecosystem-process
  facet prioritised by the concept.
- `:unit_boundary` — delineation of focal ecological units, communities, or management
  compartments.
- `:membership_scope` — criteria determining which taxa or entities count as members
  (for example native vs non-native, resident vs transient, or cryptic species).
- `:temporal_frame` — baseline reference state, planning horizon, or discount frame.
- `:assessment_purpose` — overarching scientific, conservation, or statutory purpose
  governing the evaluation.
- `:utility_curvature` — decision-theoretic risk attitude, threshold aversion, or
  concave/convex valuation of ecological outcomes.
"""
const VALID_CONTESTATION_DIMENSIONS = (
    :element_weighting,
    :spatial_scale,
    :scale_representation,
    :biological_dimension,
    :unit_boundary,
    :membership_scope,
    :temporal_frame,
    :assessment_purpose,
    :utility_curvature,
)

const _COMMITMENT_NONCONSEQUENTIAL_REGIMES = (
    :unanimous,
    :robust,
    :consensus,
    :non_consequential,
    :inconsequential,
    :decision_invariant,
    :uncontested,
)

const _COMMITMENT_CONSEQUENTIAL_REGIMES = (
    :contested,
    :essentially_contested,
    :consequential,
    :action_flipping,
    :divergent,
    :polarized,
    :polarised,
    :frame_dependent,
    :non_unanimous,
    :split,
)

function _model_symbol(model_name::AbstractString)::Symbol
    s = strip(String(model_name))
    return isempty(s) ? :unnamed : Symbol(s)
end

"""
    ConceptualCommitment(id, concept, layer, dimension, chosen, alternatives,
                         justification; consequential = nothing,
                         data_resolvable = (layer === :technical),
                         citations = String[], allow_override = false)
    ConceptualCommitment(id, concept, layer, dimension, chosen, alternatives,
                         justification, consequential, data_resolvable, citations;
                         allow_override = false)
    ConceptualCommitment(id; concept, layer, dimension, chosen,
                         alternatives = String[], justification,
                         consequential = nothing,
                         data_resolvable = (layer === :technical),
                         citations = String[], allow_override = false)
    ConceptualCommitment(; id, concept, layer, dimension, chosen,
                         alternatives = String[], justification,
                         consequential = nothing,
                         data_resolvable = (layer === :technical),
                         citations = String[], allow_override = false)

Immutable, machine-auditable record of a single conceptual, normative, or technical
commitment underlying an ecological model or decision analysis (Newman & Peres-Neto,
2026, *Ecological Monographs*, Table 4 & Box 4).

Enforces non-empty `chosen` and `justification`, valid `layer` in
[`VALID_COMMITMENT_LAYERS`](@ref), valid `dimension` in
[`VALID_CONTESTATION_DIMENSIONS`](@ref), and epistemic/normative discipline:
`data_resolvable` defaults to `layer === :technical`, and passing
`layer === :technical && !data_resolvable` or `layer !== :technical && data_resolvable`
throws [`ProvenanceValidationError`](@ref) unless `allow_override = true` is supplied
explicitly.

# Fields
- `id::Symbol`: unique commitment identifier within a [`CommitmentLedger`](@ref).
- `concept::Symbol`: essentially contested concept being operationalised (for example
  `:biodiversity`, `:resilience`, or `:ecosystem_health`).
- `layer::Symbol`: one of [`VALID_COMMITMENT_LAYERS`](@ref).
- `dimension::Symbol`: one of [`VALID_CONTESTATION_DIMENSIONS`](@ref).
- `chosen::String`: selected definition, operationalisation, or technical specification.
- `alternatives::Vector{String}`: plausible alternative commitments not chosen.
- `justification::String`: explicit scientific, statutory, or normative rationale for the
  chosen commitment.
- `consequential::Union{Nothing, Bool}`: whether changing this commitment alters the
  recommended decision (`true`), leaves it invariant (`false`), or has not yet been
  audited (`nothing`).
- `data_resolvable::Bool`: whether additional empirical data can in principle resolve
  the commitment (`true` for `:technical`, `false` for `:substantive` and
  `:representational` by default).
- `citations::Vector{String}`: BibTeX keys grounding or contextualising the commitment.
"""
struct ConceptualCommitment
    id::Symbol
    concept::Symbol
    layer::Symbol
    dimension::Symbol
    chosen::String
    alternatives::Vector{String}
    justification::String
    consequential::Union{Nothing, Bool}
    data_resolvable::Bool
    citations::Vector{String}

    function ConceptualCommitment(
            id::Symbol,
            concept::Symbol,
            layer::Symbol,
            dimension::Symbol,
            chosen::AbstractString,
            alternatives::AbstractVector{<:AbstractString},
            justification::AbstractString,
            consequential::Union{Nothing, Bool},
            data_resolvable::Bool,
            citations::AbstractVector{<:AbstractString};
            allow_override::Bool = false
        )
        layer in VALID_COMMITMENT_LAYERS || throw(
            ArgumentError(
                "invalid commitment layer :$layer; expected one of $VALID_COMMITMENT_LAYERS"
            )
        )
        dimension in VALID_CONTESTATION_DIMENSIONS || throw(
            ArgumentError(
                "invalid contestation dimension :$dimension; expected one of $VALID_CONTESTATION_DIMENSIONS"
            )
        )
        chosen_str = String(chosen)
        isempty(strip(chosen_str)) &&
            throw(ArgumentError("commitment :$id chosen specification must be non-empty"))
        just_str = String(justification)
        isempty(strip(just_str)) &&
            throw(ArgumentError("commitment :$id justification must be non-empty"))

        alts_vec = String[String(strip(String(a))) for a in alternatives]
        if any(isempty, alts_vec)
            throw(ArgumentError("commitment :$id contains an empty entry in alternatives"))
        end
        cites_vec = String[String(strip(String(k))) for k in citations]
        if any(isempty, cites_vec)
            throw(ArgumentError("commitment :$id contains an empty citation key"))
        end

        if !allow_override
            if layer === :technical && !data_resolvable
                throw(
                    ProvenanceValidationError(
                        concept,
                        id,
                        "technical commitment :$id must set data_resolvable = true unless allow_override = true"
                    )
                )
            elseif layer !== :technical && data_resolvable
                throw(
                    ProvenanceValidationError(
                        concept,
                        id,
                        "non-technical (:$layer) commitment :$id cannot set data_resolvable = true unless allow_override = true"
                    )
                )
            end
        end

        return new(
            id,
            concept,
            layer,
            dimension,
            chosen_str,
            alts_vec,
            just_str,
            consequential,
            data_resolvable,
            cites_vec
        )
    end
end

function ConceptualCommitment(
        id::Symbol,
        concept::Symbol,
        layer::Symbol,
        dimension::Symbol,
        chosen::AbstractString,
        alternatives::AbstractVector{<:AbstractString},
        justification::AbstractString;
        consequential::Union{Nothing, Bool} = nothing,
        data_resolvable::Bool = (layer === :technical),
        citations::AbstractVector{<:AbstractString} = String[],
        allow_override::Bool = false
    )
    return ConceptualCommitment(
        id,
        concept,
        layer,
        dimension,
        chosen,
        alternatives,
        justification,
        consequential,
        data_resolvable,
        citations;
        allow_override
    )
end

function ConceptualCommitment(
        id::Symbol;
        concept::Symbol,
        layer::Symbol,
        dimension::Symbol,
        chosen::AbstractString,
        alternatives::AbstractVector{<:AbstractString} = String[],
        justification::AbstractString,
        consequential::Union{Nothing, Bool} = nothing,
        data_resolvable::Bool = (layer === :technical),
        citations::AbstractVector{<:AbstractString} = String[],
        allow_override::Bool = false
    )
    return ConceptualCommitment(
        id,
        concept,
        layer,
        dimension,
        chosen,
        alternatives,
        justification,
        consequential,
        data_resolvable,
        citations;
        allow_override
    )
end

function ConceptualCommitment(;
        id::Symbol,
        concept::Symbol,
        layer::Symbol,
        dimension::Symbol,
        chosen::AbstractString,
        alternatives::AbstractVector{<:AbstractString} = String[],
        justification::AbstractString,
        consequential::Union{Nothing, Bool} = nothing,
        data_resolvable::Bool = (layer === :technical),
        citations::AbstractVector{<:AbstractString} = String[],
        allow_override::Bool = false
    )
    return ConceptualCommitment(
        id,
        concept,
        layer,
        dimension,
        chosen,
        alternatives,
        justification,
        consequential,
        data_resolvable,
        citations;
        allow_override
    )
end

function Base.:(==)(a::ConceptualCommitment, b::ConceptualCommitment)
    return a.id === b.id &&
        a.concept === b.concept &&
        a.layer === b.layer &&
        a.dimension === b.dimension &&
        a.chosen == b.chosen &&
        a.alternatives == b.alternatives &&
        a.justification == b.justification &&
        a.consequential === b.consequential &&
        a.data_resolvable === b.data_resolvable &&
        a.citations == b.citations
end

function Base.hash(c::ConceptualCommitment, h::UInt)
    h = hash(c.id, h)
    h = hash(c.concept, h)
    h = hash(c.layer, h)
    h = hash(c.dimension, h)
    h = hash(c.chosen, h)
    h = hash(c.alternatives, h)
    h = hash(c.justification, h)
    h = hash(c.consequential, h)
    h = hash(c.data_resolvable, h)
    return hash(c.citations, h)
end

function Base.show(io::IO, c::ConceptualCommitment)
    conseq_str = c.consequential === nothing ? "nothing" : string(c.consequential)
    print(
        io,
        "ConceptualCommitment(:",
        c.id,
        ", concept=:",
        c.concept,
        ", layer=:",
        c.layer,
        ", dimension=:",
        c.dimension,
        ", data_resolvable=",
        c.data_resolvable,
        ", consequential=",
        conseq_str,
        ")"
    )
    return nothing
end

"""
    CommitmentLedger(model_name, commitments = ConceptualCommitment[];
                     created_at = Dates.now(), notes = "")
    CommitmentLedger(model_name, commitments, created_at, notes)
    CommitmentLedger(model_name; commitments = ConceptualCommitment[],
                     created_at = Dates.now(), notes = "")

Immutable container recording the normative, representational, and technical
[`ConceptualCommitment`](@ref)s of an ecological model or decision analysis, symmetric to
the epistemic [`EvidenceLedger`](@ref).

Enforces unique commitment identifiers (`id`) upon construction (raising
[`ProvenanceValidationError`](@ref) on duplicates) and supports `length`, `isempty`,
iteration, `haskey(ledger, id::Symbol)`, `ledger[id::Symbol]`, and the `Tables.jl` row
and column interfaces (see also [`commitments_table`](@ref)). The wall-clock timestamp
`created_at` is excluded from `==` and `hash`.

# Fields
- `model_name::String`: human-readable name of the model or decision analysis.
- `commitments::Vector{ConceptualCommitment}`: ordered vector of commitments.
- `created_at::DateTime`: creation timestamp.
- `notes::String`: optional contextual notes for Methods and Discussion disclosure.
"""
struct CommitmentLedger
    model_name::String
    commitments::Vector{ConceptualCommitment}
    created_at::DateTime
    notes::String

    function CommitmentLedger(
            model_name::AbstractString,
            commitments::AbstractVector{ConceptualCommitment},
            created_at::DateTime,
            notes::AbstractString
        )
        mname = String(model_name)
        isempty(strip(mname)) &&
            throw(ArgumentError("CommitmentLedger model_name must be non-empty"))
        lid = _model_symbol(mname)
        seen = Set{Symbol}()
        vec = Vector{ConceptualCommitment}(undef, length(commitments))
        for (i, c) in enumerate(commitments)
            if c.id in seen
                throw(
                    ProvenanceValidationError(
                        lid,
                        c.id,
                        "duplicate commitment :$(c.id) in model '$mname'"
                    )
                )
            end
            push!(seen, c.id)
            vec[i] = c
        end
        return new(mname, vec, created_at, String(notes))
    end
end

function CommitmentLedger(
        model_name::AbstractString,
        commitments::AbstractVector{ConceptualCommitment};
        created_at::DateTime = Dates.now(),
        notes::AbstractString = ""
    )
    return CommitmentLedger(model_name, commitments, created_at, notes)
end

function CommitmentLedger(
        model_name::AbstractString;
        commitments::AbstractVector{ConceptualCommitment} = ConceptualCommitment[],
        created_at::DateTime = Dates.now(),
        notes::AbstractString = ""
    )
    return CommitmentLedger(model_name, commitments, created_at, notes)
end

Base.length(l::CommitmentLedger) = length(l.commitments)
Base.isempty(l::CommitmentLedger) = isempty(l.commitments)
Base.eltype(::Type{CommitmentLedger}) = ConceptualCommitment
Base.iterate(l::CommitmentLedger) = iterate(l.commitments)
Base.iterate(l::CommitmentLedger, state) = iterate(l.commitments, state)

function Base.haskey(l::CommitmentLedger, id::Symbol)::Bool
    for c in l.commitments
        c.id === id && return true
    end
    return false
end

function Base.getindex(l::CommitmentLedger, id::Symbol)::ConceptualCommitment
    for c in l.commitments
        c.id === id && return c
    end
    throw(KeyError(id))
end

function Base.:(==)(a::CommitmentLedger, b::CommitmentLedger)
    return a.model_name == b.model_name &&
        a.commitments == b.commitments &&
        a.notes == b.notes
end

function Base.hash(l::CommitmentLedger, h::UInt)
    h = hash(l.model_name, h)
    h = hash(l.commitments, h)
    return hash(l.notes, h)
end

function Base.show(io::IO, l::CommitmentLedger)
    lc = layer_counts(l)
    print(
        io,
        "CommitmentLedger(",
        repr(l.model_name),
        ", ",
        length(l.commitments),
        " commitment(s): substantive=",
        lc[:substantive],
        ", representational=",
        lc[:representational],
        ", technical=",
        lc[:technical],
        ")"
    )
    return nothing
end

function Base.show(io::IO, ::MIME"text/plain", l::CommitmentLedger)
    s = commitment_summary(l)
    lc = s.layer_counts
    norm_pct = round(100.0 * s.normative_share; digits = 1)
    println(io, "CommitmentLedger - ", l.model_name)
    println(
        io,
        "  commitments: ",
        s.n_commitments,
        " (substantive=",
        lc[:substantive],
        ", representational=",
        lc[:representational],
        ", technical=",
        lc[:technical],
        "; normative=",
        norm_pct,
        "%)"
    )
    print(
        io,
        "  consequentiality: consequential=",
        s.n_consequential,
        ", non-consequential=",
        s.n_non_consequential,
        ", unassessed=",
        s.n_unknown_consequential
    )
    return nothing
end

# Integrate CommitmentLedger seamlessly into `audit_citations` (including mixed vectors).
function _collect_ledger_citations!(cited::Set{String}, ledger::CommitmentLedger)
    for c in ledger.commitments
        for k in c.citations
            push!(cited, String(strip(k)))
        end
    end
    return cited
end

# ==============================================================================
# Analytics, Verification, and Consequentiality Annotation
# ==============================================================================

"""
    layer_counts(ledger::CommitmentLedger) -> Dict{Symbol, Int}

Count commitments in `ledger` across all three layers in
[`VALID_COMMITMENT_LAYERS`](@ref) (`:substantive`, `:representational`, `:technical`).
"""
function layer_counts(ledger::CommitmentLedger)::Dict{Symbol, Int}
    counts = Dict{Symbol, Int}(layer => 0 for layer in VALID_COMMITMENT_LAYERS)
    for c in ledger.commitments
        counts[c.layer] = get(counts, c.layer, 0) + 1
    end
    return counts
end

"""
    dimension_counts(ledger::CommitmentLedger) -> Dict{Symbol, Int}

Count commitments in `ledger` across all nine contestation dimensions in
[`VALID_CONTESTATION_DIMENSIONS`](@ref).
"""
function dimension_counts(ledger::CommitmentLedger)::Dict{Symbol, Int}
    counts = Dict{Symbol, Int}(dim => 0 for dim in VALID_CONTESTATION_DIMENSIONS)
    for c in ledger.commitments
        counts[c.dimension] = get(counts, c.dimension, 0) + 1
    end
    return counts
end

"""
    consequential_commitments(ledger::CommitmentLedger) -> Vector{ConceptualCommitment}

Return all [`ConceptualCommitment`](@ref) entries in `ledger` flagged as decision-
consequential (`c.consequential === true`), preserving ledger order.
"""
function consequential_commitments(ledger::CommitmentLedger)::Vector{ConceptualCommitment}
    out = ConceptualCommitment[]
    for c in ledger.commitments
        c.consequential === true && push!(out, c)
    end
    return out
end

"""
    data_resolvable_split(ledger::CommitmentLedger) -> NamedTuple

Partition `ledger` commitments by epistemic resolvability and highlight commitments whose
decision consequentiality has not yet been assessed.

Returns a `NamedTuple` with three `Vector{ConceptualCommitment}` fields:
- `data_resolvable`: commitments where `c.data_resolvable == true`.
- `normative_judgment`: commitments where `c.data_resolvable == false`.
- `unknown_consequential`: commitments where `c.consequential === nothing`.
"""
function data_resolvable_split(ledger::CommitmentLedger)
    resolvable = ConceptualCommitment[]
    normative = ConceptualCommitment[]
    unknown_c = ConceptualCommitment[]
    for c in ledger.commitments
        if c.data_resolvable
            push!(resolvable, c)
        else
            push!(normative, c)
        end
        if c.consequential === nothing
            push!(unknown_c, c)
        end
    end
    return (;
        data_resolvable = resolvable,
        normative_judgment = normative,
        unknown_consequential = unknown_c,
    )
end

"""
    commitment_summary(ledger::CommitmentLedger) -> NamedTuple

Return a non-throwing summary of `ledger`, including `model_name`, `n_commitments`,
[`layer_counts`](@ref), [`dimension_counts`](@ref), data-resolvable vs normative-judgement
counts and `normative_share`, consequentiality counts (`n_consequential`,
`n_non_consequential`, `n_unknown_consequential`), and `n_unique_citations`.
"""
function commitment_summary(ledger::CommitmentLedger)
    n = length(ledger.commitments)
    lc = layer_counts(ledger)
    dc = dimension_counts(ledger)
    sp = data_resolvable_split(ledger)
    n_conseq = 0
    n_non_conseq = 0
    cites = Set{String}()
    for c in ledger.commitments
        if c.consequential === true
            n_conseq += 1
        elseif c.consequential === false
            n_non_conseq += 1
        end
        for k in c.citations
            push!(cites, k)
        end
    end
    n_norm = length(sp.normative_judgment)
    return (;
        model_name = ledger.model_name,
        n_commitments = n,
        layer_counts = lc,
        dimension_counts = dc,
        n_data_resolvable = length(sp.data_resolvable),
        n_normative_judgment = n_norm,
        normative_share = n == 0 ? 0.0 : n_norm / n,
        n_consequential = n_conseq,
        n_non_consequential = n_non_conseq,
        n_unknown_consequential = length(sp.unknown_consequential),
        n_unique_citations = length(cites),
    )
end

"""
    verify_commitments(ledger::CommitmentLedger; bib_keys = nothing,
                       require_alternatives = true,
                       require_citations = false) -> NamedTuple

Perform fail-closed structural and bibliographic verification on a
[`CommitmentLedger`](@ref).

Checks:
1. Unique commitment identifiers (`id`), valid layers and dimensions, and non-empty
   `chosen` and `justification` fields.
2. When `require_alternatives = true` (default), every commitment documents at least one
   plausible alternative in `alternatives`.
3. When `require_citations = true`, every commitment cites at least one bibliographic key
   in `citations`.
4. When `bib_keys` is supplied (any collection of citation-key strings, such as the output
   of [`parse_bibtex_keys`](@ref)), every key in `c.citations` is present in `bib_keys`,
   throwing [`CitationAuditError`](@ref) if any unknown keys are found.

Structural violations throw [`ProvenanceValidationError`](@ref). On success, returns
[`commitment_summary`](@ref)`(ledger)`.
"""
function verify_commitments(
        ledger::CommitmentLedger;
        bib_keys = nothing,
        require_alternatives::Bool = true,
        require_citations::Bool = false
    )
    lid = _model_symbol(ledger.model_name)
    valid_bib_keys = if bib_keys === nothing
        nothing
    else
        bib_keys isa AbstractString && throw(
            ArgumentError(
                "bib_keys must be a collection of citation key strings (for example from parse_bibtex_keys), not a single String"
            )
        )
        Set{String}(String(strip(String(k))) for k in bib_keys)
    end

    seen_ids = Set{Symbol}()
    unknown_cite_issues = String[]
    for c in ledger.commitments
        if c.id in seen_ids
            throw(
                ProvenanceValidationError(
                    lid,
                    c.id,
                    "duplicate commitment :$(c.id) in model '$(ledger.model_name)'"
                )
            )
        end
        push!(seen_ids, c.id)

        c.layer in VALID_COMMITMENT_LAYERS || throw(
            ProvenanceValidationError(
                lid,
                c.id,
                "commitment :$(c.id) has invalid layer :$(c.layer) in model '$(ledger.model_name)'"
            )
        )
        c.dimension in VALID_CONTESTATION_DIMENSIONS || throw(
            ProvenanceValidationError(
                lid,
                c.id,
                "commitment :$(c.id) has invalid dimension :$(c.dimension) in model '$(ledger.model_name)'"
            )
        )
        isempty(strip(c.chosen)) && throw(
            ProvenanceValidationError(
                lid,
                c.id,
                "commitment :$(c.id) has an empty chosen specification in model '$(ledger.model_name)'"
            )
        )
        isempty(strip(c.justification)) && throw(
            ProvenanceValidationError(
                lid,
                c.id,
                "commitment :$(c.id) has an empty justification in model '$(ledger.model_name)'"
            )
        )
        if require_alternatives && isempty(c.alternatives)
            throw(
                ProvenanceValidationError(
                    lid,
                    c.id,
                    "commitment :$(c.id) must document at least one alternative in model '$(ledger.model_name)'"
                )
            )
        end
        if require_citations && isempty(c.citations)
            throw(
                ProvenanceValidationError(
                    lid,
                    c.id,
                    "commitment :$(c.id) must cite at least one bibliographic key in model '$(ledger.model_name)'"
                )
            )
        end
        if valid_bib_keys !== nothing
            for k in c.citations
                if !(k in valid_bib_keys)
                    push!(
                        unknown_cite_issues,
                        "commitment :$(c.id) references unknown BibTeX key '$k'"
                    )
                end
            end
        end
    end

    if !isempty(unknown_cite_issues)
        throw(
            CitationAuditError(
                unknown_cite_issues,
                "commitment citation audit failed with $(length(unknown_cite_issues)) unknown key reference(s) in model '$(ledger.model_name)'"
            )
        )
    end

    return commitment_summary(ledger)
end

function _is_conception_audit(x)::Bool
    x isa AbstractDict && return false
    return hasproperty(x, :unanimous_actions) ||
        hasproperty(x, :contestation_regime) ||
        hasproperty(x, :frame_voi)
end

function _normalize_bool_flags!(dest::Dict{Symbol, Bool}, src)::Dict{Symbol, Bool}
    if src isa AbstractDict
        for (k, v) in pairs(src)
            v isa Bool || throw(
                ArgumentError(
                    "consequentiality flag for :$k must be a Bool; got $(typeof(v))"
                )
            )
            dest[Symbol(k)] = v
        end
    elseif src isa NamedTuple
        for (k, v) in pairs(src)
            v isa Bool || throw(
                ArgumentError(
                    "consequentiality flag for :$k must be a Bool; got $(typeof(v))"
                )
            )
            dest[k] = v
        end
    else
        throw(
            ArgumentError(
                "flag mapping must be an AbstractDict or NamedTuple mapping Symbol to Bool; got $(typeof(src))"
            )
        )
    end
    return dest
end

function _extract_real_value(v)::Union{Nothing, Float64}
    v === nothing && return nothing
    if v isa Real
        return Float64(v)
    elseif hasproperty(v, :value)
        val = getproperty(v, :value)
        if val isa Real
            return Float64(val)
        end
    end
    return nothing
end

function _extract_frame_voi_flags!(
        dest::Dict{Symbol, Bool}, fv, tol::Float64
    )::Union{Nothing, Bool}
    fv === nothing && return nothing
    if fv isa AbstractDict || fv isa NamedTuple
        any_positive = false
        saw_numeric = false
        for (k, v) in pairs(fv)
            rv = _extract_real_value(v)
            if rv !== nothing
                saw_numeric = true
                flag = rv > tol
                dest[Symbol(k)] = flag
                any_positive |= flag
            end
        end
        return saw_numeric ? any_positive : nothing
    end
    rv = _extract_real_value(fv)
    return rv === nothing ? nothing : (rv > tol)
end

function _audit_global_consequential(audit, tol::Float64, fv_global::Union{Nothing, Bool})::Union{Nothing, Bool}
    if hasproperty(audit, :unanimous_actions)
        ua = getproperty(audit, :unanimous_actions)
        if ua !== nothing
            return isempty(ua)
        end
    end
    if hasproperty(audit, :contestation_regime)
        reg = getproperty(audit, :contestation_regime)
        if reg !== nothing
            rsym = Symbol(lowercase(String(Symbol(reg))))
            rsym in _COMMITMENT_NONCONSEQUENTIAL_REGIMES && return false
            rsym in _COMMITMENT_CONSEQUENTIAL_REGIMES && return true
        end
    end
    return fv_global
end

"""
    annotate_consequential_commitments(ledger::CommitmentLedger, flags;
                                       dimension_flags = nothing,
                                       tol = 1.0e-9) -> CommitmentLedger

Return a new [`CommitmentLedger`](@ref) with `consequential` flags updated without mutating
`ledger`.

Accepts two forms of `flags`:
1. **Explicit flag mapping**: an `AbstractDict{Symbol, Bool}` (or any `AbstractDict` /
   `NamedTuple` mapping `Symbol` keys to `Bool`) keyed by commitment `id`, contestation
   `dimension`, or `layer` (checked in that precedence order). Commitments with no
   matching key retain their existing `consequential` value.
2. **Duck-typed conception audit object**: any struct or `NamedTuple` exposing
   `:unanimous_actions`, `:contestation_regime`, or `:frame_voi` (and optionally
   `:dimension_flags`). Per-commitment, per-dimension, or per-layer overrides supplied via
   `dimension_flags` (keyword argument or `flags.dimension_flags`) take precedence;
   remaining non-technical commitments (`layer !== :technical`) are marked consequential
   when `isempty(flags.unanimous_actions)` (or, if absent, according to
   `flags.contestation_regime` or `flags.frame_voi > tol`), while `:technical` commitments
   without explicit overrides retain their existing `consequential` value.
"""
function annotate_consequential_commitments(
        ledger::CommitmentLedger,
        flags;
        dimension_flags = nothing,
        tol::Real = 1.0e-9
    )::CommitmentLedger
    tol_f = Float64(tol)
    (isfinite(tol_f) && tol_f >= 0.0) ||
        throw(ArgumentError("tol must be finite and nonnegative; got $tol"))

    flag_map = Dict{Symbol, Bool}()
    global_non_tech::Union{Nothing, Bool} = nothing

    if _is_conception_audit(flags)
        fv_global = if hasproperty(flags, :frame_voi)
            _extract_frame_voi_flags!(flag_map, getproperty(flags, :frame_voi), tol_f)
        else
            nothing
        end
        if hasproperty(flags, :dimension_flags)
            af = getproperty(flags, :dimension_flags)
            af === nothing || _normalize_bool_flags!(flag_map, af)
        end
        dimension_flags === nothing || _normalize_bool_flags!(flag_map, dimension_flags)
        global_non_tech = _audit_global_consequential(flags, tol_f, fv_global)
    elseif flags isa AbstractDict || flags isa NamedTuple
        _normalize_bool_flags!(flag_map, flags)
        dimension_flags === nothing || _normalize_bool_flags!(flag_map, dimension_flags)
    else
        throw(
            ArgumentError(
                "flags must be an AbstractDict, NamedTuple, or conception audit object exposing :unanimous_actions, :contestation_regime, or :frame_voi; got $(typeof(flags))"
            )
        )
    end

    updated = Vector{ConceptualCommitment}(undef, length(ledger.commitments))
    for (i, c) in enumerate(ledger.commitments)
        new_conseq::Union{Nothing, Bool} = if haskey(flag_map, c.id)
            flag_map[c.id]
        elseif haskey(flag_map, c.dimension)
            flag_map[c.dimension]
        elseif haskey(flag_map, c.layer)
            flag_map[c.layer]
        elseif c.layer !== :technical && global_non_tech !== nothing
            global_non_tech
        else
            c.consequential
        end
        updated[i] = ConceptualCommitment(
            c.id,
            c.concept,
            c.layer,
            c.dimension,
            c.chosen,
            copy(c.alternatives),
            c.justification,
            new_conseq,
            c.data_resolvable,
            copy(c.citations);
            allow_override = true
        )
    end
    return CommitmentLedger(ledger.model_name, updated, ledger.created_at, ledger.notes)
end

# ==============================================================================
# Tables.jl Row and Column Interfaces
# ==============================================================================

const _COMMITMENT_COL_NAMES = (
    :id,
    :concept,
    :layer,
    :dimension,
    :chosen,
    :n_alternatives,
    :alternatives,
    :justification,
    :consequential,
    :data_resolvable,
    :n_citations,
    :citations,
)

const _COMMITMENT_COL_TYPES = (
    Symbol,
    Symbol,
    Symbol,
    Symbol,
    String,
    Int,
    String,
    String,
    Union{Nothing, Bool},
    Bool,
    Int,
    String,
)

struct _CommitmentsTable
    columns::NamedTuple{
        _COMMITMENT_COL_NAMES,
        Tuple{
            Vector{Symbol},
            Vector{Symbol},
            Vector{Symbol},
            Vector{Symbol},
            Vector{String},
            Vector{Int},
            Vector{String},
            Vector{String},
            Vector{Union{Nothing, Bool}},
            Vector{Bool},
            Vector{Int},
            Vector{String},
        },
    }
end

Base.length(t::_CommitmentsTable) = length(t.columns.id)
Base.isempty(t::_CommitmentsTable) = isempty(t.columns.id)

function Base.show(io::IO, t::_CommitmentsTable)
    print(
        io,
        "CommitmentsTable(",
        length(t),
        " row(s), ",
        length(_COMMITMENT_COL_NAMES),
        " columns)"
    )
    return nothing
end

"""
    commitments_table(ledger::CommitmentLedger)

Return a `Tables.jl`-compatible column and row table summarising every
[`ConceptualCommitment`](@ref) in `ledger`, including `id`, `concept`, `layer`,
`dimension`, `chosen`, `n_alternatives`, `alternatives`, `justification`, `consequential`,
`data_resolvable`, `n_citations`, and `citations`.
"""
function commitments_table(ledger::CommitmentLedger)::_CommitmentsTable
    cs = ledger.commitments
    n = length(cs)
    ids_v = Vector{Symbol}(undef, n)
    concepts_v = Vector{Symbol}(undef, n)
    layers_v = Vector{Symbol}(undef, n)
    dims_v = Vector{Symbol}(undef, n)
    chosen_v = Vector{String}(undef, n)
    nalts_v = Vector{Int}(undef, n)
    alts_v = Vector{String}(undef, n)
    just_v = Vector{String}(undef, n)
    conseq_v = Vector{Union{Nothing, Bool}}(undef, n)
    data_v = Vector{Bool}(undef, n)
    ncites_v = Vector{Int}(undef, n)
    cites_v = Vector{String}(undef, n)

    for (i, c) in enumerate(cs)
        ids_v[i] = c.id
        concepts_v[i] = c.concept
        layers_v[i] = c.layer
        dims_v[i] = c.dimension
        chosen_v[i] = c.chosen
        nalts_v[i] = length(c.alternatives)
        alts_v[i] = join(c.alternatives, "; ")
        just_v[i] = c.justification
        conseq_v[i] = c.consequential
        data_v[i] = c.data_resolvable
        ncites_v[i] = length(c.citations)
        cites_v[i] = join(c.citations, "; ")
    end

    cols = NamedTuple{_COMMITMENT_COL_NAMES}(
        (
            ids_v,
            concepts_v,
            layers_v,
            dims_v,
            chosen_v,
            nalts_v,
            alts_v,
            just_v,
            conseq_v,
            data_v,
            ncites_v,
            cites_v,
        )
    )
    return _CommitmentsTable(cols)
end

Tables.istable(::Type{_CommitmentsTable}) = true
Tables.rowaccess(::Type{_CommitmentsTable}) = true
Tables.columnaccess(::Type{_CommitmentsTable}) = true
Tables.schema(::_CommitmentsTable) = Tables.Schema(_COMMITMENT_COL_NAMES, _COMMITMENT_COL_TYPES)
Tables.columns(t::_CommitmentsTable) = t.columns

function Tables.rows(t::_CommitmentsTable)
    c = t.columns
    n = length(c.id)
    out = Vector{NamedTuple{_COMMITMENT_COL_NAMES, Tuple{_COMMITMENT_COL_TYPES...}}}(undef, n)
    for i in 1:n
        out[i] = NamedTuple{_COMMITMENT_COL_NAMES}(
            (
                c.id[i],
                c.concept[i],
                c.layer[i],
                c.dimension[i],
                c.chosen[i],
                c.n_alternatives[i],
                c.alternatives[i],
                c.justification[i],
                c.consequential[i],
                c.data_resolvable[i],
                c.n_citations[i],
                c.citations[i],
            )
        )
    end
    return out
end

Tables.istable(::Type{CommitmentLedger}) = true
Tables.rowaccess(::Type{CommitmentLedger}) = true
Tables.columnaccess(::Type{CommitmentLedger}) = true
Tables.schema(::CommitmentLedger) = Tables.Schema(_COMMITMENT_COL_NAMES, _COMMITMENT_COL_TYPES)
Tables.columns(l::CommitmentLedger) = Tables.columns(commitments_table(l))
Tables.rows(l::CommitmentLedger) = Tables.rows(commitments_table(l))

# ==============================================================================
# Box 4 GitHub-Flavoured Markdown Disclosure Renderer
# ==============================================================================

function _format_commitment_citations(
        keys::AbstractVector{<:AbstractString}; pandoc::Bool = true
    )::String
    isempty(keys) && return "*(none)*"
    if pandoc
        return "[" * join(("@" * String(k) for k in keys), "; ") * "]"
    end
    return join((String(k) for k in keys), ", ")
end

function _render_commitment_layer_table!(
        io::IO,
        commitments::AbstractVector{ConceptualCommitment};
        pandoc_citations::Bool = true
    )
    if isempty(commitments)
        println(io, "*(None recorded.)*")
        return nothing
    end
    println(
        io,
        "| ID | Concept | Dimension | Chosen | Alternatives | Justification | Consequential | Data-resolvable | Citations |"
    )
    println(io, "|---|---|---|---|---|---|---|---|---|")
    for c in commitments
        alts_str = isempty(c.alternatives) ? "*(none documented)*" :
            join((_md_escape(a) for a in c.alternatives), "; ")
        conseq_str = if c.consequential === true
            "Yes"
        elseif c.consequential === false
            "No"
        else
            "Unassessed"
        end
        data_str = c.data_resolvable ? "Yes" : "No"
        cites_str = _format_commitment_citations(c.citations; pandoc = pandoc_citations)
        println(
            io,
            "| `",
            c.id,
            "` | `:",
            c.concept,
            "` | `:",
            c.dimension,
            "` | ",
            _md_escape(c.chosen),
            " | ",
            alts_str,
            " | ",
            _md_escape(c.justification),
            " | ",
            conseq_str,
            " | ",
            data_str,
            " | ",
            cites_str,
            " |"
        )
    end
    return nothing
end

const _LAYER_SECTIONS = (
    (
        :substantive,
        "Substantive Commitments (Normative — What Matters)",
        "Normative and conceptual judgements specifying what ecological properties, boundaries, and assessment purposes matter; not resolvable by empirical data alone.",
    ),
    (
        :representational,
        "Representational Commitments (Operationalisation & Formalisation)",
        "Mathematical formalisations, weighting schemes, scaling rules, and utility-curvature choices linking substantive concepts to model quantities; require explicit disclosure and sensitivity auditing rather than data collection alone.",
    ),
    (
        :technical,
        "Technical Commitments (Data-Resolvable Implementation)",
        "Statistical, computational, and estimation choices conditional on fixed substantive and representational commitments; resolvable in principle through empirical data or value-of-information analysis.",
    ),
)

"""
    render_commitments_markdown(ledger::CommitmentLedger;
                                title = "Conceptual & Normative Commitments (Box 4 Disclosure)",
                                pandoc_citations = true,
                                include_summary = true,
                                include_timestamp = false) -> String

Render `ledger` as clean GitHub-flavoured Markdown (with zero raw HTML), separating
Substantive, Representational, and Technical commitments into a transparent Box 4-style
Methods and Discussion disclosure (Newman & Peres-Neto, 2026, *Ecological Monographs*).
"""
function render_commitments_markdown(
        ledger::CommitmentLedger;
        title::AbstractString = "Conceptual & Normative Commitments (Box 4 Disclosure)",
        pandoc_citations::Bool = true,
        include_summary::Bool = true,
        include_timestamp::Bool = false
    )::String
    io = IOBuffer()
    summ = commitment_summary(ledger)
    lc = summ.layer_counts

    println(io, "## ", title, ": ", ledger.model_name)
    println(io)

    if include_summary
        norm_pct = round(100.0 * summ.normative_share; digits = 1)
        println(io, "- **Model:** ", ledger.model_name)
        if include_timestamp
            println(
                io,
                "- **Created:** ",
                Dates.format(ledger.created_at, dateformat"yyyy-mm-ddTHH:MM:SS")
            )
        end
        println(
            io,
            "- **Commitments:** ",
            summ.n_commitments,
            " (`:substantive` = ",
            lc[:substantive],
            ", `:representational` = ",
            lc[:representational],
            ", `:technical` = ",
            lc[:technical],
            ")"
        )
        println(
            io,
            "- **Epistemic vs normative split:** data-resolvable = ",
            summ.n_data_resolvable,
            ", normative judgement = ",
            summ.n_normative_judgment,
            " (",
            norm_pct,
            "%)"
        )
        println(
            io,
            "- **Decision consequentiality:** consequential = ",
            summ.n_consequential,
            ", non-consequential = ",
            summ.n_non_consequential,
            ", unassessed = ",
            summ.n_unknown_consequential
        )
        if !isempty(ledger.notes)
            println(io, "- **Notes:** ", ledger.notes)
        end
        println(io)
    end

    for (idx, (layer_sym, heading, intro)) in enumerate(_LAYER_SECTIONS)
        idx > 1 && println(io)
        println(io, "### ", heading)
        println(io)
        println(io, "*", intro, "*")
        println(io)
        subset = ConceptualCommitment[c for c in ledger.commitments if c.layer === layer_sym]
        _render_commitment_layer_table!(io, subset; pandoc_citations)
    end

    return String(take!(io))
end
