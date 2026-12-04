# Core eight-class provenance constants and immutable record types.

"""
    VALID_EVIDENCE_GRADES

Allowed parametric provenance grades for [`LiteratureParameter`](@ref):

- `:empirical` — directly measured in the focal species/system and reported in a primary
  peer-reviewed or statutory report.
- `:meta_analysis` — synthesised across multiple primary studies in a published
  meta-analysis or systematic review.
- `:proxy_taxon` — transferred from a related taxon, ecosystem, or laboratory assay
  (explicitly tagged so downstream sensitivity and credal analysis can stress-test
  directional transfer bias).
- `:expert_elicitation` — grounded in calibrated structured expert elicitation (such as
  Cooke's Classical Model or the IDEA protocol) rather than direct field measurement.
- `:knowledge_gap` — genuine empirical gap where focal parameters have not yet been
  measured; must be paired with at least one [`KnowledgeGap`](@ref) entry and subjected
  to sensitivity or value-of-information analysis.
"""
const VALID_EVIDENCE_GRADES = (
    :empirical, :meta_analysis, :proxy_taxon, :expert_elicitation, :knowledge_gap,
)

"""
    VALID_GAP_CLASSES

Allowed knowledge-gap classes for [`KnowledgeGap`](@ref), completing the eight-class
provenance and knowledge-gap typology alongside [`VALID_EVIDENCE_GRADES`](@ref):

- `:parametric` — unmeasured or weakly constrained scalar/vector model parameter.
- `:structural` — competing mechanistic functional forms, omitted state variables, or
  unresolved process feedbacks.
- `:observational_proxy` — noisy, indirect, or Blackwell-garbled monitoring channel
  standing in for a latent biological or resilience state.
- `:governance_value_frame` — uncertainty over statutory acceptability, landowner
  compliance, Goodhart proxy gaming, or plural stakeholder value frames.
"""
const VALID_GAP_CLASSES = (
    :parametric, :structural, :observational_proxy, :governance_value_frame,
)

"""
    VALID_UNCERTAINTY_AXES

Allowed uncertainty-reducibility classifications cutting orthogonally across all eight
evidence and knowledge-gap classes:

- `:aleatory` — irreducible natural variability (for example inter-annual climate or
  demographic stochasticity) that has zero pre-decision research value unless paired
  with actionable forecasting.
- `:epistemic` — reducible scientific, mechanistic, or governance uncertainty that can
  be narrowed by empirical study, experimentation, or consultation before commitment.
- `:mixed` — composite quantity bundling both irreducible aleatory variability and
  reducible epistemic uncertainty (candidate for second-order Monte Carlo decoupling).
"""
const VALID_UNCERTAINTY_AXES = (:aleatory, :epistemic, :mixed)

"""
    VALID_PRIORITIES

Allowed pre-VOI domain priority ratings for [`KnowledgeGap`](@ref): `:high`, `:medium`,
and `:low`.
"""
const VALID_PRIORITIES = (:high, :medium, :low)

const _NON_PARAMETRIC_TARGETS = (
    :structural, :observational_proxy, :governance_value_frame,
)

"""
    LiteratureParameter(name, label, value, lower, upper, units, grade,
                        citation_keys, source_system, notes;
                        uncertainty_axis = :epistemic,
                        transfer_bias_note = "")

Machine-readable provenance record for a single quantitative parameter entering an
ecological or decision model.

The 10-argument positional signature is backwards-compatible with
`EcologicalCaseStudies.jl`, extended with optional keyword metadata classifying the
orthogonal reducibility axis (`uncertainty_axis`) and directional proxy transfer caveats
(`transfer_bias_note`).

# Fields
- `name::Symbol`: short identifier matching the scenario struct field or model parameter.
- `label::String`: human-readable biological or operational description.
- `value::Float64`: baseline point value used in the reference run.
- `lower::Float64`: lower bound of the plausible literature or elicitation interval
  (`lower <= value`).
- `upper::Float64`: upper bound of the plausible literature or elicitation interval
  (`value <= upper`).
- `units::String`: physical or dimensionless units (e.g. `"yr^-1"`, `"ha"`,
  `"dimensionless"`).
- `grade::Symbol`: one of [`VALID_EVIDENCE_GRADES`](@ref).
- `citation_keys::Vector{String}`: BibTeX keys supporting the value, interval, or gap
  scoping rationale (non-empty for every grade other than `:knowledge_gap`).
- `source_system::String`: focal species, location, or proxy taxon from which the value
  originates.
- `notes::String`: concise explanation of derivation, caveats, or why the parameter
  constitutes a knowledge gap.
- `uncertainty_axis::Symbol`: one of [`VALID_UNCERTAINTY_AXES`](@ref) (default
  `:epistemic`).
- `transfer_bias_note::String`: optional description of directional bias or scaling risk
  when `grade === :proxy_taxon` or `:meta_analysis` (default `""`).
"""
struct LiteratureParameter
    name::Symbol
    label::String
    value::Float64
    lower::Float64
    upper::Float64
    units::String
    grade::Symbol
    citation_keys::Vector{String}
    source_system::String
    notes::String
    uncertainty_axis::Symbol
    transfer_bias_note::String

    function LiteratureParameter(
            name::Symbol,
            label::AbstractString,
            value::Real,
            lower::Real,
            upper::Real,
            units::AbstractString,
            grade::Symbol,
            citation_keys::AbstractVector{<:AbstractString},
            source_system::AbstractString,
            notes::AbstractString;
            uncertainty_axis::Symbol = :epistemic,
            transfer_bias_note::AbstractString = ""
        )
        grade in VALID_EVIDENCE_GRADES ||
            throw(
            ArgumentError(
                "invalid evidence grade :$grade; expected one of $VALID_EVIDENCE_GRADES"
            )
        )
        uncertainty_axis in VALID_UNCERTAINTY_AXES ||
            throw(
            ArgumentError(
                "invalid uncertainty_axis :$uncertainty_axis; expected one of $VALID_UNCERTAINTY_AXES"
            )
        )
        vf, lf, uf = Float64(value), Float64(lower), Float64(upper)
        (isfinite(vf) && isfinite(lf) && isfinite(uf)) ||
            throw(ArgumentError("parameter :$name value/bounds must be finite"))
        lf <= vf <= uf ||
            throw(
            ArgumentError(
                "parameter :$name must satisfy lower ($lf) <= value ($vf) <= upper ($uf)"
            )
        )
        keys_vec = String[String(strip(String(k))) for k in citation_keys]
        if any(isempty, keys_vec)
            throw(ArgumentError("parameter :$name contains an empty citation key"))
        end
        if grade !== :knowledge_gap && isempty(keys_vec)
            throw(
                ArgumentError(
                    "non-gap parameter :$name must cite at least one BibTeX key"
                )
            )
        end
        return new(
            name,
            String(label),
            vf,
            lf,
            uf,
            String(units),
            grade,
            keys_vec,
            String(source_system),
            String(notes),
            uncertainty_axis,
            String(transfer_bias_note)
        )
    end
end

function Base.:(==)(a::LiteratureParameter, b::LiteratureParameter)
    return a.name === b.name &&
        a.label == b.label &&
        a.value == b.value &&
        a.lower == b.lower &&
        a.upper == b.upper &&
        a.units == b.units &&
        a.grade === b.grade &&
        a.citation_keys == b.citation_keys &&
        a.source_system == b.source_system &&
        a.notes == b.notes &&
        a.uncertainty_axis === b.uncertainty_axis &&
        a.transfer_bias_note == b.transfer_bias_note
end

function Base.hash(p::LiteratureParameter, h::UInt)
    h = hash(p.name, h)
    h = hash(p.label, h)
    h = hash(p.value, h)
    h = hash(p.lower, h)
    h = hash(p.upper, h)
    h = hash(p.units, h)
    h = hash(p.grade, h)
    h = hash(p.citation_keys, h)
    h = hash(p.source_system, h)
    h = hash(p.notes, h)
    h = hash(p.uncertainty_axis, h)
    return hash(p.transfer_bias_note, h)
end

function Base.show(io::IO, p::LiteratureParameter)
    print(
        io, "LiteratureParameter(:", p.name, ", ", p.value, " [", p.lower, ", ", p.upper,
        "] ", repr(p.units), ", grade=:", p.grade, ", axis=:", p.uncertainty_axis, ")"
    )
    return nothing
end

"""
    KnowledgeGap(id, parameter, description, impact_mechanism, how_modelled,
                 closure_study, priority = :high;
                 gap_class = (parameter === :structural ? :structural : :parametric),
                 uncertainty_axis = :epistemic,
                 estimated_study_cost = nothing)

Explicit record of an unresolved parametric, structural, observational-proxy, or
governance/value-frame uncertainty, paired with how the model represents it mathematically
and what empirical study or dialogue could resolve it.

The 6- and 7-argument positional signatures are backwards-compatible with
`EcologicalCaseStudies.jl`.

# Fields
- `id::Symbol`: unique identifier within the ledger.
- `parameter::Symbol`: associated [`LiteratureParameter`](@ref) name, or a non-parametric
  sentinel (`:structural`, `:observational_proxy`, `:governance_value_frame`).
- `description::String`: concise statement of what is currently unknown.
- `impact_mechanism::String`: how the gap can alter ecological dynamics, resilience, or
  the optimal management ranking.
- `how_modelled::String`: how the analysis treats the gap (e.g. credal interval,
  sensitivity sweep, EVPI/EVSI study, competing structural hypotheses).
- `closure_study::String`: empirical observation, experiment, monitoring assay, or
  governance consultation capable of resolving the gap.
- `priority::Symbol`: pre-VOI domain priority in [`VALID_PRIORITIES`](@ref) (`:high`,
  `:medium`, or `:low`).
- `gap_class::Symbol`: one of [`VALID_GAP_CLASSES`](@ref).
- `uncertainty_axis::Symbol`: one of [`VALID_UNCERTAINTY_AXES`](@ref) (default
  `:epistemic`).
- `estimated_study_cost::Union{Nothing, Float64}`: optional nonnegative finite cost of
  executing `closure_study` in decision-objective units for ENBS triage.
"""
struct KnowledgeGap
    id::Symbol
    parameter::Symbol
    description::String
    impact_mechanism::String
    how_modelled::String
    closure_study::String
    priority::Symbol
    gap_class::Symbol
    uncertainty_axis::Symbol
    estimated_study_cost::Union{Nothing, Float64}

    function KnowledgeGap(
            id::Symbol,
            parameter::Symbol,
            description::AbstractString,
            impact_mechanism::AbstractString,
            how_modelled::AbstractString,
            closure_study::AbstractString,
            priority::Symbol = :high;
            gap_class::Symbol = (parameter === :structural ? :structural : :parametric),
            uncertainty_axis::Symbol = :epistemic,
            estimated_study_cost::Union{Nothing, Real} = nothing
        )
        priority in VALID_PRIORITIES ||
            throw(
            ArgumentError(
                "priority must be one of $VALID_PRIORITIES; got :$priority"
            )
        )
        gap_class in VALID_GAP_CLASSES ||
            throw(
            ArgumentError(
                "gap_class must be one of $VALID_GAP_CLASSES; got :$gap_class"
            )
        )
        uncertainty_axis in VALID_UNCERTAINTY_AXES ||
            throw(
            ArgumentError(
                "uncertainty_axis must be one of $VALID_UNCERTAINTY_AXES; got :$uncertainty_axis"
            )
        )
        cost_val = if estimated_study_cost === nothing
            nothing
        else
            c = Float64(estimated_study_cost)
            (isfinite(c) && c >= 0.0) ||
                throw(
                ArgumentError(
                    "estimated_study_cost must be finite and nonnegative or nothing; got $estimated_study_cost"
                )
            )
            c
        end
        return new(
            id,
            parameter,
            String(description),
            String(impact_mechanism),
            String(how_modelled),
            String(closure_study),
            priority,
            gap_class,
            uncertainty_axis,
            cost_val
        )
    end
end

function Base.:(==)(a::KnowledgeGap, b::KnowledgeGap)
    return a.id === b.id &&
        a.parameter === b.parameter &&
        a.description == b.description &&
        a.impact_mechanism == b.impact_mechanism &&
        a.how_modelled == b.how_modelled &&
        a.closure_study == b.closure_study &&
        a.priority === b.priority &&
        a.gap_class === b.gap_class &&
        a.uncertainty_axis === b.uncertainty_axis &&
        a.estimated_study_cost == b.estimated_study_cost
end

function Base.hash(g::KnowledgeGap, h::UInt)
    h = hash(g.id, h)
    h = hash(g.parameter, h)
    h = hash(g.description, h)
    h = hash(g.impact_mechanism, h)
    h = hash(g.how_modelled, h)
    h = hash(g.closure_study, h)
    h = hash(g.priority, h)
    h = hash(g.gap_class, h)
    h = hash(g.uncertainty_axis, h)
    return hash(g.estimated_study_cost, h)
end

function Base.show(io::IO, g::KnowledgeGap)
    print(
        io, "KnowledgeGap(:", g.id, ", param=:", g.parameter, ", class=:", g.gap_class,
        ", priority=:", g.priority, ", axis=:", g.uncertainty_axis
    )
    if g.estimated_study_cost !== nothing
        print(io, ", cost=", g.estimated_study_cost)
    end
    print(io, ")")
    return nothing
end

# Duck-typed field extractors so older or external structs (such as `CaseStudySpec`)
# interoperate seamlessly without requiring type conversion.
_param_axis(p::LiteratureParameter)::Symbol = p.uncertainty_axis
function _param_axis(p)::Symbol
    return hasproperty(p, :uncertainty_axis) ? Symbol(getproperty(p, :uncertainty_axis)) :
        :epistemic
end

_param_transfer_note(p::LiteratureParameter)::String = p.transfer_bias_note
function _param_transfer_note(p)::String
    return hasproperty(p, :transfer_bias_note) ?
        String(getproperty(p, :transfer_bias_note)) : ""
end

_gap_class(g::KnowledgeGap)::Symbol = g.gap_class
function _gap_class(g)::Symbol
    if hasproperty(g, :gap_class)
        return Symbol(getproperty(g, :gap_class))
    end
    return g.parameter === :structural ? :structural : :parametric
end

_gap_axis(g::KnowledgeGap)::Symbol = g.uncertainty_axis
function _gap_axis(g)::Symbol
    return hasproperty(g, :uncertainty_axis) ? Symbol(getproperty(g, :uncertainty_axis)) :
        :epistemic
end

_gap_cost(g::KnowledgeGap)::Union{Nothing, Float64} = g.estimated_study_cost
function _gap_cost(g)::Union{Nothing, Float64}
    if !hasproperty(g, :estimated_study_cost)
        return nothing
    end
    c = getproperty(g, :estimated_study_cost)
    return c === nothing ? nothing : Float64(c)
end
