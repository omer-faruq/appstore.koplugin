-- appstore_nav_test.lua
-- Run with a plain LuaJIT, from the plugin folder or from a KOReader tree:
--   luajit tests/appstore_nav_test.lua
--   ./luajit plugins/appstore.koplugin/tests/appstore_nav_test.lua
--
-- appstore_nav describes the one navigation bar shared by all four App Store
-- pages. gettext is replaced by an identity function so the English msgids show.
package.path = "plugins/appstore.koplugin/?.lua;./?.lua;" .. package.path
package.loaded["appstore_gettext"] = function(s) return s end

local Nav = require("appstore_nav")

local failures = 0
local function check(label, got, expected)
    if got == expected then
        print("PASS", label)
    else
        failures = failures + 1
        print("FAIL", label, "expected=", tostring(expected), "got=", tostring(got))
    end
end

local function describe(bar)
    local parts = {}
    for _i, b in ipairs(bar) do
        parts[#parts + 1] = string.format("%s:%s:%d:%s:%s", b.id, b.text, b.group, b.selected and "x" or "-", b.action)
    end
    return table.concat(parts, " ")
end

-- The bar is identical on every page; only the selection moves.
check("browse plugins",
    describe(Nav.toolbar("browse", "plugin")),
    "browse:Browse:1:x:browse installed:Installed:1:-:installed plugin:Plugins:2:x:plugin patch:Patches:2:-:patch refresh:Refresh:3:-:refresh")
check("browse patches",
    describe(Nav.toolbar("browse", "patch")),
    "browse:Browse:1:x:browse installed:Installed:1:-:installed plugin:Plugins:2:-:plugin patch:Patches:2:x:patch refresh:Refresh:3:-:refresh")
check("installed plugins",
    describe(Nav.toolbar("installed", "plugin")),
    "browse:Browse:1:-:browse installed:Installed:1:x:installed plugin:Plugins:2:x:plugin patch:Patches:2:-:patch refresh:Refresh:3:-:refresh")
check("installed patches",
    describe(Nav.toolbar("installed", "patch")),
    "browse:Browse:1:-:browse installed:Installed:1:x:installed plugin:Plugins:2:-:plugin patch:Patches:2:x:patch refresh:Refresh:3:-:refresh")

-- Unknown input falls back to the browser's default page, Browse › Plugins.
check("fallback nil", describe(Nav.toolbar(nil, nil)), describe(Nav.toolbar("browse", "plugin")))
check("fallback junk", describe(Nav.toolbar("x", "y")), describe(Nav.toolbar("browse", "plugin")))

-- Exactly one selected button per switch, never on Refresh.
local bar = Nav.toolbar("installed", "patch")
local selected_per_group = {}
for _i, b in ipairs(bar) do
    if b.selected then
        selected_per_group[b.group] = (selected_per_group[b.group] or 0) + 1
    end
end
check("one selected in mode switch", selected_per_group[1], 1)
check("one selected in kind switch", selected_per_group[2], 1)
check("refresh never selected", selected_per_group[3], nil)

if failures > 0 then
    print(string.format("%d check(s) failed", failures))
    os.exit(1)
end
print("All nav checks passed")
