using JET: JET

@testset "JET static analysis" begin
    JET.test_package(
        ModelProvenance; target_modules = (ModelProvenance,), toplevel_logger = nothing
    )
end
