# A key is the bearer and pairs with nothing: with an endpoint file and NO local.secret, `connect` presents the key (given, or BENTRIX_AGENT_KEY) as the token. There is no
# server at the endpoint, so a connect that tried to pair would fail.
#
#   julia --project=sdk/julia/Bentrix sdk/julia/keytest.jl
#
# Mutation: connect pairing though it holds a key -> the first check red (local.secret is missing).
using Bentrix
using Bentrix.MCP

check(held, what) = held || (println(stderr, "FAILED: ", what); exit(1))

d = mktempdir()
write(joinpath(d, "endpoint.json"), "{\"url\":\"http://127.0.0.1:1/mcp\",\"pid\":$(getpid())}")
key = "bxk_7_" * "A"^43
delete!(ENV, "BENTRIX_AGENT_KEY")
c = MCP.connect("k"; agents_folder = d, key = key)
check(c.token == key && c.url == "http://127.0.0.1:1/mcp", "an explicit key was not the token")
ENV["BENTRIX_AGENT_KEY"] = "bxk_env"
check(MCP.connect("k"; agents_folder = d).token == "bxk_env", "the environment's key was not the token")
check(MCP.connect("k"; agents_folder = d, key = key).token == key, "an explicit key did not win over the environment")
ENV["BENTRIX_AGENT_KEY"] = "   "
threw = try
    MCP.connect("k"; agents_folder = d)
    false
catch
    true
end
check(threw, "a blank key paired (it should have asked for the missing local.secret)")
# A key for another computer goes to the engine library's link and never becomes a bearer: with the library's door stood in for, `connect` makes the client to the door.
opened = String[]
Bentrix.MCP.LINK_OPEN[] = k -> (push!(opened, k); ("http://127.0.0.1:9/mcp", "door-token"))
rk = "bxr_" * "A"^135
ENV["BENTRIX_AGENT_KEY"] = ""
c = MCP.connect("k"; agents_folder = joinpath(d, "nowhere"), key = "  " * rk)
check(c.token == "door-token" && c.url == "http://127.0.0.1:9/mcp", "a key for another computer was not carried by the link")
ENV["BENTRIX_AGENT_KEY"] = rk
check(MCP.connect("k"; agents_folder = joinpath(d, "nowhere")).token == "door-token", "the environment's key for another computer was not carried by the link")
check(opened == [rk, rk], "the key did not reach the link whole")
check(MCP.is_remote_key(rk) && !MCP.is_remote_key("bxk_7_" * "A"^43), "is_remote_key does not tell the forms apart")
println("ok")
