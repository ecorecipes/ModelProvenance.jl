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

## ECC Commitment Ledgers (Normative & Conceptual Provenance)

Alongside the epistemic [`EvidenceLedger`](@ref), `ModelProvenance.jl` provides a
symmetric [`CommitmentLedger`](@ref) for recording and auditing the conceptual and
normative commitments underlying essentially contested ecological concepts (ECCs),
following Newman & Peres-Neto (2026, *Ecological Monographs*,
`10.1002/ecm.70098`, Table 4 and Box 4):

1. **Three commitment layers** ([`VALID_COMMITMENT_LAYERS`](@ref)):
   - `:substantive` — normative or conceptual choices specifying *what matters* (focal
     ecological values, boundaries, or assessment purposes). Defaults to
     `data_resolvable = false`.
   - `:representational` — operationalisation and mathematical formalisation choices
     linking substantive concepts to model quantities (weighting, scaling, aggregation,
     or utility curvature). Defaults to `data_resolvable = false`.
   - `:technical` — statistical, computational, or estimation choices conditional on
     fixed substantive and representational commitments. Defaults to
     `data_resolvable = true`.
2. **Nine contestation dimensions** ([`VALID_CONTESTATION_DIMENSIONS`](@ref)):
   All eight dimensions of Newman & Peres-Neto Table 4 (`:element_weighting`,
   `:spatial_scale`, `:scale_representation`, `:biological_dimension`, `:unit_boundary`,
   `:membership_scope`, `:temporal_frame`, `:assessment_purpose`) plus
   decision-theoretic `:utility_curvature`.
3. **Epistemic/normative discipline**:
   Constructing a [`ConceptualCommitment`](@ref) validates non-empty `chosen` and
   `justification`, valid `layer` and `dimension`, and enforces the boundary between
   data-resolvable technical choices and non-data-resolvable normative judgements—throwing
   [`ProvenanceValidationError`](@ref) on any mismatch unless `allow_override = true` is
   explicitly passed.
4. **Verification, analytics, consequentiality annotation, and Box 4 disclosure**:
   - [`verify_commitments`](@ref) performs fail-closed checks on unique IDs, documented
     alternatives (`require_alternatives = true`), required citations
     (`require_citations = false`), and external bibliography key membership against
     `bib_keys` (throwing [`CitationAuditError`](@ref) on unknown keys).
   - [`layer_counts`](@ref), [`dimension_counts`](@ref),
     [`consequential_commitments`](@ref), [`data_resolvable_split`](@ref),
     [`commitment_summary`](@ref), and [`commitments_table`](@ref) summarise and export
     commitments via `Tables.jl`.
   - [`annotate_consequential_commitments`](@ref) returns a new
     [`CommitmentLedger`](@ref) with `consequential` flags populated either from an
     explicit `AbstractDict` / `NamedTuple` mapping commitment `id`, `dimension`, or
     `layer` to `Bool`, or from any duck-typed conception audit object exposing
     `:unanimous_actions`, `:contestation_regime`, or `:frame_voi` (with optional
     `dimension_flags`).
   - [`render_commitments_markdown`](@ref) formats Substantive, Representational, and
     Technical commitments into a pure GitHub-flavoured Markdown Box 4 Methods and
     Discussion disclosure with zero raw HTML.

```julia
using ModelProvenance, Tables

c_sub = ConceptualCommitment(
    :c_purpose, :biodiversity, :substantive, :assessment_purpose,
    "Prioritise persistence of endemic cold-water salmonids",
    ["Maximise total species richness", "Maximise functional dispersion"],
    "Statutory conservation mandate for Arctic charr lochs.";
    citations = ["Newman2026"]
)
c_rep = ConceptualCommitment(
    :c_weight, :biodiversity, :representational, :element_weighting,
    "Hill number q = 1 (Shannon exponential diversity)",
    ["Hill number q = 0 (richness)", "Hill number q = 2 (inverse Simpson)"],
    "Balances rare endemics against dominant taxa without overweighting singletons.";
    citations = ["Newman2026"]
)
c_tech = ConceptualCommitment(
    :c_est, :biodiversity, :technical, :scale_representation,
    "Coverage-standardised Chao-Jost estimator",
    ["Raw observed count", "Rarefaction to minimum sample size"],
    "Reduces sampling-completeness bias across unequally surveyed lochs.";
    citations = ["Newman2026"]
)

cledger = CommitmentLedger("Upland Loch Assessment", [c_sub, c_rep, c_tech])
verify_commitments(cledger; bib_keys = ["Newman2026"])
annotated = annotate_consequential_commitments(
    cledger,
    (; unanimous_actions = Symbol[], contestation_regime = :contested)
)
render_commitments_markdown(annotated)
```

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
