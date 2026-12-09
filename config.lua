WorldMapConfig = {
    Enabled = true,
    Command = 'karte',
    -- Escape and P are owned by GTA. ShowPicker applies to the optional OpenMap() API.
    ShowPicker = true,
    DefaultMode = '3d',
    Language = 'de', -- de / en
    Camera = {
        Distance = 750.0,
        MinDistance = 120.0,
        MaxDistance = 4500.0,
        Pitch = 58.0, -- degrees down from the horizon
        MinPitch = 40.0,
        MaxPitch = 85.0,
        Fov = 55.0,
        GroundClearance = 65.0,
        Bounds = { minX = -5500.0, maxX = 8000.0, minY = -7000.0, maxY = 9500.0 },
    },
    ShowWaypoint = true,
    KyuubiSoftIntegration = true, -- optional auto-detection; no dependency
    MarkerRefreshMs = 500,
    ProjectionIntervalMs = 33,
    -- Static public locations only. Never put player/vehicle tracking here.
    -- Existing native location blips can instead be linked through RegisterBlip.
    Locations = {
        -- {id = 'pillbox', label = 'Pillbox Medical', category = 'service',
        --  coords = {x = 307.0, y = -595.0, z = 43.0}, color = '#88c6a0'},
    },
    -- Optional client-side restriction for the server's game modes / UI.
    -- Return false, 'reason' to prevent opening. Access to private locations
    -- must already be checked by the resource that supplies those locations.
    CanOpen = function()
        return true
    end,
}
