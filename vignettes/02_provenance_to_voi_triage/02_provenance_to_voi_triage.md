# From Provenance-Graded Knowledge Gaps to Value-of-Information Research Triage
Simon Frost

- [Why Domain Priority and Interval Width Fail as Research Triage
  Rules](#why-domain-priority-and-interval-width-fail-as-research-triage-rules)
- [Formulating the Provenance Ledger and Decision
  Problem](#formulating-the-provenance-ledger-and-decision-problem)
- [Live Provenance-to-VOI Triage with
  `audit_provenance_voi`](#live-provenance-to-voi-triage-with-audit_provenance_voi)
- [Exporting the Triage Audit Back to Downstream
  Pipelines](#exporting-the-triage-audit-back-to-downstream-pipelines)

## Why Domain Priority and Interval Width Fail as Research Triage Rules

Once an ecological model’s parameters and knowledge gaps are documented
in a machine-auditable `EvidenceLedger` (see [Eight-Class Evidence
Provenance, Calibrated Expert Elicitation, and Fail-Closed Citation
Auditing](../01_eight_class_provenance_audit/01_eight_class_provenance_audit.md)),
managers still face a difficult allocation question: **which knowledge
gaps actually deserve empirical research funding before acting?**

Conventional ecological workflows typically rank research targets by
pre-VOI domain intuition (marking most unmeasured biological rates as
`:high` priority), by literature interval width, or by variance-based
sensitivity indices (Saltelli et al. 2019). Statistical decision theory
(Blackwell 1953; Raiffa and Schlaifer 1961; Howard 1966) and its
ecological applications (Yokota and Thompson 2004; Runge et al. 2011;
Williams et al. 2011; Canessa et al. 2015; Bolam et al. 2019) show why
those heuristics systematically misallocate finite monitoring budgets:

- A biological parameter with wide uncertainty can have **strictly zero
  Expected Value of Partial Perfect Information ($\mathrm{EVPPI} = 0$)**
  if it shifts competing management options together without reversing
  their ranking.
- A monitoring assay with positive **Expected Value of Sample
  Information ($\mathrm{EVSI} > 0$)** can still deliver **negative
  Expected Net Benefit of Sampling
  ($\mathrm{ENBS} = \mathrm{EVSI} - c < 0$)** when study cost exceeds
  the decision gain.
- A cheap passive monitoring proxy with large **Blackwell deficiency**
  $\delta(K_{\text{proxy}}, K_{\text{ref}})$ (Blackwell 1953) can fail
  to resolve the action-switching state entirely, collapsing to
  $\mathrm{EVSI} = 0$.
- Conversely, resolving a low-cost **governance or structural gap** can
  unlock far higher net welfare than an expensive biological parameter
  study.

In this vignette we load `DecisionAnalysis` alongside `ModelProvenance`
to activate `ModelProvenanceDecisionAnalysisExt` and run live
decision-theoretic research triage (`audit_provenance_voi`) across a
coastal biocontrol and invasive-species management problem inspired by
Hydra cannibalism-rebound dynamics (Abrams 2009; Regan et al. 2005).

## Formulating the Provenance Ledger and Decision Problem

Consider an invasive crustacean outbreak where managers choose among
three interventions:

- `:no_intervention` (baseline monitoring only),
- `:intensive_culling` (high immediate removal, vulnerable to juvenile
  Hydra cannibalism rebound when adult cannibalism is strong
  (Abrams 2009) and contingent on fisher compliance),
- `:targeted_biocontrol` (native predator protection + selective
  trapping, robust against rebound and lower conflict, with moderate
  baseline cost).

Four binary uncertainties span all four classes in `VALID_GAP_CLASSES`:

1.  **`gap_larval_openness`** (`:parametric`, rated `:high` by domain
    intuition): pelagic larval subsidy strength (`closed` vs `open`),
    shifting absolute biomass in every action nearly identically.
2.  **`gap_hydra_rebound`** (`:structural`, rated `:high`): whether
    removing large adults triggers compensatory juvenile survival
    rebound (`none` vs `strong`).
3.  **`gap_monitoring_proxy`** (`:observational_proxy`, rated `:high`):
    whether passive catch-per-unit-effort plankton tows detect rebound
    states compared with a calibrated juvenile trap-ratio survey.
4.  **`gap_fisher_compliance`** (`:governance_value_frame`, rated
    `:high`): whether commercial fishers comply with selective gear
    rules (`high_compliance` vs `low_compliance`).
5.  **`gap_bycatch_cost`** (`:parametric`, rated `:medium`): minor
    incidental bycatch penalty left unpriced in the first screening
    round to illustrate `:unpriced` tracking.

``` julia
include("../_common.jl")
using DecisionAnalysis
using ModelProvenance
using Plots
using Tables

params = LiteratureParameter[
    LiteratureParameter(
        :baseline_mortality, "Natural adult mortality rate",
        0.42, 0.34, 0.50, "yr^-1", :empirical, ["Abrams2009"],
        "Estuarine focal population", "Baseline mark-recapture mortality rate."
    ),
    LiteratureParameter(
        :larval_openness, "Pelagic larval recruitment subsidy",
        0.50, 0.10, 0.90, "fraction", :knowledge_gap, String[],
        "Coastal lagoon", "Broad unmeasured scoping prior; shifts background abundance."
    ),
    LiteratureParameter(
        :compliance_rate, "Commercial fisher gear-compliance probability",
        0.60, 0.25, 0.90, "probability", :knowledge_gap, String[],
        "Local artisanal fleet", "Unmeasured behavioural compliance under novel gear rules."
    ),
    LiteratureParameter(
        :bycatch_penalty, "Incidental non-target bycatch penalty",
        0.15, 0.05, 0.30, "utility units", :knowledge_gap, String[],
        "Estuarine trap fishery", "Low-magnitude operational cost awaiting pilot data."
    ),
]

gaps = KnowledgeGap[
    KnowledgeGap(
        :gap_larval_openness, :larval_openness,
        "Degree of open-coast larval replenishment is unmeasured.",
        "Alters total standing stock across all management actions.",
        "Binary state axis (closed vs open) + exact EVPPI.",
        "Multi-vessel coastal plankton-tow larval survey.",
        :high;
        gap_class = :parametric,
        uncertainty_axis = :epistemic,
        estimated_study_cost = 1.60
    ),
    KnowledgeGap(
        :gap_hydra_rebound, :structural,
        "Strength of adult-on-juvenile cannibalism rebound under culling is unknown.",
        "Strong Hydra rebound turns intensive culling net-negative relative to biocontrol.",
        "Competing structural hypotheses (none vs strong rebound) + EVSI/ENBS.",
        "Calibrated juvenile-to-adult trap-ratio survey across 12 estuaries.",
        :high;
        gap_class = :structural,
        uncertainty_axis = :epistemic,
        estimated_study_cost = 0.60
    ),
    KnowledgeGap(
        :gap_monitoring_proxy, :observational_proxy,
        "Passive plankton-tow surveys garble latent juvenile rebound states.",
        "Fails to trigger an early switch away from counterproductive culling.",
        "Experiment kernel audited via EVSI, ENBS, and Blackwell deficiency.",
        "High-cost offshore acoustic-and-plankton monitoring programme.",
        :high;
        gap_class = :observational_proxy,
        uncertainty_axis = :mixed,
        estimated_study_cost = 1.80
    ),
    KnowledgeGap(
        :gap_fisher_compliance, :compliance_rate,
        "Fisher compliance with selective biocontrol zones is uncertain.",
        "Low compliance severely erodes biocontrol effectiveness relative to intensive culling.",
        "Governance state axis + stakeholder consultation EVSI/ENBS.",
        "Structured co-management consultation with harbour cooperatives.",
        :high;
        gap_class = :governance_value_frame,
        uncertainty_axis = :epistemic,
        estimated_study_cost = 0.20
    ),
    KnowledgeGap(
        :gap_bycatch_cost, :bycatch_penalty,
        "Exact non-target bycatch penalty for selective traps is unmeasured.",
        "Minor adjustment to operational trap deployment cost.",
        "Deferred to Phase 2 sensitivity check.",
        "On-board observer audit during pilot rollout.",
        :medium;
        gap_class = :parametric,
        uncertainty_axis = :epistemic,
        estimated_study_cost = 0.50
    ),
]

ledger = EvidenceLedger(
    :estuarine_biocontrol_triage,
    "Estuarine Invasive-Species Biocontrol Triage",
    "Coastal lagoon invasive crab management",
    params,
    gaps,
    [
        "Abrams2009", "Blackwell1953", "Bolam2019", "Canessa2015",
        "Howard1966", "RaiffaSchlaifer1961", "Regan2005", "Runge2011",
        "Saltelli2019", "Williams2011", "YokotaThompson2004",
    ],
    "Decision-theoretic triage linking an eight-class EvidenceLedger to exact VOI."
)
verify_provenance(ledger)
```

    (id = :estuarine_biocontrol_triage, n_parameters = 4, n_gaps = 5, grade_counts = Dict(:empirical => 1, :meta_analysis => 0, :proxy_taxon => 0, :expert_elicitation => 0, :knowledge_gap => 3), gap_class_counts = Dict(:parametric => 2, :observational_proxy => 1, :structural => 1, :governance_value_frame => 1), uncertainty_axis_counts = Dict(:mixed => 1, :aleatory => 0, :epistemic => 8), non_empirical_share = 0.75)

Next we construct the exact 8-state `DecisionAnalysis.DecisionProblem`
crossing
`(larval_openness ∈ {closed, open}) × (hydra_rebound ∈ {none, strong}) × (compliance ∈ {high, low})`,
together with a noiseless structural-rebound reference benchmark
(`exp_rebound_ref`) and four candidate observation experiments
(`DecisionAnalysis.Experiment`):

- `exp_rebound_ref`: ideal noiseless rebound-state stress test (cost
  `0.0`), used as the reference channel for Blackwell deficiency
  $\delta(K, K_{\text{ref}})$.
- `exp_plankton`: high-sensitivity larval survey (cost `1.60`) that
  accurately detects `larval_openness` (`0.90 / 0.10`) but carries zero
  information about `hydra_rebound` or `compliance`.
- `exp_trap_ratio`: calibrated juvenile trap-ratio survey (cost `0.60`)
  resolving `hydra_rebound` with `0.90 / 0.10` sensitivity/specificity.
- `exp_expensive_proxy`: costly offshore proxy assay (cost `1.80`) with
  weak, garbled rebound discrimination (`0.68 / 0.32`).
- `exp_dialogue`: low-cost co-management consultation (cost `0.20`)
  resolving `compliance` with `0.90 / 0.10` accuracy.

``` julia
states = Symbol[
    :closed_none_high, :closed_none_low,
    :closed_strong_high, :closed_strong_low,
    :open_none_high, :open_none_low,
    :open_strong_high, :open_strong_low,
]
actions = [:no_intervention, :intensive_culling, :targeted_biocontrol]

# Larval openness adds +1.5 uniformly to every action (large variance, zero rank reversal).
# Hydra rebound reverses intensive_culling vs targeted_biocontrol.
# Low compliance sharply degrades targeted_biocontrol, favouring intensive_culling or no_intervention.
Q = [
    0.0   0.0   0.0   0.0   1.5   1.5   1.5   1.5;   # no_intervention
    7.5   7.2  -1.5  -1.8   9.0   8.7   0.0  -0.3;   # intensive_culling
    7.0   0.2   6.8   0.1   8.5   1.7   8.3   1.6    # targeted_biocontrol
]

# Prior belief across the 8 joint states (uniform 1/8 each).
belief = FiniteBelief(states, fill(1.0 / 8.0, 8))
payoff = PayoffTable(actions, states, Q)
dp = DecisionProblem(payoff, belief; baseline = :no_intervention)

# State partitions for exact single-gap EVPPI
part_larval = [:closed, :closed, :closed, :closed, :open, :open, :open, :open]
part_rebound = [:none, :none, :strong, :strong, :none, :none, :strong, :strong]
part_compliance = [:high, :low, :high, :low, :high, :low, :high, :low]

# Noiseless rebound reference channel and candidate empirical / governance studies
exp_rebound_ref = Experiment(
    [1.0 1.0 0.0 0.0 1.0 1.0 0.0 0.0;
     0.0 0.0 1.0 1.0 0.0 0.0 1.0 1.0];
    signals = [:ref_no_rebound, :ref_strong_rebound],
    states = states,
    cost = 0.0
)

exp_plankton = Experiment(
    [0.90 0.90 0.90 0.90 0.10 0.10 0.10 0.10;
     0.10 0.10 0.10 0.10 0.90 0.90 0.90 0.90];
    signals = [:low_larvae, :high_larvae],
    states = states,
    cost = 1.60
)

exp_trap_ratio = Experiment(
    [0.90 0.90 0.10 0.10 0.90 0.90 0.10 0.10;
     0.10 0.10 0.90 0.90 0.10 0.10 0.90 0.90];
    signals = [:no_rebound_sig, :rebound_sig],
    states = states,
    cost = 0.60
)

exp_expensive_proxy = Experiment(
    [0.68 0.68 0.32 0.32 0.68 0.68 0.32 0.32;
     0.32 0.32 0.68 0.68 0.32 0.32 0.68 0.68];
    signals = [:proxy_quiet, :proxy_alert],
    states = states,
    cost = 1.80
)

exp_dialogue = Experiment(
    [0.90 0.10 0.90 0.10 0.90 0.10 0.90 0.10;
     0.10 0.90 0.10 0.90 0.10 0.90 0.10 0.90];
    signals = [:consensus_ok, :compliance_risk],
    states = states,
    cost = 0.20
)

println("Act-now MEU choice: ", first_choice(decide(dp, MaxExpectedUtility())))
println("Headline EVPI: ", round(Float64(evpi(dp)); digits = 4))
```

    Act-now MEU choice: targeted_biocontrol
    Headline EVPI: 1.875

## Live Provenance-to-VOI Triage with `audit_provenance_voi`

Passing the `EvidenceLedger` and `DecisionProblem` directly to
`audit_provenance_voi` computes exact `EVPI`, per-gap `EVPPI`, costed
`EVSI` and `ENBS`, and exact Le Cam / Blackwell `deficiency` relative to
`exp_rebound_ref`, then classifies every `KnowledgeGap` into an
actionable research-triage decision.

``` julia
audit = audit_provenance_voi(
    ledger,
    dp;
    partitions = Dict(
        :gap_larval_openness => part_larval,
        :gap_hydra_rebound => part_rebound,
        :gap_fisher_compliance => part_compliance,
    ),
    experiments = Dict(
        :gap_larval_openness => exp_plankton,
        :gap_hydra_rebound => exp_trap_ratio,
        :gap_monitoring_proxy => exp_expensive_proxy,
        :gap_fisher_compliance => exp_dialogue,
    ),
    reference_experiment = exp_rebound_ref,
    tol = 1.0e-9
)

println(audit)

rows = Tables.rowtable(audit)
md_table(
    ["Gap ID", "Class", "Pre-VOI priority", "EVPPI", "EVSI", "Cost", "ENBS", "Blackwell def.", "Triage status"],
    [
        [
            r.gap_id,
            r.gap_class,
            r.priority,
            r.evppi,
            r.evsi,
            r.estimated_study_cost,
            r.enbs,
            r.blackwell_deficiency,
            r.triage_status,
        ] for r in rows
    ]
)
```

    ProvenanceVOIAudit(:estuarine_biocontrol_triage, evpi=1.875, gaps=5, zero_voi_high=1, neg_enbs=2, pos_enbs=2)

| Gap ID | Class | Pre-VOI priority | EVPPI | EVSI | Cost | ENBS | Blackwell def. | Triage status |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|
| `:gap_larval_openness` | `:parametric` | `:high` | 0.0 | 0.0 | 1.6 | -1.6 | 0.5 | `:zero_voi_do_not_fund` |
| `:gap_hydra_rebound` | `:structural` | `:high` | 1.875 | 1.432 | 0.6 | 0.832 | 0.1 | `:fund_study` |
| `:gap_monitoring_proxy` | `:observational_proxy` | `:high` | — | 0.459 | 1.8 | -1.341 | 0.32 | `:redesign_study` |
| `:gap_fisher_compliance` | `:governance_value_frame` | `:high` | 1.275 | 0.952 | 0.2 | 0.752 | 0.5 | `:fund_study` |
| `:gap_bycatch_cost` | `:parametric` | `:medium` | — | — | 0.5 | — | — | `:unpriced` |

Look closely at what the automated provenance audit reveals across the
four `:high`-priority gaps:

- **`zero_voi_high_priority_gaps` = 1**: `gap_larval_openness` was rated
  `:high` priority and spans a wide `[0.10, 0.90]` scoping interval, yet
  because larval openness shifts every management option identically,
  its exact `EVPPI = 0.0` and `EVSI = 0.0`—funding the plankton survey
  loses `-1.60` net utility (`:zero_voi_do_not_fund`).
- **`negative_enbs_studies` = 2**: Both the irrelevant larval plankton
  survey (`ENBS = -1.60`) and the costly garbled offshore monitoring
  proxy (`gap_monitoring_proxy`, positive `EVSI` yet `ENBS < 0` and
  large Blackwell deficiency) fail cost–benefit triage
  (`:redesign_study` / `:zero_voi_do_not_fund`).
- **`positive_enbs_studies` = 2**: The calibrated juvenile trap-ratio
  survey (`gap_hydra_rebound`) and the low-cost stakeholder consultation
  (`gap_fisher_compliance`) both deliver positive net benefit
  (`:fund_study`), proving that resolving structural ecology and
  governance compliance outranks high-variance nuisance biology.

``` julia
priced = [r for r in rows if r.enbs !== nothing]
gnames = [replace(String(r.gap_id), "gap_" => "") for r in priced]
glabels = [replace(s, "_" => "\n") for s in gnames]
evppi_v = [r.evppi === nothing ? 0.0 : r.evppi for r in priced]
evsi_v = [r.evsi === nothing ? 0.0 : r.evsi for r in priced]
enbs_v = [Float64(r.enbs) for r in priced]
def_v = [r.blackwell_deficiency === nothing ? NaN : Float64(r.blackwell_deficiency) for r in priced]

x = collect(1:length(priced))
p1 = bar(
    x .- 0.24, evppi_v;
    bar_width = 0.22, color = :navy, linecolor = :black, lw = 0.6,
    label = "EVPPI",
    xticks = (x, glabels),
    xtickfontsize = 8,
    ylabel = "Expected decision value",
    title = "(A) EVPPI, EVSI, and Costed ENBS by Gap",
    ylims = (-1.9, 2.55),
    legend = :top,
    legend_columns = 3,
    legendfontsize = 7
)
bar!(
    p1, x, evsi_v;
    bar_width = 0.22, color = :steelblue, linecolor = :black, lw = 0.6,
    label = "EVSI"
)
enbs_cols = [v > 0 ? :forestgreen : :firebrick for v in enbs_v]
bar!(
    p1, x .+ 0.24, enbs_v;
    bar_width = 0.22, color = enbs_cols, linecolor = :black, lw = 0.6,
    label = "ENBS (+/-)"
)
hline!(p1, [0.0]; color = :black, ls = :dash, lw = 1.0, label = false)

p2 = scatter(
    def_v, enbs_v;
    markersize = 8,
    color = enbs_cols,
    markerstrokecolor = :black,
    xlabel = "Blackwell deficiency vs. rebound reference",
    ylabel = "Expected Net Benefit of Sampling (ENBS)",
    title = "(B) Blackwell Deficiency vs. Net Benefit",
    xlims = (0.0, 0.65),
    ylims = (minimum(enbs_v) - 0.5, maximum(enbs_v) + 0.6),
    legend = false
)
hline!(p2, [0.0]; color = :black, ls = :dash, lw = 1.0)
for i in eachindex(gnames)
    dy = enbs_v[i] >= 0 ? 0.22 : -0.26
    annotate!(p2, def_v[i], enbs_v[i] + dy, text(gnames[i], 7, :center))
end

fig = plot(p1, p2; layout = (1, 2), size = (1040, 380), margin = 5Plots.mm)
png_figure(fig)
```

![](02_provenance_to_voi_triage_files/figure-commonmark/cell-5-output-1.png)

## Exporting the Triage Audit Back to Downstream Pipelines

Because `ProvenanceVOIAudit` implements `Tables.jl` directly, any
downstream table sink (CSV, DataFrames, or Quarto summary tables) can
ingest the audit without custom glue, and
`audit_provenance_voi(ledger, voi_summary::AbstractDict)` accepts
precomputed VOI summaries—including `DecisionAnalysis.VOIEstimate`
values—directly from external simulation runs.

``` julia
summary_tbl = Tables.columntable(audit)
md_table(
    ["Summary counter", "Count"],
    [
        ["Total documented gaps", audit.n_gaps],
        ["High-priority gaps with zero VOI", audit.zero_voi_high_priority_gaps],
        ["Studies with positive ENBS (> 0)", audit.positive_enbs_studies],
        ["Studies with negative ENBS (< 0)", audit.negative_enbs_studies],
        ["Unpriced gaps awaiting study design", audit.unpriced_gaps],
        ["Tables.jl rows exported", length(summary_tbl.gap_id)],
    ]
)
```

| Summary counter                     | Count |
|:------------------------------------|------:|
| Total documented gaps               |     5 |
| High-priority gaps with zero VOI    |     1 |
| Studies with positive ENBS (\> 0)   |     2 |
| Studies with negative ENBS (\< 0)   |     2 |
| Unpriced gaps awaiting study design |     1 |
| Tables.jl rows exported             |     5 |

<div id="refs" class="references csl-bib-body hanging-indent">

<div id="ref-Abrams2009" class="csl-entry">

Abrams, Peter A. 2009. “When Does Greater Mortality Increase Population
Size? The Long History and Diverse Mechanisms Underlying the Hydra
Effect.” *Ecology Letters* 12 (5): 462–74.
<https://doi.org/10.1111/j.1461-0248.2009.01282.x>.

</div>

<div id="ref-Blackwell1953" class="csl-entry">

Blackwell, David. 1953. “Equivalent Comparisons of Experiments.” *The
Annals of Mathematical Statistics* 24 (2): 265–72.
<https://doi.org/10.1214/aoms/1177729032>.

</div>

<div id="ref-Bolam2019" class="csl-entry">

Bolam, Friederike C., Matthew J. Grainger, Kerrie L. Mengersen, et al.
2019. “Using the Value of Information to Improve Conservation Decision
Making.” *Biological Reviews* 94 (2): 629–47.
<https://doi.org/10.1111/brv.12471>.

</div>

<div id="ref-Canessa2015" class="csl-entry">

Canessa, Stefano, Gurutzeta Guillera-Arroita, José J. Lahoz-Monfort, et
al. 2015. “When Do We Need More Data? A Primer on Calculating the Value
of Information for Applied Ecologists.” *Methods in Ecology and
Evolution* 6 (10): 1219–28. <https://doi.org/10.1111/2041-210X.12423>.

</div>

<div id="ref-Howard1966" class="csl-entry">

Howard, Ronald A. 1966. “Information Value Theory.” *IEEE Transactions
on Systems Science and Cybernetics* 2 (1): 22–26.
<https://doi.org/10.1109/TSSC.1966.300074>.

</div>

<div id="ref-RaiffaSchlaifer1961" class="csl-entry">

Raiffa, Howard, and Robert Schlaifer. 1961. *Applied Statistical
Decision Theory*. Division of Research, Graduate School of Business
Administration, Harvard University.

</div>

<div id="ref-Regan2005" class="csl-entry">

Regan, Helen M., Yakov Ben-Haim, Bill Langford, et al. 2005. “Robust
Decision-Making Under Severe Uncertainty for Conservation Management.”
*Ecological Applications* 15 (4): 1471–77.
<https://doi.org/10.1890/03-5419>.

</div>

<div id="ref-Runge2011" class="csl-entry">

Runge, Michael C., Sarah J. Converse, and James E. Lyons. 2011. “Which
Uncertainty? Using Expert Elicitation and Expected Value of Information
to Design an Adaptive Program.” *Biological Conservation* 144 (4):
1214–23. <https://doi.org/10.1016/j.biocon.2010.12.020>.

</div>

<div id="ref-Saltelli2019" class="csl-entry">

Saltelli, Andrea, Ksenia Aleksankina, William Becker, et al. 2019. “Why
so Many Published Sensitivity Analyses Are False: A Systematic Review of
Sensitivity Analysis Practices.” *Environmental Modelling & Software*
114: 29–39. <https://doi.org/10.1016/j.envsoft.2019.01.012>.

</div>

<div id="ref-Williams2011" class="csl-entry">

Williams, Byron K., Mitchell J. Eaton, and David R. Breininger. 2011.
“Adaptive Resource Management and the Value of Information.” *Ecological
Modelling* 222 (18): 3429–36.
<https://doi.org/10.1016/j.ecolmodel.2011.07.003>.

</div>

<div id="ref-YokotaThompson2004" class="csl-entry">

Yokota, Fumie, and Kimberly M. Thompson. 2004. “Value of Information
Analysis in Environmental Health Risk Management Decisions: Past,
Present, and Future.” *Risk Analysis* 24 (3): 635–50.
<https://doi.org/10.1111/j.0272-4332.2004.00464.x>.

</div>

</div>
