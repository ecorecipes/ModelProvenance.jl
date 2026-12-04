# Typed exception hierarchy: domain errors raise concrete subtypes of
# `ModelProvenanceError`; invalid scalar arguments raise `ArgumentError`.

"""
    ModelProvenanceError <: Exception

Abstract root exception type for domain errors raised by `ModelProvenance.jl`.
"""
abstract type ModelProvenanceError <: Exception end

"""
    ProvenanceValidationError(ledger_id::Symbol, subject::Symbol, message::AbstractString)

Raised by [`verify_provenance`](@ref) when a provenance ledger violates structural or
evidentiary integrity invariants (for example duplicate parameter or gap identifiers,
dangling gap parameter references, `:knowledge_gap` parameters lacking a linked
[`KnowledgeGap`](@ref), or an empty gap register when `require_gaps = true`).
"""
struct ProvenanceValidationError <: ModelProvenanceError
    ledger_id::Symbol
    subject::Symbol
    message::String
    function ProvenanceValidationError(
            ledger_id::Symbol, subject::Symbol, message::AbstractString
        )
        return new(ledger_id, subject, String(message))
    end
end

function Base.showerror(io::IO, e::ProvenanceValidationError)
    print(
        io, "ProvenanceValidationError(ledger=:", e.ledger_id, ", subject=:", e.subject,
        "): ", e.message
    )
    return nothing
end

"""
    CitationAuditError(issues::AbstractVector{<:AbstractString}, message::AbstractString = "")

Raised by [`audit_citations`](@ref) when `strict = true` and one or more bibliographic
audit checks fail (missing citation keys, duplicate BibTeX keys, malformed DOIs, or
unused bibliography entries when `check_unused = true`).
"""
struct CitationAuditError <: ModelProvenanceError
    n_issues::Int
    issues::Vector{String}
    message::String
    function CitationAuditError(
            issues::AbstractVector{<:AbstractString},
            message::AbstractString = ""
        )
        iss = String[String(s) for s in issues]
        msg = isempty(message) ?
            "citation audit failed with $(length(iss)) issue(s)" : String(message)
        return new(length(iss), iss, msg)
    end
end

function Base.showerror(io::IO, e::CitationAuditError)
    print(io, "CitationAuditError: ", e.message)
    for item in e.issues
        print(io, "\n  - ", item)
    end
    return nothing
end

"""
    MissingProvenanceExtensionError(fn::Symbol, pkg::Symbol)

Raised when a weak-dependency extension entry point (`fn`) is invoked before its optional
companion package (`pkg`) has been loaded via `using`.
"""
struct MissingProvenanceExtensionError <: ModelProvenanceError
    fn::Symbol
    pkg::Symbol
end

function Base.showerror(io::IO, e::MissingProvenanceExtensionError)
    print(
        io, "MissingProvenanceExtensionError: `", e.fn,
        "` requires optional package `", e.pkg, "`; run `using ", e.pkg, "` first."
    )
    return nothing
end
