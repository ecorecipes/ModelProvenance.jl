# Eight-Class Evidence Provenance, Calibrated Expert Elicitation, and Fail-Closed Citation Auditing
Simon Frost

- [Motivation: Why Flattened Parameter Vectors Mislead Ecological
  Models](#motivation-why-flattened-parameter-vectors-mislead-ecological-models)
- [Calibrating Structured Expert Judgements via
  `ExpertElicitation.jl`](#calibrating-structured-expert-judgements-via-expertelicitationjl)
- [Building an Eight-Class
  `EvidenceLedger`](#building-an-eight-class-evidenceledger)
- [Evidence Provenance: UK Upland Peatland & Coldwater Catchment
  Restoration
  (`uk_upland_restoration`)](#evidence-provenance-uk-upland-peatland--coldwater-catchment-restoration-uk_upland_restoration)
  - [Parameter Provenance Table](#parameter-provenance-table)
  - [Knowledge Gap Register](#knowledge-gap-register)
- [Fail-Closed BibTeX and DOI Citation
  Auditing](#fail-closed-bibtex-and-doi-citation-auditing)
- [Recording Provenance into a
  `ResilienceCore.ModelLedger`](#recording-provenance-into-a-resiliencecoremodelledger)

## Motivation: Why Flattened Parameter Vectors Mislead Ecological Models

Quantitative ecological models used in conservation, peatland
restoration, and climate adaptation routinely combine heterogeneous
evidentiary tiers inside a single simulation (Regan et al. 2002; Walker
et al. 2003; Burgman 2005). Direct field measurements on the focal taxon
sit alongside global meta-analytic slopes, parameters transferred from
laboratory or congeneric proxy species, calibrated expert judgements,
genuinely unmeasured quantities, structural process omissions, noisy
monitoring proxies, and contested statutory governance constraints. When
those tiers are flattened into an undifferentiated vector of numbers or
prior intervals, a laboratory proxy or unmeasured scoping assumption
becomes indistinguishable in code from a multi-decade focal dataset.

`ModelProvenance.jl` prevents that flattening by encoding an operational
**eight-class typology**:

1.  **Five parametric evidence grades (`VALID_EVIDENCE_GRADES`)**:
    `:empirical`, `:meta_analysis`, `:proxy_taxon`,
    `:expert_elicitation`, and `:knowledge_gap`.
2.  **Three non-parametric knowledge-gap classes** (paired with
    `:parametric` in `VALID_GAP_CLASSES`): `:structural`,
    `:observational_proxy`, and `:governance_value_frame`.
3.  **An orthogonal reducibility axis (`VALID_UNCERTAINTY_AXES`)**:
    irreducible `:aleatory` natural variability ($V$), reducible
    `:epistemic` scientific or governance uncertainty ($U$), and
    `:mixed` composite quantities (Pouillot and Delignette-Muller 2010).

In this vignette we construct a complete eight-class `EvidenceLedger`
for a coupled UK upland peatland and coldwater catchment restoration
study, ingest calibrated `:expert_elicitation` parameters directly from
an `ExpertElicitation.jl` IDEA workshop (Cooke 1991; Hemming, Burgman,
et al. 2018; Hemming, Walshe, et al. 2018), run fail-closed provenance
and BibTeX/DOI citation audits, and record the resulting
parameterisation trail into a `ResilienceCore.ModelLedger`. The
companion tutorial ([From Provenance-Graded Knowledge Gaps to
Value-of-Information Research
Triage](../02_provenance_to_voi_triage/02_provenance_to_voi_triage.md))
shows how to pair the same ledger with `DecisionAnalysis.jl` for
Value-of-Information research triage.

## Calibrating Structured Expert Judgements via `ExpertElicitation.jl`

Before assembling the full evidence ledger, we elicit two focal
parameters that lack direct multi-year field measurements—five-year
survival of drought-primed *Sphagnum* restoration plugs
(`plug_survival`) and statutory consent probability for novel
restoration interventions (`statutory_consent`)—using a three-expert,
three-seed IDEA workshop (Hemming, Burgman, et al. 2018; Hemming,
Walshe, et al. 2018) scored with Cooke’s Classical Model (Cooke 1991).
Loading `ExpertElicitation` activates
`ModelProvenanceExpertElicitationExt`, enabling
`parameter_from_idea_scorecard` and `from_elicitation_card`.

``` julia
include("../_common.jl")
using ExpertElicitation
using ModelProvenance
using Plots
using ResilienceCore
using Tables

questions = [
    ElicitationQuestion(
        :seed_bog_wt, "Mean water-table rise after ditch blocking in UK blanket bogs";
        units = "cm", lower = 0.0, upper = 40.0, is_seed = true, realization = 14.0
    ),
    ElicitationQuestion(
        :seed_charr_ctmax, "Upper lethal thermal limit for juvenile Windermere Arctic charr";
        units = "degC", lower = 18.0, upper = 28.0, is_seed = true, realization = 22.4
    ),
    ElicitationQuestion(
        :seed_cover_yr3, "Third-year Sphagnum cover after conventional plug planting";
        units = "fraction", lower = 0.0, upper = 1.0, is_seed = true, realization = 0.42
    ),
    ElicitationQuestion(
        :plug_survival, "Five-year survival of drought-primed Sphagnum plugs on upland peat";
        units = "fraction", lower = 0.0, upper = 1.0, is_seed = false
    ),
    ElicitationQuestion(
        :statutory_consent, "Probability of timely statutory consent for novel germplasm release";
        units = "probability", lower = 0.0, upper = 1.0, is_seed = false
    ),
]

ws = ElicitationWorkshop("UK Upland Restoration IDEA Panel", questions; protocol = :IDEA)

# E1 and E2 are well-calibrated; E3 is narrowly overconfident on the seed items.
panel_responses = [
    IDEAEstimate(10.0, 19.0, 14.5, 0.80; expert = :E1, variable = :seed_bog_wt),
    IDEAEstimate(8.0, 21.0, 13.0, 0.80; expert = :E2, variable = :seed_bog_wt),
    IDEAEstimate(22.0, 28.0, 25.0, 0.90; expert = :E3, variable = :seed_bog_wt),
    IDEAEstimate(21.4, 23.4, 22.3, 0.80; expert = :E1, variable = :seed_charr_ctmax),
    IDEAEstimate(20.8, 24.0, 22.6, 0.80; expert = :E2, variable = :seed_charr_ctmax),
    IDEAEstimate(24.5, 26.0, 25.2, 0.90; expert = :E3, variable = :seed_charr_ctmax),
    IDEAEstimate(0.32, 0.54, 0.43, 0.80; expert = :E1, variable = :seed_cover_yr3),
    IDEAEstimate(0.28, 0.58, 0.40, 0.80; expert = :E2, variable = :seed_cover_yr3),
    IDEAEstimate(0.65, 0.78, 0.72, 0.90; expert = :E3, variable = :seed_cover_yr3),
    IDEAEstimate(0.46, 0.72, 0.59, 0.80; expert = :E1, variable = :plug_survival),
    IDEAEstimate(0.40, 0.70, 0.55, 0.80; expert = :E2, variable = :plug_survival),
    IDEAEstimate(0.78, 0.90, 0.84, 0.90; expert = :E3, variable = :plug_survival),
    IDEAEstimate(0.35, 0.72, 0.54, 0.80; expert = :E1, variable = :statutory_consent),
    IDEAEstimate(0.30, 0.68, 0.49, 0.80; expert = :E2, variable = :statutory_consent),
    IDEAEstimate(0.75, 0.92, 0.85, 0.90; expert = :E3, variable = :statutory_consent),
]
for resp in panel_responses
    record_response!(ws, resp)
end

scorecard = score_idea_panel(ws; distribution_family = :pert)
card = ElicitationProtocolCard(;
    protocol = :IDEA,
    study_name = :UplandRestorationIDEA2026,
    target_variables = [:plug_survival, :statutory_consent],
    experts = [:E1, :E2, :E3],
    facilitator = "S. Frost",
    n_rounds = 2,
    n_seed_questions = 3,
    aggregation_method = :cooke_performance,
    notes = "Cooke performance-weighted IDEA workshop for upland restoration priors."
)

elicited_params = from_elicitation_card(
    card,
    scorecard;
    weighting = :performance,
    units = Dict(:plug_survival => "fraction", :statutory_consent => "probability"),
    citation_keys = ["Hemming2018MEE", "Hemming2018PLOS", "Cooke1991"],
    source_system = "UK upland restoration IDEA panel"
)

md_table(
    ["Expert", "Seed coverage", "Cooke calibration", "Cooke info", "Perf. weight", "Equal weight"],
    [
        [
            es.expert,
            es.empirical_coverage,
            es.cooke_calibration,
            es.cooke_information,
            es.performance_weight,
            es.equal_weight,
        ] for es in scorecard.expert_scores
    ]
)
```

| Expert | Seed coverage | Cooke calibration | Cooke info | Perf. weight | Equal weight |
|:-------|--------------:|------------------:|-----------:|-------------:|-------------:|
| `:E1`  |           1.0 |             0.642 |      0.436 |        0.653 |        0.333 |
| `:E2`  |           1.0 |             0.642 |      0.232 |        0.347 |        0.333 |
| `:E3`  |           0.0 |             0.003 |      0.885 |          0.0 |        0.333 |

Cooke performance weighting immediately down-weights the overconfident
expert `:E3` (zero seed coverage) and converts both target questions
into validated `:expert_elicitation` `LiteratureParameter` records
carrying exact workshop diagnostics inside `notes`.

## Building an Eight-Class `EvidenceLedger`

We now assemble an eight-parameter, four-gap `EvidenceLedger` combining:

- **Primary empirical measurements (`:empirical`)**: juvenile Arctic
  charr lethal thermal limits (Baroudy and Elliott 1994) and
  inter-annual summer heatwave frequency (explicitly tagged
  `uncertainty_axis = :aleatory` so downstream triage recognises it as
  irreducible climate variability rather than a parametric research
  target).
- **Meta-analytic synthesis (`:meta_analysis`)**: global managed
  peatland water-table GHG emissions slope (<span class="nocase">Evans
  et al.</span> 2021), tagged `:mixed` because site-level random effects
  combine epistemic site bias with weather variability.
- **Proxy-taxon transfer (`:proxy_taxon`)**: salmonid thermal-tolerance
  heritability transferred from *Salmo salar* families (Anttila et al.
  2013), carrying an explicit `transfer_bias_note`.
- **Structured expert elicitation (`:expert_elicitation`)**: the two
  calibrated IDEA parameters emitted above (`plug_survival` and
  `statutory_consent`).
- **True parametric knowledge gaps (`:knowledge_gap`)**: within-species
  *Sphagnum* drought heritability (Turetsky et al. 2025) and multi-year
  field durability of primed restoration plugs (paired with formal
  `KnowledgeGap` entries).
- **All four gap classes (`VALID_GAP_CLASSES`)**: `:parametric`,
  `:structural`, `:observational_proxy`, and `:governance_value_frame`
  (Stirling 2008, 2010).

``` julia
params = LiteratureParameter[
    LiteratureParameter(
        :charr_ctmax,
        "Juvenile Arctic charr upper lethal temperature",
        22.4, 21.5, 23.2, "degC",
        :empirical, ["Baroudy1994a"], "Lake Windermere Salvelinus alpinus",
        "Direct thermal acclimation experiments on focal taxon.";
        uncertainty_axis = :epistemic
    ),
    LiteratureParameter(
        :summer_heatwave_freq,
        "Annual upland drought-heatwave anomaly probability",
        0.22, 0.10, 0.40, "yr^-1",
        :empirical, ["Evans2021"], "UK upland climatology",
        "Inter-annual meteorological stochasticity (irreducible pre-decision variability).";
        uncertainty_axis = :aleatory
    ),
    LiteratureParameter(
        :peat_ghg_slope,
        "Managed peatland GHG response per 10 cm water-table rise",
        2.80, 1.90, 3.70, "tCO2e ha^-1 yr^-1",
        :meta_analysis, ["Evans2021"], "Global managed peatland synthesis",
        "Cross-site regression across drained and rewetted organic soils.";
        uncertainty_axis = :mixed,
        transfer_bias_note = "Site-level predictive interval exceeds grand-mean confidence interval."
    ),
    LiteratureParameter(
        :salmonid_thermal_h2,
        "Thermal-hypoxia tolerance heritability (congeneric proxy)",
        0.34, 0.16, 0.52, "dimensionless",
        :proxy_taxon, ["Anttila2013"], "Atlantic salmon (Salmo salar) families",
        "Transferred from congeneric family-level thermal-hypoxia trials.";
        uncertainty_axis = :epistemic,
        transfer_bias_note = "Hatchery Salmo salar heritability may overstate wild Salvelinus alpinus additive variance."
    ),
    elicited_params[1],
    elicited_params[2],
    LiteratureParameter(
        :sphagnum_drought_h2,
        "Within-species narrow-sense drought heritability in UK Sphagnum",
        0.25, 0.02, 0.55, "dimensionless",
        :knowledge_gap, ["Turetsky2025"], "UK upland Sphagnum populations",
        "Unmeasured in focal UK bog populations; scoping prior bounded by clonal/sexual balance.";
        uncertainty_axis = :epistemic
    ),
    LiteratureParameter(
        :priming_field_durability,
        "Multi-year retention of drought-priming effect in field peat",
        0.45, 0.10, 0.85, "fraction",
        :knowledge_gap, String[], "UK upland peatland deployment sites",
        "No multi-season field validation of greenhouse priming persistence.";
        uncertainty_axis = :epistemic
    ),
]

gaps = KnowledgeGap[
    KnowledgeGap(
        :gap_sphagnum_h2, :sphagnum_drought_h2,
        "Within-species narrow-sense drought heritability across UK Sphagnum populations is unmeasured.",
        "Governs whether selective breeding outperforms standard local plug propagation.",
        "Bounded scoping prior + EVPPI / EVSI phenotyping evaluation.",
        "Multi-site UK Sphagnum common-garden drought phenotyping trial.",
        :high;
        gap_class = :parametric,
        uncertainty_axis = :epistemic,
        estimated_study_cost = 0.065
    ),
    KnowledgeGap(
        :gap_priming_durability, :priming_field_durability,
        "Field durability of pre-deployment drought priming beyond one season is unknown.",
        "Determines whether nursery priming cost yields sustained survival gains.",
        "Sensitivity sweep over field decay rate.",
        "Three-year split-plot upland translocation trial.",
        :high;
        gap_class = :parametric,
        uncertainty_axis = :epistemic,
        estimated_study_cost = 0.090
    ),
    KnowledgeGap(
        :gap_hydro_feedback, :structural,
        "Hydrological hysteresis between peat subsidence and water-table recovery is structurally unresolved.",
        "Could trap degraded bogs in a dry-shrub attractor despite ditch blocking.",
        "Competing two-model dynamical ensemble (reversible vs hysteretic peat hydrology).",
        "Paired piezometer and subsidence-rod BACI hydrological monitoring.",
        :high;
        gap_class = :structural,
        uncertainty_axis = :epistemic,
        estimated_study_cost = 0.045
    ),
    KnowledgeGap(
        :gap_remote_proxy, :observational_proxy,
        "Optical satellite greenness is a noisy proxy for true Sphagnum hummock recovery.",
        "May misclassify vascular-plant expansion as successful bryophyte restoration.",
        "Observation likelihood kernel audited via Blackwell deficiency.",
        "Stratified ground quadrat calibration paired with multispectral drone flights.",
        :medium;
        gap_class = :observational_proxy,
        uncertainty_axis = :mixed,
        estimated_study_cost = 0.030
    ),
    KnowledgeGap(
        :gap_statutory_frame, :statutory_consent,
        "Statutory acceptability and plural stakeholder value frames for novel germplasm remain uncertain.",
        "Can veto deployment regardless of biological performance.",
        "Explicit governance state and cross-frame EVPI comparison.",
        "Structured statutory and landowner consultation workshop.",
        :high;
        gap_class = :governance_value_frame,
        uncertainty_axis = :epistemic,
        estimated_study_cost = 0.025
    ),
]

ledger = EvidenceLedger(
    :uk_upland_restoration,
    "UK Upland Peatland & Coldwater Catchment Restoration",
    "Blanket bog peatlands and coldwater headwater catchments (UK)",
    params,
    gaps,
    ["Regan2002", "Walker2003", "Burgman2005", "Pouillot2010", "Stirling2008", "Stirling2010"],
    "Reference eight-class provenance ledger spanning all five evidence grades and four gap classes."
)

prov = verify_provenance(ledger)
summ = provenance_summary(ledger)
md_table(
    ["Provenance diagnostic", "Value"],
    [
        ["Ledger identifier", prov.id],
        ["Documented parameters", summ.n_parameters],
        ["Non-empirical / non-meta share", "$(round(100 * summ.non_empirical_share; digits = 1))%"],
        ["Knowledge-gap parameter share", "$(round(100 * summ.knowledge_gap_share; digits = 1))%"],
        ["Formal KnowledgeGap records", summ.n_gaps],
        ["Costed gaps / total est. cost", "$(summ.n_costed_gaps) / $(round(summ.total_estimated_study_cost; digits = 3))"],
    ]
)
```

| Provenance diagnostic          |                    Value |
|:-------------------------------|-------------------------:|
| Ledger identifier              | `:uk_upland_restoration` |
| Documented parameters          |                        8 |
| Non-empirical / non-meta share |                    62.5% |
| Knowledge-gap parameter share  |                    25.0% |
| Formal KnowledgeGap records    |                        5 |
| Costed gaps / total est. cost  |                5 / 0.255 |

Because `EvidenceLedger`, `parameters_table(ledger)`, and
`gaps_table(ledger)` implement both `Tables.rowaccess` and
`Tables.columnaccess`, downstream plotting and data pipelines can
consume them directly. `render_provenance_markdown(ledger)` produces a
ready-to-publish Markdown ledger:

``` julia
println(render_provenance_markdown(ledger; pandoc_citations = true))
```

## Evidence Provenance: UK Upland Peatland & Coldwater Catchment Restoration (`uk_upland_restoration`)

- **System:** Blanket bog peatlands and coldwater headwater catchments
  (UK)
- **Parameters:** 8 (`:empirical` = 2, `:meta_analysis` = 1,
  `:proxy_taxon` = 1, `:expert_elicitation` = 2, `:knowledge_gap` = 2;
  non-empirical/non-meta share = 62.5%)
- **Knowledge gaps:** 5 (`:parametric` = 2, `:structural` = 1,
  `:observational_proxy` = 1, `:governance_value_frame` = 1)
- **Uncertainty axes (parameters + gaps):** `:epistemic` = 10,
  `:aleatory` = 1, `:mixed` = 2
- **Notes:** Reference eight-class provenance ledger spanning all five
  evidence grades and four gap classes.

### Parameter Provenance Table

| Parameter | Baseline \[Range\] | Units | Evidence grade | Axis | Source system / notes | Citations |
|----|---:|----|----|----|----|----|
| **Juvenile Arctic charr upper lethal temperature** (`charr_ctmax`) | 22.4 \[21.5, 23.2\] | degC | `:empirical` | `:epistemic` | Lake Windermere Salvelinus alpinus — Direct thermal acclimation experiments on focal taxon. | (Baroudy and Elliott 1994) |
| **Annual upland drought-heatwave anomaly probability** (`summer_heatwave_freq`) | 0.22 \[0.1, 0.4\] | yr^-1 | `:empirical` | `:aleatory` | UK upland climatology — Inter-annual meteorological stochasticity (irreducible pre-decision variability). | (<span class="nocase">Evans et al.</span> 2021) |
| **Managed peatland GHG response per 10 cm water-table rise** (`peat_ghg_slope`) | 2.8 \[1.9, 3.7\] | tCO2e ha^-1 yr^-1 | `:meta_analysis` | `:mixed` | Global managed peatland synthesis — Cross-site regression across drained and rewetted organic soils. *(transfer bias: Site-level predictive interval exceeds grand-mean confidence interval.)* | (<span class="nocase">Evans et al.</span> 2021) |
| **Thermal-hypoxia tolerance heritability (congeneric proxy)** (`salmonid_thermal_h2`) | 0.34 \[0.16, 0.52\] | dimensionless | `:proxy_taxon` | `:epistemic` | Atlantic salmon (Salmo salar) families — Transferred from congeneric family-level thermal-hypoxia trials. *(transfer bias: Hatchery Salmo salar heritability may overstate wild Salvelinus alpinus additive variance.)* | (Anttila et al. 2013) |
| **Five-year survival of drought-primed Sphagnum plugs on upland peat** (`plug_survival`) | 0.5774 \[0.4235, 0.7187\] | fraction | `:expert_elicitation` | `:epistemic` | UK upland restoration IDEA panel — IDEA scorecard “UK Upland Restoration IDEA Panel” (round=latest, 3 experts, 3 seeds, weighting=:performance, 80% CI, family=:pert, Cooke DM cal=0.6417); Structured elicitation (protocol=:IDEA, study=:UplandRestorationIDEA2026, 3 experts, 2 round(s), 3 seed(s), aggregation=:cooke_performance, facilitator=S. Frost); Cooke performance-weighted IDEA workshop for upland restoration priors. | (Hemming, Burgman, et al. 2018; Hemming, Walshe, et al. 2018; Cooke 1991) |
| **Probability of timely statutory consent for novel germplasm release** (`statutory_consent`) | 0.5226 \[0.3223, 0.717\] | probability | `:expert_elicitation` | `:epistemic` | UK upland restoration IDEA panel — IDEA scorecard “UK Upland Restoration IDEA Panel” (round=latest, 3 experts, 3 seeds, weighting=:performance, 80% CI, family=:pert, Cooke DM cal=0.6417); Structured elicitation (protocol=:IDEA, study=:UplandRestorationIDEA2026, 3 experts, 2 round(s), 3 seed(s), aggregation=:cooke_performance, facilitator=S. Frost); Cooke performance-weighted IDEA workshop for upland restoration priors. | (Hemming, Burgman, et al. 2018; Hemming, Walshe, et al. 2018; Cooke 1991) |
| **Within-species narrow-sense drought heritability in UK Sphagnum** (`sphagnum_drought_h2`) | 0.25 \[0.02, 0.55\] | dimensionless | `:knowledge_gap` | `:epistemic` | UK upland Sphagnum populations — Unmeasured in focal UK bog populations; scoping prior bounded by clonal/sexual balance. | (Turetsky et al. 2025) |
| **Multi-year retention of drought-priming effect in field peat** (`priming_field_durability`) | 0.45 \[0.1, 0.85\] | fraction | `:knowledge_gap` | `:epistemic` | UK upland peatland deployment sites — No multi-season field validation of greenhouse priming persistence. | *(none — unmeasured gap)* |

### Knowledge Gap Register

| Gap ID | Target | Class | Axis | Priority | Est. cost | What is unknown | Decision impact | Model treatment | Closure study |
|----|----|----|----|----|---:|----|----|----|----|
| `gap_sphagnum_h2` | `sphagnum_drought_h2` | `:parametric` | `:epistemic` | `:high` | 0.065 | Within-species narrow-sense drought heritability across UK Sphagnum populations is unmeasured. | Governs whether selective breeding outperforms standard local plug propagation. | Bounded scoping prior + EVPPI / EVSI phenotyping evaluation. | Multi-site UK Sphagnum common-garden drought phenotyping trial. |
| `gap_priming_durability` | `priming_field_durability` | `:parametric` | `:epistemic` | `:high` | 0.09 | Field durability of pre-deployment drought priming beyond one season is unknown. | Determines whether nursery priming cost yields sustained survival gains. | Sensitivity sweep over field decay rate. | Three-year split-plot upland translocation trial. |
| `gap_hydro_feedback` | `structural` | `:structural` | `:epistemic` | `:high` | 0.045 | Hydrological hysteresis between peat subsidence and water-table recovery is structurally unresolved. | Could trap degraded bogs in a dry-shrub attractor despite ditch blocking. | Competing two-model dynamical ensemble (reversible vs hysteretic peat hydrology). | Paired piezometer and subsidence-rod BACI hydrological monitoring. |
| `gap_remote_proxy` | `observational_proxy` | `:observational_proxy` | `:mixed` | `:medium` | 0.03 | Optical satellite greenness is a noisy proxy for true Sphagnum hummock recovery. | May misclassify vascular-plant expansion as successful bryophyte restoration. | Observation likelihood kernel audited via Blackwell deficiency. | Stratified ground quadrat calibration paired with multispectral drone flights. |
| `gap_statutory_frame` | `statutory_consent` | `:governance_value_frame` | `:epistemic` | `:high` | 0.025 | Statutory acceptability and plural stakeholder value frames for novel germplasm remain uncertain. | Can veto deployment regardless of biological performance. | Explicit governance state and cross-frame EVPI comparison. | Structured statutory and landowner consultation workshop. |

``` julia
# Visualise the eight-class provenance composition and uncertainty-axis breakdown.
gc = grade_counts(ledger)
gcc = gap_class_counts(ledger)
uac_p = uncertainty_axis_counts(ledger; scope = :parameters)
uac_g = uncertainty_axis_counts(ledger; scope = :gaps)

grade_labels = ["Empirical", "Meta-\nanalysis", "Proxy\ntaxon", "Expert\nelicit.", "Knowl.\ngap"]
grade_vals = [gc[g] for g in VALID_EVIDENCE_GRADES]
grade_cols = [:navy, :steelblue, :darkorange, :purple4, :firebrick]

p1 = bar(
    1:5, grade_vals;
    xticks = (1:5, grade_labels),
    xtickfontsize = 7,
    yticks = 0:1:3,
    ylabel = "Parameter count",
    title = "(A) Parametric Evidence Grades (n = $(length(ledger.parameters)))",
    color = grade_cols,
    linecolor = :black,
    lw = 0.6,
    legend = false,
    ylims = (0, 3.0)
)
for (i, v) in enumerate(grade_vals)
    annotate!(p1, i, v + 0.16, text(string(v), 8, :center))
end

gap_labels = ["Param.", "Struct.", "Obs.\nproxy", "Gov. /\nframe"]
gap_vals = [gcc[c] for c in VALID_GAP_CLASSES]
gap_cols = [:firebrick, :teal, :goldenrod, :slateblue]

p2 = bar(
    1:4, gap_vals;
    xticks = (1:4, gap_labels),
    xtickfontsize = 7,
    yticks = 0:1:3,
    ylabel = "Knowledge-gap count",
    title = "(B) Knowledge-Gap Classes (n = $(length(ledger.knowledge_gaps)))",
    color = gap_cols,
    linecolor = :black,
    lw = 0.6,
    legend = false,
    ylims = (0, 3.0)
)
for (i, v) in enumerate(gap_vals)
    annotate!(p2, i, v + 0.16, text(string(v), 8, :center))
end

axis_labels = ["Epistemic (U)", "Aleatory (V)", "Mixed (V+U)"]
ax_p = [uac_p[:epistemic], uac_p[:aleatory], uac_p[:mixed]]
ax_g = [uac_g[:epistemic], uac_g[:aleatory], uac_g[:mixed]]
p3 = bar(
    (1:3) .- 0.18, ax_p;
    bar_width = 0.34, color = :steelblue, linecolor = :black, lw = 0.6,
    label = "Parameters",
    xticks = (1:3, axis_labels),
    xtickfontsize = 7,
    yticks = 0:2:8,
    ylabel = "Record count",
    title = "(C) Reducibility Axis (V vs. U)",
    ylims = (0, 7.6),
    legend = :topright
)
bar!(
    p3, (1:3) .+ 0.18, ax_g;
    bar_width = 0.34, color = :darkorange, linecolor = :black, lw = 0.6,
    label = "Knowledge gaps"
)

fig = plot(p1, p2, p3; layout = (1, 3), size = (1100, 350), margin = 6Plots.mm)
png_figure(fig)
```

![](01_eight_class_provenance_audit_files/figure-commonmark/cell-5-output-1.png)

## Fail-Closed BibTeX and DOI Citation Auditing

Every non-gap parameter and key citation in `ledger` can be audited
automatically against `vignettes/references.bib` using
`audit_citations`. First we confirm that every key cited by `ledger`
exists in `vignettes/references.bib` with syntactically valid DOIs
(`check_unused = false` because the shared bibliography also serves
Vignette 02). Second, we demonstrate how `audit_citations` fails closed
when a bibliography contains a missing key, a duplicate key, a
LaTeX-escaped `\%` DOI, or a URL-prefixed DOI.

``` julia
bib_path = joinpath(@__DIR__, "..", "references.bib")
clean_report = audit_citations(ledger, bib_path; check_unused = false, strict = true)
println("Clean bibliography audit: ", clean_report)

corrupted_bib = """
@article{Baroudy1994a,
  author = {Baroudy, E. and Elliott, J. M.},
  year   = {1994},
  doi    = {10.1111/j.1095-8649.1994.tb01071.x}
}
@article{Baroudy1994a,
  author = {Baroudy, E. and Elliott, J. M.},
  year   = {1994},
  doi    = {https://doi.org/10.1111/j.1095-8649.1994.tb01071.x}
}
@article{Regan2002,
  author = {Regan, Helen M. and Colyvan, Mark and Burgman, Mark A.},
  year   = {2002},
  doi    = {10.1890/1051-0761(2002)012\\%5B0618:ATATOU\\%5D2.0.CO;2}
}
@article{UnusedOrphan2024,
  author = {Orphan, A.},
  year   = {2024},
  doi    = {10.1000/orphan.2024}
}
"""

bad_report = audit_citations(ledger, corrupted_bib; strict = false)
md_table(
    ["Audit metric", "Clean references.bib", "Corrupted fixture"],
    [
        ["Passed", clean_report.passed, bad_report.passed],
        ["Missing cited keys", length(clean_report.missing_keys), length(bad_report.missing_keys)],
        ["Duplicate BibTeX keys", length(clean_report.duplicate_keys), length(bad_report.duplicate_keys)],
        ["Malformed DOIs", length(clean_report.malformed_dois), length(bad_report.malformed_dois)],
        ["Unused BibTeX keys", length(clean_report.unused_keys), length(bad_report.unused_keys)],
        ["Total audit issues", length(clean_report.issues), length(bad_report.issues)],
    ]
)
```

    Clean bibliography audit: CitationAuditReport(PASSED, bib_entries=24, cited=13, missing=0, duplicate=0, malformed_dois=0, unused=11)

| Audit metric          | Clean references.bib | Corrupted fixture |
|:----------------------|---------------------:|------------------:|
| Passed                |                  yes |                no |
| Missing cited keys    |                    0 |                11 |
| Duplicate BibTeX keys |                    0 |                 1 |
| Malformed DOIs        |                    0 |                 2 |
| Unused BibTeX keys    |                   11 |                 1 |
| Total audit issues    |                    0 |                15 |

## Recording Provenance into a `ResilienceCore.ModelLedger`

Finally, loading `ResilienceCore` activates
`ModelProvenanceResilienceCoreExt`, which emits immutable
`:parameterize` `DerivationEvent`s mapped onto `ResilienceCore`
verification tiers (`:checked_runtime` for `:empirical` and
`:meta_analysis`, `:heuristic` for `:proxy_taxon` and
`:expert_elicitation`, and `:unverified` for `:knowledge_gap` parameters
and `KnowledgeGap` entries).

``` julia
model_ledger = ModelLedger(:upland_restoration_model)
record_provenance!(model_ledger, ledger)
vsummary = verification_summary(model_ledger)

md_table(
    ["ResilienceCore audit metric", "Value"],
    [
        ["Recorded DerivationEvents", length(model_ledger.events)],
        ["Runtime-checked events (empirical + meta)", vsummary[:checked_runtime]],
        ["Heuristic events (proxy + expert)", vsummary[:heuristic]],
        ["Unverified events (knowledge gaps)", vsummary[:unverified]],
        ["Recorded non-empirical share", "$(round(100 * model_ledger.metadata[:non_empirical_share]; digits = 1))%"],
    ]
)
```

| ResilienceCore audit metric               | Value |
|:------------------------------------------|------:|
| Recorded DerivationEvents                 |    13 |
| Runtime-checked events (empirical + meta) |     3 |
| Heuristic events (proxy + expert)         |     3 |
| Unverified events (knowledge gaps)        |     7 |
| Recorded non-empirical share              | 62.5% |

This single `ModelLedger` now binds evidentiary provenance directly to
downstream dynamical composition, coarsening bounds, and decision
certificates without introducing any heavy dependencies into
`ModelProvenance.jl`.

<div id="refs" class="references csl-bib-body hanging-indent">

<div id="ref-Anttila2013" class="csl-entry">

Anttila, Katja, Rashpal S. Dhillon, Elizabeth G. Boulding, et al. 2013.
“Variation in Temperature Tolerance Among Families of Atlantic Salmon
(<span class="nocase">Salmo salar</span>) Is Associated with Hypoxia
Tolerance, Ventricle Size and Myoglobin Level.” *Journal of Experimental
Biology* 216 (7): 1183–90. <https://doi.org/10.1242/jeb.080556>.

</div>

<div id="ref-Baroudy1994a" class="csl-entry">

Baroudy, E., and J. M. Elliott. 1994. “The Critical Thermal Limits for
Juvenile Arctic Charr <span class="nocase">Salvelinus alpinus</span>.”
*Journal of Fish Biology* 45 (6): 1041–53.
<https://doi.org/10.1111/j.1095-8649.1994.tb01071.x>.

</div>

<div id="ref-Burgman2005" class="csl-entry">

Burgman, Mark A. 2005. *Risks and Decisions for Conservation and
Environmental Management*. Cambridge University Press.
<https://doi.org/10.1017/CBO9780511614279>.

</div>

<div id="ref-Cooke1991" class="csl-entry">

Cooke, Roger M. 1991. *Experts in Uncertainty: Opinion and Subjective
Probability in Science*. Oxford University Press.

</div>

<div id="ref-Evans2021" class="csl-entry">

<span class="nocase">Evans, Chris D., Mike Peacock, Andy J. Baird, et
al.</span> 2021. “Overriding Water Table Control on Managed Peatland
Greenhouse Gas Emissions.” *Nature* 593 (7860): 548–52.
<https://doi.org/10.1038/s41586-021-03523-1>.

</div>

<div id="ref-Hemming2018MEE" class="csl-entry">

Hemming, Victoria, Mark A. Burgman, Anca M. Hanea, Marissa F. McBride,
and Bonnie C. Wintle. 2018. “A Practical Guide to Structured Expert
Elicitation Using the IDEA Protocol.” *Methods in Ecology and Evolution*
9 (1): 169–80. <https://doi.org/10.1111/2041-210X.12857>.

</div>

<div id="ref-Hemming2018PLOS" class="csl-entry">

Hemming, Victoria, Terry V. Walshe, Anca M. Hanea, Fiona Fidler, and
Mark A. Burgman. 2018. “Eliciting Improved Quantitative Judgements Using
the IDEA Protocol: A Case Study in Natural Resource Management.” *PLOS
ONE* 13 (6): e0198468. <https://doi.org/10.1371/journal.pone.0198468>.

</div>

<div id="ref-Pouillot2010" class="csl-entry">

Pouillot, Régis, and Marie-Laure Delignette-Muller. 2010. “Evaluating
Variability and Uncertainty Separately in Microbial Quantitative Risk
Assessment Using Two R Packages.” *International Journal of Food
Microbiology* 142 (3): 330–40.
<https://doi.org/10.1016/j.ijfoodmicro.2010.07.011>.

</div>

<div id="ref-Regan2002" class="csl-entry">

Regan, Helen M., Mark Colyvan, and Mark A. Burgman. 2002. “A Taxonomy
and Treatment of Uncertainty for Ecology and Conservation Biology.”
*Ecological Applications* 12 (2): 618–28.
<https://doi.org/10.1890/1051-0761(2002)012%5B0618:ATATOU%5D2.0.CO;2>.

</div>

<div id="ref-Stirling2008" class="csl-entry">

Stirling, Andy. 2008. “‘Opening up’ and ‘Closing down’: Power,
Participation, and Pluralism in the Social Appraisal of Technology.”
*Science, Technology, & Human Values* 33 (2): 262–94.
<https://doi.org/10.1177/0162243907311265>.

</div>

<div id="ref-Stirling2010" class="csl-entry">

Stirling, Andy. 2010. “Keep It Complex.” *Nature* 468 (7327): 1029–31.
<https://doi.org/10.1038/4681029a>.

</div>

<div id="ref-Turetsky2025" class="csl-entry">

Turetsky, Merritt R., David J. Weston, William D. Cox, Caitlin Petro,
and A. Jonathan Shaw. 2025. “The Challenging but Unique Eco-Evolutionary
Aspects of *Sphagnum* Moss.” *New Phytologist* 247: 1608–21.
<https://doi.org/10.1111/nph.70233>.

</div>

<div id="ref-Walker2003" class="csl-entry">

Walker, Warren E., Poul Harremoës, Jan Rotmans, et al. 2003. “Defining
Uncertainty: A Conceptual Basis for Uncertainty Management in
Model-Based Decision Support.” *Integrated Assessment* 4 (1): 5–17.
<https://doi.org/10.1076/iaij.4.1.5.16466>.

</div>

</div>
