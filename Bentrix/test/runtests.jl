# `Pkg.test()` of the Bentrix package: the test scripts, each run in a Julia process of its own - they are programs that `include` the client's
# source and `exit` with their result, so one process each keeps their definitions apart - and the rule of a name Base already owns.
#
#   julia --project=sdk/julia/Bentrix -e 'using Pkg; Pkg.test()'
#
# Mutation: `reverse` taken out of jlbench.rs's BASE list and bench.jl regenerated - red, "exports a name Base owns: reverse".
using Test

const HERE = @__DIR__
const SCRIPTS = sort(filter(f -> occursin(r"^mcp_.*_test\.jl$", f), readdir(HERE)))

@testset "Bentrix" begin
    @testset "the package loads, and the client is part of it" begin
        @eval using Bentrix
        @test isdefined(Bentrix, :MCP)
        @test Bentrix.MCP.CATALOGUE_VERSION isa String
    end

    @testset "no exported name takes one of Base's" begin
        # `using Bentrix.MCP` must not break the user's own `reverse`, `close`, ...: a name Base owns is a method of Base's function, never a function of ours.
        MCP = Bentrix.MCP
        owned = String[]
        for n in names(MCP)
            n === :MCP && continue
            isdefined(Base, n) && getfield(MCP, n) !== getfield(Base, n) && push!(owned, string(n))
        end
        @test isempty(owned)
        isempty(owned) || println("exports a name Base owns: ", join(owned, ", "))
        # And the case that was found: Julia's own `reverse` still works with the client loaded.
        @test Base.reverse([1, 2, 3]) == [3, 2, 1]
    end

    @testset "the test scripts" begin
        @test length(SCRIPTS) >= 5
        for f in SCRIPTS
            @testset "$f" begin
                cmd = `$(Base.julia_cmd()) --startup-file=no $(joinpath(HERE, f))`
                @test success(pipeline(cmd; stdout = devnull, stderr = stderr))
            end
        end
    end
end
