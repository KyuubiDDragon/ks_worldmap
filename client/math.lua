WorldMapMath = {}
local M = WorldMapMath

function M.finite(value)
    return type(value) == 'number' and value == value and math.abs(value) < math.huge
end

function M.clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

function M.point(value)
    return (type(value) == 'table' or type(value) == 'vector3')
        and M.finite(value.x)
        and M.finite(value.y)
        and M.finite(value.z)
end

function M.orbit(state)
    local yaw, pitch = math.rad(state.yaw), math.rad(state.pitch)
    local flat = math.cos(pitch) * state.distance
    return {
        x = state.x + math.sin(yaw) * flat,
        y = state.y - math.cos(yaw) * flat,
        z = state.z + math.sin(pitch) * state.distance,
    }
end

function M.pan(state, dx, dy, height, fov, bounds)
    local scale = 2.0 * state.distance * math.tan(math.rad(fov / 2.0)) / height
    local yaw = math.rad(state.yaw)
    local forward = dy * scale / math.sin(math.rad(state.pitch))
    state.x = M.clamp(
        state.x - dx * scale * math.cos(yaw) - forward * math.sin(yaw),
        bounds.minX,
        bounds.maxX
    )
    state.y = M.clamp(
        state.y - dx * scale * math.sin(yaw) + forward * math.cos(yaw),
        bounds.minY,
        bounds.maxY
    )
end

-- Same perspective basis as the orbit camera. Used to place a waypoint at a
-- screen position; terrain intersections are resolved asynchronously in main.
function M.ray(state, sx, sy, aspect, fov)
    local yaw, pitch = math.rad(state.yaw), math.rad(state.pitch)
    local spread = math.tan(math.rad(fov / 2.0))
    local right, up = (2.0 * sx - 1.0) * spread * aspect, (1.0 - 2.0 * sy) * spread
    local x = -math.sin(yaw) * math.cos(pitch)
        + right * math.cos(yaw)
        - up * math.sin(yaw) * math.sin(pitch)
    local y = math.cos(yaw) * math.cos(pitch)
        + right * math.sin(yaw)
        + up * math.cos(yaw) * math.sin(pitch)
    local z = -math.sin(pitch) + up * math.cos(pitch)
    local length = math.sqrt(x * x + y * y + z * z)
    return { x = x / length, y = y / length, z = z / length }
end
