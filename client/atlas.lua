-- GTA draws these textures in its own masked HUD radar, pause preview and full map.
WorldMapAtlas = {}
local saved = GetResourceKvpString('worldmap:atlas') == 'atlas'
local selected, applied, loadFailed = saved, false, false
local requestedAt, nextPoll
local tiles = {}
for row = 0, 2 do
    for col = 0, 1 do
        local cell = ('%d_%d'):format(row, col)
        local sea = 'minimap_sea_' .. cell
        tiles[#tiles + 1] = { name = sea }
        -- Some land dictionaries use the sea texture's name inside the YTD.
        tiles[#tiles + 1] = { name = 'minimap_' .. cell, alternate = sea }
    end
end
tiles[#tiles + 1] = { name = 'minimap_lod_128' }
for _, tile in ipairs(tiles) do
    tile.atlas = 'ks_' .. tile.name
end

local zoomContext = GetHashKey('MAP_CanZoom')
local mp, sp = GetHashKey('FE_MENU_VERSION_MP_PAUSE'), GetHashKey('FE_MENU_VERSION_SP_PAUSE')

local function standardFrontend()
    local frontend = GetCurrentFrontendMenuVersion()
    return frontend == mp or frontend == sp
end

local function mapTab()
    if PauseMenuIsContextActive(zoomContext) then
        return true
    end
    -- MENU_UNIQUE_ID_MAP = 0, MENU_UNIQUE_ID_HEADER = 28. The header has
    -- focus while the map preview is visible and zoom is not yet available.
    local menu, item = GetPauseMenuSelection()
    return item == 0 and (menu == 0 or menu == 28)
end

function WorldMapAtlas.isMapPage()
    return IsPauseMenuActive() and standardFrontend() and mapTab()
end

local function remember(value)
    if saved ~= value then
        saved = value
        SetResourceKvp('worldmap:atlas', value and 'atlas' or 'standard')
    end
end

local function releaseTiles()
    if requestedAt then
        for _, tile in ipairs(tiles) do
            if tile.bound then
                RemoveReplaceTexture(tile.name, tile.bound)
            end
            SetStreamedTextureDictAsNoLongerNeeded(tile.name)
            SetStreamedTextureDictAsNoLongerNeeded(tile.atlas)
            tile.bound = nil
        end
    end
    requestedAt, nextPoll, applied = nil, nil, false
end

local function sourceTexture(tile)
    if HasStreamedTextureDictLoaded(tile.name) then
        if GetTextureResolution(tile.name, tile.name).x > 4 then
            return tile.name
        end
        if tile.alternate and GetTextureResolution(tile.name, tile.alternate).x > 4 then
            return tile.alternate
        end
    end
end

local function waitForTile(now, name)
    if now - requestedAt >= 10000 then
        releaseTiles()
        loadFailed = true
        print(('[ks_worldmap] Atlas-Textur konnte nicht geladen werden: %s'):format(name))
    else
        nextPoll = now + 50
    end
end

local function updateTiles(now)
    if loadFailed or (nextPoll and now < nextPoll) then
        return
    end
    if not requestedAt then
        requestedAt = now
        for _, tile in ipairs(tiles) do
            RequestStreamedTextureDict(tile.name, false)
            RequestStreamedTextureDict(tile.atlas, false)
        end
    end
    -- Validate our whole set first. Keep both sides resident until the style
    -- changes, since FiveM binds the replacement to the actual texture object.
    for _, tile in ipairs(tiles) do
        if
            not tile.bound
            and (
                not HasStreamedTextureDictLoaded(tile.atlas)
                or GetTextureResolution(tile.atlas, 'atlas').x <= 4
            )
        then
            waitForTile(now, tile.atlas)
            return
        end
    end

    local missing, complete = nil, true
    for _, tile in ipairs(tiles) do
        if not tile.bound then
            local source = sourceTexture(tile)
            if source then
                -- Apply the radar/preview textures as soon as GTA has them,
                -- even if a different sheet has not been streamed in yet.
                AddReplaceTexture(tile.name, source, tile.atlas, 'atlas')
                tile.bound = source
            else
                complete = false
                if not tile.alternate then
                    missing = tile.name
                end
            end
        end
    end
    if missing then
        waitForTile(now, missing)
        return
    end
    applied = true
    remember(true)
    -- Only builds with an absent/late land dictionary need another check.
    nextPoll = complete and math.huge or now + 1000
end

local lastFooter, holdingFooter
function WorldMapAtlas.refreshFooter()
    lastFooter = nil
end

local function hideFooter()
    holdingFooter = false
    if lastFooter then
        SendNUIMessage({ action = 'atlasFooter' })
        lastFooter = nil
    end
end

local function cursorAxis(control)
    if IsControlEnabled(2, control) then
        return GetControlNormal(2, control)
    end
    return GetDisabledControlNormal(2, control)
end

local function updateFooter(now)
    -- The footer and its hit area use the same normalized *frontend* space.
    -- The NUI only paints the hint. The native map keeps keyboard/mouse focus.
    local safe = (1.0 - GetSafeZoneSize()) * 0.5
    local width = 0.235 / GetAspectRatio(false)
    local left, bottom, height = math.max(0.012, safe), 1.0 - math.max(0.012, safe), 0.034
    local keyboard = IsUsingKeyboard(2)
    local x, y = cursorAxis(239), cursorAxis(240)
    local hover = keyboard
        and x >= left
        and x <= left + width
        and y >= bottom - height
        and y <= bottom
    local click = false
    if hover or holdingFooter then
        -- Depending on the frontend the same mouse click is delivered as
        -- INPUT_CURSOR_ACCEPT or INPUT_FRONTEND_ACCEPT. Consume both here.
        DisableControlAction(2, 237, true)
        DisableControlAction(2, 201, true)
        click = hover
            and (IsDisabledControlJustPressed(2, 237) or IsDisabledControlJustPressed(2, 201))
        holdingFooter = (click or holdingFooter)
            and (IsDisabledControlPressed(2, 237) or IsDisabledControlPressed(2, 201))
    end
    if click or IsControlJustPressed(2, 209) or IsDisabledControlJustPressed(2, 209) then
        selected = loadFailed or not selected
        loadFailed = false
        if not selected then
            releaseTiles()
            remember(false)
        end
    end
    if selected then
        updateTiles(now)
    end
    local state = loadFailed and 'failed'
        or applied and 'atlas'
        or selected and 'loading'
        or 'standard'
    local key = keyboard and 'shift' or 'L3'
    local signature = ('%s/%s/%s/%.5f/%.5f'):format(state, key, tostring(hover), safe, width)
    if signature ~= lastFooter then
        SendNUIMessage({
            action = 'atlasFooter',
            data = {
                state = state,
                key = key,
                hover = hover,
                language = WorldMapConfig.Language,
                left = left,
                top = bottom - height,
                width = width,
                height = height,
            },
        })
        lastFooter = signature
    end
end

local hidingHud = false
local function syncHud(active)
    if hidingHud ~= active then
        hidingHud = active
        TriggerEvent(active and 'ks_worldmap:opened' or 'ks_worldmap:closed')
    end
end

function WorldMapAtlas.watch(allowed)
    CreateThread(function()
        local nextCheck, permitted, wasMapPage = 0, false, false
        while true do
            local now = GetGameTimer()
            local paused = IsPauseMenuActive()
            local nativeMenu = paused
                and WorldMapConfig.Enabled
                and standardFrontend()
                and not IsNuiFocused()
            local page = nativeMenu and mapTab()
            syncHud(nativeMenu)
            if WorldMapConfig.Enabled and (page or selected) then
                if now >= nextCheck or page ~= wasMapPage then
                    permitted = allowed()
                    nextCheck = now + (page and 200 or 500)
                end
            else
                permitted, nextCheck = false, 0
            end
            wasMapPage = page
            if page and not permitted then
                SetFrontendActive(false)
            end
            if
                page
                and permitted
                and not IsPausemapInInteriorMode()
                and not IsWarningMessageActive()
            then
                updateFooter(now)
            else
                hideFooter()
                if selected and permitted then
                    updateTiles(now)
                else
                    releaseTiles()
                end
            end
            Wait(paused and 0 or 100)
        end
    end)
end

AddEventHandler('onResourceStop', function(stopped)
    if stopped == GetCurrentResourceName() then
        releaseTiles()
        hideFooter()
        syncHud(false)
    end
end)
