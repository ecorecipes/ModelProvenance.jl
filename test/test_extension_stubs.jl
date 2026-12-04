@testset "weak-dependency extension stubs (unloaded)" begin
    p = LiteratureParameter(
        :r_max, "Intrinsic growth rate", 0.35, 0.2, 0.5, "yr^-1",
        :empirical, ["Cooke1991"], "Focal system", "Field measurement."
    )
    g = KnowledgeGap(
        :g_struct, :structural, "Unknown functional form.",
        "Alters tipping threshold.", "Multi-model ensemble.",
        "Field perturbation.", :high
    )
    ledger = EvidenceLedger(:stub_test, "Stub Ledger", "Test", [p], [g], ["Cooke1991"])

    for (fn, pkg, thunk) in (
            (:to_derivation_events, :ResilienceCore, () -> to_derivation_events(ledger)),
            (:record_provenance!, :ResilienceCore, () -> record_provenance!(nothing, ledger)),
            (
                :audit_provenance_voi, :DecisionAnalysis,
                () -> audit_provenance_voi(ledger, Dict(:evpi => 0.5)),
            ),
            (:from_elicitation_card, :ExpertElicitation, () -> from_elicitation_card(nothing)),
            (
                :parameter_from_idea_scorecard, :ExpertElicitation,
                () -> parameter_from_idea_scorecard(nothing, :q1),
            ),
        )
        err = try
            thunk()
            nothing
        catch e
            e
        end
        @test err isa MissingProvenanceExtensionError
        @test err isa ModelProvenanceError
        @test err.fn === fn
        @test err.pkg === pkg
        msg = sprint(showerror, err)
        @test occursin(String(fn), msg)
        @test occursin(String(pkg), msg)
    end
end
