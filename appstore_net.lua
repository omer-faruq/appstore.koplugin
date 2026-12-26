--[[--
HTTP requests with a deadline on them.

`socketutil`'s timeouts are global: set, request, reset. Should the request throw in between,
the reset never runs and the rest of KOReader keeps waiting as long as we asked to. Here the
request goes through pcall, so the reset happens whatever the outcome.

The sink is built here rather than by the caller because socketutil's sinks read the deadline
when they are created, which has to be after `set_timeout`.

    local body_parts = {}
    local code, _, status = Net.requestToTable(request, body_parts)
    local code, headers, status = Net.requestToFile(request, file, socketutil.FILE_BLOCK_TIMEOUT,
        socketutil.FILE_TOTAL_TIMEOUT)

`code` is nil only when the request threw, and the error message takes the place of the status
line. A timeout arrives as a string where `code` would be. Callers pass either on, so the
reason reaches their log instead of turning into a bare nil.
]]

local http = require("socket.http")
local socketutil = require("socketutil")
local logger = require("logger")

local Net = {}

local function perform(request, make_sink, block_timeout, total_timeout)
    socketutil:set_timeout(block_timeout or socketutil.LARGE_BLOCK_TIMEOUT,
        total_timeout or socketutil.LARGE_TOTAL_TIMEOUT)
    request.sink = make_sink()
    local ok, result, code, headers, status = pcall(http.request, request)
    socketutil:reset_timeout()
    if not ok then
        logger.warn("appstore: request failed:", request.url, result)
        -- The reason goes where a status line would: callers already read it.
        return nil, nil, result
    end
    return code, headers, status
end

--- Collect the response body into `response_parts`, to be concatenated by the caller.
function Net.requestToTable(request, response_parts, block_timeout, total_timeout)
    return perform(request, function()
        return socketutil.table_sink(response_parts)
    end, block_timeout, total_timeout)
end

--- Write the response body to an open file.
function Net.requestToFile(request, file, block_timeout, total_timeout)
    return perform(request, function()
        return socketutil.file_sink(file)
    end, block_timeout, total_timeout)
end

-- Short codes: LuaSocket's and LuaSec's timeout and close codes, socketutil's sink timeout,
-- and the "network error" that downloadToFile falls back to when no headers came back.
-- They count only as the whole reason, or as what follows the last ": " (a thrown error has
-- its source location in front): as substrings they also turn up in file paths and in
-- unrelated errors such as "attempt to use a closed file".
local CONNECT_CODES = {
    ["timeout"] = true,
    ["sink timeout"] = true,
    ["wantread"] = true,
    ["wantwrite"] = true,
    ["closed"] = true,
    ["network error"] = true,
}

-- The OS's and the resolver's wording, found anywhere in the lower-cased reason.
local CONNECT_PHRASES = {
    "timed out",
    "in progress",
    "connection reset",
    "connection refused",
    "connection abort",
    "network is unreachable",
    "no route to host",
    "host not found",
    "name resolution",
    "not known",
}

--- True when `reason` says the connection failed or stalled, so the same request may well
--- work a moment later; false when the server answered (a status line or bare code) or the
--- problem is local.
function Net.isConnectFailure(reason)
    if type(reason) ~= "string" or reason:match("^HTTP/") then
        return false
    end
    local lower = reason:lower()
    local last = lower:match(".*:%s*(.-)%s*$") or lower
    if CONNECT_CODES[lower] or CONNECT_CODES[last] then
        return true
    end
    for _i, phrase in ipairs(CONNECT_PHRASES) do
        if lower:find(phrase, 1, true) then
            return true
        end
    end
    return false
end

return Net
