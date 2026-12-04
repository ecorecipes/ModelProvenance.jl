@testset "Weak-dependency extensions (live co-load)" begin
    # Shared test ledger
    p_emp = LiteratureParameter(
        :r_base, "Baseline survival", 0.72, 0.65, 0.8, "yr^-1",
        :empirical, ["Cooke1991"], "Focal population", "Direct mark-recapture."
    )
    p_proxy = LiteratureParameter(
        :h2_trait, "Trait heritability", 0.35, 0.15, 0.55, "dimensionless",
        :proxy_taxon, ["Anttila2013"], "Related congener", "Transferred estimate.",
        transfer_bias_note = "Wild additive variance may be lower."
    )
    p_gap = LiteratureParameter(
        :rebound, "Cannibalism rebound parameter", 0.5, 0.1, 0.9, "dimensionless",
        :knowledge_gap, String[], "Focal estuary", "Unmeasured in field."
    )
    g_high_zero = KnowledgeGap(
        :gap_nuisance, :h2_trait, "Nuisance proxy variance.",
        "Shifts both actions equally.", "Sensitivity sweep.",
        "Expensive genetic assay.", :high;
        estimated_study_cost = 2.0
    )
    g_high_pos = KnowledgeGap(
        :gap_rebound, :rebound, "Uncertain cannibalism rebound.",
        "Reverses biocontrol optimality.", "EVPPI + EVSI.",
        "Juvenile trap-ratio survey.", :high;
        estimated_study_cost = 0.5
    )
    g_obs = KnowledgeGap(
        :gap_monitor, :observational_proxy, "Passive monitoring garbles latent state.",
        "Fails to trigger timely intervention.", "Blackwell deficiency.",
        "Calibrated juvenile trapping.", :high;
        gap_class = :observational_proxy,
        estimated_study_cost = 3.0
    )
    g_unpriced = KnowledgeGap(
        :gap_gov, :governance_value_frame, "Stakeholder compliance.",
        "May limit rollout.", "Governance scenario.",
        "Structured stakeholder dialogue.", :medium;
        gap_class = :governance_value_frame
    )

    ledger = EvidenceLedger(
        :ext_demo,
        "Extension Co-Load Demo",
        "Estuarine biocontrol",
        [p_emp, p_proxy, p_gap],
        [g_high_zero, g_high_pos, g_obs, g_unpriced],
        ["Cooke1991", "Anttila2013"]
    )

    # ==========================================================================
    # 1. ModelProvenanceResilienceCoreExt
    # ==========================================================================
    @testset "ResilienceCore extension" begin
        evs_all = to_derivation_events(ledger)
        @test length(evs_all) == 7
        @test all(e -> e isa ResilienceCore.DerivationEvent, evs_all)
        @test all(e -> e.kind === :parameterize, evs_all)
        @test evs_all[1].target === :r_base
        @test evs_all[1].verification === :checked_runtime
        @test evs_all[1].inputs == [:Cooke1991]
        @test evs_all[2].verification === :heuristic
        @test evs_all[3].verification === :unverified
        @test evs_all[4].target === :gap_nuisance
        @test evs_all[4].witness[:record_type] === :knowledge_gap

        evs_params_only = to_derivation_events(ledger; include_gaps = false)
        @test length(evs_params_only) == 3

        ml = ResilienceCore.ModelLedger(:estuarine_model)
        ret = record_provenance!(ml, ledger)
        @test ret === ml
        @test length(ml.events) == 7
        @test ml.metadata[:provenance_id] === :ext_demo
        @test ml.metadata[:n_provenance_parameters] == 3
        @test ml.metadata[:n_provenance_gaps] == 4
        @test ml.metadata[:non_empirical_share] ≈ 2 / 3

        # ResilienceCore protocol methods directly on EvidenceLedger
        @test ResilienceCore.derivation_events(ledger) == evs_all
        dl = ResilienceCore.derivation_ledger(ledger)
        @test dl isa ResilienceCore.ModelLedger
        @test dl.model_name === :ext_demo
        @test length(dl.events) == 7
        ld = ResilienceCore.ledger_dict(dl)
        @test ld["model_name"] == "ext_demo"
        @test length(ld["events"]) == 7
        @test occursin(":parameterize", ResilienceCore.ledger_markdown(dl))
    end

    # ==========================================================================
    # 2. ModelProvenanceDecisionAnalysisExt
    # ==========================================================================
    @testset "DecisionAnalysis extension" begin
        # Build a real DecisionProblem & experiments with exact Blackwell deficiency
        payoff = DecisionAnalysis.PayoffTable(
            [:no_action, :intervene],
            [:low_rebound, :high_rebound],
            [0.0 0.0; 5.0 -4.0]
        )
        belief = DecisionAnalysis.FiniteBelief([:low_rebound, :high_rebound], [0.5, 0.5])
        dp = DecisionAnalysis.DecisionProblem(payoff, belief; baseline = :no_action)
        exp_oracle = DecisionAnalysis.Experiment(
            [1.0 0.0; 0.0 1.0];
            signals = [:s_low, :s_high],
            states = [:low_rebound, :high_rebound],
            cost = 0.0
        )
        exp_good = DecisionAnalysis.Experiment(
            [0.85 0.15; 0.15 0.85];
            signals = [:trap_low, :trap_high],
            states = [:low_rebound, :high_rebound],
            cost = 0.5
        )
        exp_noisy = DecisionAnalysis.Experiment(
            [0.55 0.45; 0.45 0.55];
            signals = [:tow_low, :tow_high],
            states = [:low_rebound, :high_rebound],
            cost = 3.0
        )

        evpi_val = Float64(DecisionAnalysis.evpi(dp))
        evsi_good = Float64(DecisionAnalysis.evsi(dp, exp_good))
        enbs_good = Float64(DecisionAnalysis.enbs(dp, exp_good))
        evsi_noisy = Float64(DecisionAnalysis.evsi(dp, exp_noisy))
        enbs_noisy = Float64(DecisionAnalysis.enbs(dp, exp_noisy))

        @test evpi_val ≈ 2.0
        @test enbs_good > 0.0
        @test enbs_noisy < 0.0

        voi_dict = Dict{Symbol, Any}(
            :evpi => evpi_val,
            :evppi_gap_nuisance => 0.0,
            :evsi_gap_nuisance => 0.0,
            :enbs_gap_nuisance => -2.0,
            :evppi_gap_rebound => DecisionAnalysis.VOIEstimate(
                :evppi, :exact, evpi_val, 0.0, (; act_now = 0.0, cells = 0.0), (;)
            ),
            :evsi_gap_rebound => evsi_good,
            :enbs_gap_rebound => enbs_good,
            :evsi_gap_monitor => evsi_noisy,
            :enbs_gap_monitor => enbs_noisy,
            :enbs_extra_rct => -1.5,
        )

        audit = audit_provenance_voi(
            ledger, voi_dict;
            proxy_experiments = Dict(:gap_monitor => exp_noisy, :gap_rebound => exp_good),
            reference_experiment = exp_oracle
        )
        @test audit isa ProvenanceVOIAudit
        @test audit.ledger_id === :ext_demo
        @test audit.evpi ≈ evpi_val
        @test audit.n_gaps == 4
        @test length(audit) == 4
        @test !isempty(audit)
        @test audit.zero_voi_high_priority_gaps >= 1
        @test audit.negative_enbs_studies == 3 # nuisance (-2.0), monitor (<0), extra_rct (-1.5)
        @test audit.positive_enbs_studies == 1 # rebound (>0)
        @test audit.unpriced_gaps == 1 # gap_gov

        r_nuis = audit.records[1]
        @test r_nuis.gap_id === :gap_nuisance
        @test r_nuis.decision_relevant === false
        @test r_nuis.triage_status === :zero_voi_do_not_fund

        r_reb = audit.records[2]
        @test r_reb.gap_id === :gap_rebound
        @test r_reb.decision_relevant === true
        @test r_reb.triage_status === :fund_study
        @test r_reb.blackwell_deficiency ≈ 0.15 atol = 1.0e-6

        r_mon = audit.records[3]
        @test r_mon.gap_id === :gap_monitor
        @test r_mon.blackwell_deficiency ≈ 0.45 atol = 1.0e-6

        r_gov = audit.records[4]
        @test r_gov.triage_status === :unpriced

        # Tables.jl interface on ProvenanceVOIAudit
        @test Tables.istable(typeof(audit))
        @test Tables.rowaccess(typeof(audit))
        @test Tables.columnaccess(typeof(audit))
        @test Tables.schema(audit) isa Tables.Schema
        arows = Tables.rowtable(audit)
        acols = Tables.columntable(audit)
        @test length(arows) == 4
        @test acols.triage_status[2] === :fund_study
        @test occursin("ProvenanceVOIAudit(:ext_demo", sprint(show, audit))
        @test occursin("GapVOIRecord(:gap_rebound", sprint(show, r_reb))

        # Direct DecisionProblem overload
        part_rebound = [:low_rebound, :high_rebound]
        part_trivial = [:pooled, :pooled]
        audit_dp = audit_provenance_voi(
            ledger, dp;
            partitions = Dict(:gap_rebound => part_rebound, :gap_nuisance => part_trivial),
            experiments = Dict(:gap_rebound => exp_good, :gap_monitor => exp_noisy),
            reference_experiment = exp_oracle
        )
        @test audit_dp.evpi ≈ evpi_val
        @test audit_dp.records[1].evppi ≈ 0.0 atol = 1.0e-12
        @test audit_dp.records[2].evppi ≈ evpi_val atol = 1.0e-12
        @test audit_dp.records[2].enbs ≈ enbs_good atol = 1.0e-12
        @test audit_dp.records[3].blackwell_deficiency ≈ 0.45 atol = 1.0e-6
        @test audit_dp.zero_voi_high_priority_gaps >= 1

        # Nested gap_map and derived ENBS from estimated_study_cost
        audit_nested = audit_provenance_voi(
            ledger,
            Dict(
                :gap_rebound => (; evppi = 1.8, evsi = 1.1),
                :gap_nuisance => (; evppi = 0.0, evsi = 0.0)
            )
        )
        @test audit_nested.records[2].enbs ≈ 0.6 # 1.1 - estimated_study_cost(0.5)
        @test audit_nested.records[1].enbs ≈ -2.0 # 0.0 - estimated_study_cost(2.0)
        @test_throws ArgumentError audit_provenance_voi(ledger, voi_dict; tol = -1.0)
    end

    # ==========================================================================
    # 3. ModelProvenanceExpertElicitationExt
    # ==========================================================================
    @testset "ExpertElicitation extension" begin
        qs = [
            ExpertElicitation.ElicitationQuestion(
                :seed1, "Known survival of temperate reference taxon";
                units = "fraction", lower = 0.0, upper = 1.0,
                is_seed = true, realization = 0.62
            ),
            ExpertElicitation.ElicitationQuestion(
                :seed2, "Known dispersal distance in baseline trials";
                units = "km", lower = 0.0, upper = 20.0,
                is_seed = true, realization = 6.5
            ),
            ExpertElicitation.ElicitationQuestion(
                :seed3, "Known restoration establishment probability";
                units = "fraction", lower = 0.0, upper = 1.0,
                is_seed = true, realization = 0.45
            ),
            ExpertElicitation.ElicitationQuestion(
                :plug_survival, "Five-year survival of drought-primed Sphagnum plugs";
                units = "fraction", lower = 0.0, upper = 1.0, is_seed = false
            ),
            ExpertElicitation.ElicitationQuestion(
                :crossing_rate, "Successful sporophyte crossing probability";
                units = "fraction", lower = 0.0, upper = 1.0, is_seed = false
            ),
        ]
        ws = ExpertElicitation.ElicitationWorkshop(
            "UK Peatland IDEA Panel", qs; protocol = :IDEA
        )

        # Well-calibrated expert E1, moderately calibrated E2, overconfident E3
        resps = [
            ExpertElicitation.IDEAEstimate(0.52, 0.72, 0.61, 0.8; expert = :E1, variable = :seed1),
            ExpertElicitation.IDEAEstimate(0.45, 0.78, 0.64, 0.8; expert = :E2, variable = :seed1),
            ExpertElicitation.IDEAEstimate(0.75, 0.85, 0.8, 0.9; expert = :E3, variable = :seed1),
            ExpertElicitation.IDEAEstimate(4.5, 9.0, 6.4, 0.8; expert = :E1, variable = :seed2),
            ExpertElicitation.IDEAEstimate(3.0, 11.0, 7.0, 0.8; expert = :E2, variable = :seed2),
            ExpertElicitation.IDEAEstimate(12.0, 15.0, 13.5, 0.9; expert = :E3, variable = :seed2),
            ExpertElicitation.IDEAEstimate(0.35, 0.58, 0.46, 0.8; expert = :E1, variable = :seed3),
            ExpertElicitation.IDEAEstimate(0.3, 0.62, 0.48, 0.8; expert = :E2, variable = :seed3),
            ExpertElicitation.IDEAEstimate(0.1, 0.2, 0.15, 0.9; expert = :E3, variable = :seed3),
            ExpertElicitation.IDEAEstimate(0.48, 0.74, 0.62, 0.8; expert = :E1, variable = :plug_survival),
            ExpertElicitation.IDEAEstimate(0.42, 0.7, 0.56, 0.8; expert = :E2, variable = :plug_survival),
            ExpertElicitation.IDEAEstimate(0.8, 0.92, 0.86, 0.9; expert = :E3, variable = :plug_survival),
            ExpertElicitation.IDEAEstimate(0.25, 0.55, 0.4, 0.8; expert = :E1, variable = :crossing_rate),
            ExpertElicitation.IDEAEstimate(0.2, 0.6, 0.38, 0.8; expert = :E2, variable = :crossing_rate),
            ExpertElicitation.IDEAEstimate(0.65, 0.85, 0.75, 0.9; expert = :E3, variable = :crossing_rate),
        ]
        for r in resps
            ExpertElicitation.record_response!(ws, r)
        end

        scorecard = ExpertElicitation.score_idea_panel(ws; distribution_family = :pert)

        # parameter_from_idea_scorecard across weighting schemes
        lp_perf = parameter_from_idea_scorecard(
            scorecard, :plug_survival;
            weighting = :performance,
            units = "fraction",
            citation_keys = ["Hemming2018PLOS", "Cooke1991"]
        )
        @test lp_perf isa LiteratureParameter
        @test lp_perf.name === :plug_survival
        @test lp_perf.grade === :expert_elicitation
        @test lp_perf.lower <= lp_perf.value <= lp_perf.upper
        @test lp_perf.citation_keys == ["Hemming2018PLOS", "Cooke1991"]
        @test occursin("Cooke DM cal=", lp_perf.notes)

        for w in (:equal_mean, :median, :trimmed_mean)
            lp_w = parameter_from_idea_scorecard(scorecard, :plug_survival; weighting = w)
            @test lp_w.grade === :expert_elicitation
            @test lp_w.lower <= lp_w.value <= lp_w.upper
        end
        @test_throws ArgumentError parameter_from_idea_scorecard(
            scorecard, :plug_survival; weighting = :bogus
        )
        @test_throws ArgumentError parameter_from_idea_scorecard(scorecard, :nonexistent)
        @test_throws ArgumentError parameter_from_idea_scorecard(scorecard) # >1 targets

        # Single IDEATargetComparison method
        lp_tc = parameter_from_idea_scorecard(scorecard.target_comparisons[2]; units = "fraction")
        @test lp_tc.name === :crossing_rate
        @test lp_tc.grade === :expert_elicitation

        # ElicitationProtocolCard conversions
        card = ExpertElicitation.ElicitationProtocolCard(;
            protocol = :IDEA,
            study_name = :FutureMossPanel2026,
            target_variables = [:plug_survival, :crossing_rate],
            experts = [:E1, :E2, :E3],
            facilitator = "S. Frost",
            n_rounds = 2,
            n_seed_questions = 3,
            aggregation_method = :cooke_performance,
            notes = "Two-round remote IDEA workshop."
        )

        # 1. Card + IDEAScorecard
        params_sc = from_elicitation_card(
            card, scorecard;
            units = Dict(:plug_survival => "fraction", :crossing_rate => "fraction"),
            citation_keys = ["Hemming2018PLOS"]
        )
        @test length(params_sc) == 2
        @test [p.name for p in params_sc] == [:plug_survival, :crossing_rate]
        @test all(p -> p.grade === :expert_elicitation, params_sc)
        @test occursin("FutureMossPanel2026", params_sc[1].notes)

        # 2. Card + explicit (target, value, lower, upper)
        p_explicit = from_elicitation_card(
            card, :plug_survival, 0.6, 0.45, 0.75; units = "fraction"
        )
        @test p_explicit.grade === :expert_elicitation
        @test p_explicit.value == 0.6

        # 3. Card + IDEASummary
        idea_r1 = [
            ExpertElicitation.IDEAEstimate(0.45, 0.75, 0.6, 0.8; expert = :E1, variable = :plug_survival),
            ExpertElicitation.IDEAEstimate(0.4, 0.72, 0.58, 0.8; expert = :E2, variable = :plug_survival),
        ]
        summary_obj = ExpertElicitation.idea_aggregate(idea_r1)
        p_sum = from_elicitation_card(card, summary_obj; units = "fraction")
        @test p_sum.name === :plug_survival
        @test p_sum.grade === :expert_elicitation

        # 4. Card + Dict with LinearPool & NamedTuple
        tc1 = scorecard.target_comparisons[1]
        params_dict = from_elicitation_card(
            card,
            Dict(
                :plug_survival => tc1.perf_pool,
                :crossing_rate => (; lower = 0.2, value = 0.4, upper = 0.6)
            );
            ci = 0.8
        )
        @test length(params_dict) == 2
        @test all(p -> p.grade === :expert_elicitation, params_dict)
        @test params_dict[1].lower <= params_dict[1].value <= params_dict[1].upper

        # 5. Card with embedded diagnostics[:estimates]
        card_embedded = ExpertElicitation.ElicitationProtocolCard(;
            protocol = :SHELF,
            study_name = :EmbeddedPanel2026,
            target_variables = [:plug_survival],
            experts = [:E1, :E2],
            diagnostics = Dict{Symbol, Any}(
                :estimates => Dict(:plug_survival => (0.45, 0.6, 0.75))
            )
        )
        params_emb = from_elicitation_card(card_embedded)
        @test length(params_emb) == 1
        @test params_emb[1].value == 0.6
        @test_throws ArgumentError from_elicitation_card(card)

        # Round-trip into verified EvidenceLedger
        el_ledger = EvidenceLedger(
            :elicited_peatland,
            "Elicited Peatland Parameters",
            "UK upland bogs",
            params_sc,
            [
                KnowledgeGap(
                    :g_plug, :plug_survival, "Five-year field survival unverified.",
                    "Controls restoration ROI.", "Cooke-weighted PERT.",
                    "Five-year translocation plot.", :high
                ),
            ],
            ["Hemming2018PLOS"]
        )
        vrep = verify_provenance(el_ledger)
        @test vrep.grade_counts[:expert_elicitation] == 2
    end
end
