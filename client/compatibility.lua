if not WorldMapConfig.KyuubiSoftIntegration then
    return
end
local resource = GetCurrentResourceName()

local function configure()
    if GetResourceState('ks_core') ~= 'started' then
        return
    end
    exports[resource]:SetIntegration({
        acquireFocus = function()
            return exports.ks_core:AcquireUiFocus(60, 'Karte')
        end,
        releaseFocus = function()
            return exports.ks_core:ReleaseUiFocus()
        end,
        canOpen = function()
            local checks = {
                { 'ks_geoguessr', 'IsInGeoGuessrRound' },
                { 'ks_prophunt', 'IsInPropHunt' },
                { 'ks_chaosracing', 'IsInChaosRacing' },
                { 'ks_chaosracing', 'IsInChaosRacingLobby' },
                { 'ks_server_modes', 'IsSelectionVisible' },
                { 'ks_ui', 'IsMenuOpen' },
            }
            for _, check in ipairs(checks) do
                if GetResourceState(check[1]) == 'started' then
                    local ok, active = pcall(function()
                        local api = exports[check[1]]
                        return api[check[2]](api)
                    end)
                    if not ok or active then
                        return false, 'Karte derzeit nicht verfügbar.'
                    end
                end
            end
            return true
        end,
    })
end

AddEventHandler('ks_core:uiLeaseRevoked', function(owner)
    if owner == resource then
        exports[resource]:CloseMap()
    end
end)
AddEventHandler('onClientResourceStart', function(started)
    if started == 'ks_core' then
        configure()
    end
end)
AddEventHandler('onResourceStop', function(stopped)
    if stopped == 'ks_core' then
        exports[resource]:CloseMap()
        exports[resource]:SetIntegration({})
    end
end)
configure()
