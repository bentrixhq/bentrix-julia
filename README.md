# Bentrix SDK for Julia

The Julia client of [Bentrix](https://bentrix.net) — charts, a replay laboratory and trading through your own MetaTrader — for a program or an agent.

It finds the Bentrix running on this computer through the agents folder Bentrix writes at every start, pairs with it under the name you give — the name you see in ☰ › Settings › **Agents**, where the pairing's permissions are set — and calls every tool of Bentrix's capability catalogue over MCP. Nothing is typed: no address, no key.

The client is generated from the catalogue of the Bentrix release it came with, and checks when it connects that the running Bentrix serves the same major version.

## What you need

Julia 1.9 or later, and Bentrix open on the same computer.

## Install

Everything is the one package `Bentrix`: the client of a running Bentrix is its module `Bentrix.MCP`, and the engine in your own process is `Bentrix` itself. From a clone of this repository:

```julia
using Pkg
Pkg.develop(path = "bentrix-julia/Bentrix")
```

## Connect

```julia
using Bentrix.MCP

b = MCP.connect("my-agent")
bench = b.workspace.get_state()["laboratories"][1]["benches"][1]["uri"]
p = split(replace(bench, "bentrix://" => ""), '/')
book = b.trade.book(p[1], p[2], p[4])
```

A workbench as one object: its orders, its book, its clock.

```julia
bench = open_bench(b)
answer = buy(bench, 0.1; sl = 2300.0)
println(answer.ok ? answer.outcome : answer.reason)
step!(bench; interval = "H1")
```

Every tool is also a documented function of the module, taking the client first - `MCP.order_market(b, bench, "XAUUSD", "buy", 0.1; sl = 2300.0)` - so `?MCP.order_market` shows its help; `b.trade.order_market(...)` is the same call.

`connect(name; key = "bxk_...")` - or `BENTRIX_AGENT_KEY` - presents a key made on this computer (Settings › Agents › Add an agent, or one made on your account page): the key is the bearer, nothing is paired and `local.secret` is not read. Keep a key in your own secret store, never in a repository; it is the whole of the agent's access, and Settings › Agents lists it, narrows it and revokes it.

A key made on **another** computer (`bxr_...`, from that computer's Settings › Agents › Add an agent) goes through the engine library, `libbentrix`, which Bentrix's installer puts in its folder (`BENTRIX_FFI` names the file and `BENTRIX_FFI_DIR` its folder, if it is elsewhere): the library opens a sealed link to that computer and this client talks to it through a door on this one, so no application needs to run here. The same `key` argument and `BENTRIX_AGENT_KEY` carry it; the link ends with the process.

## The engine in your own process

The package's own module `Bentrix` and its Gym run Bentrix's engine inside your program, with no window. The engine is Bentrix's own library, `libbentrix`, which Bentrix's installer puts in its folder (`%LOCALAPPDATA%\Programs\BENTRIX\libbentrix.dll` on Windows) and the binding finds there; `BENTRIX_FFI` (the file) or `BENTRIX_FFI_DIR` (its folder) names another. It runs for a computer signed in to Bentrix with Plus or Pro; with Free, connect to the running application as above.

## Changes

**0.3.906** - the Julia client was made Julia's own and a workbench answers records. The old spellings of a name stay for one release and warn once; what does not is listed first.

Breaks:

- A workbench's reads answer records where they answered what the engine sent (dictionaries and vectors of them): `positions(b)` is a `Vector{BenchPosition}`, `orders(b)` `BenchOrder`, `deals(b)` `BenchDeal`, `events(b)` `BenchEvent`, `bars(b)` `BenchCandle` (the rows are read into candles), `account(b)` a `BenchAccount`, `quote_now(b)` a `BenchQuote` or `nothing` (before the first tick) and `step!(b)` a `BenchCandle` or `nothing` (where the clock moves no further). Every record name carries the `Bench` prefix: `using Bentrix.MCP` puts names in your namespace, where `Order` and `Event` are Base's own. A record is an immutable struct of the engine's own keys (`position.price_open`); a field the engine may leave out is `nothing`, a number it did not answer is `NaN`; an enumerated word is an `@enum` with an `Unknown` member and `wire(word)` back to the engine's text. `to_rows(records)` is a vector of named tuples, which `DataFrame` reads as it is. A position or an order stands in for its ticket. Only the read of a field by the engine's key keeps working (below): a call that is a dictionary's (`haskey`, `keys`, `get`) does not.
- `reverse` is no longer exported from `Bentrix.MCP`: after `using Bentrix.MCP`, Julia's own `reverse([1, 2, 3])` failed with `UndefVarError`. The workbench's `reverse(bench, ticket)` (close a position and open the other way) is a method of `Base.reverse` now and is called the same way.
- The application's catalogue is on a new major line (5; it was 4), and a client refuses an application on another major line (`verify_catalogue`): install the package that matches the application. In the new line a few arguments of `marketwatch_set_view`, `settings_set` and `settings_get` that served a market view Bentrix no longer offers were removed; the methods this SDK generates follow, and the application refuses a removed argument.

Still works for one release, and warns once:

- The clock's verbs end in `!`, as Julia writes a function that moves its argument: `step!(bench)`, `advance!(bench, t)`, `rewind!(bench, t)`. `step`, `advance` and `rewind` are deprecated forwarders (`step` is still a method of `Base.step`, the range function).
- A record read by the engine's key, `position["sl"]`, answers and warns once; read the field, `position.sl`.

New:

- Every tool is a documented function of `Bentrix.MCP` under its wire name (`MCP.order_market(b, ...)`); the `b.<domain>.<tool>(...)` tuples are built from them and work as before. A tool whose name the client already uses ends in `_tool` (`MCP.wait_for_tool`; `wait_for` is the client's long poll).
- `connect(...; key)` and `key_of`: a key is the bearer and nothing is paired. A key for another computer (`bxr_...`) is carried by the engine library's link. `connect` follows the account's agents folder when a signed-in Bentrix points at it (`current_agents_dir`).
- `Pkg.test()` runs the package's tests.

## Documentation

Every method, its arguments, the permission it needs and what it answers: **https://bentrix.net/en/docs/sdk/julia/**

## Licence

MIT — see [LICENSE](https://github.com/bentrixhq/bentrix-julia/blob/main/LICENSE). It covers this source code only: Bentrix's engine library (`libbentrix`) and the Bentrix application are Bentrix's own, under their own terms.
