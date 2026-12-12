--[[
EPIC BATTLEFIELD BUILDER  (Script de servidor)
------------------------------------------------------------
DONDE PONERLO: ServerScriptService  ->  Script (NO LocalScript)
 
AJUSTES RECOMENDADOS EN STUDIO (no se pueden cambiar por script):
* Lighting > Technology = Future  (sombras y luces mucho mas realistas)
* Workspace > StreamingEnabled = true (el mapa es enorme)
* Graphics quality 10 en el editor para ver todos los efectos
 
QUE CONSTRUYE (todo procedural, sin assets externos):
- Terreno enorme con colinas, barro, roca, crateres, sangre y rio rojo
- Castillo gotico gigante con torres, agujas, ventanales de fuego y puerta ardiente
- Vortice rojo giratorio en el cielo + nucleo brillante + nubes de tormenta
- Rocas flotantes con grietas de magma, sujetas con cadenas gigantes
- Ruinas: arcos rotos, acueductos, coliseo derruido, torres partidas
- Cientos de espadas clavadas, escudos, lanzas, escombros
- Estandartes rasgados que se mecen, braseros, columnas de humo
- Niebla baja, brasas, ceniza, relampagos, post-procesado cinematografico
]]
 
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local Terrain = Workspace.Terrain
 
----------------------------------------------------------------------
-- CONFIGURACION
----------------------------------------------------------------------
local CONFIG = {
Seed = 1337,
CastlePos = Vector3.new(0, 0, -560),
MinX = -520, MaxX = 520,
MinZ = -840, MaxZ = 280,
Column = 12,            -- 8 = mas detalle (mas lento). 12 = mas rapido
SwordCount = 125,
ShieldCount = 48,
RubbleCount = 420,
FloatingRocks = 11,
Banners = 18,
}
 
local rng = Random.new(CONFIG.Seed)
local World = Instance.new("Folder")
World.Name = "EpicBattlefield"
World.Parent = Workspace
 
local function folder(name)
    local f = Instance.new("Folder")
    f.Name = name
    f.Parent = World
    return f
end
 
local C = {
Stone = Color3.fromRGB(58, 54, 58),
StoneDark = Color3.fromRGB(34, 31, 35),
StoneWarm = Color3.fromRGB(70, 48, 48),
Iron = Color3.fromRGB(62, 64, 70),
Blade = Color3.fromRGB(135, 138, 148),
Banner = Color3.fromRGB(108, 14, 18),
BannerDark = Color3.fromRGB(48, 6, 9),
Glow = Color3.fromRGB(255, 62, 28),
Ember = Color3.fromRGB(255, 140, 45),
Blood = Color3.fromRGB(120, 8, 10),
}
 
local NSK = NumberSequenceKeypoint.new
local CSK = ColorSequenceKeypoint.new
 
----------------------------------------------------------------------
-- UTILIDADES
----------------------------------------------------------------------
local ops = 0
local function P(parent, size, cf, color, material, extra)
    local p = Instance.new("Part")
    p.Anchored = true
    p.Size = size
    p.CFrame = cf
    p.Color = color
    p.Material = material or Enum.Material.Slate
    p.CanTouch = false
    if material == Enum.Material.Neon then
        p.CanCollide = false
        p.CanQuery = false
        p.CastShadow = false
    end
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
    local e = { Shape = Enum.Shape.Cylinder }
    if extra then
        for k, v in pairs(extra) do
            e[k] = v
        end
    end
    return P(parent, Vector3.new(height, radius * 2, radius * 2), cf * CFrame.Angles(0, 0, math.pi / 2), color, material, e)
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
    l.Range = math.clamp(range, 0, 60)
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
    Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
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
 
local setStatus = function(_text) end -- se redefine mas abajo (pantalla de carga)
    
    local function runStep(name, fn)
        local t = os.clock()
        setStatus("Construyendo: " .. name)
        local ok, err = xpcall(fn, debug.traceback)
        if ok then
            print("[Battlefield] " .. name .. " listo (" .. string.format("%.1f", os.clock() - t) .. "s)")
        else
            warn("[Battlefield] ERROR en " .. name .. ": " .. tostring(err))
        end
    end
    
    ----------------------------------------------------------------------
    -- ALTURA DEL TERRENO
    ----------------------------------------------------------------------
    local PLATEAU = 96
    local function inPlaza(x,z,margin)
        return (Vector2.new(x-10,z-160)).Magnitude < 53+(margin or 0)
    end
    local function heightAt(x, z)
        local h = 0
        h += math.noise(x / 190, z / 190, 11) * 20
        h += math.noise(x / 64, z / 64, 23) * 7
        h += math.noise(x / 22, z / 22, 37) * 1.8
        
        -- colina del castillo
        local dx, dz = x - CONFIG.CastlePos.X, z - CONFIG.CastlePos.Z
        local d = math.sqrt(dx * dx + dz * dz)
        h += 88 * math.exp(-(d * d) / (2 * 150 * 150))
        
        -- meseta plana para el castillo
        local t = math.clamp((d - 115) / 170, 0, 1)
        local s = t * t * (3 - 2 * t)
        h = PLATEAU * (1 - s) + h * s
        
        -- montanas en los bordes
        local ex = math.max(0, math.abs(x) - 400) / 120
        local ezS = math.max(0, z - 160) / 110
        local ezN = math.max(0, -z - 720) / 110
        h += 150 * (ex * ex + ezS * ezS + ezN * ezN)
        local plazaDistance=(Vector2.new(x-10,z-160)).Magnitude
        local blend=math.clamp((plazaDistance-53)/30,0,1)
        blend=blend*blend*(3-2*blend)
        return 8*(1-blend)+h*blend
    end
    
    ----------------------------------------------------------------------
    -- TERRENO
    ----------------------------------------------------------------------
    local function buildTerrain()
        Terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(34, 27, 27))
        Terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(46, 36, 33))
        Terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(52, 50, 54))
        Terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(44, 42, 46))
        Terrain:SetMaterialColor(Enum.Material.Basalt, Color3.fromRGB(30, 28, 32))
        Terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(52, 44, 30))
        Terrain:SetMaterialColor(Enum.Material.CrackedLava, Color3.fromRGB(255, 70, 30))
        pcall(function()
            Terrain.Decoration = true
        end)
        
        local step_ = CONFIG.Column
        local count = 0
        for x = CONFIG.MinX, CONFIG.MaxX, step_ do
            for z = CONFIG.MinZ, CONFIG.MaxZ, step_ do
                local h = heightAt(x, z)
                local n = math.noise(x / 45, z / 45, 5)
                local top
                if h > 60 then
                    top = Enum.Material.Basalt
                elseif n > 0.24 then
                    top = Enum.Material.Grass
                elseif n < -0.22 then
                    top = Enum.Material.Ground
                elseif n < -0.05 then
                    top = Enum.Material.Slate
                else
                    top = Enum.Material.Mud
                end
                local bulkTop = h - 4
                Terrain:FillBlock(CFrame.new(x, (bulkTop - 60) / 2, z), Vector3.new(step_, bulkTop + 60, step_), Enum.Material.Rock)
                Terrain:FillBlock(CFrame.new(x, h - 2, z), Vector3.new(step_, 4, step_), top)
                count += 1
                if count % 80 == 0 then
                    task.wait()
                end
            end
        end
        
        -- cráteres con sangre
        Terrain.WaterColor = Color3.fromRGB(105, 8, 10)
        Terrain.WaterTransparency = 0.25
        Terrain.WaterReflectance = 1
        Terrain.WaterWaveSize = 0.08
        Terrain.WaterWaveSpeed = 4
        for i = 1, 38 do
            local x = rng:NextNumber(-340, 340)
            local z = rng:NextNumber(-380, 200)
            if inPlaza(x,z,25) then x = x < 10 and -100 or 120 end
            local h = heightAt(x, z)
            local r = rng:NextNumber(6, 17)
            Terrain:FillBall(Vector3.new(x, h, z), r, Enum.Material.Air)
            if rng:NextNumber() < 0.55 then
                Terrain:FillCylinder(CFrame.new(x, h - r * 0.5 - 1, z), 2, r * 0.78, Enum.Material.Water)
            end
            if i % 6 == 0 then
                task.wait()
            end
        end
        
        -- río de sangre sinuoso (primer plano derecho)
        for z = 250, 10, -4 do
            local x = 70 + 28 * math.sin(z / 38) + 10 * math.sin(z / 11)
            local h = heightAt(x, z)
            Terrain:FillBall(Vector3.new(x, h, z), 6.5, Enum.Material.Air)
            Terrain:FillBlock(CFrame.new(x, h - 3, z), Vector3.new(8.5, 3, 7), Enum.Material.Water)
            if z % 40 == 0 then
                task.wait()
            end
        end
        
        -- venas de lava en la colina del castillo
        for v = 1, 16 do
            local ang = rng:NextNumber(0, math.pi * 2)
            local wob = rng:NextNumber(0, 100)
            for d = 118, 270, 4 do
                local a2 = ang + math.sin(d / 18 + wob) * 0.09
                local x = CONFIG.CastlePos.X + math.cos(a2) * d
                local z = CONFIG.CastlePos.Z + math.sin(a2) * d
                Terrain:FillBall(Vector3.new(x, heightAt(x, z) - 0.8, z), 2.6, Enum.Material.CrackedLava)
            end
            task.wait()
        end
    end
    
    ----------------------------------------------------------------------
    -- PIEZAS BASE: escombros, arcos, torres rotas, cadenas, espadas...
    ----------------------------------------------------------------------
    local function rubble(parent, center, count, spread, maxSize)
        for _ = 1, count do
            local x = center.X + rng:NextNumber(-spread, spread)
            local z = center.Z + rng:NextNumber(-spread, spread)
            local g = groundAt(x, z)
            local s = rng:NextNumber(0.8, maxSize or 4)
            local size = Vector3.new(s * rng:NextNumber(0.7, 1.6), s * rng:NextNumber(0.5, 1.2), s * rng:NextNumber(0.7, 1.6))
            local mat = rng:NextNumber() < 0.5 and Enum.Material.Slate or Enum.Material.Cobblestone
            P(parent, size, CFrame.new(g.X, g.Y + size.Y * 0.15, g.Z) * randRot(), stone(), mat)
        end
    end
    
    local function beam(parent, a, b, thickness, color, material)
        local len = (b - a).Magnitude
        return P(parent, Vector3.new(thickness, thickness, len), CFrame.lookAt((a + b) / 2, b), color, material or Enum.Material.Slate)
    end
    
    local function spire(parent, base, radius, height, color, material)
        local seg = 10
        local h = height / seg
        for i = 0, seg - 1 do
            local t = i / seg
            local r = radius * (1 - t) ^ 1.5 + 0.18
            cyl(parent, r, h + 0.25, CFrame.new(base + Vector3.new(0, h * i + h / 2, 0)), color, material or Enum.Material.Slate)
        end
    end
    
    local function archRing(parent, cf, cx, baseY, r, t, depth, skip)
        local n = 9
        local rr = r + t / 2
        local seg = 2 * rr * math.sin(math.pi / (2 * n)) * 1.14
        for k = 0, n - 1 do
            if rng:NextNumber() >= skip then
                local th = math.pi * (k + 0.5) / n
                P(parent, Vector3.new(seg, t, depth),
                cf * CFrame.new(cx + rr * math.cos(th), baseY + rr * math.sin(th), 0) * CFrame.Angles(0, 0, th - math.pi / 2),
                stone(), Enum.Material.Cobblestone)
            end
        end
    end
    
    -- arcada / acueducto. cf = esquina izquierda inferior, se extiende en +X
    local function arcade(parent, cf, bays, bayW, height, depth, ruin)
        local pw = 5
        local total = bays * (bayW + pw) + pw
        P(parent, Vector3.new(total + 4, 8, depth + 4), cf * CFrame.new(total / 2, -1, 0), stone(C.StoneDark), Enum.Material.Slate)
        local full = {}
        for i = 0, bays do
            local x = i * (bayW + pw) + pw / 2
            local isFull = rng:NextNumber() > ruin * 0.7
            full[i] = isFull
            local h = isFull and height or height * rng:NextNumber(0.3, 0.8)
            P(parent, Vector3.new(pw, h, depth), cf * CFrame.new(x, h / 2, 0), stone(), Enum.Material.Cobblestone)
            P(parent, Vector3.new(pw + 1.4, 2.4, depth + 1.4), cf * CFrame.new(x, 1.2, 0), stone(C.StoneDark), Enum.Material.Slate)
            if isFull then
                P(parent, Vector3.new(pw + 1.2, 2, depth + 1.2), cf * CFrame.new(x, h - 1, 0), stone(C.StoneDark), Enum.Material.Slate)
            end
        end
        for i = 0, bays - 1 do
            local cx = i * (bayW + pw) + pw + bayW / 2
            if full[i] and full[i + 1] then
                local r = bayW / 2
                archRing(parent, cf, cx, height, r, 4, depth, ruin * 0.5)
                if rng:NextNumber() > ruin then
                    local wallH = rng:NextNumber(8, 18) * (1 - ruin * 0.5)
                    P(parent, Vector3.new(bayW + pw, wallH, depth * 0.85),
                    cf * CFrame.new(cx, height + r + 4 + wallH / 2 - 0.5, 0), stone(), Enum.Material.Cobblestone)
                    for m = 0, 3 do
                        if rng:NextNumber() > 0.3 then
                            P(parent, Vector3.new(3, 3.2, depth * 0.85),
                            cf * CFrame.new(cx - (bayW + pw) / 2 + 2.5 + m * ((bayW + pw - 5) / 3), height + r + 4 + wallH + 1.2, 0),
                            stone(), Enum.Material.Cobblestone)
                        end
                    end
                end
            end
            rubble(parent, (cf * CFrame.new(cx, 0, depth)).Position, 2, 9, 3.6)
        end
        return total
    end
    
    local function brokenTower(parent, pos, radius, height, segs)
        local n = segs or 16
        local w = 2 * radius * math.sin(math.pi / n) * 1.1
        for i = 0, n - 1 do
            local a = i / n * 2 * math.pi
            local h = height * rng:NextNumber(0.4, 1)
            local cf = CFrame.new(pos) * CFrame.Angles(0, a, 0) * CFrame.new(radius, h / 2 - 2, 0)
            P(parent, Vector3.new(4, h, w), cf, stone(), Enum.Material.Cobblestone)
        end
        cyl(parent, radius + 3, 4, CFrame.new(pos + Vector3.new(0, 0, 0)), stone(C.StoneDark), Enum.Material.Slate)
        rubble(parent, pos, 14, radius * 2, 5)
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
        local fuller = part(2.7, Vector3.new(0.26, 3.2, 0.14), glowing and C.Glow or shade(C.Blade, 0.45),
        glowing and Enum.Material.Neon or Enum.Material.Metal)
        part(4.95, Vector3.new(0.45, 0.4, 2.6), shade(C.Iron, 0.2), Enum.Material.Metal)
        local grip = P(m, Vector3.new(1.3, 0.4, 0.4) * s, cf * CFrame.new(0, 5.8 * s, 0) * CFrame.Angles(0, 0, math.pi / 2),
        Color3.fromRGB(60, 25, 22), Enum.Material.Fabric, { Shape = Enum.Shape.Cylinder })
        part(6.6, Vector3.new(0.55, 0.55, 0.55), shade(C.Iron, 0.2), Enum.Material.Metal, nil, Enum.Shape.Ball)
        if glowing then
            light(fuller, C.Glow, 14, 1.6)
        end
        m.PrimaryPart = blade
        m.Parent = parent
        return m
    end
    
    local function shield(parent, pos, r)
        local g, n = groundAt(pos.X, pos.Z)
        local up = n
        local cf = CFrame.lookAt(g, g + up) * CFrame.Angles(math.pi / 2, 0, 0)
        local tilt = CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5))
        local base = CFrame.new(g.X, g.Y + 0.4, g.Z) * tilt
        cyl(parent, r, 0.4, base, shade(C.Iron, rng:NextNumber(0.1, 0.4)), Enum.Material.Metal)
        cyl(parent, r * 0.35, 0.8, base * CFrame.new(0, 0.2, 0), C.Banner, Enum.Material.Metal)
        cyl(parent, r * 0.12, 1.1, base * CFrame.new(0, 0.3, 0), C.Iron, Enum.Material.Metal)
    end
    
    local function brokenSpear(parent, pos)
        local g = groundAt(pos.X, pos.Z)
        local len = rng:NextNumber(6, 13)
        local cf = CFrame.new(g.X, g.Y + 0.4, g.Z) * CFrame.Angles(rng:NextNumber(-0.15, 0.15), rng:NextNumber(0, 6.28), math.pi / 2 + rng:NextNumber(-0.2, 0.2))
        P(parent, Vector3.new(len, 0.35, 0.35), cf, Color3.fromRGB(70, 48, 34), Enum.Material.Wood)
        if rng:NextNumber() < 0.4 then
            P(parent, Vector3.new(1.4, 0.3, 0.6), cf * CFrame.new(len / 2 + 0.7, 0, 0), C.Blade, Enum.Material.Metal)
        end
    end
    
    local function banner(parent, baseCF, height, width, clothLen)
        P(parent, Vector3.new(0.9, height, 0.9), baseCF * CFrame.new(0, height / 2 - 1, 0), shade(C.Iron, 0.25), Enum.Material.Metal)
        local top = baseCF * CFrame.new(0, height - 2, 0)
        P(parent, Vector3.new(width + 3, 0.7, 0.7), top, shade(C.Iron, 0.15), Enum.Material.Metal)
        P(parent, Vector3.new(1.5, 1.5, 1.5), top * CFrame.new(0, 1.4, 0), shade(C.Iron, 0.15), Enum.Material.Metal, { Shape = Enum.Shape.Ball })
        
        local hinge = zone(parent, top * CFrame.new(0, -0.4, 0), Vector3.new(width, 0.5, 0.5))
        local kids = {}
        local strips = 7
        local sw = width / strips
        for i = 0, strips - 1 do
            local len = clothLen * rng:NextNumber(0.62, 1)
            if i == 0 or i == strips - 1 then
                len = len * 0.85
            end
            local col = shade(C.Banner, rng:NextNumber(0, 0.35))
            local cf = hinge.CFrame * CFrame.new(-width / 2 + (i + 0.5) * sw, -len / 2, 0) * CFrame.Angles(0, 0, rng:NextNumber(-0.04, 0.04))
            table.insert(kids, P(parent, Vector3.new(sw * 1.03, len, 0.25), cf, col, Enum.Material.Fabric))
        end
        -- cruz del emblema
        local ec = Color3.fromRGB(135, 72, 72)
        table.insert(kids, P(parent, Vector3.new(0.7, clothLen * 0.45, 0.2), hinge.CFrame * CFrame.new(0, -clothLen * 0.4, 0.22), ec, Enum.Material.Metal))
        table.insert(kids, P(parent, Vector3.new(width * 0.34, 0.7, 0.2), hinge.CFrame * CFrame.new(0, -clothLen * 0.3, 0.22), ec, Enum.Material.Metal))
        
        for _, k in ipairs(kids) do
            local w = Instance.new("WeldConstraint")
            w.Part0 = hinge
            w.Part1 = k
            w.Parent = k
            k.Anchored = false
            k.CanCollide = false
            k.CanQuery = false
            k.CanTouch = false
        end
        local ti = TweenInfo.new(rng:NextNumber(2.2, 3.8), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
        TweenService:Create(hinge, ti, {
        CFrame = hinge.CFrame * CFrame.Angles(math.rad(rng:NextNumber(4, 8)), math.rad(rng:NextNumber(-6, 6)), 0),
        }):Play()
    end
    
    local function brazier(parent, pos, scale)
        scale = scale or 1
        cyl(parent, 4.4 * scale, 3, CFrame.new(pos + Vector3.new(0, 1.5 * scale, 0)), stone(C.StoneDark), Enum.Material.Cobblestone)
        cyl(parent, 2.2 * scale, 5, CFrame.new(pos + Vector3.new(0, 5.5 * scale, 0)), stone(), Enum.Material.Slate)
        cyl(parent, 4 * scale, 1.4, CFrame.new(pos + Vector3.new(0, 8.4 * scale, 0)), shade(C.Iron, 0.3), Enum.Material.Metal)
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
        light(f, C.Ember, 55, 4.5)
        emitter(f, {
        Texture = "rbxasset://textures/particles/sparkles_main.dds",
        Color = ColorSequence.new(C.Ember, Color3.fromRGB(255, 40, 10)),
        LightEmission = 1, LightInfluence = 0,
        Size = NumberSequence.new({ NSK(0, 0.5), NSK(1, 0) }),
        Lifetime = NumberRange.new(2, 5), Speed = NumberRange.new(6, 16), Rate = 18,
        SpreadAngle = Vector2.new(25, 25), EmissionDirection = Enum.NormalId.Top,
        Acceleration = Vector3.new(4, 4, 0),
        })
    end
    
    ----------------------------------------------------------------------
    -- CASTILLO
    ----------------------------------------------------------------------
    local lightBudget = 0
    local function windowGrid(parent, cf, width, height, cols, rows, lit)
        for r = 0, rows - 1 do
            for c = 0, cols - 1 do
                local x = (c - (cols - 1) / 2) * (width / cols)
                local y = (r - (rows - 1) / 2) * (height / rows)
                local w = P(parent, Vector3.new(1.7, 6, 0.6), cf * CFrame.new(x, y, 0.2), lit and C.Glow or C.StoneDark, lit and Enum.Material.Neon or Enum.Material.Slate, { CastShadow = false, CanCollide=false, CanQuery=false })
                if lit and lightBudget < 45 and rng:NextNumber() < 0.22 then
                    lightBudget += 1
                    light(w, C.Glow, 28, 2.2)
                end
            end
        end
    end
    
    local function tower(parent, pos, radius, height, spireH, windows)
        cyl(parent, radius + 1.8, 6, CFrame.new(pos + Vector3.new(0, 3, 0)), stone(C.StoneDark), Enum.Material.Slate)
        cyl(parent, radius, height, CFrame.new(pos + Vector3.new(0, height / 2, 0)), stone(), Enum.Material.Slate)
        for lv = 1, math.floor(height / 28) do
            cyl(parent, radius + 0.9, 1.6, CFrame.new(pos + Vector3.new(0, lv * 28, 0)), stone(C.StoneDark), Enum.Material.Cobblestone)
        end
        cyl(parent, radius + 1.8, 3, CFrame.new(pos + Vector3.new(0, height, 0)), stone(C.StoneDark), Enum.Material.Cobblestone)
        spire(parent, pos + Vector3.new(0, height + 1.5, 0), radius + 0.8, spireH, shade(C.StoneDark, 0.1), Enum.Material.Slate)
        for i = 0, 3 do
            local a = i * math.pi / 2 + math.pi / 4
            local pp = pos + Vector3.new(math.cos(a) * (radius + 0.6), height + 1.5, math.sin(a) * (radius + 0.6))
            spire(parent, pp, 1.5, 12 + radius, C.StoneDark, Enum.Material.Slate)
        end
        if windows then
            for lv = 1, math.max(1, math.floor(height / 24)) do
                for k = 0, 4 do
                    local a = k / 5 * math.pi * 2 + lv * 0.7
                    local wcf = CFrame.new(pos.X, pos.Y + lv * 21, pos.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, radius)
                    local w = P(parent, Vector3.new(1.5, 6, 0.6), wcf, C.Glow, Enum.Material.Neon, { CastShadow = false })
                    if lightBudget < 45 and rng:NextNumber() < 0.15 then
                        lightBudget += 1
                        light(w, C.Glow, 26, 2)
                    end
                end
            end
        end
    end
    
    local function buildCastle(parent, o)
        local y0 = o.Y - 2
        
        -- terrazas
        cyl(parent, 135, 10, CFrame.new(o.X, y0 - 2, o.Z), stone(C.StoneDark), Enum.Material.Basalt)
        cyl(parent, 118, 5, CFrame.new(o.X, y0 + 3, o.Z), stone(C.StoneWarm), Enum.Material.Cobblestone)
        
        -- muralla exterior
        local n = 30
        local R = 104
        local segW = 2 * R * math.sin(math.pi / n) * 1.06
        for i = 0, n - 1 do
            local a = i / n * math.pi * 2
            local gate = (i == 0 or i == 1 or i == n - 1)
            if not gate then
                local h = 40 + rng:NextNumber(-4, 4)
                local cf = CFrame.new(o.X, y0, o.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, h / 2, R)
                P(parent, Vector3.new(segW, h, 7), cf, stone(), Enum.Material.Cobblestone)
                P(parent, Vector3.new(segW, 3, 9), cf * CFrame.new(0, h / 2 - 0.5, 0), stone(C.StoneDark), Enum.Material.Slate)
                for m = 0, 3 do
                    if rng:NextNumber() > 0.12 then
                        P(parent, Vector3.new(segW / 6, 4, 7.4), cf * CFrame.new(-segW / 2 + segW / 8 + m * segW / 4, h / 2 + 3.4, 0),
                        stone(), Enum.Material.Cobblestone)
                    end
                end
            end
        end
        
        -- torres de la muralla
        for k = 2, n - 2, 4 do
            local a = k / n * math.pi * 2
            local p = Vector3.new(o.X + math.sin(a) * R, y0, o.Z + math.cos(a) * R)
            tower(parent, p, 9, rng:NextNumber(58, 86), rng:NextNumber(38, 55), true)
        end
        
        -- puerta principal (sur, +Z)
        local gz = o.Z + R
        tower(parent, Vector3.new(o.X - 24, y0, gz), 12, 78, 54, true)
        tower(parent, Vector3.new(o.X + 24, y0, gz), 12, 78, 54, true)
        local gcf = CFrame.new(o.X, y0, gz)
        local portal = P(parent, Vector3.new(24, 38, 0.5), gcf * CFrame.new(0, 19, 0), Color3.fromRGB(255, 90, 30), Enum.Material.Neon, { CastShadow = false, Transparency=0.76, CanCollide=false, CanQuery=false })
        light(portal, Color3.fromRGB(255, 100, 40), 60, 6, true)
        archRing(parent, gcf, 0, 38, 12, 5, 9, 0)
        P(parent, Vector3.new(5, 40, 9), gcf * CFrame.new(-14.5, 20, 0), stone(C.StoneDark), Enum.Material.Cobblestone)
        P(parent, Vector3.new(5, 40, 9), gcf * CFrame.new(14.5, 20, 0), stone(C.StoneDark), Enum.Material.Cobblestone)
        emitter(portal, {
        Texture = "rbxasset://textures/particles/sparkles_main.dds",
        Color = ColorSequence.new(C.Ember, Color3.fromRGB(255, 30, 10)),
        LightEmission = 1, LightInfluence = 0,
        Size = NumberSequence.new({ NSK(0, 1.2), NSK(1, 0) }),
        Lifetime = NumberRange.new(3, 7), Speed = NumberRange.new(8, 22), Rate = 40,
        SpreadAngle = Vector2.new(40, 40), EmissionDirection = Enum.NormalId.Front,
        Acceleration = Vector3.new(0, 6, 0),
        })
        -- brasero a los lados de la puerta
        brazier(parent, Vector3.new(o.X - 46, y0, gz + 10), 1.4)
        brazier(parent, Vector3.new(o.X + 46, y0, gz + 10), 1.4)
        
        -- fortaleza interior
        local function block(x, z, w, h, d, color)
            local cf = CFrame.new(o.X + x, y0 + h / 2, o.Z + z)
            P(parent, Vector3.new(w, h, d), cf, color or stone(), Enum.Material.Slate)
            return cf
        end
        local hall = block(0, 18, 86, 62, 40)
        windowGrid(parent, hall * CFrame.new(0, 2, 20.2), 70, 40, 8, 3, true)
        local nave = block(0, -10, 46, 98, 64, stone(C.StoneWarm))
        windowGrid(parent, nave * CFrame.new(0, 6, 32.2), 34, 62, 4, 5, true)
        local rear = block(0, -48, 62, 128, 38, stone(C.StoneDark))
        windowGrid(parent, rear * CFrame.new(0, 10, 19.2), 48, 80, 5, 6, false)
        -- cresteria del salon
        for i = -5, 5 do
            spire(parent, Vector3.new(o.X + i * 8, y0 + 62, o.Z + 18), 2.6, rng:NextNumber(14, 26), C.StoneDark, Enum.Material.Slate)
        end
        
        -- torres principales
        tower(parent, Vector3.new(o.X, y0, o.Z - 28), 17, 188, 118, true)
        tower(parent, Vector3.new(o.X - 36, y0, o.Z - 18), 12, 152, 88, true)
        tower(parent, Vector3.new(o.X + 36, y0, o.Z - 18), 12, 152, 88, true)
        tower(parent, Vector3.new(o.X - 58, y0, o.Z + 6), 9.5, 116, 66, true)
        tower(parent, Vector3.new(o.X + 58, y0, o.Z + 6), 9.5, 116, 66, true)
        tower(parent, Vector3.new(o.X - 28, y0, o.Z - 58), 11, 168, 96, false)
        tower(parent, Vector3.new(o.X + 28, y0, o.Z - 58), 11, 168, 96, false)
        
        -- agujas sueltas (aspecto gotico, bosque de espinas)
        for i = 1, 22 do
            local a = rng:NextNumber(0, math.pi * 2)
            local d = rng:NextNumber(20, 70)
            local x, z = o.X + math.cos(a) * d, o.Z + math.sin(a) * d - 25
            local h0 = rng:NextNumber(70, 140)
            cyl(parent, 3.2, h0, CFrame.new(x, y0 + h0 / 2, z), stone(C.StoneDark), Enum.Material.Slate)
            spire(parent, Vector3.new(x, y0 + h0, z), 3.4, rng:NextNumber(40, 90), C.StoneDark, Enum.Material.Slate)
        end
        
        -- arbotantes
        for _, sx in ipairs({ -1, 1 }) do
            for j = 0, 3 do
                local a = Vector3.new(o.X + sx * 24, y0 + 70 + j * 8, o.Z - 10 + j * 8)
                local b = Vector3.new(o.X + sx * (62 + j * 7), y0 + 30 - j * 4, o.Z + 20 + j * 10)
                beam(parent, a, b, 4.2, stone(C.StoneDark), Enum.Material.Cobblestone)
            end
        end
        
        -- aura roja tras la fortaleza
        local aura1 = P(parent, Vector3.new(300, 300, 300), CFrame.new(o.X, y0 + 170, o.Z - 70), Color3.fromRGB(255, 40, 20), Enum.Material.Neon,
        { Shape = Enum.Shape.Ball, Transparency = 0.9, CanCollide = false, CanQuery = false, CastShadow = false })
        local aura2 = P(parent, Vector3.new(170, 170, 170), CFrame.new(o.X, y0 + 150, o.Z - 40), Color3.fromRGB(255, 80, 30), Enum.Material.Neon,
        { Shape = Enum.Shape.Ball, Transparency = 0.8, CanCollide = false, CanQuery = false, CastShadow = false })
        light(aura2, Color3.fromRGB(255, 60, 30), 60, 5)
        
        -- brasas ascendentes sobre el castillo
        local z = zone(parent, CFrame.new(o.X, y0 + 120, o.Z - 20), Vector3.new(260, 40, 260))
        emitter(z, {
        Texture = "rbxasset://textures/particles/sparkles_main.dds",
        Color = ColorSequence.new(C.Ember, Color3.fromRGB(255, 30, 10)),
        LightEmission = 1, LightInfluence = 0,
        Size = NumberSequence.new({ NSK(0, 2.4), NSK(1, 0) }),
        Transparency = NumberSequence.new({ NSK(0, 0), NSK(0.8, 0.2), NSK(1, 1) }),
        Lifetime = NumberRange.new(8, 16), Speed = NumberRange.new(10, 28), Rate = 70,
        SpreadAngle = Vector2.new(40, 40), EmissionDirection = Enum.NormalId.Top,
        Acceleration = Vector3.new(10, 6, 4), Shape = Enum.ParticleEmitterShape.Box,
        ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
        })
        -- humo negro sobre el castillo
        emitter(z, {
        Texture = "rbxasset://textures/particles/smoke_main.dds",
        Color = ColorSequence.new(Color3.fromRGB(70, 20, 20), Color3.fromRGB(20, 16, 18)),
        LightEmission = 0.15, LightInfluence = 0.6,
        Size = NumberSequence.new({ NSK(0, 40), NSK(1, 110) }),
        Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.2, 0.55), NSK(1, 1) }),
        Lifetime = NumberRange.new(16, 26), Speed = NumberRange.new(6, 14), Rate = 6,
        RotSpeed = NumberRange.new(-8, 8), SpreadAngle = Vector2.new(25, 25),
        EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(8, 2, 0),
        Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
        })
        return y0
    end
    
    ----------------------------------------------------------------------
    -- ROCAS FLOTANTES + CADENAS
    ----------------------------------------------------------------------
    local function floatingRock(parent, pos, size)
        local primary = P(parent, Vector3.new(size, size * 0.6, size * 0.9), CFrame.new(pos) * randRot(), stone(C.StoneDark), Enum.Material.Slate)
        local kids = {}
        local function kid(p)
            table.insert(kids, p)
            return p
        end
        for _ = 1, 5 do
            local s = size * rng:NextNumber(0.3, 0.7)
            kid(P(parent, Vector3.new(s, s * rng:NextNumber(0.6, 1.2), s),
            primary.CFrame * CFrame.new(rng:NextNumber(-size / 2, size / 2), rng:NextNumber(-size * 0.2, size * 0.25), rng:NextNumber(-size / 2, size / 2)) * randRot(),
            stone(), Enum.Material.Cobblestone))
        end
        for _ = 1, 4 do
            local s = size * rng:NextNumber(0.15, 0.3)
            local h = size * rng:NextNumber(0.5, 1.1)
            kid(P(parent, Vector3.new(s, h, s),
            primary.CFrame * CFrame.new(rng:NextNumber(-size / 3, size / 3), -size * 0.3 - h / 2 + 2, rng:NextNumber(-size / 3, size / 3))
            * CFrame.Angles(rng:NextNumber(-0.3, 0.3), 0, rng:NextNumber(-0.3, 0.3)),
            stone(C.StoneDark), Enum.Material.Slate))
        end
        for _ = 1, 3 do
            kid(P(parent, Vector3.new(size * 0.5, 0.3, 0.7),
            primary.CFrame * CFrame.new(rng:NextNumber(-size * 0.2, size * 0.2), size * 0.3 + 0.05, rng:NextNumber(-size * 0.2, size * 0.2))
            * CFrame.Angles(0, rng:NextNumber(0, 3.14), 0),
            C.Glow, Enum.Material.Neon, { CastShadow = false }))
        end
        for _, k in ipairs(kids) do
            local w = Instance.new("WeldConstraint")
            w.Part0 = primary
            w.Part1 = k
            w.Parent = k
            k.Anchored = false
            k.CanCollide = false
        end
        light(primary, C.Glow, 40, 3)
        emitter(primary, {
        Texture = "rbxasset://textures/particles/sparkles_main.dds",
        Color = ColorSequence.new(C.Ember, Color3.fromRGB(255, 30, 10)),
        LightEmission = 1, LightInfluence = 0,
        Size = NumberSequence.new({ NSK(0, 1.2), NSK(1, 0) }),
        Lifetime = NumberRange.new(3, 6), Speed = NumberRange.new(1, 4), Rate = 10,
        EmissionDirection = Enum.NormalId.Bottom, Acceleration = Vector3.new(0, -6, 0),
        })
        local amp = rng:NextNumber(5, 12)
        TweenService:Create(primary,
        TweenInfo.new(rng:NextNumber(4, 7), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        { CFrame = primary.CFrame * CFrame.new(0, amp, 0) * CFrame.Angles(0, math.rad(rng:NextNumber(8, 25)), math.rad(rng:NextNumber(-3, 3))) }
        ):Play()
        return primary
    end
    
    ----------------------------------------------------------------------
    -- VORTICE ROJO EN EL CIELO
    ----------------------------------------------------------------------
    local function buildVortex(parent, center)
        local vcf = CFrame.new(center) * CFrame.Angles(math.rad(62), 0, 0)
        
        local holder = zone(parent, vcf, Vector3.new(4, 4, 4))
        local root = P(parent, Vector3.new(4, 4, 4), vcf, Color3.new(0, 0, 0), Enum.Material.SmoothPlastic,
        { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
        
        local kids = {}
        local arms = 5
        local per = 46
        for arm = 0, arms - 1 do
            for i = 0, per - 1 do
                local t = i / (per - 1)
                local r = 45 + t * 430
                local th = arm * (math.pi * 2 / arms) + t * math.pi * 3.8
                local x, z = math.cos(th) * r, math.sin(th) * r
                local dr, dth = 430, math.pi * 3.8
                local dir = Vector3.new(dr * math.cos(th) - r * dth * math.sin(th), 0, dr * math.sin(th) + r * dth * math.cos(th)).Unit
                local lp = Vector3.new(x, rng:NextNumber(-6, 6), z)
                local col = Color3.fromRGB(255, 120, 60):Lerp(Color3.fromRGB(120, 8, 10), t ^ 0.7)
                local p = P(parent, Vector3.new(rng:NextNumber(10, 34), rng:NextNumber(3, 9), r * 0.16 + 14),
                vcf * CFrame.lookAt(lp, lp + dir) * CFrame.Angles(0, math.pi / 2, 0), col, Enum.Material.Neon,
                { Transparency = 0.5 + t * 0.42, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
                table.insert(kids, p)
            end
        end
        
        -- nucleo brillante
        local core = P(parent, Vector3.new(110, 110, 110), vcf, Color3.fromRGB(255, 190, 120), Enum.Material.Neon,
        { Shape = Enum.Shape.Ball, Transparency = 0.1, CanCollide = false, CanQuery = false, CastShadow = false })
        local halo = P(parent, Vector3.new(230, 230, 230), vcf, Color3.fromRGB(255, 50, 25), Enum.Material.Neon,
        { Shape = Enum.Shape.Ball, Transparency = 0.82, CanCollide = false, CanQuery = false, CastShadow = false })
        table.insert(kids, core)
        table.insert(kids, halo)
        light(core, Color3.fromRGB(255, 70, 40), 60, 6)
        
        for _, k in ipairs(kids) do
            local w = Instance.new("WeldConstraint")
            w.Part0 = root
            w.Part1 = k
            w.Parent = k
            k.Anchored = false
            k.Massless = true
        end
        root.Anchored = false
        
        local a0 = Instance.new("Attachment")
        a0.Orientation = Vector3.new(0, 0, 90)
        a0.Parent = holder
        local a1 = Instance.new("Attachment")
        a1.Orientation = Vector3.new(0, 0, 90)
        a1.Parent = root
        local hinge = Instance.new("HingeConstraint")
        hinge.Attachment0 = a0
        hinge.Attachment1 = a1
        hinge.ActuatorType = Enum.ActuatorType.Motor
        hinge.AngularVelocity = 0.07
        hinge.MotorMaxTorque = 1e8
        hinge.MotorMaxAcceleration = 5
        hinge.Parent = holder
        pcall(function()
            root:SetNetworkOwner(nil)
        end)
        
        -- nubes de humo rojo girando alrededor
        local disc = zone(parent, vcf, Vector3.new(780, 12, 780))
        emitter(disc, {
        Texture = "rbxasset://textures/particles/smoke_main.dds",
        Color = ColorSequence.new({ CSK(0, Color3.fromRGB(255, 80, 45)), CSK(0.5, Color3.fromRGB(150, 15, 15)), CSK(1, Color3.fromRGB(40, 10, 12)) }),
        LightEmission = 0.5, LightInfluence = 0,
        Size = NumberSequence.new({ NSK(0, 130), NSK(1, 260) }),
        Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.25, 0.45), NSK(0.8, 0.6), NSK(1, 1) }),
        Lifetime = NumberRange.new(24, 34), Speed = NumberRange.new(0, 0), Rate = 9,
        RotSpeed = NumberRange.new(-5, 5), Rotation = NumberRange.new(0, 360),
        Shape = Enum.ParticleEmitterShape.Disc, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
        })
        -- escombros orbitando en el vortice
        return vcf
    end
    
    ----------------------------------------------------------------------
    -- RELAMPAGOS
    ----------------------------------------------------------------------
    local function startLightning(center, vcf)
        local cc = Lighting:FindFirstChild("BattleColor")
        task.spawn(function()
            while true do
                task.wait(rng:NextNumber(5, 14))
                -- rayo
                local from = center + Vector3.new(rng:NextNumber(-320, 320), rng:NextNumber(-20, 80), rng:NextNumber(-60, 60))
                local gx = rng:NextNumber(-300, 300)
                local gz = rng:NextNumber(-520, 100)
                local to = Vector3.new(gx, heightAt(gx, gz), gz)
                local model = Instance.new("Model")
                model.Name = "Bolt"
                model.Parent = World
                local prev = from
                local n = 14
                for i = 1, n do
                    local p = from:Lerp(to, i / n)
                    if i < n then
                        p += Vector3.new(rng:NextNumber(-34, 34), 0, rng:NextNumber(-34, 34))
                    end
                    local len = (p - prev).Magnitude
                    local seg = Instance.new("Part")
                    seg.Anchored = true
                    seg.CanCollide = false
                    seg.CanQuery = false
                    seg.CastShadow = false
                    seg.Material = Enum.Material.Neon
                    seg.Color = Color3.fromRGB(255, 210, 200)
                    seg.Size = Vector3.new(2.2, 2.2, len)
                    seg.CFrame = CFrame.lookAt((p + prev) / 2, p)
                    seg.Parent = model
                    prev = p
                end
                Debris:AddItem(model, 0.28)
                -- destello de pantalla
                local origB, origE = Lighting.Brightness, Lighting.ExposureCompensation
                Lighting.Brightness = origB + 0.65
                Lighting.ExposureCompensation = origE + 0.18
                if cc then
                    cc.Brightness = 0.07
                end
                task.wait(0.09)
                Lighting.Brightness = origB
                Lighting.ExposureCompensation = origE
                if cc then
                    cc.Brightness = 0.02
                end
                task.wait(0.12)
                Lighting.Brightness = origB + 0.25
                task.wait(0.05)
                TweenService:Create(Lighting, TweenInfo.new(0.5), { Brightness = origB, ExposureCompensation = origE }):Play()
            end
        end)
    end
    
    ----------------------------------------------------------------------
    -- ILUMINACION Y POST-PROCESADO
    ----------------------------------------------------------------------
    local function setupLighting()
        for _, c in ipairs(Lighting:GetChildren()) do
            if c.Name ~= "PowerCC" and (c:IsA("PostEffect") or c:IsA("Atmosphere") or c:IsA("Sky") or c:IsA("Clouds")) then
                c:Destroy()
            end
        end
        Lighting.ClockTime = 17.3
        Lighting.GeographicLatitude = 8
        Lighting.Brightness = 2.05
        Lighting.Ambient = Color3.fromRGB(61, 48, 54)
        Lighting.OutdoorAmbient = Color3.fromRGB(94, 68, 74)
        Lighting.ColorShift_Top = Color3.fromRGB(255, 96, 70)
        Lighting.ColorShift_Bottom = Color3.fromRGB(120, 40, 40)
        Lighting.EnvironmentDiffuseScale = 1
        Lighting.EnvironmentSpecularScale = 1
        Lighting.ExposureCompensation = 0.1
        Lighting.GlobalShadows = true
        Lighting.ShadowSoftness = 0.35
        Lighting.FogColor = Color3.fromRGB(70, 40, 44)
        Lighting.FogStart = 300
        Lighting.FogEnd = 4200
        
        local sky = Instance.new("Sky")
        sky.StarCount = 0
        sky.SunAngularSize = 14
        sky.MoonAngularSize = 0
        sky.Parent = Lighting
        
        local atm = Instance.new("Atmosphere")
        atm.Density = 0.32
        atm.Offset = 0.2
        atm.Color = Color3.fromRGB(150, 85, 85)
        atm.Decay = Color3.fromRGB(70, 22, 22)
        atm.Glare = 0.35
        atm.Haze = 1.8
        atm.Parent = Lighting
        
        local bloom = Instance.new("BloomEffect")
        bloom.Intensity = 0.48
        bloom.Size = 44
        bloom.Threshold = 1.1
        bloom.Parent = Lighting
        
        local cc = Instance.new("ColorCorrectionEffect")
        cc.Name = "BattleColor"
        cc.Brightness = 0.02
        cc.Contrast = 0.15
        cc.Saturation = -0.08
        cc.TintColor = Color3.fromRGB(255, 239, 235)
        cc.Parent = Lighting
        
        local rays = Instance.new("SunRaysEffect")
        rays.Intensity = 0.32
        rays.Spread = 0.85
        rays.Parent = Lighting
        
        local dof = Instance.new("DepthOfFieldEffect")
        dof.FarIntensity = 0.12
        dof.NearIntensity = 0
        dof.FocusDistance = 55
        dof.InFocusRadius = 140
        dof.Parent = Lighting
        
        local clouds = Instance.new("Clouds")
        clouds.Cover = 0.88
        clouds.Density = 0.92
        clouds.Color = Color3.fromRGB(80, 58, 62)
        clouds.Parent = Terrain
    end
    
    ----------------------------------------------------------------------
    -- NIEBLA BAJA, BRASAS Y CENIZA
    ----------------------------------------------------------------------
    local function buildAtmosphereFX(parent)
        for gx = -360, 360, 240 do
            for gz = -700, 160, 240 do
                local fog = zone(parent, CFrame.new(gx, heightAt(gx, gz) + 6, gz), Vector3.new(260, 14, 260))
                emitter(fog, {
                Texture = "rbxasset://textures/particles/smoke_main.dds",
                Color = ColorSequence.new(Color3.fromRGB(120, 78, 80), Color3.fromRGB(70, 40, 44)),
                LightEmission = 0.05, LightInfluence = 0.7,
                Size = NumberSequence.new({ NSK(0, 40), NSK(1, 80) }),
                Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.3, 0.82), NSK(0.7, 0.86), NSK(1, 1) }),
                Lifetime = NumberRange.new(14, 22), Speed = NumberRange.new(1, 3), Rate = 5,
                RotSpeed = NumberRange.new(-6, 6), SpreadAngle = Vector2.new(180, 180),
                Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
                })
            end
        end
        for gx = -300, 300, 200 do
            for gz = -640, 160, 200 do
                local e = zone(parent, CFrame.new(gx, heightAt(gx, gz) + 28, gz), Vector3.new(220, 50, 220))
                emitter(e, {
                Texture = "rbxasset://textures/particles/sparkles_main.dds",
                Color = ColorSequence.new(C.Ember, Color3.fromRGB(255, 40, 10)),
                LightEmission = 1, LightInfluence = 0,
                Size = NumberSequence.new({ NSK(0, 0.45), NSK(1, 0) }),
                Transparency = NumberSequence.new({ NSK(0, 0), NSK(0.8, 0.2), NSK(1, 1) }),
                Lifetime = NumberRange.new(6, 12), Speed = NumberRange.new(2, 8), Rate = 9,
                SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(7, 5, 2),
                RotSpeed = NumberRange.new(-90, 90), EmissionDirection = Enum.NormalId.Top,
                Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
                })
                emitter(e, {
                Texture = "rbxasset://textures/particles/smoke_main.dds",
                Color = ColorSequence.new(Color3.fromRGB(90, 85, 88)),
                LightInfluence = 1,
                Size = NumberSequence.new(0.5),
                Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.2, 0.3), NSK(0.9, 0.4), NSK(1, 1) }),
                Lifetime = NumberRange.new(8, 14), Speed = NumberRange.new(0, 2), Rate = 14,
                Acceleration = Vector3.new(5, -3, 1), Shape = Enum.ParticleEmitterShape.Box,
                ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
                })
            end
        end
    end
    
    ----------------------------------------------------------------------
    -- EXTRAS: arboles muertos, calaveras, cascos, catapultas, barricadas
    ----------------------------------------------------------------------
    local WOOD_DARK = Color3.fromRGB(36, 27, 25)
    local BONE = Color3.fromRGB(190, 182, 165)
    
    local function deadTree(parent, pos, height)
        local seg = 6
        local cur = CFrame.new(pos - Vector3.new(0, 1.5, 0))
        * CFrame.Angles(rng:NextNumber(-0.12, 0.12), rng:NextNumber(0, 6.28), rng:NextNumber(-0.12, 0.12))
        local r = height * 0.06 + 0.8
        for i = 1, seg do
            local h = height / seg
            local rr = r * (1 - (i - 1) / seg * 0.7)
            cyl(parent, rr, h + 0.4, cur * CFrame.new(0, h / 2, 0), shade(WOOD_DARK, rng:NextNumber(0, 0.3)), Enum.Material.Wood)
            if i >= 3 then
                for _ = 1, 2 do
                    local dir = CFrame.Angles(0, rng:NextNumber(0, 6.28), 0) * CFrame.Angles(0, 0, rng:NextNumber(0.6, 1.2))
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
    
    local function skull(parent, cf, s)
        P(parent, Vector3.new(1.1, 1.1, 1.3) * s, cf, BONE, Enum.Material.Slate, { Shape = Enum.Shape.Ball })
        P(parent, Vector3.new(0.7, 0.35, 0.8) * s, cf * CFrame.new(0, -0.55 * s, -0.3 * s), BONE, Enum.Material.Slate)
        for _, sx in ipairs({ -1, 1 }) do
            P(parent, Vector3.new(0.3, 0.3, 0.2) * s, cf * CFrame.new(sx * 0.28 * s, 0.05 * s, -0.6 * s),
            Color3.fromRGB(10, 8, 8), Enum.Material.SmoothPlastic, { Shape = Enum.Shape.Ball })
        end
    end
    
    local function bonePile(parent, pos)
        local g = groundAt(pos.X, pos.Z)
        for _ = 1, rng:NextInteger(2, 4) do
            local off = Vector3.new(rng:NextNumber(-3, 3), 0.6, rng:NextNumber(-3, 3))
            skull(parent, CFrame.new(g + off) * randRot(), rng:NextNumber(0.9, 1.5))
        end
        for _ = 1, rng:NextInteger(3, 6) do
            local off = Vector3.new(rng:NextNumber(-3.5, 3.5), 0.3, rng:NextNumber(-3.5, 3.5))
            local len = rng:NextNumber(2, 4)
            cyl(parent, 0.18, len, CFrame.new(g + off) * randRot() * CFrame.Angles(0, 0, math.pi / 2), BONE, Enum.Material.Slate)
        end
    end
    
    local function helmet(parent, pos)
        local g = groundAt(pos.X, pos.Z)
        local cf = CFrame.new(g.X, g.Y + 0.5, g.Z) * randRot()
        P(parent, Vector3.new(2.3, 2.3, 2.5), cf, shade(C.Iron, rng:NextNumber(0.1, 0.4)), Enum.Material.Metal, { Shape = Enum.Shape.Ball })
        P(parent, Vector3.new(1.6, 0.25, 0.3), cf * CFrame.new(0, 0.2, -1.15), Color3.fromRGB(8, 6, 6), Enum.Material.SmoothPlastic)
        P(parent, Vector3.new(0.3, 0.6, 2.4), cf * CFrame.new(0, 1.15, 0), C.Banner, Enum.Material.Fabric)
    end
    
    local function catapult(parent, pos)
        local g = groundAt(pos.X, pos.Z)
        local cf = CFrame.new(g.X, g.Y + 0.5, g.Z)
        * CFrame.Angles(rng:NextNumber(-0.1, 0.1), rng:NextNumber(0, 6.28), rng:NextNumber(-0.15, 0.15))
        local wood = Color3.fromRGB(58, 40, 30)
        P(parent, Vector3.new(14, 1.4, 8), cf * CFrame.new(0, 2.6, 0), wood, Enum.Material.Wood)
        for _, z in ipairs({ -3.6, 3.6 }) do
            P(parent, Vector3.new(14, 1.2, 1.2), cf * CFrame.new(0, 3.6, z), shade(wood, 0.15), Enum.Material.Wood)
            P(parent, Vector3.new(1.3, 9, 1.3), cf * CFrame.new(-1, 7, z), wood, Enum.Material.Wood)
        end
        for _, x in ipairs({ -5, 5 }) do
            for _, z in ipairs({ -4.6, 4.6 }) do
                cyl(parent, 2.4, 0.8, cf * CFrame.new(x, 2.4, z) * CFrame.Angles(math.pi / 2, 0, 0), shade(wood, 0.25), Enum.Material.Wood)
            end
        end
        P(parent, Vector3.new(1.4, 1.4, 16), cf * CFrame.new(-1, 11, 0) * CFrame.Angles(math.rad(rng:NextNumber(20, 55)), 0, 0), shade(wood, 0.1), Enum.Material.Wood)
        rubble(parent, g, 5, 10, 2.5)
    end
    
    local function barricade(parent, pos, length, yaw)
        local rot = CFrame.Angles(0, yaw, 0)
        local prevTop
        local n = math.floor(length / 3)
        for i = 0, n do
            local o = (rot * CFrame.new(i * 3 - length / 2, 0, 0)).Position
            local g = groundAt(pos.X + o.X, pos.Z + o.Z)
            for _, side in ipairs({ -1, 1 }) do
                local dir = (rot * CFrame.Angles(0, 0, math.rad(side * 35))).UpVector
                local a = g - Vector3.new(0, 0.6, 0)
                local b = g + dir * 8
                beam(parent, a, b, 0.9, shade(Color3.fromRGB(58, 40, 30), rng:NextNumber(0, 0.3)), Enum.Material.Wood)
                beam(parent, b, b + dir * 1.6, 0.4, shade(C.Iron, 0.2), Enum.Material.Metal)
            end
            local mid = g + Vector3.new(0, 2.6, 0)
            if prevTop then
                beam(parent, prevTop, mid, 0.7, Color3.fromRGB(48, 34, 26), Enum.Material.Wood)
            end
            prevTop = mid
        end
    end
    
    ----------------------------------------------------------------------
    -- SPAWN SEGURO + PANTALLA DE CARGA + RED DE SEGURIDAD
    ----------------------------------------------------------------------
    local SPAWN_X, SPAWN_Z = 10, 190
    local HOLD_Y = 520
    local spawnLoc, holdFolder
    local loadingGuis = {}
    local loadingDone = false
    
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
            title.Text = "CAMPO DE BATALLA"
            title.TextScaled = true
            title.TextColor3 = Color3.fromRGB(220, 40, 30)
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
    
    setStatus = function(text)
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
    
    local function createSpawn()
        holdFolder = Instance.new("Folder")
        holdFolder.Name = "HoldArea"
        holdFolder.Parent = World
        local function hold(size, cf, visible)
            local p = Instance.new("Part")
            p.Anchored = true
            p.Size = size
            p.CFrame = cf
            p.Color = Color3.fromRGB(30, 26, 28)
            p.Material = Enum.Material.Slate
            p.Transparency = visible and 0 or 1
            p.Parent = holdFolder
        end
        hold(Vector3.new(90, 2, 90), CFrame.new(SPAWN_X, HOLD_Y - 1, SPAWN_Z), true)
        hold(Vector3.new(90, 40, 2), CFrame.new(SPAWN_X, HOLD_Y + 19, SPAWN_Z - 45), false)
        hold(Vector3.new(90, 40, 2), CFrame.new(SPAWN_X, HOLD_Y + 19, SPAWN_Z + 45), false)
        hold(Vector3.new(2, 40, 90), CFrame.new(SPAWN_X - 45, HOLD_Y + 19, SPAWN_Z), false)
        hold(Vector3.new(2, 40, 90), CFrame.new(SPAWN_X + 45, HOLD_Y + 19, SPAWN_Z), false)
        
        spawnLoc = Instance.new("SpawnLocation")
        spawnLoc.Anchored = true
        spawnLoc.Size = Vector3.new(8, 1, 8)
        spawnLoc.CFrame = CFrame.new(SPAWN_X, HOLD_Y + 0.5, SPAWN_Z)
        spawnLoc.Transparency = 1
        spawnLoc.CanCollide = false
        spawnLoc.Neutral = true
        spawnLoc.Duration = 0
        spawnLoc.Parent = World
    end
    
    local function finalizeSpawn()
        local g = groundAt(SPAWN_X, SPAWN_Z)
        
        -- muros invisibles en los bordes del mapa
        local wallH = 900
        local midX = (CONFIG.MinX + CONFIG.MaxX) / 2
        local midZ = (CONFIG.MinZ + CONFIG.MaxZ) / 2
        local spanX = CONFIG.MaxX - CONFIG.MinX + 40
        local spanZ = CONFIG.MaxZ - CONFIG.MinZ + 40
        local wallProps = { Transparency = 1, CastShadow = false }
        P(World, Vector3.new(spanX, wallH, 4), CFrame.new(midX, 300, CONFIG.MinZ - 4), Color3.new(0, 0, 0), Enum.Material.SmoothPlastic, wallProps)
        P(World, Vector3.new(spanX, wallH, 4), CFrame.new(midX, 300, CONFIG.MaxZ + 4), Color3.new(0, 0, 0), Enum.Material.SmoothPlastic, wallProps)
        P(World, Vector3.new(4, wallH, spanZ), CFrame.new(CONFIG.MinX - 4, 300, midZ), Color3.new(0, 0, 0), Enum.Material.SmoothPlastic, wallProps)
        P(World, Vector3.new(4, wallH, spanZ), CFrame.new(CONFIG.MaxX + 4, 300, midZ), Color3.new(0, 0, 0), Enum.Material.SmoothPlastic, wallProps)
        
        -- mover el spawn al suelo real y bajar a los jugadores
        if spawnLoc then
            spawnLoc.CFrame = CFrame.new(g.X, math.max(g.Y + 0.5, 10), g.Z)
        end
        for _, plr in ipairs(Players:GetPlayers()) do
            local ch = plr.Character
            if ch then
                pcall(function()
                    ch:PivotTo(CFrame.new(g.X, g.Y + 6, g.Z))
                end)
            end
        end
        if holdFolder then
            holdFolder:Destroy()
        end
        
        -- quitar pantalla de carga
        loadingDone = true
        -- AVISO: PowerSystem y PowerClient esperan este atributo para arrancar.
        -- Antes ningun script lo marcaba y la pantalla de poderes tardaba 300s
        -- (o no salia nunca si el campo fallaba). Se marca aqui, al bajar al suelo.
        Workspace:SetAttribute("BattlefieldReady", true)
        for _, e in pairs(loadingGuis) do
            pcall(function()
                TweenService:Create(e.frame, TweenInfo.new(1.5), { BackgroundTransparency = 1 }):Play()
                for _, l in ipairs(e.labels) do
                    TweenService:Create(l, TweenInfo.new(1.2), { TextTransparency = 1 }):Play()
                end
                Debris:AddItem(e.gui, 2)
            end)
        end
        
        -- red de seguridad: si alguien cae al vacio, volver al spawn
        task.spawn(function()
            while true do
                task.wait(0.5)
                for _, plr in ipairs(Players:GetPlayers()) do
                    local ch = plr.Character
                    local root = ch and ch:FindFirstChild("HumanoidRootPart")
                    if root and root.Position.Y < -45 then
                        local gg = groundAt(SPAWN_X, SPAWN_Z)
                        pcall(function()
                            ch:PivotTo(CFrame.new(gg.X, gg.Y + 6, gg.Z))
                        end)
                    end
                end
            end
        end)
    end
    
    ----------------------------------------------------------------------
    -- CONSTRUCCION PRINCIPAL
    ----------------------------------------------------------------------
    local function main()
        pcall(function()
            for _, inst in ipairs(Workspace:GetChildren()) do
                if inst.Name == "Baseplate" or inst:IsA("SpawnLocation") then
                    inst:Destroy()
                end
            end
        end)
        
        -- primero un spawn seguro en el aire, para que nadie caiga mientras se construye
        createSpawn()
        startLoading()
        
        runStep("Iluminacion", setupLighting)
        runStep("Terreno", buildTerrain)
        
        local fRuins = folder("Ruins")
        local fCastle = folder("Castle")
        local fSky = folder("Sky")
        local fProps = folder("Props")
        local fFX = folder("FX")
        
        local castleGround = groundAt(CONFIG.CastlePos.X, CONFIG.CastlePos.Z)
        local castleTopY
        
        runStep("Castillo", function()
            castleTopY = buildCastle(fCastle, castleGround)
        end)
        
        runStep("Coliseo derruido (izquierda)", function()
            local center = Vector3.new(-250, 0, -290)
            local Rr = 190
            for k = 0, 10 do
                if rng:NextNumber() > 0.18 then
                    local a = math.rad(110 + k * 22)
                    local pos = groundAt(center.X + math.cos(a) * Rr, center.Z + math.sin(a) * Rr)
                    local yaw = math.atan2(-math.cos(a), -math.sin(a))
                    local total = 4 * 19 + 5
                    local cf = CFrame.new(pos - Vector3.new(0, 2, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.new(-total / 2, 0, 0)
                    arcade(fRuins, cf, 4, 19, rng:NextNumber(30, 44), 12, rng:NextNumber(0.15, 0.55))
                end
            end
        end)
        
        runStep("Acueductos del campo medio", function()
            local rows = { { -120, -330 }, { 160, -400 }, { -40, -470 }, { 90, -250 } }
            for _, rw in ipairs(rows) do
                local pos = groundAt(rw[1], rw[2])
                local cf = CFrame.new(pos - Vector3.new(0, 2, 0)) * CFrame.Angles(0, math.rad(rng:NextNumber(-12, 12)), 0)
                arcade(fRuins, cf, 5, 20, rng:NextNumber(30, 40), 12, rng:NextNumber(0.2, 0.5))
            end
        end)
        
        runStep("Gran ruina derecha", function()
            local pos = groundAt(318, -240)
            local cf = CFrame.new(pos - Vector3.new(0, 3, 0)) * CFrame.Angles(0, math.rad(-80), 0)
            arcade(fRuins, cf, 3, 26, 52, 18, 0.18)
            brokenTower(fRuins, groundAt(300, -170) - Vector3.new(0, 2, 0), 22, 96, 22)
            brokenTower(fRuins, groundAt(-330, -120) - Vector3.new(0, 2, 0), 18, 70, 18)
            brokenTower(fRuins, groundAt(210, -480) - Vector3.new(0, 2, 0), 16, 84, 16)
            -- plataforma con brasero
            local bp = groundAt(285, -95)
            P(fRuins, Vector3.new(34, 6, 34), CFrame.new(bp + Vector3.new(0, 0, 0)), stone(C.StoneDark), Enum.Material.Cobblestone)
            P(fRuins, Vector3.new(26, 5, 26), CFrame.new(bp + Vector3.new(0, 5, 0)), stone(), Enum.Material.Cobblestone)
            brazier(fProps, bp + Vector3.new(0, 7.5, 0), 1.3)
        end)
        
        runStep("Torres y columnas sueltas", function()
            for _ = 1, 12 do
                local x, z = rng:NextNumber(-340, 340), rng:NextNumber(-440, 180)
                local g = groundAt(x, z)
                local h = rng:NextNumber(14, 34)
                cyl(fRuins, 3.2, h, CFrame.new(g + Vector3.new(0, h / 2 - 1, 0)) * CFrame.Angles(rng:NextNumber(-0.08, 0.08), 0, rng:NextNumber(-0.08, 0.08)),
                stone(), Enum.Material.Cobblestone)
                rubble(fRuins, g, 4, 8, 3)
            end
        end)
        
        runStep("Escombros", function()
            rubble(fProps, Vector3.new(0, 0, -150), CONFIG.RubbleCount, 380, 4.5)
            for _ = 1, 24 do -- losas grandes
                local x, z = rng:NextNumber(-300, 300), rng:NextNumber(-400, 220)
                local g = groundAt(x, z)
                local s = rng:NextNumber(8, 18)
                P(fProps, Vector3.new(s, s * 0.45, s * 0.8), CFrame.new(g.X, g.Y + 1, g.Z) * randRot(), stone(C.StoneDark), Enum.Material.Slate)
            end
        end)
        
        runStep("Espadas, escudos y lanzas", function()
            for i = 1, CONFIG.SwordCount do
                local x = (rng:NextNumber() + rng:NextNumber() - 1) * 290
                local z = -120 + (rng:NextNumber() + rng:NextNumber() - 1) * 330
                local g, n = groundAt(x, z)
                local s = rng:NextNumber(0.8, 1.4)
                if i % 17 == 0 then
                    s = rng:NextNumber(2.4, 3.6) -- espadas gigantes
                end
                local tilt = CFrame.Angles(rng:NextNumber(-0.45, 0.45), rng:NextNumber(0, 6.28), rng:NextNumber(-0.45, 0.45))
                sword(fProps, CFrame.new(g - Vector3.new(0, 1.6 * s, 0)) * tilt, s, i % 11 == 0)
            end
            for _ = 1, CONFIG.ShieldCount do
                shield(fProps, Vector3.new(rng:NextNumber(-300, 300), 0, rng:NextNumber(-380, 200)), rng:NextNumber(1.6, 2.6))
            end
            for _ = 1, 80 do
                brokenSpear(fProps, Vector3.new(rng:NextNumber(-300, 300), 0, rng:NextNumber(-380, 200)))
            end
        end)
        
        runStep("Estandartes", function()
            -- estandarte gigante de primer plano
            local gp = groundAt(-62, 120)
            banner(fProps, CFrame.new(gp - Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0.3, math.rad(14)), 62, 18, 36)
            local bigRock = groundAt(-70, 128)
            P(fProps, Vector3.new(30, 14, 24), CFrame.new(bigRock.X, bigRock.Y + 2, bigRock.Z) * CFrame.Angles(0.1, 0.5, 0.15), stone(C.StoneDark), Enum.Material.Slate)
            for _ = 1, CONFIG.Banners do
                local x, z = rng:NextNumber(-320, 320), rng:NextNumber(-460, 160)
                local g = groundAt(x, z)
                local h = rng:NextNumber(24, 40)
                banner(fProps, CFrame.new(g - Vector3.new(0, 1, 0)) * CFrame.Angles(rng:NextNumber(-0.08, 0.08), rng:NextNumber(0, 6.28), rng:NextNumber(-0.14, 0.14)),
                h, rng:NextNumber(8, 12), rng:NextNumber(14, 24))
            end
            -- estandartes gigantes en la muralla del castillo
            for _, sx in ipairs({ -70, -35, 35, 70 }) do
                local g = groundAt(CONFIG.CastlePos.X + sx, CONFIG.CastlePos.Z + 112)
                banner(fProps, CFrame.new(g - Vector3.new(0, 1, 0)), 56, 14, 30)
            end
        end)
        
        runStep("Braseros del campo", function()
            for _ = 1, 9 do
                local x, z = rng:NextNumber(-260, 260), rng:NextNumber(-400, 120)
                brazier(fProps, groundAt(x, z), 1)
            end
            -- columnas de humo de ruinas ardiendo
            for _ = 1, 7 do
                local x, z = rng:NextNumber(-300, 300), rng:NextNumber(-450, 80)
                local g = groundAt(x, z)
                local f = zone(fFX, CFrame.new(g + Vector3.new(0, 4, 0)), Vector3.new(10, 4, 10))
                local fire = Instance.new("Fire")
                fire.Size = 22
                fire.Heat = 18
                fire.Color = Color3.fromRGB(255, 110, 30)
                fire.SecondaryColor = Color3.fromRGB(190, 20, 10)
                fire.Parent = f
                light(f, C.Ember, 50, 4)
                emitter(f, {
                Texture = "rbxasset://textures/particles/smoke_main.dds",
                Color = ColorSequence.new(Color3.fromRGB(30, 26, 28)),
                LightInfluence = 1,
                Size = NumberSequence.new({ NSK(0, 10), NSK(1, 48) }),
                Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.15, 0.45), NSK(1, 1) }),
                Lifetime = NumberRange.new(10, 16), Speed = NumberRange.new(10, 18), Rate = 8,
                RotSpeed = NumberRange.new(-12, 12), SpreadAngle = Vector2.new(10, 10),
                EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(7, 0, 0),
                })
            end
        end)
        
        runStep("Vortice rojo", function()
            local vcenter = Vector3.new(CONFIG.CastlePos.X, 470, CONFIG.CastlePos.Z - 20)
            local vcf = buildVortex(fSky, vcenter)
            startLightning(vcenter, vcf)
        end)
        
        runStep("Rocas flotantes y cadenas", function()
            local rocks = {}
            for i = 1, CONFIG.FloatingRocks do
                local pos = Vector3.new(
                CONFIG.CastlePos.X + rng:NextNumber(-230, 230),
                (castleTopY or 100) + rng:NextNumber(130, 340),
                CONFIG.CastlePos.Z + rng:NextNumber(-120, 160))
                local size = (i <= 3) and rng:NextNumber(36, 52) or rng:NextNumber(12, 30)
                table.insert(rocks, floatingRock(fSky, pos, size))
            end
            -- cadenas gigantes: castillo <-> ruinas laterales, y rocas <-> torres
            local y0 = castleTopY or 100
            local cx, cz = CONFIG.CastlePos.X, CONFIG.CastlePos.Z
            chain(fSky, Vector3.new(cx + 40, y0 + 120, cz + 60), Vector3.new(300, y0 + 60, -230), 40, 7, 3.2)
            chain(fSky, Vector3.new(cx - 40, y0 + 130, cz + 40), Vector3.new(-250, y0 + 50, -300), 36, 7, 3.2)
            chain(fSky, Vector3.new(cx + 70, y0 + 90, cz + 80), Vector3.new(210, y0 + 20, -470), 28, 7, 2.8)
            chain(fSky, Vector3.new(cx - 70, y0 + 100, cz + 70), Vector3.new(-330, y0 + 10, -120), 30, 7, 2.8)
            for i = 1, math.min(4, #rocks) do
                local rp = rocks[i].Position
                local tp = Vector3.new(cx + rng:NextNumber(-60, 60), y0 + rng:NextNumber(120, 190), cz + rng:NextNumber(-40, 40))
                chain(fSky, rp - Vector3.new(0, 6, 0), tp, 14, 6, 2.2)
            end
            -- fragmentos pequenos flotando
            for _ = 1, 45 do
                local pos = Vector3.new(cx + rng:NextNumber(-300, 300), y0 + rng:NextNumber(60, 380), cz + rng:NextNumber(-180, 260))
                local s = rng:NextNumber(2, 9)
                local p = P(fSky, Vector3.new(s, s * 0.7, s * 0.9), CFrame.new(pos) * randRot(), stone(C.StoneDark), Enum.Material.Slate, { CanCollide = false })
                TweenService:Create(p, TweenInfo.new(rng:NextNumber(5, 9), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
                { CFrame = p.CFrame * CFrame.new(0, rng:NextNumber(3, 9), 0) * CFrame.Angles(0, math.rad(40), math.rad(15)) }):Play()
            end
        end)
        
        runStep("Arboles muertos, huesos y maquinas de asedio", function()
            for _ = 1, 40 do
                local x, z = rng:NextNumber(-380, 380), rng:NextNumber(-470, 210)
                deadTree(fProps, groundAt(x, z), rng:NextNumber(18, 42))
            end
            for _ = 1, 70 do
                bonePile(fProps, Vector3.new(rng:NextNumber(-320, 320), 0, rng:NextNumber(-400, 210)))
            end
            for _ = 1, 45 do
                helmet(fProps, Vector3.new(rng:NextNumber(-300, 300), 0, rng:NextNumber(-400, 210)))
            end
            for _ = 1, 6 do
                catapult(fProps, Vector3.new(rng:NextNumber(-250, 250), 0, rng:NextNumber(-380, 60)))
            end
            for _ = 1, 10 do
                barricade(fProps, Vector3.new(rng:NextNumber(-260, 260), 0, rng:NextNumber(-380, 100)),
                rng:NextNumber(18, 36), rng:NextNumber(0, 3.14))
            end
        end)
        
        runStep("Plaza de combate y puente de piedra", function()
            local arena = folder("CombatArchitecture")
            local center = Vector3.new(10,8,160)
            -- Retira decoración dispersa que invada la plataforma, no el castillo ni el terreno.
            for _, item in ipairs(fProps:GetChildren()) do
                if item:IsA("BasePart") and inPlaza(item.Position.X,item.Position.Z,2) then
                    item:Destroy()
                end
            end
            cyl(arena,52,2,CFrame.new(center+Vector3.new(0,-0.15,0)),C.StoneDark,Enum.Material.Cobblestone)
            cyl(arena,48,0.6,CFrame.new(center+Vector3.new(0,0.96,0)),Color3.fromRGB(77,72,79),Enum.Material.Slate)
            -- Marcas de piedra a ras de suelo, sin colisión.
            for i=0,31 do
                local a=i/32*math.pi*2
                local cf=CFrame.new(center+Vector3.new(math.sin(a)*44,1.28,math.cos(a)*44))*CFrame.Angles(0,a,0)
                P(arena,Vector3.new(7.5,0.08,1.3),cf,C.Iron,Enum.Material.Metal,{CanCollide=false,CanQuery=false})
                if i%8==2 or i%8==6 then
                    local b=center+Vector3.new(math.sin(a)*50,1.15,math.cos(a)*50)
                    cyl(arena,2.5,5,CFrame.new(b+Vector3.new(0,2.5,0)),stone(C.StoneDark),Enum.Material.Slate)
                    brazier(arena,b+Vector3.new(0,5,0),0.65)
                end
            end
            -- Entrada norte, sur, este y oeste con bordes suavizados.
            for _, v in ipairs({Vector3.xAxis,-Vector3.xAxis,Vector3.zAxis,-Vector3.zAxis}) do
                for step=0,3 do
                    local pt=center+v*(49+step*2)
                    local gy=groundAt(pt.X,pt.Z).Y
                    local top=math.max(gy+0.2,9.15-step*0.35)
                    local cf=CFrame.lookAt(Vector3.new(pt.X,top-0.35,pt.Z),Vector3.new(pt.X,top-0.35,pt.Z)+v)
                    P(arena,Vector3.new(12,0.7,2.2),cf,stone(C.StoneWarm),Enum.Material.Cobblestone)
                end
            end
            -- Puente transitable sobre el río: tablero, muros laterales, apoyos y remates.
            local z=80
            local rx=70+28*math.sin(z/38)+10*math.sin(z/11)
            local left=groundAt(rx-15,z); local right=groundAt(rx+15,z)
            local deckY=math.max(left.Y,right.Y)+1.2
            P(arena,Vector3.new(30,1.4,11),CFrame.new(rx,deckY-0.7,z),C.StoneWarm,Enum.Material.Cobblestone)
            for _, side in ipairs({-1,1}) do
                P(arena,Vector3.new(30,2,0.8),CFrame.new(rx,deckY+1,z+side*5.1),C.StoneDark,Enum.Material.Slate)
                for x=-12,12,6 do
                    P(arena,Vector3.new(1.5,2.6,1.5),CFrame.new(rx+x,deckY+1.3,z+side*5.1),C.Stone,Enum.Material.Cobblestone)
                end
                local g=side==-1 and left or right
                local rampEnd=groundAt(rx+side*23,z)
                local a=Vector3.new(rx+side*15,deckY-0.35,z)
                local b=Vector3.new(rampEnd.X,rampEnd.Y+0.15,z)
                P(arena,Vector3.new(11,0.7,(b-a).Magnitude+0.2),CFrame.lookAt((a+b)/2,b),C.StoneWarm,Enum.Material.Cobblestone)
            end
        end)

        runStep("Niebla, brasas y ceniza", function()
            buildAtmosphereFX(fFX)
        end)
        
        runStep("Spawn final, muros y red de seguridad", finalizeSpawn)
        
        -- por si finalizeSpawn fallo antes de marcarlo: el campo ya termino
        Workspace:SetAttribute("BattlefieldReady", true)
        
        print("[Battlefield] CAMPO DE BATALLA COMPLETO")
    end
    
    task.spawn(function()
        local ok, err = xpcall(main, debug.traceback)
        if not ok then
            warn("[Battlefield] ERROR FATAL: " .. tostring(err))
        end
    end)
    
