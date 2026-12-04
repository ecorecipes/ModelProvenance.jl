# ModelProvenance.jl

Machine-auditable evidence provenance, an operational eight-class ecological knowledge-gap
typology, fail-closed BibTeX and DOI citation auditing, and zero-overhead weak-dependency
bridges into `ResilienceCore.jl`, `DecisionAnalysis.jl`, and `ExpertElicitation.jl` in
Julia 1.13 for the `ecorecipes` ecosystem.

## Overview

Ecological and conservation decision models routinely blend primary focal measurements,
cross-study meta-analyses, proxy-taxon transfers, structured expert judgements, unmeasured
parametric gaps, omitted structural mechanisms, noisy monitoring proxies, and governance
uncertainties inside one parameter vector. `ModelProvenance.jl` keeps these evidentiary
tiers explicit and machine-auditable in a pure-MIT, Catlab-free core whose only hard
dependencies are `Dates` and `Tables`:

1. **Eight-Class Provenance & Knowledge-Gap Typology (`src/types.jl`, `src/ledger.jl`, `src/verify.jl`)**:
   - Five parametric evidence grades (`VALID_EVIDENCE_GRADES`): `:empirical`,
     `:meta_analysis`, `:proxy_taxon`, `:expert_elicitation`, and `:knowledge_gap`.
   - Four knowledge-gap classes (`VALID_GAP_CLASSES`): `:parametric`, `:structural`,
     `:observational_proxy`, and `:governance_value_frame`.
   - Orthogonal reducibility axis (`VALID_UNCERTAINTY_AXES`): `:aleatory`, `:epistemic`,
     and `:mixed`.
   - Backwards-compatible `LiteratureParameter` and `KnowledgeGap` constructors matching
     `EcologicalCaseStudies.jl`, bundled inside `EvidenceLedger` with `Tables.jl` row and
     column access (`parameters_table`, `gaps_table`), summary analytics (`grade_counts`,
     `gap_class_counts`, `uncertainty_axis_counts`, `non_empirical_share`,
     `provenance_summary`), and duck-typed `verify_provenance`.
2. **Fail-Closed BibTeX & DOI Citation Auditor (`src/bibtex.jl`)**:
   - `BibEntry`, `parse_bibtex_entries`, `parse_bibtex_keys`, `validate_doi_syntax`,
     `CitationAuditReport`, and `audit_citations(ledger, bib_path; strict = false)` checking
     missing citation keys, duplicate BibTeX keys, malformed DOIs (such as LaTeX `\%`
     escapes or URL prefixes), and unused bibliography entries.
   - `evidence_table`, `knowledge_gap_table`, and `render_provenance_markdown` generating
     GitHub-flavoured Markdown provenance tables with optional Pandoc citations.
3. **Optional Weak-Dependency Extensions (`ext/`)**:
   - **`ResilienceCore.jl`** (`ModelProvenanceResilienceCoreExt`): `to_derivation_events`
     and `record_provenance!` emit `:parameterize` `DerivationEvent`s and implement
     `ResilienceCore.derivation_events` / `ResilienceCore.derivation_ledger` for
     `EvidenceLedger`.
   - **`DecisionAnalysis.jl`** (`ModelProvenanceDecisionAnalysisExt`): `ProvenanceVOIAudit`
     and `audit_provenance_voi` pair every `KnowledgeGap` with priced `EVPPI`, `EVSI`,
     `ENBS`, and Blackwell `deficiency`, flagging `zero_voi_high_priority_gaps` and
     `negative_enbs_studies` in a `Tables.jl`-compatible audit table.
   - **`ExpertElicitation.jl`** (`ModelProvenanceExpertElicitationExt`):
     `from_elicitation_card` and `parameter_from_idea_scorecard` convert calibrated
     `ElicitationProtocolCard` and `IDEAScorecard` outputs directly into
     `:expert_elicitation` `LiteratureParameter` records.

## Quick Example

```julia
using ModelProvenance, Tables

p_emp = LiteratureParameter(
    :charr_ctmax, "Juvenile Arctic charr lethal temperature",
    22.4, 21.5, 23.2, "degC", :empirical, ["Baroudy1994a"],
    "Lake Windermere", "Direct thermal acclimation trials."
)
p_gap = LiteratureParameter(
    :drought_h2, "Within-species drought heritability",
    0.25, 0.02, 0.55, "dimensionless", :knowledge_gap, String[],
    "UK upland bogs", "Unmeasured focal population trait."
)
g_h2 = KnowledgeGap(
    :gap_drought_h2, :drought_h2,
    "Within-species drought heritability is unmeasured.",
    "Determines selective breeding gain over local plugs.",
    "Bounded scoping prior + EVPPI/EVSI analysis.",
    "Multi-site common-garden phenotyping trial.",
    :high;
    estimated_study_cost = 0.065
)

ledger = EvidenceLedger(
    :upland_demo, "Upland Restoration Demo", "UK blanket bogs",
    [p_emp, p_gap], [g_h2], ["Baroudy1994a"]
)
verify_provenance(ledger)
provenance_summary(ledger)
Tables.columntable(parameters_table(ledger))
```

## Vignettes & Documentation

Executed Quarto vignettes live in `vignettes/` and are synced into `docs/src/tutorials/`
via `scripts/sync_vignettes.jl`:

- `vignettes/01_eight_class_provenance_audit`: Eight-class evidence provenance, calibrated
  IDEA expert elicitation, fail-closed BibTeX/DOI auditing, and `ResilienceCore.ModelLedger`
  recording.
- `vignettes/02_provenance_to_voi_triage`: Coupling an `EvidenceLedger` to
  `DecisionAnalysis.jl` for exact `EVPI`/`EVPPI`/`EVSI`/`ENBS` and Blackwell deficiency
  triage.

## Licence

MIT License (see [LICENSE](LICENSE)).
