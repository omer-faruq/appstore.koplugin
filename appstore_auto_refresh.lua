-- appstore_auto_refresh.lua
-- When the browser opens a tab whose list has not been refreshed for a week or a month
-- (the reader's choice; off by default), it refreshes that list on its own, as if Refresh
-- had been pressed. This module only decides whether one is due, so the decision can be
-- tested without KOReader; main.lua does the refreshing.
local AutoRefresh = {}

AutoRefresh.SETTING_KEY = "auto_refresh_interval"
-- Stamped by every refresh, the ones the reader starts too: a refresh they just stopped,
-- or one that just failed, must not be followed by an automatic one the moment the
-- browser reopens behind it.
AutoRefresh.ATTEMPT_KEY_PREFIX = "refresh_attempted_at_"
AutoRefresh.DEFAULT_MODE = "off"

-- In the order the settings dialog lists them.
AutoRefresh.MODES = { "off", "weekly", "monthly" }

AutoRefresh.INTERVAL_DAYS = {
    weekly = 7,
    monthly = 30,
}

-- How long after an attempt the next automatic one waits, whatever became of it. A
-- refresh that was stopped, failed, or never started (Wi-Fi declined, no internet) leaves
-- the list as old as it was, and without this every opening of the browser -- every page
-- flip, even -- would try again.
-- A KOReader session on an e-reader can last weeks across suspends, so this is a time,
-- not a once-per-session flag.
AutoRefresh.RETRY_AFTER_SECONDS = 24 * 3600

local DAY = 86400

-- Anything that is not a known mode (an older or hand-edited settings file) reads as off:
-- a refresh the reader never asked for is worse than one they have to switch on.
function AutoRefresh.normalizeMode(value)
    if value == "weekly" or value == "monthly" then
        return value
    end
    return AutoRefresh.DEFAULT_MODE
end

-- `last_ok_at`: when the list was last refreshed successfully, nil if never.
-- `last_attempt_at`: when a refresh was last attempted, nil if never.
function AutoRefresh.isDue(mode, last_ok_at, last_attempt_at, now)
    local days = AutoRefresh.INTERVAL_DAYS[AutoRefresh.normalizeMode(mode)]
    if not days then
        return false
    end
    now = now or os.time()
    last_attempt_at = tonumber(last_attempt_at)
    if last_attempt_at then
        local since_attempt = now - last_attempt_at
        -- An attempt in the future means the clock was set back since; it does not hold
        -- anything off, or a clock corrected by months would block refreshes for as long.
        if since_attempt >= 0 and since_attempt < AutoRefresh.RETRY_AFTER_SECONDS then
            return false
        end
    end
    last_ok_at = tonumber(last_ok_at)
    if not last_ok_at then
        return true
    end
    local age = now - last_ok_at
    -- Refresh stamps are on GitHub's clock. One more than a day ahead of the device's says
    -- the device clock is behind, and the list's age cannot be told. Unlike the choice
    -- between full and incremental, this one is not safe to make when in doubt: every
    -- successful refresh would stamp the future again, and the list would be refreshed
    -- every day for as long as the clock stays wrong.
    if age < -DAY then
        return false
    end
    return age >= days * DAY
end

return AutoRefresh
