-- appstore_auto_refresh_test.lua
-- Run with a plain LuaJIT, from the plugin folder or from a KOReader tree:
--   luajit tests/appstore_auto_refresh_test.lua
--   ./luajit plugins/appstore.koplugin/tests/appstore_auto_refresh_test.lua
--
-- Checks when the browser decides a list is old enough to refresh on its own.
package.path = "plugins/appstore.koplugin/?.lua;./?.lua;" .. package.path

local AutoRefresh = require("appstore_auto_refresh")

local failures = 0
local function check(label, got, expected)
    if got == expected then
        print("PASS", label)
    else
        failures = failures + 1
        print("FAIL", label, "expected=", tostring(expected), "got=", tostring(got))
    end
end

local DAY = 86400
local NOW = 1800000000

-- Modes
check("unknown mode reads as off", AutoRefresh.normalizeMode("daily"), "off")
check("missing mode reads as off", AutoRefresh.normalizeMode(nil), "off")
check("weekly kept", AutoRefresh.normalizeMode("weekly"), "weekly")
check("monthly kept", AutoRefresh.normalizeMode("monthly"), "monthly")

-- Off never refreshes, not even a list that was never fetched.
check("off: never refreshed", AutoRefresh.isDue("off", nil, nil, NOW), false)
check("off: a year old", AutoRefresh.isDue("off", NOW - 365 * DAY, nil, NOW), false)
check("unknown mode: a year old", AutoRefresh.isDue("hourly", NOW - 365 * DAY, nil, NOW), false)

-- Weekly
check("weekly: never refreshed", AutoRefresh.isDue("weekly", nil, nil, NOW), true)
check("weekly: 6 days old", AutoRefresh.isDue("weekly", NOW - 6 * DAY, nil, NOW), false)
check("weekly: exactly 7 days old", AutoRefresh.isDue("weekly", NOW - 7 * DAY, nil, NOW), true)
check("weekly: 8 days old", AutoRefresh.isDue("weekly", NOW - 8 * DAY, nil, NOW), true)

-- Monthly
check("monthly: 8 days old", AutoRefresh.isDue("monthly", NOW - 8 * DAY, nil, NOW), false)
check("monthly: 29 days old", AutoRefresh.isDue("monthly", NOW - 29 * DAY, nil, NOW), false)
check("monthly: 30 days old", AutoRefresh.isDue("monthly", NOW - 30 * DAY, nil, NOW), true)

-- A recent attempt holds the next one off for a day, whatever became of it.
check("attempted an hour ago", AutoRefresh.isDue("weekly", NOW - 30 * DAY, NOW - 3600, NOW), false)
check("attempted just under a day ago",
    AutoRefresh.isDue("weekly", NOW - 30 * DAY, NOW - DAY + 1, NOW), false)
check("attempted a day ago", AutoRefresh.isDue("weekly", NOW - 30 * DAY, NOW - DAY, NOW), true)
check("attempted a day ago, never refreshed", AutoRefresh.isDue("weekly", nil, NOW - 2 * DAY, NOW), true)
check("old attempt does not make a fresh list due",
    AutoRefresh.isDue("weekly", NOW - DAY, NOW - 10 * DAY, NOW), false)

-- Clocks
check("attempt in the future does not hold refreshes off",
    AutoRefresh.isDue("weekly", NOW - 30 * DAY, NOW + 90 * DAY, NOW), true)
check("refresh stamped by GitHub a few hours ahead counts as fresh",
    AutoRefresh.isDue("weekly", NOW + 3 * 3600, nil, NOW), false)
check("device clock far behind: not refreshed every day",
    AutoRefresh.isDue("weekly", NOW + 200 * DAY, nil, NOW), false)

-- Stamps read back from a settings file may be strings.
check("string stamps", AutoRefresh.isDue("weekly", tostring(NOW - 8 * DAY), tostring(NOW - 2 * DAY), NOW), true)

if failures > 0 then
    print(failures .. " FAILED")
    os.exit(1)
end
print("all passed")
