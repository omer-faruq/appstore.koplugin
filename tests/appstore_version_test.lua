-- appstore_version_test.lua
-- Run with: cd <extracted-koreader-dir> && ./luajit plugins/appstore.koplugin/tests/appstore_version_test.lua
-- Also runs under a plain LuaJIT: appstore_version has no KOReader dependencies.
package.path = "plugins/appstore.koplugin/?.lua;" .. package.path

local Version = require("appstore_version")

local failures = 0
local function check(label, got, expected)
    if got == expected then
        print("PASS", label)
    else
        failures = failures + 1
        print("FAIL", label, "expected=", tostring(expected), "got=", tostring(got))
    end
end

-- ── Which of two versions is newer ───────────────────────────────────────────
local OLDER_THEN_NEWER = {
    { "1.2.3", "1.2.4" },
    { "1.9", "1.10" },
    { "1.2", "1.2.1" },
    { "1.2.3.4", "1.2.3.5" },
    { "v1.4.2", "1.4.3" },
    { "2025.12.9", "2025.12.25" },
    { "1.2", "1.2-1" }, -- a number after a dash is one more number, not a pre-release
    -- A pre-release comes before its final version, and after the one before that.
    { "0.3.0-beta.1", "0.3.0" },
    { "0.3.0-beta1", "0.3.0" },
    { "0.3.0beta1", "0.3.0" },
    { "v0.3.0-RC1", "v0.3.0" },
    { "0.3-dev", "0.3.0" },
    { "0.2.9", "0.3.0-beta.1" },
    { "0.3.0-beta.1", "0.3.1-alpha" },
    -- The order given in SemVer item 11.
    { "1.0.0-alpha", "1.0.0-alpha.1" },
    { "1.0.0-alpha.1", "1.0.0-alpha.beta" },
    { "1.0.0-alpha.beta", "1.0.0-beta" },
    { "1.0.0-beta", "1.0.0-beta.2" },
    { "1.0.0-beta.2", "1.0.0-beta.11" },
    { "1.0.0-beta.11", "1.0.0-rc.1" },
    { "1.0.0-rc9", "1.0.0-rc10" },
}
for _, pair in ipairs(OLDER_THEN_NEWER) do
    local older, newer = pair[1], pair[2]
    check(newer .. " is newer than " .. older, Version.isNewer(newer, older), true)
    check(older .. " is not newer than " .. newer, Version.isNewer(older, newer), false)
end

local SAME = {
    { "1.2.3", "v1.2.3" },
    { "1.2", "1.2.0" },
    { "1.2.3-koreader", "1.2.3" }, -- not a pre-release word
    { "1.2.3+5", "1.2.3+6" },      -- build metadata
    { "0.3.0-beta.1", "v0.3.0-beta.1" },
}
for _, pair in ipairs(SAME) do
    check(pair[1] .. " is not newer than " .. pair[2], Version.isNewer(pair[1], pair[2]), false)
    check(pair[2] .. " is not newer than " .. pair[1], Version.isNewer(pair[2], pair[1]), false)
end
check("nothing to compare with", Version.isNewer("1.0", nil), false)

-- ── Versions in release tags ─────────────────────────────────────────────────
local TAGS = {
    { "v1.2.3", "1.2.3" },
    { "release-1.2", "1.2" },
    { "v2", "2" },
    { "v0.3.0-beta.1", "0.3.0-beta.1" },
    { "v0.3.0rc2", "0.3.0-rc2" },
    { "v1.2.3-koreader", "1.2.3" },
    { "2025.12.25", nil },
    { "latest", nil },
}
for _, tag in ipairs(TAGS) do
    check("tag " .. tag[1], Version.parseFromTag(tag[1]), tag[2])
end

if failures > 0 then
    print(failures .. " failure(s)")
    os.exit(1)
end
print("All tests passed")
