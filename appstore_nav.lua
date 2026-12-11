--[[--
The navigation bar shared by all four App Store pages.

The pages are two choices: mode (Browse / Installed) and kind (Plugins / Patches).
Every page shows the same bar, [Browse | Installed] [Plugins | Patches] [Refresh],
with the current choice of each switch selected, so a button always leads to the
same place. main.lua maps each button's action to a callback. Pure data, testable
with plain LuaJIT (tests/appstore_nav_test.lua).
--]]
local _ = require("appstore_gettext")

local Nav = {}

local MODES = { browse = true, installed = true }
local KINDS = { plugin = true, patch = true }

-- Returns { { id, text, group, selected, action }, ... } in display order.
-- group: buttons with the same group form one switch.
function Nav.toolbar(mode, kind)
    if not MODES[mode] then mode = "browse" end
    if not KINDS[kind] then kind = "plugin" end
    local buttons = {
        { id = "browse", text = _("Browse"), group = 1 },
        { id = "installed", text = _("Installed"), group = 1 },
        { id = "plugin", text = _("Plugins"), group = 2 },
        { id = "patch", text = _("Patches"), group = 2 },
        { id = "refresh", text = _("Refresh"), group = 3 },
    }
    for _i, b in ipairs(buttons) do
        b.selected = b.id == mode or b.id == kind
        b.action = b.id
    end
    return buttons
end

return Nav
