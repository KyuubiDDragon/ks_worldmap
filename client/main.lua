local C, M = WorldMapConfig, WorldMapMath
local resource = GetCurrentResourceName()
local opened, camera, ready, nativeOpened = false, nil, false, false
local view, adapter, adapterOwner, acquired = nil, {}, nil, false
local blocked, markers, markerById = {}, {}, {}
local session, openedAt, nextMarkers, nextProjection, nextTerrain = 0, 0, 0, 0, 0
local nextPermissionCheck = 0
local remembered = GetResourceKvpString('worldmap:view')
local preferred = remembered == 'normal' and 'normal'
    or remembered == '3d' and '3d'
    or C.DefaultMode

local function send(action, data)
    SendNUIMessage({ action = action, data = data or {} })
end
local function message(de, en)
    return C.Language == 'en' and en or de
end
local function notify(text)
    BeginTextCommandThefeedPost('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandThefeedPostTicker(false, false)
end

local function callHook(name, ...)
    if type(adapter[name]) ~= 'function' then
        return true
    end
    local ok, allowed, reason = pcall(adapter[name], ...)
    if not ok then
        print(('[%s] Integration %s failed: %s'):format(resource, name, tostring(allowed)))
        return false,
            message('Kartenanbindung nicht verfügbar.', 'Map integration is unavailable.')
    end
    return allowed ~= false, reason
end

local function allowed()
    if not C.Enabled then
        return false, message('Karte deaktiviert.', 'Map disabled.')
    end
    for _, reason in pairs(blocked) do
        return false, reason
    end
    local ok, result, reason = pcall(C.CanOpen)
    if not ok or result == false then
        return false, reason or message('Karte derzeit gesperrt.', 'Map currently unavailable.')
    end
    if IsEntityDead(PlayerPedId()) then
        return false, message('Karte derzeit nicht verfügbar.', 'Map currently unavailable.')
    end
    return callHook('canOpen')
end

local function releaseCamera()
    if not camera then
        return
    end
    -- Never switch off a camera or streaming focus taken over by another mod.
    if GetRenderingCam() == camera or IsGameplayCamRendering() then
        RenderScriptCams(false, false, 0, true, true)
        ClearFocus()
    end
    if DoesCamExist(camera) then
        SetCamActive(camera, false)
        DestroyCam(camera, false)
    end
    camera = nil
end

local function close()
    if not opened then
        return
    end
    opened = false
    session = session + 1
    releaseCamera()
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)
    if acquired then
        callHook('releaseFocus')
        acquired = false
    end
    view, markers, markerById = nil, {}, {}
    send('close')
    TriggerEvent('ks_worldmap:closed')
end

local function refreshMarkers()
    markers = WorldMapLocations.get()
    markerById = {}
    for _, entry in ipairs(markers) do
        markerById[entry.id] = entry
    end
    send('locations', { locations = markers })
end

local function applyCamera()
    local coords = M.orbit(view)
    SetCamCoord(camera, coords.x + 0.0, coords.y + 0.0, coords.z + 0.0)
    SetCamRot(camera, -view.pitch + 0.0, 0.0, view.yaw + 0.0, 2)
    -- Stream the place being inspected, rather than the air above the camera.
    SetFocusPosAndVel(view.x + 0.0, view.y + 0.0, view.z + 0.0, 0.0, 0.0, 0.0)
end

local function hideEntities()
    -- Refresh every frame to include newly streamed entities.
    for _, pool in ipairs({ 'CPed', 'CVehicle' }) do
        for _, entity in ipairs(GetGamePool(pool)) do
            if DoesEntityExist(entity) then
                SetEntityLocallyInvisible(entity)
            end
        end
    end
    SetEntityLocallyInvisible(PlayerPedId())
end

local function begin3d()
    if camera then
        return true
    end
    if not IsGameplayCamRendering() then
        return false,
            message('Schließe zuerst die andere Kamera.', 'Close the other camera first.')
    end
    local coords = GetEntityCoords(PlayerPedId())
    local bounds = C.Camera.Bounds
    view = {
        x = M.clamp(coords.x, bounds.minX, bounds.maxX),
        y = M.clamp(coords.y, bounds.minY, bounds.maxY),
        z = math.max(coords.z, 0.0),
        distance = C.Camera.Distance,
        pitch = C.Camera.Pitch,
        yaw = 0.0,
    }
    camera = CreateCam('DEFAULT_SCRIPTED_CAMERA', false)
    if not camera or camera == 0 or not DoesCamExist(camera) then
        camera = nil
        return false, message('Kamera konnte nicht geöffnet werden.', 'Could not open the camera.')
    end
    applyCamera()
    SetCamFov(camera, C.Camera.Fov + 0.0)
    hideEntities()
    SetCamActive(camera, true)
    if not IsCamActive(camera) then
        return false, message('Kamera konnte nicht aktiviert werden.', 'Camera activation failed.')
    end
    RenderScriptCams(true, false, 0, true, true)
    openedAt, nextMarkers, nextProjection, nextTerrain = GetGameTimer(), 0, 0, 0
    send('view', { mode = '3d' })
    return true
end

local function openNative()
    preferred = 'normal'
    SetResourceKvp('worldmap:view', preferred)
    close()
    ActivateFrontendMenu(GetHashKey('FE_MENU_VERSION_MP_PAUSE'), false, -1)
    nativeOpened = true
end

local function selectMode(mode)
    if mode ~= '3d' and mode ~= 'normal' then
        return false
    end
    local canOpen, reason = allowed()
    if not canOpen then
        close()
        return false, reason
    end
    if mode == 'normal' then
        openNative()
        return true
    end
    local called, ok, errorMessage = pcall(begin3d)
    if not called or not ok then
        close()
        return false,
            called and errorMessage or message(
                'Kamera konnte nicht geöffnet werden.',
                'Could not open the camera.'
            )
    end
    preferred = mode
    SetResourceKvp('worldmap:view', preferred)
    return true
end

local function open(mode)
    if opened then
        return { ok = true }
    end
    local canOpen, reason = allowed()
    if not canOpen then
        return { ok = false, message = reason }
    end
    if IsPauseMenuActive() or IsNuiFocused() or not IsGameplayCamRendering() then
        return {
            ok = false,
            message = message('Schließe zuerst das andere Menü.', 'Close the other menu first.'),
        }
    end
    if mode == 'normal' then
        openNative()
        return { ok = true }
    end
    if not ready then
        return { ok = false, message = message('Karte lädt noch.', 'Map is still loading.') }
    end
    local focus, focusReason = callHook('acquireFocus')
    if not focus then
        return {
            ok = false,
            message = focusReason
                or message('Ein anderes Menü ist geöffnet.', 'Another menu is open.'),
        }
    end
    acquired, opened = true, true
    nextPermissionCheck = 0
    session = session + 1
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(false)
    send('open', { language = C.Language, preferred = preferred })
    TriggerEvent('ks_worldmap:opened')
    if mode == 'picker' or (mode == nil and C.ShowPicker) then
        return { ok = true }
    end
    local ok, errorMessage = selectMode(mode or preferred)
    if not ok then
        close()
    end
    return { ok = ok, message = errorMessage }
end

exports('OpenMap', open)
exports('CloseMap', function()
    close()
    if nativeOpened or WorldMapAtlas.isMapPage() then
        SetFrontendActive(false)
        nativeOpened = false
    end
end)
exports('IsOpen', function()
    return opened or nativeOpened or WorldMapAtlas.isMapPage()
end)
exports('SetBlocked', function(value, reason)
    local owner = GetInvokingResource() or resource
    blocked[owner] = value == true
            and (type(reason) == 'string' and reason or message(
                'Karte derzeit gesperrt.',
                'Map currently unavailable.'
            ))
        or nil
    if value then
        close()
        if nativeOpened or WorldMapAtlas.isMapPage() then
            SetFrontendActive(false)
            nativeOpened = false
        end
    end
end)

-- Optional lifecycle adapter. The resource itself has no framework dependency.
exports('SetIntegration', function(hooks)
    local owner = GetInvokingResource() or resource
    if adapterOwner and owner ~= adapterOwner then
        return false
    end
    if opened or type(hooks) ~= 'table' then
        return false
    end
    adapter, adapterOwner = hooks, owner
    return true
end)

RegisterNUICallback('ready', function(_, cb)
    ready = true
    WorldMapAtlas.refreshFooter()
    cb({ ok = true })
end)
RegisterNUICallback('close', function(_, cb)
    close()
    cb({ ok = true })
end)
RegisterNUICallback('mode', function(data, cb)
    if not opened then
        cb({ ok = false })
        return
    end
    local ok, reason = selectMode(data.mode)
    cb({ ok = ok, message = reason })
end)

RegisterNUICallback('move', function(data, cb)
    if not camera then
        cb({ ok = false })
        return
    end
    local dx, dy, height = data.dx, data.dy, data.height
    if not M.finite(dx) or not M.finite(dy) or not M.finite(height) or height < 100 then
        cb({ ok = false })
        return
    end
    dx, dy = M.clamp(dx, -300, 300), M.clamp(dy, -300, 300)
    if data.rotate == true then
        view.yaw = (view.yaw - dx * 0.22) % 360
        view.pitch = M.clamp(view.pitch + dy * 0.16, C.Camera.MinPitch, C.Camera.MaxPitch)
    else
        M.pan(view, dx, dy, height, C.Camera.Fov, C.Camera.Bounds)
    end
    applyCamera()
    cb({ ok = true })
end)

RegisterNUICallback('zoom', function(data, cb)
    if not camera or not M.finite(data.delta) then
        cb({ ok = false })
        return
    end
    view.distance = M.clamp(
        view.distance * math.exp(M.clamp(data.delta, -300, 300) * 0.0015),
        C.Camera.MinDistance,
        C.Camera.MaxDistance
    )
    applyCamera()
    cb({ ok = true })
end)

RegisterNUICallback('control', function(data, cb)
    if not camera then
        cb({ ok = false })
        return
    end
    if data.action == 'north' then
        view.yaw = 0.0
    elseif data.action == 'reset' then
        view.yaw, view.pitch, view.distance = 0.0, C.Camera.Pitch, C.Camera.Distance
    elseif data.action == 'origin' then
        local coords = GetEntityCoords(PlayerPedId())
        view.x, view.y, view.z =
            M.clamp(coords.x, C.Camera.Bounds.minX, C.Camera.Bounds.maxX),
            M.clamp(coords.y, C.Camera.Bounds.minY, C.Camera.Bounds.maxY),
            math.max(coords.z, 0.0)
    elseif data.action == 'clearWaypoint' then
        SetWaypointOff()
    else
        cb({ ok = false })
        return
    end
    applyCamera()
    nextMarkers = 0
    cb({ ok = true })
end)

RegisterNUICallback('location', function(data, cb)
    if not camera then
        cb({ ok = false })
        return
    end
    -- Re-read visibility at the moment of the action; stale UI may no longer
    -- be allowed to navigate to a blip hidden or removed by its provider.
    refreshMarkers()
    local entry = markerById[data.id]
    if not entry then
        cb({
            ok = false,
            message = message(
                'Dieser Ort ist nicht mehr verfügbar.',
                'This location is no longer available.'
            ),
        })
        return
    end
    if data.action == 'focus' then
        view.x = M.clamp(entry.coords.x, C.Camera.Bounds.minX, C.Camera.Bounds.maxX)
        view.y = M.clamp(entry.coords.y, C.Camera.Bounds.minY, C.Camera.Bounds.maxY)
        view.z = math.max(entry.coords.z, 0.0)
        applyCamera()
    elseif data.action == 'waypoint' then
        SetNewWaypoint(entry.coords.x + 0.0, entry.coords.y + 0.0)
        nextMarkers = 0
    else
        cb({ ok = false })
        return
    end
    cb({ ok = true })
end)

local pointing = false
RegisterNUICallback('point', function(data, cb)
    if
        not camera
        or pointing
        or not M.finite(data.x)
        or not M.finite(data.y)
        or not M.finite(data.aspect)
        or data.x < 0
        or data.x > 1
        or data.y < 0
        or data.y > 1
        or data.aspect < 0.5
        or data.aspect > 5
    then
        cb({ ok = false })
        return
    end
    local origin, ray = M.orbit(view), M.ray(view, data.x, data.y, data.aspect, C.Camera.Fov)
    local token = session
    local handle = StartShapeTestLosProbe(
        origin.x,
        origin.y,
        origin.z,
        origin.x + ray.x * 15000.0,
        origin.y + ray.y * 15000.0,
        origin.z + ray.z * 15000.0,
        1,
        PlayerPedId(),
        7
    ) -- world geometry only; never target a ped or vehicle
    pointing = true
    CreateThread(function()
        local deadline = GetGameTimer() + 1500
        repeat
            Wait(0)
            local status, hit, coords = GetShapeTestResult(handle)
            if token ~= session or not camera then
                pointing = false
                cb({ ok = false })
                return
            end
            if status == 2 then
                pointing = false
                if hit == 1 or hit == true then
                    SetNewWaypoint(coords.x + 0.0, coords.y + 0.0)
                    nextMarkers = 0
                    cb({ ok = true })
                    return
                end
                break
            elseif status == 0 then
                break
            end
        until GetGameTimer() > deadline
        pointing = false
        cb({
            ok = false,
            message = message(
                'Hier ist kein Kartenziel erreichbar. Bitte näher heranzoomen.',
                'No map target here. Zoom in and try again.'
            ),
        })
    end)
end)

CreateThread(function()
    while true do
        if opened then
            local now = GetGameTimer()
            local ok = true
            if now >= nextPermissionCheck then
                ok = allowed()
                nextPermissionCheck = now + 250
            end
            if
                not ok
                or IsEntityDead(PlayerPedId())
                or IsPauseMenuActive()
                or not IsNuiFocused()
                or (camera and GetRenderingCam() ~= camera)
            then
                close()
            elseif camera then
                hideEntities()
                HideHudAndRadarThisFrame()
                DisablePlayerFiring(PlayerId(), true)
                if now >= nextTerrain then
                    RequestCollisionAtCoord(view.x, view.y, 1000.0)
                    local found, ground = GetGroundZFor_3dCoord(view.x, view.y, 1000.0, false)
                    if found then
                        view.z = ground + 0.0
                    end
                    local camCoords = M.orbit(view)
                    local underCam, camGround =
                        GetGroundZFor_3dCoord(camCoords.x, camCoords.y, 1000.0, false)
                    if underCam and camCoords.z < camGround + C.Camera.GroundClearance then
                        view.z = view.z + camGround + C.Camera.GroundClearance - camCoords.z
                    end
                    applyCamera()
                    -- Keep requesting the player's existing collision while
                    -- inspecting far away, without moving/freezing their entity.
                    local player = GetEntityCoords(PlayerPedId())
                    RequestCollisionAtCoord(player.x, player.y, player.z)
                    nextTerrain = now + 250
                end
                if now >= nextMarkers then
                    refreshMarkers()
                    nextMarkers = now + C.MarkerRefreshMs
                end
                if now >= nextProjection then
                    local positions = {}
                    for _, entry in ipairs(markers) do
                        local visible, x, y = World3dToScreen2d(
                            entry.coords.x + 0.0,
                            entry.coords.y + 0.0,
                            entry.coords.z + 0.0
                        )
                        if visible and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                            positions[#positions + 1] = { id = entry.id, x = x, y = y }
                        end
                    end
                    send(
                        'projection',
                        { positions = positions, yaw = view.yaw, loading = now - openedAt < 900 }
                    )
                    nextProjection = now + C.ProjectionIntervalMs
                end
            end
            Wait(0)
        else
            Wait(150)
        end
    end
end)

RegisterCommand(C.Command, function(_, args)
    if opened then
        close()
        return
    end
    -- Older clients may still have the former /karte binding on P. Let the
    -- game's pause input finish opening or closing the frontend in that case.
    if
        IsPauseMenuActive()
        or IsControlJustPressed(0, 199)
        or IsDisabledControlJustPressed(0, 199)
    then
        return
    end
    local mode = args[1] == '3d' and '3d' or args[1] == 'picker' and 'picker' or 'normal'
    local result = open(mode)
    if not result.ok and result.message then
        notify(result.message)
    end
end, false)

WorldMapAtlas.watch(allowed)

-- An explicit map lock also covers the normal GTA key paths.
CreateThread(function()
    while true do
        if next(blocked) and not IsPauseMenuActive() then
            DisableControlAction(0, 199, true)
            DisableControlAction(0, 200, true)
        end
        if nativeOpened and not IsPauseMenuActive() then
            nativeOpened = false
        end
        Wait(0)
    end
end)

AddEventHandler('onResourceStop', function(stopped)
    if stopped == resource or stopped == adapterOwner then
        close()
    end
    if stopped == resource and nativeOpened then
        SetFrontendActive(false)
    end
    if stopped == adapterOwner then
        adapter, adapterOwner = {}, nil
    end
    blocked[stopped] = nil
end)

CreateThread(function()
    Wait(0)
    TriggerEvent('ks_worldmap:ready', resource)
end)
