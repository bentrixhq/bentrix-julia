# The workbench's records and enumerated words (the Bench table's, generated into src/mcp/records.jl): a record reads the engine's own keys,
# an absent number is NaN and an absent optional is `nothing`, a word this version does not know is Unknown and never an error, a candle
# is read from a row of bars_get, a position stands in for its ticket, and a Bench's members answer records - through a door that is a function.
#
#   julia sdk/julia/Bentrix/test/mcp_records_test.jl
#
# Mutations, each seen red: an absent number read as 0.0 (the NaN checks); "sell" read as BenchSideBuy (the words); a candle row's volume
# read from the close's index (the candle).
include(joinpath(@__DIR__, "..", "src", "mcp", "MCP.jl"))
using .MCP

failed = 0
check(c, what) = c || (println("FAIL: ", what); global failed += 1)

# A position as the engine answers it: no tag, no group, a key this version does not know.
p = BenchPosition(Dict{String,Any}(
    "ticket" => 7.0, "symbol" => "XAUUSD", "side" => "sell", "volume" => 0.1, "price_open" => 2300.5, "price_current" => 2299.0,
    "sl" => 2310.0, "tp" => 0.0, "profit" => 15.0, "commission" => -0.7, "swap" => 0.0, "opened_ms" => 1.7e12, "identifier" => 7.0, "magic" => 0.0,
    "from_a_later_bentrix" => "ignored"))
check(p.ticket === Int64(7) && p.symbol == "XAUUSD" && p.side == BenchSideSell, "a position's fields: $p")
check(p.volume == 0.1 && p.lots == 0.1 && p.price_open == 2300.5 && p.entry == 2300.5, "the short names: lots, entry")
check(p.tag === nothing && p.group === nothing && p.trail === nothing, "an absent optional is nothing")
check(p.opened_ms === Int64(1700000000000), "a time is a whole number")
check(:lots in propertynames(p) && :volume in propertynames(p), "the short names are properties")

# A number the engine did not answer is NaN, never 0.
bare = BenchPosition(Dict{String,Any}("ticket" => 1.0))
check(isnan(bare.volume) && isnan(bare.price_open) && bare.symbol == "" && bare.ticket === Int64(1), "an absent number is NaN: $bare")
check(isnan(BenchPosition(Dict{String,Any}("volume" => true)).volume), "a Bool is not a number")

# The words.
check(BenchSide("buy") == BenchSideBuy && BenchSide("sell") == BenchSideSell && BenchSide("hold") == BenchSideUnknown, "a side's words")
check(wire(BenchSideBuy) == "buy" && wire(BenchSideSell) == "sell" && wire(BenchSideUnknown) == "", "a side back to the engine's text")
check(BenchDealEntry("in_out") == BenchDealEntryInOut && wire(BenchDealEntryOutBy) == "out_by", "a deal's entry")
check(BenchOutcome("awaiting_person") == BenchOutcomeAwaitingPerson && BenchOutcome("a_new_word") == BenchOutcomeUnknown, "an outcome, and a word from a later version")
check(BenchPosition(Dict{String,Any}("side" => "a_new_word")).side == BenchSideUnknown, "an unknown word never fails a read")

# A candle from a row of bars_get.
c = BenchCandle([1.7e12, 2300.0, 2305.0, 2298.0, 2303.0, 120.0])
check(c.time === Int64(1700000000000) && c.time_ms == c.time && c.open == 2300.0 && c.high == 2305.0 && c.low == 2298.0 && c.close == 2303.0 && c.volume == 120.0, "a candle from a row: $c")
check(isnan(BenchCandle(Any[1.0, 2.0]).close), "a short row leaves NaN")

# A quote before the first tick has no moment.
q = BenchQuote(Dict{String,Any}("symbol" => "XAUUSD", "bid" => 2300.0, "ask" => 2300.4, "digits" => 2.0))
check(q.at_ms === nothing && q.time === nothing && q.digits === Int64(2), "the quote before the first tick: $q")

# A position stands in for its ticket.
check(MCP._ticket(p) == 7 && MCP._ticket(7.0) == 7 && MCP._ticket(Dict("ticket" => 9.0)) == 9, "a position stands in for its ticket")

# A list of records as the rows of a table: words as the engine's text.
d = BenchDeal(Dict{String,Any}("ticket" => 3.0, "side" => "buy", "entry" => "in", "volume" => 0.1, "reason" => "tp"))
rows = to_rows([d, d])
check(rows isa Vector{<:NamedTuple} && length(rows) == 2 && rows[1].side == "buy" && rows[1].entry == "in" && rows[1].reason == "tp" && rows[1].tag === nothing, "to_rows: $(rows[1])")
check(isempty(to_rows(BenchDeal[])), "no records, no rows")

# A Bench's members answer records, over a door that is a function.
uri = "bentrix://lab/wb/1"
state = Dict{String,Any}("laboratories" => Any[Dict{String,Any}("benches" => Any[Dict{String,Any}("uri" => uri, "name" => "walk")])], "selected" => uri)
resources = Dict{String,Any}(
    uri => Dict{String,Any}("engine" => "ok", "markets" => Any[Dict{String,Any}("symbol" => "XAUUSD")]),
    uri * "/book" => Dict{String,Any}(
        "positions" => Any[Dict{String,Any}("ticket" => 7.0, "side" => "buy", "volume" => 0.1)],
        "orders" => Any[Dict{String,Any}("ticket" => 8.0, "kind" => "buy_limit", "volume" => 0.2)]),
    uri * "/account" => Dict{String,Any}("balance" => 10000.0, "equity" => 10010.0, "free_margin" => 9000.0, "margin_level_pct" => nothing),
    uri * "/quotes" => Dict{String,Any}("items" => Any[Dict{String,Any}("symbol" => "XAUUSD", "bid" => 1.0, "ask" => 2.0, "digits" => 2.0)]),
    uri * "/deals" => Dict{String,Any}("items" => Any[Dict{String,Any}("ticket" => 3.0, "side" => "buy", "entry" => "in")]),
    uri * "/events" => Dict{String,Any}("items" => Any[Dict{String,Any}("seq" => 1.0, "type" => "order", "time_ms" => 5.0)]),
)
door(name, args) = name == "get_state" ? state :
                   name == "resource_read" ? resources[args["uri"]] :
                   name == "bars_get" ? Dict{String,Any}("bars" => Any[Any[1.0, 2.0, 3.0, 1.0, 2.5, 9.0], Any[2.0, 2.5, 3.0, 2.0, 2.8, 4.0]], "last_forming" => true) :
                   error("the door was asked for $name")
b = open_bench(door)
ps = positions(b)
check(ps isa Vector{BenchPosition} && ps[1].side == BenchSideBuy && ps[1].ticket === Int64(7), "positions are records: $ps")
check(orders(b)[1].kind == BenchOrderKindBuyLimit, "orders are records")
acct = account(b)
check(acct isa BenchAccount && acct.equity == 10010.0 && acct.free == 9000.0 && acct.level === nothing, "the account is a record: $acct")
check(quote_now(b).ask == 2.0, "the quote is a record")
check(deals(b)[1].entry == BenchDealEntryIn && events(b)[1].type == "order", "the streams are records")
closed = bars(b; interval = "M1", limit = 2)
check(closed isa Vector{BenchCandle} && length(closed) == 1 && closed[1].close == 2.5 && closed[1].volume == 9.0, "the closed candles are records (the forming one is not among them): $closed")

println(failed == 0 ? "ok" : "$failed failed")
exit(failed == 0 ? 0 : 1)
