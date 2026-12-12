--[[
POWER CLIENT  (LocalScript)  -- TODO EN UN SOLO ARCHIVO, SIN MODULESCRIPTS
------------------------------------------------------------
DONDE PONERLO: StarterPlayer > StarterPlayerScripts -> LocalScript
Nombre sugerido: PowerClient

Necesita solamente:
* ServerScriptService > PowerSystem (Script)

Incluye: efectos visuales de las cadenas, pantalla de seleccion
cinematografica y la barra de 4 botones circulares.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
-- ===== EFECTOS VISUALES (antes era el ModuleScript PowerVFX) =====
local VFX = (function()
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local TweenService = game:GetService("TweenService")
    local Debris = game:GetService("Debris")
    local Lighting = game:GetService("Lighting")
    local Workspace = game:GetService("Workspace")
    local Terrain = Workspace.Terrain
    
    local VFX = {}
    local LocalPlayer = Players.LocalPlayer
    
    local RED = Color3.fromRGB(255, 48, 32)
    local EMBER = Color3.fromRGB(255, 150, 50)
    local DARK = Color3.fromRGB(56, 54, 60)
    local PI2 = math.pi * 2
    local rnd = Random.new()
    
    local fxFolder = Workspace:FindFirstChild("ClientFX") or Instance.new("Folder")
    fxFolder.Name = "ClientFX"
    fxFolder.Parent = Workspace
    
    ----------------------------------------------------------------------
    -- UTILIDADES
    ----------------------------------------------------------------------
    local groundParams = RaycastParams.new()
    groundParams.FilterType = Enum.RaycastFilterType.Include
    groundParams.FilterDescendantsInstances = { Terrain }
    
    local function groundAt(x, z, fromY)
        local r = Workspace:Raycast(Vector3.new(x, fromY or 500, z), Vector3.new(0, -1200, 0), groundParams)
        return r and r.Position or Vector3.new(x, 0, z)
    end
    
    local function lerp(a, b, t)
        return a + (b - a) * t
    end
    
    local function clamp01(x)
        return math.clamp(x, 0, 1)
    end
    
    local function easeOut(t)
        t = clamp01(t)
        return 1 - (1 - t) * (1 - t)
    end
    
    local function easeIn(t)
        t = clamp01(t)
        return t * t
    end
    
    local function rootOf(model)
        return model and model.Parent and model:FindFirstChild("HumanoidRootPart")
    end
    
    local function findPart(model, names)
        for _, n in ipairs(names) do
            local p = model:FindFirstChild(n)
            if p then
                return p
            end
        end
    end
    
    local function srcFn(char, names)
        local root = rootOf(char)
        local part = findPart(char, names)
        return function()
            if part and part.Parent then
                return part.Position
            end
            return root and root.Position or Vector3.zero
        end
    end
    
    local function isLocal(char)
        return char ~= nil and char == LocalPlayer.Character
    end
    
    local function newPart(size, cf, color, material, shape, transparency)
        local p = Instance.new("Part")
        p.Anchored = true
        p.CanCollide = false
        p.CanQuery = false
        p.CanTouch = false
        p.CastShadow = false
        p.Size = size
        p.CFrame = cf
        p.Color = color
        p.Material = material or Enum.Material.Neon
        p.Transparency = transparency or 0
        if shape then
            p.Shape = shape
        end
        p.Parent = fxFolder
        return p
    end
    
    ----------------------------------------------------------------------
    -- CAMARA: temblor, FOV y pulso de color
    ----------------------------------------------------------------------
    local camera = Workspace.CurrentCamera
    local BASE_FOV = camera.FieldOfView
    local shakeAmp, shakeK = 0, 3
    
    local function shake(power, dur)
        shakeAmp = math.max(shakeAmp, power)
        shakeK = 3 / math.max(dur or 0.6, 0.2)
    end
    
    local function shakeAt(pos, power, dur)
        local cam = Workspace.CurrentCamera
        if not cam then
            return
        end
        local scale = clamp01(1 - (cam.CFrame.Position - pos).Magnitude / 240)
        if scale > 0.05 then
            shake(power * scale, dur)
        end
    end
    
    RunService:BindToRenderStep("PowerShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
        if shakeAmp > 0.01 then
            local cam = Workspace.CurrentCamera
            local a = shakeAmp
            cam.CFrame = cam.CFrame
            * CFrame.Angles(rnd:NextNumber(-1, 1) * a * 0.009, rnd:NextNumber(-1, 1) * a * 0.009, rnd:NextNumber(-1, 1) * a * 0.005)
            * CFrame.new(rnd:NextNumber(-1, 1) * a * 0.04, rnd:NextNumber(-1, 1) * a * 0.04, 0)
            shakeAmp = shakeAmp * math.exp(-dt * shakeK)
        else
            shakeAmp = 0
        end
    end)
    
    local function fovTo(value, t)
        local cam = Workspace.CurrentCamera
        TweenService:Create(cam, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = value }):Play()
    end
    
    local cc = Lighting:FindFirstChild("PowerCC")
    if not cc then
        cc = Instance.new("ColorCorrectionEffect")
        cc.Name = "PowerCC"
        cc.Parent = Lighting
    end
    
    local function pulse(brightness, tint, dur)
        if not cc.Parent then
            cc=Instance.new("ColorCorrectionEffect")
            cc.Name="PowerCC"
            cc.Parent=Lighting
        end
        cc.Brightness = brightness
        cc.TintColor = tint or Color3.new(1, 1, 1)
        TweenService:Create(cc, TweenInfo.new(dur or 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Brightness = 0, TintColor = Color3.new(1, 1, 1) }):Play()
    end
    
    local function pulseAt(pos, brightness, tint, dur)
        local cam = Workspace.CurrentCamera
        local scale = clamp01(1 - (cam.CFrame.Position - pos).Magnitude / 160)
        if scale > 0.1 then
            pulse(brightness * scale, tint, dur)
        end
    end
    
    ----------------------------------------------------------------------
    -- GESTOR DE EFECTOS (un solo bucle para todo)
    ----------------------------------------------------------------------
    local active = {}
    
    local function spawnEffect(def)
        def.t0 = os.clock()
        table.insert(active, def)
        return def
    end
    
    RunService.RenderStepped:Connect(function(dt)
        for i = #active, 1, -1 do
            local d = active[i]
            local e = os.clock() - d.t0
            local ok, done = pcall(d.update, e, dt)
            if not ok then
                warn("[PowerVFX] " .. tostring(done))
            end
            if not ok or done or e >= d.duration then
                if d.cleanup then
                    pcall(d.cleanup)
                end
                table.remove(active, i)
            end
        end
    end)
    
    ----------------------------------------------------------------------
    -- PARTICULAS, ANILLOS, LUCES, ESCOMBROS, GRIETAS
    ----------------------------------------------------------------------
    local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
    local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
    local TEX_FIRE = "rbxasset://textures/particles/fire_main.dds"
    
    local function emitterPart(pos)
        local p = newPart(Vector3.one, CFrame.new(pos), Color3.new(), Enum.Material.SmoothPlastic, nil, 1)
        return p
    end
    
    local function sparkBurst(pos, count, speed, size)
        local p = emitterPart(pos)
        local e = Instance.new("ParticleEmitter")
        e.Texture = TEX_SPARK
        e.Color = ColorSequence.new(Color3.fromRGB(255, 230, 160), RED)
        e.LightEmission = 1
        e.LightInfluence = 0
        e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size or 1.2), NumberSequenceKeypoint.new(1, 0) })
        e.Lifetime = NumberRange.new(0.4, 1.1)
        e.Speed = NumberRange.new(speed * 0.4, speed)
        e.SpreadAngle = Vector2.new(180, 180)
        e.Acceleration = Vector3.new(0, -70, 0)
        e.Rate = 0
        e.Parent = p
        e:Emit(count)
        Debris:AddItem(p, 1.6)
    end
    
    local function dustBurst(pos, count, size, speed)
        local p = emitterPart(pos)
        local e = Instance.new("ParticleEmitter")
        e.Texture = TEX_SMOKE
        e.Color = ColorSequence.new(Color3.fromRGB(110, 86, 84), Color3.fromRGB(46, 38, 40))
        e.LightInfluence = 0.7
        e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) })
        e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
        e.Lifetime = NumberRange.new(1.2, 2.4)
        e.Speed = NumberRange.new(speed * 0.4, speed)
        e.SpreadAngle = Vector2.new(75, 75)
        e.RotSpeed = NumberRange.new(-60, 60)
        e.Drag = 2
        e.Rate = 0
        e.EmissionDirection = Enum.NormalId.Top
        e.Parent = p
        e:Emit(count)
        Debris:AddItem(p, 3)
    end
    
    local function fireBurst(pos, count, size, speed)
        local p = emitterPart(pos)
        local e = Instance.new("ParticleEmitter")
        e.Texture = TEX_FIRE
        e.Color = ColorSequence.new(Color3.fromRGB(255, 200, 90), Color3.fromRGB(200, 25, 15))
        e.LightEmission = 1
        e.LightInfluence = 0
        e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 0.2) })
        e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
        e.Lifetime = NumberRange.new(0.5, 1.2)
        e.Speed = NumberRange.new(speed * 0.3, speed)
        e.SpreadAngle = Vector2.new(180, 180)
        e.Rate = 0
        e.Parent = p
        e:Emit(count)
        Debris:AddItem(p, 2)
    end
    
    local function flash(pos, color, range, brightness, dur)
        local p = emitterPart(pos)
        local l = Instance.new("PointLight")
        l.Color = color
        l.Range = math.clamp(range, 0, 60)
        l.Brightness = brightness
        l.Shadows = false
        l.Parent = p
        TweenService:Create(l, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
        Debris:AddItem(p, dur + 0.1)
    end
    
    -- anillo plano que se expande (onda de choque)
    local function ring(pos, color, endDiameter, dur, thickness)
        local p = newPart(Vector3.new(thickness or 0.6, 2, 2), CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2),
        color, Enum.Material.Neon, Enum.Shape.Cylinder, 0.15)
        TweenService:Create(p, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Size = Vector3.new(0.15, endDiameter, endDiameter), Transparency = 1 }):Play()
        Debris:AddItem(p, dur + 0.1)
    end
    
    -- esfera de energia que explota
    local function domeFlash(pos, color, endDiameter, dur)
        local p = newPart(Vector3.one * 2, CFrame.new(pos), color, Enum.Material.Neon, Enum.Shape.Ball, 0.25)
        TweenService:Create(p, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Size = Vector3.one * endDiameter, Transparency = 1 }):Play()
        Debris:AddItem(p, dur + 0.1)
    end
    
    local function debrisBurst(pos, count, power, maxSize)
        local gy = pos.Y
        local pieces = {}
        for _ = 1, count do
            local s = rnd:NextNumber(0.6, maxSize or 2)
            local p = newPart(Vector3.new(s, s * rnd:NextNumber(0.5, 1), s * rnd:NextNumber(0.7, 1.2)),
            CFrame.new(pos + Vector3.new(rnd:NextNumber(-3, 3), 0.5, rnd:NextNumber(-3, 3))) * CFrame.Angles(rnd:NextNumber(0, 6), rnd:NextNumber(0, 6), 0),
            DARK:Lerp(Color3.new(), rnd:NextNumber(0, 0.4)), Enum.Material.Slate, nil, 0)
            local a = rnd:NextNumber(0, PI2)
            local h = rnd:NextNumber(0.4, 1)
            table.insert(pieces, {
            part = p,
            vel = Vector3.new(math.cos(a) * power * (1 - h * 0.5), power * (0.6 + h), math.sin(a) * power * (1 - h * 0.5)),
            spin = Vector3.new(rnd:NextNumber(-8, 8), rnd:NextNumber(-8, 8), rnd:NextNumber(-8, 8)),
            })
        end
        spawnEffect({
        duration = 2.6,
        update = function(e, dt)
            for _, pc in ipairs(pieces) do
                local p = pc.part
                if p.Position.Y > gy + 0.3 or pc.vel.Y > 0 then
                    pc.vel += Vector3.new(0, -95 * dt, 0)
                    p.CFrame = CFrame.new(p.Position + pc.vel * dt) * (p.CFrame - p.Position)
                    * CFrame.Angles(pc.spin.X * dt, pc.spin.Y * dt, pc.spin.Z * dt)
                end
            end
            if e > 2 then
                for _, pc in ipairs(pieces) do
                    pc.part.Transparency = clamp01((e - 2) / 0.6)
                end
            end
        end,
        cleanup = function()
            for _, pc in ipairs(pieces) do
                pc.part:Destroy()
            end
        end,
        })
    end
    
    -- grietas incandescentes radiales en el suelo
    local function cracks(center, radius, count, life)
        local segs = {}
        for i = 1, count do
            local ang = (i / count) * PI2 + rnd:NextNumber(-0.2, 0.2)
            local cur = center
            local steps = rnd:NextInteger(5, 8)
            for s = 1, steps do
                local a2 = ang + rnd:NextNumber(-0.35, 0.35)
                local len = radius / steps * rnd:NextNumber(0.8, 1.2)
                local nxt = cur + Vector3.new(math.cos(a2) * len, 0, math.sin(a2) * len)
                local g0 = groundAt(cur.X, cur.Z, center.Y + 40)
                local g1 = groundAt(nxt.X, nxt.Z, center.Y + 40)
                local p0, p1 = g0 + Vector3.new(0, 0.25, 0), g1 + Vector3.new(0, 0.25, 0)
                local d = (p1 - p0).Magnitude
                if d > 0.1 then
                    local part = newPart(Vector3.new((steps - s + 1) / steps * 0.7 + 0.2, 0.15, d + 0.15),
                    CFrame.lookAt((p0 + p1) / 2, p1), s < 3 and Color3.fromRGB(255, 170, 70) or RED, Enum.Material.Neon, nil, 1)
                    table.insert(segs, { part = part, order = (i % 3) * 0.02 + s * 0.035 })
                end
                cur = nxt
            end
        end
        spawnEffect({
        duration = life,
        update = function(e)
            for _, sg in ipairs(segs) do
                if e < sg.order then
                    sg.part.Transparency = 1
                elseif e < life * 0.55 then
                    sg.part.Transparency = 0.05 + math.sin(e * 9 + sg.order * 40) * 0.08
                else
                    sg.part.Transparency = clamp01(0.1 + (e - life * 0.55) / (life * 0.45))
                end
            end
        end,
        cleanup = function()
            for _, sg in ipairs(segs) do
                sg.part:Destroy()
            end
        end,
        })
    end
    
    -- circulo magico en el suelo (contorno + circulos internos + rayos)
    local function sigil(center, radius, life, fadeAt)
        local parts = {}
        local function line(a, b, w)
            local ga, gb = groundAt(a.X, a.Z, center.Y + 60) + Vector3.new(0, 0.3, 0), groundAt(b.X, b.Z, center.Y + 60) + Vector3.new(0, 0.3, 0)
            local d = (gb - ga).Magnitude
            if d > 0.05 then
                table.insert(parts, newPart(Vector3.new(w, 0.12, d + 0.12), CFrame.lookAt((ga + gb) / 2, gb), RED, Enum.Material.Neon, nil, 0.1))
            end
        end
        local function circle(r, seg, w)
            for i = 0, seg - 1 do
                local a0, a1 = i / seg * PI2, (i + 1) / seg * PI2
                line(center + Vector3.new(math.cos(a0) * r, 0, math.sin(a0) * r), center + Vector3.new(math.cos(a1) * r, 0, math.sin(a1) * r), w)
            end
        end
        circle(radius, 56, 0.9)
        circle(radius * 0.62, 40, 0.5)
        circle(radius * 0.28, 24, 0.4)
        for i = 0, 7 do
            local a = i / 8 * PI2
            line(center + Vector3.new(math.cos(a) * radius * 0.28, 0, math.sin(a) * radius * 0.28),
            center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius), 0.35)
        end
        spawnEffect({
        duration = life,
        update = function(e)
            local k = e < 0.3 and (1 - e / 0.3) or 0
            local out = e > fadeAt and clamp01((e - fadeAt) / (life - fadeAt)) or 0
            local tr = clamp01(0.12 + k + out + math.sin(e * 10) * 0.06)
            for _, p in ipairs(parts) do
                p.Transparency = tr
            end
        end,
        cleanup = function()
            for _, p in ipairs(parts) do
                p:Destroy()
            end
        end,
        })
    end
    
    ----------------------------------------------------------------------
    -- CADENAS (eslabones procedurales con resplandor rojo)
    ----------------------------------------------------------------------
    local Group = {}
    Group.__index = Group
    
    function Group.new()
        local m = Instance.new("Model")
        m.Name = "ChainFX"
        m.Parent = fxFolder
        local h = Instance.new("Highlight")
        h.Adornee = m
        h.FillTransparency = 1
        h.OutlineColor = RED
        h.OutlineTransparency = 0.3
        h.DepthMode = Enum.HighlightDepthMode.Occluded
        h.Parent = m
        return setmetatable({ model = m }, Group)
    end
    
    function Group:Destroy()
        self.model:Destroy()
    end
    
    local Chain = {}
    Chain.__index = Chain
    
    function Chain.new(group, n, thick)
        local self = setmetatable({ n = n, thick = thick, links = {}, lens = {}, vis = {}, pts = table.create(n + 1) }, Chain)
        for i = 1, n do
            local p = Instance.new("Part")
            p.Anchored = true
            p.CanCollide = false
            p.CanQuery = false
            p.CanTouch = false
            p.CastShadow = false
            p.Material = Enum.Material.Metal
            p.Color = DARK:Lerp(Color3.new(), rnd:NextNumber(0, 0.25))
            p.Reflectance = 0.15
            p.Size = Vector3.new(thick * 0.55, thick * 0.32, thick * 1.5)
            p.Transparency = 1
            p.Parent = group.model
            self.links[i] = p
            self.lens[i] = 0
            self.vis[i] = false
        end
        local head = Instance.new("Part")
        head.Anchored = true
        head.CanCollide = false
        head.CanQuery = false
        head.CanTouch = false
        head.CastShadow = false
        head.Shape = Enum.Shape.Ball
        head.Material = Enum.Material.Neon
        head.Color = Color3.fromRGB(255, 120, 70)
        head.Size = Vector3.one * thick * 1.5
        head.Transparency = 1
        local l = Instance.new("PointLight")
        l.Color = RED
        l.Range = 10 + thick * 8
        l.Brightness = 2
        l.Shadows = false
        l.Parent = head
        local e = Instance.new("ParticleEmitter")
        e.Texture = TEX_SPARK
        e.Color = ColorSequence.new(Color3.fromRGB(255, 200, 120), RED)
        e.LightEmission = 1
        e.LightInfluence = 0
        e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5 + thick * 0.6), NumberSequenceKeypoint.new(1, 0) })
        e.Lifetime = NumberRange.new(0.3, 0.7)
        e.Speed = NumberRange.new(2, 9)
        e.SpreadAngle = Vector2.new(180, 180)
        e.Rate = 0
        e.Enabled = false
        e.Parent = head
        head.Parent = group.model
        self.head, self.emitter = head, e
        return self
    end
    
    -- fn(t) -> posicion (t de 0 a 1). Se muestra el tramo [a, b]. headAt: "a" o "b"
    function Chain:Set(fn, a, b, headAt)
        local n = self.n
        local pts = self.pts
        for i = 0, n do
            pts[i + 1] = fn(i / n)
        end
        local any = false
        for i = 1, n do
            local t0, t1 = (i - 1) / n, i / n
            local link = self.links[i]
            if t1 > a and t0 < b then
                local p0, p1 = pts[i], pts[i + 1]
                local d = p1 - p0
                local len = d.Magnitude
                if len > 0.001 then
                    if math.abs(len - self.lens[i]) > 0.05 then
                        self.lens[i] = len
                        link.Size = Vector3.new(self.thick * 0.55, self.thick * 0.32, len * 1.3 + 0.05)
                    end
                    link.CFrame = CFrame.lookAt((p0 + p1) / 2, p1) * CFrame.Angles(0, 0, (i % 2) * math.pi / 2)
                    if not self.vis[i] then
                        self.vis[i] = true
                        link.Transparency = 0
                    end
                    any = true
                end
            elseif self.vis[i] then
                self.vis[i] = false
                link.Transparency = 1
            end
        end
        if any then
            local tHead = headAt == "a" and a or b
            self.head.CFrame = CFrame.new(fn(clamp01(tHead)))
            self.head.Transparency = 0.15
            self.emitter.Enabled = true
        else
            self.head.Transparency = 1
            self.emitter.Enabled = false
        end
    end
    
    ----------------------------------------------------------------------
    -- GRILLETES SOBRE UN OBJETIVO (cadenas en espiral + aura roja)
    ----------------------------------------------------------------------
    local function makeShackle(g, target, count, thick)
        local root = rootOf(target)
        if not root then
            return nil
        end
        local o = { chains = {}, root = root }
        local gy = groundAt(root.Position.X, root.Position.Z, root.Position.Y + 10).Y
        for i = 1, count do
            table.insert(o.chains, {
            chain = Chain.new(g, 36, thick or 0.5),
            phase = i / count * PI2,
            y1 = -1.8 + (i - 1) / math.max(count - 1, 1) * 4.6,
            turns = 2.4 + rnd:NextNumber(0, 0.8),
            gy = gy,
            })
        end
        local hl = Instance.new("Highlight")
        hl.FillColor = Color3.fromRGB(255, 30, 20)
        hl.FillTransparency = 0.7
        hl.OutlineColor = Color3.fromRGB(255, 90, 60)
        hl.OutlineTransparency = 0.2
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Parent = target
        local light = Instance.new("PointLight")
        light.Color = RED
        light.Range = 18
        light.Brightness = 3
        light.Shadows = false
        light.Parent = root
        o.hl, o.light = hl, light
        
        function o:Update(e, a, b, sq)
            local c0 = self.root.Position
            for _, s in ipairs(self.chains) do
                s.chain:Set(function(t)
                    local ang = s.phase + t * s.turns * PI2
                    local r = lerp(5.5, 2.3, math.min(t * 2, 1)) * sq
                    local y = lerp(s.gy - c0.Y, s.y1, t)
                    return c0 + Vector3.new(math.cos(ang) * r, y, math.sin(ang) * r)
                end, a, b, "b")
            end
            self.hl.FillTransparency = 0.62 + math.sin(e * 12) * 0.14
            self.light.Brightness = 2.6 + math.sin(e * 16) * 1.4
        end
        
        function o:Destroy()
            if self.hl then
                self.hl:Destroy()
            end
            if self.light then
                self.light:Destroy()
            end
        end
        return o
    end
    
    ----------------------------------------------------------------------
    -- HABILIDAD 1: CADENA ATRAPADORA
    ----------------------------------------------------------------------
    function VFX.Grab(p)
        local caster, target = p.caster, p.target
        local cRoot, tRoot = rootOf(caster), rootOf(target)
        if not cRoot or not tRoot then
            return
        end
        local reach, lift, squeeze, slamT = p.reach, p.lift, p.squeeze, p.slam
        local tSqueeze0 = reach + lift
        local tHold = tSqueeze0 + squeeze
        local tRetract = tHold + slamT + 0.3
        local total = tRetract + 0.5
        local R0 = 2.4
        
        local g = Group.new()
        local srcs = {
        { fn = srcFn(caster, { "RightHand", "Right Arm" }), phase = 0, turns = 3.2, h0 = -2.2, h1 = 2.0, thick = 0.55 },
        { fn = srcFn(caster, { "LeftHand", "Left Arm" }), phase = math.pi, turns = 3.2, h0 = 2.0, h1 = -2.2, thick = 0.55 },
        { fn = srcFn(caster, { "UpperTorso", "Torso" }), phase = math.pi / 2, turns = 2.4, h0 = -0.5, h1 = 3.0, thick = 0.5 },
        }
        for _, s in ipairs(srcs) do
            local from = s.fn()
            local dist = (tRoot.Position - from).Magnitude
            local totalLen = dist + s.turns * PI2 * R0
            s.split = dist / totalLen
            s.chain = Chain.new(g, math.clamp(math.floor(totalLen / 1.5), 14, 90), s.thick)
            sparkBurst(from, 22, 40, 1.1)
            flash(from, RED, 16, 4, 0.4)
        end
        local feet = groundAt(cRoot.Position.X, cRoot.Position.Z, cRoot.Position.Y + 5) + Vector3.new(0, 0.4, 0)
        ring(feet, RED, 24, 0.5, 0.5)
        dustBurst(feet, 10, 10, 18)
        
        local hl = Instance.new("Highlight")
        hl.FillColor = Color3.fromRGB(255, 30, 20)
        hl.FillTransparency = 1
        hl.OutlineColor = Color3.fromRGB(255, 90, 60)
        hl.OutlineTransparency = 0.2
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Parent = target
        local light = Instance.new("PointLight")
        light.Color = RED
        light.Range = 18
        light.Brightness = 0
        light.Shadows = false
        light.Parent = tRoot
        
        if isLocal(caster) then
            fovTo(BASE_FOV - 12, 0.3)
        end
        local impacted = false
        
        spawnEffect({
        duration = total,
        update = function(e)
            if not rootOf(caster) or not rootOf(target) then
                return true
            end
            local c = tRoot.Position
            local b = easeOut(e / reach)
            if e > tRetract then
                b = 1 - easeIn((e - tRetract) / 0.4)
            end
            local sq = 1
            if e > tSqueeze0 and e <= tHold then
                sq = 1 - 0.3 * easeOut((e - tSqueeze0) / squeeze) + math.sin(e * 55) * 0.02
            elseif e > tHold then
                sq = lerp(0.7, 1.15, easeOut((e - tHold) / 0.2))
            end
            local rr = R0 * sq
            for _, s in ipairs(srcs) do
                local from = s.fn()
                local hook = c + Vector3.new(math.cos(s.phase) * rr, s.h0, math.sin(s.phase) * rr)
                local lineLen = (hook - from).Magnitude
                s.chain:Set(function(t)
                    if t < s.split then
                        local u = t / s.split
                        return from:Lerp(hook, u) + Vector3.new(0, math.sin(u * math.pi) * lineLen * 0.1, 0)
                    end
                    local u = (t - s.split) / (1 - s.split)
                    local ang = s.phase + u * s.turns * PI2
                    return c + Vector3.new(math.cos(ang) * rr, lerp(s.h0, s.h1, u), math.sin(ang) * rr)
                end, 0, b, "b")
            end
            if not impacted and e >= reach then
                impacted = true
                sparkBurst(c, 40, 50, 1.4)
                flash(c, RED, 24, 6, 0.5)
                shakeAt(c, 2.5, 0.4)
            end
            if e >= reach and e < tRetract then
                hl.FillTransparency = 0.62 + math.sin(e * 12) * 0.14
                light.Brightness = 2.5 + math.sin(e * 16) * 1.5
            else
                hl.FillTransparency = 1
                light.Brightness = 0
            end
        end,
        cleanup = function()
            g:Destroy()
            hl:Destroy()
            light:Destroy()
            if isLocal(caster) then
                fovTo(BASE_FOV, 0.5)
            end
        end,
        })
    end
    
    -- cadena que sale y no encuentra a nadie
    function VFX.Miss(p)
        local caster = p.caster
        if not rootOf(caster) then
            return
        end
        local from = srcFn(caster, { "RightHand", "Right Arm" })
        local pt = p.point
        local dist = (pt - from()).Magnitude
        local g = Group.new()
        local chain = Chain.new(g, math.clamp(math.floor(dist / 1.5), 10, 60), 0.55)
        local OUT, BACK = 0.42, 0.35
        sparkBurst(from(), 18, 35, 1)
        local hit = false
        spawnEffect({
        duration = OUT + 0.12 + BACK + 0.05,
        update = function(e)
            local s = from()
            local function fn(t)
                return s:Lerp(pt, t) + Vector3.new(0, math.sin(t * math.pi) * dist * 0.08, 0)
            end
            if e < OUT then
                chain:Set(fn, 0, easeOut(e / OUT), "b")
            elseif e < OUT + 0.12 then
                chain:Set(fn, 0, 1, "b")
                if not hit then
                    hit = true
                    sparkBurst(pt, 25, 35, 1)
                end
            else
                chain:Set(fn, 0, 1 - easeIn((e - OUT - 0.12) / BACK), "b")
            end
        end,
        cleanup = function()
            g:Destroy()
        end,
        })
    end
    
    ----------------------------------------------------------------------
    -- HABILIDAD 2: TORMENTA DE CADENAS
    ----------------------------------------------------------------------
    function VFX.Storm(p)
        local origin, R, delay, hold = p.origin, p.radius, p.delay, p.hold
        local targets, caster = p.targets or {}, p.caster
        local g = Group.new()
        local total = delay + hold + 0.7
        local retractAt = delay + hold
        
        sigil(origin, R, total, retractAt)
        ring(origin + Vector3.new(0, 0.5, 0), RED, R * 2, delay, 0.5)
        flash(origin + Vector3.new(0, 4, 0), RED, 50, 4, delay)
        if isLocal(caster) then
            fovTo(BASE_FOV + 8, 0.2)
            task.delay(delay + 0.2, function()
                fovTo(BASE_FOV, 0.6)
            end)
        end
        
        local tend = {}
        for _ = 1, 24 do
            local ang = rnd:NextNumber(0, PI2)
            local rad = R * (0.2 + 0.8 * math.sqrt(rnd:NextNumber()))
            local bp = groundAt(origin.X + math.cos(ang) * rad, origin.Z + math.sin(ang) * rad, origin.Y + 60) - Vector3.new(0, 1.5, 0)
            local H = rnd:NextNumber(20, 52)
            local inward = Vector3.new(origin.X - bp.X, 0, origin.Z - bp.Z)
            inward = inward.Magnitude > 1 and inward.Unit or Vector3.xAxis
            table.insert(tend, {
            chain = Chain.new(g, math.floor(H / 1.6) + 8, rnd:NextNumber(0.6, 1.1)),
            bp = bp, H = H, inward = inward, perp = Vector3.new(-inward.Z, 0, inward.X),
            lean = rnd:NextNumber(5, 16), phase = rnd:NextNumber(0, PI2),
            start = delay + rnd:NextNumber(0, 0.3), erupted = false,
            })
        end
        local shackles = {}
        for _, m in ipairs(targets) do
            local s = makeShackle(g, m, 4, 0.55)
            if s then
                table.insert(shackles, { obj = s, start = delay + 0.1 + rnd:NextNumber(0, 0.2) })
            end
        end
        
        local started = false
        spawnEffect({
        duration = total,
        update = function(e)
            if e >= delay and not started then
                started = true
                domeFlash(origin + Vector3.new(0, 2, 0), RED, R * 1.2, 0.5)
                shakeAt(origin, 5, 1.0)
                pulseAt(origin, 0.18, Color3.fromRGB(255, 190, 180), 0.5)
            end
            local out = e > retractAt and easeIn((e - retractAt) / 0.45) or 0
            for _, t in ipairs(tend) do
                local f = easeOut((e - t.start) / 0.4)
                if f > 0 then
                    if not t.erupted then
                        t.erupted = true
                        dustBurst(t.bp + Vector3.new(0, 1, 0), 10, 14, 24)
                        sparkBurst(t.bp, 14, 40, 1)
                        if rnd:NextNumber() < 0.3 then
                            debrisBurst(t.bp, 3, 30, 1.6)
                        end
                    end
                    t.chain:Set(function(u)
                        return t.bp + Vector3.new(0, t.H * u, 0) + t.inward * (t.lean * u ^ 1.6)
                        + t.perp * (math.sin(e * 1.8 + t.phase + u * 4) * 1.4 * u)
                    end, 0, f * (1 - out), "b")
                end
            end
            for _, s in ipairs(shackles) do
                local f = easeOut((e - s.start) / 0.5)
                local sq = 1 - 0.25 * clamp01((e - s.start) / hold)
                s.obj:Update(e, 0, f * (1 - out), sq)
            end
        end,
        cleanup = function()
            for _, s in ipairs(shackles) do
                s.obj:Destroy()
            end
            g:Destroy()
        end,
        })
    end
    
    ----------------------------------------------------------------------
    -- HABILIDAD 3: LATIGO CIRCULAR
    ----------------------------------------------------------------------
    function VFX.Whip(p)
        local caster, duration, radius = p.caster, p.duration, p.radius
        local cRoot = rootOf(caster)
        if not cRoot then
            return
        end
        local g = Group.new()
        local specs = {
        { h = -1.8, rf = 1.00, om = 7.5, thick = 0.7, ph = 0 },
        { h = 0.6, rf = 0.88, om = -8.5, thick = 0.8, ph = 2 },
        { h = 2.8, rf = 0.96, om = 7.0, thick = 0.65, ph = 4 },
        { h = 5.0, rf = 0.74, om = -9.0, thick = 0.6, ph = 1 },
        { h = 1.4, rf = 1.08, om = 6.0, thick = 0.9, ph = 3 },
        { h = 3.8, rf = 0.84, om = -7.5, thick = 0.7, ph = 5 },
        }
        for _, s in ipairs(specs) do
            s.chain = Chain.new(g, 46, s.thick)
        end
        local dustPart = emitterPart(cRoot.Position)
        local de = Instance.new("ParticleEmitter")
        de.Texture = TEX_SMOKE
        de.Color = ColorSequence.new(Color3.fromRGB(120, 80, 78), Color3.fromRGB(50, 38, 40))
        de.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 12) })
        de.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
        de.Lifetime = NumberRange.new(0.8, 1.4)
        de.Speed = NumberRange.new(14, 26)
        de.SpreadAngle = Vector2.new(180, 5)
        de.Rate = 45
        de.Parent = dustPart
        if isLocal(caster) then
            fovTo(BASE_FOV + 10, 0.25)
        end
        local nextPulse = 0
        spawnEffect({
        duration = duration + 0.5,
        update = function(e)
            local root = rootOf(caster)
            if not root then
                return true
            end
            local c = root.Position
            local feet = c - Vector3.new(0, 2.8, 0)
            dustPart.CFrame = CFrame.new(feet)
            de.Enabled = e < duration
            local intro = easeOut(e / 0.3)
            local outro = e > duration and easeIn((e - duration) / 0.4) or 0
            local a = clamp01(1 - intro + outro)
            for _, s in ipairs(specs) do
                s.chain:Set(function(t)
                    local ang = s.ph + s.om * e - (1 - t) * math.pi * 1.5
                    local r = radius * 0.92 * s.rf * intro
                    local y = s.h + math.sin(t * 9 + e * 6) * 0.7
                    return c + Vector3.new(math.cos(ang) * r, y, math.sin(ang) * r)
                end, a, 1, "b")
            end
            if e >= nextPulse and e < duration then
                nextPulse += 0.3
                ring(feet + Vector3.new(0, 0.3, 0), RED, radius * 1.9, 0.45, 0.4)
                sparkBurst(feet, 10, 30, 0.9)
                shakeAt(c, 1.2, 0.25)
            end
        end,
        cleanup = function()
            g:Destroy()
            dustPart:Destroy()
            if isLocal(caster) then
                fovTo(BASE_FOV, 0.5)
            end
        end,
        })
    end
    
    ----------------------------------------------------------------------
    -- HABILIDAD 4: PRISION DEL ABISMO
    ----------------------------------------------------------------------
    function VFX.Prison(p)
        local center, targets, fall, hold, caster = p.center, p.targets or {}, p.fall, p.hold, p.caster
        local K, RR, H, A = 8, 30, 130, 38
        local collapseAt = fall + hold - 0.4
        local total = fall + hold + 0.5
        local g = Group.new()
        
        sigil(center, 40, total, collapseAt)
        pulse(-0.12, Color3.fromRGB(255, 170, 170), fall)
        shakeAt(center, 1.5, fall)
        if isLocal(caster) then
            fovTo(BASE_FOV - 10, 0.4)
        end
        
        local chains = {}
        for i = 1, K do
            local ang = i / K * PI2 + rnd:NextNumber(-0.1, 0.1)
            local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
            local bp = groundAt(center.X + dir.X * RR, center.Z + dir.Z * RR, center.Y + 80)
            table.insert(chains, { chain = Chain.new(g, 60, 2.0), ang = ang, dir = dir, bp = bp, baseY = bp.Y, landed = false })
        end
        local shackles = {}
        for _, m in ipairs(targets) do
            local s = makeShackle(g, m, 5, 0.6)
            if s then
                table.insert(shackles, s)
            end
        end
        
        local impacted = false
        spawnEffect({
        duration = total,
        update = function(e)
            local m = easeOut((e - fall) / 0.7)
            local contract = e > collapseAt and easeIn((e - collapseAt) / 0.35) or 0
            local rr = RR * (1 - 0.92 * contract)
            local swirl = 1.1 + math.sin(e * 0.9) * 0.4
            local a, b, headAt = 0, 1, "b"
            if e < fall then
                a, headAt = 1 - easeIn(e / fall), "a"
            elseif e > collapseAt + 0.35 then
                b = 1 - easeIn((e - collapseAt - 0.35) / 0.4)
            end
            for _, c in ipairs(chains) do
                local by = lerp(c.baseY, center.Y, contract)
                c.chain:Set(function(t)
                    local v = Vector3.new(center.X + c.dir.X * rr, by + H * t, center.Z + c.dir.Z * rr)
                    local phi = t * math.pi / 2
                    local ang = c.ang + t * swirl * m
                    local hr = rr * math.cos(phi)
                    local d = Vector3.new(center.X + math.cos(ang) * hr, by + A * math.sin(phi) * (1 - 0.5 * contract), center.Z + math.sin(ang) * hr)
                    return v:Lerp(d, m)
                end, a, b, headAt)
                if e >= fall and not c.landed then
                    c.landed = true
                    dustBurst(c.bp + Vector3.new(0, 1, 0), 22, 22, 34)
                    sparkBurst(c.bp, 30, 55, 1.4)
                    ring(c.bp + Vector3.new(0, 0.5, 0), RED, 26, 0.5, 0.6)
                    debrisBurst(c.bp, 6, 40, 2)
                    flash(c.bp + Vector3.new(0, 3, 0), EMBER, 30, 5, 0.5)
                end
            end
            if e >= fall and not impacted then
                impacted = true
                shakeAt(center, 9, 1.4)
                pulseAt(center, 0.35, Color3.fromRGB(255, 200, 190), 0.7)
                cracks(center, 40, 16, 3.6)
                domeFlash(center + Vector3.new(0, 3, 0), RED, 70, 0.6)
                if isLocal(caster) then
                    fovTo(BASE_FOV, 0.8)
                end
            end
            local outS = e > collapseAt + 0.2 and easeIn((e - collapseAt - 0.2) / 0.4) or 0
            for _, s in ipairs(shackles) do
                local f = easeOut((e - fall - 0.1) / 0.5)
                s:Update(e, 0, f * (1 - outS), 1 - 0.2 * clamp01((e - fall) / hold))
            end
        end,
        cleanup = function()
            for _, s in ipairs(shackles) do
                s:Destroy()
            end
            g:Destroy()
            if isLocal(caster) then
                fovTo(BASE_FOV, 0.5)
            end
        end,
        })
    end
    
    ----------------------------------------------------------------------
    -- IMPACTOS GENERICOS
    ----------------------------------------------------------------------
    function VFX.Slam(p)
        local pos, size = p.pos, p.size or 1
        local up = Vector3.new(0, 0.4, 0)
        ring(pos + up, Color3.fromRGB(255, 110, 60), 55 * size, 0.6, 0.8)
        ring(pos + up, RED, 35 * size, 0.45, 0.5)
        dustBurst(pos + Vector3.new(0, 1, 0), math.floor(28 * size), 22 * size, 36 * size)
        sparkBurst(pos + up, math.floor(60 * size), 70 * size, 1.5)
        fireBurst(pos + Vector3.new(0, 2, 0), math.floor(18 * size), 7 * size, 30 * size)
        debrisBurst(pos, math.floor(12 * size), 50, 2.2)
        cracks(pos, 24 * size, 10, 3)
        flash(pos + Vector3.new(0, 3, 0), EMBER, 40 * size, 8, 0.6)
        shakeAt(pos, 7 * size, 0.8)
        pulseAt(pos, math.min(0.25 * size, 0.5), Color3.fromRGB(255, 190, 170), 0.5)
    end
    
    function VFX.Burst(p)
        local pos, size = p.pos, p.size or 1
        domeFlash(pos, Color3.fromRGB(255, 120, 70), 14 * size, 0.45)
        ring(pos, RED, 22 * size, 0.5, 0.5)
        fireBurst(pos, math.floor(16 * size), 5 * size, 26 * size)
        sparkBurst(pos, math.floor(40 * size), 60 * size, 1.3)
        flash(pos, EMBER, 30 * size, 6, 0.5)
        shakeAt(pos, 3 * size, 0.5)
    end
    
    function VFX.Hit(p)
        local pos, size = p.pos, p.size or 1
        sparkBurst(pos, 14, 38 * size, 0.9)
        flash(pos, RED, 14, 3, 0.25)
        shakeAt(pos, 0.9 * size, 0.2)
    end
    
    ----------------------------------------------------------------------
    -- TORMENTA DE RAYOS: VFX locales, ramificados, con presupuesto por distancia.
    ----------------------------------------------------------------------
    local BLUE = Color3.fromRGB(63, 145, 255)
    local WHITE = Color3.fromRGB(230, 248, 255)
    local CYAN = Color3.fromRGB(115, 225, 255)
    local electricBudget = 0
    -- Sube los WAV incluidos a Roblox y sustituye los ceros por sus IDs.
    local audioIds = { Arc = 0, Dash = 0, Pulse = 0, Charge = 0, Ultimate = 0 }
    local function soundAt(pos, key, volume)
        local id = audioIds[key]
        if not id or id <= 0 then return end
        local holder = emitterPart(pos)
        local sound = Instance.new("Sound")
        sound.SoundId = "rbxassetid://" .. tostring(id)
        sound.Volume = volume
        sound.RollOffMinDistance = 12
        sound.RollOffMaxDistance = 230
        sound.RollOffMode = Enum.RollOffMode.InverseTapered
        sound.Parent = holder
        sound:Play()
        Debris:AddItem(holder, 8)
    end
    local function detail(pos)
        local cam = Workspace.CurrentCamera
        if not cam then return 0 end
        local distance = (cam.CFrame.Position - pos).Magnitude
        if distance > 380 then return 0 end
        if distance > 135 or game:GetService("UserInputService").TouchEnabled then return 0.5 end
        return 1
    end
    local function electricLine(a, b, width, life, color, alpha)
        local len = (b-a).Magnitude
        if len < 0.03 or electricBudget >= 420 then return end
        electricBudget += 1
        local part = newPart(Vector3.new(width,width,len+0.08), CFrame.lookAt((a+b)/2,b),color,Enum.Material.Neon,nil,alpha)
        TweenService:Create(part,TweenInfo.new(life,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{Transparency=1}):Play()
        Debris:AddItem(part,life+0.04)
        task.delay(life+0.05,function() electricBudget = math.max(0,electricBudget-1) end)
    end
    local function bolt(a,b,width,life,jitter,branches,q)
        local delta = b-a
        if delta.Magnitude < 0.1 or q == 0 then return end
        local dir = delta.Unit
        local side = dir:Cross(math.abs(dir.Y)>0.9 and Vector3.xAxis or Vector3.yAxis).Unit
        local up = dir:Cross(side).Unit
        local n = math.clamp(math.ceil(delta.Magnitude/8*q),5,22)
        local prev = a
        for i=1,n do
            local t=i/n
            local offset = (side*rnd:NextNumber(-1,1)+up*rnd:NextNumber(-1,1))*jitter*math.sin(t*math.pi)
            local point = a:Lerp(b,t)+offset
            electricLine(prev,point,width,life,WHITE,0.04)
            electricLine(prev,point,width*2.8,life*0.9,BLUE,0.58)
            if branches and i%3==0 and i<n then
                local tip=point+side*rnd:NextNumber(-9,9)+up*rnd:NextNumber(-7,7)+dir*5
                local mid=point:Lerp(tip,0.55)+up*rnd:NextNumber(-2,2)
                electricLine(point,mid,width*0.5,life*0.7,CYAN,0.12)
                electricLine(mid,tip,width*0.3,life*0.6,BLUE,0.18)
            end
            prev=point
        end
    end
    local function electricSparks(pos,count,q)
        local holder=emitterPart(pos)
        local e=Instance.new("ParticleEmitter")
        e.Texture=TEX_SPARK
        e.Color=ColorSequence.new(WHITE,BLUE)
        e.LightEmission=1; e.LightInfluence=0
        e.Size=NumberSequence.new({NumberSequenceKeypoint.new(0,0.65),NumberSequenceKeypoint.new(1,0)})
        e.Lifetime=NumberRange.new(0.18,0.75); e.Speed=NumberRange.new(15,55)
        e.SpreadAngle=Vector2.new(180,180); e.Acceleration=Vector3.new(0,-48,0)
        e.Rate=0; e.Parent=holder; e:Emit(math.floor(count*q))
        Debris:AddItem(holder,1.1)
    end
    local function electricCircle(center,radius,life,q)
        local n=math.floor(28*q)
        local previous=center+Vector3.new(radius,0.35,0)
        for i=1,n do
            local angle=i/n*PI2
            local nextPoint=center+Vector3.new(math.cos(angle)*radius,0.35,math.sin(angle)*radius)
            electricLine(previous,nextPoint,0.22,life,CYAN,0.12)
            previous=nextPoint
        end
    end
    local function impact(pos,radius,q)
        electricSparks(pos,80,q)
        flash(pos+Vector3.new(0,3,0),BLUE,math.min(radius*1.5,60),4,0.55)
        electricCircle(pos,radius,0.55,q)
        electricCircle(pos,radius*0.65,0.4,q)
        dustBurst(pos,math.floor(18*q),radius*0.35,18)
        shakeAt(pos,3.5,0.65)
        pulseAt(pos,0.12,Color3.fromRGB(205,229,255),0.55)
    end
    function VFX.ElectricArc(p)
        local points=p.points
        if not points or #points<2 then return end
        local q=math.max(detail(points[1]),detail(points[#points]))
        if q==0 then return end
        for i=1,#points-1 do
            local a,b=points[i],points[i+1]
            bolt(a,b,0.25,0.36,3.5,true,q)
            electricSparks(b,35,q)
            flash(b,BLUE,18,2.5,0.3)
        end
        soundAt(points[1],"Arc",0.65)
        shakeAt(points[1],1.5,0.3)
    end
    function VFX.ElectricDash(p)
        local q=math.max(detail(p.from),detail(p.finish))
        if q==0 then return end
        for i=1,math.floor(4*q) do
            local offset=Vector3.new(0,i*0.6,0)
            bolt(p.from+offset,p.finish+offset,0.19,0.38,1.8,true,q)
        end
        electricSparks(p.from,35,q); electricSparks(p.finish,60,q)
        flash(p.finish,BLUE,25,3,0.35)
        soundAt(p.from,"Dash",0.6)
        shakeAt(p.finish,1.3,0.25)
    end
    function VFX.ElectricPulse(p)
        local q=detail(p.pos)
        if q==0 then return end
        impact(p.pos-Vector3.new(0,2,0),p.radius,q)
        for i=1,math.floor(10*q) do
            local a=i/(10*q)*PI2
            bolt(p.pos,p.pos+Vector3.new(math.cos(a)*p.radius,0,math.sin(a)*p.radius),0.24,0.44,3,true,q)
        end
        soundAt(p.pos,"Pulse",0.8)
    end
    function VFX.ElectricWarning(p)
        local q=detail(p.pos)
        if q==0 then return end
        soundAt(p.pos,"Charge",0.6)
        electricCircle(p.pos,p.radius,p.delay,q)
        local t=0
        spawnEffect({duration=p.delay,update=function(e)
            if e>=t then
                t=e+0.36
                local angle=rnd:NextNumber(0,PI2)
                local edge=p.pos+Vector3.new(math.cos(angle)*p.radius,0.5,math.sin(angle)*p.radius)
                bolt(edge+Vector3.new(0,12,0),edge,0.13,0.28,1.5,true,q)
                electricSparks(edge,12,q)
            end
        end})
    end
    function VFX.ElectricUltimate(p)
        local q=detail(p.pos)
        if q==0 then return end
        local center=p.pos
        bolt(center+Vector3.new(5,145,-7),center,1.05,0.65,12,true,q)
        for i=1,math.floor(6*q) do
            local a=i/(6*q)*PI2
            local edge=center+Vector3.new(math.cos(a)*p.radius*0.85,0,math.sin(a)*p.radius*0.85)
            bolt(center+Vector3.new(0,20,0),edge,0.35,0.55,4,true,q)
        end
        impact(center,p.radius,q)
        electricSparks(center,100,q)
        soundAt(center,"Ultimate",0.95)
        shakeAt(center,6,0.95)
    end

    ----------------------------------------------------------------------
    -- DESPACHADOR
    ----------------------------------------------------------------------
    VFX.ShakeLocal = shake
    
    function VFX.Handle(kind, payload)
        local fn = VFX[kind]
        if kind ~= "Handle" and kind ~= "ShakeLocal" and type(fn) == "function" then
            local ok, err = pcall(fn, payload or {})
            if not ok then
                warn("[PowerVFX] " .. tostring(kind) .. ": " .. tostring(err))
            end
        end
    end
    
    return VFX
    
end)()
-- ===== FIN DE EFECTOS VISUALES =====

-- Espera un remoto avisando en el Output si no llega: antes era un
-- WaitForChild sin timeout y si el Script PowerSystem no estaba puesto
-- (o estaba desactivado) este LocalScript se quedaba colgado aqui para
-- siempre, sin GUI y sin ningun error visible.
local function waitRemote(parent, name)
    local r = parent:WaitForChild(name, 15)
    while not r do
        warn("[PowerClient] No llega " .. name .. ": falta el Script PowerSystem en ServerScriptService (o esta desactivado). Sigo esperando...")
        r = parent:WaitForChild(name, 15)
    end
    return r
end

local remotes = waitRemote(RS, "PowerRemotes")
local SelectPower = waitRemote(remotes, "SelectPower")
local UseAbility = waitRemote(remotes, "UseAbility")
local FX = waitRemote(remotes, "FX")
local CooldownEvt = waitRemote(remotes, "Cooldown")
local StateEvt = waitRemote(remotes, "State")

-- los efectos funcionan siempre, aunque la UI todavia no este lista
FX.OnClientEvent:Connect(function(kind, payload)
    VFX.Handle(kind, payload)
end)

----------------------------------------------------------------------
-- DATOS
----------------------------------------------------------------------
local RED = Color3.fromRGB(255, 52, 36)
local GOLD = Color3.fromRGB(255, 190, 90)

local POWERS = {
{
id = "Chains", name = "CADENAS DEL ABISMO", tag = "DOMINIO", icon = "⛓️", color = RED, enabled = true,
desc = "Eslabones forjados en el abismo. Atrapa, levanta y destroza a tus enemigos.",
abilities = {
{ name = "Cadena Atrapadora", icon = "⛓️", cd = 9, desc = "Una cadena brota de tu cuerpo, atrapa a un enemigo en el aire y lo aplasta contra el suelo." },
{ name = "Tormenta de Cadenas", icon = "⚡", cd = 14, desc = "Decenas de cadenas revientan la tierra y encadenan a todos a tu alrededor." },
{ name = "Látigo Circular", icon = "🌀", cd = 7, desc = "Un anillo de cadenas gira a tu alrededor y lanza lejos a quien lo toque." },
{ name = "Prisión del Abismo", icon = "💀", cd = 30, desc = "Cadenas colosales caen del cielo, forman una jaula y trituran todo dentro." },
},
},
{ id = "Lightning", name = "TORMENTA DE RAYOS", tag = "DOMINIO", icon = "🌩️", color = Color3.fromRGB(110, 170, 255), enabled = true, desc = "Domina la tormenta y desata el juicio del cielo.", abilities = {
{ name = "Arco voltaico", icon = "⚡", cd = 7, desc = "Un arco ramificado salta entre hasta tres enemigos." },
{ name = "Paso relámpago", icon = "➤", cd = 6, desc = "Desplazamiento eléctrico rápido que respeta los obstáculos." },
{ name = "Pulso de tormenta", icon = "◎", cd = 12, desc = "Una onda eléctrica golpea y repele a los enemigos cercanos." },
{ name = "Juicio del cielo", icon = "🌩️", cd = 34, desc = "Marca una zona y descarga un rayo colosal tras la advertencia." },
} },
{ id = "Shadow", name = "SOMBRAS", tag = "PRÓXIMAMENTE", icon = "🌑", color = Color3.fromRGB(150, 90, 255), desc = "Camina entre la oscuridad." },
{ id = "Fire", name = "LLAMAS INFERNALES", tag = "PRÓXIMAMENTE", icon = "🔥", color = Color3.fromRGB(255, 140, 40), desc = "Quema todo a tu paso." },
{ id = "Ice", name = "HIELO ETERNO", tag = "PRÓXIMAMENTE", icon = "❄️", color = Color3.fromRGB(120, 220, 255), desc = "Congela el campo de batalla." },
{ id = "Blood", name = "SANGRE", tag = "PRÓXIMAMENTE", icon = "🩸", color = Color3.fromRGB(200, 20, 40), desc = "Domina la sangre enemiga." },
}
local ROMAN = { "I", "II", "III", "IV" }
local KEYS = {
{ Enum.KeyCode.One, Enum.KeyCode.Z },
{ Enum.KeyCode.Two, Enum.KeyCode.X },
{ Enum.KeyCode.Three, Enum.KeyCode.C },
{ Enum.KeyCode.Four, Enum.KeyCode.V },
}

----------------------------------------------------------------------
-- UTILIDADES UI
----------------------------------------------------------------------
local function new(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do
        o[k] = v
    end
    if parent then
        o.Parent = parent
    end
    return o
end

local function corner(o, r)
    return new("UICorner", { CornerRadius = r or UDim.new(0, 10) }, o)
end

local function stroke(o, color, th, tr, mode)
    return new("UIStroke", { Color = color, Thickness = th, Transparency = tr or 0, ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border }, o)
end

local function tw(o, t, props, style, dir)
    local tween = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
    tween:Play()
    return tween
end

local function label(parent, props)
    local d = {
    BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextColor3 = Color3.new(1, 1, 1),
    TextScaled = false, TextWrapped = true, BorderSizePixel = 0,
    }
    for k, v in pairs(props) do
        d[k] = v
    end
    return new("TextLabel", d, parent)
end

local function setControls(enabled)
    pcall(function()
        local pm = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
        local c = pm:GetControls()
        if enabled then
            c:Enable()
        else
            c:Disable()
        end
    end)
end

local gui = new("ScreenGui", {
Name = "PowerUI", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50,
ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, player:WaitForChild("PlayerGui"))

-- barras cinematograficas (arriba y abajo)
local barTop = new("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 100 }, gui)
local barBot = new("Frame", {
Size = UDim2.new(1, 0, 0, 0), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1),
BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 100,
}, gui)

local function bars(show, t)
    local h = show and 0.1 or 0
    tw(barTop, t or 0.5, { Size = UDim2.new(1, 0, h, 0) })
    tw(barBot, t or 0.5, { Size = UDim2.new(1, 0, h, 0) })
end

-- fundido a negro
local fade = new("Frame", {
Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1,
BorderSizePixel = 0, ZIndex = 200, Active = false,
}, gui)

----------------------------------------------------------------------
-- CAMARA CINEMATOGRAFICA (orbita sobre el campo de batalla)
----------------------------------------------------------------------
local function startOrbit()
    local cam = Workspace.CurrentCamera
    cam.CameraType = Enum.CameraType.Scriptable
    cam.FieldOfView = 62
    local t0 = os.clock()
    RunService:BindToRenderStep("PowerOrbit", Enum.RenderPriority.Camera.Value + 2, function()
        local t = os.clock() - t0
        local pos = Vector3.new(math.sin(t * 0.07) * 260, 70 + math.sin(t * 0.11) * 18, -150 - math.cos(t * 0.05) * 45)
        local look = Vector3.new(math.sin(t * 0.05) * 40, 190 + math.sin(t * 0.09) * 25, -560)
        Workspace.CurrentCamera.CFrame = CFrame.lookAt(pos, look)
    end)
end

local function stopOrbit()
    pcall(function()
        RunService:UnbindFromRenderStep("PowerOrbit")
    end)
    local cam = Workspace.CurrentCamera
    cam.CameraType = Enum.CameraType.Custom
    cam.FieldOfView = 70
end

----------------------------------------------------------------------
-- PANTALLA DE SELECCION
----------------------------------------------------------------------
local function buildSelection()
    local root = new("CanvasGroup", { Name = "Select", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1, ZIndex = 10 }, gui)
    
    -- velo rojo oscuro + degradados
    new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(14, 0, 3), BackgroundTransparency = 0.5, BorderSizePixel = 0 }, root)
    local top = new("Frame", { Size = UDim2.fromScale(1, 0.4), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 }, root)
    new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 1) }, top)
    local bot = new("Frame", {
    Size = UDim2.fromScale(1, 0.5), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1),
    BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0,
    }, root)
    new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.05) }, bot)
    
    local content = new("Frame", {
    Size = UDim2.fromOffset(1250, 720), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    BackgroundTransparency = 1,
    }, root)
    local uiScale = new("UIScale", {}, content)
    local function rescale()
        local vp = Workspace.CurrentCamera.ViewportSize
        uiScale.Scale = math.clamp(math.min(vp.Y / 840, vp.X / 1300), 0.45, 1.2)
    end
    rescale()
    Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
    
    -- titulo
    local title = label(content, {
    Size = UDim2.new(1, 0, 0, 64), Position = UDim2.fromOffset(0, -10), Text = "ELIGE TU PODER",
    Font = Enum.Font.Antique, TextSize = 58, TextColor3 = Color3.fromRGB(255, 225, 205), TextTransparency = 1,
    })
    local tStroke = stroke(title, RED, 2.5, 1, Enum.ApplyStrokeMode.Contextual)
    new("UIGradient", {
    Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 220)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 120, 90)),
    }), Rotation = 90,
    }, title)
    local sub = label(content, {
    Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 58),
    Text = "CADA PODER CAMBIA TU DESTINO EN EL CAMPO DE BATALLA", Font = Enum.Font.GothamMedium, TextSize = 14,
    TextColor3 = Color3.fromRGB(210, 150, 145), TextTransparency = 1,
    })
    
    -- tarjetas
    local row = new("Frame", { Size = UDim2.new(1, 0, 0, 330), Position = UDim2.fromOffset(0, 104), BackgroundTransparency = 1 }, content)
    new("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
    Padding = UDim.new(0, 16), SortOrder = Enum.SortOrder.LayoutOrder,
    }, row)
    
    local cards = {}
    local selected = POWERS[1]
    local abilityRow, abilityChips
    
    local function refreshSelection()
        for _, c in ipairs(cards) do
            local on = c.power == selected
            tw(c.stroke, 0.2, { Thickness = on and 4 or 2, Transparency = on and 0 or (c.power.enabled and 0.35 or 0.75) })
            tw(c.frame, 0.2, { BackgroundColor3 = on and Color3.fromRGB(46, 12, 16) or Color3.fromRGB(18, 10, 13) })
        end
    end
    
    for i, pw in ipairs(POWERS) do
        local holder = new("Frame", { Size = UDim2.fromOffset(188, 330), BackgroundTransparency = 1, LayoutOrder = i }, row)
        local f = new("TextButton", {
        Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.fromRGB(18, 10, 13),
        BorderSizePixel = 0, BackgroundTransparency = 1,
        }, holder)
        corner(f, UDim.new(0, 12))
        local st = stroke(f, pw.color, 2, pw.enabled and 0.35 or 0.75)
        local gradient = new("UIGradient", {
        Color = ColorSequence.new(Color3.new(1, 1, 1), pw.color:Lerp(Color3.new(0, 0, 0), 0.55)), Rotation = 90,
        }, f)
        local dim = pw.enabled and 0 or 0.55
        
        local iconBg = new("Frame", {
        Size = UDim2.fromOffset(104, 104), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22),
        BackgroundColor3 = pw.color, BackgroundTransparency = 0.75 + dim * 0.3, BorderSizePixel = 0,
        }, f)
        corner(iconBg, UDim.new(1, 0))
        stroke(iconBg, pw.color, 2, 0.3 + dim * 0.4)
        label(iconBg, { Size = UDim2.fromScale(1, 1), Text = pw.icon, TextSize = 56, TextTransparency = dim })
        label(f, {
        Size = UDim2.new(1, -20, 0, 52), Position = UDim2.fromOffset(10, 136), Text = pw.name, Font = Enum.Font.Antique,
        TextSize = 22, TextColor3 = Color3.fromRGB(255, 232, 220), TextTransparency = dim,
        })
        label(f, {
        Size = UDim2.new(1, -20, 0, 16), Position = UDim2.fromOffset(10, 192), Text = pw.tag, Font = Enum.Font.GothamBold,
        TextSize = 11, TextColor3 = pw.enabled and pw.color or Color3.fromRGB(150, 140, 140), TextTransparency = dim * 0.5,
        })
        label(f, {
        Size = UDim2.new(1, -24, 0, 66), Position = UDim2.fromOffset(12, 214), Text = pw.desc, Font = Enum.Font.Gotham,
        TextSize = 12, TextColor3 = Color3.fromRGB(200, 175, 172), TextTransparency = dim, TextYAlignment = Enum.TextYAlignment.Top,
        })
        local status = label(f, {
        Size = UDim2.new(1, -24, 0, 28), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12),
        Text = pw.enabled and "DISPONIBLE" or "🔒 BLOQUEADO", TextSize = 12,
        BackgroundTransparency = 0.2, BackgroundColor3 = pw.enabled and pw.color or Color3.fromRGB(50, 44, 46),
        TextColor3 = pw.enabled and Color3.new(1, 1, 1) or Color3.fromRGB(160, 150, 150),
        })
        corner(status, UDim.new(1, 0))
        
        -- entrada escalonada
        f.Position = UDim2.fromOffset(0, 40)
        task.delay(0.35 + i * 0.09, function()
            tw(f, 0.6, { Position = UDim2.fromOffset(0, 0), BackgroundTransparency = 0.08 }, Enum.EasingStyle.Back)
        end)
        
        local card = { power = pw, frame = f, stroke = st }
        table.insert(cards, card)
        
        f.MouseEnter:Connect(function()
            tw(f, 0.18, { Position = UDim2.fromOffset(0, -10) })
            if pw.enabled then
                tw(st, 0.18, { Thickness = 4, Transparency = 0 })
            end
        end)
        f.MouseLeave:Connect(function()
            tw(f, 0.18, { Position = UDim2.fromOffset(0, 0) })
            refreshSelection()
        end)
        f.Activated:Connect(function()
            if pw.enabled then
                selected = pw
                refreshSelection()
            else
                -- sacudida: "bloqueado"
                for k = 1, 4 do
                    tw(f, 0.04, { Position = UDim2.fromOffset(k % 2 == 0 and -8 or 8, 0) })
                    task.wait(0.04)
                end
                tw(f, 0.08, { Position = UDim2.fromOffset(0, 0) })
            end
        end)
    end
    refreshSelection()
    
    -- panel de etapas del poder elegido
    local etapas = label(content, {
    Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 452), Text = "ETAPAS DEL PODER", Font = Enum.Font.GothamBold,
    TextSize = 13, TextColor3 = Color3.fromRGB(230, 120, 110), TextTransparency = 1,
    })
    abilityRow = new("Frame", { Size = UDim2.new(1, 0, 0, 116), Position = UDim2.fromOffset(0, 478), BackgroundTransparency = 1 }, content)
    new("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
    Padding = UDim.new(0, 12),
    }, abilityRow)
    for i, ab in ipairs(POWERS[1].abilities) do
        local chip = new("Frame", {
        Size = UDim2.fromOffset(292, 116), BackgroundColor3 = Color3.fromRGB(20, 8, 11), BackgroundTransparency = 1, BorderSizePixel = 0,
        }, abilityRow)
        corner(chip, UDim.new(0, 12))
        local cs = stroke(chip, RED, 1.5, 1)
        local badge = new("Frame", {
        Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(12, 12), BackgroundColor3 = Color3.fromRGB(34, 8, 10),
        BorderSizePixel = 0, BackgroundTransparency = 1,
        }, chip)
        corner(badge, UDim.new(1, 0))
        stroke(badge, i == 4 and GOLD or RED, 2.5)
        label(badge, { Size = UDim2.fromScale(1, 1), Text = ab.icon, TextSize = 26 })
        label(chip, {
        Size = UDim2.new(1, -84, 0, 14), Position = UDim2.fromOffset(74, 12), Text = "ETAPA " .. ROMAN[i], TextSize = 10,
        TextColor3 = i == 4 and GOLD or Color3.fromRGB(235, 110, 100), TextXAlignment = Enum.TextXAlignment.Left,
        })
        label(chip, {
        Size = UDim2.new(1, -84, 0, 20), Position = UDim2.fromOffset(74, 28), Text = ab.name, TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 232, 220),
        })
        label(chip, {
        Size = UDim2.new(1, -24, 0, 44), Position = UDim2.fromOffset(12, 68), Text = ab.desc .. "  (" .. ab.cd .. "s)",
        Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = Color3.fromRGB(190, 160, 158),
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
        })
        task.delay(0.9 + i * 0.1, function()
            tw(chip, 0.5, { BackgroundTransparency = 0.12 })
            tw(cs, 0.5, { Transparency = 0.4 })
            tw(badge, 0.5, { BackgroundTransparency = 0.1 })
        end)
    end
    
    -- boton de confirmar
    local confirm = new("TextButton", {
    Size = UDim2.fromOffset(340, 56), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 626),
    BackgroundColor3 = Color3.fromRGB(190, 24, 20), Text = "ELEGIR PODER", Font = Enum.Font.Antique, TextSize = 26,
    TextColor3 = Color3.new(1, 1, 1), AutoButtonColor = false, BorderSizePixel = 0, BackgroundTransparency = 1, TextTransparency = 1,
    }, content)
    corner(confirm, UDim.new(1, 0))
    local cStroke = stroke(confirm, Color3.fromRGB(255, 150, 120), 2.5, 1)
    new("UIGradient", {
    Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 150, 150)), Rotation = 90,
    }, confirm)
    local cScale = new("UIScale", {}, confirm)
    confirm.MouseEnter:Connect(function()
        tw(cScale, 0.15, { Scale = 1.06 })
    end)
    confirm.MouseLeave:Connect(function()
        tw(cScale, 0.15, { Scale = 1 })
    end)
    
    -- animacion de entrada
    tw(root, 0.9, { GroupTransparency = 0 })
    tw(title, 1.1, { TextTransparency = 0, Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quint)
    tw(tStroke, 1.1, { Transparency = 0.3 })
    task.delay(0.3, function()
        tw(sub, 0.9, { TextTransparency = 0 })
    end)
    task.delay(0.8, function()
        tw(etapas, 0.7, { TextTransparency = 0 })
    end)
    task.delay(1.5, function()
        tw(confirm, 0.6, { BackgroundTransparency = 0, TextTransparency = 0 })
        tw(cStroke, 0.6, { Transparency = 0 })
        -- latido del boton
        task.spawn(function()
            while confirm.Parent do
                tw(cStroke, 0.9, { Thickness = 5 }, Enum.EasingStyle.Sine)
                task.wait(0.9)
                tw(cStroke, 0.9, { Thickness = 2 }, Enum.EasingStyle.Sine)
                task.wait(0.9)
            end
        end)
    end)
    
    return root, confirm, function()
        return selected
    end
end

----------------------------------------------------------------------
-- BARRA DE HABILIDADES (botones circulares)
----------------------------------------------------------------------
local slots, cdEnd, cdTotal = {}, {}, {}
local currentPower
local banner

local function showBanner(text, big)
    if not banner then
        return
    end
    banner.Text = text
    banner.TextTransparency = 1
    banner.TextSize = big and 52 or 34
    banner.Position = UDim2.new(0.5, 0, 0.7, 14)
    local bs = banner:FindFirstChildOfClass("UIStroke")
    bs.Transparency = 1
    tw(banner, 0.18, { TextTransparency = 0, Position = UDim2.new(0.5, 0, 0.7, 0) }, Enum.EasingStyle.Back)
    tw(bs, 0.18, { Transparency = 0.2 })
    task.delay(big and 2.4 or 1.0, function()
        if banner.Text == text then
            tw(banner, 0.6, { TextTransparency = 1 })
            tw(bs, 0.6, { Transparency = 1 })
        end
    end)
    if big then
        bars(true, 0.3)
        task.delay(3.4, function()
            bars(false, 0.6)
        end)
    end
end

local function pop(slot)
    slot.scale.Scale = 0.82
    tw(slot.scale, 0.28, { Scale = 1 }, Enum.EasingStyle.Back)
    slot.stroke.Thickness = 7
    tw(slot.stroke, 0.35, { Thickness = 3 })
end

local function press(i)
    local slot = slots[i]
    if not slot or not currentPower then
        return
    end
    if os.clock() < (cdEnd[i] or 0) then
        slot.scale.Scale = 0.92
        tw(slot.scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
        return
    end
    pop(slot)
    UseAbility:FireServer(i)
end

local function buildHotbar(power)
    if gui:FindFirstChild("Hotbar") then
        gui.Hotbar:Destroy()
    end
    slots = {}
    local accent = power.color
    local bar = new("Frame", {
    Name = "Hotbar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22),
    Size = UDim2.fromOffset(520, 150), BackgroundTransparency = 1, ZIndex = 20,
    }, gui)
    local bs = new("UIScale", {}, bar)
    local function rescale()
        local vp = Workspace.CurrentCamera.ViewportSize
        bs.Scale = math.clamp(math.min(vp.Y / 760, vp.X / 640), 0.42, 1.15)
    end
    rescale()
    Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
    
    label(bar, {
    Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 0), Text = power.icon .. "  " .. power.name,
    Font = Enum.Font.Antique, TextSize = 18, TextColor3 = Color3.fromRGB(255, 190, 175),
    })
    local list = new("Frame", { Size = UDim2.new(1, 0, 0, 120), Position = UDim2.fromOffset(0, 26), BackgroundTransparency = 1 }, bar)
    new("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
    VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 16),
    }, list)
    
    for i, ab in ipairs(power.abilities) do
        local ult = i == 4
        local size = ult and 100 or 84
        local holder = new("Frame", { Size = UDim2.fromOffset(size, size + 22), BackgroundTransparency = 1, LayoutOrder = i }, list)
        local btn = new("TextButton", {
        Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.fromRGB(22, 8, 11), Text = "", AutoButtonColor = false,
        BorderSizePixel = 0,
        }, holder)
        corner(btn, UDim.new(1, 0))
        local st = stroke(btn, ult and GOLD or accent, 3)
        new("UIGradient", {
        Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 70, 70)), Rotation = 90,
        }, btn)
        local scale = new("UIScale", {}, btn)
        
        local inner = new("Frame", {
        Size = UDim2.fromScale(0.82, 0.82), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        BackgroundTransparency = 1, BorderSizePixel = 0,
        }, btn)
        corner(inner, UDim.new(1, 0))
        stroke(inner, ult and GOLD or accent, 1, 0.65)
        label(btn, { Size = UDim2.fromScale(1, 1), Text = ab.icon, TextSize = ult and 46 or 38 })
        
        -- capa de recarga
        local overlay = new("Frame", {
        Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 5,
        }, btn)
        corner(overlay, UDim.new(1, 0))
        local cdText = label(overlay, {
        Size = UDim2.fromScale(1, 1), Text = "", TextSize = ult and 30 or 26, ZIndex = 6, Font = Enum.Font.GothamBlack,
        })
        
        -- insignia de tecla
        local badge = new("Frame", {
        Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 4, 0, -4),
        BackgroundColor3 = Color3.fromRGB(10, 4, 6), BorderSizePixel = 0, ZIndex = 8,
        }, btn)
        corner(badge, UDim.new(1, 0))
        stroke(badge, ult and GOLD or accent, 1.5)
        label(badge, { Size = UDim2.fromScale(1, 1), Text = tostring(i), TextSize = 13, ZIndex = 9 })
        
        label(holder, {
        Size = UDim2.new(1, 20, 0, 18), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, size + 3),
        Text = ab.name, TextSize = 10, Font = Enum.Font.GothamBold, TextColor3 = Color3.fromRGB(220, 175, 170),
        TextTruncate = Enum.TextTruncate.AtEnd,
        })
        
        btn.Activated:Connect(function()
            press(i)
        end)
        slots[i] = { btn = btn, stroke = st, overlay = overlay, text = cdText, scale = scale, ult = ult, accent = accent }
    end
    
    banner = label(gui, {
    Size = UDim2.fromOffset(700, 70), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.7, 0),
    Text = "", Font = Enum.Font.Antique, TextSize = 34, TextColor3 = Color3.fromRGB(255, 232, 220), TextTransparency = 1, ZIndex = 30,
    })
    stroke(banner, accent, 3, 1, Enum.ApplyStrokeMode.Contextual)
    
    -- entrada del hotbar
    bar.Position = UDim2.new(0.5, 0, 1, 200)
    tw(bar, 0.8, { Position = UDim2.new(0.5, 0, 1, -22) }, Enum.EasingStyle.Back)
end

-- bucle de recarga
RunService.RenderStepped:Connect(function()
    local now = os.clock()
    for i, s in pairs(slots) do
        local e = cdEnd[i]
        if e and now < e then
            local remain = e - now
            local frac = 1 - remain / math.max(cdTotal[i] or 1, 0.1)
            s.overlay.BackgroundTransparency = 0.3 + 0.55 * frac
            s.text.Text = remain >= 3 and tostring(math.ceil(remain)) or string.format("%.1f", remain)
            s.stroke.Color = Color3.fromRGB(110, 90, 92)
        elseif e then
            cdEnd[i] = nil
            s.overlay.BackgroundTransparency = 1
            s.text.Text = ""
            s.stroke.Color = s.ult and GOLD or s.accent
            pop(s)
        end
    end
end)

CooldownEvt.OnClientEvent:Connect(function(idx, dur)
    local wasReady = os.clock() >= (cdEnd[idx] or 0)
    if dur <= 0 then
        cdEnd[idx] = os.clock()
        return
    end
    cdEnd[idx] = os.clock() + dur
    cdTotal[idx] = dur
    if wasReady and currentPower then
        local ab = currentPower.abilities[idx]
        if ab then
            showBanner(string.upper(ab.name), idx == 4)
        end
    end
end)

-- teclado
UIS.InputBegan:Connect(function(input, processed)
    if processed or not currentPower then
        return
    end
    for i, keys in ipairs(KEYS) do
        if input.KeyCode == keys[1] or input.KeyCode == keys[2] then
            press(i)
        end
    end
end)

----------------------------------------------------------------------
-- FLUJO PRINCIPAL
----------------------------------------------------------------------
local function chosen(power)
    currentPower = power
    -- negro -> tarjeta de titulo -> mundo
    tw(fade, 0.7, { BackgroundTransparency = 0 })
    task.wait(0.8)
    stopOrbit()
    setControls(true)
    buildHotbar(power)
    local titleLabel = label(gui, {
    Size = UDim2.fromScale(1, 0.2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Text = power.name, Font = Enum.Font.Antique, TextSize = 72, TextColor3 = Color3.fromRGB(255, 225, 205),
    TextTransparency = 1, ZIndex = 210,
    })
    local ts = stroke(titleLabel, power.color, 3, 1, Enum.ApplyStrokeMode.Contextual)
    tw(titleLabel, 0.6, { TextTransparency = 0 })
    tw(ts, 0.6, { Transparency = 0.2 })
    task.wait(1.8)
    tw(titleLabel, 0.7, { TextTransparency = 1 })
    tw(ts, 0.7, { Transparency = 1 })
    tw(fade, 1.2, { BackgroundTransparency = 1 })
    bars(false, 0.6)
    task.delay(1.4, function()
        titleLabel:Destroy()
    end)
end

local function run()
    -- espera a que el campo de batalla termine de construirse, pero SIN
    -- bloquear la pantalla de poderes: antes esperaba hasta 300 segundos
    -- y el Battlefield nunca marcaba BattlefieldReady, asi que la
    -- seleccion no salia nunca. Ahora espera 90s como maximo y sigue:
    -- el jugador ya esta en la plataforma segura del spawn mientras tanto.
    local t0 = os.clock()
    while not Workspace:GetAttribute("BattlefieldReady") and os.clock() - t0 < 90 do
        task.wait(0.5)
    end
    if not Workspace:GetAttribute("BattlefieldReady") then
        warn("[PowerClient] El campo de batalla aun no marco BattlefieldReady; muestro la seleccion de poderes igual.")
    end
    if not player.Character then
        player.CharacterAdded:Wait()
    end
    -- Evita que dos cinematografías controlen la cámara simultáneamente.
    local introStart = os.clock()
    while not player:GetAttribute("IntroTerminada") and os.clock()-introStart < 150 do
        task.wait(0.25)
    end
    task.wait(1.6)
    
    setControls(false)
    startOrbit()
    bars(true, 1.0)
    local root, confirm, getSelected = buildSelection()
    
    local busy = false
    confirm.Activated:Connect(function()
        if busy then
            return
        end
        busy = true
        local power = getSelected()
        confirm.Text = "INVOCANDO..."
        local ok = false
        local conn
        conn = StateEvt.OnClientEvent:Connect(function(kind, id)
            if kind == "Selected" and id == power.id then
                ok = true
            end
        end)
        SelectPower:FireServer(power.id)
        local w = os.clock()
        while not ok and os.clock() - w < 4 do
            task.wait(0.05)
        end
        conn:Disconnect()
        if not ok then
            confirm.Text = "ELEGIR PODER"
            busy = false
            return
        end
        tw(root, 0.6, { GroupTransparency = 1 })
        chosen(power)
        task.wait(0.6)
        root:Destroy()
    end)
end

task.spawn(function()
    local ok, err = xpcall(run, debug.traceback)
    if not ok then
        warn("[PowerClient] " .. tostring(err))
        pcall(stopOrbit)
        setControls(true)
    end
end)

