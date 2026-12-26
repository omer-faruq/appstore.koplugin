-- appstore_net_test.lua
-- Run with a plain LuaJIT, from the plugin folder or from a KOReader tree:
--   luajit tests/appstore_net_test.lua
--   ./luajit plugins/appstore.koplugin/tests/appstore_net_test.lua
--
-- Only the pure part of appstore_net is tested here: telling a connection that never
-- got going (worth one more try) from an answer the server gave (not worth it).
-- Its KOReader dependencies are stubbed; no request is made.
package.path = "plugins/appstore.koplugin/?.lua;./?.lua;" .. package.path
package.loaded["socket.http"] = {}
package.loaded["socketutil"] = {}
package.loaded["logger"] = { warn = function() end }

local Net = require("appstore_net")

local failures = 0
local function check(label, got, expected)
    if got == expected then
        print("PASS", label)
    else
        failures = failures + 1
        print("FAIL", label, "expected=", tostring(expected), "got=", tostring(got))
    end
end

-- Connection problems: the request never finished, so trying again can help.
check("timeout code", Net.isConnectFailure("timeout"), true)
check("ssl handshake code", Net.isConnectFailure("wantread"), true)
check("sink timeout code", Net.isConnectFailure("sink timeout"), true)
check("connect in progress", Net.isConnectFailure("Operation already in progress"), true)
check("thrown with a prefix", Net.isConnectFailure("socket.lua:40: Operation already in progress"), true)
check("timed out", Net.isConnectFailure("Connection timed out"), true)
check("reset", Net.isConnectFailure("Connection reset by peer"), true)
check("refused", Net.isConnectFailure("connection refused"), true)
check("closed", Net.isConnectFailure("closed"), true)
check("no route", Net.isConnectFailure("Network is unreachable"), true)
check("dns", Net.isConnectFailure("host not found"), true)
check("network error fallback", Net.isConnectFailure("network error"), true)
check("dns, getaddrinfo", Net.isConnectFailure("temporary failure in name resolution"), true)
check("dns, not known", Net.isConnectFailure("host or service not provided, or not known"), true)
check("no route to host", Net.isConnectFailure("No route to host"), true)
check("ssl wantwrite", Net.isConnectFailure("wantwrite"), true)
check("now in progress", Net.isConnectFailure("Operation now in progress"), true)
check("connection abort", Net.isConnectFailure("Software caused connection abort"), true)
check("thrown short code", Net.isConnectFailure("socket.lua:99: closed"), true)

-- Answers from the server: the same request would get the same answer.
check("http 404", Net.isConnectFailure("HTTP/1.1 404 Not Found"), false)
check("http 403", Net.isConnectFailure("HTTP/1.1 403 Forbidden"), false)
check("http 504 says time-out", Net.isConnectFailure("HTTP/1.1 504 Gateway Time-out"), false)
check("bare status code", Net.isConnectFailure("404"), false)
check("file error", Net.isConnectFailure("failed to open file for writing"), false)
check("disk full, path has timeout", Net.isConnectFailure("/x/downloads/sleep-timeout-1765.zip: No space left on device"), false)
check("closed file", Net.isConnectFailure("attempt to use a closed file"), false)
check("nil", Net.isConnectFailure(nil), false)
check("number", Net.isConnectFailure(500), false)

print(string.format("\n%d failure(s)", failures))
os.exit(failures == 0 and 0 or 1)
