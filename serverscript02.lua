--[[
POWER SYSTEM  (Script de servidor)
------------------------------------------------------------
DONDE PONERLO: ServerScriptService -> Script (NO LocalScript)
Nombre sugerido: PowerSystem
 
Funciona junto con:
* PowerClient (LocalScript en StarterPlayer > StarterPlayerScripts)
 
Poder disponible por ahora: CADENAS (4 habilidades).
Los demas poderes salen bloqueados en la pantalla de seleccion.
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
groundParams.FilterDescendantsInstances = { Terrain }
 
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
        if ch and ch ~= exclude then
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
 
local function slow(model, speed, dur)
    local hum = model and model:FindFirstChildOfClass("Humanoid")
    if not hum then
        return
    end
    hum.WalkSpeed = speed
    task.delay(dur, function()
        if hum and hum.Parent and hum.WalkSpeed == speed then
            hum.WalkSpeed = 16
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
local POWERS = {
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
local cooldowns = {}
Players.PlayerAdded:Connect(function(plr)
    cooldowns[plr] = {}
end)
for _, plr in ipairs(Players:GetPlayers()) do
    cooldowns[plr] = cooldowns[plr] or {}
end
Players.PlayerRemoving:Connect(function(plr)
    cooldowns[plr] = nil
end)
 
SelectPower.OnServerEvent:Connect(function(plr, powerName)
    local def = type(powerName) == "string" and POWERS[powerName]
    if not def or not def.enabled then
        StateEvt:FireClient(plr, "Denied", powerName)
        return
    end
    plr:SetAttribute("Power", powerName)
    cooldowns[plr] = {}
    StateEvt:FireClient(plr, "Selected", powerName)
end)
 
UseAbility.OnServerEvent:Connect(function(plr, idx)
    if type(idx) ~= "number" then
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
    cds[idx] = now + ab.cd
    CooldownEvt:FireClient(plr, idx, ab.cd)
    
    task.spawn(function()
        local ok, result = xpcall(ab.run, debug.traceback, plr, char)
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
local DUMMY_SPOTS = {
Vector2.new(-35, 140), Vector2.new(10, 118), Vector2.new(48, 150),
Vector2.new(-12, 92), Vector2.new(75, 112), Vector2.new(-65, 112),
Vector2.new(25, 70), Vector2.new(-40, 60),
}
 
local function spawnDummy(spot)
    local ok, model = pcall(function()
        local desc = Instance.new("HumanoidDescription")
        local dark = Color3.fromRGB(70, 60, 62)
        desc.HeadColor, desc.TorsoColor = dark, Color3.fromRGB(95, 25, 28)
        desc.LeftArmColor, desc.RightArmColor = dark, dark
        desc.LeftLegColor, desc.RightLegColor = Color3.fromRGB(50, 44, 48), Color3.fromRGB(50, 44, 48)
        return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
    end)
    if not ok or not model then
        return
    end
    model.Name = "Soldado Caido"
    local hum = model:FindFirstChildOfClass("Humanoid")
    hum.MaxHealth = 300
    hum.Health = 300
    local y = groundY(spot.X, spot.Y, 500)
    model.Parent = Workspace
    model:PivotTo(CFrame.new(spot.X, y + 4, spot.Y) * CFrame.Angles(0, math.rad(math.random(0, 359)), 0))
    CollectionService:AddTag(model, "PowerTarget")
    hum.Died:Connect(function()
        task.wait(4)
        model:Destroy()
        task.wait(1.5)
        spawnDummy(spot)
    end)
end
 
task.spawn(function()
    local t0 = os.clock()
    while not Workspace:GetAttribute("BattlefieldReady") and os.clock() - t0 < 300 do
        task.wait(1)
    end
    for _, spot in ipairs(DUMMY_SPOTS) do
        spawnDummy(spot)
        task.wait(0.2)
    end
end)
 
print("[Poderes] PowerSystem listo")
