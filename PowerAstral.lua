-- PowerAstral | LocalScript junto a PowerClient en StarterPlayerScripts.
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local UIS = game:GetService("UserInputService")
local client = script.Parent:WaitForChild("PowerClient", 15)
assert(client and client:IsA("LocalScript"), "Falta el LocalScript PowerClient en StarterPlayerScripts")
local function isPlaying()
	return client:GetAttribute("ImpactoPlaying") == true
end
while not workspace.CurrentCamera do
	task.wait()
end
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

RunService:BindToRenderStep("AstralShake", Enum.RenderPriority.Camera.Value + 3, function(dt)
	if shakeAmp > 0.01 and isPlaying() and not player:GetAttribute("ReducedCamera") then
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
	if not isPlaying() or player:GetAttribute("ReducedCamera") then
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
	if not isPlaying() or player:GetAttribute("ReducedCamera") then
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
			warn("[PowerAstral] " .. tostring(done))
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
	local id = client:GetAttribute(attr)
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
				local wind = beat(t, 0.23, 0.23, 0.18)
				local stomp = beat(t, 0.37, 0.11, 0.27)
				local guard = easeOut((t - 0.38) / 0.28)
				pitch = -0.17 - 0.38 * stomp + 0.16 * guard
				yaw = -0.48 + 0.67 * guard
				r, l = 1.1 + 0.69 * wind - 0.55 * stomp + 0.57 * guard, 0.55 + 0.54 * wind
				rs, ls = 0.17 - 0.21 * guard, -0.27 - 0.45 * stomp
				er, el = 1.23 * (1 - guard), 1.02 + 0.38 * wind
				hr, hl, kr, kl = 0.24 + 0.99 * wind, 0.49, -0.47 - 0.91 * wind, -0.61
				bank = 0.10 * wind - 0.075 * stomp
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
				local gather = beat(t, 0.43, 0.39, 0.57)
				local k = beat(t, 2.03, 0.27, 0.45)
				local hits = 0
				for i = 0, 2 do
					hits += beat(t, 1.06 + i * 0.235, 0.093, 0.108)
				end
				pitch = -0.28 + 0.48 * gather - 0.44 * k
				yaw = math.sin(t * 13) * hits * 0.67 + 0.36 * gather
				rs, ls = 0.33 - 0.43 * gather - 0.53 * k, -0.33 - 0.34 * gather + 0.53 * k
				r, l = 0.43 + 1.39 * hits + 1.12 * k, 0.43 + 1.39 * hits + 1.12 * k
				r += 1.18 * gather
				el, er = 1.01 * (1 - k - hits), 1.01 * (1 - k - hits - gather)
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
				local drop = slot == 1 and (0.16 + 0.48 * beat(t, 0.375, 0.13, 0.3))
					or slot == 5 and 0.32 * beat(t, 0.62, 0.17, 0.3)
					or slot == 6 and 0.21
					or 0.075
				local current = base == joints.Root and slot ~= 4 and base[2] or base[1].C0
				base[1].C0 = current - up * (gain * drop)
			end
			rotate("Neck", -pitch * 0.59, -yaw * 0.71, -bank * 0.46, gain)
			rotate("RightShoulder", r, -yaw * 0.41, rs, gain)
			rotate("LeftShoulder", l, -yaw * 0.41, ls, gain)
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
-- Cinemática local. Devuelve la vista original antes del cálculo de cámara
-- de Roblox cada fotograma para que el giro nunca se acumule.
local bloodRed, scarlet, gold = rgb(183, 9, 24), rgb(240, 43, 25), rgb(255, 173, 79)
local scene, previous
local function shoot(p)
	if p.owner ~= LocalPlayer.UserId then
		return
	end
	scene = nil
	if not isPlaying() or intensity() == 0 or p.slot == 7 and p.beat ~= 3 then
		return
	end
	local cam = Workspace.CurrentCamera
	local root = rootOf(p.caster)
	if
		not cam
		or not root
		or cam.CameraType ~= Enum.CameraType.Custom
		or (cam.CFrame.Position - root.Position).Magnitude < 2.5
	then
		return
	end
	local dir = p.dir * v(1, 0, 1)
	if dir.Magnitude < 0.02 then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { p.caster, fxFolder }
	params.RespectCanCollide = true
	scene = { p = p, dir = dir.Unit, params = params, t = os.clock()
		- math.clamp(Workspace:GetServerTimeNow() - p.stamp, 0, 0.12) }
end
RunService:BindToRenderStep("AstralRestore", Enum.RenderPriority.Camera.Value - 1, function()
	if previous then
		local cam = Workspace.CurrentCamera
		if cam == previous.camera and cam.CameraType == Enum.CameraType.Custom then
			cam.CFrame = previous.cf
		end
		previous = nil
	end
end)
RunService:BindToRenderStep("AstralDirector", Enum.RenderPriority.Camera.Value + 1, function()
	if not scene then
		return
	end
	local p, dir = scene.p, scene.dir
	local t = os.clock() - scene.t
	local root = rootOf(p.caster)
	local cam = Workspace.CurrentCamera
	local hum = p.caster and p.caster:FindFirstChildOfClass("Humanoid")
	if
		not isPlaying()
		or intensity() == 0
		or not cam
		or cam.CameraType ~= Enum.CameraType.Custom
		or not root
		or not hum
		or hum.Health <= 0
		or p.caster ~= player.Character
		or (p.caster:GetAttribute("Held") or 0) > 0
		or t >= p.duration
		or (cam.CFrame.Position - root.Position).Magnitude < 2.15
	then
		scene = nil
		return
	end
	local side = dir:Cross(up)
	local s = p.slot
	local focus = root.Position + up * 0.54
	local x, y, z, lead, roll, mix = 3, 2.25, -8, 1.8, 0, 0.42
	local fade = 0.21
	if s == 1 then
		if t < 0.66 then
			x, y, z, lead = 1.3, 10 + easeOut(t / 0.58) * 11, -3.7, 0
		else
			x, y, z, lead = 1.95 - (t - 0.66) * 2, -0.34, 7.3 + 5 * (t - 0.66), 0
		end
		mix = 1
		fade = 0.29
	elseif s == 2 then
		x, y, z, lead = 5.1, 0.91, -5.2, 3.2
		mix = 0.63
		roll = -0.045
	elseif s == 3 then
		local dash = easeOut(t / 0.25)
		x, y, z, lead = 3.4 + 4 * dash, 0.6 + 1.5 * (1 - dash), -5, 2.2
		mix = 0.68
		roll = 0.04 * math.cos(t * 28)
	elseif s == 4 then
		x, y, z, lead = -4 + 7 * easeOut(t / 0.81), 1, -10, 1.1
		roll = 0.065 * math.sin(t * 8)
		mix = 0.63
	elseif s == 5 then
		x, y, z, lead = 6, 1.8 + 6 * easeOut(t / 0.62), -11, 1.2
		mix = 0.62
	elseif s == 6 then
		if t < 0.92 then
			x, y, z, lead = 7.2 - 2.42 * t, 1.54 - 1.21 * t, 0.88 + 1.28 * easeOut(t / 0.92), 0
			roll = -0.035 * (1 - t)
		elseif t < 2.03 then
			x, y, z, lead = -9 + 5.1 * (t - 0.92), 2.7 + 2 * math.sin(4 * t), -13 + 4 * (t - 0.92), 1.4
		else
			local k = easeOut((t - 2.03) / 0.32)
			x, y, z, lead = -3.5, 2.9 + 6 * k, -10 - 16 * k, 1.4
			roll = 0.044 * (1 - k)
		end
		mix = 1
		fade = 0.29
	else
		x, y, z, lead = 3.4, 0.3, -7.8, 2
		roll = -0.028
		mix = 0.27
		fade = 0.15
	end
	local alpha = mix * math.min(easeOut(t / 0.135), easeOut((p.duration - t) / fade))
	local eye = focus + side * x + up * y + dir * z
	local look = focus + dir * lead
	if s == 1 and t >= 0.66 or s == 6 and t < 0.92 then
		alpha = 1
	end
	local frame = cam.CFrame:Lerp(CFrame.lookAt(eye, look) * CFrame.Angles(0, 0, roll * intensity()), alpha)
	local delta = frame.Position - focus
	if delta.Magnitude < 1.8 then
		return
	end
	local wall = Workspace:Raycast(focus, delta, scene.params)
	if wall then
		local reach = (wall.Position - focus).Magnitude - 0.56
		if reach < 2.3 then
			return
		end
		frame = frame - frame.Position + focus + delta.Unit * reach
	end
	previous = { camera = cam, cf = cam.CFrame }
	cam.CFrame = frame
end)
local function accent(pos, warm, power, life)
	if intensity() == 0 or distance(pos) > 57 then
		return
	end
	local cc2 = Instance.new("ColorCorrectionEffect")
	cc2.Name = "ImpactoLocal"
	cc2.TintColor = warm and rgb(255, 211, 161) or rgb(187, 229, 255)
	cc2.Brightness = -0.065 * power
	cc2.Contrast = 0.24 * power
	cc2.Saturation = warm and 0.24 or -0.26
	cc2.Parent = Lighting
	TweenService:Create(cc2, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Contrast = 0,
		Brightness = 0,
		Saturation = 0,
		TintColor = Color3.new(1, 1, 1),
	}):Play()
	Debris:AddItem(cc2, life + 0.04)
end
-- Una capa oscura y otra iluminada. Las ráfagas nacen fuera del centro
-- para mantener libres la cara y el espacio entre los luchadores.
local fumes = 0
local function plume(pos, vel, size, life, red)
	if distance(pos) > 138 or fumes >= (mobile and 24 or 54) then
		return
	end
	fumes += 1
	local part = emitterPart(pos)
	local att = Instance.new("Attachment")
	att.Parent = part
	att.Axis = vel.Unit
	for layer = 1, 2 do
		local light = layer == 2
		local e = Instance.new("ParticleEmitter")
		e.Name = red and "Carmesi" or "Ocre"
		e.Texture = TEX_SMOKE
		e.Color = red
				and (light and ColorSequence.new(scarlet, bloodRed) or ColorSequence.new(
					rgb(129, 3, 17),
					rgb(43, 7, 21)
				))
			or (
				light and ColorSequence.new(rgb(255, 204, 127), rgb(188, 107, 58))
				or ColorSequence.new(rgb(121, 75, 54), rgb(45, 34, 44))
			)
		e.LightEmission = light and 0.54 or 0.026
		e.LightInfluence = light and 0 or 0.21
		e.EmissionDirection = Enum.NormalId.Right
		e.Rate = 0
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22 * size),
			NumberSequenceKeypoint.new(0.31, 0.78 * size),
			NumberSequenceKeypoint.new(1, size * 1.48),
		})
		e.RotSpeed = NumberRange.new(-85, 85)
		e.Rotation = NumberRange.new(-180, 180)
		e.Speed = NumberRange.new(vel.Magnitude * 0.44, vel.Magnitude * 1.14)
		e.Drag = 2.9
		e.SpreadAngle = Vector2.new(19, 19)
		e.Acceleration = up * (red and 13 or 5)
		e.Lifetime = NumberRange.new(life * 0.68, life)
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.61),
			NumberSequenceKeypoint.new(0.13, light and 0.34 or 0.16),
			NumberSequenceKeypoint.new(0.48, light and 0.58 or 0.38),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Parent = att
		e:Emit(red and (mobile and 4 or 6) or (mobile and 3 or 5))
	end
	Debris:AddItem(part, life + 0.05)
	later(life + 0.05, function()
		fumes -= 1
	end)
end
local function dustFront(g, r, life)
	local n = mobile and 8 or 15
	for i = 1, n do
		local d = radial(PI2 * i / n + 0.12)
		local base = g + d * r * 0.36 + up * 0.6
		local size = r * rnd:NextNumber(0.29, 0.51)
		if math.abs(d.Z) > 0.91 then
			size *= 0.34
		end
		plume(base, (d * 0.91 + up * rnd:NextNumber(0.34, 1.08)) * r * 1.57, size, life, false)
		if i % 4 == 0 then
			flash(base + up * 2, gold, r, 3.2, life * 0.7)
		end
	end
	flash(g + up * 3, gold, 1.8 * r, 5, life * 0.75)
end
-- Instantánea del esqueleto visible, sin nombres, scripts, sonidos ni colisión.
local ghosts = 0
local function afterimage(char, offset, drift, life, solid)
	local root = rootOf(char)
	if not root or distance(root.Position) > 100 or ghosts >= (mobile and 5 or 10) then
		return
	end
	local copies = {}
	local model = Instance.new("Model")
	model.Name = "EcoCarmesi"
	for _, limb in ipairs(char:GetChildren()) do
		if limb ~= root and limb:IsA("BasePart") and (limb.Transparency or 0) < 0.93 and #copies < 16 then
			local part
			if limb:IsA("MeshPart") and limb.Archivable then
				part = limb:Clone()
				if part then
					part:ClearAllChildren()
					part.TextureID = ""
					part.Anchored = true
					part.CanCollide = false
					part.CanTouch = false
					part.CanQuery = false
					part.CastShadow = false
				end
			end
			if not part then
				part = Instance.new("Part")
				part.Anchored = true
				part.CanCollide = false
				part.CanTouch = false
				part.CanQuery = false
				part.CastShadow = false
			end
			part.Size = limb.Size * 0.994
			part.CFrame = limb.CFrame + offset
			part.Material = Enum.Material.Neon
			part.Color = limb.Name == "Head" and scarlet or bloodRed
			part.Transparency = solid and 0.24 or 0.52
			part.Parent = model
			table.insert(copies, { part, part.CFrame })
		end
	end
	if #copies == 0 then
		model:Destroy()
		return
	end
	ghosts += 1
	if solid then
		local h = Instance.new("Highlight")
		h.FillColor = rgb(96, 0, 15)
		h.FillTransparency = 0.55
		h.OutlineColor = scarlet
		h.OutlineTransparency = 0.23
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = model
		Debris:AddItem(h, life * 0.63)
	end
	model.Parent = fxFolder
	spawnEffect({
		duration = life,
		update = function(t)
			local k = clamp01(t / life)
			local shift = drift * easeOut(k)
			for _, item in ipairs(copies) do
				item[1].CFrame = item[2] + shift
				item[1].Transparency = lerp(solid and 0.24 or 0.52, 1, k ^ 1.65)
			end
		end,
		cleanup = function()
			ghosts -= 1
			model:Destroy()
		end,
	})
end
-- Puntas finas en perspectiva. Comparten soporte y un solo reloj de simulación.
local needles = 0
local function burstLines(origin, axis, radius, life, number, tilt, fanAngle, color, wide)
	if distance(origin) > 157 then
		return
	end
	local n = math.min(math.ceil(number * (mobile and 0.46 or 1)), (mobile and 92 or 202) - needles)
	if n < 3 then
		return
	end
	local a, b = basis(axis)
	local parent = emitterPart(origin)
	local edges = {}
	for j = 1, n do
		local phi = (j - 0.5 + rnd:NextNumber(-0.27, 0.27)) * PI2 / n
		local d = (a * math.cos(phi) + b * math.sin(phi) + axis * (tilt + rnd:NextNumber(-fanAngle, fanAngle))).Unit
		local head, tail = node(parent, origin), node(parent, origin)
		local width = wide * rnd:NextNumber(0.42, 1.42)
		local beam = strand(parent, tail, head, width, 0.007, j % 3 == 0 and white or color, 0.08)
		edges[j] =
			{ head, tail, beam, d * radius * rnd:NextNumber(0.8, 1.21), rnd:NextNumber(0.13, 0.43), width }
	end
	needles += n
	spawnEffect({
		duration = life,
		update = function(t)
			local k = clamp01(t / life)
			local nextAlpha = NumberSequence.new(0.09 + 0.91 * k * k)
			for _, line in ipairs(edges) do
				local f = 0.09 + 0.91 * easeOut(k)
				line[1].Position = line[4] * f
				line[2].Position = line[4] * (f - line[5] * math.sin(math.pi * k) ^ 0.55)
				line[3].Width0 = line[6] * (1 - 0.68 * k)
				line[3].Transparency = nextAlpha
			end
		end,
		cleanup = function()
			needles -= n
			parent:Destroy()
		end,
	})
end
local function fountain(origin, char, r, life)
	if distance(origin) > 135 then
		return
	end
	for j = 0, 5 do
		local a = j * PI2 / 6 + math.pi / 6
		local d = radial(a)
		local base = origin + d * r * 0.62 + up * 0.21
		plume(origin + d * 1.6 + up * 0.36, d * r * 2.45 + up * 6, r * 0.52, life * 0.82, true)
		later(0.105, function()
			plume(base, d * 3 + up * r * 2.41, r * 0.43, life, true)
			if j % 2 == 1 then
				flash(base + up * 3, bloodRed, 12, 4.3, life * 0.83)
			end
		end)
		later(0.2 + j * 0.009, function()
			local top = up * r * (j % 2 == 0 and 1.57 or 1.23)
			for k = 1, (mobile and 3 or 5) do
				local off = k <= 2 and Vector3.zero or radial(2.4 * k) * rnd:NextNumber(0.41, 1.22)
				local c = k == 1 and deep or k == 2 and white or skyBlue
				local height = k <= 2 and 1 or rnd:NextNumber(0.52, 1.46)
				ribbon(
					base,
					4,
					life * 0.49,
					c,
					k == 1 and 0.24 or 0.09,
					k == 1 and 1.48 or k == 2 and 0.67 or 0.138,
					function(t, u)
						local m = clamp01(2.1 * u - 1.08 + (1.04 - u * 0.52) * t)
						return base + off + top * (height * m), math.sin(t * math.pi) ^ 0.6
					end
				)
			end
		end)
		if j ~= 1 and j ~= 4 then
			later(0.34, function()
				local root = rootOf(char)
				if not root then
					return
				end
				local delta = base + up * 2.8 - root.Position
				afterimage(char, delta, up * 0.34, life * 0.88, true)
			end)
		end
	end
	burstLines(origin + up * 0.4, up, r * 1.32, 0.47, 38, 0.13, 0.1, scarlet, 0.21)
	accent(origin, false, 0.84, 0.59)
end
-- Frente de presión transversal, cono de plasma con núcleo blanco y dos bordes azules.
local function jet(a, b, life, strength)
	local dx = b - a
	if dx.Magnitude < 0.15 or distance(a) > 179 then
		return
	end
	local dir = dx.Unit
	local tangent, second = basis(dir)
	local duration = life + 0.215
	for i = 1, 3 do
		local shade = i == 1 and deep or i == 2 and skyBlue or white
		local width = i == 1 and 3.34 or i == 2 and 1.93 or 0.82
		ribbon(
			a,
			10,
			duration,
			shade,
			i == 1 and 0.42 or i == 2 and 0.16 or 0,
			width * strength,
			function(t, u, e)
				local tip = clamp01(e / life)
				local trail = clamp01((e - life + 0.021) / 0.22)
				local k = lerp(trail, tip, t)
				local size = (0.31 + 1.41 * t ^ 3) * math.min(1, 10 * (1 - t)) + 0.12 * (1 - t)
				return a + dx * k, size
			end,
			true
		)
	end
	for i = 1, (mobile and 4 or 9) do
		local angle = 2.4 * i
		local off = tangent * math.cos(angle) + second * math.sin(angle)
		local delay = i * 0.004
		ribbon(a, 5, duration, i % 3 == 0 and white or skyBlue, 0.09, strength * 0.115, function(t, u, e)
			local f = clamp01((e - delay) / life - (1 - t) * 0.56)
			return a + dx * f + off * (strength * (0.43 + 2.28 * f)), math.sin(t * math.pi) ^ 0.53
		end)
	end
	wave(a, dir, 0.68, 3.74 * strength, 0.24, white, 0.28, 0.24, 1.44)
	burstLines(a, dir, 6.9 * strength, 0.18, 20, 0.82, 0.35, skyBlue, 0.123)
end
local flinches = setmetatable({}, { __mode = "k" })
local function recoil(victim, p)
	if not victim or flinches[victim] or posing[victim] then
		return
	end
	local root = rootOf(victim)
	if not root or distance(root.Position) > 105 then
		return
	end
	local item
	for _, obj in ipairs(victim:GetDescendants()) do
		if obj:IsA("Motor6D") and (obj.Name == "Waist" or obj.Name == "RootJoint") then
			item = obj
			break
		end
	end
	if not item then
		return
	end
	local base = item.C0
	local life = p.heavy and 0.31 or 0.098
	local impulse = root.CFrame:VectorToObjectSpace(p.dir)
	local function reset()
		if flinches[victim] ~= reset then
			return
		end
		flinches[victim] = nil
		if item.Parent then
			item.C0 = base
		end
	end
	flinches[victim] = reset
	spawnEffect({
		duration = life,
		update = function(t)
			if not item.Parent or flinches[victim] ~= reset then
				return true
			end
			local k = math.min(easeOut(t / (life * 0.19)), easeOut((life - t) / (0.69 * life)))
				* (p.heavy and 0.46 or 0.18)
			item.C0 = cf(base.Position)
				* CFrame.Angles(k * impulse.Z, k * (p.beat % 2 == 1 and 0.48 or -0.48), -k * impulse.X)
				* (base - base.Position)
		end,
		cleanup = reset,
	})
end
local function direct(p)
	if flinches[p.caster] then
		flinches[p.caster]()
	end
	shoot(p)
	local slot = p.slot
	local root = rootOf(p.caster)
	if not root or distance(root.Position) > 125 then
		return
	end
	local function echo(t, dx, life)
		later(t, function()
			if rootOf(p.caster) == root and (p.caster:GetAttribute("Held") or 0) == 0 then
				afterimage(p.caster, Vector3.zero, dx, life, false)
			end
		end)
	end
	if slot == 3 or slot == 5 then
		for i = 1, (mobile and 3 or 5) do
			echo(i * p.travel * 0.17, -p.dir * 1.1, 0.205)
		end
	elseif slot == 4 then
		for _, t in ipairs({ 0.19, 0.29, 0.54, 0.63 }) do
			echo(t, up * 0.21, 0.18)
		end
	elseif slot == 2 or slot == 7 and p.beat == 3 then
		echo(0.12, -p.dir * 0.79, 0.19)
	elseif slot == 6 then
		fountain(groundAt(p.pos.X, p.pos.Z, p.pos.Y + 4), p.caster, 14, 1.35)
		later(1.8, function()
			if rootOf(p.caster) == root then
				accent(p.pos, false, 1.24, 0.28)
			end
		end)
	end
end
local function punchFX(p)
	local s, b, origin = p.slot, p.beat, p.pos
	local dir = p.dir
	local main = p.contacts[1]
	local big = p.heavy
	if distance(origin) > 160 then
		return
	end
	for _, victim in ipairs(p.reactions or {}) do
		recoil(victim, p)
	end
	if s == 6 then
		local n = big and 16 or 7
		if big then
			accent(origin, true, 1.34, 0.87)
			burstLines(origin, up, 39, 0.47, 84, 0.29, 0.58, white, 0.31)
			burstLines(origin, up, 32, 0.59, 55, 0.22, 0.11, skyBlue, 0.19)
			later(0.092, function()
				dustFront(groundAt(origin.X, origin.Z, origin.Y + 7), 27, 1.39)
			end)
		else
			burstLines(origin, up, 32, 0.36, 48, 0.11, 0.21, skyBlue, 0.27)
		end
		for i = 1, n do
			local d = radial(i * PI2 / n + b * 0.7)
			local tip = origin + d * (big and 33 or 26) + up * (i % 4 * 0.88 - 1.1)
			local shift = up * ((i % 3) * 0.9 - 0.54)
			local col = i % 3 == 1 and skyBlue or white
			ribbon(origin, 6, big and 0.39 or 0.275, col, 0.06, big and 1.21 or 0.8, function(t, u)
				local f = clamp01(1.32 * u + t * 0.51 - 0.44)
				return origin:Lerp(tip, f) + shift * math.sin(math.pi * f), 0.12 + math.sin(math.pi * t) ^ 0.7
			end, true)
			if big and i % 4 == 0 then
				local focus = origin + d * 12 + up * 2.1
				later(0.092, function()
					burstLines(focus, d, 10, 0.35, 27, 0.14, 0.11, skyBlue, 0.145)
					wave(focus, d, 1, 9, 0.33, white, 0.29, 0.28, 3)
				end)
			end
		end
	elseif s == 5 then
		accent(origin, true, 0.95, 0.55)
		burstLines(origin, up, 19, 0.39, 58, 0.26, 0.49, white, 0.24)
		dustFront(groundAt(origin.X, origin.Z, origin.Y + 6), 16, 0.79)
	elseif s == 2 then
		burstLines(origin, dir, 13.6, 0.35, 48, 0.38, 0.48, skyBlue, 0.24)
		accent(origin, false, 0.84, 0.255)
		dustFront(groundAt(origin.X, origin.Z, origin.Y + 6), 9, 0.61)
	elseif s == 4 then
		burstLines(origin, up, big and 15 or 13, 0.31, 27, big and 0.31 or 0.04, 0.09, white, 0.14)
	elseif s == 7 or s == 3 then
		local target = main or origin + dir * 4
		if main or big then
			burstLines(
				target,
				dir,
				big and 8.6 or 4.6,
				big and 0.32 or 0.17,
				big and 32 or 11,
				0.41,
				0.79,
				b % 2 == 0 and scarlet or skyBlue,
				big and 0.22 or 0.122
			)
			if big then
				accent(target, false, 0.74, 0.22)
				plume(target, dir * 17 + up * 3, 4, 0.45, false)
			end
		end
	end
end
-- Círculo de orientación. El dibujo vive en coordenadas locales para acompañar la pisada.
local livingSeals = 0
local broadSeal = setmetatable({}, { __mode = "k" })
local function sigilOfWind(origin, character, radius, life, follow)
	if livingSeals >= (mobile and 2 or 4) or distance(origin) > 160 then
		return
	end
	livingSeals += 1
	if not follow then
		broadSeal[character] = os.clock() + life
	end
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
	-- Seis radios de cristal. Cada rama lleva un perfil azul y un filo blanco.
	local function crystal(a, b, w, peak)
		link(a, b, w * 2.23, deep, 0.42)
		link(a, b, w, skyBlue, 0.08)
		if peak or not mobile then
			link(a, b, w * 0.37, white, 0.042)
		end
	end
	for k = 0, 5 do
		local a = k * PI2 / 6 + math.pi / 6
		local d, tan = radial(a) * radius, radial(a + math.pi / 2) * radius
		local nextRadius = radial(a + PI2 / 6) * radius
		crystal(d * 0.15, d * 0.98, 0.24, true)
		crystal(d * 0.17, nextRadius * 0.17, 0.136, true)
		crystal(d * 0.37, nextRadius * 0.37, 0.087, false)
		for _, sign in ipairs({ -1, 1 }) do
			local edge = tan * sign
			crystal(d * 0.39, d * 0.68 + edge * 0.235, 0.141, true)
			crystal(d * 0.63, d * 0.82 + edge * 0.167, 0.142, false)
			crystal(d * 0.80, d * 0.92 + edge * 0.089, 0.127, false)
			link(d * 0.56 + edge * 0.147, d * 0.50 + edge * 0.29, 0.081, white, 0.12)
			link(d * 0.98, d * 1.08 + edge * 0.063, 0.097, skyBlue, 0.21)
			link(d * 1.08 + edge * 0.063, d * 1.16, 0.106, ice, 0.08)
		end
		local between = radial(a + math.pi / 6) * radius
		crystal(between * 0.31, between * 0.68, 0.112, false)
		link(between * 0.71, between * 0.79, 0.118, white, 0.105)
		if not mobile then
			for j = 1, 5 do
				local q = a + j * PI2 / 36
				link(
					radial(q) * radius * 0.83,
					radial(q) * radius * (j == 3 and 0.91 or 0.863),
					0.056,
					skyBlue,
					0.12
				)
			end
		end
	end
	local nextTick, hidden = 0, false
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
			local hide = follow and (broadSeal[character] or 0) > os.clock()
			if hide ~= hidden then
				hidden = hide
				for _, entry in ipairs(beams) do
					entry[1].Enabled = not hide
				end
			end
			if hide then
				return
			end
			local p = follow and root.Position or origin
			local base = groundAt(p.X, p.Z, p.Y + 5)
			local delta = 1 - math.min(easeOut(e / 0.28), easeOut((life - e) / 0.46))
			plate.CFrame = cf(base + up * 0.24) * CFrame.Angles(0, math.sin(e * 0.87) * 0.055, 0)
			if delta > 0 or e < 1.52 then
				for _, entry in ipairs(beams) do
					entry[1].Transparency = NumberSequence.new(
						lerp(entry[2] + (follow and 0.52 or 0.03) * easeOut((e - 0.8) / 0.65), 1, delta)
					)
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
	local amount = mobile and 3 or 6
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
		ribbon(
			at,
			28,
			0.38,
			color,
			i == 1 and 0.07 or 0.28,
			i == 1 and 0.65 or i == 2 and 1.21 or 0.24,
			function(t, u)
				local a = yaw + (beat == 1 and -1 or 1) * (1.54 * PI2 * easeOut(u) - t * 4.17 + start)
				local r = length * (0.28 + 0.66 * easeOut(u) + 0.053 * i)
				local y = math.sin(a + 0.36) * r * (beat == 1 and 0.13 or -0.39) + i * 0.18 - 0.56
				return at + radial(a) * r + up * y, math.sin(t * math.pi) ^ 0.53
			end,
			i == 1
		)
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
	sigilOfWind(p.pos, p.caster, 10.4, p.duration, true)
	local g = groundAt(p.pos.X, p.pos.Z, p.pos.Y + 4)
	fountain(g, p.caster, 10.4, 1.25)
	ring(g + up * 0.17, skyBlue, 42, 0.61, 0.41)
	shakeAt(g, 1.7, 0.28)
	flash(g + up, skyBlue, 21, 3, 0.61)
	footMist(g, 6, 0.55)
	sound(p.pos, "SealSound", "electronicpingshort.wav", 0.44, 0.67, 1.15)
end
function VFX.PulseMove(p)
	local s, pos, dir = p.slot, p.pos, p.dir
	local lag = math.clamp(Workspace:GetServerTimeNow() - p.stamp, 0, 0.14)
	local root = rootOf(p.caster)
	if not root then
		return
	end
	local g = groundAt(pos.X, pos.Z, pos.Y + 6)
	local function valid()
		return root and rootOf(p.caster) == root and (p.caster:GetAttribute("Held") or 0) == 0
	end
	direct(p)
	posed(p.caster, p)
	if (s == 6 or s == 1 or s == 3) and distance(pos) < 80 then
		knuckles(p.caster, p.duration - 0.08)
	end
	if root then
		streak(p.caster, false, s == 4, skyBlue, p.duration)
		streak(p.caster, true, s == 4, pink, p.duration)
	end
	if s == 1 then
		lens(p, 57, 0.54)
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
			jet(a, p.to, p.travel, 1.27)
			sound(a, "RushSound", "action_falling.mp3", 0.48, 1.77, 0.36)
			for i = 1, 2 do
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
		local count = mobile and 4 or 8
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
	punchFX(p)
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
			mist(pos, gold, 12, 0.67, 9)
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
	flash(
		center,
		big and gold or p.boost and pink or color,
		math.min(46, 22 * scale),
		scale * 3.7,
		big and 0.53 or 0.21
	)
	if p.boost and main and heavy then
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
VFX.ShakeLocal = shake

function VFX.Handle(kind, payload)
	local fn = VFX[kind]
	if kind ~= "Handle" and kind ~= "ShakeLocal" and type(fn) == "function" then
		local ok, err = pcall(fn, payload or {})
		if not ok then
			warn("[PowerAstral] " .. tostring(kind) .. ": " .. tostring(err))
		end
	end
end


local function waitRemote(parent, name)
	local r = parent:WaitForChild(name, 15)
	while not r do
		warn(
			"[PowerAstral] No llega "
				.. name
				.. ": falta el Script PowerSystem en ServerScriptService (o esta desactivado). Sigo esperando..."
		)
		r = parent:WaitForChild(name, 15)
	end
	return r
end

local remotes = waitRemote(RS, "PowerRemotes")
local FX = waitRemote(remotes, "FX")
FX.OnClientEvent:Connect(function(kind, payload)
	if not VFX[kind] or not isPlaying() or type(payload) ~= "table" then
		return
	end
	local pos = payload.pos or payload.origin or payload.center
	if pos and Workspace.CurrentCamera and (pos - Workspace.CurrentCamera.CFrame.Position).Magnitude > 335 then
		return
	end
	VFX.Handle(kind, payload)
end)


script:SetAttribute("ImpactoReady", true)
