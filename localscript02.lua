-- PowerClient | StarterPlayer > StarterPlayerScripts.
-- Cadenas del Abismo / Tormenta de Rayos. Efectos locales, selector y controles táctiles.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
while not Workspace.CurrentCamera do
    task.wait()
end
local playing = false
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

    local function refreshFloor()
        local world = Workspace:FindFirstChild("EpicBattlefield")
        local paths = world and world:FindFirstChild("Walkways")
        groundParams.FilterDescendantsInstances = paths and { Terrain, paths } or { Terrain }
    end
    refreshFloor()
    Workspace:GetAttributeChangedSignal("BattlefieldReady"):Connect(refreshFloor)

    local map = Workspace:FindFirstChild("EpicBattlefield")
    if map then
        map.ChildAdded:Connect(refreshFloor)
    end
    Workspace.ChildAdded:Connect(function(obj)
        if obj.Name == "EpicBattlefield" then
            refreshFloor()
            obj.ChildAdded:Connect(refreshFloor)
        end
    end)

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
    local BASE_FOV = 70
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
        if shakeAmp > 0.01 and playing and not player:GetAttribute("ReducedCamera") then
            local cam = Workspace.CurrentCamera
            local a = shakeAmp
            cam.CFrame = cam.CFrame
                * CFrame.Angles(
                    rnd:NextNumber(-1, 1) * a * 0.009,
                    rnd:NextNumber(-1, 1) * a * 0.009,
                    rnd:NextNumber(-1, 1) * a * 0.005
                )
                * CFrame.new(rnd:NextNumber(-1, 1) * a * 0.04, rnd:NextNumber(-1, 1) * a * 0.04, 0)
            shakeAmp = shakeAmp * math.exp(-dt * shakeK)
        else
            shakeAmp = 0
        end
    end)

    local function fovTo(value, t)
        if not playing or player:GetAttribute("ReducedCamera") then
            return
        end
        local cam = Workspace.CurrentCamera
        TweenService
            :Create(cam, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = value })
            :Play()
    end

    local cc = Lighting:FindFirstChild("PowerCC")
    if not cc then
        cc = Instance.new("ColorCorrectionEffect")
        cc.Name = "PowerCC"
        cc.Parent = Lighting
    end

    local function pulse(brightness, tint, dur)
        if not playing or player:GetAttribute("ReducedCamera") then
            return
        end
        cc.Brightness = brightness
        cc.TintColor = tint or Color3.new(1, 1, 1)
        TweenService:Create(
            cc,
            TweenInfo.new(dur or 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            { Brightness = 0, TintColor = Color3.new(1, 1, 1) }
        ):Play()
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
        e.Size =
            NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) })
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
        e.Size =
            NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 0.2) })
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
        l.Range = math.min(60, range)
        l.Brightness = brightness
        l.Shadows = false
        l.Parent = p
        TweenService
            :Create(l, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 })
            :Play()
        Debris:AddItem(p, dur + 0.1)
    end

    -- anillo plano que se expande (onda de choque)
    local function ring(pos, color, endDiameter, dur, thickness)
        local p = newPart(
            Vector3.new(thickness or 0.6, 2, 2),
            CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2),
            color,
            Enum.Material.Neon,
            Enum.PartType.Cylinder,
            0.15
        )
        TweenService:Create(
            p,
            TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            { Size = Vector3.new(0.15, endDiameter, endDiameter), Transparency = 1 }
        ):Play()
        Debris:AddItem(p, dur + 0.1)
    end

    -- esfera de energia que explota
    local function domeFlash(pos, color, endDiameter, dur)
        local p = newPart(Vector3.one * 2, CFrame.new(pos), color, Enum.Material.Neon, Enum.PartType.Ball, 0.25)
        TweenService:Create(
            p,
            TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            { Size = Vector3.one * endDiameter, Transparency = 1 }
        ):Play()
        Debris:AddItem(p, dur + 0.1)
    end

    local function debrisBurst(pos, count, power, maxSize)
        local gy = pos.Y
        local pieces = {}
        for _ = 1, count do
            local s = rnd:NextNumber(0.6, maxSize or 2)
            local p = newPart(
                Vector3.new(s, s * rnd:NextNumber(0.5, 1), s * rnd:NextNumber(0.7, 1.2)),
                CFrame.new(pos + Vector3.new(rnd:NextNumber(-3, 3), 0.5, rnd:NextNumber(-3, 3)))
                    * CFrame.Angles(rnd:NextNumber(0, 6), rnd:NextNumber(0, 6), 0),
                DARK:Lerp(Color3.new(), rnd:NextNumber(0, 0.4)),
                Enum.Material.Slate,
                nil,
                0
            )
            local a = rnd:NextNumber(0, PI2)
            local h = rnd:NextNumber(0.4, 1)
            table.insert(pieces, {
                part = p,
                vel = Vector3.new(
                    math.cos(a) * power * (1 - h * 0.5),
                    power * (0.6 + h),
                    math.sin(a) * power * (1 - h * 0.5)
                ),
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
                        p.CFrame = CFrame.new(p.Position + pc.vel * dt)
                            * (p.CFrame - p.Position)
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
                    local part = newPart(
                        Vector3.new((steps - s + 1) / steps * 0.7 + 0.2, 0.15, d + 0.15),
                        CFrame.lookAt((p0 + p1) / 2, p1),
                        s < 3 and Color3.fromRGB(255, 170, 70) or RED,
                        Enum.Material.Neon,
                        nil,
                        1
                    )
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
            local ga, gb =
                groundAt(a.X, a.Z, center.Y + 60) + Vector3.new(0, 0.3, 0),
                groundAt(b.X, b.Z, center.Y + 60) + Vector3.new(0, 0.3, 0)
            local d = (gb - ga).Magnitude
            if d > 0.05 then
                table.insert(
                    parts,
                    newPart(
                        Vector3.new(w, 0.12, d + 0.12),
                        CFrame.lookAt((ga + gb) / 2, gb),
                        RED,
                        Enum.Material.Neon,
                        nil,
                        0.1
                    )
                )
            end
        end
        local function circle(r, seg, w)
            for i = 0, seg - 1 do
                local a0, a1 = i / seg * PI2, (i + 1) / seg * PI2
                line(
                    center + Vector3.new(math.cos(a0) * r, 0, math.sin(a0) * r),
                    center + Vector3.new(math.cos(a1) * r, 0, math.sin(a1) * r),
                    w
                )
            end
        end
        circle(radius, 56, 0.9)
        circle(radius * 0.62, 40, 0.5)
        circle(radius * 0.28, 24, 0.4)
        for i = 0, 7 do
            local a = i / 8 * PI2
            line(
                center + Vector3.new(math.cos(a) * radius * 0.28, 0, math.sin(a) * radius * 0.28),
                center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius),
                0.35
            )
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
        local self =
            setmetatable({ n = n, thick = thick, links = {}, lens = {}, vis = {}, pts = table.create(n + 1) }, Chain)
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
        head.Shape = Enum.PartType.Ball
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
        e.Size = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.5 + thick * 0.6),
            NumberSequenceKeypoint.new(1, 0),
        })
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
            {
                fn = srcFn(caster, { "RightHand", "Right Arm" }),
                phase = 0,
                turns = 3.2,
                h0 = -2.2,
                h1 = 2.0,
                thick = 0.55,
            },
            {
                fn = srcFn(caster, { "LeftHand", "Left Arm" }),
                phase = math.pi,
                turns = 3.2,
                h0 = 2.0,
                h1 = -2.2,
                thick = 0.55,
            },
            {
                fn = srcFn(caster, { "UpperTorso", "Torso" }),
                phase = math.pi / 2,
                turns = 2.4,
                h0 = -0.5,
                h1 = 3.0,
                thick = 0.5,
            },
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
            local bp = groundAt(origin.X + math.cos(ang) * rad, origin.Z + math.sin(ang) * rad, origin.Y + 60)
                - Vector3.new(0, 1.5, 0)
            local H = rnd:NextNumber(20, 52)
            local inward = Vector3.new(origin.X - bp.X, 0, origin.Z - bp.Z)
            inward = inward.Magnitude > 1 and inward.Unit or Vector3.xAxis
            table.insert(tend, {
                chain = Chain.new(g, math.floor(H / 1.6) + 8, rnd:NextNumber(0.6, 1.1)),
                bp = bp,
                H = H,
                inward = inward,
                perp = Vector3.new(-inward.Z, 0, inward.X),
                lean = rnd:NextNumber(5, 16),
                phase = rnd:NextNumber(0, PI2),
                start = delay + rnd:NextNumber(0, 0.3),
                erupted = false,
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
                            return t.bp
                                + Vector3.new(0, t.H * u, 0)
                                + t.inward * (t.lean * u ^ 1.6)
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
        de.Transparency =
            NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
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
            table.insert(
                chains,
                { chain = Chain.new(g, 60, 2.0), ang = ang, dir = dir, bp = bp, baseY = bp.Y, landed = false }
            )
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
                        local d = Vector3.new(
                            center.X + math.cos(ang) * hr,
                            by + A * math.sin(phi) * (1 - 0.5 * contract),
                            center.Z + math.sin(ang) * hr
                        )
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
    -- DESPACHADOR
    ----------------------------------------------------------------------
    -- Electricidad local. Un trazado ramificado por descarga, con filamento blanco y halo azul.
    local v, up, rgb, cf = Vector3.new, Vector3.yAxis, Color3.fromRGB, CFrame.new
    local ice, arc, violet = rgb(225, 252, 255), rgb(61, 183, 255), rgb(121, 107, 255)
    local mobile = UIS.TouchEnabled
    local budget = mobile and 255 or 490
    local lineCount = 0
    local function distance(pos)
        local cam = Workspace.CurrentCamera
        return cam and (cam.CFrame.Position - pos).Magnitude or math.huge
    end
    local function later(t, func)
        task.delay(t, function()
            if fxFolder.Parent then
                func()
            end
        end)
    end
    local function intensity()
        return LocalPlayer:GetAttribute("ReducedCamera") and 0 or 1
    end
    local function node(p, a)
        local t = Instance.new("Attachment")
        t.Position = a - p.Position
        t.Parent = p
        return t
    end
    local function strand(parent, a, b, w0, w1, color, alpha)
        local beam = Instance.new("Beam")
        beam.Attachment0, beam.Attachment1 = a, b
        beam.FaceCamera = true
        beam.LightEmission = 1
        beam.LightInfluence = 0
        beam.Width0, beam.Width1 = w0, w1
        beam.Color = ColorSequence.new(color)
        beam.Transparency = NumberSequence.new(alpha)
        beam.Segments = 1
        beam.Parent = parent
        return beam
    end
    local function bolt(a, b, width, life, forks, tint)
        local delta = b - a
        local len = delta.Magnitude
        if len < 0.2 or lineCount >= budget then
            return
        end
        local high = distance(b) < 155 and not mobile
        local d = delta.Unit
        local side = d:Cross(math.abs(d.Y) < 0.95 and up or Vector3.xAxis).Unit
        local third = side:Cross(d)
        local function offset(s)
            return (side * rnd:NextNumber(-s, s) + third * rnd:NextNumber(-s, s))
        end
        local points = { a, b }
        local span = math.min(34, len * 0.125)
        local steps = len > 90 and 5 or len > 18 and 4 or 3
        if not high then
            steps = math.max(2, steps - 1)
        end
        for _ = 1, steps do
            local sub = { points[1] }
            for i = 2, #points do
                table.insert(sub, (points[i - 1] + points[i]) * 0.5 + offset(span))
                table.insert(sub, points[i])
            end
            points = sub
            span *= 0.55
        end
        local holder = emitterPart((a + b) * 0.5)
        local lines = {}
        local function draw(path, w, branch)
            local prev = node(holder, path[1])
            for i = 2, #path do
                if lineCount + #lines >= budget then
                    break
                end
                local nextPos = node(holder, path[i])
                local t = (i - 1) / (#path - 1)
                local size = w * (branch and 1 - 0.84 * t or 0.99 - 0.27 * t)
                local col = branch and (tint or arc) or ice
                table.insert(lines, { strand(holder, prev, nextPos, size * 1.2, size, col, 0.025), 0.025 })
                if not branch and lineCount + #lines + 1 < budget then
                    table.insert(
                        lines,
                        { strand(holder, prev, nextPos, size * 4.3, size * 3.7, tint or arc, 0.73), 0.73 }
                    )
                end
                prev = nextPos
            end
        end
        draw(points, width, false)
        for _ = 1, (high and forks or math.ceil(forks * 0.6)) do
            local j = rnd:NextInteger(2, #points - 1)
            local dist = len * rnd:NextNumber(0.08, 0.23)
            local head = points[j]
            local endPt = head + d * dist + offset(dist * 1.5)
            draw(
                {
                    head,
                    head:Lerp(endPt, 0.28) + offset(dist * 0.29),
                    head:Lerp(endPt, 0.57) + offset(dist * 0.17),
                    head:Lerp(endPt, 0.78) + offset(dist * 0.15),
                    endPt,
                },
                width * 0.51,
                true
            )
        end
        lineCount += #lines
        spawnEffect({
            duration = life,
            update = function(e)
                local k = clamp01(e / life)
                local alpha = k ^ 1.35
                for _, entry in ipairs(lines) do
                    entry[1].Transparency = NumberSequence.new(entry[2] + (1 - entry[2]) * alpha)
                end
            end,
            cleanup = function()
                lineCount -= #lines
                holder:Destroy()
            end,
        })
    end
    local function fragments(pos, power)
        local holder = emitterPart(pos)
        local e = Instance.new("ParticleEmitter")
        e.Texture = TEX_SPARK
        e.Rate = 0
        e.LightEmission = 1
        e.LightInfluence = 0
        e.Color = ColorSequence.new(ice, arc)
        e.Size = NumberSequence.new(0.85 * power, 0)
        e.Drag = 3.1
        e.Lifetime = NumberRange.new(0.24, 0.72)
        e.Speed = NumberRange.new(20 * power, 55 * power)
        e.Acceleration = v(0, -62, 0)
        e.SpreadAngle = Vector2.new(83, 83)
        e.Orientation = Enum.ParticleOrientation.VelocityParallel
        e.Squash = NumberSequence.new(-0.62)
        e.Parent = holder
        e:Emit(math.floor((mobile and 12 or 25) * power))
        Debris:AddItem(holder, 1)
    end
    -- Sonido espacial por capas. Atributos opcionales de PowerClient para muestras propias.
    local function sound(pos, attr, fallback, vol, speed, wet)
        local holder = emitterPart(pos)
        local src = Instance.new("Sound")
        local id = script:GetAttribute(attr)
        src.SoundId = tonumber(id) and ("rbxassetid://" .. tostring(id)) or ("rbxasset://sounds/" .. fallback)
        src.Volume = vol
        src.RollOffMinDistance = 22
        src.RollOffMaxDistance = 280
        src.RollOffMode = Enum.RollOffMode.InverseTapered
        src.PlaybackSpeed = tonumber(id) and 1 or speed
        if wet then
            local tail = Instance.new("ReverbSoundEffect")
            tail.DecayTime = wet
            tail.WetLevel = -5
            tail.DryLevel = -1
            tail.Parent = src
        end
        src.Parent = holder
        src:Play()
        Debris:AddItem(holder, 6)
        return src
    end
    local function thunder(pos, big)
        sound(pos, "ArcSound", "metalstone.mp3", big and 1 or 0.65, rnd:NextNumber(0.84, 1.08), 0.72)
        later(math.min(distance(pos) / 850, 0.27) + 0.038, function()
            sound(pos, "ThunderSound", "stone2.mp3", big and 1.35 or 0.7, big and 0.33 or 0.55, 2.6)
            if big and not tonumber(script:GetAttribute("ThunderSound")) then
                later(0.14, function()
                    sound(pos, "LowSound", "bass.wav", 1.05, 0.53, 2.8)
                end)
                later(0.28, function()
                    sound(pos, "LowSound", "stone3.mp3", 0.66, 0.29, 2.9)
                end)
            end
        end)
    end
    -- Se ajusta C0 a partir de la pose en reposo y se restaura incluso si muere el personaje.
    local function gesture(model, slot, duration)
        if not model or not model.Parent then
            return
        end
        local joints = {}
        for _, joint in ipairs(model:GetDescendants()) do
            if joint:IsA("Motor6D") then
                local name = joint.Name:gsub(" ", "")
                local right = name == "RightShoulder"
                if right or (name == "LeftShoulder" and slot ~= 1) or name == "Waist" then
                    local sign = right and 1 or -1
                    local angle = slot == 4 and 2.47 or slot == 2 and -0.77 or slot == 3 and 1.03 or 1.56
                    local roll = slot == 3 and 1.3 or slot == 4 and 0.54 or 0.14
                    local rot = CFrame.Angles(angle, 0, sign * roll)
                    if name == "Waist" then
                        rot = CFrame.Angles(slot == 2 and -0.54 or 0.13, slot == 1 and 0.39 or 0, 0)
                    end
                    local rest = joint.C0
                    local goal = cf(rest.Position) * rot * (rest - rest.Position)
                    table.insert(joints, { joint, rest, goal })
                end
            end
        end
        spawnEffect({
            duration = duration + 0.24,
            update = function(e)
                if not model.Parent then
                    return true
                end
                local w = easeOut(math.min(e / math.min(0.24, duration * 0.64), 1 - (e - duration) / 0.24))
                for _, j in ipairs(joints) do
                    if j[1].Parent then
                        j[1].C0 = j[2]:Lerp(j[3], w)
                    end
                end
            end,
            cleanup = function()
                for _, j in ipairs(joints) do
                    if j[1].Parent then
                        j[1].C0 = j[2]
                    end
                end
            end,
        })
    end
    -- El perímetro de aviso se proyecta en el suelo real, incluso en la escalinata.
    local function perimeter(center, r, life, color, w)
        local n = mobile and 24 or 42
        local holder = emitterPart(center)
        local lines = {}
        local first, prev
        for i = 0, n do
            local a = i * PI2 / n
            local here = center + v(math.cos(a) * r, 0, math.sin(a) * r)
            local q = i == n and first or node(holder, groundAt(here.X, here.Z, center.Y + 40) + up * 0.24)
            if prev then
                table.insert(lines, strand(holder, prev, q, w, w, color, 0.24))
            else
                first = q
            end
            prev = q
        end
        spawnEffect({
            duration = life,
            update = function(e)
                local t = clamp01(e / life)
                local alpha = 0.22 + 0.21 * (1 - t) + 0.56 * easeIn((t - 0.84) / 0.16)
                for _, beam in ipairs(lines) do
                    beam.Transparency = NumberSequence.new(alpha)
                end
            end,
            cleanup = function()
                holder:Destroy()
            end,
        })
    end
    local function strikePoint(pos)
        return pos + v(-16, 157, 7)
    end
    local function clouds(center, duration)
        local holder = emitterPart(strikePoint(center))
        holder.Size = v(76, 9, 68)
        local e = Instance.new("ParticleEmitter")
        e.Texture = TEX_SMOKE
        e.Rate = 0
        e.Rotation = NumberRange.new(0, 360)
        e.RotSpeed = NumberRange.new(18, 38)
        e.LightEmission = 0.23
        e.LightInfluence = 0.3
        e.Size = NumberSequence.new(42, 77)
        e.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.32, 0.46),
            NumberSequenceKeypoint.new(1, 1),
        })
        e.Lifetime = NumberRange.new(duration + 0.4, duration + 1.7)
        e.Color = ColorSequence.new(rgb(25, 29, 65), rgb(89, 107, 169))
        e.Speed = NumberRange.new(0, 2)
        e.Parent = holder
        e:Emit(mobile and 14 or 29)
        Debris:AddItem(holder, duration + 2)
    end
    function VFX.Charge(p)
        local duration = math.max(0.08, p.duration - math.max(0, Workspace:GetServerTimeNow() - p.stamp))
        local ult = p.slot == 4
        local localCast = LocalPlayer.UserId == p.owner
        local root = rootOf(p.caster)
        if root then
            gesture(p.caster, p.slot, duration)
        end
        local hand = root and srcFn(p.caster, { "RightHand", "Right Arm", "RightLowerArm" })
        if p.radius then
            perimeter(p.pos, p.radius, duration, arc, 0.27)
        end
        if ult then
            clouds(p.pos, duration)
            perimeter(p.pos, 14, duration, ice, 0.17)
            sound(p.pos, "ChargeSound", "electronicpingshort.wav", 0.43, 0.43, 1.85)
        end
        if localCast and intensity() > 0 then
            fovTo(ult and 60 or 66, duration * 0.84)
        end
        local sphere = newPart(Vector3.one * 0.3, cf(p.pos), ice, Enum.Material.Neon, Enum.PartType.Ball, 0.05)
        local light = Instance.new("PointLight")
        light.Color = arc
        light.Range = 14
        light.Parent = sphere
        local nextT = 0
        spawnEffect({
            duration = duration,
            update = function(e)
                if p.caster and (not rootOf(p.caster) or (p.caster:GetAttribute("Held") or 0) > 0) then
                    return true
                end
                local t = clamp01(e / duration)
                local source = hand and hand() or p.pos + up * 2
                sphere.Position = source
                sphere.Size = Vector3.one * (0.29 + 0.79 * t)
                light.Brightness = 1 + 4 * t
                if e < nextT then
                    return
                end
                nextT = e + (mobile and 0.137 or 0.096)
                local a = e * 13
                local dir = v(math.cos(a), 0, math.sin(a))
                if root then
                    bolt(source, root.Position + dir * 1.25, 0.12, 0.14, 1)
                end
                if ult then
                    local focus = p.pos + up * (0.8 + t * 6)
                    bolt(p.pos + dir * (28 - 19 * t) + up * 2, focus, 0.16, 0.19, 2, violet)
                    if t > 0.48 then
                        bolt(
                            strikePoint(p.pos),
                            p.pos + up * (135 * (1 - t) + 10) + dir * 7,
                            0.25 + 0.4 * t,
                            0.16,
                            3,
                            violet
                        )
                    end
                elseif p.slot == 3 then
                    bolt(p.pos + dir * (18 - 15 * t) + up, source, 0.18, 0.14, 2)
                end
            end,
            cleanup = function()
                sphere:Destroy()
                if localCast then
                    fovTo(BASE_FOV, 0.35)
                end
            end,
        })
    end
    function VFX.Arc(p)
        local first = p.hop == 1
        local a = p.origin
        if first and rootOf(p.caster) then
            a = srcFn(p.caster, { "RightHand", "Right Arm" })()
        end
        bolt(a, p.pos, first and 0.48 or 0.29, 0.235, first and 5 or 2)
        later(0.06, function()
            bolt(a, p.pos, 0.17, 0.185, 1, violet)
        end)
        flash(p.pos, arc, 19, 4.6, 0.29)
        fragments(p.pos, 0.78)
        if first then
            thunder(p.pos, false)
            if LocalPlayer.UserId == p.owner and intensity() > 0 then
                shake(1.3, 0.19)
            end
        end
    end
    function VFX.FlashStep(p)
        local path = p.path
        local last = path[#path]
        gesture(p.caster, 2, p.duration)
        if LocalPlayer.UserId == p.owner and intensity() > 0 then
            fovTo(81, 0.09)
            later(p.duration, function()
                fovTo(BASE_FOV, 0.38)
            end)
        end
        sound(p.pos, "DashSound", "action_falling.mp3", 0.6, 1.92, 0.55)
        for i = 1, #path - 1, 3 do
            later((i - 1) / (#path - 1) * p.duration, function()
                local a = path[i]
                local b = path[math.min(i + 3, #path)]
                bolt(a, b, 0.43, 0.24, 2)
                bolt(a - up * 1.8, b - up * 1.8, 0.18, 0.32, 1, violet)
                flash(a, arc, 11, 2.7, 0.17)
            end)
        end
        later(p.duration, function()
            fragments(last, 1.08)
        end)
    end
    function VFX.Strike(p)
        local pos, big = p.pos, p.ultimate
        local top = big and strikePoint(pos) or pos + up * 6
        local size = big and 2 or 1
        if big then
            -- Líder, retorno de gran intensidad y filamentos residuales.
            bolt(top, pos, 1.96, 0.41, 9)
            later(0.075, function()
                bolt(top, pos, 1.13, 0.52, 6, violet)
            end)
            later(0.19, function()
                bolt(top + v(7, 0, 4), pos, 0.54, 0.42, 4)
            end)
        end
        flash(pos + up * 5, arc, 29 * size, big and 10 or 6, 0.54)
        thunder(pos, big)
        domeFlash(pos + up * 1.9, ice, 6 * size, 0.27)
        ring(pos + up * 0.38, arc, 2 * p.radius, 0.52, 0.24)
        fragments(pos + up * 0.72, size)
        dustBurst(pos + up * 0.39, mobile and 12 or 28, 4 * size, 26 * size)
        if big and distance(pos) < 115 then
            debrisBurst(pos, mobile and 7 or 15, 44, 1.28)
        end
        for _, hit in ipairs(p.hits) do
            bolt(pos + up * 3, hit, 0.37, 0.34, 2)
            fragments(hit, 0.56)
        end
        for i = 1, (mobile and 5 or 9) do
            local a = i * 2.4
            local dir = v(math.cos(a), 0, math.sin(a))
            local q = pos + dir * rnd:NextNumber(p.radius * 0.54, p.radius)
            local dest = groundAt(q.X, q.Z, pos.Y + 40) + up * 0.39
            later(i * 0.022, function()
                bolt(pos + up * 0.84, dest, 0.2, 0.41, 1, i % 2 == 0 and arc or violet)
                if big and i % 2 == 1 then
                    bolt(dest + up * 21 - dir * 6, dest, 0.38, 0.33, 3)
                end
            end)
        end
        if intensity() > 0 then
            shakeAt(pos, big and 3.9 or 2.1, 0.56)
            pulseAt(pos, big and 0.14 or 0.08, rgb(175, 221, 255), 0.45)
            if LocalPlayer.UserId == p.owner then
                fovTo(big and 80 or 75, 0.085)
                later(0.106, function()
                    fovTo(BASE_FOV, 0.63)
                end)
            end
        end
    end
    -- Relámpagos del horizonte. Sin destellos globales ni piezas replicadas por el servidor.
    function VFX.SkyArc()
        local s = rnd:NextInteger(0, 1) * 2 - 1
        local bottom = v(s * rnd:NextNumber(149, 314), 100, -543)
        bolt(bottom + v(-s * 72, 278, -95), bottom, 1.17, 0.45, 6, rgb(255, 158, 113))
    end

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
        warn(
            "[PowerClient] No llega "
                .. name
                .. ": falta el Script PowerSystem en ServerScriptService (o esta desactivado). Sigo esperando..."
        )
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
    if not playing or type(payload) ~= "table" then
        return
    end
    local pos = payload.pos or payload.origin or payload.center
    if pos and Workspace.CurrentCamera and (pos - Workspace.CurrentCamera.CFrame.Position).Magnitude > 335 then
        return
    end
    VFX.Handle(kind, payload)
end)

----------------------------------------------------------------------
-- DATOS
----------------------------------------------------------------------
local RED = Color3.fromRGB(255, 52, 36)
local GOLD = Color3.fromRGB(255, 190, 90)

local POWERS = {
    {
        id = "Chains",
        name = "CADENAS DEL ABISMO",
        color = Color3.fromRGB(255, 106, 83),
        abilities = {
            {
                name = "Cadena atrapadora",
                short = "Atrapar",
                cd = 9,
                desc = "Levanta a un rival y lo estrella contra el suelo.",
            },
            {
                name = "Tormenta de cadenas",
                short = "Tormenta",
                cd = 14,
                desc = "Inmoviliza hasta ocho enemigos a tu alrededor.",
            },
            {
                name = "Látigo circular",
                short = "Látigo",
                cd = 7,
                desc = "Gira las cadenas y empuja a los rivales cercanos.",
            },
            { name = "Prisión del abismo", short = "Prisión", cd = 30, desc = "Encierra y aplasta hasta cuatro enemigos." },
        },
    },
    {
        id = "Lightning",
        name = "TORMENTA DE RAYOS",
        color = Color3.fromRGB(97, 212, 255),
        abilities = {
            { name = "Arco voltaico", short = "Arco", cd = 4, desc = "Salta entre tres rivales. Cada salto pierde fuerza." },
            { name = "Paso de luz", short = "Paso", cd = 6, desc = "Avanza hasta 42 studs y golpea a quienes atraviesas." },
            { name = "Pulso iónico", short = "Pulso", cd = 10, desc = "Carga el suelo y repele a los enemigos cercanos." },
            {
                name = "Juicio del cielo",
                short = "Juicio",
                cd = 28,
                desc = "Marca un círculo y fulmina su centro tras 1,85 s.",
            },
        },
    },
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
    return new(
        "UIStroke",
        {
            Color = color,
            Thickness = th,
            Transparency = tr or 0,
            ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border,
        },
        o
    )
end

local function tw(o, t, props, style, dir)
    local tween = TweenService:Create(
        o,
        TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
        props
    )
    tween:Play()
    return tween
end

local function label(parent, props)
    local d = {
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextColor3 = Color3.new(1, 1, 1),
        TextScaled = false,
        TextWrapped = true,
        BorderSizePixel = 0,
    }
    for k, v in pairs(props) do
        d[k] = v
    end
    return new("TextLabel", d, parent)
end

local function setControls(enabled)
    pcall(function()
        local pm = require(player:WaitForChild("PlayerScripts", 8):WaitForChild("PlayerModule", 8))
        local c = pm:GetControls()
        if enabled then
            c:Enable()
        else
            c:Disable()
        end
    end)
end

local gui = new("ScreenGui", {
    Name = "PowerUI",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 50,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, player:WaitForChild("PlayerGui"))

-- barras cinematograficas (arriba y abajo)
local barTop = new(
    "Frame",
    { Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 100 },
    gui
)
local barBot = new("Frame", {
    Size = UDim2.new(1, 0, 0, 0),
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.fromScale(0, 1),
    BackgroundColor3 = Color3.new(0, 0, 0),
    BorderSizePixel = 0,
    ZIndex = 100,
}, gui)

local function bars(show, t)
    local h = show and 0.046 or 0
    tw(barTop, t or 0.5, { Size = UDim2.new(1, 0, h, 0) })
    tw(barBot, t or 0.5, { Size = UDim2.new(1, 0, h, 0) })
end

-- fundido a negro
local fade = new("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = Color3.new(0, 0, 0),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ZIndex = 200,
    Active = false,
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
        local pos =
            Vector3.new(math.sin(t * 0.062) * 64, 31 + math.sin(t * 0.17) * 8, 149 - 32 * math.sin(t * 0.066))
        local camNow = Workspace.CurrentCamera
        if not camNow then
            return
        end
        local vp = camNow.ViewportSize
        local offset = vp.X > vp.Y * 1.27 and -246 or 0
        local look = Vector3.new(offset, 175 + math.sin(t * 0.11) * 15, -560)
        camNow.CameraType = Enum.CameraType.Scriptable
        camNow.CFrame = CFrame.lookAt(pos, look)
        camNow.Focus = CFrame.new(look)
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
-- Trazos geométricos en vez de depender de las fuentes emoji del dispositivo.
local function glyph(parent, which, color, pixels)
    local box = new(
        "Frame",
        {
            Size = UDim2.fromOffset(44, 44),
            Position = UDim2.fromScale(0.5, 0.5),
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundTransparency = 1,
        },
        parent
    )
    new("UIScale", { Scale = pixels / 44 }, box)
    local function line(a, b, c, d, w)
        new(
            "Frame",
            {
                Position = UDim2.fromOffset((a + c) / 2, (b + d) / 2),
                AnchorPoint = Vector2.new(0.5, 0.5),
                Size = UDim2.fromOffset(math.sqrt((c - a) ^ 2 + (d - b) ^ 2) + 1, w or 2.7),
                Rotation = math.deg(math.atan2(d - b, c - a)),
                BackgroundColor3 = color,
                BorderSizePixel = 0,
            },
            box
        )
    end
    local function oval(x, y, w, h, a)
        local t = new(
            "Frame",
            {
                Position = UDim2.fromOffset(x, y),
                AnchorPoint = Vector2.new(0.5, 0.5),
                Size = UDim2.fromOffset(w, h),
                Rotation = a or 0,
                BackgroundTransparency = 1,
            },
            box
        )
        corner(t, UDim.new(1, 0))
        stroke(t, color, 2.3)
    end
    if which == 1 then
        line(27, 3, 12, 24, 4)
        line(12, 24, 31, 19, 3.5)
        line(31, 19, 17, 41, 4)
        line(27, 3, 22, 17, 2)
    elseif which == 2 then
        for i = 0, 1 do
            line(10 + 13 * i, 9, 21 + 13 * i, 22, 3)
            line(21 + 13 * i, 22, 10 + 13 * i, 35, 3)
        end
    elseif which == 3 then
        oval(22, 22, 35, 35)
        oval(22, 22, 18, 18)
        line(22, 18, 22, 26)
    elseif which == 4 then
        line(6, 16, 12, 32)
        line(12, 32, 32, 32)
        line(32, 32, 38, 16)
        line(6, 16, 16, 22)
        line(16, 22, 22, 7)
        line(22, 7, 28, 22)
        line(28, 22, 38, 16)
        line(15, 37, 29, 37)
    else
        oval(16, 28, 13, 23, 42)
        oval(28, 16, 13, 23, 42)
        line(17, 27, 27, 17)
    end
end
local function buildSelection()
    local root = new(
        "CanvasGroup",
        { Name = "Select", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1, ZIndex = 110 },
        gui
    )
    local shadow = new(
        "Frame",
        { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(4, 8, 17), BorderSizePixel = 0 },
        root
    )
    new("UIGradient", { Transparency = NumberSequence.new(0.09, 0.79), Rotation = -16 }, shadow)
    local panel = new(
        "Frame",
        {
            Size = UDim2.fromOffset(468, 481),
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundTransparency = 0.09,
            BorderSizePixel = 0,
            BackgroundColor3 = Color3.fromRGB(12, 17, 29),
        },
        root
    )
    corner(panel, UDim.new(0, 16))
    local edge = stroke(panel, GOLD, 1.4, 0.44)
    local scale = new("UIScale", {}, panel)
    local function fit()
        local vp = root.AbsoluteSize
        if vp.X < 1 or vp.Y < 1 then
            vp = Workspace.CurrentCamera.ViewportSize
        end
        scale.Scale = math.min((vp.X - 24) / 468, (vp.Y - 32) / 481, 1.32)
        local cx = vp.X > vp.Y * 1.27 and math.max(vp.X * 0.26, 468 * scale.Scale / 2 + 34) or vp.X * 0.5
        panel.Position = UDim2.new(0, math.round(cx), 0.5, 0)
    end
    fit()
    root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    local function txt(x, y, w, h, text, size, face)
        return label(
            panel,
            {
                Text = text,
                TextSize = size,
                Font = face or Enum.Font.GothamMedium,
                TextColor3 = Color3.fromRGB(222, 227, 237),
                Position = UDim2.fromOffset(x, y),
                Size = UDim2.fromOffset(w, h),
                TextXAlignment = Enum.TextXAlignment.Left,
            }
        )
    end
    local selected = POWERS[2]
    local gold = txt(23, 16, 423, 16, "C I U D A D E L A    /    E C L I P S E", 11, Enum.Font.GothamBold)
    gold.TextColor3 = GOLD
    txt(22, 34, 422, 40, "Elige tu poder", 36, Enum.Font.Antique)
    local tabs, rows = {}, {}
    for i = 1, 2 do
        local pw = POWERS[i]
        local button = new(
            "TextButton",
            {
                Size = UDim2.fromOffset(205, 62),
                Position = UDim2.fromOffset(23 + (i - 1) * 217, 86),
                BackgroundColor3 = Color3.fromRGB(22, 31, 50),
                Text = "",
                AutoButtonColor = false,
                BorderSizePixel = 0,
            },
            panel
        )
        corner(button, UDim.new(0, 9))
        local icon = new(
            "Frame",
            { Position = UDim2.fromOffset(7, 8), Size = UDim2.fromOffset(46, 46), BackgroundTransparency = 1 },
            button
        )
        glyph(icon, i == 2 and 1 or 0, pw.color, 36)
        local desc = label(
            button,
            {
                Position = UDim2.fromOffset(55, 5),
                Size = UDim2.fromOffset(144, 52),
                Text = i == 2 and "Tormenta de rayos" or "Cadenas del abismo",
                TextXAlignment = Enum.TextXAlignment.Left,
                TextSize = 16,
            }
        )
        tabs[i] = { btn = button, desc = desc, edge = stroke(button, pw.color, 1.6) }
    end
    for i = 1, 4 do
        local y = 164 + (i - 1) * 51
        local numeral = txt(22, y, 39, 44, ROMAN[i], 22, Enum.Font.Antique)
        local title = txt(65, y, 293, 21, "", 17, Enum.Font.GothamBold)
        local detail = txt(65, y + 20, 385, 27, "", 13)
        detail.TextColor3 = Color3.fromRGB(180, 192, 211)
        local timer = txt(371, y, 73, 21, "", 14)
        timer.TextXAlignment = Enum.TextXAlignment.Right
        rows[i] = { numeral, title, detail, timer }
    end
    local confirm = new(
        "TextButton",
        {
            Position = UDim2.fromOffset(23, 377),
            Size = UDim2.fromOffset(422, 55),
            Text = "ELEGIR PODER",
            TextSize = 17,
            Font = Enum.Font.GothamBold,
            TextColor3 = Color3.fromRGB(7, 16, 27),
            BorderSizePixel = 0,
        },
        panel
    )
    corner(confirm, UDim.new(0, 9))
    local foot = txt(20, 441, 428, 26, "Próximamente   /   Sombras · Llamas · Hielo · Sangre", 12)
    foot.TextColor3 = Color3.fromRGB(156, 166, 189)
    foot.TextXAlignment = Enum.TextXAlignment.Center
    local function selectPower(pw)
        selected = pw
        edge.Color = pw.color
        for i, t in ipairs(tabs) do
            local on = POWERS[i] == pw
            t.edge.Transparency = on and 0.03 or 0.77
            t.btn.BackgroundColor3 = on and pw.color:Lerp(Color3.fromRGB(9, 15, 26), 0.79)
                or Color3.fromRGB(20, 26, 38)
            t.desc.TextColor3 = on and Color3.new(1, 1, 1) or Color3.fromRGB(165, 171, 184)
        end
        for i, row in ipairs(rows) do
            local ab = pw.abilities[i]
            row[1].TextColor3 = i == 4 and GOLD or pw.color
            row[2].Text = ab.name
            row[3].Text = ab.desc
            row[4].TextColor3 = pw.color
            row[4].Text = ab.cd .. " s"
        end
        confirm.BackgroundColor3 = pw.color:Lerp(Color3.new(1, 1, 1), 0.22)
    end
    for i, t in ipairs(tabs) do
        t.btn.Activated:Connect(function()
            selectPower(POWERS[i])
        end)
    end
    selectPower(selected)
    tw(root, 0.45, { GroupTransparency = 0 })
    return root, confirm, function()
        return selected
    end
end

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
    banner.TextSize = big and 32 or 25
    banner.Position = UDim2.new(0.5, 0, 0.21, 14)
    local bs = banner:FindFirstChildOfClass("UIStroke")
    bs.Transparency = 1
    tw(banner, 0.18, { TextTransparency = 0, Position = UDim2.new(0.5, 0, 0.21, 0) }, Enum.EasingStyle.Back)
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
    if not slot or not currentPower or not playing then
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
    local accent = power.color
    local dark = Color3.fromRGB(12, 17, 29)
    local bar = new(
        "Frame",
        {
            Name = "Hotbar",
            AnchorPoint = Vector2.new(0.5, 1),
            Position = UDim2.new(0.5, 0, 1, -20),
            Size = UDim2.fromOffset(380, 102),
            BackgroundTransparency = 1,
            ZIndex = 20,
        },
        gui
    )
    local scale = new("UIScale", {}, bar)
    local function fit()
        local vp = gui.AbsoluteSize
        if vp.X < 1 or vp.Y < 1 then
            vp = Workspace.CurrentCamera.ViewportSize
        end
        local portrait = vp.Y > vp.X
        local mobile = UIS.TouchEnabled
        local available = mobile and not portrait and vp.X - 280 or vp.X - 24
        scale.Scale = math.clamp(math.min(available / 380, vp.Y / (mobile and 410 or 640)), 0.55, 1.18)
        bar.Position = UDim2.new(0.5, 0, 1, mobile and (portrait and -185 or -12) or -22)
    end
    fit()
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    local motion = new(
        "TextButton",
        {
            Position = UDim2.new(1, -15, 0, 53),
            AnchorPoint = Vector2.new(1, 0),
            Size = UDim2.fromOffset(128, 34),
            BackgroundColor3 = dark,
            BackgroundTransparency = 0.21,
            TextColor3 = accent,
            TextSize = 12,
            Font = Enum.Font.GothamBold,
            Text = "Cámara · Cine",
            BorderSizePixel = 0,
            ZIndex = 35,
        },
        gui
    )
    corner(motion, UDim.new(0, 9))
    motion.Activated:Connect(function()
        local reduced = not player:GetAttribute("ReducedCamera")
        player:SetAttribute("ReducedCamera", reduced)
        motion.Text = reduced and "Cámara · Suave" or "Cámara · Cine"
        if reduced then
            tw(Workspace.CurrentCamera, 0.2, { FieldOfView = 70 })
        end
    end)
    for i, ab in ipairs(power.abilities) do
        local ult = i == 4
        local color = ult and GOLD or accent
        local holder = new(
            "Frame",
            { Size = UDim2.fromOffset(95, 102), Position = UDim2.fromOffset((i - 1) * 95, 0), BackgroundTransparency = 1 },
            bar
        )
        local btn = new(
            "TextButton",
            {
                Size = UDim2.fromOffset(71, 71),
                AnchorPoint = Vector2.new(0.5, 0),
                Position = UDim2.new(0.5, 0, 0, 4),
                BackgroundColor3 = dark,
                Text = "",
                AutoButtonColor = false,
                BorderSizePixel = 0,
            },
            holder
        )
        corner(btn, UDim.new(1, 0))
        local st = stroke(btn, color, 2.5)
        local shrink = new("UIScale", {}, btn)
        local inner = new(
            "Frame",
            {
                Size = UDim2.fromScale(0.86, 0.86),
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                BackgroundColor3 = color,
                BackgroundTransparency = 0.87,
                BorderSizePixel = 0,
            },
            btn
        )
        corner(inner, UDim.new(1, 0))
        stroke(inner, color, 1, 0.6)
        glyph(inner, (i == 1 and power.id == "Chains") and 0 or i, color, 39)
        local overlay = new(
            "Frame",
            { Size = UDim2.fromScale(1, 1), BackgroundColor3 = dark, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 5 },
            btn
        )
        corner(overlay, UDim.new(1, 0))
        local cdText = label(overlay, { Size = UDim2.fromScale(1, 1), Text = "", TextSize = 25, ZIndex = 6 })
        local badge = label(
            btn,
            {
                Size = UDim2.fromOffset(24, 24),
                Position = UDim2.new(1, -18, 0, -3),
                Text = tostring(i),
                TextSize = 13,
                TextColor3 = dark,
                BackgroundColor3 = color,
                BackgroundTransparency = 0,
                ZIndex = 9,
            }
        )
        corner(badge, UDim.new(1, 0))
        local name = label(
            holder,
            {
                Position = UDim2.fromOffset(0, 79),
                Size = UDim2.fromOffset(95, 23),
                TextSize = 12,
                Text = ab.short or ab.name,
                TextColor3 = Color3.fromRGB(244, 244, 255),
                TextStrokeTransparency = 0.3,
            }
        )
        btn.Activated:Connect(function()
            press(i)
        end)
        slots[i] = { btn = btn, stroke = st, overlay = overlay, text = cdText, scale = shrink, color = color }
    end
    banner = label(
        gui,
        {
            Size = UDim2.new(0.85, 0, 0, 50),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.21),
            Text = "",
            Font = Enum.Font.Antique,
            TextTransparency = 1,
            ZIndex = 30,
            TextColor3 = Color3.fromRGB(242, 246, 255),
        }
    )
    stroke(banner, accent, 2, 1, Enum.ApplyStrokeMode.Contextual)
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
            s.stroke.Color = s.color
            pop(s)
        end
    end
end)

CooldownEvt.OnClientEvent:Connect(function(idx, dur)
    local wasReady = os.clock() >= (cdEnd[idx] or 0)
    if dur <= 0 then
        cdEnd[idx] = 0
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
local function chosen(power, root)
    tw(fade, 0.27, { BackgroundTransparency = 0 })
    task.wait(0.33)
    root:Destroy()
    stopOrbit()
    currentPower = power
    local title = label(
        gui,
        {
            Size = UDim2.fromScale(0.9, 0.135),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Text = power.name,
            Font = Enum.Font.Antique,
            TextScaled = true,
            TextColor3 = power.color,
            TextTransparency = 1,
            ZIndex = 210,
        }
    )
    new("UITextSizeConstraint", { MaxTextSize = 54 }, title)
    tw(title, 0.32, { TextTransparency = 0 })
    task.wait(0.78)
    tw(title, 0.4, { TextTransparency = 1 })
    tw(fade, 0.62, { BackgroundTransparency = 1 })
    bars(false, 0.3)
    task.delay(0.7, function()
        title:Destroy()
    end)
    setControls(true)
    buildHotbar(power)
    playing = true
    task.spawn(function()
        while gui.Parent do
            task.wait(math.random(12, 21))
            if playing then
                VFX.SkyArc()
            end
        end
    end)
end

local function run()
    while not Workspace:GetAttribute("BattlefieldReady") do
        task.wait(0.15)
    end
    if not player.Character then
        player.CharacterAdded:Wait()
    end
    -- Se da prioridad exclusiva a la introducción. También admite instalar sólo el mapa y los poderes.
    local start = os.clock()
    while player:GetAttribute("IntroTerminada") == nil and os.clock() - start < 2 do
        task.wait(0.08)
    end
    while player:GetAttribute("IntroTerminada") == false and os.clock() - start < 60 do
        task.wait(0.1)
    end
    gui.Enabled = true
    task.wait(0.26)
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
        for _, child in ipairs(root:GetDescendants()) do
            if child:IsA("TextButton") then
                child.Active = false
            end
        end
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
            for _, child in ipairs(root:GetDescendants()) do
                if child:IsA("TextButton") then
                    child.Active = true
                end
            end
            busy = false
            return
        end
        tw(root, 0.6, { GroupTransparency = 1 })
        chosen(power, root)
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
