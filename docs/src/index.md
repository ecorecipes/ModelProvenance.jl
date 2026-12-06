# ModelProvenance.jl

Machine-auditable evidence provenance, an operational eight-class ecological knowledge-gap
typology, normative and conceptual commitment ledgers (Newman & Peres-Neto, 2026,
*Ecological Monographs*, Table 4 & Box 4), fail-closed BibTeX and DOI citation auditing,
and lightweight weak-dependency bridges into `ResilienceCore.jl`, `DecisionAnalysis.jl`,
and `ExpertElicitation.jl` for Julia 1.13 in the `ecorecipes` ecosystem.

## Design Goals

- **Zero heavy dependencies**: Hard dependencies are strictly `Dates` and `Tables` under a
  pure MIT licence, with a Catlab-free core.
- **Backwards-compatible provenance records**: [`LiteratureParameter`](@ref),
  [`KnowledgeGap`](@ref), [`VALID_EVIDENCE_GRADES`](@ref), and [`verify_provenance`](@ref)
  preserve the exact positional constructors and duck-typed protocol used by
  `EcologicalCaseStudies.jl`, while adding the orthogonal reducibility axis
  ([`VALID_UNCERTAINTY_AXES`](@ref)), full gap taxonomy ([`VALID_GAP_CLASSES`](@ref)),
  proxy transfer-bias notes, and closure-study cost estimates.
- **Normative and conceptual commitment ledgers**: [`ConceptualCommitment`](@ref),
  [`CommitmentLedger`](@ref), [`VALID_COMMITMENT_LAYERS`](@ref),
  [`VALID_CONTESTATION_DIMENSIONS`](@ref), [`verify_commitments`](@ref),
  [`annotate_consequential_commitments`](@ref), and [`render_commitments_markdown`](@ref)
  separate data-resolvable `:technical` choices from normative `:substantive` and
  `:representational` judgements in a symmetric Box 4 Methods and Discussion disclosure.
- **Fail-closed bibliographic verification**: [`parse_bibtex_entries`](@ref),
  [`validate_doi_syntax`](@ref), and [`audit_citations`](@ref) detect missing citation
  keys, duplicate BibTeX keys, malformed DOIs (such as LaTeX `\%` escapes or URL
  prefixes), and unused bibliography entries.
- **Optional ecosystem extensions**:
  - `ResilienceCore.jl` -> [`to_derivation_events`](@ref), [`record_provenance!`](@ref).
  - `DecisionAnalysis.jl` -> [`ProvenanceVOIAudit`](@ref), [`audit_provenance_voi`](@ref).
  - `ExpertElicitation.jl` -> [`from_elicitation_card`](@ref),
    [`parameter_from_idea_scorecard`](@ref).

## Quick Start

```julia
using ModelProvenance, Tables

p1 = LiteratureParameter(
    :charr_ctmax, "Juvenile Arctic charr lethal temperature",
    22.4, 21.5, 23.2, "degC", :empirical, ["Baroudy1994a"],
    "Lake Windermere", "Direct thermal acclimation trial."
)
p2 = LiteratureParameter(
    :drought_h2, "Within-species drought heritability",
    0.25, 0.02, 0.55, "dimensionless", :knowledge_gap, String[],
    "UK upland bogs", "Unmeasured focal population trait."
)
g1 = KnowledgeGap(
    :gap_drought_h2, :drought_h2,
    "Within-species drought heritability is unmeasured.",
    "Determines selective breeding gain over local plugs.",
    "Bounded scoping prior + EVPPI/EVSI analysis.",
    "Multi-site common-garden phenotyping trial.",
    :high;
    estimated_study_cost = 0.065
)

ledger = EvidenceLedger(
    :peatland_demo, "Upland Restoration Demo", "UK blanket bogs",
    [p1, p2], [g1], ["Baroudy1994a"]
)
verify_provenance(ledger)
provenance_summary(ledger)
Tables.columntable(parameters_table(ledger))
```

## Contents

- [User Guide](guide.md): Architecture, eight-class typology, citation auditing, and
  weak-dependency bridges.
- [Tutorials](tutorials/01_eight_class_provenance_audit.md): Executed end-to-end Quarto
  vignettes with figures and primary literature references.
- [API Reference](api.md): Complete index of every exported type, constant, and function.
