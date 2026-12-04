# EvidenceLedger container, duck-typed provenance analytics, and Tables.jl interfaces.

"""
    EvidenceLedger(id, title, system, parameters, knowledge_gaps,
                   key_citations = String[], notes = "")
    EvidenceLedger(id; title = String(id), system = "",
                   parameters = LiteratureParameter[],
                   knowledge_gaps = KnowledgeGap[],
                   key_citations = String[], notes = "")

Container pairing a model's provenance-graded [`LiteratureParameter`](@ref) vector,
explicit [`KnowledgeGap`](@ref) register, key bibliography citations, and system notes.

Implements the `Tables.jl` row and column interfaces over its parameters; call
[`parameters_table`](@ref) and [`gaps_table`](@ref) for explicit `Tables.jl` views of
either register.
"""
struct EvidenceLedger
    id::Symbol
    title::String
    system::String
    parameters::Vector{LiteratureParameter}
    knowledge_gaps::Vector{KnowledgeGap}
    key_citations::Vector{String}
    notes::String

    function EvidenceLedger(
            id::Symbol,
            title::AbstractString,
            system::AbstractString,
            parameters::AbstractVector{LiteratureParameter},
            knowledge_gaps::AbstractVector{KnowledgeGap},
            key_citations::AbstractVector{<:AbstractString} = String[],
            notes::AbstractString = ""
        )
        cites = String[String(strip(String(k))) for k in key_citations]
        if any(isempty, cites)
            throw(ArgumentError("ledger :$id contains an empty entry in key_citations"))
        end
        return new(
            id,
            String(title),
            String(system),
            collect(LiteratureParameter, parameters),
            collect(KnowledgeGap, knowledge_gaps),
            cites,
            String(notes)
        )
    end
end

function EvidenceLedger(
        id::Symbol;
        title::AbstractString = String(id),
        system::AbstractString = "",
        parameters::AbstractVector{LiteratureParameter} = LiteratureParameter[],
        knowledge_gaps::AbstractVector{KnowledgeGap} = KnowledgeGap[],
        key_citations::AbstractVector{<:AbstractString} = String[],
        notes::AbstractString = ""
    )
    return EvidenceLedger(
        id, title, system, parameters, knowledge_gaps, key_citations, notes
    )
end

function Base.:(==)(a::EvidenceLedger, b::EvidenceLedger)
    return a.id === b.id &&
        a.title == b.title &&
        a.system == b.system &&
        a.parameters == b.parameters &&
        a.knowledge_gaps == b.knowledge_gaps &&
        a.key_citations == b.key_citations &&
        a.notes == b.notes
end

function Base.hash(l::EvidenceLedger, h::UInt)
    h = hash(l.id, h)
    h = hash(l.title, h)
    h = hash(l.system, h)
    h = hash(l.parameters, h)
    h = hash(l.knowledge_gaps, h)
    h = hash(l.key_citations, h)
    return hash(l.notes, h)
end

function Base.show(io::IO, l::EvidenceLedger)
    print(
        io, "EvidenceLedger(:", l.id, ", ", length(l.parameters), " parameter(s), ",
        length(l.knowledge_gaps), " gap(s), ", length(l.key_citations), " key citation(s))"
    )
    return nothing
end

function Base.show(io::IO, ::MIME"text/plain", l::EvidenceLedger)
    gc = grade_counts(l)
    nes = round(100.0 * non_empirical_share(l); digits = 1)
    println(io, "EvidenceLedger(:", l.id, ") - ", l.title)
    isempty(l.system) || println(io, "  system: ", l.system)
    println(
        io, "  parameters: ", length(l.parameters), " (empirical=", gc[:empirical],
        ", meta=", gc[:meta_analysis], ", proxy=", gc[:proxy_taxon],
        ", expert=", gc[:expert_elicitation], ", gap=", gc[:knowledge_gap],
        "; non-empirical=", nes, "%)"
    )
    print(
        io, "  knowledge gaps: ", length(l.knowledge_gaps), ", key citations: ",
        length(l.key_citations)
    )
    return nothing
end

# Duck-typed ledger protocol helpers
_ledger_id(l::EvidenceLedger)::Symbol = l.id
function _ledger_id(x)::Symbol
    return hasproperty(x, :id) ? Symbol(getproperty(x, :id)) : :unnamed
end

_ledger_title(l::EvidenceLedger)::String = l.title
function _ledger_title(x)::String
    return hasproperty(x, :title) ? String(getproperty(x, :title)) : String(_ledger_id(x))
end

_ledger_system(l::EvidenceLedger)::String = l.system
function _ledger_system(x)::String
    return hasproperty(x, :system) ? String(getproperty(x, :system)) : ""
end

_ledger_notes(l::EvidenceLedger)::String = l.notes
function _ledger_notes(x)::String
    if hasproperty(x, :notes)
        return String(getproperty(x, :notes))
    elseif hasproperty(x, :summary)
        return String(getproperty(x, :summary))
    end
    return ""
end

function _check_ledger_protocol(x)
    (
        hasproperty(x, :parameters) &&
            hasproperty(x, :knowledge_gaps) &&
            hasproperty(x, :key_citations)
    ) ||
        throw(
        ArgumentError(
            "expected an EvidenceLedger or struct with `.parameters`, `.knowledge_gaps`, and `.key_citations`"
        )
    )
    return nothing
end

# ==============================================================================
# Accessor helpers (backwards-compatible with EcologicalCaseStudies.jl)
# ==============================================================================

"""
    parameter_value(ledger, name::Symbol) -> Float64

Retrieve the baseline value of parameter `name` from `ledger` (an [`EvidenceLedger`](@ref)
or duck-typed provenance struct with `.parameters`).
"""
function parameter_value(ledger, name::Symbol)::Float64
    for p in ledger.parameters
        p.name === name && return Float64(p.value)
    end
    throw(ArgumentError("parameter :$name not found in ledger :$(_ledger_id(ledger))"))
end

"""
    parameter_interval(ledger, name::Symbol) -> Tuple{Float64, Float64}

Retrieve the `(lower, upper)` plausible literature or elicitation interval for parameter
`name` from `ledger`.
"""
function parameter_interval(ledger, name::Symbol)::Tuple{Float64, Float64}
    for p in ledger.parameters
        p.name === name && return (Float64(p.lower), Float64(p.upper))
    end
    throw(ArgumentError("parameter :$name not found in ledger :$(_ledger_id(ledger))"))
end

"""
    knowledge_gaps_for(ledger) -> Vector

Return a shallow copy of the explicit knowledge-gap register for `ledger`.
"""
knowledge_gaps_for(ledger::EvidenceLedger) = copy(ledger.knowledge_gaps)
knowledge_gaps_for(ledger) = collect(ledger.knowledge_gaps)

# ==============================================================================
# Provenance summary metrics
# ==============================================================================

"""
    grade_counts(ledger) -> Dict{Symbol, Int}

Count parameters in `ledger.parameters` across all five grades in
[`VALID_EVIDENCE_GRADES`](@ref). Accepts an [`EvidenceLedger`](@ref) or any duck-typed
struct exposing `.parameters`.
"""
function grade_counts(ledger)::Dict{Symbol, Int}
    counts = Dict{Symbol, Int}(g => 0 for g in VALID_EVIDENCE_GRADES)
    for p in ledger.parameters
        g = Symbol(p.grade)
        counts[g] = get(counts, g, 0) + 1
    end
    return counts
end

"""
    gap_class_counts(ledger) -> Dict{Symbol, Int}

Count knowledge gaps in `ledger.knowledge_gaps` across all four classes in
[`VALID_GAP_CLASSES`](@ref). Accepts an [`EvidenceLedger`](@ref) or any duck-typed struct
exposing `.knowledge_gaps`.
"""
function gap_class_counts(ledger)::Dict{Symbol, Int}
    counts = Dict{Symbol, Int}(c => 0 for c in VALID_GAP_CLASSES)
    for g in ledger.knowledge_gaps
        c = _gap_class(g)
        counts[c] = get(counts, c, 0) + 1
    end
    return counts
end

"""
    uncertainty_axis_counts(ledger; scope = :all) -> Dict{Symbol, Int}

Count entries by uncertainty-reducibility axis (`:aleatory`, `:epistemic`, `:mixed`) in
[`VALID_UNCERTAINTY_AXES`](@ref).

- `scope = :all` (default): counts across both `ledger.parameters` and
  `ledger.knowledge_gaps`.
- `scope = :parameters`: counts only `ledger.parameters`.
- `scope = :gaps`: counts only `ledger.knowledge_gaps`.
"""
function uncertainty_axis_counts(ledger; scope::Symbol = :all)::Dict{Symbol, Int}
    scope in (:all, :parameters, :gaps) ||
        throw(ArgumentError("scope must be :all, :parameters, or :gaps; got :$scope"))
    counts = Dict{Symbol, Int}(a => 0 for a in VALID_UNCERTAINTY_AXES)
    if scope === :all || scope === :parameters
        for p in ledger.parameters
            ax = _param_axis(p)
            counts[ax] = get(counts, ax, 0) + 1
        end
    end
    if scope === :all || scope === :gaps
        for g in ledger.knowledge_gaps
            ax = _gap_axis(g)
            counts[ax] = get(counts, ax, 0) + 1
        end
    end
    return counts
end

"""
    non_empirical_share(ledger; include_meta = false) -> Float64

Compute the proportion in `[0.0, 1.0]` of parameters in `ledger.parameters` grounded in
non-empirical evidence tiers.

- When `include_meta = false` (default), counts `:proxy_taxon`, `:expert_elicitation`,
  and `:knowledge_gap` (the non-empirical/non-meta share).
- When `include_meta = true`, also includes `:meta_analysis` (everything other than
  direct `:empirical` measurements).
- Returns `0.0` when `ledger.parameters` is empty.
"""
function non_empirical_share(ledger; include_meta::Bool = false)::Float64
    n = length(ledger.parameters)
    n == 0 && return 0.0
    gc = grade_counts(ledger)
    non_emp = gc[:proxy_taxon] + gc[:expert_elicitation] + gc[:knowledge_gap]
    if include_meta
        non_emp += gc[:meta_analysis]
    end
    return non_emp / n
end

"""
    provenance_summary(ledger) -> NamedTuple

Return a comprehensive, non-throwing provenance summary for `ledger` (an
[`EvidenceLedger`](@ref) or duck-typed provenance struct), including total counts,
[`grade_counts`](@ref), [`gap_class_counts`](@ref), [`uncertainty_axis_counts`](@ref),
pre-VOI priority counts, [`non_empirical_share`](@ref), knowledge-gap parameter share,
and total estimated closure-study cost across costed gaps.
"""
function provenance_summary(ledger)
    _check_ledger_protocol(ledger)
    n_params = length(ledger.parameters)
    n_gaps = length(ledger.knowledge_gaps)
    gc = grade_counts(ledger)
    gcc = gap_class_counts(ledger)
    uac = uncertainty_axis_counts(ledger; scope = :all)
    pcounts = Dict{Symbol, Int}(pr => 0 for pr in VALID_PRIORITIES)
    total_cost = 0.0
    n_costed = 0
    for g in ledger.knowledge_gaps
        pr = Symbol(g.priority)
        pcounts[pr] = get(pcounts, pr, 0) + 1
        c = _gap_cost(g)
        if c !== nothing
            total_cost += c
            n_costed += 1
        end
    end
    nes = non_empirical_share(ledger)
    kgs = n_params == 0 ? 0.0 : gc[:knowledge_gap] / n_params
    return (;
        id = _ledger_id(ledger),
        n_parameters = n_params,
        n_gaps = n_gaps,
        n_key_citations = length(ledger.key_citations),
        grade_counts = gc,
        gap_class_counts = gcc,
        uncertainty_axis_counts = uac,
        priority_counts = pcounts,
        non_empirical_share = nes,
        knowledge_gap_share = kgs,
        n_costed_gaps = n_costed,
        total_estimated_study_cost = total_cost,
    )
end

# ==============================================================================
# Tables.jl Row and Column Interfaces
# ==============================================================================

const _PARAM_COL_NAMES = (
    :name, :label, :value, :lower, :upper, :width, :units, :grade,
    :uncertainty_axis, :n_citations, :citation_keys, :source_system,
    :transfer_bias_note, :notes,
)

const _PARAM_COL_TYPES = (
    Symbol, String, Float64, Float64, Float64, Float64, String, Symbol,
    Symbol, Int, String, String, String, String,
)

const _GAP_COL_NAMES = (
    :id, :parameter, :gap_class, :uncertainty_axis, :priority,
    :estimated_study_cost, :description, :impact_mechanism,
    :how_modelled, :closure_study,
)

const _GAP_COL_TYPES = (
    Symbol, Symbol, Symbol, Symbol, Symbol,
    Union{Nothing, Float64}, String, String, String, String,
)

struct _ParametersTable
    columns::NamedTuple{
        _PARAM_COL_NAMES, Tuple{
            Vector{Symbol}, Vector{String}, Vector{Float64}, Vector{Float64},
            Vector{Float64}, Vector{Float64}, Vector{String}, Vector{Symbol},
            Vector{Symbol}, Vector{Int}, Vector{String}, Vector{String},
            Vector{String}, Vector{String},
        },
    }
end

struct _GapsTable
    columns::NamedTuple{
        _GAP_COL_NAMES, Tuple{
            Vector{Symbol}, Vector{Symbol}, Vector{Symbol}, Vector{Symbol},
            Vector{Symbol}, Vector{Union{Nothing, Float64}}, Vector{String},
            Vector{String}, Vector{String}, Vector{String},
        },
    }
end

Base.length(t::_ParametersTable) = length(t.columns.name)
Base.isempty(t::_ParametersTable) = isempty(t.columns.name)
Base.length(t::_GapsTable) = length(t.columns.id)
Base.isempty(t::_GapsTable) = isempty(t.columns.id)

function Base.show(io::IO, t::_ParametersTable)
    print(io, "ParametersTable(", length(t), " row(s), ", length(_PARAM_COL_NAMES), " columns)")
    return nothing
end

function Base.show(io::IO, t::_GapsTable)
    print(io, "GapsTable(", length(t), " row(s), ", length(_GAP_COL_NAMES), " columns)")
    return nothing
end

"""
    parameters_table(ledger)

Return a `Tables.jl`-compatible table (supporting both `Tables.rowaccess` and
`Tables.columnaccess`) summarising every parameter in `ledger.parameters`, including
interval `width`, `grade`, `uncertainty_axis`, `n_citations`, `citation_keys`,
`source_system`, `transfer_bias_note`, and `notes`.
"""
function parameters_table(ledger)::_ParametersTable
    params = ledger.parameters
    n = length(params)
    names_v = Vector{Symbol}(undef, n)
    labels_v = Vector{String}(undef, n)
    vals_v = Vector{Float64}(undef, n)
    lows_v = Vector{Float64}(undef, n)
    highs_v = Vector{Float64}(undef, n)
    widths_v = Vector{Float64}(undef, n)
    units_v = Vector{String}(undef, n)
    grades_v = Vector{Symbol}(undef, n)
    axes_v = Vector{Symbol}(undef, n)
    ncites_v = Vector{Int}(undef, n)
    cites_v = Vector{String}(undef, n)
    sys_v = Vector{String}(undef, n)
    bias_v = Vector{String}(undef, n)
    notes_v = Vector{String}(undef, n)

    for (i, p) in enumerate(params)
        lo = Float64(p.lower)
        hi = Float64(p.upper)
        names_v[i] = Symbol(p.name)
        labels_v[i] = String(p.label)
        vals_v[i] = Float64(p.value)
        lows_v[i] = lo
        highs_v[i] = hi
        widths_v[i] = hi - lo
        units_v[i] = String(p.units)
        grades_v[i] = Symbol(p.grade)
        axes_v[i] = _param_axis(p)
        ncites_v[i] = length(p.citation_keys)
        cites_v[i] = join(p.citation_keys, "; ")
        sys_v[i] = String(p.source_system)
        bias_v[i] = _param_transfer_note(p)
        notes_v[i] = String(p.notes)
    end
    cols = NamedTuple{_PARAM_COL_NAMES}(
        (
            names_v, labels_v, vals_v, lows_v, highs_v, widths_v, units_v, grades_v,
            axes_v, ncites_v, cites_v, sys_v, bias_v, notes_v,
        )
    )
    return _ParametersTable(cols)
end

"""
    gaps_table(ledger)

Return a `Tables.jl`-compatible table (supporting both `Tables.rowaccess` and
`Tables.columnaccess`) summarising every [`KnowledgeGap`](@ref) in
`ledger.knowledge_gaps`, including `gap_class`, `uncertainty_axis`, `priority`,
`estimated_study_cost`, `description`, `impact_mechanism`, `how_modelled`, and
`closure_study`.
"""
function gaps_table(ledger)::_GapsTable
    gaps = ledger.knowledge_gaps
    n = length(gaps)
    ids_v = Vector{Symbol}(undef, n)
    params_v = Vector{Symbol}(undef, n)
    classes_v = Vector{Symbol}(undef, n)
    axes_v = Vector{Symbol}(undef, n)
    prios_v = Vector{Symbol}(undef, n)
    costs_v = Vector{Union{Nothing, Float64}}(undef, n)
    descs_v = Vector{String}(undef, n)
    impacts_v = Vector{String}(undef, n)
    models_v = Vector{String}(undef, n)
    studies_v = Vector{String}(undef, n)

    for (i, g) in enumerate(gaps)
        ids_v[i] = Symbol(g.id)
        params_v[i] = Symbol(g.parameter)
        classes_v[i] = _gap_class(g)
        axes_v[i] = _gap_axis(g)
        prios_v[i] = Symbol(g.priority)
        costs_v[i] = _gap_cost(g)
        descs_v[i] = String(g.description)
        impacts_v[i] = String(g.impact_mechanism)
        models_v[i] = String(g.how_modelled)
        studies_v[i] = String(g.closure_study)
    end
    cols = NamedTuple{_GAP_COL_NAMES}(
        (
            ids_v, params_v, classes_v, axes_v, prios_v, costs_v,
            descs_v, impacts_v, models_v, studies_v,
        )
    )
    return _GapsTable(cols)
end

Tables.istable(::Type{_ParametersTable}) = true
Tables.rowaccess(::Type{_ParametersTable}) = true
Tables.columnaccess(::Type{_ParametersTable}) = true
Tables.schema(::_ParametersTable) = Tables.Schema(_PARAM_COL_NAMES, _PARAM_COL_TYPES)
Tables.columns(t::_ParametersTable) = t.columns
function Tables.rows(t::_ParametersTable)
    c = t.columns
    n = length(c.name)
    out = Vector{NamedTuple{_PARAM_COL_NAMES, Tuple{_PARAM_COL_TYPES...}}}(undef, n)
    for i in 1:n
        out[i] = NamedTuple{_PARAM_COL_NAMES}(
            (
                c.name[i], c.label[i], c.value[i], c.lower[i], c.upper[i], c.width[i],
                c.units[i], c.grade[i], c.uncertainty_axis[i], c.n_citations[i],
                c.citation_keys[i], c.source_system[i], c.transfer_bias_note[i], c.notes[i],
            )
        )
    end
    return out
end

Tables.istable(::Type{_GapsTable}) = true
Tables.rowaccess(::Type{_GapsTable}) = true
Tables.columnaccess(::Type{_GapsTable}) = true
Tables.schema(::_GapsTable) = Tables.Schema(_GAP_COL_NAMES, _GAP_COL_TYPES)
Tables.columns(t::_GapsTable) = t.columns
function Tables.rows(t::_GapsTable)
    c = t.columns
    n = length(c.id)
    out = Vector{NamedTuple{_GAP_COL_NAMES, Tuple{_GAP_COL_TYPES...}}}(undef, n)
    for i in 1:n
        out[i] = NamedTuple{_GAP_COL_NAMES}(
            (
                c.id[i], c.parameter[i], c.gap_class[i], c.uncertainty_axis[i], c.priority[i],
                c.estimated_study_cost[i], c.description[i], c.impact_mechanism[i],
                c.how_modelled[i], c.closure_study[i],
            )
        )
    end
    return out
end

# EvidenceLedger itself exposes its parameter register via Tables.jl
Tables.istable(::Type{EvidenceLedger}) = true
Tables.rowaccess(::Type{EvidenceLedger}) = true
Tables.columnaccess(::Type{EvidenceLedger}) = true
Tables.schema(::EvidenceLedger) = Tables.Schema(_PARAM_COL_NAMES, _PARAM_COL_TYPES)
Tables.columns(l::EvidenceLedger) = Tables.columns(parameters_table(l))
Tables.rows(l::EvidenceLedger) = Tables.rows(parameters_table(l))
