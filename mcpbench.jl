# The Julia Bench's walk against a running Bentrix (bentrix --serve over a practice tape): the common tasks - a
# refusal read as an answer, a step, a buy with a stop and a target, a modify, a part closed, close_all, the account
# and the deals - through bench.jl, the layer generated from the Bench table. What it saw is printed as JSON for
# sdk/python/tests/test_bench.py, which holds it to the engine's own walk over the same tape.
#
#   LOCALAPPDATA=<the serve's> julia --project=sdk/julia/Bentrix sdk/julia/mcpbench.jl              (a running Bentrix)
#   BENTRIX_PRACTICE=<a practice folder> julia --project=sdk/julia/Bentrix sdk/julia/mcpbench.jl    (the engine)
import Bentrix
using Bentrix.MCP

check(held, what) = held || (println(stderr, "FAILED: ", what); exit(1))

# One walk, either door: the engine in this process over a practice folder, or the running Bentrix.
practice = get(ENV, "BENTRIX_PRACTICE", "")
door = isempty(practice) ? MCP.connect("julia-bench") : Bentrix.Local(joinpath(practice, "ws"), joinpath(practice, "store"))
bench = open_bench(door)
check(markets(bench) == ["XAUUSD"], "the markets: $(markets(bench))")
refused = buy(bench, 0.001)
check(!refused.ok && refused.kind == "volume_out_of_range", "the refusal: $(refused.raw)")
check(refused.reason !== nothing && occursin("volume_min", refused.remedy) && endswith(refused.docs, "go/concept.volume/"), "the refusal's words: $(refused.raw)")
first = step!(bench; interval = "H1")
check(first isa BenchCandle && first.time > 0 && first.close > 0, "the first step: $first")
walk_group = group(bench, "walk")
check(walk_group == 1, "a group's number: $walk_group")
closed = bars(bench; interval = "H1", limit = 5)
check(closed isa Vector{BenchCandle} && length(closed) == 1 && closed[1].time == first.time, "the closed candles: $closed")
q = quote_now(bench)
check(q isa BenchQuote && q.ask > q.bid, "the quote: $q")
sl, tp = round(q.ask - 30.0), round(q.ask + 30.0)
check(buy(bench, 0.1; sl, tp).ok, "the buy")
step!(bench; interval = "H1")
ps = positions(bench)
check(length(ps) == 1, "the positions: $ps")
p = ps[1]
check(p.side == BenchSideBuy && p.volume == 0.1 && p.sl == sl && p.tp == tp, "the position: $p")
check(modify(bench, p; sl = sl + 5.0).ok, "the modify")
moved = positions(bench)[1]
check(moved.sl == sl + 5.0 && moved.tp == tp, "only what was named changes: $moved")
check(close(bench, moved; lots = 0.04).ok, "the part closed")
step!(bench; interval = "H1")
rest = positions(bench)[1]
check(rest.volume == 0.06, "the rest: $rest")
check(close_all(bench).ok, "close_all")
step!(bench; interval = "H1")
check(isempty(positions(bench)), "a position stayed")
# A resting order, read typed, then cancelled: the book is empty again.
check(pending(bench, "buy_limit", round(q.bid - 20), 0.1).ok, "the pending order")
resting = orders(bench)
check(length(resting) == 1 && resting[1].kind == BenchOrderKindBuyLimit && resting[1].volume == 0.1 && resting[1].price == round(q.bid - 20) && resting[1].ticket > 0, "the resting order: $resting")
check(cancel(bench, resting[1]).ok && isempty(orders(bench)), "the order cancelled")
nothing_open = close_all(bench)
check(nothing_open.ok && get(nothing_open.raw, "closed", nothing) == 0, "close_all with nothing open: $(nothing_open.raw)")
acct = account(bench)
check(acct.equity == acct.balance && acct.balance != 10000.0, "the account: $acct")
ds = deals(bench)
# Every record kind read typed: no field the walk's own state fills is missing (an absent number reads NaN, a whole one 0).
check(!isnan(acct.balance) && !isnan(acct.equity) && !isnan(acct.margin) && !isnan(acct.free_margin), "the account's numbers: $acct")
check(!isempty(ds) && all(d -> d.ticket > 0 && d.price > 0 && d.volume > 0 && d.time_ms > 0 && !isnan(d.profit) && !isnan(d.commission) && !isnan(d.swap) && d.symbol == "XAUUSD" && d.side != BenchSideUnknown && d.entry != BenchDealEntryUnknown, ds), "the deals' fields: $ds")
evlog = events(bench)
check(!isempty(evlog) && all(e -> e.seq >= 0 && e.time_ms > 0 && !isempty(e.type), evlog), "the events fields: $(evlog[1])")
check(p.ticket > 0 && p.price_open > 0 && p.price_current > 0 && p.opened_ms > 0 && !isnan(p.commission) && !isnan(p.swap) && !isnan(p.profit) && p.symbol == "XAUUSD", "the position's fields: $p")
check(q.bid > 0 && q.ask > 0 && q.digits > 0 && q.at_ms !== nothing && q.at_ms > 0 && first.open > 0 && first.high > 0 && first.low > 0, "the quote's and the candle's fields: $q $first")
entries = [d.entry for d in ds]
check(count(==(BenchDealEntryIn), entries) == 1 && count(==(BenchDealEntryOut), entries) == 2, "the deals: $entries")
kept = keep(bench, "kept")
check(isempty(positions(kept)), "the kept workbench reads")
# Past the days' end, advance stands at their last moment, by either door.
walk_end = advance!(bench, 4102444800000)
check(walk_end isa Integer && 0 < walk_end < 4102444800000, "the days' end: $walk_end")
if door isa MCP.Client
    # A workbench resource by its address: the same book as by its three parts.
    p = split(bench.uri[length("bentrix://")+1:end], '/')
    by_parts = MCP.JSON.write(door.trade.book(p[1], p[2], p[4]))
    check(MCP.JSON.write(door.trade.book(bench.uri)) == by_parts, "the book by its address")
    check(MCP.JSON.write(door.trade.book(bench)) == by_parts, "the book by the workbench")
end
seen = Dict{String,Any}(
    "refused" => Any[refused.outcome, refused.kind, refused.reason],
    "first" => Dict{String,Any}("time" => first.time, "open" => first.open, "high" => first.high, "low" => first.low, "close" => first.close, "volume" => first.volume),
    "group" => walk_group,
    "bars" => Any[closed[1].time],
    "deals" => Any[Any[wire(d.entry), wire(d.side), d.volume] for d in ds],
    "balance" => acct.balance,
    "end" => walk_end,
)
println(MCP.JSON.write(seen))
println("PASS")
