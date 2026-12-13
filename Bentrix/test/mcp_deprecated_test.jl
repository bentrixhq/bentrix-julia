# The clock's verbs are Julia's own - `step!`, `advance!`, `rewind!` - and the old names stay for one MINOR as forwarders that warn once and answer what the new
# one answers (the review's guard X-5); every generated tool is a documented function of the client's module.
#
#   julia sdk/julia/Bentrix/test/mcp_deprecated_test.jl
#
# Mutations, each seen red: a record's `["key"]` left out of records.jl; `step` forwarding to `advance!` (the answers part); the warning removed from `advance` (no log); `step!` left out of the export list.
include(joinpath(@__DIR__, "..", "src", "mcp", "MCP.jl"))
using .MCP
using Test

const URI = "bentrix://lab/x/bench/y"

# A door that answers what a workbench's walk asks, and keeps what it was asked.
calls = Tuple{String,Any}[]
door = function (name, args)
    push!(calls, (name, deepcopy(args)))
    name == "resource_read" && return get(args, "uri", "") == URI ? Dict{String,Any}("cursor_ms" => 1.0, "markets" => Any["XAUUSD"]) : Dict{String,Any}("items" => Any[])
    name == "replay_step" && return Dict{String,Any}("cursor_ms" => args["unit"] == "tick" ? 1.0 : 2.0)
    name == "bars_window" && return Dict{String,Any}("markets" => Dict{String,Any}("XAUUSD" => Dict{String,Any}("M1" => Dict{String,Any}("rows" => Any[Any[1.7e12, 1.0, 2.0, 0.5, 1.5, 10.0]]))))
    name == "replay_seek" && return Dict{String,Any}("cursor_ms" => 5.0)
    Dict{String,Any}()
end
bench() = Bench(door, URI, nothing, false, nothing, true)

@testset "the clock's verbs and their deprecated forwarders" begin
    # step: the new name answers the candle; the old one answers the same, once warned, through the same calls.
    empty!(calls)
    fresh = step!(bench())
    fresh_calls = [c[1] for c in calls]
    @test fresh isa BenchCandle && fresh.close == 1.5
    empty!(calls)
    old = @test_logs (:warn, r"`step\(bench, \.\.\.\)` is deprecated; use `step!") step(bench())
    @test old isa BenchCandle && old.close == fresh.close && old.time == fresh.time
    @test [c[1] for c in calls] == fresh_calls

    # advance and rewind: the same, over replay_seek.
    empty!(calls)
    @test advance!(bench(), 5) == 5
    new_calls = copy(calls)
    empty!(calls)
    @test (@test_logs (:warn, r"`advance\(bench, \.\.\.\)` is deprecated; use `advance!") advance(bench(), 5)) == 5
    @test calls == new_calls
    empty!(calls)
    rewound = rewind!(bench(), 3; undo_deals = true)
    new_calls = copy(calls)
    empty!(calls)
    @test (@test_logs (:warn, r"`rewind\(bench, \.\.\.\)` is deprecated; use `rewind!") rewind(bench(), 3; undo_deals = true)) == rewound
    @test calls == new_calls && calls[1][2]["undo_deals"] == true

    # The new names are exported, and `Base.step` is still Base's function (the range's step is untouched).
    @test :step! in names(MCP) && :advance! in names(MCP) && :rewind! in names(MCP)
    @test step(1:2:9) == 2
end

@testset "a record read by the engine's key still answers, once warned" begin
    p = BenchPosition(Dict{String,Any}("ticket" => 7.0, "symbol" => "XAUUSD", "side" => "sell", "sl" => 2310.0))
    @test (@test_logs (:warn, r"`position\[key\]` is deprecated") p["sl"]) == p.sl == 2310.0
    @test p["side"] == "sell" && p["ticket"] == 7
    @test_throws KeyError p["no_such_field"]
end

@testset "every generated tool is a documented function of the client's module" begin
    for name in (:order_market, :get_state, :replay_seek, :account_read, :wait_for_tool)
        f = getfield(MCP, name)
        @test f isa Function
        doc = get(Base.Docs.meta(MCP), Base.Docs.Binding(MCP, name), nothing)
        @test doc !== nothing
        text = doc === nothing ? "" : join(string.(first(values(doc.docs)).text))
        @test occursin(string("    ", name, "(c"), text)
    end
    # The tuple a domain's name gives is built from them: `b.trade.order_market(...)` is `MCP.order_market(b, ...)`.
    @test MCP._domains(nothing).trade.order_market isa Function
end
