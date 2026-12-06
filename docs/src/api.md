# API Reference

```@meta
CurrentModule = ModelProvenance
```

## Module Overview

```@docs
ModelProvenance
```

## Eight-Class Typology Constants

```@docs
VALID_EVIDENCE_GRADES
VALID_GAP_CLASSES
VALID_UNCERTAINTY_AXES
VALID_PRIORITIES
```

## Typed Exceptions

```@docs
ModelProvenanceError
ProvenanceValidationError
CitationAuditError
MissingProvenanceExtensionError
```

## Core Records & Evidence Ledger

```@docs
LiteratureParameter
KnowledgeGap
EvidenceLedger
```

## Normative & Conceptual Commitment Ledgers

```@docs
VALID_COMMITMENT_LAYERS
VALID_CONTESTATION_DIMENSIONS
ConceptualCommitment
CommitmentLedger
verify_commitments
layer_counts
dimension_counts
consequential_commitments
data_resolvable_split
commitment_summary
commitments_table
render_commitments_markdown
annotate_consequential_commitments
```

## Provenance Verification, Summaries & `Tables.jl` Views

```@docs
verify_provenance
provenance_summary
grade_counts
gap_class_counts
uncertainty_axis_counts
non_empirical_share
parameters_table
gaps_table
parameter_value
parameter_interval
knowledge_gaps_for
```

## BibTeX & DOI Citation Auditor and Markdown Reporting

```@docs
BibEntry
CitationAuditReport
parse_bibtex_entries
parse_bibtex_keys
validate_doi_syntax
audit_citations
evidence_table
knowledge_gap_table
render_provenance_markdown
```

## Value-of-Information Audit & Weak-Dependency Extensions

```@docs
GapVOIRecord
ProvenanceVOIAudit
to_derivation_events
record_provenance!
audit_provenance_voi
from_elicitation_card
parameter_from_idea_scorecard
```
