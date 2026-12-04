# Helper duck-typed struct mimicking EcologicalCaseStudies.CaseStudySpec
struct _MockCaseStudySpec
    id::Symbol
    title::String
    system::String
    parameters::Vector{LiteratureParameter}
    knowledge_gaps::Vector{KnowledgeGap}
    key_citations::Vector{String}
    summary::String
end

@testset "Core constants, types, EvidenceLedger & Tables.jl" begin
    @test VALID_EVIDENCE_GRADES == (
        :empirical, :meta_analysis, :proxy_taxon, :expert_elicitation, :knowledge_gap,
    )
    @test VALID_GAP_CLASSES == (
        :parametric, :structural, :observational_proxy, :governance_value_frame,
    )
    @test VALID_UNCERTAINTY_AXES == (:aleatory, :epistemic, :mixed)
    @test VALID_PRIORITIES == (:high, :medium, :low)

    # Exact 10-argument EcologicalCaseStudies.jl constructor compatibility
    p_emp = LiteratureParameter(
        :ctmax, "Upper lethal temperature", 22.4, 21.5, 23.2, "degC",
        :empirical, ["Baroudy1994a"], "Windermere Arctic charr",
        "Direct laboratory acclimation trials."
    )
    @test p_emp.name === :ctmax
    @test p_emp.value == 22.4
    @test p_emp.uncertainty_axis === :epistemic
    @test p_emp.transfer_bias_note == ""

    # Optional kwargs for uncertainty_axis and transfer_bias_note
    p_meta = LiteratureParameter(
        :ghg_slope, "Water-table GHG slope", 2.8, 1.9, 3.7, "tCO2e/ha/yr/10cm",
        :meta_analysis, ["Evans2021"], "Global managed peatlands",
        "Hierarchical meta-analysis.",
        uncertainty_axis = :mixed,
        transfer_bias_note = "Site-level random effect exceeds grand-mean SE."
    )
    p_proxy = LiteratureParameter(
        :h2_thermal, "Thermal tolerance heritability", 0.3, 0.15, 0.45, "dimensionless",
        :proxy_taxon, ["Anttila2013"], "Hatchery rainbow trout",
        "Transferred from congeneric salmonid.",
        uncertainty_axis = :epistemic,
        transfer_bias_note = "Hatchery heritability typically overstates wild h^2."
    )
    p_expert = LiteratureParameter(
        :consent_prob, "Statutory consent probability", 0.55, 0.25, 0.8, "probability",
        :expert_elicitation, ["Hemming2018PLOS"], "UK regulatory workshop",
        "Cooke-weighted IDEA panel."
    )
    p_gap = LiteratureParameter(
        :f2_survival, "Wild F2 hybrid survival", 0.65, 0.3, 0.9, "fraction",
        :knowledge_gap, String[], "Scottish Arctic charr lochs",
        "Unmeasured in wild crosses.",
        uncertainty_axis = :epistemic
    )
    p_aleatory = LiteratureParameter(
        :heatwave_prob, "Annual summer heatwave frequency", 0.22, 0.1, 0.4, "yr^-1",
        :empirical, ["Evans2021"], "UK Met Office climatology",
        "Inter-annual climate stochasticity.",
        uncertainty_axis = :aleatory
    )

    # Validation checks on LiteratureParameter
    @test_throws ArgumentError LiteratureParameter(
        :bad, "Bad grade", 1.0, 0.0, 2.0, "u", :made_up, ["K1"], "sys", "note"
    )
    @test_throws ArgumentError LiteratureParameter(
        :bad, "Bad axis", 1.0, 0.0, 2.0, "u", :empirical, ["K1"], "sys", "note";
        uncertainty_axis = :bogus
    )
    @test_throws ArgumentError LiteratureParameter(
        :bad, "Non-finite", NaN, 0.0, 2.0, "u", :empirical, ["K1"], "sys", "note"
    )
    @test_throws ArgumentError LiteratureParameter(
        :bad, "Out of order", 3.0, 0.0, 2.0, "u", :empirical, ["K1"], "sys", "note"
    )
    @test_throws ArgumentError LiteratureParameter(
        :bad, "Missing citation", 1.0, 0.0, 2.0, "u", :empirical, String[], "sys", "note"
    )
    @test_throws ArgumentError LiteratureParameter(
        :bad, "Empty key", 1.0, 0.0, 2.0, "u", :empirical, ["  "], "sys", "note"
    )

    # Equality, hash, and show on LiteratureParameter
    p_emp2 = LiteratureParameter(
        :ctmax, "Upper lethal temperature", 22.4, 21.5, 23.2, "degC",
        :empirical, ["Baroudy1994a"], "Windermere Arctic charr",
        "Direct laboratory acclimation trials."
    )
    @test p_emp == p_emp2
    @test hash(p_emp) == hash(p_emp2)
    @test occursin(":ctmax", sprint(show, p_emp))
    @test occursin(":empirical", sprint(show, p_emp))

    # Exact 6-arg and 7-arg KnowledgeGap compatibility + new kwargs
    g_param = KnowledgeGap(
        :gap_f2, :f2_survival, "Wild F2 hybrid survival is unmeasured.",
        "Determines outbreeding depression risk.",
        "Discrete hypothesis state + EVSI.",
        "Multi-loch F2 survival trial."
    )
    @test g_param.priority === :high
    @test g_param.gap_class === :parametric
    @test g_param.uncertainty_axis === :epistemic
    @test g_param.estimated_study_cost === nothing

    g_struct = KnowledgeGap(
        :gap_struct, :structural, "Competing trophic cascade vs hysteresis mechanics.",
        "Reverses management ranking.",
        "Competing dynamical models (EVMI).",
        "Targeted hydrological pilot.",
        :high;
        estimated_study_cost = 1.2
    )
    @test g_struct.gap_class === :structural
    @test g_struct.estimated_study_cost == 1.2

    g_obs = KnowledgeGap(
        :gap_proxy, :observational_proxy, "Passive counts garble juvenile rebound.",
        "Zero-EVSI monitoring channel.",
        "Blackwell deficiency audit.",
        "Calibrated juvenile trap-ratio survey.",
        :medium;
        gap_class = :observational_proxy,
        uncertainty_axis = :mixed,
        estimated_study_cost = 0.4
    )
    g_gov = KnowledgeGap(
        :gap_consent, :consent_prob, "Uncertain statutory consent for novel plugs.",
        "Vetoes deployment regardless of biology.",
        "Governance state + stakeholder ENBS.",
        "Structured statutory consultation.",
        :low;
        gap_class = :governance_value_frame,
        estimated_study_cost = 0.25
    )

    # Validation checks on KnowledgeGap
    @test_throws ArgumentError KnowledgeGap(:x, :structural, "d", "i", "m", "c", :urgent)
    @test_throws ArgumentError KnowledgeGap(
        :x, :structural, "d", "i", "m", "c", :high; gap_class = :invalid
    )
    @test_throws ArgumentError KnowledgeGap(
        :x, :structural, "d", "i", "m", "c", :high; uncertainty_axis = :invalid
    )
    @test_throws ArgumentError KnowledgeGap(
        :x, :structural, "d", "i", "m", "c", :high; estimated_study_cost = -0.1
    )
    @test_throws ArgumentError KnowledgeGap(
        :x, :structural, "d", "i", "m", "c", :high; estimated_study_cost = Inf
    )

    @test g_struct == KnowledgeGap(
        :gap_struct, :structural, "Competing trophic cascade vs hysteresis mechanics.",
        "Reverses management ranking.",
        "Competing dynamical models (EVMI).",
        "Targeted hydrological pilot.",
        :high;
        estimated_study_cost = 1.2
    )
    @test hash(g_struct) == hash(
        KnowledgeGap(
            :gap_struct, :structural, "Competing trophic cascade vs hysteresis mechanics.",
            "Reverses management ranking.",
            "Competing dynamical models (EVMI).",
            "Targeted hydrological pilot.",
            :high;
            estimated_study_cost = 1.2
        )
    )
    @test occursin(":gap_struct", sprint(show, g_struct))
    @test occursin("cost=1.2", sprint(show, g_struct))

    # EvidenceLedger construction (positional & keyword)
    params = [p_emp, p_meta, p_proxy, p_expert, p_gap, p_aleatory]
    gaps = [g_param, g_struct, g_obs, g_gov]
    ledger = EvidenceLedger(
        :demo_eight_class,
        "Eight-Class Provenance Demo",
        "Temperate freshwater & peatland testbed",
        params,
        gaps,
        ["Baroudy1994a", "Evans2021", "Anttila2013", "Hemming2018PLOS"],
        "Reference ledger covering all five grades and four gap classes."
    )
    ledger_kw = EvidenceLedger(
        :demo_eight_class;
        title = "Eight-Class Provenance Demo",
        system = "Temperate freshwater & peatland testbed",
        parameters = params,
        knowledge_gaps = gaps,
        key_citations = ["Baroudy1994a", "Evans2021", "Anttila2013", "Hemming2018PLOS"],
        notes = "Reference ledger covering all five grades and four gap classes."
    )
    @test ledger == ledger_kw
    @test hash(ledger) == hash(ledger_kw)
    @test occursin("EvidenceLedger(:demo_eight_class", sprint(show, ledger))
    @test occursin("non-empirical=", sprint(show, MIME("text/plain"), ledger))
    @test_throws ArgumentError EvidenceLedger(
        :bad, "T", "S", params, gaps, [""]
    )

    # Summary analytics
    gc = grade_counts(ledger)
    @test gc[:empirical] == 2
    @test gc[:meta_analysis] == 1
    @test gc[:proxy_taxon] == 1
    @test gc[:expert_elicitation] == 1
    @test gc[:knowledge_gap] == 1

    gcc = gap_class_counts(ledger)
    @test gcc[:parametric] == 1
    @test gcc[:structural] == 1
    @test gcc[:observational_proxy] == 1
    @test gcc[:governance_value_frame] == 1

    uac_all = uncertainty_axis_counts(ledger)
    @test uac_all[:epistemic] == 7
    @test uac_all[:aleatory] == 1
    @test uac_all[:mixed] == 2
    @test uncertainty_axis_counts(ledger; scope = :parameters)[:aleatory] == 1
    @test uncertainty_axis_counts(ledger; scope = :gaps)[:mixed] == 1
    @test_throws ArgumentError uncertainty_axis_counts(ledger; scope = :invalid)

    @test non_empirical_share(ledger) ≈ 3 / 6
    @test non_empirical_share(ledger; include_meta = true) ≈ 4 / 6
    empty_ledger = EvidenceLedger(:empty)
    @test non_empirical_share(empty_ledger) == 0.0

    summ = provenance_summary(ledger)
    @test summ.id === :demo_eight_class
    @test summ.n_parameters == 6
    @test summ.n_gaps == 4
    @test summ.n_key_citations == 4
    @test summ.priority_counts[:high] == 2
    @test summ.priority_counts[:medium] == 1
    @test summ.priority_counts[:low] == 1
    @test summ.n_costed_gaps == 3
    @test summ.total_estimated_study_cost ≈ 1.85
    @test summ.knowledge_gap_share ≈ 1 / 6

    # Accessor helpers
    @test parameter_value(ledger, :ctmax) == 22.4
    @test parameter_interval(ledger, :ctmax) == (21.5, 23.2)
    @test_throws ArgumentError parameter_value(ledger, :nonexistent)
    @test_throws ArgumentError parameter_interval(ledger, :nonexistent)
    kg_copy = knowledge_gaps_for(ledger)
    @test kg_copy == gaps
    @test kg_copy !== ledger.knowledge_gaps

    # Tables.jl row & column access on EvidenceLedger, parameters_table, gaps_table
    @test Tables.istable(typeof(ledger))
    @test Tables.rowaccess(typeof(ledger))
    @test Tables.columnaccess(typeof(ledger))
    lrows = Tables.rowtable(ledger)
    lcols = Tables.columntable(ledger)
    @test length(lrows) == 6
    @test lrows[1].name === :ctmax
    @test lrows[1].width ≈ 1.7
    @test lcols.grade == [
        :empirical, :meta_analysis, :proxy_taxon, :expert_elicitation, :knowledge_gap,
        :empirical,
    ]
    @test Tables.schema(ledger) isa Tables.Schema

    ptbl = parameters_table(ledger)
    @test Tables.istable(typeof(ptbl))
    @test Tables.rowaccess(typeof(ptbl))
    @test Tables.columnaccess(typeof(ptbl))
    @test length(ptbl) == 6
    @test !isempty(ptbl)
    @test occursin("ParametersTable(6", sprint(show, ptbl))
    @test Tables.columntable(ptbl).name == lcols.name
    @test Tables.rowtable(ptbl)[3].transfer_bias_note ==
        "Hatchery heritability typically overstates wild h^2."

    gtbl = gaps_table(ledger)
    @test Tables.istable(typeof(gtbl))
    @test Tables.rowaccess(typeof(gtbl))
    @test Tables.columnaccess(typeof(gtbl))
    @test length(gtbl) == 4
    @test !isempty(gtbl)
    @test occursin("GapsTable(4", sprint(show, gtbl))
    gcols = Tables.columntable(gtbl)
    @test gcols.gap_class == [
        :parametric, :structural, :observational_proxy, :governance_value_frame,
    ]
    @test gcols.estimated_study_cost == Union{Nothing, Float64}[nothing, 1.2, 0.4, 0.25]
    @test Tables.rowtable(gtbl)[2].id === :gap_struct

    # Duck-typed CaseStudySpec compatibility
    mock = _MockCaseStudySpec(
        :mock_case, "Mock Ecological Case", "Alpine stream", params, gaps,
        ["Baroudy1994a", "Evans2021"], "Duck-typed case spec."
    )
    @test grade_counts(mock) == gc
    @test gap_class_counts(mock) == gcc
    @test provenance_summary(mock).id === :mock_case
    @test length(Tables.rowtable(parameters_table(mock))) == 6
    @test length(Tables.rowtable(gaps_table(mock))) == 4
    @test parameter_value(mock, :ctmax) == 22.4
    @test_throws ArgumentError provenance_summary((; not_a_ledger = 1))
end
