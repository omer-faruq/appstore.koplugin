-- appstore_installed_rows_test.lua
-- Run with a plain LuaJIT, from the plugin folder or from a KOReader tree:
--   luajit tests/appstore_installed_rows_test.lua
--   ./luajit plugins/appstore.koplugin/tests/appstore_installed_rows_test.lua
--
-- appstore_installed_rows only formats text. Its one dependency, the plugin's
-- gettext, is replaced by an identity function so the English msgids show.
package.path = "plugins/appstore.koplugin/?.lua;./?.lua;" .. package.path
package.loaded["appstore_gettext"] = function(s) return s end

local R = require("appstore_installed_rows")

local failures = 0
local function check(label, got, expected)
    if got == expected then
        print("PASS", label)
    else
        failures = failures + 1
        print("FAIL", label, "expected=", tostring(expected), "got=", tostring(got))
    end
end

-- oneLine: one line, cut by characters (never inside a UTF-8 sequence).
check("oneLine collapses whitespace", R.oneLine("  a\n b\t  c  ", 60), "a b c")
check("oneLine ascii cut", R.oneLine(("x"):rep(70), 60), ("x"):rep(59) .. "…")
check("oneLine utf8 cut", R.oneLine(("é"):rep(70), 60), ("é"):rep(59) .. "…")
check("oneLine cjk cut", R.oneLine(("应"):rep(61), 60), ("应"):rep(59) .. "…")
check("oneLine exact fit", R.oneLine(("x"):rep(60), 60), ("x"):rep(60))
check("oneLine nil", R.oneLine(nil, 60), "")
check("oneLine table", R.oneLine({}, 60), "")
check("oneLine function string", R.oneLine("function: 0x7f12ab", 60), "")

-- starsBadge: same text as the browser list's badge.
check("stars", R.starsBadge(718), "⭐ 718")
check("stars zero", R.starsBadge(0), "⭐ 0")
check("stars nil", R.starsBadge(nil), nil)

-- statusLine: the version line plus the one status that matters.
check("status unlinked",
    R.statusLine{ version_line = "Local: unknown", linked = false },
    "Local: unknown • Repo: (not matched)")
check("status up to date",
    R.statusLine{ version_line = "Local: 1.15.0 → Remote: 1.15.0", linked = true, remote_seen = true, has_update = false },
    "Local: 1.15.0 → Remote: 1.15.0 • Status: Up to date")
check("status update",
    R.statusLine{ version_line = "Local: 1.0 → Remote: 1.1", linked = true, remote_seen = true, has_update = true },
    "Local: 1.0 → Remote: 1.1 • Status: Update available")
check("status failed",
    R.statusLine{ version_line = "Local: 1.0", linked = true, remote_error = "HTTP 404" },
    "Local: 1.0 • Remote check failed: HTTP 404")
check("status seen beats error",
    R.statusLine{ version_line = "Local: 1.0 → Remote: 1.0", linked = true, remote_seen = true, remote_error = "x" },
    "Local: 1.0 → Remote: 1.0 • Status: Up to date")
-- Review finding 1: an update found by date alone (no remote version) must still say so.
check("status update found by date only",
    R.statusLine{ version_line = "Local: 1.0 (remote is newer by date)", linked = true, has_update = true },
    "Local: 1.0 (remote is newer by date) • Status: Update available")
check("status not checked",
    R.statusLine{ version_line = "Local: 1.0", linked = true },
    "Local: 1.0 • Remote: (not checked)")

-- pluginRowText: title (+ stars), status line, description. The description comes
-- last (review finding 2): if it wraps, the row's 3-line cap cuts the description,
-- never the status.
check("row full",
    R.pluginRowText{ title = "• appstore (appstore.koplugin)", stars = 718, description = "Store\nfor plugins.", status_line = "S" },
    "• appstore (appstore.koplugin) — ⭐ 718\nS\n  Store for plugins.")
check("row bare",
    R.pluginRowText{ title = "• SSH (SSH.koplugin)", description = "  ", status_line = "S" },
    "• SSH (SSH.koplugin)\nS")
check("row long description is cut to DESCRIPTION_MAX",
    select(2, R.pluginRowText{ title = "t", description = ("y"):rep(200), status_line = "S" }:gsub("y", "")),
    R.DESCRIPTION_MAX - 1)

-- Filters: "Hide disabled" combines with the one-of-three filter (All / Needs update / Linked only).
check("filter none shows disabled", R.passesFilter{ disabled = true }, true)
check("filter hide disabled drops disabled", R.passesFilter{ disabled = true, hide_disabled = true }, false)
check("filter hide disabled keeps enabled", R.passesFilter{ disabled = false, hide_disabled = true }, true)
check("filter outdated drops up to date", R.passesFilter{ only_outdated = true, has_update = false }, false)
check("filter outdated keeps update", R.passesFilter{ only_outdated = true, has_update = true }, true)
check("filter linked drops unlinked", R.passesFilter{ only_linked = true, linked = false }, false)
check("filter outdated + hide disabled drops disabled update",
    R.passesFilter{ only_outdated = true, has_update = true, disabled = true, hide_disabled = true }, false)
check("filter label plain", R.filterLabel("All plugins", false), "All plugins")
check("filter label hidden", R.filterLabel("Needs update", true), "Needs update • Disabled hidden")

-- An empty list must say when "Hide disabled" is what emptied it.
check("empty message plain", R.emptyMessage("No plugins need updates.", 0), "No plugins need updates.")
check("empty message hidden", R.emptyMessage("No plugins need updates.", 2), "No plugins need updates. (2 disabled hidden)")

if failures > 0 then
    print(string.format("%d check(s) failed", failures))
    os.exit(1)
end
print("All installed-rows checks passed")
