-- Egypt Studio Library v0.3.4 - (c) 2026 Egypt Studio. All rights reserved. See LICENSE.txt
-- This file is yours to edit.

-- egy_lib settings. Most can also be set from server.cfg with convars
-- (setr = also visible to clients):
--   setr egy:locale    "ar"        -- UI language + RTL: "ar" or "en"
--   setr egy:accent    "#f5b83d"   -- accent colour for every egy script
--   setr egy:framework "auto"      -- auto | esx | qb | qbox | ox | nd | vrp | standalone
--   setr egy:inventory "auto"      -- auto | ox | qs | qb | core
--   setr egy:voice     "auto"      -- auto | pma-voice | saltychat
--   set  egy:webhook   "https://discord.com/api/webhooks/..."            -- default log webhook (server only)
--   set  egy:versioncheck "false"  -- turn off the update check (one request at start, server only)
--   set  egy:webhook:security "https://discord.com/api/webhooks/..."     -- per category (server only)

EgyConfig = {}

EgyConfig.Notify = {
    position    = 'top-end',   -- top-end | top-start | top-center | bottom-end | bottom-start | middle-end
    duration    = 5000,        -- ms, default for every notification
    max         = 5,           -- max toasts on screen
    mergeWindow = 2000,        -- same title within this time -> one toast with ×N
    sound       = true,        -- frontend sound on success / error
}

EgyConfig.Progress = {
    cancelKey = 73,            -- X
}

EgyConfig.TextUI = {
    position = 'bottom-center', -- bottom-center | middle-start | middle-end
}

-- Discord logs (Egy.Log): requests are queued and sent at most once per second.
EgyConfig.Log = {
    username = 'Egypt Studio Logs',
    avatar   = '',             -- permanent image URL (optional)
    printToConsole = true,
}
