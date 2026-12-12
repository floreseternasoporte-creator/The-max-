-- THE MAX | Ciudadela del Eclipse. Script en ServerScriptService.
-- Genera la escena al pulsar Play. Reserva el terreno de este lugar para el mapa.
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local Terrain = Workspace.Terrain

----------------------------------------------------------------------

local CFG = { Seed = 1337, X = 520, Z0 = -840, Z1 = 280, spawnZ = 184 }
local V, CF, A, RGB, M = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB, Enum.Material
local pi = math.pi
local rng = Random.new(CFG.Seed)
local World = Instance.new("Folder")
World.Name = "EpicBattlefield"
Workspace:SetAttribute("BattlefieldReady", false)
World.Parent = Workspace
-- En el lugar .rbxlx se aprovecha la arquitectura ya editable. Con sólo los scripts se genera completa.
local architecture = Workspace:FindFirstChild("Ciudadela_Editable")
local baked = {}
if architecture then
    local proxy = architecture:FindFirstChild("VistaPrevia")
    if proxy then
        proxy:Destroy()
    end
end
local function group(name, persistent)
    local loaded = architecture and architecture:FindFirstChild(name)
    if loaded then
        baked[loaded] = true
        if persistent and loaded:IsA("Model") then
            loaded.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
        end
        loaded.Parent = World
        return loaded
    end
    local f = Instance.new(persistent and "Model" or "Folder")
    f.Name = name
    if persistent then
        f.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
    end
    f.Parent = World
    return f
end
local floors = group("Walkways")
local castle = group("Castle", true)
local sky = group("Sky", true)
local ruins = group("Ruins")
local inlays = group("Inlays")
local props = group("Props")
local fx = group("FX")
local C = {
    Stone = RGB(93, 92, 103),
    StoneDark = RGB(43, 46, 61),
    StoneWarm = RGB(109, 85, 77),
    Iron = RGB(61, 64, 78),
    Blade = RGB(154, 162, 173),
    Banner = RGB(151, 28, 42),
    Glow = RGB(255, 98, 41),
    Ember = RGB(255, 173, 72),
    brass = RGB(193, 140, 77),
    ivory = RGB(173, 162, 139),
    blue = RGB(97, 218, 255),
}
local NSK = NumberSequenceKeypoint.new
local ops = 0
local function P(parent, size, cf, color, material, extra)
    if baked[parent] and not (extra and extra.Transparency == 1) then
        return
    end
    local p = Instance.new("Part")
    p.Anchored = true
    p.CanTouch = false
    if
        parent == props
        or parent == inlays
        or parent == sky
        or (parent:IsA("Model") and parent ~= castle and parent ~= ruins)
    then
        p.CanCollide = false
        p.CanQuery = false
        p.CastShadow = parent ~= sky
    end
    p.Size = size
    p.CFrame = cf
    p.Color = color
    p.Material = material or Enum.Material.Slate
    p.TopSurface = Enum.SurfaceType.Smooth
    p.BottomSurface = Enum.SurfaceType.Smooth
    if extra then
        for k, v in pairs(extra) do
            p[k] = v
        end
    end
    p.Parent = parent
    ops += 1
    if ops % 300 == 0 then
        task.wait()
    end
    return p
end

-- cilindro vertical (eje Y)
local function cyl(parent, radius, height, cf, color, material, extra)
    local e = { Shape = Enum.PartType.Cylinder }
    if extra then
        for k, v in pairs(extra) do
            e[k] = v
        end
    end
    return P(
        parent,
        Vector3.new(height, radius * 2, radius * 2),
        cf * CFrame.Angles(0, 0, math.pi / 2),
        color,
        material,
        e
    )
end

local function shade(c, amt)
    return c:Lerp(Color3.new(0, 0, 0), amt)
end

local function stone(base)
    return shade(base or C.Stone, rng:NextNumber(0, 0.3))
end

local function randRot()
    return CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5))
end

local function light(parent, color, range, brightness, shadows)
    local l = Instance.new("PointLight")
    l.Color = color
    l.Range = math.min(60, range)
    l.Brightness = brightness
    l.Shadows = shadows or false
    l.Parent = parent
    return l
end

local function emitter(parent, props)
    local e = Instance.new("ParticleEmitter")
    for k, v in pairs(props) do
        e[k] = v
    end
    e.Parent = parent
    return e
end

local function zone(parent, cf, size)
    return P(parent, size, cf, Color3.new(0, 0, 0), Enum.Material.SmoothPlastic, {
        Transparency = 1,
        CanCollide = false,
        CanQuery = false,
        CanTouch = false,
        CastShadow = false,
    })
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { Terrain }
local function groundAt(x, z)
    local r = Workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -1000, 0), rayParams)
    if r then
        return r.Position, r.Normal
    end
    return Vector3.new(x, 0, z), Vector3.new(0, 1, 0)
end

-- El perfil de la calzada dirige tanto la malla de terreno como los peldaños.
local floorY, gateY = 8.55, 98.55
local function grade(z)
    local d = math.clamp(-z - 192, 0, 240)
    local flights = math.floor(d / 49.2)
    return floorY + 18 * flights + math.min(d - flights * 49.2, 43.2) * 0.75 / 1.8
end
local function ease(a, b, x)
    local u = math.clamp((x - a) / (b - a), 0, 1)
    return u * u * (3 - 2 * u)
end
local function river(z)
    return 173 + 25 * math.sin((z + 60) / 69) + 9 * math.sin(z / 31)
end
local function channel(x, z)
    return math.max(math.abs(x - river(z)), (z - 196) * 0.6, (-364 - z) * 0.6)
end
local function heightAt(x, z)
    local ax = math.abs(x)
    local d = math.sqrt(x * x + (z + 560) ^ 2)
    local n = math.noise(x / 110, z / 110, 16.8)
    local detail = math.noise(x / 34, z / 34, 7.2)
    local h = 8 + 26 * n + 6 * detail
    -- Anfiteatro, campo de entrenamiento y puente. Transiciones sin paredes verticales.
    local basin = math.sqrt((x + 228) ^ 2 + (z + 100) ^ 2)
    local flat = math.min(ease(101, 152, basin), ease(98, 138, ax) + ease(195, 252, math.abs(z - 22)))
    h = 8 + (h - 8) * math.min(1, flat)
    local arm = math.max(0, math.min(math.abs(z + 92), math.abs(z - 104)) - 13)
    h = 8 + (h - 8) * ease(0, 32, math.max(arm, ax - 268))
    local rim = math.max((ax - 374) / 146, (z - 193) / 87, (-z - 700) / 140, 0)
    h += rim ^ 1.65 * (122 + 65 * n + 35 * detail)
    local mount = 1 - ease(136, 314, d)
    h += (gateY - 0.7 - h) * mount
    if z >= -465 and z <= 207 then
        local blend = 1 - ease(21, math.max(66, 90 + mount * 42), ax)
        local road = grade(z) - 0.55 - math.min(ease(0, 4, -192 - z), ease(0, 5, z + 432)) * 2.2
        h = h + (road - h) * blend
    end
    local c = channel(x, z)
    h = h + (8 - h) * (1 - ease(24, 50, c))
    h -= 14 * (1 - ease(7, 23, c))
    return h
end
-- Secciones de 96x128 studs, ocupación parcial para suavizar los desniveles.
local function terrain()
    for mat, col in pairs({
        [M.Slate] = RGB(79, 79, 89),
        [M.Rock] = RGB(72, 70, 80),
        [M.Mud] = RGB(74, 56, 54),
        [M.Basalt] = RGB(56, 53, 65),
        [M.Ground] = RGB(93, 70, 62),
        [M.Grass] = RGB(99, 83, 61),
    }) do
        Terrain:SetMaterialColor(mat, col)
    end
    Terrain.WaterColor = RGB(103, 23, 39)
    Terrain.WaterTransparency = 0.36
    Terrain.WaterReflectance = 0.45
    Terrain.WaterWaveSize = 0.1
    Terrain.WaterWaveSpeed = 5
    local chunks = 0
    for x0 = -CFG.X, CFG.X - 1, 96 do
        for z0 = CFG.Z0, CFG.Z1 - 1, 128 do
            local nx, nz = math.min(24, (CFG.X - x0) / 4), math.min(32, (CFG.Z1 - z0) / 4)
            local mats, occ = {}, {}
            for ix = 1, nx do
                local x = x0 + 4 * ix - 2
                local mm, oo = {}, {}
                mats[ix], occ[ix] = mm, oo
                for iy = 1, 68 do
                    mm[iy] = table.create(nz, M.Air)
                    oo[iy] = table.create(nz, 0)
                end
                for iz = 1, nz do
                    local z = z0 + 4 * iz - 2
                    local h = math.clamp(heightAt(x, z), -28, 226)
                    local n = math.noise(x / 49, z / 49, 8.7)
                    local top = h > 56 and M.Basalt
                        or n > 0.22 and M.Grass
                        or n < -0.24 and M.Mud
                        or n > 0.02 and M.Ground
                        or M.Slate
                    if
                        math.abs(x) > 44
                        and z < -245
                        and z > -465
                        and math.abs(math.noise(x / 52, z / 90, 2.67)) < 0.026
                        and h > 20
                    then
                        top = M.CrackedLava
                    end
                    local wet = channel(x, z) < 21 and h < 4
                    local v = (h + 40) / 4
                    for iy = 1, math.ceil(v) do
                        mm[iy][iz] = iy < v - 1 and M.Rock or top
                        oo[iy][iz] = math.min(1, v - iy + 1)
                    end
                    if wet then
                        for iy = math.floor(v) + 1, 11 do
                            mm[iy][iz] = M.Water
                            oo[iy][iz] = 1
                        end
                    end
                end
            end
            Terrain:WriteVoxels(Region3.new(V(x0, -40, z0), V(x0 + nx * 4, 232, z0 + nz * 4)), 4, mats, occ)
            chunks += 1
            if chunks % 3 == 0 then
                task.wait()
            end
        end
    end
end

local function chain(parent, a, b, sag, linkLen, width)
    local dist = (b - a).Magnitude
    local n = math.max(2, math.floor(dist / linkLen))
    local function point(i)
        local t = i / n
        return a:Lerp(b, t) - Vector3.new(0, sag * 4 * t * (1 - t), 0)
    end
    for i = 0, n - 1 do
        local p0, p1 = point(i), point(i + 1)
        local len = (p1 - p0).Magnitude
        local cf = CFrame.lookAt((p0 + p1) / 2, p1) * CFrame.Angles(0, 0, (i % 2) * math.pi / 2)
        P(parent, Vector3.new(width, width * 0.45, len * 1.25), cf, shade(C.Iron, 0.3), Enum.Material.Metal)
    end
end

-- Espada clavada (origen local = punta, +Y hacia arriba)
local function sword(parent, cf, s, glowing)
    local m = Instance.new("Model")
    m.Name = "Sword"
    local function part(off, size, color, mat, rotX, shape)
        local c = cf * CFrame.new(0, off * s, 0)
        if rotX then
            c = c * CFrame.Angles(rotX, 0, 0)
        end
        return P(m, size * s, c, color, mat, shape and { Shape = shape } or nil)
    end
    part(0.35, Vector3.new(0.22, 0.5, 0.5), C.Blade, Enum.Material.Metal, math.pi / 4)
    local blade = part(2.55, Vector3.new(0.22, 4.4, 0.7), C.Blade, Enum.Material.Metal)
    blade.Reflectance = 0.25
    local fuller = part(
        2.7,
        Vector3.new(0.26, 3.2, 0.14),
        glowing and C.Glow or shade(C.Blade, 0.45),
        glowing and Enum.Material.Neon or Enum.Material.Metal
    )
    part(4.95, Vector3.new(0.45, 0.4, 2.6), shade(C.Iron, 0.2), Enum.Material.Metal)
    local grip = P(
        m,
        Vector3.new(1.3, 0.4, 0.4) * s,
        cf * CFrame.new(0, 5.8 * s, 0) * CFrame.Angles(0, 0, math.pi / 2),
        Color3.fromRGB(60, 25, 22),
        Enum.Material.Fabric,
        { Shape = Enum.PartType.Cylinder }
    )
    part(6.6, Vector3.new(0.55, 0.55, 0.55), shade(C.Iron, 0.2), Enum.Material.Metal, nil, Enum.PartType.Ball)
    if glowing then
        light(fuller, C.Glow, 14, 1.6)
    end
    m.PrimaryPart = blade
    m.Parent = parent
    return m
end

local function shield(parent, pos, r)
    local g = groundAt(pos.X, pos.Z)
    local tilt = CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5))
    local base = CFrame.new(g.X, g.Y + 0.13, g.Z) * tilt
    cyl(parent, r, 0.4, base, shade(C.Iron, rng:NextNumber(0.1, 0.4)), Enum.Material.Metal)
    cyl(parent, r * 0.35, 0.8, base * CFrame.new(0, 0.2, 0), C.Banner, Enum.Material.Metal)
    cyl(parent, r * 0.12, 1.1, base * CFrame.new(0, 0.3, 0), C.Iron, Enum.Material.Metal)
end

local function brokenSpear(parent, pos)
    local g = groundAt(pos.X, pos.Z)
    local len = rng:NextNumber(6, 13)
    local cf = CFrame.new(g.X, g.Y + 0.08, g.Z)
        * CFrame.Angles(0, rng:NextNumber(0, 6.28), rng:NextNumber(-0.03, 0.03))
    P(parent, Vector3.new(len, 0.35, 0.35), cf, Color3.fromRGB(70, 48, 34), Enum.Material.Wood)
    if rng:NextNumber() < 0.4 then
        P(parent, Vector3.new(1.4, 0.3, 0.6), cf * CFrame.new(len / 2 + 0.7, 0, 0), C.Blade, Enum.Material.Metal)
    end
end

local function banner(parent, baseCF, height, width, clothLen)
    P(
        parent,
        Vector3.new(0.9, height, 0.9),
        baseCF * CFrame.new(0, height / 2 - 1, 0),
        shade(C.Iron, 0.25),
        Enum.Material.Metal
    )
    local top = baseCF * CFrame.new(0, height - 2, 0)
    P(parent, Vector3.new(width + 3, 0.7, 0.7), top, shade(C.Iron, 0.15), Enum.Material.Metal)
    P(
        parent,
        Vector3.new(1.5, 1.5, 1.5),
        top * CFrame.new(0, 1.4, 0),
        shade(C.Iron, 0.15),
        Enum.Material.Metal,
        { Shape = Enum.PartType.Ball }
    )

    local hinge = zone(parent, top * CFrame.new(0, -0.4, 0), Vector3.new(width, 0.5, 0.5))
    local kids = {}
    local strips = 7
    local sw = width / strips
    for i = 0, strips - 1 do
        local len = clothLen * rng:NextNumber(0.62, 1)
        if i == 0 or i == strips - 1 then
            len = len * 0.85
        end
        local col = shade(C.Banner, rng:NextNumber(0, 0.12))
        local cf = hinge.CFrame
            * CFrame.new(-width / 2 + (i + 0.5) * sw, -len / 2, 0)
            * CFrame.Angles(0, 0, rng:NextNumber(-0.04, 0.04))
        table.insert(kids, P(parent, Vector3.new(sw * 1.03, len, 0.25), cf, col, Enum.Material.Fabric))
    end
    -- cruz del emblema
    local ec = Color3.fromRGB(135, 72, 72)
    table.insert(
        kids,
        P(
            parent,
            Vector3.new(0.7, clothLen * 0.45, 0.2),
            hinge.CFrame * CFrame.new(0, -clothLen * 0.4, 0.22),
            ec,
            Enum.Material.Metal
        )
    )
    table.insert(
        kids,
        P(
            parent,
            Vector3.new(width * 0.34, 0.7, 0.2),
            hinge.CFrame * CFrame.new(0, -clothLen * 0.3, 0.22),
            ec,
            Enum.Material.Metal
        )
    )

    for _, k in ipairs(kids) do
        local w = Instance.new("WeldConstraint")
        w.Part0 = hinge
        w.Part1 = k
        w.Parent = k
        k.Anchored = false
        k.CanCollide = false
    end
    local ti = TweenInfo.new(rng:NextNumber(2.2, 3.8), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
    TweenService
        :Create(hinge, ti, {
            CFrame = hinge.CFrame
                * CFrame.Angles(math.rad(rng:NextNumber(4, 8)), math.rad(rng:NextNumber(-6, 6)), 0),
        })
        :Play()
end

local function brazier(parent, pos, scale)
    scale = scale or 1
    cyl(
        parent,
        4.4 * scale,
        3 * scale,
        CFrame.new(pos + Vector3.new(0, 1.5 * scale, 0)),
        stone(C.StoneDark),
        Enum.Material.Cobblestone
    )
    cyl(
        parent,
        2.2 * scale,
        5 * scale,
        CFrame.new(pos + Vector3.new(0, 5.5 * scale, 0)),
        stone(),
        Enum.Material.Slate
    )
    cyl(
        parent,
        4 * scale,
        1.4 * scale,
        CFrame.new(pos + Vector3.new(0, 8.4 * scale, 0)),
        shade(C.Iron, 0.3),
        Enum.Material.Metal
    )
    cyl(parent, 3.6 * scale, 0.35 * scale, CF(pos + V(0, 9.11 * scale, 0)), C.Ember, M.Neon)
    cyl(parent, 2.36 * scale, 0.24 * scale, CF(pos + V(0, 6.96 * scale, 0)), C.brass, M.Metal)
    local f = zone(parent, CFrame.new(pos + Vector3.new(0, 10 * scale, 0)), Vector3.new(4, 2, 4))
    local fire = Instance.new("Fire")
    fire.Size = 15 * scale
    fire.Heat = 14
    fire.Color = Color3.fromRGB(255, 120, 30)
    fire.SecondaryColor = Color3.fromRGB(200, 20, 10)
    fire.Parent = f
    local smoke = Instance.new("Smoke")
    smoke.Size = 10 * scale
    smoke.Opacity = 0.45
    smoke.RiseVelocity = 7
    smoke.Color = Color3.fromRGB(40, 32, 32)
    smoke.Parent = f
    light(f, C.Ember, 32 * scale, 2.2)
    emitter(f, {
        Texture = "rbxasset://textures/particles/sparkles_main.dds",
        Color = ColorSequence.new(C.Ember, Color3.fromRGB(255, 40, 10)),
        LightEmission = 1,
        LightInfluence = 0,
        Size = NumberSequence.new({ NSK(0, 0.5), NSK(1, 0) }),
        Lifetime = NumberRange.new(2, 5),
        Speed = NumberRange.new(6, 16),
        Rate = 5,
        SpreadAngle = Vector2.new(25, 25),
        EmissionDirection = Enum.NormalId.Top,
        Acceleration = Vector3.new(4, 4, 0),
    })
end

----------------------------------------------------------------------
local decor = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
local function rod(parent, a, b, width, depth, color, mat)
    local length = (b - a).Magnitude
    local ref = math.abs((b - a).Unit.Y) > 0.98 and Vector3.xAxis or Vector3.yAxis
    return P(parent, V(width, depth, length + 0.04), CFrame.lookAt((a + b) * 0.5, b, ref), color, mat, decor)
end
local function trimRing(parent, cf, r, n, width, thick, color, mat, skip)
    local len = 2 * r * math.tan(pi / n)
    for i = 0, n - 1 do
        if not skip or not skip(i) then
            P(parent, V(len + 0.025, thick, width), cf * A(0, i * 2 * pi / n, 0) * CF(0, 0, r), color, mat, decor)
        end
    end
end
local function paving(center, r)
    local cf = CF(center)
    cyl(floors, r, 3, cf * CF(0, -1.5, 0), C.StoneDark, M.Basalt)
    cyl(floors, r - 2, 1, cf * CF(0, -0.46, 0), RGB(97, 93, 97), M.Cobblestone)
    cyl(floors, r * 0.74, 0.8, cf * CF(0, -0.32, 0), RGB(73, 74, 86), M.Slate)
    for i, v in ipairs({ 0.21, 0.72, 0.785, 0.953 }) do
        trimRing(
            inlays,
            cf * CF(0, 0.106, 0),
            r * v,
            i == 1 and 32 or 64,
            i == 3 and 0.24 or 0.5,
            0.055,
            C.brass,
            M.Metal
        )
    end
    for i = 0, 15 do
        local axis = cf * A(0, i * pi / 8, 0)
        if i % 2 == 0 then
            local point = i % 4 == 0 and 0.69 or 0.51
            for _, s in ipairs({ -1, 1 }) do
                local side = axis * V(s * r * 0.075, 0.117, r * 0.29)
                rod(inlays, axis * V(0, 0.117, 0.16 * r), side, 0.33, 0.055, C.ivory, M.Metal)
                rod(inlays, side, axis * V(0, 0.117, r * point), 0.39, 0.055, C.brass, M.Metal)
            end
        end
        P(
            inlays,
            V(0.53, 0.06, r * 0.095),
            axis * CF(0, 0.117, r * 0.865),
            i % 4 == 0 and C.blue or C.brass,
            i % 4 == 0 and M.Neon or M.Metal
        )
    end
    cyl(inlays, r * 0.12, 0.12, cf * CF(0, 0.107, 0), C.StoneDark, M.Basalt)
    P(inlays, V(r * 0.096, 0.05, r * 0.096), cf * CF(0, 0.18, 0) * A(0, pi / 4, 0), C.brass, M.Metal)
    P(inlays, V(r * 0.06, 0.05, r * 0.06), cf * CF(0, 0.21, 0) * A(0, pi / 4, 0), C.blue, M.Neon)
end
local function avenue()
    -- Plataformas del acceso y de la plaza central.
    paving(V(0, floorY, 104), 76)
    paving(V(0, floorY, -92), 46)
    local function path(a, b)
        local n = math.ceil((b - a) / 9)
        local dz = (b - a) / n
        for i = 0, n - 1 do
            local z = a + (i + 0.5) * dz
            for k = -1, 1 do
                P(floors, V(9.98, 2, dz), CF(k * 10, floorY - 0.985, z), stone(RGB(105, 100, 99)), M.Slate)
            end
        end
        for _, s in ipairs({ -1, 1 }) do
            P(floors, V(2.5, 2, b - a), CF(s * 16.25, floorY - 0.93, (a + b) / 2), C.StoneDark, M.Basalt)
            P(inlays, V(0.22, 0.06, b - a), CF(s * 15.45, floorY + 0.1, (a + b) / 2), C.brass, M.Metal)
        end
    end
    path(178, 205)
    path(-48, 30)
    path(-192, -136)
    for _, z in ipairs({ 104, -92 }) do
        local start = z == 104 and 75 or 45
        for _, s in ipairs({ -1, 1 }) do
            local stop = s > 0 and 266 or 228
            -- El tablero continúa por encima del río. Pilas hasta el lecho, sin tapar el cauce.
            P(floors, V(stop - start, 2.4, 18), CF(s * (stop + start) / 2, floorY - 1.23, z), C.Stone, M.Cobblestone)
            for _, k in ipairs({ -1, 1 }) do
                P(
                    floors,
                    V(stop - start, 2.8, 1.8),
                    CF(s * (stop + start) / 2, floorY - 1.2, z + k * 9.9),
                    C.StoneDark,
                    M.Slate
                )
            end
        end
        local rx = river(z)
        for _, k in ipairs({ -1, 1 }) do
            local x = rx + k * 19
            P(floors, V(5, 18, 21), CF(x, floorY - 10, z), C.StoneDark, M.Basalt)
        end
        for _, s in ipairs({ -1, 1 }) do
            for j = -2, 2 do
                P(floors, V(1.6, 4, 1.6), CF(rx + 10 * j, floorY + 1.7, z + s * 9.9), C.Stone, M.Slate)
            end
            P(floors, V(42, 0.7, 1.55), CF(rx, floorY + 3.9, z + s * 9.9), C.brass, M.Metal)
            for _, k in ipairs({ -1, 1 }) do
                local base = V(rx + k * 28, floorY, z + s * 12.6)
                cyl(floors, 2.9, 10, CF(base - V(0, 5, 0)), C.StoneDark, M.Basalt)
                brazier(props, base, 0.62)
            end
        end
    end
    for _, z in ipairs({ 190, 147, 65, 12, -43, -139, -180 }) do
        local x = ({ [190] = 24, [147] = 69, [65] = 72, [12] = 24, [-43] = 28, [-139] = 28, [-180] = 25 })[z]
        for _, s in ipairs({ -1, 1 }) do
            local g = groundAt(x * s, z)
            brazier(props, g, 0.82)
            if z == 190 or z == 65 or z == -180 then
                banner(props, CF((x + 6) * s, g.Y - 0.3, z - 2) * A(0, -s * 0.27, 0), 29, 8.5, 16)
            end
        end
    end
    local z, y = -192, floorY
    for flight = 1, 5 do
        for i = 1, 24 do
            y += 0.75
            local depth = (i == 24 and flight < 5) and 7.8 or 1.8
            P(floors, V(34, 6, depth), CF(0, y - 3, z - depth / 2), i % 4 == 0 and C.StoneWarm or C.Stone, M.Slate)
            z -= depth
        end
        for _, s in ipairs({ -1, 1 }) do
            local slope = math.atan2(18, 43.2)
            local at = CF(s * 18.2, y - 9, z + (flight < 5 and 6 or 0) + 21.6) * A(slope, 0, 0)
            P(floors, V(2.4, 10, 47.25), at * CF(0, -3.25, 0), C.StoneDark, M.Basalt)
            P(inlays, V(2.55, 0.35, 46.8), at * CF(0, 1.89, 0), C.brass, M.Metal)
            local base = V(18.2 * s, y, z + (flight < 5 and 3 or 0))
            P(floors, V(5.2, 12, 6.4), CF(base - V(0, 4, 0)), C.StoneDark, M.Cobblestone)
            brazier(props, base + V(0, 2, 0), 0.58)
        end
    end
    -- El patio y la escalinata comparten el mismo nivel final.
    P(floors, V(82, 7, 18), CF(0, gateY - 3.5, -441), C.Stone, M.Cobblestone)
    cyl(floors, 110, 7, CF(0, gateY - 3.5, -560), C.Stone, M.Cobblestone)
    P(floors, V(36, 5, 35), CF(0, gateY - 2.55, -463), C.StoneDark, M.Slate)
end

-- Portal ojival de dos centros. Cada segmento comparte los extremos de sus vecinos.
local function lancet(parent, base, w, h, thickness, depth, color, mat)
    for _, side in ipairs({ -1, 1 }) do
        local prev = base * V(w * side, 0, 0)
        for i = 1, 9 do
            local t = i / 9
            local b = base * V(w * side * (1 - t * t), h * (1.34 * t - 0.34 * t * t), 0)
            local diff = b - prev
            local p = base:PointToObjectSpace((b + prev) * 0.5)
            local d = base:VectorToObjectSpace(diff)
            P(
                parent,
                V(thickness, diff.Magnitude + thickness * 0.18, depth),
                base * CF(p) * A(0, 0, -math.atan2(d.X, d.Y)),
                color,
                mat,
                decor
            )
            prev = b
        end
    end
end
-- Dos cuchillas de cubierta a dos aguas, cruzadas, con pináculo de bronce.
local function gable(base, width, depth, h, color)
    if baked[castle] then
        return
    end
    for _, s in ipairs({ -1, 1 }) do
        local p = Instance.new("WedgePart")
        p.Name = "Faldón"
        p.Size = V(depth, h, width * 0.5)
        p.CFrame = base * CF(s * width * 0.25, h / 2, 0) * A(0, -s * pi / 2, 0)
        p.Material = M.Slate
        p.Color = color
        p.Anchored = true
        p.CanTouch = false
        p.Parent = castle
    end
end
local function pinnacle(pos, r, h)
    gable(CF(pos), r * 2, r * 0.62, h, C.StoneDark)
    gable(CF(pos) * A(0, pi / 2, 0), r * 2, r * 0.62, h, RGB(53, 53, 71))
    cyl(castle, 0.42, h * 0.26, CF(pos + V(0, h, 0)), C.brass, M.Metal, decor)
    P(castle, V(1.55, 1.55, 1.55), CF(pos + V(0, h * 1.08, 0)) * A(0, 0, pi / 4), C.Ember, M.Neon, decor)
end
local function tower(x, z, r, h, roof, detail)
    local at = CF(x, gateY, z)
    cyl(castle, r + 2, 7, at * CF(0, 3, 0), C.StoneDark, M.Basalt)
    cyl(castle, r, h, at * CF(0, h * 0.5, 0), stone(C.Stone), M.Cobblestone)
    for _, y in ipairs({ h * 0.47, h - 4, h }) do
        cyl(castle, r + 1.35, 2.2, at * CF(0, y, 0), C.StoneDark, M.Slate)
    end
    cyl(castle, r + 1.42, 0.52, at * CF(0, h - 2, 0), C.brass, M.Metal, decor)
    for k = 0, 7 do
        local side = at * A(0, k * pi / 4, 0)
        if k % 2 == 1 then
            P(castle, V(2, h - 5, 2.7), side * CF(0, h / 2, r - 0.4), C.StoneDark, M.Slate)
            if detail then
                pinnacle(side * V(0, h + 1, r), 1.6, 15)
            end
        else
            for _, y in ipairs({ 0.31, 0.65, 0.83 }) do
                local win = side * CF(0, h * y, r)
                P(castle, V(3.4, 11, 0.72), win, C.StoneDark, M.Basalt, decor)
                for _, s in ipairs({ -1, 1 }) do
                    P(
                        castle,
                        V(0.77, 8, 0.16),
                        win * CF(s * 0.73, 0.25, 0.4),
                        y == 0.31 and C.Glow or C.Ember,
                        M.Neon,
                        decor
                    )
                end
                P(castle, V(4.3, 1, 1.6), win * CF(0, -5.4, 0.2), C.StoneDark, M.Slate, decor)
            end
        end
    end
    pinnacle(at * V(0, h + 1, 0), r + 1, h * roof)
end
local function fortress()
    local y = gateY
    -- Muralla exterior con abertura al sur y un par de torres en ambas jambas.
    local r, n = 98, 32
    local w = 2 * r * math.tan(pi / n)
    for k = 2, n - 2 do
        local side = CF(0, y, -560) * A(0, k * 2 * pi / n, 0) * CF(0, 0, r)
        P(castle, V(w + 1, 35, 8), side * CF(0, 17, 0), stone(C.Stone), M.Cobblestone)
        P(castle, V(w + 1.3, 2.2, 10), side * CF(0, 34, 0), C.StoneDark, M.Slate)
        for i = -1, 1 do
            P(castle, V(3.65, 4, 8.2), side * CF(i * w / 3, 37, 0), C.Stone, M.Slate)
        end
        if k % 5 == 0 then
            local p = side.Position
            tower(p.X, p.Z, 9, 66, 0.63, false)
        end
    end
    local gate = CF(0, y, -464)
    for _, s in ipairs({ -1, 1 }) do
        tower(s * 27, -464, 12, 83, 0.7, true)
        P(castle, V(5, 37, 11), gate * CF(s * 15.6, 18.5, 0), C.StoneDark, M.Basalt)
        P(castle, V(0.75, 37, 1.2), gate * CF(s * 13.35, 18.5, 5.6), C.Ember, M.Neon, decor)
        banner(props, gate * CF(s * 40, 0, 6), 49, 10, 26)
        tower(s * 59, -542, 11, 118, 0.66, false)
        tower(s * 35, -575, 13, 157, 0.60, true)
        for k = 0, 2 do
            local x = s * (49 + k * 8)
            local z = -525 - k * 14
            local h = 52 + k * 10
            P(castle, V(6, h, 7), CF(x, y + h / 2, z), C.StoneDark, M.Slate)
            rod(castle, V(x, y + h - 1, z), V(25 * s, y + 89 + k * 6, z - 10), 4, 5, C.Stone, M.Cobblestone)
            pinnacle(V(x, y + h, z), 3.6, 20)
        end
    end
    local arch = gate * CF(0, 37, 0)
    lancet(castle, arch, 15.5, 24, 5, 11, C.StoneDark, M.Basalt)
    lancet(castle, arch * CF(0, 0, 5.6), 13.35, 21.3, 0.78, 1.2, C.Ember, M.Neon)
    P(castle, V(4.5, 4.5, 12), gate * CF(0, 61, 0) * A(0, 0, pi / 4), C.brass, M.Metal, decor)
    local hearth = zone(castle, gate * CF(0, 14, 0), V(18, 1, 5))
    light(hearth, C.Glow, 48, 3)
    emitter(
        hearth,
        {
            Texture = "rbxasset://textures/particles/sparkles_main.dds",
            Color = ColorSequence.new(C.Ember, C.Glow),
            LightEmission = 1,
            Rate = 18,
            Lifetime = NumberRange.new(1, 3),
            Speed = NumberRange.new(5, 12),
            Size = NumberSequence.new(0.65, 0),
        }
    )
    -- Gran salón, rosetón solar y contrafuertes sobre el zócalo.
    local hall = CF(0, y, -553)
    P(castle, V(79, 72, 54), hall * CF(0, 36, 0), C.Stone, M.Cobblestone)
    P(castle, V(82, 3, 57), hall * CF(0, 71, 0), C.StoneDark, M.Basalt)
    gable(hall * CF(0, 72.5, 0), 82, 57, 52, C.StoneDark)
    P(castle, V(45, 121, 32), hall * CF(0, 60.5, -9), C.Stone, M.Slate)
    for i = -3, 3 do
        local x = i * 11
        local base = hall * CF(x, 0, 27.3)
        P(castle, V(2, 74, 3.2), base * CF(0, 37, 0), C.StoneDark, M.Slate)
        if math.abs(i) >= 2 then
            for _, s in ipairs({ -1, 1 }) do
                P(castle, V(1.7, 40, 0.65), base * CF(3.3 * s, 40, 0), C.Glow, M.Neon, decor)
            end
        end
        pinnacle(base * V(0, 74, 0), 2.2, 23 - math.abs(i) * 2)
    end
    local rose = hall * CF(0, 49, 29.4) * A(pi / 2, 0, 0)
    cyl(castle, 14, 2.4, rose, C.StoneDark, M.Basalt, decor)
    cyl(castle, 12, 2.6, rose, C.Glow, M.Neon, decor)
    trimRing(castle, rose * CF(0, 1.5, 0), 8, 24, 1, 0.7, C.brass, M.Metal)
    for i = 0, 7 do
        P(castle, V(0.82, 1, 24), rose * A(0, i * pi / 8, 0) * CF(0, 1.7, 0), C.StoneDark, M.Metal, decor)
    end
    cyl(castle, 3.6, 1, rose * CF(0, 2, 0), C.Ember, M.Neon, decor)
    tower(0, -578, 18, 193, 0.55, true)
    for _, s in ipairs({ -1, 1 }) do
        brazier(props, V(s * 12, y, -507), 1.1)
    end
end

-- Los vanos se construyen entre dos soportes reales. Se omiten arcos completos cuando hay derrumbe.
local function arcade(points, spring, breaks)
    local built = {}
    for i, p in ipairs(points) do
        local g = groundAt(p.X, p.Z)
        local half = breaks[i] or g.Y > spring - 9
        local h = half and 9 or spring - g.Y
        local c = CF(g)
        P(ruins, V(6, h + 6, 6), c * CF(0, (h - 6) / 2, 0), stone(), M.Cobblestone)
        P(ruins, V(9, 7, 9), c * CF(0, -0.5, 0), C.StoneDark, M.Basalt)
        P(ruins, V(8.8, 2.4, 8.8), c * CF(0, h - 0.7, 0), C.StoneDark, M.Slate)
        P(ruins, V(7, 0.55, 7), c * CF(0, h - 2.3, 0), C.brass, M.Metal, decor)
        built[i] = not half
    end
    for i = 1, #points - 1 do
        if built[i] and built[i + 1] then
            local a, b = points[i], points[i + 1]
            local axis = (b - a).Unit
            local half = (b - a).Magnitude / 2
            local mid = (a + b) * 0.5 + V(0, spring, 0)
            local cf = CFrame.fromMatrix(mid, axis, Vector3.yAxis)
            lancet(ruins, cf, half, half * 1.25, 3.5, 5.5, C.Stone, M.Cobblestone)
            P(ruins, V(half * 2 + 0.2, 3, 6), cf * CF(0, half * 1.25 + 2, 0), C.StoneDark, M.Slate)
            P(ruins, V(3.2, 4, 7), cf * CF(0, half * 1.25, 0), C.brass, M.Metal, decor)
        end
    end
end
local function shrine(x, z)
    local at = CF(x, floorY, z)
    -- Remates de los senderos laterales.
    cyl(floors, 15, 3, at * CF(0, -1.39, 0), C.StoneDark, M.Basalt)
    cyl(floors, 11, 3, at * CF(0, -0.76, 0), C.Stone, M.Slate)
    cyl(floors, 5, 4, at * CF(0, 2.5, 0), C.StoneDark, M.Cobblestone)
    cyl(floors, 5.35, 0.5, at * CF(0, 4.41, 0), C.brass, M.Metal)
    local face = at * CF(0, 11.5, 0) * A(0, pi / 4, 0)
    for _, s in ipairs({ -1, 1 }) do
        for _, dir in ipairs({ -1, 1 }) do
            local endPt = face * V(s * 4, 0, 0)
            rod(inlays, face * V(0, 7 * dir, 0), endPt, 0.77, 0.77, C.brass, M.Metal)
            rod(inlays, face * V(0, 7 * dir, 0), face * V(0, 0, 4 * s), 0.77, 0.77, C.brass, M.Metal)
        end
    end
    P(inlays, V(2.85, 2.85, 2.85), face * A(pi / 4, 0, pi / 4), C.blue, M.Neon, decor)
    light(zone(fx, face, V(1, 1, 1)), C.blue, 22, 2.8)
end
local function sideRuins()
    shrine(257, -92)
    shrine(257, 104)
    shrine(-218, 104)
    local points = {}
    for i = 1, 17 do
        local angle = i * pi / 9
        table.insert(points, V(-228 + math.cos(angle) * 85, 0, -100 + math.sin(angle) * 85))
    end
    arcade(points, 38, { [4] = true, [11] = true, [15] = true })
    paving(V(-228, floorY + 0.025, -100), 47)
    for _, s in ipairs({ -1, 1 }) do
        local row = {}
        for i = 0, 8 do
            table.insert(row, V(s * (64 + 30 * i), 0, -287))
        end
        arcade(row, 66, { [s == 1 and 3 or 6] = true })
        for i = 0, 3 do
            local x, z = s * (94 + 12 * i), 12 - 61 * i
            local g = groundAt(x, z)
            local h = ({ 18, 26, 32, 24 })[i + 1]
            cyl(ruins, 4, 8, CF(g - V(0, 1, 0)), C.StoneDark, M.Slate)
            cyl(ruins, 2.6, h, CF(g + V(0, h / 2, 0)), C.Stone, M.Limestone)
            cyl(ruins, 3.4, 1.4, CF(g + V(0, h, 0)), C.brass, M.Metal)
        end
    end
    for _, spec in ipairs({ { 306, 24, 14, 47 }, { 310, -161, 20, 89 }, { -341, 60, 19, 54 }, { -306, -354, 21, 92 } }) do
        local x, z, r, h = table.unpack(spec)
        for i = 0, 15 do
            local a = pi * i / 8
            local g = groundAt(x + r * math.sin(a), z + r * math.cos(a))
            local length = h * (0.74 + 0.21 * math.sin(a) + rng:NextNumber(-0.08, 0.08))
            if i > 1 and i < 15 then
                local cf = CF(g) * A(0, a, 0)
                P(
                    ruins,
                    V(2 * (r + 1.9) * math.tan(pi / 16), length + 5, 4),
                    cf * CF(0, (length - 5) / 2, 0),
                    stone(),
                    M.Cobblestone
                )
                P(ruins, V(2 * r * math.tan(pi / 16), 2, 5), cf * CF(0, length, 0), C.StoneDark, M.Slate)
            end
        end
    end
end

local function buildAtmosphereFX(parent)
    for gx = -360, 360, 240 do
        for gz = -700, 160, 240 do
            local fog = zone(parent, CFrame.new(gx, heightAt(gx, gz) + 6, gz), Vector3.new(260, 14, 260))
            emitter(fog, {
                Texture = "rbxasset://textures/particles/smoke_main.dds",
                Color = ColorSequence.new(Color3.fromRGB(120, 78, 80), Color3.fromRGB(70, 40, 44)),
                LightEmission = 0.05,
                LightInfluence = 0.7,
                Size = NumberSequence.new({ NSK(0, 40), NSK(1, 80) }),
                Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.3, 0.82), NSK(0.7, 0.86), NSK(1, 1) }),
                Lifetime = NumberRange.new(14, 22),
                Speed = NumberRange.new(1, 3),
                Rate = 1.6,
                RotSpeed = NumberRange.new(-6, 6),
                SpreadAngle = Vector2.new(180, 180),
                Shape = Enum.ParticleEmitterShape.Box,
                ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
            })
        end
    end
    for gx = -300, 300, 200 do
        for gz = -640, 160, 200 do
            local e = zone(parent, CFrame.new(gx, heightAt(gx, gz) + 28, gz), Vector3.new(220, 50, 220))
            emitter(e, {
                Texture = "rbxasset://textures/particles/sparkles_main.dds",
                Color = ColorSequence.new(C.Ember, Color3.fromRGB(255, 40, 10)),
                LightEmission = 1,
                LightInfluence = 0,
                Size = NumberSequence.new({ NSK(0, 0.45), NSK(1, 0) }),
                Transparency = NumberSequence.new({ NSK(0, 0), NSK(0.8, 0.2), NSK(1, 1) }),
                Lifetime = NumberRange.new(6, 12),
                Speed = NumberRange.new(2, 8),
                Rate = 3,
                SpreadAngle = Vector2.new(60, 60),
                Acceleration = Vector3.new(7, 5, 2),
                RotSpeed = NumberRange.new(-90, 90),
                EmissionDirection = Enum.NormalId.Top,
                Shape = Enum.ParticleEmitterShape.Box,
                ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
            })
            emitter(e, {
                Texture = "rbxasset://textures/particles/smoke_main.dds",
                Color = ColorSequence.new(Color3.fromRGB(90, 85, 88)),
                LightInfluence = 1,
                Size = NumberSequence.new(0.5),
                Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.2, 0.3), NSK(0.9, 0.4), NSK(1, 1) }),
                Lifetime = NumberRange.new(8, 14),
                Speed = NumberRange.new(0, 2),
                Rate = 3,
                Acceleration = Vector3.new(5, -3, 1),
                Shape = Enum.ParticleEmitterShape.Box,
                ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
            })
        end
    end
end

----------------------------------------------------------------------
local WOOD_DARK = Color3.fromRGB(36, 27, 25)

local function deadTree(parent, pos, height)
    local seg = 6
    local cur = CFrame.new(pos - Vector3.new(0, 1.5, 0))
        * CFrame.Angles(rng:NextNumber(-0.12, 0.12), rng:NextNumber(0, 6.28), rng:NextNumber(-0.12, 0.12))
    local r = height * 0.06 + 0.8
    for i = 1, seg do
        local h = height / seg
        local rr = r * (1 - (i - 1) / seg * 0.7)
        cyl(
            parent,
            rr,
            h + 0.4,
            cur * CFrame.new(0, h / 2, 0),
            shade(WOOD_DARK, rng:NextNumber(0, 0.3)),
            Enum.Material.Wood
        )
        if i >= 3 then
            for _ = 1, 2 do
                local dir = CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
                    * CFrame.Angles(0, 0, rng:NextNumber(0.6, 1.2))
                local bcf = cur * CFrame.new(0, h * 0.7, 0) * dir
                local bl = height * rng:NextNumber(0.25, 0.45)
                cyl(parent, rr * 0.45, bl, bcf * CFrame.new(0, bl / 2, 0), WOOD_DARK, Enum.Material.Wood)
                local tcf = bcf * CFrame.new(0, bl, 0) * CFrame.Angles(0, 0, rng:NextNumber(-0.7, 0.7))
                cyl(parent, rr * 0.22, bl * 0.6, tcf * CFrame.new(0, bl * 0.3, 0), WOOD_DARK, Enum.Material.Wood)
            end
        end
        cur = cur * CFrame.new(0, h, 0) * CFrame.Angles(rng:NextNumber(-0.14, 0.14), 0, rng:NextNumber(-0.14, 0.14))
    end
end

local function outskirts()
    local reserved = {}
    local function clear(x, z, m)
        if
            (math.abs(x) - 257) ^ 2 + math.min((z + 92) ^ 2, (z - 104) ^ 2) < (m + 20) ^ 2
            or math.abs(x) < (z > 15 and 86 or 53) + m
            or math.abs(z + 92) < 16 + m
            or math.abs(z - 104) < 16 + m
            or math.abs(z + 287) < 10 + m
            or channel(x, z) < 27 + m
            or (x + 228) ^ 2 + (z + 100) ^ 2 < (99 + m) ^ 2
            or x * x + (z + 560) ^ 2 < (150 + m) ^ 2
        then
            return false
        end
        for _, p in ipairs(reserved) do
            if (x - p[1]) ^ 2 + (z - p[2]) ^ 2 < (p[3] + m) ^ 2 then
                return false
            end
        end
        return true
    end
    for _, spec in ipairs({ { 306, 24, 24 }, { 310, -161, 30 }, { -341, 60, 29 }, { -306, -354, 30 } }) do
        table.insert(reserved, spec)
    end
    for _, s in ipairs({ -1, 1 }) do
        for i = 0, 3 do
            table.insert(reserved, { s * (94 + 12 * i), 12 - 61 * i, 6 })
        end
    end
    local function scatter(count, margin, maxX, build)
        for i = 1, count do
            for _ = 1, 26 do
                local x, z = rng:NextNumber(-maxX, maxX), rng:NextNumber(-396, 170)
                if clear(x, z, margin) then
                    local g, n = groundAt(x, z)
                    if n.Y > 0.87 then
                        table.insert(reserved, { x, z, margin })
                        build(g, i)
                        break
                    end
                end
            end
        end
    end
    scatter(17, 11, 363, function(g)
        deadTree(props, g, rng:NextNumber(19, 37))
    end)
    scatter(11, 7, 305, function(g)
        banner(props, CF(g) * A(0, rng:NextNumber(-0.8, 0.8), 0), 28, 9, 18)
    end)
    scatter(53, 2, 330, function(g, i)
        local s = i % 9 == 0 and 1.8 or 1
        sword(props, CF(g - V(0, 1.4 * s, 0)) * randRot(), s, i % 10 == 0)
    end)
    scatter(26, 3, 300, function(g)
        shield(props, g, 1.9)
    end)
    scatter(25, 6, 314, function(g)
        brokenSpear(props, g)
    end)
    scatter(68, 5, 325, function(g)
        for i = 1, 4 do
            local p = groundAt(g.X + rng:NextNumber(-3, 3), g.Z + rng:NextNumber(-3, 3))
            local s = rng:NextNumber(0.8, 4.1)
            P(props, V(s * 1.35, s * 0.62, s), CF(p) * randRot(), stone(), i % 2 == 0 and M.Basalt or M.Rock)
        end
    end)
end
-- Eclipse al fondo, detrás de la aguja. El disco y la corona no participan en la física.
local function eclipse()
    local pivot = CF(0, 496, -789) * A(math.rad(115), 0, 0)
    cyl(sky, 103, 6, pivot, C.Ember, M.Neon)
    cyl(sky, 98, 8, pivot, C.StoneDark, M.Basalt)
    trimRing(sky, pivot, 111, 80, 1.35, 2, C.Glow, M.Neon)
    for i = 1, 3 do
        local f = zone(sky, pivot, V(258 + i * 45, 4, 258 + i * 45))
        emitter(
            f,
            {
                Texture = "rbxasset://textures/particles/smoke_main.dds",
                LightEmission = 0.52,
                LightInfluence = 0.15,
                Color = ColorSequence.new(C.Glow, RGB(107, 38, 52)),
                Size = NumberSequence.new(50, 110),
                Rate = 3,
                Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.35, 0.69), NSK(1, 1) }),
                Rotation = NumberRange.new(0, 360),
                RotSpeed = NumberRange.new(-11, -7),
                Speed = NumberRange.new(1, 3),
                Lifetime = NumberRange.new(9, 14),
                Shape = Enum.ParticleEmitterShape.Disc,
                ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
            }
        )
    end
    for _, s in ipairs({ -1, 1 }) do
        for i = 1, 4 do
            local origin = V(s * (114 + 48 * i), 177 + i * 31 + 18 * s, -488 - i * 23)
            local size = ({ 33, 20, 45, 18 })[i]
            P(sky, V(size, size * 0.76, size), CF(origin) * randRot(), C.StoneDark, M.Basalt)
            for j = 1, 6 do
                local a = j * pi / 3
                local off = V(math.sin(a) * 0.36, -0.22, math.cos(a) * 0.36) * size
                P(
                    sky,
                    V(0.42 * size, size * rng:NextNumber(0.55, 1.38), size * 0.37),
                    CF(origin + off) * randRot(),
                    stone(),
                    M.Slate
                )
            end
            chain(sky, origin, V(s * 59, gateY + 109, -542), 19 + 8 * i, 7.5, 3)
            for _ = 1, 5 do
                local p = origin + V(rng:NextNumber(-22, 22), rng:NextNumber(-57, -19), rng:NextNumber(-26, 26))
                P(sky, V(4, 6, 5) * rng:NextNumber(0.48, 1.5), CF(p) * randRot(), C.StoneDark, M.Basalt)
            end
        end
    end
end
local function lighting()
    Lighting.ClockTime = 17.55
    Lighting.GeographicLatitude = 16
    Lighting.GlobalShadows = true
    Lighting.ShadowSoftness = 0.26
    Lighting.EnvironmentDiffuseScale = 0.58
    Lighting.EnvironmentSpecularScale = 0.83
    Lighting.Brightness = 2.25
    Lighting.Ambient = RGB(65, 66, 87)
    Lighting.OutdoorAmbient = RGB(116, 109, 125)
    Lighting.ColorShift_Top = RGB(255, 172, 121)
    Lighting.ExposureCompensation = 0.05
    local function configure(parent, class, values)
        local o = parent:FindFirstChildOfClass(class) or Instance.new(class)
        for k, v in pairs(values) do
            o[k] = v
        end
        o.Parent = parent
    end
    configure(
        Lighting,
        "Atmosphere",
        { Density = 0.262, Offset = 0.18, Color = RGB(211, 181, 175), Decay = RGB(121, 86, 104), Glare = 0.34, Haze = 1.65 }
    )
    configure(Lighting, "SunRaysEffect", { Intensity = 0.056, Spread = 0.76 })
    configure(Lighting, "BloomEffect", { Intensity = 0.45, Size = 29, Threshold = 1.15 })
    configure(Terrain, "Clouds", { Cover = 0.67, Density = 0.64, Color = RGB(122, 115, 135) })
    local cc = Instance.new("ColorCorrectionEffect")
    cc.Name = "BattleColor"
    cc.Contrast = 0.09
    cc.Saturation = -0.05
    cc.Parent = Lighting
end
local loadingGuis, loadingDone = {}, false

local function makeLoadingGui(plr)
    pcall(function()
        local pg = plr:WaitForChild("PlayerGui", 10)
        if not pg or loadingDone then
            return
        end
        local g = Instance.new("ScreenGui")
        g.Name = "BattlefieldLoading"
        g.ResetOnSpawn = false
        g.IgnoreGuiInset = true
        g.DisplayOrder = 1000
        local f = Instance.new("Frame")
        f.Size = UDim2.fromScale(1, 1)
        f.BackgroundColor3 = Color3.fromRGB(8, 2, 3)
        f.BorderSizePixel = 0
        f.Parent = g
        local title = Instance.new("TextLabel")
        title.Size = UDim2.fromScale(1, 0.12)
        title.Position = UDim2.fromScale(0, 0.4)
        title.BackgroundTransparency = 1
        title.Font = Enum.Font.Antique
        title.Text = "CIUDADELA DEL ECLIPSE"
        title.TextScaled = true
        title.TextColor3 = Color3.fromRGB(241, 191, 120)
        title.Parent = f
        local status = Instance.new("TextLabel")
        status.Size = UDim2.fromScale(1, 0.05)
        status.Position = UDim2.fromScale(0, 0.54)
        status.BackgroundTransparency = 1
        status.Font = Enum.Font.Gotham
        status.Text = "Preparando el mundo..."
        status.TextScaled = true
        status.TextColor3 = Color3.fromRGB(200, 170, 165)
        status.Parent = f
        g.Parent = pg
        loadingGuis[plr] = { gui = g, frame = f, status = status, labels = { title, status } }
    end)
end

local setStatus = function(text)
    for _, e in pairs(loadingGuis) do
        if e.status and e.status.Parent then
            e.status.Text = text
        end
    end
end

local function startLoading()
    for _, plr in ipairs(Players:GetPlayers()) do
        task.spawn(makeLoadingGui, plr)
    end
    Players.PlayerAdded:Connect(function(plr)
        if not loadingDone then
            task.spawn(makeLoadingGui, plr)
        end
    end)
end

local spawn = Instance.new("SpawnLocation")
spawn.Name = "Umbral"
spawn.Size = V(12, 1, 8)
spawn.Anchored = true
spawn.Transparency = 1
spawn.CanCollide = false
spawn.CanQuery = false
spawn.Neutral = true
spawn.Duration = 0
spawn.CFrame = CF(0, 360, CFG.spawnZ)
spawn.Parent = World
local hold =
    P(World, V(150, 2, 150), CF(0, 358, CFG.spawnZ), C.StoneDark, M.Basalt, { Transparency = 1, CastShadow = false })
local function assign(plr)
    plr.RespawnLocation = spawn
    local function enter(ch)
        local root = ch:WaitForChild("HumanoidRootPart", 10)
        if root and not loadingDone then
            ch:PivotTo(spawn.CFrame + V(0, 5, 0))
        end
    end
    plr.CharacterAdded:Connect(enter)
    if plr.Character then
        task.spawn(enter, plr.Character)
    end
end
Players.PlayerAdded:Connect(assign)
for _, plr in ipairs(Players:GetPlayers()) do
    assign(plr)
end
Players.PlayerRemoving:Connect(function(plr)
    loadingGuis[plr] = nil
end)
local function finish(ok)
    if not ok then
        P(World, V(105, 6, 120), CF(0, floorY - 3, 144), C.Stone, M.Basalt)
    end
    spawn.CFrame = CF(0, floorY + 0.5, CFG.spawnZ)
    loadingDone = true
    local function rescue(ch)
        local root = ch and ch:FindFirstChild("HumanoidRootPart")
        if root then
            ch:PivotTo(spawn.CFrame + V(rng:NextNumber(-4, 4), 4, 0))
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
    end
    for _, plr in ipairs(Players:GetPlayers()) do
        rescue(plr.Character)
    end
    hold:Destroy()
    for _, e in pairs(loadingGuis) do
        if e.gui.Parent then
            e.gui:Destroy()
        end
    end
    table.clear(loadingGuis)
    Workspace:SetAttribute("BattlefieldReady", true)
    Workspace:SetAttribute("BattlefieldDegraded", not ok)
    while World.Parent do
        task.wait(0.5)
        for _, plr in ipairs(Players:GetPlayers()) do
            local ch = plr.Character
            local root = ch and ch:FindFirstChild("HumanoidRootPart")
            if root and root.Position.Y < -40 then
                rescue(ch)
            end
        end
    end
end
local function build()
    startLoading()
    for _, p in ipairs(Workspace:GetChildren()) do
        if p.Name == "Baseplate" and p:IsA("BasePart") and p.Anchored then
            p.Transparency = 1
            p.CanCollide = false
            p.CanQuery = false
        end
    end
    lighting()
    setStatus("Modelando el valle…")
    terrain()
    setStatus("Abriendo el camino a la fortaleza…")
    avenue()
    fortress()
    sideRuins()
    setStatus("Preparando el eclipse…")
    outskirts()
    eclipse()
    buildAtmosphereFX(fx)
    local bounds = { Transparency = 1, CastShadow = false }
    for _, s in ipairs({ -1, 1 }) do
        P(World, V(5, 620, 1120), CF(s * 518, 240, -280), C.Stone, M.Slate, bounds)
        P(World, V(1040, 620, 5), CF(0, 240, -280 + s * 558), C.Stone, M.Slate, bounds)
    end
end
local ok, err = xpcall(build, debug.traceback)
if not ok then
    warn("[Ciudadela] " .. tostring(err))
end
finish(ok)
