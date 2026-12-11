--[[--
Row text for the "Installed plugins" list.

AppStoreListItem shows at most three lines per row and cuts the rest with "…",
so a row is built as exactly: the title (with the repo's star badge when it is
linked), one status line, and one line of description. Pure string work with no
KOReader dependencies, so it is testable with plain LuaJIT
(tests/appstore_installed_rows_test.lua).
--]]
local _ = require("appstore_gettext")

local Rows = {}

-- Characters, not bytes: about one line on a 6" screen in landscape.
Rows.DESCRIPTION_MAX = 60

local SEPARATOR = " • "

-- One UTF-8 character: a lead byte and its continuation bytes.
local UTF8_CHAR = "[%z\1-\127\194-\244][\128-\191]*"

-- Collapse a description to one line of at most max_chars characters,
-- ending in "…" when cut. Anything that is not usable text gives "".
function Rows.oneLine(text, max_chars)
    if type(text) ~= "string" then
        return ""
    end
    -- A _meta.lua that set description to a function shows up as this string.
    if text:match("^function:%s*0x%x+$") then
        return ""
    end
    local flat = text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    local chars = {}
    for ch in flat:gmatch(UTF8_CHAR) do
        chars[#chars + 1] = ch
    end
    if #chars <= max_chars then
        return flat
    end
    return table.concat(chars, "", 1, max_chars - 1) .. "…"
end

-- Same badge text as the browser list (formatRepoEntry in main.lua).
function Rows.starsBadge(stars)
    if type(stars) ~= "number" then
        return nil
    end
    return string.format("⭐ %d", math.floor(stars))
end

-- o = { version_line, linked, remote_seen, has_update, remote_error }
function Rows.statusLine(o)
    local status
    if not o.linked then
        status = _("Repo: (not matched)")
    elseif o.has_update then
        -- Also when the update was found by date alone, with no remote version.
        status = _("Status: Update available")
    elseif o.remote_seen then
        status = _("Status: Up to date")
    elseif o.remote_error then
        status = _("Remote check failed: ") .. o.remote_error
    else
        status = _("Remote: (not checked)")
    end
    return o.version_line .. SEPARATOR .. status
end

-- o = { title, stars, description, status_line }
function Rows.pluginRowText(o)
    local title = o.title
    local badge = Rows.starsBadge(o.stars)
    if badge then
        title = title .. " — " .. badge
    end
    -- Status before description: when a long status or a description wraps (portrait,
    -- wide CJK text, long translations), the row's 3-line cap cuts the description's
    -- tail, never the status.
    local lines = { title, o.status_line }
    local description = Rows.oneLine(o.description, Rows.DESCRIPTION_MAX)
    if description ~= "" then
        lines[#lines + 1] = "  " .. description
    end
    return table.concat(lines, "\n")
end

-- Whether an installed plugin or patch row passes the Installed-page filters.
-- o: { has_update, linked, disabled, only_outdated, only_linked, hide_disabled }
function Rows.passesFilter(o)
    if o.only_outdated and not o.has_update then return false end
    if o.only_linked and not o.linked then return false end
    if o.hide_disabled and o.disabled then return false end
    return true
end

-- The text after "Filter: ", e.g. "Needs update • Disabled hidden".
function Rows.filterLabel(base, hide_disabled)
    if hide_disabled then
        return base .. SEPARATOR .. _("Disabled hidden")
    end
    return base
end

-- The empty-list text, noting how many rows "Hide disabled" removed (if any).
function Rows.emptyMessage(base, hidden_count)
    if type(hidden_count) == "number" and hidden_count > 0 then
        return base .. " " .. string.format(_("(%d disabled hidden)"), hidden_count)
    end
    return base
end

return Rows
