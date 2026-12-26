-- appstore_dir_collision_test.lua
-- Regression test for the directory-collision guard that prevents a
-- misidentified archive from silently overwriting an unrelated plugin.
--
-- This guards against the exact bug from PR #32: a leaked pending_install_context
-- (or the detection fallback) pointing an install at the wrong directory. The
-- decision logic in appstore_install_helpers is pure, so we can test it without
-- the full AppStore runtime.
--
-- Run with: cd <extracted-koreader-dir> && ./luajit plugins/appstore.koplugin/tests/appstore_dir_collision_test.lua
package.path = "plugins/appstore.koplugin/?.lua;" .. package.path

local H = require("appstore_install_helpers")

local failures = 0
local function check(label, got, expected)
    local ok
    if type(expected) == "table" then
        ok = type(got) == "table" and #got == #expected
        if ok then
            for i = 1, #expected do
                if got[i] ~= expected[i] then ok = false end
            end
        end
    else
        ok = got == expected
    end
    if ok then
        print("PASS", label)
    else
        failures = failures + 1
        print("FAIL", label, "expected=", tostring(expected), "got=", tostring(got))
    end
end

-- normalizePluginKey: case + punctuation insensitive.
check("normalize: lowercase+strip",
    H.normalizePluginKey("Markdown Reader"),
    H.normalizePluginKey("markdownreader"))

-- Same plugin -> safe (nil)
check("same plugin by name -> nil",
    H.decideCollision("markdownreader", "markdownreader.koplugin", "markdownreader"), nil)
check("same plugin, dir base matches, name unknown -> nil",
    H.decideCollision("markdownreader", "markdownreader.koplugin", ""), nil)
-- The archive detector's loose regex can capture a `fullname` (e.g.
-- "Markdown Reader") instead of the real `name` ("markdownreader"). We must
-- NOT refuse a legitimate update because of that.
check("same plugin, fullname captured as name -> nil (no false positive)",
    H.decideCollision("markdownreader", "markdownreader.koplugin", "Markdown Reader"), nil)

-- Different plugin -> occupied_by_other
check("different plugin -> occupied_by_other",
    H.decideCollision("appstore", "appstore.koplugin", "markdownreader"), "occupied_by_other")
-- The original guard disabled itself whenever the installed plugin's _meta.name
-- matched its own folder basename (true for virtually every well-formed plugin,
-- including AppStore). The new logic must NOT do that.
check("appstore dir vs markdownreader archive -> occupied_by_other (guard must fire)",
    H.decideCollision("appstore", "appstore.koplugin", "markdownreader"), "occupied_by_other")

-- Name unknown but directory basename differs from the installed plugin ->
-- unknown_name_clash (we cannot confirm it is the same plugin, so refuse).
check("different plugin, name unknown, dir base differs -> unknown_name_clash",
    H.decideCollision("Bar", "foo.koplugin", ""), "unknown_name_clash")
-- Name unknown but everything is consistent (well-formed, same-named plugin) ->
-- safe (allows a reinstall of a fullname-only plugin).
check("name unknown, well-formed same-name -> nil",
    H.decideCollision("foo", "foo.koplugin", ""), nil)

-- Unreadable / missing name from the existing _meta.lua -> unreadable_meta
-- (the caller distinguishes a truly-absent file from an unreadable one).
check("nil existing name -> unreadable_meta",
    H.decideCollision(nil, "x.koplugin", "x"), "unreadable_meta")
check("empty existing name -> unreadable_meta",
    H.decideCollision("", "x.koplugin", "x"), "unreadable_meta")

-- Caller contract: KOReader `_meta.lua` files often set only `fullname` and no
-- `name` (38 of 51 stock plugins). The caller resolves the display name with
-- getPluginDisplayName(meta, dirname) BEFORE calling decideCollision, so a
-- fullname-only plugin must NOT be refused as unreadable. We emulate that
-- resolution (dirname basename) here and assert the guard passes.
local function callerResolveName(meta_name, dirname)
    -- Mirror of getPluginDisplayName in main.lua.
    if meta_name and meta_name ~= "" then return meta_name end
    if dirname and dirname ~= "" then return dirname:gsub("%.koplugin$", "") end
    return "plugin"
end
do
    local dirname = "coverbrowser.koplugin"
    local resolved = callerResolveName(nil, dirname)  -- fullname-only plugin
    check("fullname-only plugin resolves to dir basename -> nil (not unreadable)",
        H.decideCollision(resolved, dirname, "coverbrowser"), nil)
    -- With the incoming name also matching the basename -> safe.
    check("fullname-only plugin, archive agrees -> nil",
        H.decideCollision(resolved, dirname, "coverbrowser"), nil)
end

-- extractMainPluginName: fallback for plugins that omit deprecated `name` in _meta.lua.
check("extractMainPluginName: nil input -> nil",
    H.extractMainPluginName(nil), nil)
check("extractMainPluginName: empty input -> nil",
    H.extractMainPluginName(""), nil)
check("extractMainPluginName: WidgetContainer:extend({...}) with parens",
    H.extractMainPluginName([[
local FloatingDictionary = WidgetContainer:extend({
	-- name = "commented_out",
	fullname = "Wrong Field",
	filename = "also_wrong",
	name = "floatingdictionary",
	is_doc_only = false,
})
]]), "floatingdictionary")
check("extractMainPluginName: WidgetContainer:extend{...} without parens",
    H.extractMainPluginName([[
local AppStore = WidgetContainer:extend{
    name = "appstore",
    is_doc_only = false,
}
]]), "appstore")
check("extractMainPluginName: single-line extend with single quotes",
    H.extractMainPluginName("local P = WidgetContainer:extend{ name = 'singlequoted' }"),
    "singlequoted")
check("extractMainPluginName: prefers WidgetContainer:extend over helper extend",
    H.extractMainPluginName([[
local SubWidget = InputContainer:extend{ name = "subwidget" }
local MyPlugin = WidgetContainer:extend{ name = "myplugin" }
]]), "myplugin")
check("extractMainPluginName: falls back to other :extend",
    H.extractMainPluginName("local P = InputContainer:extend{ name = \"fallback\" }"),
    "fallback")
check("extractMainPluginName: preserves double dash inside name",
    H.extractMainPluginName("local P = WidgetContainer:extend{ name = \"foo--bar\" }"),
    "foo--bar")
check("extractMainPluginName: no extend block -> nil",
    H.extractMainPluginName("local name = \"not_a_plugin\""), nil)

-- End-to-end collision check when _meta.lua omits `name` (FloatDict v6.4.0 case):
-- existing install has name = "floatingdictionary" in old _meta.lua; new
-- archive declares name = "floatingdictionary" only in main.lua.
do
    local main_name = H.extractMainPluginName(
        "local FD = WidgetContainer:extend({\n\tname = \"floatingdictionary\",\n})"
    )
    check("FloatDict v6.4.0 upgrade with main.lua fallback -> nil",
        H.decideCollision("floatingdictionary", "FloatDict.koplugin", main_name), nil)
    local other_name = H.extractMainPluginName("local Other = WidgetContainer:extend({ name = \"otherplugin\" })")
    check("different plugin identified via main.lua -> occupied_by_other",
        H.decideCollision("floatingdictionary", "FloatDict.koplugin", other_name), "occupied_by_other")
end

-- The update after that one: the installed _meta.lua has no `name` any more either, so
-- the installed name has to come from main.lua too, not from the directory.
do
    local source = 'local FD = WidgetContainer:extend({ name = "floatingdictionary" })'
    local installed = H.resolveInstalledName(nil, source, "FloatDict.koplugin")
    check("installed name falls back to main.lua", installed, "floatingdictionary")
    check("second update without _meta.lua name -> nil",
        H.decideCollision(installed, "FloatDict.koplugin", H.extractMainPluginName(source)), nil)
    check("different plugin over a nameless install -> occupied_by_other",
        H.decideCollision(installed, "FloatDict.koplugin", "otherplugin"), "occupied_by_other")
    check("installed name prefers _meta.lua",
        H.resolveInstalledName("metaname", source, "FloatDict.koplugin"), "metaname")
    check("installed name without main.lua -> directory",
        H.resolveInstalledName(nil, nil, "FloatDict.koplugin"), "FloatDict")
end

if failures == 0 then
    print("ALL TESTS PASSED")
    os.exit(0)
else
    print(string.format("%d TEST(S) FAILED", failures))
    os.exit(1)
end
