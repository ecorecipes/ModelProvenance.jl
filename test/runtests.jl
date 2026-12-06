using Dates
using ModelProvenance
using Tables
using Test

@testset verbose = true "ModelProvenance" begin
    # Must run BEFORE loading weak-dependency companion packages so
    # MissingProvenanceExtensionError stubs are genuinely exercised.
    include("test_extension_stubs.jl")

    using DecisionAnalysis: DecisionAnalysis
    using ExpertElicitation: ExpertElicitation
    using ResilienceCore: ResilienceCore

    include("test_types_and_ledger.jl")
    include("test_verify.jl")
    include("test_bibtex.jl")
    include("test_commitments.jl")
    include("test_extensions.jl")
    include("test_docstrings.jl")
    include("test_aqua.jl")
    include("test_jet.jl")
end
