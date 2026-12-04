struct _RawParam
    name::Symbol
    label::String
    value::Float64
    lower::Float64
    upper::Float64
    units::String
    grade::Symbol
    citation_keys::Vector{String}
    source_system::String
    notes::String
end

struct _RawGap
    id::Symbol
    parameter::Symbol
    description::String
    impact_mechanism::String
    how_modelled::String
    closure_study::String
    priority::Symbol
end

struct _RawSpec
    id::Symbol
    parameters::Vector{_RawParam}
    knowledge_gaps::Vector{_RawGap}
    key_citations::Vector{String}
end

@testset "verify_provenance" begin
    p1 = LiteratureParameter(
        :r, "Growth rate", 0.4, 0.2, 0.6, "yr^-1",
        :empirical, ["Ref2020"], "Focal system", "Direct measurement."
    )
    p2 = LiteratureParameter(
        :theta, "Unmeasured rate", 0.5, 0.1, 0.9, "yr^-1",
        :knowledge_gap, String[], "Focal system", "No field data."
    )
    g1 = KnowledgeGap(
        :g_theta, :theta, "Unmeasured rate.", "Shifts optimum.",
        "EVPPI.", "Field survey.", :high
    )
    g_struct = KnowledgeGap(
        :g_struct, :structural, "Model structure.", "Shifts threshold.",
        "Multi-model.", "Pilot.", :medium
    )
    ledger = EvidenceLedger(:ok_case, "OK", "System", [p1, p2], [g1, g_struct], ["Ref2020"])

    rep = verify_provenance(ledger)
    @test rep.id === :ok_case
    @test rep.n_parameters == 2
    @test rep.n_gaps == 2
    @test rep.grade_counts[:empirical] == 1
    @test rep.grade_counts[:knowledge_gap] == 1
    @test rep.gap_class_counts[:parametric] == 1
    @test rep.gap_class_counts[:structural] == 1
    @test rep.non_empirical_share == 0.5

    # Duplicate parameter
    dup_p = EvidenceLedger(:dup_p, "D", "S", [p1, p1], [g_struct])
    err = @test_throws ProvenanceValidationError verify_provenance(dup_p)
    @test err.value isa ModelProvenanceError
    @test err.value.ledger_id === :dup_p
    @test err.value.subject === :r
    @test occursin("duplicate parameter", sprint(showerror, err.value))

    # Duplicate gap
    dup_g = EvidenceLedger(:dup_g, "D", "S", [p1, p2], [g1, g1])
    @test_throws ProvenanceValidationError verify_provenance(dup_g)

    # Gap referencing unknown parameter
    g_bad = KnowledgeGap(:g_bad, :unknown_param, "d", "i", "m", "c", :high)
    bad_ref = EvidenceLedger(:bad_ref, "D", "S", [p1], [g_bad])
    @test_throws ProvenanceValidationError verify_provenance(bad_ref)

    # Parametric gap cannot target :structural sentinel
    g_contra = KnowledgeGap(
        :g_contra, :structural, "d", "i", "m", "c", :high; gap_class = :parametric
    )
    @test_throws ProvenanceValidationError verify_provenance(
        EvidenceLedger(:contra, "D", "S", [p1], [g_contra])
    )

    # Uncovered :knowledge_gap parameter
    uncovered = EvidenceLedger(:uncov, "D", "S", [p1, p2], [g_struct])
    @test_throws ProvenanceValidationError verify_provenance(uncovered)

    # Empty knowledge gaps fail by default, succeed with require_gaps=false
    no_gaps = EvidenceLedger(:no_gaps, "D", "S", [p1], KnowledgeGap[])
    @test_throws ProvenanceValidationError verify_provenance(no_gaps)
    rep_nogaps = verify_provenance(no_gaps; require_gaps = false)
    @test rep_nogaps.n_gaps == 0

    # Duck-typed raw struct without new fields (backward compatibility)
    rp1 = _RawParam(:r, "Growth", 0.3, 0.1, 0.5, "yr^-1", :empirical, ["K1"], "Sys", "Note")
    rg1 = _RawGap(:g1, :structural, "Desc", "Impact", "Model", "Study", :high)
    raw_ok = _RawSpec(:raw_ok, [rp1], [rg1], ["K1"])
    rrep = verify_provenance(raw_ok)
    @test rrep.id === :raw_ok
    @test rrep.gap_class_counts[:structural] == 1

    # Invalid raw struct invariants caught by verify_provenance
    rp_bad_grade = _RawParam(:r, "G", 0.3, 0.1, 0.5, "u", :bogus, ["K1"], "S", "N")
    @test_throws ProvenanceValidationError verify_provenance(
        _RawSpec(:bad1, [rp_bad_grade], [rg1], ["K1"])
    )
    rp_bad_order = _RawParam(:r, "G", 0.9, 0.1, 0.5, "u", :empirical, ["K1"], "S", "N")
    @test_throws ProvenanceValidationError verify_provenance(
        _RawSpec(:bad2, [rp_bad_order], [rg1], ["K1"])
    )
    rp_no_cite = _RawParam(:r, "G", 0.3, 0.1, 0.5, "u", :empirical, String[], "S", "N")
    @test_throws ProvenanceValidationError verify_provenance(
        _RawSpec(:bad3, [rp_no_cite], [rg1], String[])
    )
    rg_bad_prio = _RawGap(:g1, :structural, "D", "I", "M", "C", :critical)
    @test_throws ProvenanceValidationError verify_provenance(
        _RawSpec(:bad4, [rp1], [rg_bad_prio], ["K1"])
    )
end
