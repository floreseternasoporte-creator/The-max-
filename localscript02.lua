-- PowerClient | StarterPlayer > StarterPlayerScripts.
-- Puño astral / Cadenas del Abismo / Tormenta de Rayos. Efectos locales, selector y controles táctiles.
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
            local moment = os.clock() * 32
            cam.CFrame = cam.CFrame
                * CFrame.Angles(
                    math.noise(moment, 1.3) * a * 0.013,
                    math.noise(moment, 3.3) * a * 0.013,
                    math.noise(moment, 7.16) * a * 0.006
                )
                * CFrame.new(math.noise(moment, 9.2) * a * 0.046, math.noise(moment, 2.49) * a * 0.046, 0)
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
    -- Cada cinta comparte los vértices entre tramos y su dueño elimina todo al expirar.
    local liveRibbons = 0
    local limit = mobile and 250 or 510
    local pink, skyBlue, white, deep = rgb(255, 77, 146), rgb(52, 198, 255), rgb(226, 249, 255), rgb(35, 79, 220)
    local function radial(angle)
        return v(math.cos(angle), 0, math.sin(angle))
    end
    local function ribbon(origin, count, life, color, alpha, width, shape, critical)
        local dist = distance(origin)
        if dist > 250 or dist > 135 and not critical then
            return
        end
        if mobile or dist > 105 then
            count = math.max(3, math.floor(count * 0.62))
        end
        local room = limit - liveRibbons + (critical and 66 or 0)
        if room < math.min(6, count) then
            return
        end
        count = math.min(room, count)
        local root = emitterPart(origin)
        local knots, lines = {}, {}
        for i = 0, count do
            local t = i / count
            local pt = node(root, origin)
            knots[i + 1] = pt
            if i > 0 then
                local beam = strand(root, knots[i], pt, width, width, color, alpha)
                lines[i] = beam
            end
        end
        liveRibbons += count
        local nextFrame = 0
        local function step(e)
            if e < nextFrame then
                return
            end
            nextFrame = e + (mobile and 0.029 or 0.012)
            local u = clamp01(e / life)
            local fade = NumberSequence.new(math.min(1, alpha + (1 - alpha) * u ^ 1.75))
            local last
            for i = 0, count do
                local point, gain = shape(i / count, u, e)
                if not point then
                    return true
                end
                knots[i + 1].Position = point - origin
                local size = math.max(0.003, width * (gain or 1) * (1 - u * 0.68))
                if i > 0 then
                    local b = lines[i]
                    b.Width0, b.Width1 = last, size
                    b.Transparency = fade
                end
                last = size
            end
        end
        spawnEffect({
            duration = life,
            update = step,
            cleanup = function()
                liveRibbons -= count
                root:Destroy()
            end,
        })
    end
    local function basis(normal)
        local x = normal:Cross(math.abs(normal.Y) < 0.93 and up or Vector3.xAxis)
        if x.Magnitude < 0.001 then
            return Vector3.xAxis, Vector3.zAxis
        end
        x = x.Unit
        return x, normal:Cross(x).Unit
    end
    local function wave(pos, normal, r0, r1, life, color, width, gap, move)
        local x, y = basis(normal)
        local a0 = rnd:NextNumber(0, PI2)
        ribbon(pos, 32, life, color, 0.17, width, function(t, u)
            local a = a0 + t * (PI2 - (gap or 0)) + u * 0.55
            local r = r0 + (r1 - r0) * easeOut(u)
            local q = pos + (x * math.cos(a) + y * math.sin(a)) * r + normal * ((move or 0) * u)
            return q, (gap and math.sin(t * math.pi) ^ 0.55 or 1) * (0.85 + 0.15 * math.sin(7 * a + u * 3))
        end, true)
    end
    -- Muestreo del borde final para ajustarlo al terreno sin lanzar rayos en cada fotograma.
    local function ring(pos, color, diameter, duration, width)
        local r = diameter * 0.5
        local bounds = {}
        for i = 0, 16 do
            local q = pos + radial(i * PI2 / 16) * r
            local g = groundAt(q.X, q.Z, q.Y + 38)
            bounds[i] = math.clamp(g.Y + 0.28 - pos.Y, -r * 0.52, r * 0.52)
        end
        ribbon(pos, 48, duration, color, 0.22, (width or 0.5) * 0.72, function(t, u)
            local a = t * PI2
            local k = easeOut(u)
            local i = math.min(15, math.floor(t * 16))
            local dy = lerp(bounds[i], bounds[i + 1], t * 16 - i)
            return pos + radial(a) * r * (0.055 + 0.945 * k) + up * (0.18 + k * dy), 0.76 + 0.24 * math.cos(a * 8)
        end, true)
    end
    local function mist(pos, color, radius, life, amount)
        local holder = emitterPart(pos)
        local e = Instance.new("ParticleEmitter")
        e.Texture = TEX_SMOKE
        e.Color = ColorSequence.new(color, rgb(88, 93, 109))
        e.LightEmission = 0.34
        e.LightInfluence = 0.38
        e.Rate = 0
        e.Size = NumberSequence.new(radius * 0.22, radius)
        e.Drag = 4
        e.SpreadAngle = Vector2.new(175, 175)
        e.Rotation = NumberRange.new(0, 360)
        e.RotSpeed = NumberRange.new(-59, 59)
        e.Lifetime = NumberRange.new(life * 0.66, life)
        e.Speed = NumberRange.new(radius * 0.42, radius * 1.32)
        e.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.86),
            NumberSequenceKeypoint.new(0.18, 0.72),
            NumberSequenceKeypoint.new(1, 1),
        })
        e.Parent = holder
        e:Emit(math.max(2, math.floor(amount * (mobile and 0.56 or 1))))
        Debris:AddItem(holder, life + 0.25)
    end
    local function domeFlash(pos, color, dia, life)
        -- Centro breve de luz difusa. Se mantiene visible al rival.
        mist(pos, color, math.clamp(dia * 0.41, 3, 13), life * 1.45, 7)
        local source = emitterPart(pos)
        local e = Instance.new("ParticleEmitter")
        e.Rate = 0
        e.Texture = TEX_SPARK
        e.Color = ColorSequence.new(white, color)
        e.Speed = NumberRange.new(0)
        e.LightEmission = 1
        e.LightInfluence = 0
        e.Size = NumberSequence.new(math.min(dia * 0.84, 18), 0)
        e.Transparency = NumberSequence.new(0.07, 1)
        e.Lifetime = NumberRange.new(life * 0.73)
        e.Parent = source
        e:Emit(2)
        Debris:AddItem(source, life + 0.15)
    end
    local stones = 0
    local function debrisBurst(pos, count, power, maxSize)
        if distance(pos) > 144 then
            return
        end
        count = math.min(count, (mobile and 30 or 60) - stones)
        if count < 1 then
            return
        end
        local pieces = {}
        local ground = Workspace:Raycast(pos + up * 5, -up * 22, groundParams)
        local shade = ground and ground.Instance and ground.Instance ~= Terrain and ground.Instance.Color
            or rgb(77, 76, 85)
        local mat = ground and ground.Material or Enum.Material.Slate
        if mat == Enum.Material.Water or mat == Enum.Material.Air then
            mat = Enum.Material.Slate
        end
        local start = ground and ground.Position or pos
        for i = 1, count do
            local size = rnd:NextNumber(0.18, 0.92) * maxSize
            local a = PI2 * i / count + rnd:NextNumber(-0.32, 0.32)
            local d = radial(a)
            local rot = CFrame.Angles(rnd:NextNumber(0, 6), a, 0)
            local shape = i % 3 == 0 and Enum.PartType.Wedge or Enum.PartType.Block
            local piece = newPart(
                v(size, size * rnd:NextNumber(0.32, 0.74), size * 0.69),
                cf(start + d * rnd:NextNumber(1, 3) + up * 0.35) * rot,
                shade:Lerp(rgb(16, 15, 23), rnd:NextNumber(0, 0.28)),
                mat,
                shape,
                0
            )
            piece.CastShadow = true
            pieces[i] = {
                part = piece,
                vel = (d * rnd:NextNumber(0.28, 0.88) + up * rnd:NextNumber(0.39, 1.11)) * power,
                spin = v(rnd:NextNumber(-11, 11), rnd:NextNumber(-5, 5), rnd:NextNumber(-12, 12)),
                bounces = 0,
            }
        end
        stones += count
        spawnEffect({
            duration = 1.64,
            update = function(e, dt)
                dt = math.min(0.075, dt)
                for _, k in ipairs(pieces) do
                    local part = k.part
                    if k.bounces < 2 then
                        local g = Workspace.Gravity or 196.2
                        local step = (k.vel - up * (0.5 * g * dt)) * dt
                        k.vel -= up * (g * dt)
                        local hit = Workspace:Raycast(part.Position, step, groundParams)
                        local pt = part.Position + step
                        if hit and k.vel:Dot(hit.Normal) < 0 then
                            pt = hit.Position + hit.Normal * (part.Size.Y * 0.38)
                            k.vel = (k.vel - hit.Normal * 1.48 * k.vel:Dot(hit.Normal)) * 0.58
                            k.bounces += 1
                            k.spin *= 0.4
                        end
                        part.CFrame = cf(pt)
                            * (part.CFrame - part.Position)
                            * CFrame.Angles(k.spin.X * dt, k.spin.Y * dt, k.spin.Z * dt)
                    end
                    part.Transparency = clamp01((e - 1.05) / 0.59)
                end
            end,
            cleanup = function()
                for _, k in ipairs(pieces) do
                    k.part:Destroy()
                end
                stones -= count
            end,
        })
    end
    -- grietas incandescentes radiales en el suelo
    local function cracks(center, radius, count, life, tint)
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
                        Vector3.new(
                            tint and (0.046 + 0.177 * (steps - s) / steps) or (steps - s + 1) / steps * 0.7 + 0.2,
                            tint and 0.045 or 0.15,
                            d + 0.1
                        ),
                        CFrame.lookAt((p0 + p1) / 2, p1),
                        tint and (s < 3 and ice or tint) or s < 3 and Color3.fromRGB(255, 170, 70) or RED,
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
                        sg.part.Transparency = (tint and 0.25 or 0.09) + math.sin(e * 9 + sg.order * 40) * 0.08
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
        width *= len > 65 and 0.51 or 0.69
        local steps = len > 90 and 6 or len > 18 and 5 or 3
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
                local size = w
                    * rnd:NextNumber(0.76, 1.12)
                    * (branch and 1 - 0.94 * t or 0.95 - 0.39 * t + 0.34 * t ^ 6)
                local col = branch and (tint or arc) or ice
                table.insert(lines, { strand(holder, prev, nextPos, size * 1.2, size, col, 0.025), 0.025 })
                if not branch and lineCount + #lines + 1 < budget then
                    table.insert(
                        lines,
                        { strand(holder, prev, nextPos, size * 5.4, size * 4.3, tint or arc, 0.73), 0.73 }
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
            local path = { head }
            for k = 1, 6 do
                path[k + 1] = head:Lerp(endPt, k / 7) + offset(dist * (0.19 - 0.02 * k))
            end
            path[8] = endPt
            draw(path, width * 0.53, true)
        end
        lineCount += #lines
        spawnEffect({
            duration = life,
            update = function(e)
                local k = clamp01(e / life)
                local alpha = math.clamp(k ^ 1.06 + 0.11 * math.sin(k * 14) ^ 2, 0, 1)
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
    -- La rotación se aplica sobre la unión anatómica en espacio del torso, tanto en R6 como en R15.
    local posing = setmetatable({}, { __mode = "k" })
    local function posed(char, p)
        if not char or not rootOf(char) or distance(p.pos) > 130 then
            return
        end
        if posing[char] then
            posing[char]()
        end
        local joints = {}
        local allowed = {
            RootJoint = true,
            Root = true,
            Waist = true,
            Neck = true,
            RightShoulder = true,
            LeftShoulder = true,
            RightElbow = true,
            LeftElbow = true,
            RightHip = true,
            LeftHip = true,
            RightKnee = true,
            LeftKnee = true,
        }
        for _, j in ipairs(char:GetDescendants()) do
            if j:IsA("Motor6D") then
                local key = j.Name:gsub(" ", "")
                if allowed[key] then
                    joints[key] = { j, j.C0 }
                end
            end
        end
        local function rotate(name, x, y, z, gain)
            local entry = joints[name]
            if not entry or not entry[1].Parent then
                return
            end
            local rest = entry[2]
            entry[1].C0 = cf(rest.Position) * CFrame.Angles(x * gain, y * gain, z * gain) * (rest - rest.Position)
        end
        local retired = false
        local function restore()
            if retired then
                return
            end
            retired = true
            for _, j in pairs(joints) do
                if j[1].Parent then
                    j[1].C0 = j[2]
                end
            end
            posing[char] = nil
        end
        posing[char] = restore
        local slot, dur = p.slot, p.duration
        local lag = math.clamp(Workspace:GetServerTimeNow() - p.stamp, 0, dur * 0.32)
        local function beat(t, center, before, after)
            local k = math.max(0, 1 - math.abs(t - center) / (t < center and before or after))
            return k * k * (3 - 2 * k)
        end
        spawnEffect({
            duration = dur,
            update = function(elapsed)
                local t = elapsed + lag
                if retired or t >= dur or not rootOf(char) or (char:GetAttribute("Held") or 0) > 0 then
                    return true
                end
                local gain = math.min(easeOut(t / 0.09), easeOut((dur - t) / math.min(0.21, dur * 0.32)))
                local r, l, el, er = 0.76, 1.02, 1.04, 1.17
                local rs, ls = 0.35, -0.27
                local pitch, yaw, bank = -0.13, -0.42, 0
                local hr, hl, kr, kl = 0.09, 0.32, -0.19, -0.36
                local spin = 0
                if slot == 1 then
                    local k = beat(t, 0.36, 0.23, 0.25)
                    pitch = -0.5 + 0.64 * k
                    r, l, rs, ls = 0.18, 0.51, 1.04 * k, -1.09 * k
                    er, el = 0.26, 0.24
                    hr, hl, kr, kl = 0.59, 0.79, -0.8, -0.9
                elseif slot == 2 or slot == 3 or slot == 7 then
                    local a, b = 0, 0
                    if slot == 3 then
                        pitch = -0.16 - 0.41 * beat(t, 0.12, 0.12, 0.13)
                        for j = 1, 7 do
                            local k = beat(
                                t,
                                j == 7 and 1.058 or 0.19 + 0.108 * j,
                                j == 7 and 0.135 or 0.082,
                                j == 7 and 0.18 or 0.095
                            )
                            if j % 2 == 1 then
                                a += k
                            else
                                b += k
                            end
                        end
                    else
                        local left = slot == 7 and p.beat == 2
                        local k = beat(t, slot == 2 and 0.19 or p.beat == 3 and 0.17 or 0.116, 0.096, 0.124)
                        if left then
                            b = k
                        else
                            a = k
                        end
                        if slot == 2 then
                            r = 0.1
                        end
                    end
                    yaw = -0.47 + 1.08 * a - 0.4 * b
                    pitch -= 0.23 * (a + b)
                    r = r + (1.7 - r) * a - 0.45 * b
                    l = l + (1.7 - l) * b - 0.4 * a
                    er *= 1 - a
                    el *= 1 - b
                    rs, ls = 0.41 - 0.7 * a, -0.39 + 0.72 * b
                    hr -= 0.4 * a
                    hl -= 0.39 * b
                    bank = 0.09 * (b - a)
                elseif slot == 4 then
                    local k = beat(t, 0.26, 0.18, 0.19)
                    local q = beat(t, 0.65, 0.17, 0.23)
                    spin = PI2 * easeOut((t - 0.13) / 0.62)
                    pitch = 0.21 + 0.21 * q
                    bank = -0.48 * k + 0.46 * q
                    hr, hl = 1.65 * k, 2.14 * q
                    kr, kl = -0.75 * beat(t, 0.14, 0.09, 0.12), -0.9 * beat(t, 0.53, 0.08, 0.12)
                    rs, ls = 1.1, -1.23
                    r, l = 0.24, 0.15
                elseif slot == 5 then
                    local high = beat(t, 0.27, 0.27, 0.34)
                    local land = beat(t, 0.62, 0.19, 0.32)
                    pitch = 0.25 * high - 1.01 * land
                    yaw = -0.52 * high + 0.56 * land
                    hr, hl, kr, kl = 1.27 * high + 0.38 * land, 0.8 * land - 0.44 * high, -1.39 * high, -0.91 * land
                    r, l = 2.84 * high + 0.64 * land, 1.04 - 0.86 * land
                    er, el = 0.45 * high, 0.53
                elseif slot == 6 then
                    local gather = beat(t, 0.7, 0.7, 0.48)
                    local k = beat(t, 2.03, 0.27, 0.45)
                    local hits = 0
                    for i = 0, 2 do
                        hits += beat(t, 1.06 + i * 0.235, 0.093, 0.108)
                    end
                    pitch = -0.28 + 0.48 * gather - 0.44 * k
                    yaw = math.sin(t * 13) * hits * 0.67
                    rs, ls = 0.33 + 1.09 * gather - 0.53 * k, -0.33 - 1.09 * gather + 0.53 * k
                    r, l = 0.43 + 1.39 * hits + 1.12 * k, 0.43 + 1.39 * hits + 1.12 * k
                    el, er = 1.01 * (1 - k - hits), 1.01 * (1 - k - hits)
                    hr, hl, kr, kl = 0.36, 0.62, -0.51, -0.77
                end
                local torso = joints.Waist and "Waist" or "RootJoint"
                rotate(torso, pitch, yaw, bank, gain)
                if slot == 4 then
                    local main = joints.Root and "Root" or "RootJoint"
                    rotate(
                        main,
                        main == torso and pitch * gain or 0,
                        spin + (main == torso and yaw * gain or 0),
                        main == torso and bank * gain or 0,
                        1
                    )
                end
                local base = joints.Root or joints.RootJoint
                if base and base[1].Parent then
                    local drop = slot == 1 and 0.38
                        or slot == 5 and 0.32 * beat(t, 0.62, 0.17, 0.3)
                        or slot == 6 and 0.21
                        or 0.075
                    local current = base == joints.Root and slot ~= 4 and base[2] or base[1].C0
                    base[1].C0 = current - up * (gain * drop)
                end
                rotate("Neck", -pitch * 0.59, -yaw * 0.71, -bank * 0.46, gain)
                rotate("RightShoulder", r, 0, rs, gain)
                rotate("LeftShoulder", l, 0, ls, gain)
                rotate("RightElbow", er, 0, 0, gain)
                rotate("LeftElbow", el, 0, 0, gain)
                rotate("RightHip", hr, 0.12, 0.17, gain)
                rotate("LeftHip", hl, -0.12, -0.19, gain)
                rotate("RightKnee", kr, 0, 0, gain)
                rotate("LeftKnee", kl, 0, 0, gain)
            end,
            cleanup = restore,
        })
    end
    local function streak(char, left, leg, color, life)
        if not char or not rootOf(char) then
            return
        end
        local s = left and "Left" or "Right"
        local limb = findPart(
            char,
            leg and { s .. "Foot", s .. " Leg", s .. "LowerLeg" } or { s .. "Hand", s .. " Arm", s .. "LowerArm" }
        )
        if not limb then
            return
        end
        local a, b = Instance.new("Attachment"), Instance.new("Attachment")
        a.Position = v(-0.28, -limb.Size.Y * 0.4, 0)
        b.Position = v(0.28, -limb.Size.Y * 0.4, 0)
        a.Parent, b.Parent = limb, limb
        local t = Instance.new("Trail")
        t.Attachment0, t.Attachment1 = a, b
        t.Color = ColorSequence.new(white, color)
        t.Transparency = NumberSequence.new(0.09, 1)
        t.WidthScale = NumberSequence.new(1.08, 0)
        t.LightEmission = 1
        t.FaceCamera = true
        t.MinLength = 0.02
        t.Lifetime = 0.14
        t.Parent = limb
        later(life, function()
            if t.Parent then
                t.Enabled = false
            end
        end)
        for _, item in ipairs({ a, b, t }) do
            Debris:AddItem(item, life + 0.2)
        end
    end
    -- Círculo de orientación. El dibujo vive en coordenadas locales para acompañar la pisada.
    local livingSeals = 0
    local function sigilOfWind(origin, character, radius, life, follow)
        if livingSeals >= (mobile and 2 or 4) or distance(origin) > 160 then
            return
        end
        livingSeals += 1
        local plate = emitterPart(origin)
        local beams = {}
        local function link(a, b, w, c, opacity)
            local u = Instance.new("Attachment")
            local j = Instance.new("Attachment")
            u.Position, j.Position = a, b
            u.Parent, j.Parent = plate, plate
            local glow = strand(plate, u, j, w, w, c, opacity)
            table.insert(beams, { glow, opacity, w })
        end
        for k, r in ipairs({ 0.26, 0.77, 1 }) do
            local n = mobile and 20 or 32
            for i = 1, n do
                link(
                    radial(PI2 * (i - 1) / n) * r * radius,
                    radial(PI2 * i / n) * r * radius,
                    k == 2 and 0.053 or 0.088,
                    k == 1 and pink or skyBlue,
                    follow and 0.35 or 0.26
                )
            end
        end
        for i = 0, 7 do
            local a = i * PI2 / 8
            local d, tan = radial(a) * radius, radial(a + math.pi / 2) * radius
            local color = i % 2 == 0 and skyBlue or ice
            for _, sign in ipairs({ -1, 1 }) do
                local corner = d * 0.54 + tan * sign * 0.108
                link(d * 0.29, corner, 0.063, color, 0.35)
                link(corner, d * 0.91, 0.068, color, 0.29)
                link(d * 0.96, d * 0.86 + tan * 0.055 * sign, 0.098, pink, 0.25)
            end
            link(d * 0.39, d * 0.7, 0.047, pink, 0.08)
            link(radial(a + 0.39) * radius * 0.75, radial(a + 0.39) * radius * 0.85, 0.15, white, 0.08)
        end
        local nextTick = 0
        spawnEffect({
            duration = life,
            update = function(e)
                if e < nextTick then
                    return
                end
                nextTick = e + (mobile and 0.032 or 0.016)
                local root = rootOf(character)
                if not root or player.Character ~= character and not character.Parent then
                    return true
                end
                local hum = character:FindFirstChildOfClass("Humanoid")
                if not hum or hum.Health <= 0 then
                    return true
                end
                local p = follow and root.Position or origin
                local base = groundAt(p.X, p.Z, p.Y + 5)
                local delta = 1 - math.min(easeOut(e / 0.28), easeOut((life - e) / 0.46))
                plate.CFrame = cf(base + up * 0.24) * CFrame.Angles(0, e * 0.32 + easeOut(e / 0.54) * 1.18, 0)
                if delta > 0 or e < 0.42 then
                    for _, entry in ipairs(beams) do
                        entry[1].Transparency = NumberSequence.new(lerp(entry[2], 1, delta))
                    end
                end
            end,
            cleanup = function()
                livingSeals -= 1
                plate:Destroy()
            end,
        })
    end
    local function airy(pos, direction, length, r, color, life)
        local x, y = basis(direction)
        local phi = rnd:NextNumber(0, PI2)
        local sweep = rnd:NextNumber(1.55, 3.65)
        ribbon(pos, 13, life, color, 0.14, 0.27 * r ^ 0.4, function(t, k)
            local d = clamp01(t * 0.66 + k * 0.86 - 0.49)
            local a = phi + d * sweep
            local off = (x * math.cos(a) + y * math.sin(a)) * math.sin(math.pi * d) * r
            return pos + direction * d * length + off, math.sin(math.pi * t) ^ 0.58
        end)
    end
    local function flare(pos, normal, gain, c)
        local r, s = basis(normal)
        for i = 1, (mobile and 5 or 10) do
            local a = i * 2.39996
            local d = (normal * rnd:NextNumber(-0.88, 1.04) + r * math.cos(a) + s * math.sin(a)).Unit
            local b = pos + d * gain * rnd:NextNumber(3.1, 8.7)
            local life = rnd:NextNumber(0.12, 0.32)
            ribbon(pos, 3, life, i % 3 == 0 and white or c, 0.08, 0.115 * gain, function(t, u)
                local n = easeOut(clamp01(u * 0.97 + 0.34 * t))
                return pos:Lerp(b, n) - up * (1.5 * n * n * gain), 0.15 + 0.85 * math.sin(math.pi * t)
            end)
        end
    end
    local function footMist(ground, radius, power)
        local total = mobile and 5 or 9
        for i = 1, total do
            local d = radial(i * PI2 / total)
            local q = ground + d * radius * rnd:NextNumber(0.62, 1.07)
            local p = groundAt(q.X, q.Z, q.Y + 34) + up * 0.35
            later(0.05 + i * 0.008, function()
                dustBurst(p, 4, power * 4, 10 * power)
            end)
        end
    end
    local function fan(pos, level)
        local amount = mobile and 6 or 12
        for i = 1, amount do
            local a = PI2 * i / amount + level * 0.47
            local d = radial(a)
            local side = radial(a + math.pi / 2)
            local reach = level == 4 and 36 or 23 + level * 3
            local alt = level == 4 and (i % 3 == 1 and 16 or 5.6) or 2 + 1.69 * level
            local col = (i + level) % 3 == 0 and pink or skyBlue
            ribbon(pos, 17, 0.45 + level * 0.035, col, 0.14, level == 4 and 0.43 or 0.235, function(t, k)
                local f = clamp01(k * 1.52 + t * 0.66 - 0.51)
                local q = pos
                    + d * (2.9 + f * (reach - 2.9))
                    + side * (math.sin(math.pi * f) * (5 + 1.5 * math.sin(f * 5.3)))
                local y = -1.79 + math.sin(math.pi * f) * alt + f * (i % 2 == 0 and -0.43 or 3.3)
                return q + up * y, math.sin(math.pi * t) ^ 0.53 * (1 - f * 0.59) * math.min(1, f * 9, (1 - f) * 7)
            end, true)
        end
    end
    local function slash(at, beat)
        local yaw = beat == 1 and 0.38 or -0.63
        for i = 1, (mobile and 2 or 4) do
            local start = 0.27 * i - 0.55
            local color = i == 1 and white or i == 2 and pink or skyBlue
            local length = beat == 1 and 11 or 14
            ribbon(at, 28, 0.38, color, i == 1 and 0.07 or 0.28, i == 1 and 0.33 or 0.55, function(t, u)
                local a = yaw + (beat == 1 and -1 or 1) * (1.54 * PI2 * easeOut(u) - t * 4.17 + start)
                local r = length * (0.28 + 0.66 * easeOut(u) + 0.053 * i)
                local y = math.sin(a + 0.36) * r * (beat == 1 and 0.13 or -0.39) + i * 0.18 - 0.56
                return at + radial(a) * r + up * y, math.sin(t * math.pi) ^ 0.53
            end, i == 1)
        end
    end
    local function lens(p, fov, hold)
        if p.owner ~= LocalPlayer.UserId or intensity() == 0 then
            return
        end
        fovTo(fov, hold)
        later(hold + 0.025, function()
            fovTo(BASE_FOV, 0.36)
        end)
    end
    -- Polvo ionizado alrededor de las manos. Se desprende del guante al acelerar.
    local function knuckles(character, hold)
        if not rootOf(character) then
            return
        end
        for _, side in ipairs({ "Left", "Right" }) do
            local hand = findPart(character, { side .. "Hand", side .. " Arm", side .. "LowerArm" })
            if hand then
                local pin = Instance.new("Attachment")
                pin.Position = -up * (hand.Size.Y * 0.39)
                pin.Parent = hand
                local c = side == "Right" and skyBlue or pink
                local glint = Instance.new("ParticleEmitter")
                glint.Texture = TEX_SPARK
                glint.Color = ColorSequence.new(white, c)
                glint.Rate = mobile and 12 or 24
                glint.LightEmission = 1
                glint.LightInfluence = 0
                glint.Speed = NumberRange.new(1, 5.5)
                glint.Lifetime = NumberRange.new(0.09, 0.32)
                glint.Size = NumberSequence.new(0.43, 0)
                glint.Drag = 3.5
                glint.SpreadAngle = Vector2.new(165, 165)
                glint.Acceleration = up * 4
                glint.Parent = pin
                local l = Instance.new("PointLight")
                l.Color = c
                l.Range = 4.9
                l.Brightness = 0.94
                l.Parent = pin
                later(hold, function()
                    if not pin.Parent then
                        return
                    end
                    glint.Enabled = false
                    TweenService:Create(l, TweenInfo.new(0.18), { Brightness = 0 }):Play()
                end)
                Debris:AddItem(pin, hold + 0.36)
            end
        end
    end
    function VFX.PulseSeal(p)
        sigilOfWind(p.pos, p.caster, 8.1, p.duration, true)
        local g = groundAt(p.pos.X, p.pos.Z, p.pos.Y + 4)
        ring(g + up * 0.17, pink, 42, 0.61, 0.45)
        footMist(g, 6, 0.55)
        sound(p.pos, "SealSound", "electronicpingshort.wav", 0.44, 0.67, 1.15)
    end
    function VFX.PulseMove(p)
        local s, pos, dir = p.slot, p.pos, p.dir
        local lag = math.clamp(Workspace:GetServerTimeNow() - p.stamp, 0, 0.14)
        local root = rootOf(p.caster)
        local g = groundAt(pos.X, pos.Z, pos.Y + 6)
        local function valid()
            return root and rootOf(p.caster) == root and (p.caster:GetAttribute("Held") or 0) == 0
        end
        posed(p.caster, p)
        if (s == 6 or s == 1 or s == 3) and distance(pos) < 80 then
            knuckles(p.caster, p.duration - 0.08)
        end
        if root then
            streak(p.caster, false, s == 4, skyBlue, p.duration)
            streak(p.caster, true, s == 4, pink, p.duration)
        end
        if s == 1 then
            lens(p, 64, 0.32)
            for i = 1, 5 do
                airy(g + up * 0.3, up, 5, 2.8, i % 2 == 0 and pink or white, 0.52)
            end
        elseif s == 2 then
            lens(p, 65, 0.14)
            later(0.19 - lag, function()
                if not valid() then
                    return
                end
                local a = p.pos + dir * 1.47 + up * 0.59
                local length = (p.to - a).Magnitude
                local axis = length > 0.05 and (p.to - a).Unit or dir
                sound(a, "RushSound", "action_falling.mp3", 0.48, 1.77, 0.36)
                for i = 1, 4 do
                    airy(a, axis, length, 2 + i * 0.34, i == 1 and pink or skyBlue, p.travel + 0.06)
                end
                for i = 1, 3 do
                    wave(
                        a,
                        axis,
                        0.25,
                        2.3 + i * 0.86,
                        p.travel + 0.05,
                        i == 1 and white or skyBlue,
                        0.18,
                        i * 0.34,
                        length * (1 - 0.107 * (i - 1))
                    )
                end
                flash(a, skyBlue, 13, 3, 0.22)
            end)
        elseif s == 3 or s == 5 then
            lens(p, s == 3 and 78 or 81, p.travel * 0.7)
            sound(pos, "RushSound", "action_falling.mp3", 0.56, s == 3 and 1.65 or 0.89, 0.68)
            dustBurst(g, 9, 4, 13)
            for i = 1, (mobile and 3 or 5) do
                local dx = p.to - pos
                local across = dir:Cross(up)
                local offset = radial(PI2 * i / (mobile and 3 or 5))
                ribbon(pos, 15, p.travel + 0.09, i % 2 == 0 and skyBlue or pink, 0.19, 0.22, function(t, k)
                    local f = clamp01(t * 0.58 + 1.35 * k - 0.56)
                    return pos
                        + dx * f
                        + up * (s == 5 and 42.4 * f * (1 - f) or 0)
                        + across * offset.X * 1.7
                        + up * offset.Z * 1.46,
                        math.sin(math.pi * t) ^ 0.5
                end)
            end
            if s == 5 then
                local landing = groundAt(p.to.X, p.to.Z, p.to.Y + 4)
                perimeter(landing, 18, p.travel, skyBlue, 0.23)
                later(0.39 - lag, function()
                    if not valid() then
                        return
                    end
                    for i = 1, 4 do
                        airy(root.Position, -up, 10, 2.2, i == 2 and pink or skyBlue, 0.27)
                    end
                end)
            end
        elseif s == 4 then
            for i = 1, 2 do
                later(math.max(0, (i == 1 and 0.12 or 0.51) - lag), function()
                    if not valid() then
                        return
                    end
                    slash(root.Position, i)
                    sound(root.Position, "RushSound", "action_falling.mp3", 0.39, 1.7 - i * 0.24, 0.39)
                end)
            end
        elseif s == 6 then
            sigilOfWind(pos, p.caster, 15, 2.59, false)
            perimeter(g, 36, 2.16, skyBlue, 0.32)
            lens(p, 57, 1.01)
            sound(pos, "RisingSound", "electronicpingshort.wav", 0.55, 0.53, 1.84)
            local count = mobile and 8 or 15
            for i = 1, count do
                local a = PI2 * i / count
                local r = 13 + i * 0.59
                local h = i % 4 * 1.5
                ribbon(pos, 17, 1.13, i % 3 == 0 and pink or skyBlue, 0.18, 0.38, function(t, k)
                    local u = clamp01(t * 0.41 + k * 1.29 - 0.38)
                    return pos
                        + radial(a + u * 1.96) * (r * (1 - u))
                        + up * ((1 - u) * (h + math.sin(math.pi * u) * 8.5) - 1),
                        math.sin(t * math.pi) ^ 0.5
                end)
            end
            flash(pos + up, skyBlue, 21, 3.1, 1.4)
            for j = 1, (mobile and 4 or 8) do
                local n = mobile and 4 or 8
                local q = pos + radial(PI2 * j / n) * 8.8
                local base = groundAt(q.X, q.Z, q.Y + 5)
                later(j * 0.055, function()
                    if valid() and distance(base) < 102 then
                        fragments(base + up * 0.39, 0.39)
                    end
                end)
            end
            later(1.71 - lag, function()
                if not valid() then
                    return
                end
                wave(pos, up, 29, 0.1, 0.33, white, 0.15)
                for i = 1, 7 do
                    local a = radial(i * PI2 / 7) * 12
                    local from = pos + a + up * 14
                    airy(from, (pos - from).Unit, 18.4, 2, i % 2 == 0 and pink or skyBlue, 0.31)
                end
            end)
        end
    end
    function VFX.PulseHit(p)
        local s, b, pos, dir = p.slot, p.beat, p.pos, p.dir
        local heavy = p.heavy
        local g = groundAt(pos.X, pos.Z, pos.Y + 6)
        local color = b % 2 == 0 and pink or skyBlue
        local main = p.contacts[1]
        if s == 3 or s == 7 then
            local root = rootOf(p.caster)
            local origin = root and srcFn(
                p.caster,
                b % 2 == 0 and { "LeftHand", "Left Arm" } or { "RightHand", "Right Arm" }
            )() or pos
            local dest = main or pos + dir * (s == 7 and 4 or 8)
            local dx = dest - origin
            local axis = dx.Magnitude > 0.04 and dx.Unit or dir
            airy(origin, axis, dx.Magnitude, heavy and 2.7 or 0.76, color, 0.195)
            wave(origin, axis, 0.29, heavy and 4.7 or 1.69, 0.225, color, 0.16, 0.68, math.max(1, dx.Magnitude))
            if not main and not heavy then
                return
            end
        elseif s == 2 then
            wave(pos, dir, 0.34, 7, 0.32, white, 0.23, 0.34, 3)
            ring(g + up * 0.25, skyBlue, 17, 0.42, 0.38)
            flare(pos, dir, 1.1, skyBlue)
            mist(pos, skyBlue, 7, 0.48, 7)
        elseif s == 4 then
            ring(g + up * 0.22, color, b == 2 and 30 or 25, 0.29, 0.36)
        elseif s == 5 then
            ring(g + up * 0.2, skyBlue, 36, 0.47, 0.68)
            wave(pos, up, 1, 14, 0.55, pink, 0.28, 0.65, 6)
            footMist(g, 13, 1.34)
            debrisBurst(g, 16, 53, 1.23)
            if distance(g) < 95 then
                cracks(g, 13, mobile and 4 or 7, 0.83, skyBlue)
            end
            flare(g + up * 0.5, up, 2.1, white)
        elseif s == 6 then
            fan(pos, b)
            ring(g + up * 0.21, color, 72, 0.59, heavy and 0.44 or 0.26)
            if heavy then
                footMist(g, 26, 1.85)
                wave(pos, up, 2, 33, 0.53, ice, 0.25, 0.8, 9)
                debrisBurst(g, 24, 69, 1.58)
                if distance(g) < 104 then
                    cracks(g, 24, mobile and 6 or 10, 1.15, skyBlue)
                end
                mist(pos, skyBlue, 14, 0.88, 11)
                flare(pos, up, 2.6, pink)
                lens(p, 81, 0.11)
            end
        end
        if s == 1 then
            return
        end
        for i, pt in ipairs(p.contacts) do
            if i > (mobile and 4 or 7) then
                break
            end
            fragments(pt, heavy and 1.03 or 0.48)
            if i <= 2 then
                if heavy or s == 7 then
                    flare(pt, dir, heavy and 1.08 or 0.53, color)
                end
                if s ~= 6 or heavy then
                    domeFlash(pt, color, heavy and 4.6 or 2.5, 0.2)
                end
            end
        end
        local center = (s == 6 or s == 5) and g + up * 2 or main or pos
        local big = s == 5 or s == 6 and heavy
        local scale = big and 2 or heavy and 1 or 0.5
        flash(center, p.boost and pink or color, math.min(46, 22 * scale), scale * 3.7, big and 0.53 or 0.21)
        if p.boost and main then
            wave(main, dir, 0.32, 3.1, 0.25, pink, 0.14, 0.44, 1.4)
        end
        if big then
            sound(center, "BreakSound", "impact_land.mp3", 1.14, 0.48, 2.21)
            sound(center, "LowSound", "bass.wav", 0.69, 0.65, 1.4)
        else
            sound(
                center,
                "FistSound",
                "impact_land.mp3",
                heavy and 0.76 or 0.42,
                rnd:NextNumber(0.88, 1.33),
                heavy and 0.54 or nil
            )
        end
        if intensity() > 0 then
            shakeAt(center, scale * 1.34, big and 0.46 or 0.165)
            if heavy then
                pulseAt(center, big and 0.075 or 0.036, rgb(201, 232, 252), 0.28)
            end
        end
    end
    function VFX.Strike(p)
        local pos, big = p.pos, p.ultimate
        local top = big and strikePoint(pos) or pos + up * 6
        local size = big and 2 or 1
        if big then
            -- Líder, retorno de gran intensidad y filamentos residuales.
            bolt(top, pos, 1.28, 0.25, 9)
            later(0.075, function()
                bolt(top, pos, 0.86, 0.31, 6, violet)
            end)
            later(0.19, function()
                bolt(top + v(7, 0, 4), pos, 0.54, 0.42, 4)
            end)
        end
        flash(pos + up * 5, arc, 29 * size, big and 10 or 6, 0.54)
        thunder(pos, big)
        flare(pos + up * 0.42, up, big and 2.4 or 1.2, ice)
        if big then
            wave(pos + up * 0.2, up, 1, p.radius * 0.71, 0.44, arc, 0.41, 0.5, 7)
            footMist(pos, p.radius * 0.72, 1.36)
        end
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
            {
                name = "Prisión del abismo",
                short = "Prisión",
                cd = 30,
                desc = "Encierra y aplasta hasta cuatro enemigos.",
            },
        },
    },
    {
        id = "Lightning",
        name = "TORMENTA DE RAYOS",
        color = Color3.fromRGB(97, 212, 255),
        abilities = {
            {
                name = "Arco voltaico",
                short = "Arco",
                cd = 4,
                desc = "Salta entre tres rivales. Cada salto pierde fuerza.",
            },
            {
                name = "Paso de luz",
                short = "Paso",
                cd = 6,
                desc = "Avanza hasta 42 studs y golpea a quienes atraviesas.",
            },
            {
                name = "Pulso iónico",
                short = "Pulso",
                cd = 10,
                desc = "Carga el suelo y repele a los enemigos cercanos.",
            },
            {
                name = "Juicio del cielo",
                short = "Juicio",
                cd = 28,
                desc = "Marca un círculo y fulmina su centro tras 1,85 s.",
            },
        },
    },
    {
        id = "Astral",
        name = "PUÑO ASTRAL",
        color = Color3.fromRGB(117, 218, 255),
        abilities = {
            {
                name = "Brújula del pulso",
                short = "Brújula",
                cd = 18,
                desc = "Abre el sello y gana un 20 % de daño durante 10 s.",
            },
            { name = "Puño de vacío", short = "Vacío", cd = 3, desc = "Proyecta un golpe de aire hasta 95 studs." },
            {
                name = "Ráfaga de siete",
                short = "Ráfaga",
                cd = 7,
                desc = "Entra en guardia, avanza y encadena siete golpes.",
            },
            {
                name = "Doble creciente",
                short = "Giro",
                cd = 8,
                desc = "Barre el suelo y eleva al rival con la segunda patada.",
            },
            {
                name = "Caída meteórica",
                short = "Caída",
                cd = 11,
                desc = "Salta hacia delante y fractura el suelo al caer.",
            },
            {
                name = "Cielo de mil ecos",
                short = "Ecos",
                cd = 32,
                desc = "Tres ondas de presión y un estallido en 36 studs.",
            },
            { name = "Golpe", short = "Golpe", cd = 0.3 },
        },
    },
}

local KEYS = {
    { Enum.KeyCode.One, Enum.KeyCode.Z },
    { Enum.KeyCode.Two, Enum.KeyCode.X },
    { Enum.KeyCode.Three, Enum.KeyCode.C },
    { Enum.KeyCode.Four, Enum.KeyCode.V },
    { Enum.KeyCode.Five, Enum.KeyCode.B },
    { Enum.KeyCode.Six, Enum.KeyCode.N },
    { Enum.KeyCode.Seven, Enum.KeyCode.F },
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
    return new("UIStroke", {
        Color = color,
        Thickness = th,
        Transparency = tr or 0,
        ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border,
    }, o)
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
    local box = new("Frame", {
        Size = UDim2.fromOffset(44, 44),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
    }, parent)
    new("UIScale", { Scale = pixels / 44 }, box)
    local function line(a, b, c, d, w)
        new("Frame", {
            Position = UDim2.fromOffset((a + c) / 2, (b + d) / 2),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(math.sqrt((c - a) ^ 2 + (d - b) ^ 2) + 1, w or 2.7),
            Rotation = math.deg(math.atan2(d - b, c - a)),
            BackgroundColor3 = color,
            BorderSizePixel = 0,
        }, box)
    end
    local function oval(x, y, w, h, a)
        local t = new("Frame", {
            Position = UDim2.fromOffset(x, y),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(w, h),
            Rotation = a or 0,
            BackgroundTransparency = 1,
        }, box)
        corner(t, UDim.new(1, 0))
        stroke(t, color, 2.3)
    end
    if which == 5 then
        for i = 0, 7 do
            local a = i * math.pi / 4
            line(22 + math.cos(a) * 7, 22 + math.sin(a) * 7, 22 + math.cos(a) * 19, 22 + math.sin(a) * 19, 2)
        end
        oval(22, 22, 25, 25)
        oval(22, 22, 9, 9)
    elseif which == 6 then
        oval(28, 22, 20, 20)
        line(4, 17, 21, 17, 2)
        line(8, 22, 30, 22, 3)
        line(4, 27, 21, 27, 2)
    elseif which == 7 then
        for i = 1, 3 do
            line(i * 10 - 6, 35, i * 10 + 9, 8, 4)
        end
    elseif which == 8 then
        line(7, 9, 10, 27)
        line(10, 27, 19, 36)
        line(19, 36, 34, 36)
        line(34, 36, 40, 24)
        line(40, 24, 29, 30)
        line(29, 30, 17, 26)
        line(17, 26, 7, 9)
    elseif which == 9 then
        line(22, 5, 22, 34)
        line(13, 24, 22, 34)
        line(22, 34, 31, 24)
        line(4, 38, 40, 38)
        line(6, 15, 13, 21)
        line(37, 15, 31, 21)
    elseif which == 10 then
        line(8, 24, 8, 14)
        line(8, 14, 31, 10)
        line(31, 10, 34, 22)
        line(34, 22, 27, 35)
        line(27, 35, 16, 36)
        line(16, 36, 8, 24)
        for k = 1, 3 do
            line(9 + k * 6, 14, 10 + k * 6, 23, 2)
        end
        line(34, 21, 22, 25)
    elseif which == 1 then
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
    new("UIGradient", { Transparency = NumberSequence.new(0.08, 0.8), Rotation = -16 }, shadow)
    local panel = new(
        "Frame",
        {
            Size = UDim2.fromOffset(514, 526),
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundTransparency = 0.06,
            BorderSizePixel = 0,
            BackgroundColor3 = Color3.fromRGB(10, 16, 29),
        },
        root
    )
    corner(panel, UDim.new(0, 16))
    local edge = stroke(panel, GOLD, 1.4, 0.44)
    local scale = new("UIScale", {}, panel)
    local function fit()
        local vp = root.AbsoluteSize
        if vp.X < 10 or vp.Y < 10 then
            vp = Workspace.CurrentCamera.ViewportSize
        end
        scale.Scale = math.min((vp.X - 24) / 514, (vp.Y - 24) / 526, 1.32)
        local cx = vp.X > vp.Y * 1.27 and math.max(vp.X * 0.28, 514 * scale.Scale / 2 + 43) or vp.X * 0.5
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
    local selected = POWERS[3]
    local gold = txt(24, 14, 382, 18, "C I U D A D E L A    /    E C L I P S E", 12, Enum.Font.GothamBold)
    gold.TextColor3 = GOLD
    txt(22, 31, 468, 42, "Elige tu estilo de combate", 34, Enum.Font.Antique)
    local tabs, rows = {}, {}
    for i, pw in ipairs(POWERS) do
        local button = new(
            "TextButton",
            {
                Size = UDim2.fromOffset(150, 64),
                Position = UDim2.fromOffset(22 + (i - 1) * 160, 82),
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
            { Position = UDim2.fromOffset(3, 11), Size = UDim2.fromOffset(38, 42), BackgroundTransparency = 1 },
            button
        )
        glyph(icon, i == 3 and 5 or i == 2 and 1 or 0, pw.color, 31)
        local desc = label(
            button,
            {
                Position = UDim2.fromOffset(44, 4),
                Size = UDim2.fromOffset(100, 56),
                Text = ({ "Cadenas del abismo", "Tormenta de rayos", "Puño astral" })[i],
                TextXAlignment = Enum.TextXAlignment.Left,
                TextSize = 16,
            }
        )
        tabs[i] = { btn = button, desc = desc, edge = stroke(button, pw.color, 1.6) }
    end
    for i = 1, 6 do
        local y = 156 + (i - 1) * 46
        local numeral = txt(22, y, 39, 40, tostring(i), 24, Enum.Font.Antique)
        local title = txt(61, y, 330, 20, "", 17, Enum.Font.GothamBold)
        local detail = txt(61, y + 19, 432, 21, "", 14)
        detail.TextColor3 = Color3.fromRGB(182, 196, 220)
        local timer = txt(403, y, 87, 21, "", 14)
        timer.TextXAlignment = Enum.TextXAlignment.Right
        rows[i] = { numeral, title, detail, timer }
    end
    local confirm = new(
        "TextButton",
        {
            Position = UDim2.fromOffset(22, 437),
            Size = UDim2.fromOffset(470, 51),
            Text = "ELEGIR PODER",
            TextSize = 17,
            Font = Enum.Font.GothamBold,
            TextColor3 = Color3.fromRGB(7, 16, 27),
            BorderSizePixel = 0,
        },
        panel
    )
    corner(confirm, UDim.new(0, 9))
    local foot = txt(21, 494, 472, 24, "", 13)
    foot.TextColor3 = Color3.fromRGB(190, 200, 218)
    foot.TextXAlignment = Enum.TextXAlignment.Center
    local function selectPower(pw)
        selected = pw
        local astral = pw.id == "Astral"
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
            local y = 156 + (i - 1) * (astral and 46 or 65) + (astral and 0 or 11)
            for j, el in ipairs(row) do
                el.Visible = ab ~= nil
                el.Position = UDim2.fromOffset(({ 22, 61, 61, 403 })[j], y + (j == 3 and 19 or 0))
            end
            if ab then
                row[1].TextColor3 = i == (astral and 6 or 4) and GOLD or pw.color
                row[2].Text = ab.name
                row[3].Text = ab.desc
                row[4].TextColor3 = pw.color
                row[4].Text = ab.cd .. " s"
            end
        end
        foot.Text = astral and "Combo de tres golpes   /   F, clic o botón Golpe"
            or "Usa los botones, los números o las teclas Z, X, C, V"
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
    local bar = new("Frame", {
        Name = "Hotbar",
        AnchorPoint = Vector2.new(0.5, 1),
        Position = UDim2.new(0.5, 0, 1, -20),
        Size = UDim2.fromOffset(380, 102),
        BackgroundTransparency = 1,
        ZIndex = 20,
    }, gui)
    local scale = new("UIScale", {}, bar)
    local astral = power.id == "Astral"
    local holders = {}
    local function fit()
        local vp = gui.AbsoluteSize
        if vp.X < 1 or vp.Y < 1 then
            vp = Workspace.CurrentCamera.ViewportSize
        end
        local portrait = vp.Y > vp.X
        local touch = UIS.TouchEnabled
        local available = touch and not portrait and vp.X - 272 or vp.X - 32
        local double = astral and (available < 470 or portrait)
        local width = double and 380 or #power.abilities * 95
        local height = double and 204 or 102
        bar.Size = UDim2.fromOffset(width, height)
        scale.Scale =
            math.clamp(math.min(available / width, vp.Y / (touch and (double and 549 or 457) or 640)), 0.54, 1.09)
        bar.Position = UDim2.new(0.5, 0, 1, touch and (portrait and -169 or -15) or -23)
        for i, h in ipairs(holders) do
            local x = (i - 1) * 95
            local y = 0
            if double then
                x = i <= 3 and x + 47 or (i - 4) * 95
                y = i > 3 and 102 or 0
            end
            h.Position = UDim2.fromOffset(x, y)
        end
    end
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    local motion = new("TextButton", {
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
    }, gui)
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
        local ult = i == (astral and 6 or 4)
        local color = ult and GOLD or astral and (i == 4 or i == 7) and Color3.fromRGB(255, 133, 166) or accent
        local holder = new(
            "Frame",
            {
                Size = UDim2.fromOffset(95, 102),
                Position = UDim2.fromOffset((i - 1) * 95, 0),
                BackgroundTransparency = 1,
            },
            bar
        )
        holders[i] = holder
        local btn = new("TextButton", {
            Size = UDim2.fromOffset(71, 71),
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, 4),
            BackgroundColor3 = dark,
            Text = "",
            AutoButtonColor = false,
            BorderSizePixel = 0,
        }, holder)
        corner(btn, UDim.new(1, 0))
        local st = stroke(btn, color, 2.5)
        local shrink = new("UIScale", {}, btn)
        local inner = new("Frame", {
            Size = UDim2.fromScale(0.86, 0.86),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            BackgroundColor3 = color,
            BackgroundTransparency = 0.87,
            BorderSizePixel = 0,
        }, btn)
        corner(inner, UDim.new(1, 0))
        stroke(inner, color, 1, 0.6)
        glyph(
            inner,
            astral and ({ 5, 6, 7, 8, 9, 4, 10 })[i] or (i == 1 and power.id == "Chains") and 0 or i,
            color,
            39
        )
        local overlay = new(
            "Frame",
            {
                Size = UDim2.fromScale(1, 1),
                BackgroundColor3 = dark,
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ZIndex = 5,
            },
            btn
        )
        corner(overlay, UDim.new(1, 0))
        local cdText = label(overlay, { Size = UDim2.fromScale(1, 1), Text = "", TextSize = 25, ZIndex = 6 })
        local badge = label(btn, {
            Size = UDim2.fromOffset(24, 24),
            Position = UDim2.new(1, -18, 0, -3),
            Text = i == 7 and "F" or tostring(i),
            TextSize = 13,
            TextColor3 = dark,
            BackgroundColor3 = color,
            BackgroundTransparency = 0,
            ZIndex = 9,
        })
        corner(badge, UDim.new(1, 0))
        local name = label(holder, {
            Position = UDim2.fromOffset(0, 79),
            Size = UDim2.fromOffset(95, 23),
            TextSize = 12,
            Text = ab.short or ab.name,
            TextColor3 = Color3.fromRGB(244, 244, 255),
            TextStrokeTransparency = 0.3,
        })
        btn.Activated:Connect(function()
            press(i)
        end)
        slots[i] = { btn = btn, stroke = st, overlay = overlay, text = cdText, scale = shrink, color = color }
    end
    fit()
    if astral then
        local info = label(
            gui,
            {
                TextColor3 = accent,
                Position = UDim2.new(0.5, 0, 0, 16),
                Size = UDim2.fromOffset(181, 27),
                AnchorPoint = Vector2.new(0.5, 0),
                BackgroundColor3 = dark,
                BackgroundTransparency = 0.18,
                TextSize = 13,
                ZIndex = 32,
                Visible = false,
            }
        )
        corner(info, UDim.new(0, 8))
        local untilTick = 0
        RunService.RenderStepped:Connect(function()
            if os.clock() < untilTick then
                return
            end
            untilTick = os.clock() + 0.091
            local remaining = (player.Character and player.Character:GetAttribute("PulseUntil") or 0)
                - Workspace:GetServerTimeNow()
            info.Visible = playing and remaining > 0
            if info.Visible then
                info.Text = string.format("Brújula  +20 %%   ·   %.1f s", remaining)
            end
        end)
    end
    banner = label(gui, {
        Size = UDim2.new(0.85, 0, 0, 50),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.21),
        Text = "",
        Font = Enum.Font.Antique,
        TextTransparency = 1,
        ZIndex = 30,
        TextColor3 = Color3.fromRGB(242, 246, 255),
    })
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
        if ab and idx ~= 7 then
            showBanner(string.upper(ab.name), idx == (currentPower.id == "Astral" and 6 or 4))
        end
    end
end)

-- teclado
UIS.InputBegan:Connect(function(input, processed)
    if processed or not currentPower then
        return
    end
    if input.UserInputType == Enum.UserInputType.MouseButton1 and currentPower.id == "Astral" then
        press(7)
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
    local title = label(gui, {
        Size = UDim2.fromScale(0.9, 0.135),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Text = power.name,
        Font = Enum.Font.Antique,
        TextScaled = true,
        TextColor3 = power.color,
        TextTransparency = 1,
        ZIndex = 210,
    })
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
