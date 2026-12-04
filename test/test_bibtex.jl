@testset "BibTeX parser, DOI validator, CitationAuditReport & Markdown renderer" begin
    # DOI syntax validation
    @test validate_doi_syntax("10.1093/evolut/qpaf202")
    @test validate_doi_syntax("10.1111/2041-210X.12857")
    @test validate_doi_syntax("10.1890/1051-0761(2002)012%5B0618:ATATOU%5D2.0.CO;2")
    @test validate_doi_syntax("10.1890/0012-9658(2002)083[2248:ESORWD]2.0.CO;2")
    @test validate_doi_syntax("10.1016/B978-0-12-373552-2.X5000-0")
    @test validate_doi_syntax("10.1061/40794(179)41")
    @test validate_doi_syntax("10.1023/A:1008894516817")

    @test !validate_doi_syntax("")
    @test !validate_doi_syntax("   ")
    @test !validate_doi_syntax("https://doi.org/10.1093/evolut/qpaf202")
    @test !validate_doi_syntax("http://dx.doi.org/10.1093/evolut/qpaf202")
    @test !validate_doi_syntax("doi:10.1093/evolut/qpaf202")
    @test !validate_doi_syntax("10.1890/1051-0761(2002)012\\%5B0618:ATATOU\\%5D2.0.CO;2")
    @test !validate_doi_syntax("10.1002/foo\\_bar")
    @test !validate_doi_syntax("10.1000/bad%ZZsuffix")
    @test !validate_doi_syntax("10.1000/50%off")
    @test !validate_doi_syntax("10.123/short-prefix")
    @test !validate_doi_syntax("11.1234/wrong-directory")
    @test !validate_doi_syntax("10.1000/")
    @test !validate_doi_syntax("10.1000/trailing-dot.")
    @test !validate_doi_syntax("10.1000/has space")
    @test !validate_doi_syntax("10.1000/en\u2013dash")
    @test !validate_doi_syntax("10.1000/bad{brace}")

    # BibTeX parsing (nested braces, quoted values, @string/@comment/@preamble, concatenation)
    sample_bib = """
    % Leading comment with @article{NotAnEntry, year = {2000}}
    @preamble{"\\newcommand{\\noop}[1]{}"}
    @string{JMEE = "Methods in Ecology and Evolution"}
    @comment{Ignored commentary block}

    @article{Regan2002,
      author  = {Regan, Helen M. and Colyvan, Mark and Burgman, Mark A.},
      title   = {A taxonomy and treatment of uncertainty for ecology and conservation biology},
      journal = {Ecological Applications},
      volume  = {12},
      pages   = {618--628},
      year    = 2002,
      doi     = {10.1890/1051-0761(2002)012%5B0618:ATATOU%5D2.0.CO;2}
    }

    @article{Hemming2018MEE,
      author  = "Hemming, Victoria and Burgman, Mark A. and Hanea, Anca M.",
      title   = {A practical guide to structured expert elicitation using the {IDEA} protocol},
      journal = JMEE # " (Special Feature)",
      year    = {2018},
      doi     = {10.1111/2041-210X.12857}
    }

    @book{Cooke1991,
      author    = {Cooke, Roger M.},
      title     = {Experts in Uncertainty: Opinion and Subjective Probability in Science},
      publisher = {Oxford University Press},
      year      = {1991}
    }
    """

    entries = parse_bibtex_entries(sample_bib)
    @test length(entries) == 3
    @test entries[1].entry_type === :article
    @test entries[1].key == "Regan2002"
    @test entries[1].doi == "10.1890/1051-0761(2002)012%5B0618:ATATOU%5D2.0.CO;2"
    @test entries[1].fields["year"] == "2002"
    @test entries[2].fields["journal"] == "JMEE (Special Feature)"
    @test entries[3].entry_type === :book
    @test entries[3].doi === nothing
    @test entries[1] == BibEntry(
        entries[1].entry_type, entries[1].key, entries[1].fields, entries[1].doi,
        entries[1].line
    )
    @test hash(entries[1]) == hash(
        BibEntry(
            entries[1].entry_type, entries[1].key, entries[1].fields, entries[1].doi,
            entries[1].line
        )
    )
    @test occursin("Regan2002", sprint(show, entries[1]))

    ks = parse_bibtex_keys(sample_bib)
    @test ks == ["Regan2002", "Hemming2018MEE", "Cooke1991"]

    # Fail closed on nonexistent .bib file path
    @test_throws ArgumentError parse_bibtex_entries("/nonexistent/path/references.bib")
    @test_throws ArgumentError parse_bibtex_entries("does_not_exist.bib")
    @test_throws ArgumentError parse_bibtex_entries("@article{Broken, title = {unterminated"; is_path = false)

    # Clean passing audit via temporary file
    p1 = LiteratureParameter(
        :p_cal, "Calibration parameter", 0.5, 0.2, 0.8, "dimensionless",
        :expert_elicitation, ["Hemming2018MEE", "Cooke1991"], "Panel", "Calibrated."
    )
    g1 = KnowledgeGap(
        :g_struct, :structural, "Unknown process.", "Alters choice.",
        "Ensemble.", "Field study.", :high
    )
    ledger_ok = EvidenceLedger(
        :bib_ok, "Clean Ledger", "Test", [p1], [g1], ["Regan2002"]
    )

    mktempdir() do dir
        bib_file = joinpath(dir, "refs.bib")
        write(bib_file, sample_bib)
        rep = audit_citations(ledger_ok, bib_file; strict = true)
        @test rep.passed
        @test rep.n_bib_entries == 3
        @test rep.n_cited_keys == 3
        @test isempty(rep.missing_keys)
        @test isempty(rep.duplicate_keys)
        @test isempty(rep.unused_keys)
        @test isempty(rep.malformed_dois)
        @test isempty(rep.issues)
        @test occursin("PASSED", sprint(show, rep))
        @test Tables.istable(typeof(rep))
        @test Tables.rowaccess(typeof(rep))
        @test Tables.columnaccess(typeof(rep))
        @test isempty(Tables.rowtable(rep))
        @test rep == audit_citations(ledger_ok, bib_file; strict = false)
        @test hash(rep) == hash(audit_citations(ledger_ok, bib_file; strict = false))
    end

    # Failing audit: missing key, duplicate key, malformed DOI (\\% & prefix), unused key
    bad_bib = """
    @article{DupKey2020,
      author = {A},
      year   = {2020},
      doi    = {10.1890/1051-0761(2002)012\\%5B0618}
    }
    @article{DupKey2020,
      author = {A},
      year   = {2020},
      doi    = {https://doi.org/10.1000/prefixed}
    }
    @article{Orphan2021,
      author = {B},
      year   = {2021},
      doi    = {10.1111/good.2021}
    }
    """
    @test parse_bibtex_keys(bad_bib; unique_only = false) ==
        ["DupKey2020", "DupKey2020", "Orphan2021"]
    @test parse_bibtex_keys(bad_bib; unique_only = true) == ["DupKey2020", "Orphan2021"]

    p_bad = LiteratureParameter(
        :x, "X", 1.0, 0.5, 1.5, "u", :empirical, ["DupKey2020", "Missing2025"], "Sys", "N"
    )
    ledger_bad = EvidenceLedger(:bib_bad, "Bad", "Test", [p_bad], [g1])

    rep_fail = audit_citations(ledger_bad, bad_bib; strict = false)
    @test !rep_fail.passed
    @test rep_fail.missing_keys == ["Missing2025"]
    @test rep_fail.duplicate_keys == ["DupKey2020"]
    @test rep_fail.unused_keys == ["Orphan2021"]
    @test length(rep_fail.malformed_dois) == 2
    @test length(rep_fail.issues) == 5
    @test occursin("FAILED", sprint(show, rep_fail))

    issue_rows = Tables.rowtable(rep_fail)
    @test length(issue_rows) == 5
    @test Set(r.category for r in issue_rows) ==
        Set([:missing_key, :duplicate_key, :malformed_doi, :unused_key])
    @test length(Tables.columntable(rep_fail).key) == 5

    err = @test_throws CitationAuditError audit_citations(ledger_bad, bad_bib; strict = true)
    @test err.value isa ModelProvenanceError
    @test err.value.n_issues == 5
    @test occursin("Missing2025", sprint(showerror, err.value))

    # Multi-ledger audit and extra_cited_keys / check_unused = false
    rep_multi = audit_citations(
        [ledger_ok], sample_bib; extra_cited_keys = ["Regan2002"], strict = true
    )
    @test rep_multi.passed
    rep_no_unused = audit_citations(
        EvidenceLedger(:partial, "P", "S", [p1], [g1]), sample_bib;
        check_unused = false, strict = true
    )
    @test rep_no_unused.passed
    @test rep_no_unused.unused_keys == ["Regan2002"]

    # Markdown rendering (with pipe escaping, transfer bias note, pandoc & plain citations)
    p_pipe = LiteratureParameter(
        :k_pipe, "Rate | conditional", 0.25, 0.1, 0.4, "yr^-1",
        :proxy_taxon, ["Cooke1991"], "Congener A | Lab", "Measured in lab.",
        transfer_bias_note = "Field rate may be 20% lower."
    )
    p_unm = LiteratureParameter(
        :u_gap, "Unmeasured", 0.5, 0.2, 0.8, "prob",
        :knowledge_gap, String[], "Focal", "No data."
    )
    g_u = KnowledgeGap(
        :g_u, :u_gap, "Unmeasured | uncertain", "Shifts choice", "EVPPI", "Trial", :high;
        estimated_study_cost = 1.5
    )
    ledger_md = EvidenceLedger(
        :md_demo, "Markdown Demo", "Coastal dune", [p_pipe, p_unm], [g_u],
        ["Cooke1991"], "Summary note."
    )
    md_full = render_provenance_markdown(ledger_md; include_timestamp = true)
    @test occursin("## Evidence Provenance: Markdown Demo (`md_demo`)", md_full)
    @test occursin("**Generated:**", md_full)
    @test occursin("Rate \\| conditional", md_full)
    @test occursin("transfer bias: Field rate may be 20% lower.", md_full)
    @test occursin("[@Cooke1991]", md_full)
    @test occursin("*(none — unmeasured gap)*", md_full)
    @test occursin("Unmeasured \\| uncertain", md_full)
    @test occursin("| 1.5 |", md_full)

    md_plain = evidence_table(ledger_md; pandoc_citations = false)
    @test occursin("| Cooke1991 |", md_plain)
    @test !occursin("[@Cooke1991]", md_plain)
end
