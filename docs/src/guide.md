# User Guide

## Eight-Class Evidence and Knowledge-Gap Typology

`ModelProvenance.jl` separates evidentiary foundation from uncertainty reducibility across
two orthogonal dimensions:

1. **Five parametric evidence grades** ([`VALID_EVIDENCE_GRADES`](@ref)):
   - `:empirical`: direct measurement on the focal taxon and system.
   - `:meta_analysis`: synthesis across multiple primary studies.
   - `:proxy_taxon`: transfer from a related species, biome, or laboratory assay (pair
     with `transfer_bias_note` to record directional bias risk).
   - `:expert_elicitation`: structured, calibrated expert judgement (Cooke or IDEA).
   - `:knowledge_gap`: unmeasured focal parameter represented by a scoping prior and
     required by [`verify_provenance`](@ref) to link to at least one
     [`KnowledgeGap`](@ref).
2. **Four knowledge-gap classes** ([`VALID_GAP_CLASSES`](@ref)):
   - `:parametric`: unmeasured or weakly constrained parameter.
   - `:structural`: competing functional forms or omitted mechanistic processes.
   - `:observational_proxy`: noisy or Blackwell-garbled monitoring channel.
   - `:governance_value_frame`: statutory consent, compliance, or plural value frames.
3. **Orthogonal uncertainty-reducibility axis** ([`VALID_UNCERTAINTY_AXES`](@ref)):
   - `:epistemic`: reducible through empirical study or consultation before acting.
   - `:aleatory`: irreducible natural variability with zero pre-decision research value
     unless paired with actionable forecasting.
   - `:mixed`: composite quantity requiring second-order decoupling.

## Duck-Typed Provenance Protocol

[`verify_provenance`](@ref), [`provenance_summary`](@ref), [`grade_counts`](@ref),
[`gap_class_counts`](@ref), [`uncertainty_axis_counts`](@ref),
[`non_empirical_share`](@ref), [`parameters_table`](@ref), [`gaps_table`](@ref),
[`audit_citations`](@ref), and [`render_provenance_markdown`](@ref) accept either an
[`EvidenceLedger`](@ref) or any user-defined struct exposing `.parameters`,
`.knowledge_gaps`, and `.key_citations` (such as `EcologicalCaseStudies.CaseStudySpec`).

## Fail-Closed BibTeX and DOI Auditing

[`audit_citations`](@ref) parses a `.bib` file or BibTeX string with
[`parse_bibtex_entries`](@ref) and checks four failure classes:

1. Missing citation keys referenced in `key_citations` or parameter `citation_keys`.
2. Duplicate BibTeX entry keys.
3. Malformed DOIs failing [`validate_doi_syntax`](@ref) (rejecting LaTeX escapes such as
   `\%` or `\_`, URL or `doi:` prefixes, whitespace, non-ASCII characters, or malformed
   registrant prefixes while accepting valid RFC 3986 percent-encoding such as `%5B`).
4. Unused BibTeX entries when `check_unused = true`.

Pass `strict = true` to raise [`CitationAuditError`](@ref) on any violation.

## Weak-Dependency Extensions

All three companion integrations live in `ext/` and use zero-overwrite stubs that throw
[`MissingProvenanceExtensionError`](@ref) until the companion package is loaded:

- **`using ResilienceCore`**: [`to_derivation_events`](@ref) and
  [`record_provenance!`](@ref) emit `:parameterize` `DerivationEvent`s mapped onto
  `ResilienceCore` verification tiers and also implement
  `ResilienceCore.derivation_events` and `ResilienceCore.derivation_ledger` for
  [`EvidenceLedger`](@ref).
- **`using DecisionAnalysis`**: [`audit_provenance_voi`](@ref) pairs every
  [`KnowledgeGap`](@ref) with `EVPPI`, `EVSI`, `ENBS`, and optional Blackwell
  `deficiency`, returning a `Tables.jl`-compatible [`ProvenanceVOIAudit`](@ref) that flags
  `zero_voi_high_priority_gaps` and `negative_enbs_studies`.
- **`using ExpertElicitation`**: [`from_elicitation_card`](@ref) and
  [`parameter_from_idea_scorecard`](@ref) convert calibrated `ElicitationProtocolCard`s,
  `IDEAScorecard`s, `IDEASummary`s, and pooled distributions directly into
  `:expert_elicitation` [`LiteratureParameter`](@ref) records.
