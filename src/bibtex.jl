# Fail-closed BibTeX & DOI citation auditor and GitHub-flavoured Markdown renderer.

"""
    BibEntry(entry_type, key, fields, doi, line)

Structured representation of a single BibTeX entry parsed by
[`parse_bibtex_entries`](@ref).

# Fields
- `entry_type::Symbol`: lowercased BibTeX entry type (e.g. `:article`, `:book`,
  `:techreport`).
- `key::String`: citation key as declared in the BibTeX source.
- `fields::Dict{String, String}`: lowercased field names mapped to cleaned string values.
- `doi::Union{Nothing, String}`: extracted `doi` field value if present and non-empty,
  otherwise `nothing`.
- `line::Int`: 1-based starting line number of the entry in the source text.
"""
struct BibEntry
    entry_type::Symbol
    key::String
    fields::Dict{String, String}
    doi::Union{Nothing, String}
    line::Int
end

function Base.:(==)(a::BibEntry, b::BibEntry)
    return a.entry_type === b.entry_type &&
        a.key == b.key &&
        a.fields == b.fields &&
        a.doi == b.doi &&
        a.line == b.line
end

function Base.hash(e::BibEntry, h::UInt)
    h = hash(e.entry_type, h)
    h = hash(e.key, h)
    h = hash(e.fields, h)
    h = hash(e.doi, h)
    return hash(e.line, h)
end

function Base.show(io::IO, e::BibEntry)
    print(io, "BibEntry(:", e.entry_type, ", ", repr(e.key))
    e.doi === nothing || print(io, ", doi=", repr(e.doi))
    print(io, ", line=", e.line, ")")
    return nothing
end

function _read_bibtex_source(str_or_path::AbstractString, is_path::Union{Nothing, Bool})::String
    s = String(str_or_path)
    if is_path === true
        isfile(s) || throw(ArgumentError("BibTeX file not found: $s"))
        return read(s, String)
    elseif is_path === false
        return s
    end
    # Auto-detect file path vs raw BibTeX content, failing closed on missing .bib paths.
    if !occursin('\n', s) && !occursin('\r', s)
        stripped = strip(s)
        if isfile(stripped)
            return read(stripped, String)
        end
        if !occursin('@', stripped) &&
                (endswith(lowercase(stripped), ".bib") || occursin('/', stripped) || occursin('\\', stripped))
            throw(ArgumentError("BibTeX file not found: $stripped"))
        end
    end
    return s
end

function _advance_newlines(s::String, start_idx::Int, end_idx::Int)::Int
    n = 0
    idx = start_idx
    while idx < end_idx
        c = s[idx]
        c == '\n' && (n += 1)
        idx = nextind(s, idx)
    end
    return n
end

function _skip_ws_and_comments(s::String, idx::Int, last_i::Int, line::Int)::Tuple{Int, Int}
    while idx <= last_i
        c = s[idx]
        if c == '\n'
            line += 1
            idx = nextind(s, idx)
        elseif isspace(c)
            idx = nextind(s, idx)
        elseif c == '%'
            while idx <= last_i && s[idx] != '\n'
                idx = nextind(s, idx)
            end
        else
            break
        end
    end
    return idx, line
end

function _consume_balanced(s::String, idx::Int, last_i::Int, open_c::Char, close_c::Char, line::Int)::Tuple{Int, Int, Int}
    # Assumes s[idx] == open_c; returns (content_end_idx, next_idx_after_close, new_line).
    depth = 1
    idx = nextind(s, idx)
    content_end = prevind(s, idx)
    while idx <= last_i && depth > 0
        c = s[idx]
        if c == '\n'
            line += 1
        elseif c == open_c
            depth += 1
        elseif c == close_c
            depth -= 1
            if depth == 0
                return content_end, nextind(s, idx), line
            end
        end
        content_end = idx
        idx = nextind(s, idx)
    end
    throw(ArgumentError("unterminated BibTeX block starting near line $line"))
end

function _parse_bib_value(s::String, idx::Int, last_i::Int, close_entry::Char, line::Int)::Tuple{String, Int, Int}
    parts = String[]
    while idx <= last_i
        idx, line = _skip_ws_and_comments(s, idx, last_i, line)
        idx > last_i && break
        c = s[idx]
        if c == '{'
            val_start = nextind(s, idx)
            val_end, next_i, line = _consume_balanced(s, idx, last_i, '{', '}', line)
            raw = val_start <= val_end ? s[val_start:val_end] : ""
            push!(parts, String(replace(raw, r"\s+" => " ")))
            idx = next_i
        elseif c == '"'
            idx = nextind(s, idx)
            val_start = idx
            val_end = prevind(s, idx)
            depth = 0
            closed = false
            while idx <= last_i
                ch = s[idx]
                if ch == '\n'
                    line += 1
                elseif ch == '{'
                    depth += 1
                elseif ch == '}' && depth > 0
                    depth -= 1
                elseif ch == '"' && depth == 0
                    closed = true
                    idx = nextind(s, idx)
                    break
                end
                val_end = idx
                idx = nextind(s, idx)
            end
            closed || throw(ArgumentError("unterminated quoted BibTeX value near line $line"))
            raw = val_start <= val_end ? s[val_start:val_end] : ""
            push!(parts, String(replace(raw, r"\s+" => " ")))
        else
            # Bare token (integer year, month macro, etc.)
            tok_start = idx
            tok_end = prevind(s, idx)
            while idx <= last_i
                ch = s[idx]
                if ch == ',' || ch == close_entry || ch == '#' || isspace(ch)
                    break
                end
                tok_end = idx
                idx = nextind(s, idx)
            end
            if tok_start <= tok_end
                push!(parts, String(strip(s[tok_start:tok_end])))
            end
        end
        idx, line = _skip_ws_and_comments(s, idx, last_i, line)
        if idx <= last_i && s[idx] == '#'
            idx = nextind(s, idx)
            continue
        end
        break
    end
    return String(strip(join(parts))), idx, line
end

function _parse_bib_fields(body::String, close_entry::Char, start_line::Int)::Dict{String, String}
    fields = Dict{String, String}()
    last_i = lastindex(body)
    idx = firstindex(body)
    line = start_line

    while idx <= last_i
        idx, line = _skip_ws_and_comments(body, idx, last_i, line)
        idx > last_i && break
        if body[idx] == ','
            idx = nextind(body, idx)
            continue
        end
        # Field name
        name_start = idx
        name_end = prevind(body, idx)
        while idx <= last_i
            ch = body[idx]
            if ch == '=' || isspace(ch) || ch == ',' || ch == close_entry
                break
            end
            name_end = idx
            idx = nextind(body, idx)
        end
        name_start <= name_end || break
        fname = lowercase(String(strip(body[name_start:name_end])))
        idx, line = _skip_ws_and_comments(body, idx, last_i, line)
        if idx > last_i || body[idx] != '='
            # Skip malformed trailing fragment cleanly
            break
        end
        idx = nextind(body, idx) # consume '='
        val, idx, line = _parse_bib_value(body, idx, last_i, close_entry, line)
        fields[fname] = val
        idx, line = _skip_ws_and_comments(body, idx, last_i, line)
        if idx <= last_i && body[idx] == ','
            idx = nextind(body, idx)
        end
    end
    return fields
end

"""
    parse_bibtex_entries(str_or_path::AbstractString; is_path = nothing) -> Vector{BibEntry}

Parse all BibTeX entries (excluding `@comment`, `@preamble`, and `@string` directives)
from a `.bib` file path or raw BibTeX string into a vector of [`BibEntry`](@ref) records
preserving source order and duplicate keys.

When `is_path = nothing` (default), automatically detects file paths vs raw BibTeX text
and fails closed with an `ArgumentError` if a path-like argument does not exist on disk.
"""
function parse_bibtex_entries(
        str_or_path::AbstractString;
        is_path::Union{Nothing, Bool} = nothing
    )::Vector{BibEntry}
    text = _read_bibtex_source(str_or_path, is_path)
    entries = BibEntry[]
    last_i = lastindex(text)
    idx = firstindex(text)
    line = 1

    while idx <= last_i
        c = text[idx]
        if c == '\n'
            line += 1
            idx = nextind(text, idx)
            continue
        elseif c == '%'
            while idx <= last_i && text[idx] != '\n'
                idx = nextind(text, idx)
            end
            continue
        elseif c != '@'
            idx = nextind(text, idx)
            continue
        end

        entry_line = line
        idx = nextind(text, idx) # skip '@'
        type_start = idx
        type_end = prevind(text, idx)
        while idx <= last_i && (isletter(text[idx]) || isdigit(text[idx]) || text[idx] == '_')
            type_end = idx
            idx = nextind(text, idx)
        end
        if type_start > type_end
            continue
        end
        etype_str = lowercase(text[type_start:type_end])
        idx, line = _skip_ws_and_comments(text, idx, last_i, line)
        idx > last_i && break
        open_c = text[idx]
        if open_c != '{' && open_c != '('
            continue
        end
        close_c = open_c == '{' ? '}' : ')'
        body_start = nextind(text, idx)
        body_end, next_i, line = _consume_balanced(text, idx, last_i, open_c, close_c, line)
        idx = next_i

        if etype_str == "comment" || etype_str == "preamble" || etype_str == "string"
            continue
        end

        body = body_start <= body_end ? text[body_start:body_end] : ""
        comma_pos = findfirst(',', body)
        key_str, fields_body = if comma_pos === nothing
            String(strip(body)), ""
        else
            String(strip(body[firstindex(body):prevind(body, comma_pos)])),
                comma_pos < lastindex(body) ? body[nextind(body, comma_pos):end] : ""
        end
        isempty(key_str) && continue

        fields_line = entry_line + (
            comma_pos === nothing ? 0 :
                _advance_newlines(body, firstindex(body), comma_pos)
        )
        fields = _parse_bib_fields(fields_body, close_c, fields_line)
        doi_raw = get(fields, "doi", "")
        doi_val = isempty(strip(doi_raw)) ? nothing : String(strip(doi_raw))
        push!(entries, BibEntry(Symbol(etype_str), key_str, fields, doi_val, entry_line))
    end
    return entries
end

"""
    parse_bibtex_keys(str_or_path::AbstractString; is_path = nothing,
                      unique_only = true) -> Vector{String}

Extract BibTeX citation keys in source order from a `.bib` file path or raw BibTeX string.
When `unique_only = true` (default), returns deduplicated keys in first-seen order; pass
`unique_only = false` to preserve duplicate occurrences.
"""
function parse_bibtex_keys(
        str_or_path::AbstractString;
        is_path::Union{Nothing, Bool} = nothing,
        unique_only::Bool = true
    )::Vector{String}
    entries = parse_bibtex_entries(str_or_path; is_path)
    if !unique_only
        return String[e.key for e in entries]
    end
    seen = Set{String}()
    out = String[]
    for e in entries
        if !(e.key in seen)
            push!(seen, e.key)
            push!(out, e.key)
        end
    end
    return out
end

function _doi_syntax_reason(doi::AbstractString)::Union{Nothing, String}
    s = strip(String(doi))
    isempty(s) && return "DOI is empty"
    if occursin(r"^(?:https?://|doi:)"i, s)
        return "DOI must not include a URL or 'doi:' prefix: '$s'"
    end
    if occursin('\\', s)
        return "DOI contains a backslash or LaTeX escape (such as '\\%' or '\\_'): '$s'"
    end
    if !all(c -> '\x21' <= c <= '\x7e', s)
        return "DOI contains whitespace, control, or non-ASCII characters: '$s'"
    end
    if occursin(r"[\{\}\"\<\>\|\^\`]", s)
        return "DOI contains illegal delimiter characters: '$s'"
    end
    if occursin(r"%(?![0-9A-Fa-f]{2})", s)
        return "DOI contains malformed percent-encoding: '$s'"
    end
    m = match(r"^10\.(\d{4,9})/(.+)$", s)
    if m === nothing
        return "DOI does not match required '10.<4-9 digits>/<suffix>' syntax: '$s'"
    end
    suffix = m.captures[2]
    if isempty(suffix) || endswith(suffix, ".") || endswith(suffix, "/")
        return "DOI has an incomplete or trailing-punctuated suffix: '$s'"
    end
    return nothing
end

"""
    validate_doi_syntax(doi::AbstractString) -> Bool

Validate syntactic compliance of a BibTeX `doi` field value against ISO 26324 / Crossref
conventions (`10.<4-9 digits>/<suffix>`).

Rejects empty strings, URL or `doi:` prefixes (`https://doi.org/...`), LaTeX backslash
escapes (`\\%`, `\\_`), whitespace or non-ASCII characters, illegal delimiter characters,
and malformed `%` sequences while accepting valid RFC 3986 percent-encoding (such as
`%5B` / `%5D` in ESA Ecology DOIs).
"""
validate_doi_syntax(doi::AbstractString)::Bool = _doi_syntax_reason(doi) === nothing

"""
    CitationAuditReport

Immutable result returned by [`audit_citations`](@ref), summarising missing citation keys,
duplicate BibTeX keys, unused bibliography entries, malformed DOIs, and full diagnostic
issue messages.

Implements `Tables.jl` row and column access over detected audit issues (`category`, `key`,
`detail`). The wall-clock timestamp `audited_at` is excluded from `==` and `hash`.
"""
struct CitationAuditReport
    passed::Bool
    n_bib_entries::Int
    n_cited_keys::Int
    missing_keys::Vector{String}
    duplicate_keys::Vector{String}
    unused_keys::Vector{String}
    malformed_dois::Vector{Pair{String, String}}
    issues::Vector{String}
    audited_at::DateTime
end

function Base.:(==)(a::CitationAuditReport, b::CitationAuditReport)
    return a.passed == b.passed &&
        a.n_bib_entries == b.n_bib_entries &&
        a.n_cited_keys == b.n_cited_keys &&
        a.missing_keys == b.missing_keys &&
        a.duplicate_keys == b.duplicate_keys &&
        a.unused_keys == b.unused_keys &&
        a.malformed_dois == b.malformed_dois &&
        a.issues == b.issues
end

function Base.hash(r::CitationAuditReport, h::UInt)
    h = hash(r.passed, h)
    h = hash(r.n_bib_entries, h)
    h = hash(r.n_cited_keys, h)
    h = hash(r.missing_keys, h)
    h = hash(r.duplicate_keys, h)
    h = hash(r.unused_keys, h)
    h = hash(r.malformed_dois, h)
    return hash(r.issues, h)
end

function Base.show(io::IO, r::CitationAuditReport)
    status = r.passed ? "PASSED" : "FAILED"
    print(
        io, "CitationAuditReport(", status, ", bib_entries=", r.n_bib_entries,
        ", cited=", r.n_cited_keys, ", missing=", length(r.missing_keys),
        ", duplicate=", length(r.duplicate_keys), ", malformed_dois=",
        length(r.malformed_dois), ", unused=", length(r.unused_keys), ")"
    )
    return nothing
end

const _AUDIT_ISSUE_COLS = (:category, :key, :detail)
const _AUDIT_ISSUE_TYPES = (Symbol, String, String)

function _citation_issue_columns(r::CitationAuditReport)
    cats = Symbol[]
    ks = String[]
    dets = String[]
    for k in r.missing_keys
        push!(cats, :missing_key)
        push!(ks, k)
        push!(dets, "cited key '$k' not found in BibTeX source")
    end
    for k in r.duplicate_keys
        push!(cats, :duplicate_key)
        push!(ks, k)
        push!(dets, "duplicate BibTeX key '$k'")
    end
    for (k, d) in r.malformed_dois
        push!(cats, :malformed_doi)
        push!(ks, k)
        reason = something(_doi_syntax_reason(d), "invalid DOI syntax")
        push!(dets, reason)
    end
    for k in r.unused_keys
        push!(cats, :unused_key)
        push!(ks, k)
        push!(dets, "uncited BibTeX entry '$k'")
    end
    return NamedTuple{_AUDIT_ISSUE_COLS}((cats, ks, dets))
end

Tables.istable(::Type{CitationAuditReport}) = true
Tables.rowaccess(::Type{CitationAuditReport}) = true
Tables.columnaccess(::Type{CitationAuditReport}) = true
Tables.schema(::CitationAuditReport) = Tables.Schema(_AUDIT_ISSUE_COLS, _AUDIT_ISSUE_TYPES)
Tables.columns(r::CitationAuditReport) = _citation_issue_columns(r)
function Tables.rows(r::CitationAuditReport)
    c = _citation_issue_columns(r)
    n = length(c.category)
    out = Vector{NamedTuple{_AUDIT_ISSUE_COLS, Tuple{_AUDIT_ISSUE_TYPES...}}}(undef, n)
    for i in 1:n
        out[i] = NamedTuple{_AUDIT_ISSUE_COLS}((c.category[i], c.key[i], c.detail[i]))
    end
    return out
end

function _collect_ledger_citations!(cited::Set{String}, ledger)
    _check_ledger_protocol(ledger)
    for k in ledger.key_citations
        push!(cited, String(strip(String(k))))
    end
    for p in ledger.parameters
        for k in p.citation_keys
            push!(cited, String(strip(String(k))))
        end
    end
    return cited
end

function _run_citation_audit(
        cited::Set{String},
        bib_source::AbstractString;
        is_path::Union{Nothing, Bool} = nothing,
        strict::Bool = false,
        check_unused::Bool = true,
        audited_at::DateTime = Dates.now()
    )::CitationAuditReport
    entries = parse_bibtex_entries(bib_source; is_path)

    key_counts = Dict{String, Int}()
    bib_keys = Set{String}()
    malformed = Pair{String, String}[]
    for e in entries
        push!(bib_keys, e.key)
        key_counts[e.key] = get(key_counts, e.key, 0) + 1
        if e.doi !== nothing && !validate_doi_syntax(e.doi)
            push!(malformed, e.key => e.doi)
        end
    end
    sort!(malformed; by = first)

    dup_keys = sort!(String[k for (k, c) in pairs(key_counts) if c > 1])
    missing_keys = sort!(collect(setdiff(cited, bib_keys)))
    unused_keys = sort!(collect(setdiff(bib_keys, cited)))

    issues = String[]
    for k in missing_keys
        push!(issues, "missing BibTeX key '$k' referenced by ledger")
    end
    for k in dup_keys
        push!(issues, "duplicate BibTeX key '$k' ($(key_counts[k]) occurrences)")
    end
    for (k, d) in malformed
        reason = something(_doi_syntax_reason(d), "malformed DOI '$d'")
        push!(issues, "malformed DOI in BibTeX entry '$k': $reason")
    end
    if check_unused
        for k in unused_keys
            push!(issues, "unused BibTeX entry '$k' not cited by ledger")
        end
    end

    passed = isempty(missing_keys) && isempty(dup_keys) && isempty(malformed) &&
        (!check_unused || isempty(unused_keys))
    report = CitationAuditReport(
        passed,
        length(entries),
        length(cited),
        missing_keys,
        dup_keys,
        unused_keys,
        malformed,
        issues,
        audited_at
    )
    if strict && !passed
        throw(CitationAuditError(issues))
    end
    return report
end

"""
    audit_citations(ledger, bib_path; strict = false, extra_cited_keys = String[],
                    check_unused = true, is_path = nothing) -> CitationAuditReport
    audit_citations(ledgers::AbstractVector, bib_path; strict = false,
                    extra_cited_keys = String[], check_unused = true,
                    is_path = nothing) -> CitationAuditReport

Audit bibliographic provenance of one or more [`EvidenceLedger`](@ref)s (or duck-typed
provenance structs exposing `.parameters`, `.knowledge_gaps`, and `.key_citations`)
against a `.bib` file path or raw BibTeX string `bib_path`.

Checks:
1. **Missing citation keys** referenced in `key_citations` or parameter `citation_keys`.
2. **Duplicate BibTeX keys** declared more than once in `bib_path`.
3. **Malformed DOIs** failing [`validate_doi_syntax`](@ref) (for example unescaped
   `\\%`, LaTeX escapes, broken `10.<prefix>/` syntax, or URL prefixes).
4. **Unused BibTeX keys** not cited by any ledger or `extra_cited_keys` (treated as a
   failure when `check_unused = true`, and still reported in `unused_keys` otherwise).

When `strict = true`, throws [`CitationAuditError`](@ref) if any audit check fails.
"""
function audit_citations(
        ledger,
        bib_path::AbstractString;
        strict::Bool = false,
        extra_cited_keys::AbstractVector{<:AbstractString} = String[],
        check_unused::Bool = true,
        is_path::Union{Nothing, Bool} = nothing,
        audited_at::DateTime = Dates.now()
    )::CitationAuditReport
    cited = Set{String}()
    _collect_ledger_citations!(cited, ledger)
    for k in extra_cited_keys
        s = String(strip(String(k)))
        isempty(s) || push!(cited, s)
    end
    return _run_citation_audit(cited, bib_path; is_path, strict, check_unused, audited_at)
end

function audit_citations(
        ledgers::AbstractVector,
        bib_path::AbstractString;
        strict::Bool = false,
        extra_cited_keys::AbstractVector{<:AbstractString} = String[],
        check_unused::Bool = true,
        is_path::Union{Nothing, Bool} = nothing,
        audited_at::DateTime = Dates.now()
    )::CitationAuditReport
    cited = Set{String}()
    for ledger in ledgers
        _collect_ledger_citations!(cited, ledger)
    end
    for k in extra_cited_keys
        s = String(strip(String(k)))
        isempty(s) || push!(cited, s)
    end
    return _run_citation_audit(cited, bib_path; is_path, strict, check_unused, audited_at)
end

# ==============================================================================
# GitHub-Flavoured Markdown Provenance Tables
# ==============================================================================

function _md_escape(s::AbstractString)::String
    return replace(replace(String(s), "\r\n" => " "), "\n" => " ", "|" => "\\|")
end

function _format_citations(keys::AbstractVector{<:AbstractString}; pandoc::Bool = true)::String
    isempty(keys) && return "*(none — unmeasured gap)*"
    if pandoc
        return "[" * join(("@" * String(k) for k in keys), "; ") * "]"
    end
    return join((String(k) for k in keys), ", ")
end

"""
    evidence_table(ledger; pandoc_citations = true) -> String

Format `ledger.parameters` as a GitHub-flavoured Markdown table suitable for inclusion
in executed Quarto vignettes and Documenter guides. Accepts an [`EvidenceLedger`](@ref)
or any duck-typed provenance struct.
"""
function evidence_table(ledger; pandoc_citations::Bool = true)::String
    io = IOBuffer()
    println(
        io,
        "| Parameter | Baseline [Range] | Units | Evidence grade | Axis | Source system / notes | Citations |"
    )
    println(io, "|---|---:|---|---|---|---|---|")
    for p in ledger.parameters
        val_str = "$(round(Float64(p.value); sigdigits = 4)) [$(round(Float64(p.lower); sigdigits = 4)), $(round(Float64(p.upper); sigdigits = 4))]"
        grade_str = "`:" * String(p.grade) * "`"
        axis_str = "`:" * String(_param_axis(p)) * "`"
        cites = _format_citations(p.citation_keys; pandoc = pandoc_citations)
        bias = _param_transfer_note(p)
        note_body = isempty(bias) ?
            "$(p.source_system) — $(p.notes)" :
            "$(p.source_system) — $(p.notes) *(transfer bias: $bias)*"
        println(
            io,
            "| **", _md_escape(p.label), "** (`", p.name, "`) | ", val_str, " | ",
            _md_escape(p.units), " | ", grade_str, " | ", axis_str, " | ",
            _md_escape(note_body), " | ", cites, " |"
        )
    end
    return String(take!(io))
end

"""
    knowledge_gap_table(ledger) -> String

Format `ledger.knowledge_gaps` as a GitHub-flavoured Markdown table documenting every
explicit parametric, structural, observational-proxy, and governance/value-frame
knowledge gap in `ledger`.
"""
function knowledge_gap_table(ledger)::String
    io = IOBuffer()
    println(
        io,
        "| Gap ID | Target | Class | Axis | Priority | Est. cost | What is unknown | Decision impact | Model treatment | Closure study |"
    )
    println(io, "|---|---|---|---|---|---:|---|---|---|---|")
    for g in ledger.knowledge_gaps
        c = _gap_cost(g)
        cost_str = c === nothing ? "—" : string(round(c; sigdigits = 4))
        println(
            io,
            "| `", g.id, "` | `", g.parameter, "` | `:", _gap_class(g), "` | `:",
            _gap_axis(g), "` | `:", g.priority, "` | ", cost_str, " | ",
            _md_escape(g.description), " | ", _md_escape(g.impact_mechanism), " | ",
            _md_escape(g.how_modelled), " | ", _md_escape(g.closure_study), " |"
        )
    end
    return String(take!(io))
end

"""
    render_provenance_markdown(ledger; pandoc_citations = true, include_summary = true,
                               include_gaps = true, include_timestamp = false) -> String

Render a complete GitHub-flavoured Markdown provenance report for `ledger`, combining an
eight-class summary block, the parameter evidence table ([`evidence_table`](@ref)), and
the knowledge-gap register ([`knowledge_gap_table`](@ref)).
"""
function render_provenance_markdown(
        ledger;
        pandoc_citations::Bool = true,
        include_summary::Bool = true,
        include_gaps::Bool = true,
        include_timestamp::Bool = false
    )::String
    _check_ledger_protocol(ledger)
    io = IOBuffer()
    summary = provenance_summary(ledger)
    title = _ledger_title(ledger)
    sys = _ledger_system(ledger)
    notes = _ledger_notes(ledger)

    println(io, "## Evidence Provenance: ", title, " (`", summary.id, "`)")
    println(io)
    if !isempty(sys)
        println(io, "- **System:** ", sys)
    end
    if include_timestamp
        println(io, "- **Generated:** ", Dates.format(Dates.now(), dateformat"yyyy-mm-ddTHH:MM:SS"))
    end
    if include_summary
        gc = summary.grade_counts
        gcc = summary.gap_class_counts
        uac = summary.uncertainty_axis_counts
        nes_pct = round(100.0 * summary.non_empirical_share; digits = 1)
        println(
            io, "- **Parameters:** ", summary.n_parameters,
            " (`:empirical` = ", gc[:empirical],
            ", `:meta_analysis` = ", gc[:meta_analysis],
            ", `:proxy_taxon` = ", gc[:proxy_taxon],
            ", `:expert_elicitation` = ", gc[:expert_elicitation],
            ", `:knowledge_gap` = ", gc[:knowledge_gap],
            "; non-empirical/non-meta share = ", nes_pct, "%)"
        )
        println(
            io, "- **Knowledge gaps:** ", summary.n_gaps,
            " (`:parametric` = ", gcc[:parametric],
            ", `:structural` = ", gcc[:structural],
            ", `:observational_proxy` = ", gcc[:observational_proxy],
            ", `:governance_value_frame` = ", gcc[:governance_value_frame], ")"
        )
        println(
            io, "- **Uncertainty axes (parameters + gaps):** `:epistemic` = ",
            uac[:epistemic], ", `:aleatory` = ", uac[:aleatory], ", `:mixed` = ", uac[:mixed]
        )
        if !isempty(notes)
            println(io, "- **Notes:** ", notes)
        end
        println(io)
    end

    println(io, "### Parameter Provenance Table")
    println(io)
    print(io, evidence_table(ledger; pandoc_citations))

    if include_gaps && !isempty(ledger.knowledge_gaps)
        println(io)
        println(io, "### Knowledge Gap Register")
        println(io)
        print(io, knowledge_gap_table(ledger))
    end
    return String(take!(io))
end
