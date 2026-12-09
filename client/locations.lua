WorldMapLocations = {}
local entries = {}
local M = WorldMapMath
local categories =
    { location = true, shop = true, service = true, home = true, activity = true, transport = true }
local displays = { [2] = true, [3] = true, [4] = true, [6] = true, [8] = true }

local function owner()
    return GetInvokingResource() or GetCurrentResourceName()
end
local function key(source, id)
    return source .. ':' .. tostring(id)
end
local function text(value, fallback)
    return type(value) == 'string' and value:sub(1, 100) or fallback
end

local function register(source, id, data, blip)
    if
        (type(id) ~= 'string' and type(id) ~= 'number')
        or tostring(id) == ''
        or type(data) ~= 'table'
    then
        return false
    end
    local coords = blip and GetBlipCoords(blip) or data.coords
    if not M.point(coords) then
        return false
    end
    entries[key(source, id)] = {
        owner = source,
        id = key(source, id),
        blip = blip,
        label = text(data.label, 'Ort'),
        category = categories[data.category] and data.category or 'location',
        coords = { x = coords.x, y = coords.y, z = coords.z },
        sprite = blip and GetBlipSprite(blip) or nil,
        color = type(data.color) == 'string' and data.color:match('^#%x%x%x%x%x%x$') and data.color
            or '#ff914d',
    }
    return true
end

exports('RegisterLocation', function(id, data)
    return register(owner(), id, data)
end)
exports('RegisterBlip', function(id, blip, data)
    if not M.finite(blip) or not DoesBlipExist(blip) or GetBlipInfoIdType(blip) ~= 4 then
        return false
    end
    return register(owner(), id, data, blip)
end)
exports('RemoveLocation', function(id)
    entries[key(owner(), id)] = nil
end)

function WorldMapLocations.get()
    local result = {}
    for id, entry in pairs(entries) do
        local visible = true
        local color = entry.color
        if entry.blip then
            local blip = entry.blip
            -- Fail closed for removed/reused handles and moving coordinate
            -- trackers. Registration is only for explicitly approved locations.
            local coords = DoesBlipExist(blip) and GetBlipCoords(blip) or nil
            if
                not M.point(coords)
                or GetBlipInfoIdType(blip) ~= 4
                or GetBlipSprite(blip) ~= entry.sprite
                or math.abs(coords.x - entry.coords.x) > 0.05
                or math.abs(coords.y - entry.coords.y) > 0.05
                or math.abs(coords.z - entry.coords.z) > 0.05
            then
                entries[id], visible = nil, false
            else
                local display = GetBlipInfoIdDisplay(blip)
                visible = GetBlipAlpha(blip) > 0 and (displays[display] or display >= 10)
                local r, g, b = GetHudColour(GetBlipHudColour(blip))
                color = ('#%02x%02x%02x'):format(r, g, b)
            end
        end
        if visible then
            result[#result + 1] = {
                id = id,
                label = entry.label,
                category = entry.category,
                coords = { x = entry.coords.x, y = entry.coords.y, z = entry.coords.z },
                color = color,
            }
        end
    end
    if WorldMapConfig.ShowWaypoint then
        local blip = GetFirstBlipInfoId(8)
        if DoesBlipExist(blip) and GetBlipInfoIdType(blip) == 4 and GetBlipAlpha(blip) > 0 then
            local coords = GetBlipCoords(blip)
            result[#result + 1] = {
                id = '_waypoint',
                label = WorldMapConfig.Language == 'en' and 'Waypoint' or 'Wegpunkt',
                category = 'location',
                coords = { x = coords.x, y = coords.y, z = coords.z },
                color = '#ff914d',
            }
        end
    end
    table.sort(result, function(a, b)
        return a.label < b.label
    end)
    return result
end

AddEventHandler('onResourceStop', function(resource)
    for id, entry in pairs(entries) do
        if entry.owner == resource then
            entries[id] = nil
        end
    end
end)

for index, entry in ipairs(WorldMapConfig.Locations) do
    register(GetCurrentResourceName(), entry.id or index, entry)
end
