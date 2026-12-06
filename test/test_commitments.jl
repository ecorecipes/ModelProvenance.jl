struct _MockConceptionAudit
    unanimous_actions::Vector{Symbol}
    contestation_regime::Symbol
    frame_voi::Float64
end

struct _MockConceptionAuditWithFlags
    unanimous_actions::Vector{Symbol}
    dimension_flags::Dict{Symbol, Bool}
end

struct _MockVOIValue
    value::Float64
end

@testset "Normative & Conceptual Commitment Ledgers (Newman & Peres-Neto, 2026)" begin
    # Constants
    @test VALID_COMMITMENT_LAYERS == (:substantive, :representational, :technical)
    @test VALID_CONTESTATION_DIMENSIONS == (
        :element_weighting,
        :spatial_scale,
        :scale_representation,
        :biological_dimension,
        :unit_boundary,
        :membership_scope,
        :temporal_frame,
        :assessment_purpose,
        :utility_curvature,
    )
    @test length(VALID_CONTESTATION_DIMENSIONS) == 9

    # Constructors & default data_resolvable discipline
    c_sub = ConceptualCommitment(
        :c_purpose,
        :biodiversity,
        :substantive,
        :assessment_purpose,
        "Prioritise persistence of endemic cold-water salmonids",
        ["Maximise total species richness", "Maximise functional dispersion"],
        "Statutory conservation mandate for upland charr lochs.";
        citations = ["Newman2026"]
    )
    @test c_sub.id === :c_purpose
    @test c_sub.concept === :biodiversity
    @test c_sub.layer === :substantive
    @test c_sub.dimension === :assessment_purpose
    @test c_sub.consequential === nothing
    @test c_sub.data_resolvable === false
    @test c_sub.citations == ["Newman2026"]

    c_rep = ConceptualCommitment(
        :c_weight;
        concept = :biodiversity,
        layer = :representational,
        dimension = :element_weighting,
        chosen = "Hill number q = 1 (Shannon exponential)",
        alternatives = ["Hill number q = 0 (richness)", "Hill number q = 2 (inverse Simpson)"],
        justification = "Balances rare endemics against dominant taxa.",
        citations = ["Newman2026", "Chao2014"]
    )
    @test c_rep.data_resolvable === false
    @test c_rep.consequential === nothing

    c_util = ConceptualCommitment(;
        id = :c_risk,
        concept = :resilience,
        layer = :representational,
        dimension = :utility_curvature,
        chosen = "Concave CRRA utility (gamma = 2.0) | precautionary",
        alternatives = ["Risk-neutral expected value", "Minimax regret"],
        justification = "Penalises irreversible extinction thresholds.",
        consequential = true,
        citations = ["Newman2026"]
    )
    @test c_util.data_resolvable === false
    @test c_util.consequential === true

    c_tech = ConceptualCommitment(
        :c_estimator,
        :biodiversity,
        :technical,
        :scale_representation,
        "Coverage-standardised Chao-Jost estimator",
        ["Raw observed richness", "Minimum-sample rarefaction"],
        "Corrects uneven survey completeness across lochs.",
        false,
        true,
        ["Chao2014"]
    )
    @test c_tech.data_resolvable === true
    @test c_tech.consequential === false

    # Equality, hash, and show
    c_sub_copy = ConceptualCommitment(
        :c_purpose,
        :biodiversity,
        :substantive,
        :assessment_purpose,
        "Prioritise persistence of endemic cold-water salmonids",
        ["Maximise total species richness", "Maximise functional dispersion"],
        "Statutory conservation mandate for upland charr lochs.",
        nothing,
        false,
        ["Newman2026"]
    )
    @test c_sub == c_sub_copy
    @test hash(c_sub) == hash(c_sub_copy)
    @test occursin("ConceptualCommitment(:c_purpose", sprint(show, c_sub))
    @test occursin("layer=:substantive", sprint(show, c_sub))
    @test occursin("data_resolvable=false", sprint(show, c_sub))

    # Scalar ArgumentError validations on ConceptualCommitment
    @test_throws ArgumentError ConceptualCommitment(
        :bad, :biodiversity, :normative, :spatial_scale, "chosen", ["alt"], "just"
    )
    @test_throws ArgumentError ConceptualCommitment(
        :bad, :biodiversity, :substantive, :made_up_dim, "chosen", ["alt"], "just"
    )
    @test_throws ArgumentError ConceptualCommitment(
        :bad, :biodiversity, :substantive, :spatial_scale, "   ", ["alt"], "just"
    )
    @test_throws ArgumentError ConceptualCommitment(
        :bad, :biodiversity, :substantive, :spatial_scale, "chosen", ["alt"], ""
    )
    @test_throws ArgumentError ConceptualCommitment(
        :bad, :biodiversity, :substantive, :spatial_scale, "chosen", [" "], "just"
    )
    @test_throws ArgumentError ConceptualCommitment(
        :bad, :biodiversity, :substantive, :spatial_scale, "chosen", ["alt"], "just";
        citations = [""]
    )

    # Epistemic/normative boundary enforcement (ProvenanceValidationError) + override
    err_sub = @test_throws ProvenanceValidationError ConceptualCommitment(
        :bad_sub, :biodiversity, :substantive, :membership_scope,
        "Native taxa only", ["All taxa"], "Statutory scope.";
        data_resolvable = true
    )
    @test err_sub.value isa ModelProvenanceError
    @test err_sub.value.ledger_id === :biodiversity
    @test err_sub.value.subject === :bad_sub
    @test occursin("allow_override = true", sprint(showerror, err_sub.value))

    @test_throws ProvenanceValidationError ConceptualCommitment(
        :bad_rep, :biodiversity, :representational, :unit_boundary,
        "Catchment polygons", ["10 km grid cells"], "Hydrological connectivity.";
        data_resolvable = true
    )

    err_tech = @test_throws ProvenanceValidationError ConceptualCommitment(
        :bad_tech, :biodiversity, :technical, :temporal_frame,
        "Five-year rolling mean", ["Annual point estimate"], "Reduces survey noise.";
        data_resolvable = false
    )
    @test err_tech.value.subject === :bad_tech

    c_override_rep = ConceptualCommitment(
        :ov_rep, :biodiversity, :representational, :spatial_scale,
        "1 km grain", ["10 km grain"], "Empirical variogram range justifies scale.";
        data_resolvable = true, allow_override = true
    )
    @test c_override_rep.data_resolvable === true

    c_override_tech = ConceptualCommitment(
        :ov_tech, :biodiversity, :technical, :biological_dimension,
        "Fixed priors", ["Empirical Bayes"], "No focal calibration sample available.";
        data_resolvable = false, allow_override = true
    )
    @test c_override_tech.data_resolvable === false

    # CommitmentLedger construction, uniqueness, collection interface, equality, show
    dt1 = DateTime(2026, 5, 1, 10, 0, 0)
    dt2 = DateTime(2026, 5, 2, 12, 30, 0)
    src_vec = [c_sub, c_rep, c_util, c_tech]
    ledger = CommitmentLedger(
        "Upland Loch Assessment", src_vec;
        created_at = dt1, notes = "Box 4 ECC disclosure for upland lochs."
    )
    ledger_pos = CommitmentLedger(
        "Upland Loch Assessment", src_vec, dt2, "Box 4 ECC disclosure for upland lochs."
    )
    ledger_kw = CommitmentLedger(
        "Upland Loch Assessment";
        commitments = src_vec, created_at = dt2,
        notes = "Box 4 ECC disclosure for upland lochs."
    )

    # External vector mutation does not alias ledger
    push!(src_vec, c_override_rep)
    @test length(ledger) == 4
    @test !isempty(ledger)
    @test eltype(CommitmentLedger) === ConceptualCommitment
    @test collect(ledger) == [c_sub, c_rep, c_util, c_tech]
    @test haskey(ledger, :c_purpose)
    @test !haskey(ledger, :nonexistent)
    @test ledger[:c_weight] == c_rep
    @test_throws KeyError ledger[:nonexistent]

    # Equality and hash exclude created_at
    @test ledger == ledger_pos
    @test ledger == ledger_kw
    @test hash(ledger) == hash(ledger_pos)
    @test occursin("CommitmentLedger(\"Upland Loch Assessment\"", sprint(show, ledger))
    @test occursin("normative=75.0%", sprint(show, MIME("text/plain"), ledger))

    # Ledger constructor validation
    @test_throws ArgumentError CommitmentLedger("   ")
    err_dup = @test_throws ProvenanceValidationError CommitmentLedger(
        "Duplicate Test", [c_sub, c_sub]
    )
    @test err_dup.value.subject === :c_purpose

    # Analytics: layer_counts, dimension_counts, consequential_commitments,
    # data_resolvable_split, commitment_summary
    lc = layer_counts(ledger)
    @test lc == Dict(:substantive => 1, :representational => 2, :technical => 1)

    dc = dimension_counts(ledger)
    @test length(dc) == 9
    @test dc[:assessment_purpose] == 1
    @test dc[:element_weighting] == 1
    @test dc[:utility_curvature] == 1
    @test dc[:scale_representation] == 1
    @test dc[:spatial_scale] == 0
    @test dc[:temporal_frame] == 0

    cc = consequential_commitments(ledger)
    @test length(cc) == 1
    @test cc[1].id === :c_risk

    sp = data_resolvable_split(ledger)
    @test [c.id for c in sp.data_resolvable] == [:c_estimator]
    @test [c.id for c in sp.normative_judgment] == [:c_purpose, :c_weight, :c_risk]
    @test [c.id for c in sp.unknown_consequential] == [:c_purpose, :c_weight]

    summ = commitment_summary(ledger)
    @test summ.model_name == "Upland Loch Assessment"
    @test summ.n_commitments == 4
    @test summ.n_data_resolvable == 1
    @test summ.n_normative_judgment == 3
    @test summ.normative_share ≈ 0.75
    @test summ.n_consequential == 1
    @test summ.n_non_consequential == 1
    @test summ.n_unknown_consequential == 2
    @test summ.n_unique_citations == 2

    # Empty ledger edge cases
    empty_cl = CommitmentLedger("Empty Model")
    @test isempty(empty_cl)
    @test length(empty_cl) == 0
    @test commitment_summary(empty_cl).normative_share == 0.0
    @test isempty(data_resolvable_split(empty_cl).data_resolvable)
    @test isempty(consequential_commitments(empty_cl))
    @test isempty(commitments_table(empty_cl))
    @test occursin("*(None recorded.)*", render_commitments_markdown(empty_cl))

    # verify_commitments: passing & fail-closed checks
    vrep = verify_commitments(ledger; bib_keys = ["Newman2026", "Chao2014"])
    @test vrep.n_commitments == 4
    @test verify_commitments(
        ledger; bib_keys = Set(["Newman2026", "Chao2014"]), require_citations = true
    ).n_unique_citations == 2

    # Missing alternatives
    c_no_alt = ConceptualCommitment(
        :c_no_alt;
        concept = :biodiversity,
        layer = :substantive,
        dimension = :membership_scope,
        chosen = "Native species only",
        justification = "Statutory remit."
    )
    l_no_alt = CommitmentLedger("No Alt Model", [c_no_alt])
    @test_throws ProvenanceValidationError verify_commitments(l_no_alt)
    @test verify_commitments(l_no_alt; require_alternatives = false).n_commitments == 1

    # Missing citations when require_citations = true
    @test_throws ProvenanceValidationError verify_commitments(
        l_no_alt; require_alternatives = false, require_citations = true
    )

    # Unknown BibTeX key throws CitationAuditError
    err_cit = @test_throws CitationAuditError verify_commitments(
        ledger; bib_keys = ["Newman2026"]
    )
    @test err_cit.value isa ModelProvenanceError
    @test err_cit.value.n_issues == 2
    @test occursin("Chao2014", sprint(showerror, err_cit.value))

    # Passing bare String for bib_keys throws ArgumentError
    @test_throws ArgumentError verify_commitments(ledger; bib_keys = "Newman2026")

    # Mutated duplicate ID caught by verify_commitments
    l_mut = CommitmentLedger("Mutated Dup", [c_sub])
    push!(l_mut.commitments, c_sub)
    @test_throws ProvenanceValidationError verify_commitments(l_mut)

    # Seamless audit_citations integration (solo & paired with EvidenceLedger)
    sample_bib = """
    @article{Newman2026,
      author  = {Newman, Erica A. and Peres-Neto, Pedro R.},
      title   = {Essentially contested concepts in ecology},
      journal = {Ecological Monographs},
      year    = {2026},
      doi     = {10.1002/ecm.70098}
    }
    @article{Chao2014,
      author  = {Chao, Anne and Gotelli, Nicholas J. and Hsieh, T. C.},
      title   = {Rarefaction and extrapolation with Hill numbers},
      journal = {Ecological Monographs},
      year    = {2014},
      doi     = {10.1890/13-0133.1}
    }
    """
    bib_rep = audit_citations(ledger, sample_bib; strict = true)
    @test bib_rep.passed
    @test bib_rep.n_cited_keys == 2

    # Tables.jl interface on commitments_table and CommitmentLedger directly
    ctbl = commitments_table(ledger)
    @test Tables.istable(typeof(ctbl))
    @test Tables.rowaccess(typeof(ctbl))
    @test Tables.columnaccess(typeof(ctbl))
    @test Tables.schema(ctbl) isa Tables.Schema
    @test length(ctbl) == 4
    @test !isempty(ctbl)
    @test occursin("CommitmentsTable(4 row(s)", sprint(show, ctbl))

    ccols = Tables.columntable(ctbl)
    crows = Tables.rowtable(ctbl)
    @test ccols.id == [:c_purpose, :c_weight, :c_risk, :c_estimator]
    @test ccols.layer == [:substantive, :representational, :representational, :technical]
    @test ccols.data_resolvable == [false, false, false, true]
    @test ccols.consequential == Union{Nothing, Bool}[nothing, nothing, true, false]
    @test ccols.n_alternatives == [2, 2, 2, 2]
    @test ccols.n_citations == [1, 2, 1, 1]
    @test crows[2].citations == "Newman2026; Chao2014"

    @test Tables.istable(CommitmentLedger)
    @test Tables.rowaccess(CommitmentLedger)
    @test Tables.columnaccess(CommitmentLedger)
    @test Tables.schema(ledger) == Tables.schema(ctbl)
    @test Tables.columntable(ledger).id == ccols.id
    @test length(Tables.rowtable(ledger)) == 4

    # Markdown rendering (Box 4 disclosure, zero raw HTML)
    md = render_commitments_markdown(ledger; include_timestamp = true)
    @test occursin("## Conceptual & Normative Commitments (Box 4 Disclosure): Upland Loch Assessment", md)
    @test occursin("### Substantive Commitments (Normative — What Matters)", md)
    @test occursin("### Representational Commitments (Operationalisation & Formalisation)", md)
    @test occursin("### Technical Commitments (Data-Resolvable Implementation)", md)
    @test occursin("**Created:** 2026-05-01T10:00:00", md)
    @test occursin("**Notes:** Box 4 ECC disclosure for upland lochs.", md)
    @test occursin("Concave CRRA utility (gamma = 2.0) \\| precautionary", md)
    @test occursin("[@Newman2026; @Chao2014]", md)
    @test occursin("| Unassessed |", md)
    @test occursin("| Yes |", md)
    @test occursin("| No |", md)
    # Zero raw HTML tags
    @test !occursin('<', md)
    @test !occursin('>', md)

    md_custom = render_commitments_markdown(
        ledger;
        title = "Methods Box 4",
        pandoc_citations = false,
        include_summary = false
    )
    @test occursin("## Methods Box 4: Upland Loch Assessment", md_custom)
    @test !occursin("**Epistemic vs normative split:**", md_custom)
    @test occursin("| Newman2026, Chao2014 |", md_custom)
    @test !occursin("[@Newman2026", md_custom)

    # annotate_consequential_commitments: Case (a) Dict & NamedTuple
    l_base = CommitmentLedger("Base", [c_sub, c_rep, c_override_rep, c_tech])
    ann_dict = annotate_consequential_commitments(
        l_base,
        Dict(:c_purpose => true, :element_weighting => false, :spatial_scale => true)
    )
    # Original ledger is untouched
    @test l_base[:c_purpose].consequential === nothing
    @test l_base[:c_weight].consequential === nothing
    # Annotated ledger reflects id and dimension flags and preserves override
    @test ann_dict[:c_purpose].consequential === true
    @test ann_dict[:c_weight].consequential === false
    @test ann_dict[:ov_rep].consequential === true
    @test ann_dict[:ov_rep].data_resolvable === true
    @test ann_dict[:c_estimator].consequential === false

    # Precedence: id overrides dimension, which overrides layer
    ann_prec = annotate_consequential_commitments(
        l_base,
        Dict(
            :representational => true,
            :element_weighting => false,
            :c_weight => true
        )
    )
    @test ann_prec[:c_weight].consequential === true
    @test ann_prec[:ov_rep].consequential === true

    ann_nt = annotate_consequential_commitments(
        l_base, (; c_purpose = false, element_weighting = true)
    )
    @test ann_nt[:c_purpose].consequential === false
    @test ann_nt[:c_weight].consequential === true
    @test ann_nt[:ov_rep].consequential === nothing

    # Empty NamedTuple leaves all unchanged
    @test annotate_consequential_commitments(l_base, (;)) == l_base

    # annotate_consequential_commitments: Case (b) duck-typed conception audit objects
    audit_contested = _MockConceptionAudit(Symbol[], :essentially_contested, 0.35)
    ann_cont = annotate_consequential_commitments(l_base, audit_contested)
    @test ann_cont[:c_purpose].consequential === true
    @test ann_cont[:c_weight].consequential === true
    @test ann_cont[:ov_rep].consequential === true
    # Technical commitment remains untouched unless explicitly flagged
    @test ann_cont[:c_estimator].consequential === false
    @test isempty(data_resolvable_split(ann_cont).unknown_consequential)

    audit_unanimous = _MockConceptionAudit([:restore_habitat], :robust, 0.0)
    ann_unan = annotate_consequential_commitments(l_base, audit_unanimous)
    @test ann_unan[:c_purpose].consequential === false
    @test ann_unan[:c_weight].consequential === false
    @test ann_unan[:ov_rep].consequential === false
    @test ann_unan[:c_estimator].consequential === false

    # Per-layer / per-dimension overrides via audit.dimension_flags and keyword
    audit_with_flags = _MockConceptionAuditWithFlags(
        [:restore_habitat],
        Dict(:substantive => true, :element_weighting => true)
    )
    ann_df1 = annotate_consequential_commitments(l_base, audit_with_flags)
    @test ann_df1[:c_purpose].consequential === true
    @test ann_df1[:c_weight].consequential === true
    @test ann_df1[:ov_rep].consequential === false

    # Keyword dimension_flags overrides audit.dimension_flags
    ann_df2 = annotate_consequential_commitments(
        l_base, audit_with_flags;
        dimension_flags = Dict(:element_weighting => false, :technical => true)
    )
    @test ann_df2[:c_purpose].consequential === true
    @test ann_df2[:c_weight].consequential === false
    @test ann_df2[:c_estimator].consequential === true

    # Duck-typed NamedTuple audits: contestation_regime only, scalar frame_voi, dict frame_voi
    ann_reg = annotate_consequential_commitments(
        l_base, (; contestation_regime = :contested)
    )
    @test ann_reg[:c_purpose].consequential === true
    @test ann_reg[:c_estimator].consequential === false

    ann_reg_rob = annotate_consequential_commitments(
        l_base, (; contestation_regime = :unanimous)
    )
    @test ann_reg_rob[:c_purpose].consequential === false

    ann_fvoi_pos = annotate_consequential_commitments(
        l_base, (; frame_voi = _MockVOIValue(0.12))
    )
    @test ann_fvoi_pos[:c_purpose].consequential === true

    ann_fvoi_zero = annotate_consequential_commitments(
        l_base, (; frame_voi = 1.0e-12); tol = 1.0e-9
    )
    @test ann_fvoi_zero[:c_purpose].consequential === false

    ann_fvoi_dict = annotate_consequential_commitments(
        l_base,
        (; frame_voi = Dict(:assessment_purpose => 0.4, :element_weighting => 0.0))
    )
    @test ann_fvoi_dict[:c_purpose].consequential === true
    @test ann_fvoi_dict[:c_weight].consequential === false
    @test ann_fvoi_dict[:ov_rep].consequential === true
    @test ann_fvoi_dict[:c_estimator].consequential === false

    # Error handling in annotate_consequential_commitments
    @test_throws ArgumentError annotate_consequential_commitments(
        l_base, Dict(:c_purpose => "yes")
    )
    @test_throws ArgumentError annotate_consequential_commitments(
        l_base, (; c_purpose = 1)
    )
    @test_throws ArgumentError annotate_consequential_commitments(l_base, 42)
    @test_throws ArgumentError annotate_consequential_commitments(
        l_base, audit_contested; tol = -1.0
    )
end
