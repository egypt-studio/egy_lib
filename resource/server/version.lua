-- Tells the server owner when an Egypt Studio script has a newer version.
-- One request when egy_lib starts (and none if it's turned off):
--   set egy:versioncheck "false"
-- The list lives on GitHub Pages: https://egypt-studio.github.io/egy-versions/versions.json

local URL = 'https://egypt-studio.github.io/egy-versions/versions.json'
local latest          -- cleaned list, nil until the request answers
local reported = {}   -- [resource] = version already reported

local function check(resource)
    if not latest or not resource:match('^egy_') then return end
    local installed = GetResourceMetadata(resource, 'version', 0)
    if not installed or reported[resource] == installed then return end
    local lines = EgyVersion.report(resource, installed, latest)
    if not lines then return end
    reported[resource] = installed
    print('^3[egy_lib] update: ' .. lines[1] .. '^0')
    for i = 2, #lines do print(lines[i]) end
end

local function checkAll()
    for i = 0, GetNumResources() - 1 do
        local res = GetResourceByFindIndex(i)
        if res and GetResourceState(res) == 'started' then check(res) end
    end
end

CreateThread(function()
    if GetConvar('egy:versioncheck', 'true') == 'false' then return end
    Wait(10000)   -- let the other scripts start first
    PerformHttpRequest(URL, function(status, body)
        if status ~= 200 or type(body) ~= 'string' or #body > 65536 then return end   -- offline / blocked: stay quiet
        local ok, data = pcall(json.decode, body)
        if not ok then return end
        latest = EgyVersion.clean(data)
        checkAll()
    end, 'GET', '', { ['Accept'] = 'application/json' })
end)

-- scripts started later (ensure / restart)
AddEventHandler('onResourceStart', function(res) check(res) end)
