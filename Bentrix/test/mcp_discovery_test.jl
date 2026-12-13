# A signed-in Bentrix is found with no argument (F-1, 2026-12-03): the pointer at the well-known folder names the account's folder;
# current_agents_dir follows it only while its process lives and the folder holds an endpoint file.
#
#   julia sdk/julia/Bentrix/test/mcp_discovery_test.jl
#
# Mutation: current_agents_dir returning its argument -> the second check red.
include(joinpath(@__DIR__, "..", "src", "mcp", "MCP.jl"))
using .MCP

failed = 0
check(c, what) = c || (println("FAIL: ", what); global failed += 1)

d = mktempdir()
well_known = joinpath(d, "BENTRIX", "agents")
account = joinpath(d, "BENTRIX", "workspace", "accounts", "c2474b6b928b71f5", "agents")
mkpath(well_known); mkpath(account)
pointer = joinpath(well_known, "agents-folder.json")
write_pointer(folder, pid) = write(pointer, "{\"folder\": $(repr(folder)), \"pid\": $pid}")
write_pointer(account, getpid())
check(MCP.current_agents_dir(well_known) == well_known, "the folder holds no endpoint file")
write(joinpath(account, "endpoint.json"), "{}")
check(MCP.current_agents_dir(well_known) == account, "the pointer was not followed")
write(pointer, "not json")
check(MCP.current_agents_dir(well_known) == well_known, "a pointer that does not read")
rm(pointer)
check(MCP.current_agents_dir(well_known) == well_known, "no pointer")
println(failed == 0 ? "ok" : "$failed failed")
exit(failed == 0 ? 0 : 1)
