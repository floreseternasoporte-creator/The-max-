--[[
POWER SYSTEM  (Script de servidor)
------------------------------------------------------------
DONDE PONERLO: ServerScriptService -> Script (NO LocalScript)
Nombre sugerido: PowerSystem
 
Funciona junto con:
* PowerClient (LocalScript en StarterPlayer > StarterPlayerScripts)
 
Puño astral, Cadenas del Abismo y Tormenta de Rayos.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local Terrain = Workspace.Terrain

----------------------------------------------------------------------
-- REMOTES
----------------------------------------------------------------------
local remotes = RS:FindFirstChild("PowerRemotes") or Instance.new("Folder")
remotes.Name = "PowerRemotes"
remotes.Parent = RS

local function remote(name)
    local r = remotes:FindFirstChild(name)
    if not r then
        r = Instance.new("RemoteEvent")
        r.Name = name
        r.Parent = remotes
    end
    return r
end

local SelectPower = remote("SelectPower") -- cliente -> servidor
local UseAbility = remote("UseAbility") -- cliente -> servidor
local FX = remote("FX") -- servidor -> todos los clientes
local CooldownEvt = remote("Cooldown") -- servidor -> cliente
local StateEvt = remote("State") -- servidor -> cliente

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

local function groundY(x, z, fromY)
    local r = Workspace:Raycast(Vector3.new(x, fromY or 500, z), Vector3.new(0, -1200, 0), groundParams)
    return r and r.Position.Y or 0
end

local function aliveParts(model)
    if not model or not model.Parent then
        return nil
    end
    local hum = model:FindFirstChildOfClass("Humanoid")
    local root = model:FindFirstChild("HumanoidRootPart")
    if hum and root and hum.Health > 0 then
        return hum, root
    end
    return nil
end

local function allTargets(exclude)
    local list = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        local ch = plr.Character
        if ch and ch ~= exclude and plr:GetAttribute("Power") then
            table.insert(list, ch)
        end
    end
    for _, m in ipairs(CollectionService:GetTagged("PowerTarget")) do
        if m ~= exclude then
            table.insert(list, m)
        end
    end
    return list
end

-- devuelve modelos vivos dentro de un radio, ordenados por cercania
local function targetsInRadius(exclude, origin, radius, max)
    local found = {}
    for _, m in ipairs(allTargets(exclude)) do
        local hum, root = aliveParts(m)
        if hum and (m:GetAttribute("Held") or 0) == 0 then
            local d = (root.Position - origin).Magnitude
            if d <= radius then
                table.insert(found, { model = m, dist = d })
            end
        end
    end
    table.sort(found, function(a, b)
        return a.dist < b.dist
    end)
    local out = {}
    for i, f in ipairs(found) do
        if max and i > max then
            break
        end
        table.insert(out, f.model)
    end
    return out
end

-- mejor objetivo delante del jugador
local function bestTargetInFront(char, root, maxDist, minDot)
    local look = root.CFrame.LookVector
    local best, bestScore
    for _, m in ipairs(allTargets(char)) do
        local hum, r = aliveParts(m)
        if hum and (m:GetAttribute("Held") or 0) == 0 then
            local d = r.Position - root.Position
            local dist = d.Magnitude
            if dist > 1 and dist <= maxDist then
                local dot = d.Unit:Dot(look)
                if dot >= minDot then
                    local score = dist * (2 - dot)
                    if not bestScore or score < bestScore then
                        best, bestScore = m, score
                    end
                end
            end
        end
    end
    return best
end

-- inmoviliza a un modelo (anclado + flojo). Se puede apilar.
local function hold(model)
    local hum, root = aliveParts(model)
    if not hum then
        return false
    end
    model:SetAttribute("Held", (model:GetAttribute("Held") or 0) + 1)
    root.Anchored = true
    hum.PlatformStand = true
    return true
end

local function release(model)
    if not model then
        return
    end
    local n = math.max((model:GetAttribute("Held") or 1) - 1, 0)
    model:SetAttribute("Held", n)
    if n == 0 then
        local hum = model:FindFirstChildOfClass("Humanoid")
        local root = model:FindFirstChild("HumanoidRootPart")
        if root then
            root.Anchored = false
        end
        if hum then
            hum.PlatformStand = false
        end
    end
end

local function damage(model, amount)
    local hum = model and model:FindFirstChildOfClass("Humanoid")
    if hum and hum.Health > 0 then
        hum:TakeDamage(amount)
    end
end

local function easeOut(a)
    return 1 - (1 - a) * (1 - a)
end

-- mueve el root anclado de un modelo hasta toCF
local function tweenRoot(model, toCF, t)
    local hum, root = aliveParts(model)
    if not hum then
        return false
    end
    local from = root.CFrame
    local start = os.clock()
    while true do
        hum, root = aliveParts(model)
        if not hum then
            return false
        end
        local a = (os.clock() - start) / t
        if a >= 1 then
            break
        end
        root.CFrame = from:Lerp(toCF, easeOut(a))
        RunService.Heartbeat:Wait()
    end
    root.CFrame = toCF
    return true
end

local slows = setmetatable({}, { __mode = "k" })
local function slow(model, speed, dur)
    local hum = model and model:FindFirstChildOfClass("Humanoid")
    if not hum then
        return
    end
    local tag = { was = slows[hum] and slows[hum].was or hum.WalkSpeed }
    slows[hum] = tag
    hum.WalkSpeed = math.min(tag.was, speed)
    task.delay(dur, function()
        if slows[hum] == tag then
            if hum.Parent and hum.WalkSpeed == math.min(tag.was, speed) then
                hum.WalkSpeed = tag.was
            end
            slows[hum] = nil
        end
    end)
end
local function fx(kind, payload)
    FX:FireAllClients(kind, payload)
end

local function flatGround(pos)
    return Vector3.new(pos.X, groundY(pos.X, pos.Z, pos.Y + 60), pos.Z)
end

----------------------------------------------------------------------
-- HABILIDAD 1: CADENA ATRAPADORA
-- La cadena sale del cuerpo, atrapa a un enemigo, lo levanta en el aire,
-- lo aprieta y lo estrella contra el suelo.
----------------------------------------------------------------------
local function ability1(plr, char)
    local hum, root = aliveParts(char)
    if not hum then
        return
    end
    local target = bestTargetInFront(char, root, 90, 0.2)
    if not target then
        fx("Miss", { caster = char, point = root.Position + root.CFrame.LookVector * 65 })
        return 2.5 -- cooldown corto si falla
    end

    local REACH, LIFT, SQUEEZE, SLAM = 0.55, 0.8, 2.4, 0.14
    fx("Grab", { caster = char, target = target, reach = REACH, lift = LIFT, squeeze = SQUEEZE, slam = SLAM })
    slow(char, 4, REACH + LIFT + SQUEEZE + 1)
    task.wait(REACH)

    if not hold(target) then
        return
    end
    local ok, err = pcall(function()
        local cHum, cRoot = aliveParts(char)
        if not cHum then
            return
        end
        local function holdPos()
            return (cRoot.CFrame * CFrame.new(0, 11, -9)).Position
        end
        -- levantar
        if not tweenRoot(target, CFrame.lookAt(holdPos(), cRoot.Position), LIFT) then
            return
        end
        -- apretar
        local t0, last = os.clock(), os.clock()
        while os.clock() - t0 < SQUEEZE do
            local tHum, tRoot = aliveParts(target)
            if not tHum or not aliveParts(char) then
                break
            end
            local base = CFrame.lookAt(holdPos(), cRoot.Position)
            local shake = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.9
            tRoot.CFrame = base + shake
            if os.clock() - last >= 0.3 then
                last = os.clock()
                damage(target, 6)
                fx("Hit", { pos = tRoot.Position, size = 0.7 })
            end
            RunService.Heartbeat:Wait()
        end
        -- estrellar contra el suelo
        local tHum, tRoot = aliveParts(target)
        if tHum then
            local p = tRoot.Position
            local gy = groundY(p.X, p.Z, p.Y + 30)
            if tweenRoot(target, CFrame.new(p.X, gy + 3, p.Z) * CFrame.Angles(math.rad(90), 0, 0), SLAM) then
                damage(target, 30)
                fx("Slam", { pos = Vector3.new(p.X, gy, p.Z), size = 1 })
            end
            task.wait(0.55)
        end
    end)
    release(target)
    if not ok then
        warn("[Poderes] Grab: " .. tostring(err))
    end
end

----------------------------------------------------------------------
-- HABILIDAD 2: TORMENTA DE CADENAS
-- Decenas de cadenas revientan el suelo alrededor y encadenan a todos.
----------------------------------------------------------------------
local function ability2(plr, char)
    local hum, root = aliveParts(char)
    if not hum then
        return
    end
    local origin = flatGround(root.Position)
    local RADIUS = 62
    local targets = targetsInRadius(char, root.Position, RADIUS, 8)
    local DELAY, HOLD = 0.5, 3.0
    fx("Storm", { caster = char, origin = origin, radius = RADIUS, targets = targets, delay = DELAY, hold = HOLD })
    task.wait(DELAY + 0.1)

    for i, m in ipairs(targets) do
        task.spawn(function()
            task.wait((i - 1) * 0.07)
            if not hold(m) then
                return
            end
            pcall(function()
                local _, r = aliveParts(m)
                if r then
                    tweenRoot(m, r.CFrame + Vector3.new(0, 4, 0), 0.25)
                end
                for _ = 1, 5 do
                    task.wait(0.5)
                    local h, rr = aliveParts(m)
                    if not h then
                        break
                    end
                    damage(m, 7)
                    fx("Hit", { pos = rr.Position, size = 0.6 })
                end
                local h, rr = aliveParts(m)
                if h then
                    damage(m, 22)
                    fx("Burst", { pos = rr.Position, size = 1.2 })
                end
            end)
            release(m)
        end)
    end
    task.wait(HOLD)
end

----------------------------------------------------------------------
-- HABILIDAD 3: LATIGO CIRCULAR
-- Un anillo de cadenas gira alrededor tuyo y lanza lejos a quien toque.
----------------------------------------------------------------------
local function ability3(plr, char)
    local hum, root = aliveParts(char)
    if not hum then
        return
    end
    local DURATION, RADIUS, TICK = 2.4, 28, 0.3
    fx("Whip", { caster = char, duration = DURATION, radius = RADIUS })
    slow(char, 9, DURATION + 0.3)
    local t0 = os.clock()
    while os.clock() - t0 < DURATION do
        local cHum, cRoot = aliveParts(char)
        if not cHum then
            break
        end
        for _, m in ipairs(targetsInRadius(char, cRoot.Position, RADIUS, 10)) do
            task.spawn(function()
                if not hold(m) then
                    return
                end
                pcall(function()
                    local _, r = aliveParts(m)
                    if not r then
                        return
                    end
                    local dir = (r.Position - cRoot.Position) * Vector3.new(1, 0, 1)
                    dir = dir.Magnitude > 0.1 and dir.Unit or cRoot.CFrame.LookVector
                    damage(m, 11)
                    fx("Hit", { pos = r.Position, size = 0.9 })
                    local np = r.Position + dir * 14
                    local gy = groundY(np.X, np.Z, np.Y + 40)
                    np = Vector3.new(np.X, math.max(np.Y + 2, gy + 3), np.Z)
                    tweenRoot(m, CFrame.lookAt(np, np + dir), 0.22)
                end)
                release(m)
            end)
        end
        task.wait(TICK)
    end
end

----------------------------------------------------------------------
-- HABILIDAD 4: PRISION DEL ABISMO (definitiva)
-- Cadenas colosales caen del cielo, forman una jaula y trituran.
----------------------------------------------------------------------
local function ability4(plr, char)
    local hum, root = aliveParts(char)
    if not hum then
        return
    end
    local main = bestTargetInFront(char, root, 110, 0.15)
    local center
    if main then
        local _, mr = aliveParts(main)
        center = flatGround(mr.Position)
    else
        center = flatGround(root.Position + root.CFrame.LookVector * 45)
    end
    local targets = targetsInRadius(char, center, 40, 4)
    local FALL, HOLD = 0.95, 4.0
    fx("Prison", { caster = char, center = center, targets = targets, fall = FALL, hold = HOLD })
    slow(char, 6, FALL + HOLD)
    task.wait(FALL)

    for _, m in ipairs(targets) do
        task.spawn(function()
            if not hold(m) then
                return
            end
            pcall(function()
                local _, r = aliveParts(m)
                if not r then
                    return
                end
                local up = CFrame.new(r.Position.X, r.Position.Y + 9, r.Position.Z)
                tweenRoot(m, up, 0.6)
                local t0, last = os.clock(), os.clock()
                while os.clock() - t0 < HOLD - 0.8 do
                    local h, rr = aliveParts(m)
                    if not h then
                        break
                    end
                    rr.CFrame = up * CFrame.Angles(0, (os.clock() - t0) * 2.2, 0)
                        + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.7
                    if os.clock() - last >= 0.4 then
                        last = os.clock()
                        damage(m, 9)
                        fx("Hit", { pos = rr.Position, size = 0.8 })
                    end
                    RunService.Heartbeat:Wait()
                end
                local h, rr = aliveParts(m)
                if h then
                    damage(m, 45)
                    fx("Burst", { pos = rr.Position, size = 1.8 })
                end
            end)
            release(m)
        end)
    end
    task.wait(HOLD - 0.4)
    fx("Burst", { pos = center + Vector3.new(0, 6, 0), size = 3 })
    fx("Slam", { pos = center, size = 2.4 })
end

----------------------------------------------------------------------
-- DEFINICION DE PODERES
----------------------------------------------------------------------
-- TORMENTA DE RAYOS. El cliente sólo solicita una ranura. Las coordenadas, blancos y tiempos los fija el servidor.
local V, up = Vector3.new, Vector3.yAxis
local function active(plr, char)
    return plr.Character == char and aliveParts(char) ~= nil and (char:GetAttribute("Held") or 0) == 0
end
local function solidRay()
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Include
    rp.FilterDescendantsInstances = { Terrain, Workspace:FindFirstChild("EpicBattlefield") }
    rp.IgnoreWater = true
    rp.RespectCanCollide = true
    return rp
end
local function visible(a, b)
    return (b - a).Magnitude < 0.1 or not Workspace:Raycast(a, b - a, solidRay())
end
local function forward(root)
    local v = root.CFrame.LookVector * V(1, 0, 1)
    return v.Magnitude > 0.01 and v.Unit or V(0, 0, -1)
end
local function aim(char, root, range, default)
    local from, dir = root.Position, forward(root)
    local best, lowest = nil, math.huge
    for _, m in ipairs(targetsInRadius(char, from, range)) do
        local _, r = aliveParts(m)
        if r then
            local delta = r.Position - from
            local dot = delta.Magnitude > 1 and delta.Unit:Dot(dir) or 0
            local score = (1 - dot) * 125 + delta.Magnitude
            if dot >= 0.5 and score < lowest and visible(from, r.Position) then
                best, lowest = m, score
            end
        end
    end
    if best then
        return best, best.HumanoidRootPart.Position
    end
    local obstacle = Workspace:Raycast(from, dir * default, solidRay())
    return nil, obstacle and (obstacle.Position - dir * 0.8) or from + dir * default
end
local function stormFX(kind, plr, char, pos, fields)
    fields.pos, fields.caster, fields.owner = pos, char, plr.UserId
    fields.stamp = Workspace:GetServerTimeNow()
    for _, listener in ipairs(Players:GetPlayers()) do
        local body = listener.Character
        local r = body and body:FindFirstChild("HumanoidRootPart")
        if listener == plr or (r and (r.Position - pos).Magnitude < 380 and listener:GetAttribute("Power")) then
            FX:FireClient(listener, kind, fields)
        end
    end
end
local function spark(plr, char)
    local _, root = aliveParts(char)
    if not root then
        return
    end
    stormFX("Charge", plr, char, root.Position, { slot = 1, duration = 0.23 })
    task.wait(0.23)
    if not active(plr, char) then
        return
    end
    local target, point = aim(char, root, 95, 74)
    local origin = root.Position
    local visited = {}
    for step, amount in ipairs({ 32, 22, 14 }) do
        if not active(plr, char) then
            break
        end
        local _, r = aliveParts(target)
        local range = step == 1 and 95 or 33
        if r then
            point = r.Position
        end
        if (point - origin).Magnitude > range or not visible(origin, point) then
            break
        end
        stormFX("Arc", plr, char, point, { origin = origin, hop = step, target = target })
        if not r then
            return 1.5
        end
        damage(target, amount)
        visited[target] = true
        origin = point
        if step == 3 then
            break
        end
        task.wait(0.095)
        target = nil
        for _, candidate in ipairs(targetsInRadius(char, origin, 33)) do
            local _, cr = aliveParts(candidate)
            if cr and not visited[candidate] and visible(origin, cr.Position) then
                target = candidate
                break
            end
        end
        if not target then
            break
        end
    end
end
local function stepOfLight(plr, char)
    local hum, root = aliveParts(char)
    if not hum or root.Anchored or hum.Sit then
        return 1
    end
    local start, dir = root.Position, forward(root)
    local rp = solidRay()
    local ground = Workspace:Raycast(start, -up * 8, rp)
    if not ground then
        return 0.45
    end
    local clearance = math.clamp(start.Y - ground.Position.Y, 2.6, 5.5)
    local points = { start }
    local last = start
    -- Prueba cada tramo con el volumen del cuerpo, también en los escalones.
    for i = 1, 14 do
        local xz = start + dir * (i * 3)
        local hit = Workspace:Raycast(V(xz.X, last.Y + 3, xz.Z), -up * 13, rp)
        if not hit or hit.Normal.Y < 0.63 then
            break
        end
        local dest = hit.Position + up * clearance
        if math.abs(dest.Y - last.Y) > 2 then
            break
        end
        local box = CFrame.lookAt(last + up * 0.83, last + up * 0.83 + dir)
        if Workspace:Blockcast(box, V(3.1, 3.45, 2.3), dest - last, rp) then
            break
        end
        table.insert(points, dest)
        last = dest
    end
    if #points < 2 then
        return 0.55
    end
    local duration = 0.08 + (#points - 1) * 0.012
    local hitList = {}
    root.Anchored = true
    local ok, err = pcall(function()
        stormFX("FlashStep", plr, char, start, { path = points, duration = duration })
        local t0 = os.clock()
        repeat
            if not active(plr, char) then
                break
            end
            local phase = math.min(1, (os.clock() - t0) / duration)
            local f = phase * (#points - 1)
            local index = math.min(#points - 1, math.floor(f) + 1)
            local dest = points[index]:Lerp(points[index + 1], f - index + 1)
            root.CFrame = CFrame.lookAt(dest, dest + dir)
            for _, m in ipairs(targetsInRadius(char, dest, 7)) do
                local _, r = aliveParts(m)
                if r and not hitList[m] and visible(dest, r.Position) then
                    hitList[m] = true
                    damage(m, 24)
                    stormFX("Arc", plr, char, r.Position, { origin = dest, target = m, hop = 2 })
                end
            end
            if phase >= 1 then
                break
            end
            RunService.Heartbeat:Wait()
        until false
    end)
    if root.Parent and (char:GetAttribute("Held") or 0) == 0 then
        root.Anchored = false
        root.AssemblyLinearVelocity = Vector3.zero
    end
    if not ok then
        error(err)
    end
end
local function discharge(plr, char, ultimate)
    local _, root = aliveParts(char)
    if not root then
        return
    end
    local delay = ultimate and 1.85 or 0.56
    local radius = ultimate and 40 or 29
    local point = root.Position
    if ultimate then
        local _, to = aim(char, root, 108, 56)
        point = to
    end
    local center = flatGround(point)
    stormFX("Charge", plr, char, center, { slot = ultimate and 4 or 3, duration = delay, radius = radius })
    slow(char, ultimate and 5 or 8, delay)
    task.wait(delay)
    if not active(plr, char) then
        return
    end
    local hits = {}
    for _, m in ipairs(targetsInRadius(char, center, radius)) do
        local _, r = aliveParts(m)
        if r and visible(center + up * 3, r.Position) then
            local pos = r.Position
            local delta = (pos - center) * V(1, 0, 1)
            local dir = delta.Magnitude > 0.1 and delta.Unit or forward(root)
            local power = ultimate and (delta.Magnitude < 14 and 92 or 72) or 31
            damage(m, power)
            if not r.Anchored and r.Parent then
                r:ApplyImpulse((dir * (ultimate and 28 or 49) + up * (ultimate and 40 or 21)) * r.AssemblyMass)
            end
            table.insert(hits, pos)
            if #hits >= 10 then
                break
            end
        end
    end
    stormFX("Strike", plr, char, center, { ultimate = ultimate, hits = hits, radius = radius })
end
local function ionPulse(plr, char)
    discharge(plr, char, false)
end
local function judgement(plr, char)
    discharge(plr, char, true)
end

-- Puño Astral. El cliente solo envía el índice de técnica.
local combo = setmetatable({}, { __mode = "k" })
local function powerOn(char)
    return (char:GetAttribute("PulseUntil") or 0) > Workspace:GetServerTimeNow()
end
local function combatEvent(kind, plr, char, pos, slot, fields)
    fields.slot, fields.boost = slot, powerOn(char)
    stormFX(kind, plr, char, pos, fields)
end
local function hitArc(plr, char, slot, center, dir, range, cone, amount, push, rise, beat, heavy)
    if not active(plr, char) then
        return
    end
    local contacts, reactions = {}, {}
    local seen = {}
    for _, m in ipairs(targetsInRadius(char, center, range)) do
        local _, r = aliveParts(m)
        if not r or seen[m] or r.Anchored then
            continue
        end
        local dx = (r.Position - center) * V(1, 0, 1)
        local outward = dx.Magnitude > 0.1 and dx.Unit or dir
        if outward:Dot(dir) < cone or not visible(center, r.Position) then
            continue
        end
        local before = r.Position
        local str = math.floor(amount * (powerOn(char) and slot ~= 1 and 1.2 or 1) + 0.5)
        damage(m, str)
        seen[m] = true
        if r.Parent and not r.Anchored and (push ~= 0 or rise ~= 0) then
            r:ApplyImpulse((outward * push + up * rise) * r.AssemblyMass)
        end
        table.insert(contacts, before)
        table.insert(reactions, m)
        if #contacts >= (slot == 7 and 2 or 10) then
            break
        end
    end
    combatEvent(
        "PulseHit",
        plr,
        char,
        center,
        slot,
        { dir = dir, contacts = contacts, reactions = reactions, beat = beat, heavy = heavy, radius = range }
    )
end
local function stance(plr, char)
    local _, r = aliveParts(char)
    if not r then
        return
    end
    combatEvent("PulseMove", plr, char, r.Position, 1, { dir = forward(r), duration = 1.49 })
    task.wait(0.36)
    if not active(plr, char) then
        return
    end
    char:SetAttribute("PulseUntil", Workspace:GetServerTimeNow() + 10)
    combatEvent("PulseSeal", plr, char, r.Position, 1, { duration = 10 })
    hitArc(plr, char, 1, r.Position, forward(r), 21, -1, 12, 5, 3, 1, false)
    task.wait(0.2)
end
local function air(plr, char)
    local _, r = aliveParts(char)
    if not r then
        return
    end
    local _, point = aim(char, r, 95, 81)
    local delta = point - r.Position
    local dir = delta.Magnitude > 0.1 and delta.Unit or forward(r)
    local travel = math.max(0.06, delta.Magnitude / 173)
    combatEvent("PulseMove", plr, char, r.Position, 2, { dir = dir, duration = 0.52, to = point, travel = travel })
    task.wait(0.19 + travel)
    if not active(plr, char) then
        return
    end
    hitArc(plr, char, 2, point, dir, 9, -1, 26, 22, 7, 1, true)
    task.wait(0.12)
end
-- Validar el trayecto completo antes de tomar el control del cuerpo. El desplazamiento
-- sigue el suelo y la parábola también comprueba el techo.
local function pathFor(root, dir, distance, lift)
    local origin = root.Position
    local rp = solidRay()
    local floor = Workspace:Raycast(origin, -up * 8, rp)
    if not floor then
        return nil
    end
    local height = math.clamp(origin.Y - floor.Position.Y, 2.45, 5.5)
    local flat = { origin }
    local n = math.max(1, math.ceil(distance / 2.25))
    local last = origin
    for i = 1, n do
        local x = origin + dir * (distance * i / n)
        local g = Workspace:Raycast(V(x.X, last.Y + 2.6, x.Z), -up * 12, rp)
        if not g or g.Normal.Y < 0.68 then
            break
        end
        local nextPos = g.Position + up * height
        if math.abs(nextPos.Y - last.Y) > 1.8 then
            break
        end
        if
            (nextPos - last).Magnitude > 0.001
            and Workspace:Blockcast(CFrame.new(last + up * 0.52), V(3, 3.4, 2.6), nextPos - last, rp)
        then
            break
        end
        table.insert(flat, nextPos)
        last = nextPos
    end
    if lift == 0 then
        return flat
    end
    -- Un salto vertical sigue siendo posible a distancia corta.
    local arc = { origin }
    local finish = flat[#flat]
    for i = 1, 16 do
        local t = i / 16
        local to = origin:Lerp(finish, t) + up * lift * 4 * t * (1 - t)
        local prev = arc[#arc]
        if
            (to - prev).Magnitude > 0.001 and Workspace:Blockcast(
                CFrame.new(prev + up * 0.5),
                V(3, 4.2, 2.8),
                to - prev,
                rp
            )
        then
            return nil
        end
        table.insert(arc, to)
    end
    return arc
end
local function travelPath(plr, char, root, points, dir, time)
    if not active(plr, char) or root.Anchored then
        return false
    end
    local start = os.clock()
    root.Anchored = true
    local ok, result = pcall(function()
        repeat
            if not active(plr, char) then
                return false
            end
            local k = math.clamp((os.clock() - start) / time, 0, 1)
            local step = k * (#points - 1)
            local i = math.min(#points - 1, math.floor(step) + 1)
            local pos = points[i]:Lerp(points[i + 1], step - i + 1)
            root.CFrame = CFrame.lookAt(pos, pos + dir)
            if k >= 1 then
                break
            end
            RunService.Heartbeat:Wait()
        until false
        return true
    end)
    if root.Parent and (char:GetAttribute("Held") or 0) == 0 then
        root.Anchored = false
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end
    if not ok then
        error(result)
    end
    return result
end
local function advance(plr, char, jump)
    local hum, root = aliveParts(char)
    if not hum or hum.Sit or root.Anchored then
        return 0.4
    end
    local slot = jump and 5 or 3
    local victim, p = aim(char, root, jump and 33 or 43, jump and 25 or 17)
    local delta = (p - root.Position) * V(1, 0, 1)
    local dir = delta.Magnitude > 0.01 and delta.Unit or forward(root)
    local dist = math.clamp(delta.Magnitude - (victim and (jump and 3 or 4.4) or 0), 0, jump and 27 or 38)
    local path = pathFor(root, dir, dist, jump and 10.6 or 0)
    if not path then
        return 0.6
    end
    local travel = jump and 0.61 or 0.19
    if #path == 1 then
        table.insert(path, path[1])
    end
    combatEvent(
        "PulseMove",
        plr,
        char,
        root.Position,
        slot,
        { dir = dir, to = path[#path], duration = jump and 0.94 or 1.29, travel = travel }
    )
    if not travelPath(plr, char, root, path, dir, travel) then
        return
    end
    if jump then
        hitArc(plr, char, 5, root.Position, dir, 18, -1, 46, 28, 36, 1, true)
        task.wait(0.32)
    else
        slow(char, 5, 1.03)
        for i = 1, 7 do
            task.wait(i == 7 and 0.22 or 0.108)
            if not active(plr, char) then
                return
            end
            hitArc(
                plr,
                char,
                3,
                root.Position,
                dir,
                i == 7 and 14 or 11,
                0.06,
                i == 7 and 17 or 4,
                i == 7 and 43 or 0,
                i == 7 and 16 or 0,
                i,
                i == 7
            )
        end
        task.wait(0.23)
    end
end
local function volley(plr, char)
    return advance(plr, char, false)
end
local function comet(plr, char)
    return advance(plr, char, true)
end
local function crescent(plr, char)
    local _, root = aliveParts(char)
    if not root then
        return
    end
    local dir = forward(root)
    combatEvent("PulseMove", plr, char, root.Position, 4, { dir = dir, duration = 0.98 })
    slow(char, 6, 0.98)
    task.wait(0.26)
    if not active(plr, char) then
        return
    end
    hitArc(plr, char, 4, root.Position, dir, 13, -1, 15, 0, 6, 1, false)
    task.wait(0.39)
    if not active(plr, char) then
        return
    end
    hitArc(plr, char, 4, root.Position, dir, 15, -1, 19, 30, 32, 2, true)
    task.wait(0.33)
end
local function zenith(plr, char)
    local _, root = aliveParts(char)
    if not root then
        return
    end
    local origin, dir = root.Position, forward(root)
    combatEvent("PulseMove", plr, char, origin, 6, { dir = dir, duration = 2.6, radius = 36 })
    slow(char, 2, 2.25)
    task.wait(1.06)
    for i = 1, 4 do
        if not active(plr, char) then
            return
        end
        local finish = i == 4
        hitArc(
            plr,
            char,
            6,
            origin,
            dir,
            36,
            -1,
            finish and 52 or 8,
            finish and 46 or 0,
            finish and 34 or 0,
            i,
            finish
        )
        task.wait(i == 3 and 0.5 or finish and 0.56 or 0.235)
    end
end
local function basic(plr, char)
    local _, r = aliveParts(char)
    if not r then
        return
    end
    local state = combo[char]
    local now = os.clock()
    local i = state and now - state.time < 1.05 and state.beat % 3 + 1 or 1
    combo[char] = { time = now, beat = i }
    local dir = forward(r)
    combatEvent("PulseMove", plr, char, r.Position, 7, { duration = i == 3 and 0.42 or 0.28, beat = i, dir = dir })
    task.wait(i == 3 and 0.17 or 0.116)
    if not active(plr, char) then
        return
    end
    hitArc(
        plr,
        char,
        7,
        r.Position,
        dir,
        8,
        0.18,
        i == 3 and 13 or i + 6,
        i == 3 and 25 or 0,
        i == 3 and 12 or 0,
        i,
        i == 3
    )
    task.wait(i == 3 and 0.25 or 0.14)
end

local POWERS = {
    Astral = {
        enabled = true,
        abilities = {
            { name = "Brújula del pulso", cd = 18, run = stance },
            { name = "Puño de vacío", cd = 3, run = air },
            { name = "Ráfaga de siete", cd = 7, run = volley },
            { name = "Doble creciente", cd = 8, run = crescent },
            { name = "Caída meteórica", cd = 11, run = comet },
            { name = "Cielo de mil ecos", cd = 32, run = zenith },
            { name = "Golpe", cd = 0.30, run = basic },
        },
    },

    Lightning = {
        enabled = true,
        abilities = {
            { name = "Arco voltaico", cd = 4, run = spark },
            { name = "Paso de luz", cd = 6, run = stepOfLight },
            { name = "Pulso iónico", cd = 10, run = ionPulse },
            { name = "Juicio del cielo", cd = 28, run = judgement },
        },
    },
    Chains = {
        enabled = true,
        abilities = {
            [1] = { name = "Cadena Atrapadora", cd = 9, run = ability1 },
            [2] = { name = "Tormenta de Cadenas", cd = 14, run = ability2 },
            [3] = { name = "Latigo Circular", cd = 7, run = ability3 },
            [4] = { name = "Prision del Abismo", cd = 30, run = ability4 },
        },
    },
}

----------------------------------------------------------------------
-- SELECCION Y USO
----------------------------------------------------------------------
local cooldowns, busy = {}, {}
Players.PlayerAdded:Connect(function(plr)
    cooldowns[plr] = {}
end)
for _, plr in ipairs(Players:GetPlayers()) do
    cooldowns[plr] = cooldowns[plr] or {}
end
Players.PlayerRemoving:Connect(function(plr)
    cooldowns[plr], busy[plr] = nil, nil
end)

SelectPower.OnServerEvent:Connect(function(plr, powerName)
    if not Workspace:GetAttribute("BattlefieldReady") then
        return
    end
    local selected = plr:GetAttribute("Power")
    if selected then
        if selected == powerName then
            StateEvt:FireClient(plr, "Selected", selected)
        end
        return
    end
    local def = type(powerName) == "string" and POWERS[powerName]
    if not def or not def.enabled then
        StateEvt:FireClient(plr, "Denied")
        return
    end
    plr:SetAttribute("Power", powerName)
    cooldowns[plr] = {}
    StateEvt:FireClient(plr, "Selected", powerName)
end)

UseAbility.OnServerEvent:Connect(function(plr, idx)
    if type(idx) ~= "number" or idx % 1 ~= 0 or idx < 1 or idx > 7 or busy[plr] then
        return
    end
    local power = plr:GetAttribute("Power")
    local def = power and POWERS[power]
    local ab = def and def.abilities[idx]
    if not ab then
        return
    end
    local char = plr.Character
    local hum = aliveParts(char)
    if not hum or (char:GetAttribute("Held") or 0) > 0 then
        return
    end
    local cds = cooldowns[plr]
    if not cds then
        return
    end
    local now = os.clock()
    if cds[idx] and cds[idx] > now then
        return
    end
    busy[plr] = true
    cds[idx] = now + ab.cd
    CooldownEvt:FireClient(plr, idx, ab.cd)

    task.spawn(function()
        local ok, result = xpcall(ab.run, debug.traceback, plr, char)
        busy[plr] = nil
        if not cooldowns[plr] then
            return
        end
        if not ok then
            warn("[Poderes] Error en habilidad " .. idx .. ": " .. tostring(result))
            cds[idx] = nil
            CooldownEvt:FireClient(plr, idx, 0)
        elseif type(result) == "number" and cooldowns[plr] then
            cds[idx] = os.clock() + result
            CooldownEvt:FireClient(plr, idx, result)
        end
    end)
end)

----------------------------------------------------------------------
-- MUÑECOS DE PRUEBA (para probar los poderes solo)
----------------------------------------------------------------------
-- Guardianes locales sin dependencias de catálogo. El torso y la cabeza van unidos por Neck.
local spots = {
    Vector2.new(-15, 147),
    Vector2.new(0, 139),
    Vector2.new(15, 147),
    Vector2.new(-39, 104),
    Vector2.new(39, 104),
    Vector2.new(-21, 74),
    Vector2.new(21, 74),
    Vector2.new(0, 61),
}
local function guardian(spot)
    local y = groundY(spot.X, spot.Y, 100)
    local base = CFrame.new(spot.X, y + 3.1, spot.Y) * CFrame.Angles(0, math.pi, 0)
    local m = Instance.new("Model")
    m.Name = "Guardián de ceniza"
    local iron = Color3.fromRGB(54, 56, 72)
    local gold = Color3.fromRGB(177, 126, 69)
    local function part(name, size, offset, col)
        local p = Instance.new("Part")
        p.Name = name
        p.Size = size
        p.CFrame = base * offset
        p.Material = Enum.Material.Metal
        p.Color = col
        p.CanCollide = false
        p.Massless = true
        p.Parent = m
        return p
    end
    local function joint(a, b, name)
        local j = Instance.new("Motor6D")
        j.Part0, j.Part1 = a, b
        j.C0 = a.CFrame:ToObjectSpace(b.CFrame)
        j.Name = name
        j.Parent = a
    end
    local root = part("HumanoidRootPart", V(2, 2, 1), CFrame.new(), iron)
    root.Transparency = 1
    root.Massless = false
    local torso = part("Torso", V(2, 2, 1), CFrame.new(), iron)
    torso.CanCollide = true
    joint(root, torso, "RootJoint")
    local head = part("Head", V(1.32, 1.22, 1.24), CFrame.new(0, 1.61, 0), iron)
    head.CanCollide = true
    joint(torso, head, "Neck")
    local visor = part("Visera", V(1.05, 0.13, 0.06), CFrame.new(0, 1.63, -0.63), Color3.fromRGB(255, 98, 48))
    visor.Material = Enum.Material.Neon
    joint(head, visor, "Luz")
    for _, s in ipairs({ -1, 1 }) do
        local side = s == 1 and "Right" or "Left"
        local arm = part(side .. " Arm", V(0.85, 2, 0.94), CFrame.new(s * 1.45, 0, 0), iron)
        joint(torso, arm, side .. " Shoulder")
        local pad = part("Hombrera", V(1.04, 0.44, 1.12), CFrame.new(s * 1.46, 0.81, 0), gold)
        joint(arm, pad, "Pad")
        local leg = part(side .. " Leg", V(0.94, 2, 1), CFrame.new(0.51 * s, -2, 0), iron)
        joint(torso, leg, side .. " Hip")
    end
    local crest =
        part("Sello", V(0.74, 0.74, 0.1), CFrame.new(0, 0.19, -0.52) * CFrame.Angles(0, 0, math.pi / 4), gold)
    joint(torso, crest, "Sello")
    local hum = Instance.new("Humanoid")
    hum.MaxHealth = 300
    hum.Health = 300
    hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
    hum.NameDisplayDistance = 32
    hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
    hum.Parent = m
    m.PrimaryPart = root
    m.Parent = Workspace
    CollectionService:AddTag(m, "PowerTarget")
    pcall(function()
        root:SetNetworkOwner(nil)
    end)
    hum.Died:Once(function()
        task.wait(3)
        m:Destroy()
        task.delay(1.5, guardian, spot)
    end)
    task.spawn(function()
        while m.Parent and hum.Health > 0 do
            task.wait(2)
            if not root.Parent or hum.Health <= 0 then
                break
            end
            if (m:GetAttribute("Held") or 0) == 0 and (root.Position - base.Position).Magnitude > 38 then
                m:PivotTo(base)
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end
        end
    end)
end
while not Workspace:GetAttribute("BattlefieldReady") do
    task.wait(0.2)
end
refreshFloor()
for _, spot in ipairs(spots) do
    guardian(spot)
    task.wait(0.08)
end
