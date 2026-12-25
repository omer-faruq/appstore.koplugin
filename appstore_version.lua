-- appstore_version.lua
--
-- Reads and compares plugin versions. No KOReader dependencies, so it can be
-- unit-tested on its own (see tests/appstore_version_test.lua).

local AppStoreVersion = {}

-- What marks a version as a pre-release when it follows the numbers, as in
-- "1.2.0-beta.1" or "1.2.0rc2". Any other suffix ("1.2.0-koreader") says nothing
-- about age and is not taken for one.
local PRE_RELEASE_WORDS = {
    alpha = true,
    beta = true,
    dev = true,
    nightly = true,
    pre = true,
    prerelease = true,
    preview = true,
    rc = true,
    test = true,
}

-- `rest` is what follows the numbers. Returns "beta.1" for "-beta.1", or nil
-- when it is not a pre-release. Build metadata ("+...") never counts.
local function getPreRelease(rest)
    rest = rest:lower():gsub("%+.*$", ""):gsub("^[%-%._]", "")
    if PRE_RELEASE_WORDS[rest:match("^%a+") or ""] then
        return rest
    end
    return nil
end

local function isDateBasedVersion(version_str)
    if not version_str then
        return false
    end

    local year, month, day = version_str:match("^(%d%d%d%d)%.(%d+)%.(%d+)$")
    if year then
        local y = tonumber(year)
        local m = tonumber(month)
        local d = tonumber(day)

        if y >= 2000 and y <= 2100 and m >= 1 and m <= 12 and d >= 1 and d <= 31 then
            return true
        end
    end

    return false
end

-- The version in a release tag, or nil when there is none (or only a date).
function AppStoreVersion.parseFromTag(tag_name)
    if not tag_name then
        return nil
    end

    local cleaned = tag_name:gsub("^[vV]", "")
    cleaned = cleaned:gsub("^release%-?", "")
    cleaned = cleaned:gsub("^version%-?", "")
    cleaned = cleaned:gsub("^plugin%-?", "")

    local patterns = {
        "^(%d+%.%d+%.%d+)",
        "^(%d+%.%d+)",
        "^(%d+)",
    }

    for _, pattern in ipairs(patterns) do
        local version = cleaned:match(pattern)
        if version then
            if isDateBasedVersion(version) then
                return nil
            end
            -- Without its suffix a beta would pass for the final version.
            local pre_release = getPreRelease(cleaned:sub(#version + 1))
            return pre_release and (version .. "-" .. pre_release) or version
        end
    end

    return nil
end

-- The numbers of a version, and its pre-release suffix if it has one.
local function splitVersion(v_str)
    -- Strip a leading "v"/"V" so a _meta.lua version like "v1.4.2" compares
    -- equal to a release tag parsed to "1.4.2" (parseFromTag already strips it
    -- on the tag side). Otherwise the "v1" segment turns into 0 and the local
    -- version always looks older.
    v_str = tostring(v_str):gsub("^[vV]", ""):gsub("%+.*$", "")
    local core = (v_str:match("^%d[%d%.%-]*") or ""):gsub("[%.%-]+$", "")
    local pre_release = core ~= "" and getPreRelease(v_str:sub(#core + 1)) or nil

    local parts = {}
    for part in (pre_release and core or v_str):gmatch("([^.-]+)") do
        table.insert(parts, tonumber(part) or 0)
    end
    return parts, pre_release
end

-- "beta.2" and "beta2" both become { "beta", 2 }, so that rc10 follows rc9.
local function splitPreRelease(pre_release)
    local ids = {}
    for word, number in pre_release:gmatch("(%a*)(%d*)") do
        if word ~= "" then
            table.insert(ids, word)
        end
        if number ~= "" then
            table.insert(ids, tonumber(number))
        end
    end
    return ids
end

-- Precedence of pre-releases as in https://semver.org/#spec-item-11
local function isPreReleaseNewer(a_str, b_str)
    local a_ids, b_ids = splitPreRelease(a_str), splitPreRelease(b_str)
    for i = 1, math.max(#a_ids, #b_ids) do
        local a, b = a_ids[i], b_ids[i]
        if a == nil or b == nil then
            return b == nil
        end
        if a ~= b then
            if type(a) == type(b) then
                return a > b
            end
            -- Numbers come before words.
            return type(a) == "string"
        end
    end
    return false
end

function AppStoreVersion.isNewer(v1_str, v2_str)
    if not v1_str or not v2_str then
        return false
    end

    local v1, v1_pre = splitVersion(v1_str)
    local v2, v2_pre = splitVersion(v2_str)
    for i = 1, math.max(#v1, #v2) do
        local a = v1[i] or 0
        local b = v2[i] or 0
        if a ~= b then
            return a > b
        end
    end

    -- Same numbers: a pre-release comes before the version it leads up to.
    if v1_pre and v2_pre then
        return isPreReleaseNewer(v1_pre, v2_pre)
    end
    return v2_pre ~= nil and v1_pre == nil
end

return AppStoreVersion
