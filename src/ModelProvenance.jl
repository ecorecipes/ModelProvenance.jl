"""
    ModelProvenance

Machine-auditable evidence provenance, eight-class ecological knowledge-gap typology,
fail-closed BibTeX and DOI citation auditing, and weak-dependency bridges to
`ResilienceCore.jl`, `DecisionAnalysis.jl`, and `ExpertElicitation.jl` in Julia 1.13 for
the `ecorecipes` ecosystem.

Provides:
- **Eight-class evidence and knowledge-gap typology**: five parametric evidence grades
  ([`VALID_EVIDENCE_GRADES`](@ref)), four gap classes ([`VALID_GAP_CLASSES`](@ref)),
  orthogonal aleatory/epistemic reducibility axes ([`VALID_UNCERTAINTY_AXES`](@ref)),
  pre-VOI domain priorities ([`VALID_PRIORITIES`](@ref)), and typed records
  [`LiteratureParameter`](@ref), [`KnowledgeGap`](@ref), and [`EvidenceLedger`](@ref).
- **Duck-typed provenance verification and analytics**: [`verify_provenance`](@ref),
  [`provenance_summary`](@ref), [`grade_counts`](@ref), [`gap_class_counts`](@ref),
  [`uncertainty_axis_counts`](@ref), [`non_empirical_share`](@ref),
  [`parameters_table`](@ref), [`gaps_table`](@ref), [`parameter_value`](@ref),
  [`parameter_interval`](@ref), and [`knowledge_gaps_for`](@ref).
- **Fail-closed BibTeX & DOI citation auditor and Markdown reports**: [`BibEntry`](@ref),
  [`parse_bibtex_entries`](@ref), [`parse_bibtex_keys`](@ref),
  [`validate_doi_syntax`](@ref), [`CitationAuditReport`](@ref),
  [`audit_citations`](@ref), [`evidence_table`](@ref), [`knowledge_gap_table`](@ref), and
  [`render_provenance_markdown`](@ref).
- **Optional weak-dependency extensions**:
  - `ResilienceCore`: [`to_derivation_events`](@ref), [`record_provenance!`](@ref).
  - `DecisionAnalysis`: [`GapVOIRecord`](@ref), [`ProvenanceVOIAudit`](@ref),
    [`audit_provenance_voi`](@ref).
  - `ExpertElicitation`: [`from_elicitation_card`](@ref),
    [`parameter_from_idea_scorecard`](@ref).
"""
module ModelProvenance

using Dates: Dates, DateTime, @dateformat_str
using Tables: Tables

# Exceptions
export ModelProvenanceError, ProvenanceValidationError, CitationAuditError,
    MissingProvenanceExtensionError

# Eight-class provenance constants
export VALID_EVIDENCE_GRADES, VALID_GAP_CLASSES, VALID_UNCERTAINTY_AXES, VALID_PRIORITIES

# Core provenance records & ledger
export LiteratureParameter, KnowledgeGap, EvidenceLedger

# Provenance verification, summary metrics, accessors & Tables.jl views
export parameters_table, gaps_table, grade_counts, gap_class_counts,
    uncertainty_axis_counts, non_empirical_share, provenance_summary, verify_provenance,
    parameter_value, parameter_interval, knowledge_gaps_for

# BibTeX & DOI citation auditor and Markdown reporting
export BibEntry, CitationAuditReport
export parse_bibtex_entries, parse_bibtex_keys, validate_doi_syntax, audit_citations,
    evidence_table, knowledge_gap_table, render_provenance_markdown

# VOI audit result types & weak-dependency extension entry points
export GapVOIRecord, ProvenanceVOIAudit
export to_derivation_events, record_provenance!, audit_provenance_voi,
    from_elicitation_card, parameter_from_idea_scorecard

include("errors.jl")
include("types.jl")
include("ledger.jl")
include("verify.jl")
include("bibtex.jl")
include("extensions.jl")

end # module ModelProvenance
