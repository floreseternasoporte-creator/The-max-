--[[
LA PUERTA LEGENDARIA  -  INTRO CINEMATOGRÁFICA PARA ROBLOX  (v2 ÉPICA)
-----------------------------------------------------------------
TIPO:      LocalScript
UBICACIÓN: StarterPlayer > StarterPlayerScripts  (nombre: IntroCinematica)
 
CAMBIOS DE ESTA VERSIÓN:
* SIN título, SIN subtítulo, SIN "Capítulo I" y SIN barras negras.
Es solo una intro: imagen pura. (Si algún día quieres frases,
añádelas en CFG.Frases.)
* Más fiel a la imagen de referencia:
- cámara más baja, mirando muy hacia arriba, con empuje lento
y tilt final hacia la luz cuando se abren las puertas
- manos más colosales y abiertas, que se van cerrando
- rocas flotantes enormes en primer plano
- fragmentos de ruinas (trozos de escalera) flotando
- pináculos góticos rotos en lo alto del arco
- más cadenas con rocas colgando
- más niebla, más escombros negros flotando, ceniza
- destellos de relámpago dentro de las nubes
- colores casi monocromo, cálido, muy contrastado
 
Bloquea los controles mientras dura. Al terminar (o al pulsar
SALTAR / ESPACIO) restaura todo: cámara, iluminación, controles y GUI.
Al terminar, el jugador recibe el atributo "IntroTerminada" = true.
]]
 
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
 
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
-- Roblox puede reemplazar la cámara (por ejemplo al aparecer el personaje).
-- Por eso siempre pedimos la cámara ACTUAL en cada fotograma.
local function getCam()
    local c = workspace.CurrentCamera
    if c then camera = c end
    return camera
end
 
-- =====================================================================
--  CONFIGURACIÓN
-- =====================================================================
local CFG = {
Frases = {},              -- vacío = sin ningún texto. Ej: { texto = "Hola", a = 4, b = 9 }
Duracion = 38,            -- segundos totales
VientoId = "",            -- viento en bucle (solo el número; vacío = nada)
PasosId = "",             -- un paso sobre piedra (se repite en cada escalón)
RetumboId = "",           -- retumbar al abrirse las puertas
MusicaId = "",            -- ej: "1843463175"  (solo el número; vacío = sin música)
PermitirSaltar = true,    -- botón SALTAR y tecla ESPACIO (pon false para quitarlo)
AutoIniciar = true,
Origen = Vector3.new(0, 2500, 0), -- dónde se construye la escena (lejos del mapa)
}
 
-- Tiempos clave (segundos)
local DUR = CFG.Duracion
local T_OPEN0, T_OPEN1 = 13.0, 31.0   -- las puertas empiezan / terminan de abrir
local T_FLASH = DUR - 3.5             -- empieza el flash blanco final
 
-- Medidas de la escena (en studs; un personaje de Roblox mide ~5)
local STEP_H, STEP_D, N_STEPS = 1.0, 2.4, 36
local STAIR_W = 30
local TOP_Y = N_STEPS * STEP_H
local ARCH_Z = N_STEPS * STEP_D + 16
local PIL_X, PIL_W, PIL_D, PIL_H = 18, 11, 12, 84
local FIG_Z0 = 15
 
-- ¡Ojo con la orientación!  La cámara mira hacia +Z, así que la IZQUIERDA
-- de la pantalla es +X y la DERECHA de la pantalla es -X.
 
-- =====================================================================
--  UTILIDADES
-- =====================================================================
local rng = Random.new(1337)
local function r(a, b) return rng:NextNumber(a, b) end
local function pick(t) return t[rng:NextInteger(1, #t)] end
local function clamp01(x) return math.clamp(x, 0, 1) end
local function smooth(x) x = clamp01(x); return x * x * (3 - 2 * x) end
local function ease(x) x = clamp01(x); return 0.5 - 0.5 * math.cos(math.pi * x) end
local function lerp(a, b, t) return a + (b - a) * t end
 
local ORG = CFG.Origen
local function P(x, y, z) return ORG + Vector3.new(x, y, z) end
 
local world -- carpeta raíz de la escena
local function folder(name, parent)
    local f = Instance.new("Folder")
    f.Name = name
    f.Parent = parent or world
    return f
end
 
local function part(cf, size, color, material, parent, shape)
    local p = Instance.new("Part")
    p.Anchored = true
    p.CanCollide = false
    p.CanTouch = false
    p.CanQuery = false
    p.TopSurface = Enum.SurfaceType.Smooth
    p.BottomSurface = Enum.SurfaceType.Smooth
    if shape then p.Shape = shape end
    p.Material = material or Enum.Material.Slate
    p.Color = color or Color3.fromRGB(80, 77, 72)
    p.Size = size
    p.CFrame = cf
    p.Parent = parent or world
    return p
end
 
local function ball(cf, size, color, material, parent)
    local p = part(cf, size, color, material, parent)
    local m = Instance.new("SpecialMesh")
    m.MeshType = Enum.MeshType.Sphere
    m.Parent = p
    return p
end
 
-- Cilindro: su eje es X (rota con CFrame.Angles(0,0,pi/2) para ponerlo vertical)
local function cyl(cf, length, d1, d2, color, material, parent)
    return part(cf, Vector3.new(length, d1, d2 or d1), color, material, parent, Enum.PartType.Cylinder)
end
 
local STONE_MATS = { Enum.Material.Slate, Enum.Material.Slate, Enum.Material.Basalt, Enum.Material.Rock }
local function stoneColor(k)
    local v = r(54, 92) * (k or 1)
    return Color3.fromRGB(v, v * 0.97, v * 0.92)
end
 
local NSK = NumberSequenceKeypoint.new
 
-- PASILLO LIBRE: el encapuchado y la cámara van por el centro de la escalera.
-- Ninguna roca/piedra suelta puede caer dentro de esta franja.
local CORRIDOR = 4.2
local function sideX(maxAbs)
    local s = (rng:NextInteger(0, 1) == 0) and -1 or 1
    return s * r(CORRIDOR, maxAbs)
end
 
-- =====================================================================
--  GUI: solo fundido a negro/blanco (sin barras, sin textos)
-- =====================================================================
local gui, blackF, whiteF, phraseL, skipB
local skipRequested = false
 
local function mkLabel(name, y, h, font, color)
    local l = Instance.new("TextLabel")
    l.Name = name
    l.BackgroundTransparency = 1
    l.Size = UDim2.fromScale(0.8, h)
    l.AnchorPoint = Vector2.new(0.5, 0)
    l.Position = UDim2.fromScale(0.5, y)
    l.Font = font
    l.TextScaled = true
    l.TextColor3 = color
    l.TextTransparency = 1
    l.TextStrokeColor3 = Color3.new(0, 0, 0)
    l.TextStrokeTransparency = 1
    l.ZIndex = 6
    l.Text = ""
    l.Parent = gui
    return l
end
 
local function buildGui()
    gui = Instance.new("ScreenGui")
    gui.Name = "IntroCinematicaGui"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 1100
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    
    local function frame(name, z, color)
        local f = Instance.new("Frame")
        f.Name = name
        f.BorderSizePixel = 0
        f.BackgroundColor3 = color
        f.ZIndex = z
        f.Size = UDim2.fromScale(1, 1)
        f.Parent = gui
        return f
    end
    blackF = frame("Negro", 1, Color3.new(0, 0, 0))
    whiteF = frame("Flash", 10, Color3.fromRGB(255, 246, 230))
    whiteF.BackgroundTransparency = 1
    
    phraseL = mkLabel("Frase", 0.80, 0.045, Enum.Font.Garamond, Color3.fromRGB(235, 228, 214))
    
    if CFG.PermitirSaltar then
        skipB = Instance.new("TextButton")
        skipB.Name = "Saltar"
        skipB.AnchorPoint = Vector2.new(1, 1)
        skipB.Position = UDim2.new(1, -22, 1, -22)
        skipB.Size = UDim2.fromOffset(130, 34)
        skipB.BackgroundColor3 = Color3.new(0, 0, 0)
        skipB.BackgroundTransparency = 0.7
        skipB.TextColor3 = Color3.fromRGB(220, 220, 220)
        skipB.TextTransparency = 0.25
        skipB.Font = Enum.Font.GothamMedium
        skipB.TextSize = 14
        skipB.Text = "SALTAR  ▶"
        skipB.ZIndex = 12
        skipB.AutoButtonColor = true
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = skipB
        skipB.Parent = gui
        skipB.MouseButton1Click:Connect(function() skipRequested = true end)
        end
            gui.Parent = player:WaitForChild("PlayerGui")
        end
        
        local function textAlpha(t, a, b, fade)
            return math.min(smooth((t - a) / fade), 1 - smooth((t - (b - fade)) / fade))
        end
        
        -- =====================================================================
        --  ILUMINACIÓN Y EFECTOS
        -- =====================================================================
        local saved = { props = {}, fx = {}, guis = {}, core = {} }
        local fxCC, fxBloom, fxDOF, fxRays, atm
        
        local function setupLighting()
            for _, k in ipairs({ "Ambient", "OutdoorAmbient", "Brightness", "ColorShift_Top", "ColorShift_Bottom",
                "ExposureCompensation", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "GlobalShadows",
                "ShadowSoftness", "FogColor", "FogEnd", "FogStart" }) do
                pcall(function() saved.props[k] = Lighting[k] end)
                end
                    for _, c in ipairs(Lighting:GetChildren()) do
                        if c:IsA("Atmosphere") then
                            saved.atm = c
                            c.Parent = nil
                        elseif c:IsA("PostEffect") then
                            table.insert(saved.fx, { c, c.Enabled })
                            c.Enabled = false
                        end
                    end
                    
                    Lighting.Ambient = Color3.fromRGB(52, 50, 48)
                    Lighting.OutdoorAmbient = Color3.fromRGB(88, 85, 81)
                    Lighting.Brightness = 1.3
                    Lighting.ColorShift_Top = Color3.fromRGB(255, 214, 170)
                    Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
                    Lighting.GlobalShadows = true
                    pcall(function() Lighting.ExposureCompensation = -0.2 end)
                        pcall(function() Lighting.EnvironmentDiffuseScale = 0.6 end)
                            pcall(function() Lighting.EnvironmentSpecularScale = 0.8 end)
                                
                                atm = Instance.new("Atmosphere")
                                atm.Density = 0.6
                                atm.Offset = 1
                                atm.Color = Color3.fromRGB(176, 170, 163)
                                atm.Decay = Color3.fromRGB(92, 88, 84)
                                atm.Glare = 0
                                atm.Haze = 6.5
                                atm.Parent = Lighting
                                
                                fxCC = Instance.new("ColorCorrectionEffect")
                                fxCC.Saturation = -0.7
                                fxCC.Contrast = 0.32
                                fxCC.Brightness = -0.04
                                fxCC.TintColor = Color3.fromRGB(255, 236, 208)
                                fxCC.Parent = Lighting
                                
                                fxBloom = Instance.new("BloomEffect")
                                fxBloom.Intensity = 0.6
                                fxBloom.Size = 30
                                fxBloom.Threshold = 0.93
                                fxBloom.Parent = Lighting
                                
                                fxDOF = Instance.new("DepthOfFieldEffect")
                                fxDOF.FarIntensity = 0.24
                                fxDOF.NearIntensity = 0
                                fxDOF.FocusDistance = 14
                                fxDOF.InFocusRadius = 28
                                fxDOF.Parent = Lighting
                                
                                fxRays = Instance.new("SunRaysEffect")
                                fxRays.Intensity = 0.2
                                fxRays.Spread = 0.9
                                fxRays.Parent = Lighting
                            end
                            
                            local function restoreLighting()
                                for _, e in ipairs({ fxCC, fxBloom, fxDOF, fxRays, atm }) do
                                    if e then e:Destroy() end
                                end
                                for k, v in pairs(saved.props) do
                                    pcall(function() Lighting[k] = v end)
                                    end
                                        if saved.atm then saved.atm.Parent = Lighting end
                                        for _, pair in ipairs(saved.fx) do
                                            if pair[1] and pair[1].Parent then pair[1].Enabled = pair[2] end
                                        end
                                    end
                                    
                                    -- =====================================================================
                                    --  ROCAS (cúmulos de piedras angulosas y redondeadas)
                                    -- =====================================================================
                                    local function boulder(center, size, parent, angular)
                                        local m = Instance.new("Model")
                                        m.Name = "Roca"
                                        m.Parent = parent or world
                                        local n = rng:NextInteger(7, 11)
                                        for _ = 1, n do
                                            local s = size * r(0.45, 0.95)
                                            local off = Vector3.new(r(-1, 1), r(-0.6, 0.6), r(-1, 1)) * size * 0.42
                                            local cf = CFrame.new(center + off) * CFrame.Angles(r(0, 6.28), r(0, 6.28), r(0, 6.28))
                                            local sz = Vector3.new(s * r(0.9, 1.5), s * r(0.6, 1.1), s * r(0.8, 1.4))
                                            local v = r(30, 62)
                                            local col = Color3.fromRGB(v, v * 0.92, v * 0.84)
                                            if angular and rng:NextNumber() < 0.6 then
                                                part(cf, sz, col, Enum.Material.Rock, m)
                                            else
                                                ball(cf, sz, col, Enum.Material.Rock, m)
                                            end
                                        end
                                        return m
                                    end
                                    
                                    -- Trozo de ruina flotante: unos escalones rotos con roca debajo
                                    local function ruinChunk(center, scale, parent)
                                        local m = Instance.new("Model")
                                        m.Name = "Fragmento"
                                        m.Parent = parent
                                        local n = rng:NextInteger(3, 5)
                                        local yaw = r(-0.5, 0.5)
                                        for i = 0, n - 1 do
                                            part(CFrame.new(center + Vector3.new(0, i * scale * 0.38, i * scale * 0.85))
                                            * CFrame.Angles(r(-0.06, 0.06), yaw, r(-0.06, 0.06)),
                                            Vector3.new(scale * r(2.4, 3.2), scale * 1.0, scale * 0.95),
                                            stoneColor(0.75), pick(STONE_MATS), m)
                                        end
                                        boulder(center + Vector3.new(0, -scale * 1.5, scale * n * 0.3), scale * 1.7, m, true)
                                        return m
                                    end
                                    
                                    -- =====================================================================
                                    --  ESCENARIO: ESCALERA Y PLATAFORMA
                                    -- =====================================================================
                                    local function buildStairs()
                                        local f = folder("Escalera")
                                        for i = 0, N_STEPS - 1 do
                                            local w = STAIR_W + r(-1.2, 1.2)
                                            local topY = (i + 1) * STEP_H
                                            local cf = CFrame.new(P(r(-0.2, 0.2), topY - 1.6 + r(-0.05, 0.05), i * STEP_D))
                                            * CFrame.Angles(r(-0.012, 0.012), r(-0.02, 0.02), r(-0.01, 0.01))
                                            part(cf, Vector3.new(w, 3.2, STEP_D * 1.04), stoneColor(0.8), pick(STONE_MATS), f)
                                            if rng:NextNumber() < 0.4 then -- bordes rotos
                                                local p = part(CFrame.new(P(sideX(w / 2 - 2), topY + 0.12, i * STEP_D - STEP_D / 2 + r(0.1, 0.5)))
                                                * CFrame.Angles(0, r(-0.6, 0.6), 0),
                                                Vector3.new(r(2, 7), 0.25, r(0.6, 1.4)), stoneColor(0.7), pick(STONE_MATS), f)
                                                p.CastShadow = false
                                            end
                                            -- muros laterales en ruinas
                                            for _, sx in ipairs({ -1, 1 }) do
                                                if rng:NextNumber() < 0.75 then
                                                    local h = r(1, 5)
                                                    local bottom, top = topY - 3, topY + h
                                                    part(CFrame.new(P(sx * (STAIR_W / 2 + 1.4 + r(-0.3, 0.3)), (bottom + top) / 2, i * STEP_D))
                                                    * CFrame.Angles(0, r(-0.05, 0.05), r(-0.04, 0.04)),
                                                    Vector3.new(2.4, top - bottom, STEP_D * r(0.9, 2.0)), stoneColor(0.85), pick(STONE_MATS), f)
                                                end
                                            end
                                        end
                                        -- piedras sueltas sobre los escalones
                                        for _ = 1, 70 do
                                            local z = r(0, N_STEPS * STEP_D - 2)
                                            local p = part(CFrame.new(P(sideX(14), (z / STEP_D + 1) * STEP_H + 0.2, z))
                                            * CFrame.Angles(r(0, 6), r(0, 6), r(0, 6)),
                                            Vector3.new(r(0.3, 1.5), r(0.3, 1.0), r(0.3, 1.3)), stoneColor(0.8), Enum.Material.Rock, f)
                                            p.CastShadow = false
                                        end
                                        -- plataforma superior (losas)
                                        for gx = -3, 2 do
                                            for gz = 0, 3 do
                                                local v = r(60, 92)
                                                part(CFrame.new(P(gx * 10 + 5 + r(-0.1, 0.1), TOP_Y - 1.5 + r(-0.04, 0.04), N_STEPS * STEP_D - 1 + gz * 10 + 5))
                                                * CFrame.Angles(0, r(-0.01, 0.01), 0),
                                                Vector3.new(10.1, 3, 10.1), Color3.fromRGB(v, v * 0.97, v * 0.92), pick(STONE_MATS), f)
                                            end
                                        end
                                        -- isla flotante: rocas enormes bajo la escalera
                                        local under = folder("Isla", f)
                                        for i = 0, 9 do
                                            local z = i * 11 + r(-3, 3)
                                            local size = r(12, 24)
                                            local surf = math.min((z / STEP_D + 1) * STEP_H, TOP_Y)
                                            -- el centro queda tan abajo que la roca NUNCA asoma por los escalones
                                            boulder(P(r(-9, 9), surf - 3.2 - size * 1.05 - 1, z), size, under, true)
                                        end
                                        boulder(P(0, TOP_Y - 3.2 - 30 * 1.05 - 1, ARCH_Z + 8), 30, under, true)
                                    end
                                    
                                    -- =====================================================================
                                    --  EL ARCO LEGENDARIO
                                    -- =====================================================================
                                    local function buildArch()
                                        local f = folder("Arco")
                                        local springY = TOP_Y + PIL_H
                                        for _, side in ipairs({ -1, 1 }) do
                                            local x = side * PIL_X
                                            part(CFrame.new(P(x, TOP_Y + 2, ARCH_Z)), Vector3.new(PIL_W + 5, 4, PIL_D + 5), stoneColor(0.9), Enum.Material.Slate, f)
                                            local y = TOP_Y + 4
                                            while y < springY - 0.5 do
                                                local h = math.min(r(3.4, 5.4), springY - y)
                                                part(CFrame.new(P(x + r(-0.25, 0.25), y + h / 2, ARCH_Z + r(-0.25, 0.25)))
                                                * CFrame.Angles(0, r(-0.018, 0.018), 0),
                                                Vector3.new(PIL_W + r(-0.35, 0.5), h, PIL_D + r(-0.35, 0.5)), stoneColor(), pick(STONE_MATS), f)
                                                y += h
                                            end
                                            for _, cy in ipairs({ 22, 44, 66 }) do -- cornisas
                                                part(CFrame.new(P(x, TOP_Y + cy, ARCH_Z)), Vector3.new(PIL_W + 2.2, 1.4, PIL_D + 2.2), stoneColor(1.05), Enum.Material.Slate, f)
                                            end
                                            part(CFrame.new(P(x, springY - 0.9, ARCH_Z)), Vector3.new(PIL_W + 3, 1.8, PIL_D + 3), stoneColor(1.1), Enum.Material.Slate, f)
                                            for _, fz in ipairs({ -1, 1 }) do
                                                local cz = ARCH_Z + fz * (PIL_D / 2 + 0.9)
                                                for _, dx in ipairs({ -3.6, 0, 3.6 }) do -- columnas góticas
                                                    local yy = TOP_Y + 5
                                                    while yy < springY - 3 do
                                                        local len = math.min(8, springY - 3 - yy)
                                                        cyl(CFrame.new(P(x + dx, yy + len / 2, cz)) * CFrame.Angles(0, 0, math.pi / 2),
                                                        len, 2.2, 2.2, stoneColor(1.05), Enum.Material.Slate, f)
                                                        cyl(CFrame.new(P(x + dx, yy + len, cz)) * CFrame.Angles(0, 0, math.pi / 2),
                                                        0.9, 2.9, 2.9, stoneColor(1.1), Enum.Material.Slate, f)
                                                        yy += len
                                                    end
                                                end
                                                for _, dx in ipairs({ -1.8, 1.8 }) do -- ranuras oscuras (nichos)
                                                    for _, ny in ipairs({ 30, 56 }) do
                                                        part(CFrame.new(P(x + dx, TOP_Y + ny, ARCH_Z + fz * (PIL_D / 2 + 0.15))),
                                                        Vector3.new(1.5, 12, 0.3), Color3.fromRGB(10, 10, 10), Enum.Material.Slate, f).CastShadow = false
                                                    end
                                                end
                                            end
                                            -- pináculos góticos rotos en lo alto
                                            local outer = side * (PIL_W / 2 - 1.8)
                                            for k, hh in ipairs({ r(14, 22), r(6, 12) }) do
                                                local px = x + outer * (k == 1 and 1 or -0.1)
                                                cyl(CFrame.new(P(px, springY + hh / 2, ARCH_Z)) * CFrame.Angles(0, 0, math.pi / 2),
                                                hh, 2.6, 2.6, stoneColor(1.0), Enum.Material.Slate, f)
                                                cyl(CFrame.new(P(px, springY + hh * 0.5, ARCH_Z + 0.3)) * CFrame.Angles(0, 0, math.pi / 2),
                                                hh * 0.9, 3.3, 3.3, stoneColor(0.9), Enum.Material.Slate, f)
                                                for q = 1, 3 do -- trozos desprendidos en la punta
                                                    part(CFrame.new(P(px + r(-1.4, 1.4), springY + hh + r(-0.5, 1.2), ARCH_Z + r(-1.4, 1.4)))
                                                    * CFrame.Angles(r(0, 6), r(0, 6), r(0, 6)),
                                                    Vector3.new(r(1, 2.4), r(1, 2.2), r(1, 2.4)), stoneColor(0.85), Enum.Material.Rock, f)
                                                end
                                            end
                                        end
                                        -- anillo del arco
                                        local NR = 23
                                        local R = PIL_X
                                        for i = 0, NR - 1 do
                                            local a = math.pi * (i + 0.5) / NR
                                            local key = (i == NR // 2)
                                            local arcLen = math.pi * R / NR * 1.18
                                            part(CFrame.new(P(R * math.cos(a), springY + R * math.sin(a), ARCH_Z)) * CFrame.Angles(0, 0, a),
                                            Vector3.new(PIL_W + (key and 2.2 or r(-0.3, 0.5)), arcLen, PIL_D + (key and 1.6 or r(-0.3, 0.4))),
                                            stoneColor(1.0), pick(STONE_MATS), f)
                                        end
                                        -- nervio interior del arco (molduras)
                                        for i = 0, NR - 1 do
                                            local a = math.pi * (i + 0.5) / NR
                                            local rr = R - PIL_W / 2 - 0.4
                                            part(CFrame.new(P(rr * math.cos(a), springY + rr * math.sin(a), ARCH_Z - PIL_D / 2 - 0.5)) * CFrame.Angles(0, 0, a),
                                            Vector3.new(1.6, math.pi * rr / NR * 1.15, 1.4), stoneColor(1.15), Enum.Material.Slate, f)
                                        end
                                        -- corona rota
                                        for _ = 1, 26 do
                                            local a = r(0.08, math.pi - 0.08)
                                            local rr = PIL_X + PIL_W / 2 + r(0.4, 2.8)
                                            part(CFrame.new(P(rr * math.cos(a), springY + rr * math.sin(a), ARCH_Z + r(-2, 2))) * CFrame.Angles(r(-0.2, 0.2), r(-0.2, 0.2), a + r(-0.4, 0.4)),
                                            Vector3.new(r(1.6, 3.8), r(1.4, 3.0), PIL_D * r(0.5, 0.95)), stoneColor(0.9), pick(STONE_MATS), f)
                                        end
                                        -- escombros al pie
                                        for _ = 1, 22 do
                                            part(CFrame.new(P(sideX(26), TOP_Y + r(0.3, 1.2), ARCH_Z + r(-14, 14))) * CFrame.Angles(r(0, 6), r(0, 6), r(0, 6)),
                                            Vector3.new(r(1, 4), r(0.8, 2.6), r(1, 3.6)), stoneColor(0.85), Enum.Material.Rock, f)
                                        end
                                    end
                                    
                                    -- =====================================================================
                                    --  PUERTAS (se abren hacia dentro)
                                    -- =====================================================================
                                    local doors = { parts = {}, cfs = {}, list = {} }
                                    
                                    local function buildDoors()
                                        local f = folder("Puertas")
                                        local W = PIL_X - PIL_W / 2
                                        local H = PIL_H - 0.6
                                        for _, side in ipairs({ -1, 1 }) do
                                            local d = { side = side, hinge = CFrame.new(P(side * W, TOP_Y, ARCH_Z)), locals = {}, idx = {} }
                                            local function add(p, lcf)
                                                table.insert(doors.parts, p)
                                                table.insert(d.locals, lcf)
                                                table.insert(d.idx, #doors.parts)
                                            end
                                            local nPl = 8
                                            for i = 1, nPl do
                                                local pw = W / nPl
                                                local lcf = CFrame.new(-side * (pw * (i - 0.5)), H / 2 + 0.1, 0)
                                                local v = r(34, 52)
                                                add(part(d.hinge * lcf, Vector3.new(pw * 0.98, H + r(-0.3, 0.1), 1.6 + r(-0.1, 0.1)),
                                                Color3.fromRGB(v, v * 0.82, v * 0.66), Enum.Material.WoodPlanks, f), lcf)
                                            end
                                            local cx = -side * W / 2
                                            for _, yb in ipairs({ 6, 22, 38, 54, 70 }) do
                                                local lcf = CFrame.new(cx, yb, 0)
                                                add(part(d.hinge * lcf, Vector3.new(W, 2.2, 2.2), Color3.fromRGB(26, 26, 28), Enum.Material.Metal, f), lcf)
                                                for k = 1, 5 do
                                                    local l2 = CFrame.new(-side * (W * (k - 0.5) / 5), yb, -1.2)
                                                    add(ball(d.hinge * l2, Vector3.new(0.9, 0.9, 0.9), Color3.fromRGB(60, 58, 55), Enum.Material.Metal, f), l2)
                                                end
                                            end
                                            local lv = CFrame.new(-side * (W - 0.6), H / 2, 0)
                                            add(part(d.hinge * lv, Vector3.new(1.2, H, 2.2), Color3.fromRGB(26, 26, 28), Enum.Material.Metal, f), lv)
                                            local lh = CFrame.new(0, H / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
                                            add(cyl(d.hinge * lh, H, 1.8, 1.8, Color3.fromRGB(26, 26, 28), Enum.Material.Metal, f), lh)
                                            -- aldabón
                                            local la = CFrame.new(-side * 1.9, 28, -1.4) * CFrame.Angles(0, math.pi / 2, 0)
                                            add(cyl(d.hinge * la, 0.5, 6, 6, Color3.fromRGB(70, 66, 60), Enum.Material.Metal, f), la)
                                            local lb = CFrame.new(-side * 1.9, 28, -1.45) * CFrame.Angles(0, math.pi / 2, 0)
                                            add(cyl(d.hinge * lb, 0.6, 3.6, 3.6, Color3.fromRGB(38, 31, 26), Enum.Material.WoodPlanks, f), lb)
                                            table.insert(doors.list, d)
                                        end
                                    end
                                    
                                    local function updateDoors(p)
                                        for _, d in ipairs(doors.list) do
                                            local rot = CFrame.Angles(0, d.side * math.rad(95) * p, 0)
                                            for j, lcf in ipairs(d.locals) do
                                                doors.cfs[d.idx[j]] = d.hinge * rot * lcf
                                            end
                                        end
                                        workspace:BulkMoveTo(doors.parts, doors.cfs)
                                    end
                                    
                                    -- =====================================================================
                                    --  SOL CEGADOR, LUCES Y RAYOS
                                    -- =====================================================================
                                    local glow, glowLight, rimLight, camLight
                                    local beams = {}
                                    
                                    local function buildGlow()
                                        local f = folder("Luz")
                                        glow = ball(CFrame.new(P(0, TOP_Y + PIL_H * 0.95, ARCH_Z + 62)), Vector3.new(80, 80, 80),
                                        Color3.fromRGB(255, 232, 184), Enum.Material.Neon, f)
                                        glow.CastShadow = false
                                        
                                        local lp = part(CFrame.new(P(0, TOP_Y + 50, ARCH_Z + 4)), Vector3.new(0.5, 0.5, 0.5), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, f)
                                        lp.Transparency = 1
                                        glowLight = Instance.new("PointLight")
                                        glowLight.Range = 60
                                        glowLight.Brightness = 3
                                        glowLight.Color = Color3.fromRGB(255, 214, 160)
                                        glowLight.Shadows = true
                                        glowLight.Parent = lp
                                        
                                        local lp2 = part(CFrame.new(P(0, TOP_Y + 100, ARCH_Z + 6)), Vector3.new(0.5, 0.5, 0.5), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, f)
                                        lp2.Transparency = 1
                                        local l2 = Instance.new("PointLight")
                                        l2.Range = 60; l2.Brightness = 2.5; l2.Color = Color3.fromRGB(255, 220, 170); l2.Parent = lp2
                                        
                                        rimLight = part(CFrame.new(), Vector3.new(0.5, 0.5, 0.5), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, f)
                                        rimLight.Transparency = 1
                                        local rl = Instance.new("PointLight")
                                        rl.Range = 30; rl.Brightness = 1.6; rl.Color = Color3.fromRGB(255, 205, 150); rl.Parent = rimLight
                                        
                                        camLight = part(CFrame.new(), Vector3.new(0.5, 0.5, 0.5), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, f)
                                        camLight.Transparency = 1
                                        local cl = Instance.new("PointLight")
                                        cl.Range = 34; cl.Brightness = 0.5; cl.Color = Color3.fromRGB(190, 200, 225); cl.Parent = camLight
                                        
                                        -- rayos de luz que atraviesan la puerta hacia la escalera
                                        for _ = 1, 12 do
                                            local pa = part(CFrame.new(P(r(-26, 26), TOP_Y + r(60, 110), ARCH_Z + r(40, 60))), Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, f)
                                            local pb = part(CFrame.new(P(r(-16, 16), TOP_Y + r(-6, 12), ARCH_Z - r(10, 50))), Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, f)
                                            pa.Transparency, pb.Transparency = 1, 1
                                            local a0, a1 = Instance.new("Attachment", pa), Instance.new("Attachment", pb)
                                            local b = Instance.new("Beam")
                                            b.Attachment0, b.Attachment1 = a0, a1
                                            b.Width0, b.Width1 = r(8, 16), r(18, 34)
                                            b.Texture = "rbxasset://textures/particles/smoke_main.dds"
                                            b.TextureMode = Enum.TextureMode.Stretch
                                            b.Color = ColorSequence.new(Color3.fromRGB(255, 226, 176))
                                            b.LightEmission = 1
                                            b.LightInfluence = 0
                                            b.FaceCamera = true
                                            b.Segments = 1
                                            b.Transparency = NumberSequence.new(0.93)
                                            b.Parent = pa
                                            table.insert(beams, { beam = b, base = r(0.9, 0.95) })
                                        end
                                    end
                                    
                                    -- =====================================================================
                                    --  ROCAS FLOTANTES, FRAGMENTOS, ESCOMBROS Y CADENAS
                                    -- =====================================================================
                                    local rocks, debris = {}, { parts = {}, base = {}, cfs = {} }
                                    local chains = {}
                                    
                                    local function buildRocks()
                                        local f = folder("RocasFlotantes")
                                        local defs = {
                                        -- x, y, z, tamaño
                                        { 28, 24, 26, 9 }, { 36, 10, 10, 6 }, { 30, 56, 62, 7 }, { -30, 32, 32, 8 }, { -40, 16, 20, 5.5 },
                                        { -44, 64, 68, 9 }, { 52, 72, 96, 10 }, { -56, 84, 104, 11 }, { 18, 70, 34, 4 }, { -20, 52, 46, 4.5 },
                                        { 12, 22, 46, 3 }, { -12, 44, 22, 3.2 }, { 40, 40, 50, 5 }, { -36, 50, 84, 6 },
                                        -- primer plano (como en la referencia: rocas enormes a los lados)
                                        { -22, 13, 18, 8.5 }, { 24, 17, 28, 9.5 }, { -27, 8, 44, 7 }, { 29, 30, 44, 7 },
                                        { -48, 36, 46, 10 }, { 50, 24, 38, 9 },
                                        }
                                        for _, d in ipairs(defs) do
                                            local m = boulder(P(d[1], d[2], d[3]), d[4], f, true)
                                            table.insert(rocks, { model = m, base = m:GetPivot(), ph = r(0, 6.28), sp = r(0.5, 1.2), amp = d[4] * 0.12 + 0.6 })
                                        end
                                        -- trozos de escalera / ruina flotando
                                        local chunks = {
                                        { -46, 40, 60, 2.2 }, { 44, 58, 70, 2.6 }, { -30, 22, 74, 2.0 },
                                        { 34, 32, 40, 1.8 }, { -52, 70, 40, 2.4 }, { 50, 12, 56, 2.2 },
                                        }
                                        for _, c in ipairs(chunks) do
                                            local m = ruinChunk(P(c[1], c[2], c[3]), c[4], f)
                                            table.insert(rocks, { model = m, base = m:GetPivot(), ph = r(0, 6.28), sp = r(0.5, 1.0), amp = 1.6 })
                                        end
                                        for i = 1, 140 do -- escombros pequeños flotando
                                            local s = r(0.25, 1.6)
                                            local p = part(CFrame.new(), Vector3.new(s * r(0.8, 1.6), s * r(0.6, 1.1), s * r(0.7, 1.4)),
                                            stoneColor(0.7), Enum.Material.Rock, f)
                                            p.CastShadow = false
                                            debris.parts[i] = p
                                            local px, py, pz
                                            repeat
                                            px, py, pz = r(-48, 48), r(2, 130), r(-6, 130)
                                            local floorY = math.min(pz / STEP_D + 1, TOP_Y) * STEP_H
                                            until not (math.abs(px) < 9 and pz > 0 and pz < 100 and py < floorY + 30)
                                            debris.base[i] = {
                                            pos = P(px, py, pz),
                                            ph = r(0, 6.28), sp = r(0.4, 1.4),
                                            rot = CFrame.Angles(r(0, 6), r(0, 6), r(0, 6)),
                                            }
                                        end
                                    end
                                    
                                    local function updateDebris(t)
                                        for i, b in ipairs(debris.base) do
                                            local o = Vector3.new(math.sin(t * 0.3 * b.sp + b.ph) * 2, math.sin(t * 0.22 * b.sp + b.ph * 1.7) * 2.6 + t * 0.15, math.cos(t * 0.26 * b.sp + b.ph) * 2)
                                            debris.cfs[i] = CFrame.new(b.pos + o) * b.rot * CFrame.Angles(t * 0.07 * b.sp, t * 0.05, 0)
                                        end
                                        workspace:BulkMoveTo(debris.parts, debris.cfs)
                                    end
                                    
                                    local function linkParts(cf, parent)
                                        local v = r(34, 56)
                                        local col = Color3.fromRGB(v, v * 0.92, v * 0.85)
                                        for _, sx in ipairs({ -0.62, 0.62 }) do
                                            part(cf * CFrame.new(sx, 0, 0), Vector3.new(0.34, 0.34, 2.3), col, Enum.Material.Metal, parent).CastShadow = false
                                        end
                                        for _, sz in ipairs({ -1.0, 1.0 }) do
                                            part(cf * CFrame.new(0, 0, sz), Vector3.new(1.58, 0.34, 0.34), col, Enum.Material.Metal, parent).CastShadow = false
                                        end
                                    end
                                    
                                    local function buildChain(a, b, sag, rockSize, parent)
                                        local m = Instance.new("Model")
                                        m.Name = "Cadena"
                                        m.Parent = parent
                                        local n = math.max(6, math.floor((b - a).Magnitude / 1.75))
                                        local function pt(t)
                                            return a:Lerp(b, t) - Vector3.new(0, sag * 4 * t * (1 - t), 0)
                                        end
                                        for i = 0, n - 1 do
                                            local p0, p1 = pt(i / n), pt((i + 1) / n)
                                            local mid = (p0 + p1) / 2
                                            local cf = CFrame.lookAt(mid, mid + (p1 - p0)) * CFrame.Angles(0, 0, (i % 2) * math.pi / 2)
                                            linkParts(cf, m)
                                        end
                                        -- anclaje en la piedra
                                        cyl(CFrame.new(a) * CFrame.Angles(0, math.pi / 2, 0), 1.4, 5, 5, Color3.fromRGB(40, 38, 36), Enum.Material.Metal, m)
                                        boulder(b - Vector3.new(0, rockSize * 0.6, 0), rockSize, m, true) -- peso
                                        table.insert(chains, { model = m, anchor = a, pivot = m:GetPivot(), ph = r(0, 6.28) })
                                    end
                                    
                                    local function buildChains()
                                        local f = folder("Cadenas")
                                        local zf = ARCH_Z - PIL_D / 2 - 1.5
                                        buildChain(P(PIL_X + 4, TOP_Y + PIL_H - 6, zf), P(46, TOP_Y + 52, ARCH_Z - 40), 10, 6.5, f)
                                        buildChain(P(-(PIL_X + 4), TOP_Y + PIL_H - 14, zf), P(-44, TOP_Y + 40, ARCH_Z - 36), 8, 7, f)
                                        buildChain(P(13, TOP_Y + PIL_H + 14, zf - 1.5), P(22, TOP_Y + 56, ARCH_Z - 26), 5, 3.4, f)
                                        buildChain(P(-13, TOP_Y + PIL_H + 14, zf - 1.5), P(-18, TOP_Y + 50, ARCH_Z - 24), 5, 3.0, f)
                                        -- cadenas largas extra que caen frente a las manos
                                        buildChain(P(PIL_X + PIL_W / 2 + 1, TOP_Y + PIL_H - 2, zf), P(40, TOP_Y + 22, ARCH_Z - 34), 7, 8, f)
                                        buildChain(P(-(PIL_X + PIL_W / 2 + 1), TOP_Y + PIL_H - 2, zf), P(-38, TOP_Y + 18, ARCH_Z - 30), 7, 7.5, f)
                                        buildChain(P(6, TOP_Y + PIL_H + 18, zf - 2), P(10, TOP_Y + 34, ARCH_Z - 30), 4, 4.2, f)
                                    end
                                    
                                    local function updateChains(t)
                                        for _, c in ipairs(chains) do
                                            local sw = CFrame.new(c.anchor)
                                            * CFrame.Angles(math.sin(t * 0.5 + c.ph) * 0.025, 0, math.sin(t * 0.37 + c.ph * 1.3) * 0.03)
                                            * CFrame.new(-c.anchor)
                                            c.model:PivotTo(sw * c.pivot)
                                        end
                                    end
                                    
                                    -- =====================================================================
                                    --  MANOS COLOSALES CON GARRAS
                                    -- =====================================================================
                                    local function buildHand(m, parent)
                                        local h = { m = m, parts = {}, cfs = {}, static = {}, fingers = {} }
                                        local skin = Color3.fromRGB(152, 142, 130)
                                        local wrapC = Color3.fromRGB(178, 170, 154)
                                        local bone = Color3.fromRGB(38, 34, 30)
                                        local SKIN = Enum.Material.Limestone
                                        
                                        local function addP(p) table.insert(h.parts, p); return #h.parts end
                                        local function addStatic(p, lcf) h.static[#h.static + 1] = { i = addP(p), cf = lcf } end
                                        
                                        addStatic(cyl(CFrame.new(), 26 * m, 4.8 * m, 4.8 * m, skin, SKIN, parent), CFrame.new(-13 * m, 0, 0))
                                        for k = 1, 4 do
                                            addStatic(cyl(CFrame.new(), 1.5 * m, 5.3 * m, 5.3 * m, wrapC, Enum.Material.Fabric, parent), CFrame.new(-(1.5 + k * 1.9) * m, 0, 0))
                                        end
                                        addStatic(ball(CFrame.new(), Vector3.new(9 * m, 3.0 * m, 8.4 * m), skin, SKIN, parent), CFrame.new(4 * m, 0, 0))
                                        for _, zz in ipairs({ 3.0, 1.0, -1.0, -2.9 }) do
                                            addStatic(cyl(CFrame.new(), 6 * m, 0.6 * m, 0.6 * m, Color3.fromRGB(128, 118, 106), SKIN, parent), CFrame.new(4.4 * m, 1.45 * m, zz * m))
                                            addStatic(ball(CFrame.new(), Vector3.new(2.1 * m, 2.1 * m, 2.1 * m), skin, SKIN, parent), CFrame.new(7.8 * m, 0, zz * m))
                                        end
                                        addStatic(ball(CFrame.new(), Vector3.new(4.4 * m, 3 * m, 3.8 * m), skin, SKIN, parent), CFrame.new(2 * m, -0.3 * m, 4.2 * m))
                                        
                                        -- dedos
                                        local defs = {
                                        { rx = 7.6, y = 0, z = 3.0, len = 7.6, d = 1.7, yaw = -0.12 },
                                        { rx = 7.6, y = 0, z = 1.0, len = 8.6, d = 1.8, yaw = -0.04 },
                                        { rx = 7.6, y = 0, z = -1.0, len = 8.0, d = 1.65, yaw = 0.05 },
                                        { rx = 7.6, y = 0, z = -2.9, len = 6.2, d = 1.4, yaw = 0.16 },
                                        { rx = 2.0, y = -0.2, z = 4.2, len = 6.4, d = 2.0, yaw = -0.85, thumb = true },
                                        }
                                        local props = { 0.45, 0.33, 0.30 }
                                        for fi, df in ipairs(defs) do
                                            local F = { rootCF = CFrame.new(df.rx * m, df.y * m, df.z * m), yaw = df.yaw, lens = {}, nodes = {}, thumb = df.thumb, ph = fi * 0.9 }
                                            for s = 1, 3 do
                                                local len = df.len * props[s] * m
                                                local dd = df.d * m * (1 - 0.12 * (s - 1))
                                                F.lens[s] = len
                                                table.insert(F.nodes, { kind = "joint", s = s, i = addP(ball(CFrame.new(), Vector3.new(dd * 1.1, dd * 1.1, dd * 1.1), skin, SKIN, parent)) })
                                                table.insert(F.nodes, { kind = "seg", s = s, i = addP(cyl(CFrame.new(), len * 1.05, dd, dd, skin, SKIN, parent)) })
                                                for _, off in ipairs({ 0.3, 0.72 }) do
                                                    table.insert(F.nodes, { kind = "ring", s = s, off = len * off, i = addP(cyl(CFrame.new(), 0.5 * m, dd * 1.13, dd * 1.13, wrapC, Enum.Material.Fabric, parent)) })
                                                end
                                            end
                                            local dd = df.d * m * 0.76
                                            local cl = { 0.95, 0.75, 0.5 }
                                            for k = 1, 3 do
                                                local cd = dd * (1.0 - 0.3 * (k - 1))
                                                table.insert(F.nodes, { kind = "claw", k = k, len = cl[k] * m * 1.3, i = addP(cyl(CFrame.new(), cl[k] * m * 1.3, cd, cd, bone, Enum.Material.SmoothPlastic, parent)) })
                                            end
                                            table.insert(h.fingers, F)
                                        end
                                        return h
                                    end
                                    
                                    local function updateHand(h, handCF, clench, t)
                                        for _, s in ipairs(h.static) do h.cfs[s.i] = handCF * s.cf end
                                        local base = { 0.14, 0.38, 0.30 }
                                        local add = { 0.5, 0.45, 0.32 }
                                        for fi, F in ipairs(h.fingers) do
                                            local mul = F.thumb and 0.7 or 1
                                            local cf = handCF * F.rootCF * CFrame.Angles(0, F.yaw, 0)
                                            local frames = {}
                                            for s = 1, 3 do
                                                local th = (base[s] + math.sin(t * 0.55 + F.ph) * 0.07 + add[s] * clench) * mul
                                                cf = cf * CFrame.Angles(0, 0, -th)
                                                frames[s] = cf
                                                cf = cf * CFrame.new(F.lens[s], 0, 0)
                                            end
                                            local tip = cf
                                            local cc = tip
                                            local clawFrames = {}
                                            for k = 1, 3 do
                                                cc = cc * CFrame.Angles(0, 0, -0.22)
                                                clawFrames[k] = cc
                                                cc = cc * CFrame.new(0.95 * h.m * 1.3 * (k == 1 and 1 or (k == 2 and 0.79 or 0.53)), 0, 0)
                                            end
                                            for _, n in ipairs(F.nodes) do
                                                if n.kind == "joint" then
                                                    h.cfs[n.i] = frames[n.s]
                                                elseif n.kind == "seg" then
                                                    h.cfs[n.i] = frames[n.s] * CFrame.new(F.lens[n.s] / 2, 0, 0)
                                                elseif n.kind == "ring" then
                                                    h.cfs[n.i] = frames[n.s] * CFrame.new(n.off, 0, 0)
                                                else
                                                    h.cfs[n.i] = clawFrames[n.k] * CFrame.new(n.len / 2 - 0.1, 0, 0)
                                                end
                                            end
                                        end
                                        workspace:BulkMoveTo(h.parts, h.cfs)
                                    end
                                    
                                    local handL, handR -- L = izquierda de la pantalla (+X), R = derecha (-X)
                                    local function buildHands()
                                        local f = folder("Manos")
                                        handL = buildHand(1.45, f)
                                        handR = buildHand(1.25, f)
                                    end
                                    
                                    local function handFrames(t)
                                        -- las manos se acercan despacio hacia el encapuchado
                                        local yL = TOP_Y + 42 - 0.22 * t + math.sin(t * 0.3) * 1.2
                                        local posL = P(30 - 0.55 * t, yL, ARCH_Z - 36 + 0.15 * t)
                                        local cfL = CFrame.new(posL) * CFrame.Angles(0, 0, math.rad(32)) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, math.pi, 0)
                                        local yR = TOP_Y + 28 - 0.18 * t + math.sin(t * 0.27 + 1) * 1.2
                                        local posR = P(-31 + 0.5 * t, yR, ARCH_Z - 32 + 0.15 * t)
                                        local cfR = CFrame.new(posR) * CFrame.Angles(0, 0, math.rad(-28)) * CFrame.Angles(math.rad(90), 0, 0)
                                        return cfL, cfR
                                    end
                                    
                                    -- =====================================================================
                                    --  EL ENCAPUCHADO
                                    -- =====================================================================
                                    local Fig = { parts = {}, cfs = {}, upd = {} }
                                    local FAB = Enum.Material.Fabric
                                    
                                    local function fpart(p)
                                        table.insert(Fig.parts, p)
                                        return #Fig.parts
                                    end
                                    
                                    local function addStrip(rootFn, lens, width, color, flare, ampl, wind, phase, parent)
                                        local idxs = {}
                                        local nseg = #lens
                                        for s = 1, nseg do
                                            idxs[s] = fpart(part(CFrame.new(), Vector3.new(width * (1 + 0.12 * s), lens[s] * 1.06, 0.06), color, FAB, parent))
                                        end
                                        table.insert(Fig.upd, function(t, root)
                                            local cf = rootFn(root)
                                            local gust = 0.65 + 0.35 * math.sin(t * 0.8 + phase) + 0.25 * math.noise(t * 0.7, phase)
                                            for s = 1, nseg do
                                                local ang = (s == 1 and flare or 0.03)
                                                + math.sin(t * (1.7 + 0.2 * s) + phase + s * 0.8) * ampl * (0.4 + 0.3 * s)
                                                + wind * gust * (0.3 + 0.25 * s)
                                                cf = cf * CFrame.Angles(ang, 0, 0)
                                                Fig.cfs[idxs[s]] = cf * CFrame.new(0, -lens[s] / 2, 0)
                                                cf = cf * CFrame.new(0, -lens[s], 0)
                                            end
                                        end)
                                    end
                                    
                                    local function buildFigure()
                                        local f = folder("Encapuchado")
                                        -- 1) capa: 14 anillos elípticos que se mecen (más en el dobladillo)
                                        for j = 0, 13 do
                                            local y = 0.45 + j * 0.30
                                            local hf = 1 - y / 4.4
                                            local rx
                                            if y < 3.0 then
                                                rx = 1.05 + 0.95 * ((3.0 - y) / 3.0) ^ 1.6
                                            else
                                                rx = 1.05 + 0.38 * ((y - 3.0) / 1.4) ^ 1.4
                                            end
                                            local rz = rx * 0.64
                                            local v = 14 + (j % 3) * 2
                                            local idx = fpart(cyl(CFrame.new(), 0.62, rx * 2, rz * 2, Color3.fromRGB(v, v - 1, v - 2), FAB, f))
                                            local ph = j * 0.55
                                            table.insert(Fig.upd, function(t, root, wph)
                                                local ox = math.sin(t * 0.9 + ph) * 0.05 * hf + math.sin(wph) * 0.03
                                                local oz = -0.16 * hf * hf + math.sin(t * 1.7 + ph * 1.3) * 0.05 * hf
                                                Fig.cfs[idx] = root * CFrame.new(ox, y, oz) * CFrame.Angles(0, math.sin(t * 0.6 + ph) * 0.03 * hf, math.pi / 2)
                                            end)
                                        end
                                        -- 2) hombros
                                        local iSh = fpart(ball(CFrame.new(), Vector3.new(3.1, 1.6, 2.0), Color3.fromRGB(18, 17, 16), FAB, f))
                                        table.insert(Fig.upd, function(t, root, wph)
                                            Fig.cfs[iSh] = root * CFrame.new(0, 4.3 + math.sin(t * 1.1) * 0.015, 0) * CFrame.Angles(0, 0, math.sin(wph) * 0.03)
                                        end)
                                        -- 3) capucha: cráneo, punta trasera y vuelo
                                        local iHood = fpart(ball(CFrame.new(), Vector3.new(1.95, 2.15, 2.05), Color3.fromRGB(14, 13, 12), FAB, f))
                                        local iPeak = fpart(ball(CFrame.new(), Vector3.new(1.15, 1.6, 1.5), Color3.fromRGB(12, 11, 10), FAB, f))
                                        local iNeck = fpart(ball(CFrame.new(), Vector3.new(2.3, 1.1, 1.8), Color3.fromRGB(16, 15, 14), FAB, f))
                                        table.insert(Fig.upd, function(t, root, wph)
                                            local yaw = math.sin(t * 0.45) * 0.09           -- mira de lado a lado
                                            local pitch = math.sin(t * 0.9) * 0.025 - 0.04
                                            local lag = math.sin(wph - 0.7) * 0.09
                                            Fig.cfs[iHood] = root * CFrame.new(math.sin(t * 0.45) * 0.03, 5.2 + math.abs(math.sin(wph)) * 0.02, 0.05) * CFrame.Angles(pitch, yaw, math.sin(wph) * 0.03)
                                            Fig.cfs[iPeak] = root * CFrame.new(math.sin(t * 0.45) * 0.03, 5.75, -0.38 - lag) * CFrame.Angles(pitch - 0.35, yaw, 0)
                                            Fig.cfs[iNeck] = root * CFrame.new(0, 4.75, 0.02) * CFrame.Angles(0, yaw * 0.6, 0)
                                        end)
                                        -- tiras de tela que caen de la capucha (animación de la capucha)
                                        for k = -2, 2 do
                                            local phi = math.rad(k * 32)
                                            addStrip(function(root)
                                                return root * CFrame.new(math.sin(phi) * 0.9, 4.95, -math.cos(phi) * 0.8) * CFrame.Angles(0, math.pi - phi, 0)
                                            end, { 0.5, 0.48, 0.42 }, 0.42, Color3.fromRGB(13, 12, 11), -0.20, 0.13, -0.45, 1.3 + k * 0.5, f)
                                        end
                                        -- 4) capa trasera: 9 tiras de 4 segmentos que ondean
                                        for k = -4, 4 do
                                            local phi = math.rad(k * 19)
                                            addStrip(function(root)
                                                return root * CFrame.new(math.sin(phi) * 1.32, 4.2, -math.cos(phi) * 0.93) * CFrame.Angles(0, math.pi - phi, 0)
                                            end, { 0.9, 0.9, 0.85, 0.8 }, 0.72, Color3.fromRGB(15 + (k % 2) * 2, 14, 13), -0.08, 0.08, -0.30, k * 0.9, f)
                                        end
                                        -- 5) jirones rasgados del dobladillo (alrededor, ondeando fuerte)
                                        for k = 0, 33 do
                                            local phi = (k / 34) * math.pi * 2 + r(-0.1, 0.1)
                                            local lens = { r(0.2, 0.4), r(0.18, 0.36), r(0.16, 0.32) }
                                            local rx, rz = 1.98, 1.26
                                            addStrip(function(root)
                                                return root * CFrame.new(math.sin(phi) * rx, 0.62, -math.cos(phi) * rz) * CFrame.Angles(0, math.pi - phi, 0)
                                            end, lens, r(0.4, 0.75), Color3.fromRGB(12, 11, 10), -0.10, 0.22, -0.55 * (1 + 0.5 * -math.cos(phi)), r(0, 6.28), f)
                                        end
                                        -- 5b) botas que asoman bajo la capa y pisan alternadas
                                        for o = 0, 1 do
                                            local iFoot = fpart(part(CFrame.new(), Vector3.new(0.85, 0.5, 1.5), Color3.fromRGB(10, 9, 8), Enum.Material.Leather, f))
                                            table.insert(Fig.upd, function(t, root, wph)
                                                local s = (wph / math.pi + o) % 2
                                                local fz, lift
                                                if s < 1 then
                                                    fz, lift = lerp(-0.7, 1.1, smooth(s)), math.sin(math.pi * s) * 0.9
                                                else
                                                    fz, lift = lerp(1.1, -0.7, smooth(s - 1)), 0
                                                end
                                                Fig.cfs[iFoot] = root * CFrame.new(o == 0 and -0.6 or 0.6, 0.22 + lift, fz) * CFrame.Angles(-lift * 0.5, 0, 0)
                                            end)
                                        end
                                        -- 6) brazo derecho (derecha de la pantalla = -X) con balanceo al caminar
                                        local iUp = fpart(cyl(CFrame.new(), 1.55, 0.95, 0.95, Color3.fromRGB(17, 16, 15), FAB, f))
                                        local iFo = fpart(cyl(CFrame.new(), 1.5, 0.85, 0.85, Color3.fromRGB(15, 14, 13), FAB, f))
                                        local iPalm = fpart(ball(CFrame.new(), Vector3.new(0.6, 0.78, 0.4), Color3.fromRGB(165, 150, 132), Enum.Material.SmoothPlastic, f))
                                        local iFing = {}
                                        for i = 1, 4 do
                                            iFing[i] = fpart(cyl(CFrame.new(), 0.5, 0.13, 0.13, Color3.fromRGB(160, 145, 128), Enum.Material.SmoothPlastic, f))
                                        end
                                        table.insert(Fig.upd, function(t, root, wph)
                                            local sw = math.sin(wph) * 0.35
                                            local sh = root * CFrame.new(-1.55, 4.05, 0.05) * CFrame.Angles(sw, 0, 0.12)
                                            Fig.cfs[iUp] = sh * CFrame.new(0, -0.8, 0) * CFrame.Angles(0, 0, math.pi / 2)
                                            local el = sh * CFrame.new(0, -1.6, 0) * CFrame.Angles(-0.35 - sw * 0.3, 0, 0)
                                            Fig.cfs[iFo] = el * CFrame.new(0, -0.75, 0) * CFrame.Angles(0, 0, math.pi / 2)
                                            local hand = el * CFrame.new(0, -1.55, 0)
                                            Fig.cfs[iPalm] = hand * CFrame.new(0, -0.3, 0)
                                            for i = 1, 4 do
                                                local curl = 0.4 + 0.15 * math.sin(t * 1.3 + i) + 0.2 * i * 0.2
                                                Fig.cfs[iFing[i]] = hand * CFrame.new(-0.2 + i * 0.13, -0.62, 0.06) * CFrame.Angles(curl, 0, 0) * CFrame.new(0, -0.2, 0) * CFrame.Angles(0, 0, math.pi / 2)
                                            end
                                        end)
                                        -- mangas rasgadas
                                        for k = 1, 3 do
                                            addStrip(function(root)
                                                return root * CFrame.new(-1.9 + k * 0.17, 2.55, 0.05) * CFrame.Angles(0, math.pi * 0.5, 0)
                                            end, { 0.35, 0.3 }, 0.25, Color3.fromRGB(13, 12, 11), -0.1, 0.2, -0.3, k * 1.7, f)
                                        end
                                    end
                                    
                                    -- Estandartes rotos colgando de los pilares del arco, ondeando con el viento
                                    local function buildBanners()
                                        local f = folder("Estandartes")
                                        local bz = ARCH_Z - PIL_D / 2 - 2.6
                                        for _, side in ipairs({ -1, 1 }) do
                                            for k = 1, 3 do
                                                local bx = side * PIL_X + (k - 2) * 3.2
                                                local top = TOP_Y + PIL_H - 3 - (k % 2) * 6
                                                local lens = {}
                                                for s = 1, rng:NextInteger(4, 6) do lens[s] = r(3.6, 5.2) end
                                                local v = r(24, 40)
                                                addStrip(function() return CFrame.new(P(bx, top, bz)) end,
                                                    lens, 2.6, Color3.fromRGB(v, v - 2, v - 5), -0.03, 0.05, 0.12, r(0, 6.28), f)
                                                end
                                            end
                                        end
                                        
                                        local function figureRoot(t)
                                            local z = FIG_Z0 + 1.75 * (t - 1.5 * (1 - math.exp(-t / 1.5)))
                                            local phase = z / STEP_D
                                            local i = math.floor(phase)
                                            local fr = phase - i
                                            local y = (i + 1 + smooth((fr - 0.25) / 0.5)) * STEP_H + math.abs(math.sin(math.pi * phase)) * 0.08
                                            local root = CFrame.new(P(math.sin(t * 0.4) * 0.08, y, z)) * CFrame.Angles(0.12, 0, math.sin(math.pi * phase) * 0.03)
                                            return root, z, y, math.pi * phase
                                        end
                                        
                                        -- =====================================================================
                                        --  NUBES VOLUMÉTRICAS, POLVO, CENIZA Y HUMO DE LAS PUERTAS
                                        -- =====================================================================
                                        local doorDust, footDust, footPart
                                        
                                        local function cloud(pos, size, color, rate, parent)
                                            local p = part(CFrame.new(pos), Vector3.new(size * 0.9, size * 0.5, size * 0.9), color, Enum.Material.SmoothPlastic, parent)
                                            p.Transparency = 1
                                            p.CastShadow = false
                                            local e = Instance.new("ParticleEmitter")
                                            e.Texture = "rbxasset://textures/particles/smoke_main.dds"
                                            e.Color = ColorSequence.new(color)
                                            e.LightEmission = 0.05
                                            e.LightInfluence = 0.6
                                            e.Size = NumberSequence.new({ NSK(0, size * 0.7), NSK(1, math.min(100, size * 1.1)) })
                                            e.Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.2, 0.5), NSK(0.75, 0.55), NSK(1, 1) })
                                            e.Lifetime = NumberRange.new(24, 34)
                                            e.Rate = rate
                                            e.Speed = NumberRange.new(0.2, 1.2)
                                            e.SpreadAngle = Vector2.new(180, 180)
                                            e.Rotation = NumberRange.new(0, 360)
                                            e.RotSpeed = NumberRange.new(-3, 3)
                                            e.Shape = Enum.ParticleEmitterShape.Box
                                            e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
                                            e.Parent = p
                                            e:Emit(math.floor(rate * 28))
                                            return p
                                        end
                                        
                                        local function buildSky()
                                            local f = folder("Cielo")
                                            local function g(v) return Color3.fromRGB(v, v - 2, v - 5) end
                                            for i = 0, 6 do -- bancos de niebla bajos
                                                for _, sx in ipairs({ -1, 1 }) do
                                                    cloud(P(sx * r(38, 52), r(-14, 8), i * 22 + r(-6, 6)), r(60, 85), g(r(120, 150)), 1.2, f)
                                                end
                                            end
                                            for i = 0, 5 do -- niebla alta pegada a los lados de la escalera (como la referencia)
                                                for _, sx in ipairs({ -1, 1 }) do
                                                    cloud(P(sx * r(26, 36), r(2, 20), 6 + i * 18 + r(-4, 4)), r(40, 58), g(r(150, 175)), 1.3, f)
                                                end
                                            end
                                            for i = 0, 6 do -- masas medias
                                                cloud(P(r(-60, 60), r(30, 80), 20 + i * 15 + r(-5, 5)), r(55, 80), g(r(105, 140)), 1.0, f)
                                            end
                                            for i = 0, 5 do -- masa oscura superior
                                                cloud(P(r(-70, 70), r(140, 185), 50 + i * 18), r(80, 95), g(r(55, 80)), 1.0, f)
                                            end
                                            for i = 0, 8 do -- nubes cálidas iluminadas junto al sol
                                                cloud(P(r(-65, 65), r(55, 125), ARCH_Z + 30 + r(0, 35)), r(45, 70), Color3.fromRGB(r(215, 238), r(198, 218), r(170, 192)), 1.2, f)
                                            end
                                            for i = 0, 3 do -- niebla bajo la escalera
                                                cloud(P(r(-12, 12), -12 + r(0, 4), 15 + i * 28), 85, g(r(135, 160)), 1.4, f)
                                            end
                                            
                                            -- polvo flotando
                                            local dp = part(CFrame.new(P(0, 40, 70)), Vector3.new(90, 70, 170), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, f)
                                            dp.Transparency = 1
                                            dp.CastShadow = false
                                            local e = Instance.new("ParticleEmitter")
                                            e.Texture = "rbxasset://textures/particles/smoke_main.dds"
                                            e.Color = ColorSequence.new(Color3.fromRGB(196, 180, 158))
                                            e.LightEmission = 0.3
                                            e.Size = NumberSequence.new({ NSK(0, 0.25), NSK(1, 0.5) })
                                            e.Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.2, 0.5), NSK(0.8, 0.55), NSK(1, 1) })
                                            e.Lifetime = NumberRange.new(14, 22)
                                            e.Rate = 80
                                            e.Speed = NumberRange.new(0.5, 2)
                                            e.Acceleration = Vector3.new(0.3, 0.1, -0.8)
                                            e.SpreadAngle = Vector2.new(180, 180)
                                            e.Shape = Enum.ParticleEmitterShape.Box
                                            e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
                                            e.Parent = dp
                                            e:Emit(900)
                                            
                                            -- ceniza / fragmentos negros flotando (como los de la referencia)
                                            local ap = part(CFrame.new(P(0, 34, 60)), Vector3.new(100, 64, 150), Color3.new(0, 0, 0), Enum.Material.SmoothPlastic, f)
                                            ap.Transparency = 1
                                            ap.CastShadow = false
                                            local ae = Instance.new("ParticleEmitter")
                                            ae.Texture = "rbxasset://textures/particles/smoke_main.dds"
                                            ae.Color = ColorSequence.new(Color3.fromRGB(18, 16, 14))
                                            ae.LightEmission = 0
                                            ae.LightInfluence = 1
                                            ae.Size = NumberSequence.new({ NSK(0, 0.18), NSK(0.5, 0.4), NSK(1, 0.15) })
                                            ae.Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.15, 0.1), NSK(0.85, 0.15), NSK(1, 1) })
                                            ae.Lifetime = NumberRange.new(12, 20)
                                            ae.Rate = 90
                                            ae.Speed = NumberRange.new(0.4, 1.8)
                                            ae.Acceleration = Vector3.new(0.2, 0.35, -0.5)
                                            ae.SpreadAngle = Vector2.new(180, 180)
                                            ae.Rotation = NumberRange.new(0, 360)
                                            ae.RotSpeed = NumberRange.new(-60, 60)
                                            ae.Shape = Enum.ParticleEmitterShape.Box
                                            ae.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
                                            ae.Parent = ap
                                            ae:Emit(500)
                                            
                                            -- humo y escombros que sueltan las puertas al abrirse
                                            local dd = part(CFrame.new(P(0, TOP_Y + 3, ARCH_Z - 6)), Vector3.new(24, 2, 6), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, f)
                                            dd.Transparency = 1
                                            dd.CastShadow = false
                                            doorDust = Instance.new("ParticleEmitter")
                                            doorDust.Texture = "rbxasset://textures/particles/smoke_main.dds"
                                            doorDust.Color = ColorSequence.new(Color3.fromRGB(122, 112, 100))
                                            doorDust.Size = NumberSequence.new({ NSK(0, 4), NSK(1, 12) })
                                            doorDust.Transparency = NumberSequence.new({ NSK(0, 0.4), NSK(0.5, 0.65), NSK(1, 1) })
                                            doorDust.Lifetime = NumberRange.new(4, 7)
                                            doorDust.Rate = 0
                                            doorDust.Speed = NumberRange.new(8, 20)
                                            doorDust.EmissionDirection = Enum.NormalId.Front
                                            doorDust.SpreadAngle = Vector2.new(40, 25)
                                            doorDust.Acceleration = Vector3.new(0, 1.5, 0)
                                            doorDust.Drag = 1.2
                                            doorDust.Rotation = NumberRange.new(0, 360)
                                            doorDust.LightInfluence = 0.5
                                            doorDust.Parent = dd
                                            
                                            -- polvo que se levanta en cada pisada
                                            footPart = part(CFrame.new(P(0, 5, FIG_Z0)), Vector3.new(1.6, 0.2, 1.6), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, f)
                                            footPart.Transparency = 1
                                            footPart.CastShadow = false
                                            footDust = Instance.new("ParticleEmitter")
                                            footDust.Texture = "rbxasset://textures/particles/smoke_main.dds"
                                            footDust.Color = ColorSequence.new(Color3.fromRGB(150, 140, 126))
                                            footDust.Size = NumberSequence.new({ NSK(0, 0.5), NSK(1, 1.8) })
                                            footDust.Transparency = NumberSequence.new({ NSK(0, 0.55), NSK(1, 1) })
                                            footDust.Lifetime = NumberRange.new(1.2, 2.2)
                                            footDust.Rate = 0
                                            footDust.Speed = NumberRange.new(0.8, 2.6)
                                            footDust.EmissionDirection = Enum.NormalId.Top
                                            footDust.SpreadAngle = Vector2.new(70, 70)
                                            footDust.Acceleration = Vector3.new(0, 0.6, 0)
                                            footDust.Drag = 1.5
                                            footDust.Rotation = NumberRange.new(0, 360)
                                            footDust.LightInfluence = 0.7
                                            footDust.Parent = footPart
                                        end
                                        
                                        -- =====================================================================
                                        --  CUERVOS (siluetas que dan vueltas alrededor del arco)
                                        -- =====================================================================
                                        local crows = { parts = {}, cfs = {}, list = {} }
                                        
                                        local function buildCrows()
                                            local f = folder("Cuervos")
                                            local function cp(size)
                                                local p = part(CFrame.new(), size, Color3.fromRGB(8, 8, 8), Enum.Material.SmoothPlastic, f)
                                                p.CastShadow = false
                                                table.insert(crows.parts, p)
                                                return #crows.parts
                                            end
                                            for _ = 1, 16 do
                                                table.insert(crows.list, {
                                                body = cp(Vector3.new(0.35, 0.3, 1.0)),
                                                wl = cp(Vector3.new(1.5, 0.06, 0.65)),
                                                wr = cp(Vector3.new(1.5, 0.06, 0.65)),
                                                cy = TOP_Y + r(50, 120), R = r(46, 85),
                                                sp = r(0.10, 0.2) * (rng:NextInteger(0, 1) * 2 - 1),
                                                ph = r(0, 6.28), fl = r(7, 11),
                                                })
                                            end
                                        end
                                        
                                        local function updateCrows(t)
                                            for _, c in ipairs(crows.list) do
                                                local a = t * c.sp + c.ph
                                                local pos = P(math.cos(a) * c.R, c.cy + math.sin(t * 0.4 + c.ph) * 3, ARCH_Z + 10 + math.sin(a) * c.R)
                                                local dir = Vector3.new(-math.sin(a), 0.05, math.cos(a)) * (c.sp > 0 and 1 or -1)
                                                local cf = CFrame.lookAt(pos, pos + dir)
                                                local flap = math.sin(t * c.fl + c.ph) * 0.7
                                                crows.cfs[c.body] = cf
                                                crows.cfs[c.wl] = cf * CFrame.Angles(0, 0, flap) * CFrame.new(-0.85, 0, 0)
                                                crows.cfs[c.wr] = cf * CFrame.Angles(0, 0, -flap) * CFrame.new(0.85, 0, 0)
                                            end
                                            workspace:BulkMoveTo(crows.parts, crows.cfs)
                                        end
                                        
                                        -- =====================================================================
                                        --  CONTROL, LIMPIEZA Y BUCLE PRINCIPAL
                                        -- =====================================================================
                                        local BIND = "IntroCinematicaRender"
                                        local finished, running = false, false
                                        local controls, hrp, music, charConn, stepSnd, windSnd, rumbleSnd
                                        local startClock = 0
                                        local lastStep = -1
                                        
                                        local function lockPlayer()
                                            pcall(function()
                                                controls = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")):GetControls()
                                                controls:Disable()
                                            end)
                                            local char = player.Character
                                            hrp = char and char:FindFirstChild("HumanoidRootPart")
                                            if hrp then hrp.Anchored = true end
                                            charConn = player.CharacterAdded:Connect(function(c)
                                                local h = c:WaitForChild("HumanoidRootPart", 5)
                                                if h and not finished then
                                                    hrp = h
                                                    h.Anchored = true
                                                end
                                            end)
                                            for _, ct in ipairs(Enum.CoreGuiType:GetEnumItems()) do
                                                pcall(function()
                                                    saved.core[ct] = StarterGui:GetCoreGuiEnabled(ct)
                                                    StarterGui:SetCoreGuiEnabled(ct, false)
                                                end)
                                            end
                                            local pg = player:WaitForChild("PlayerGui")
                                            for _, g in ipairs(pg:GetChildren()) do
                                                if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "IntroCinematicaGui" then
                                                    table.insert(saved.guis, g)
                                                    g.Enabled = false
                                                end
                                            end
                                        end
                                        
                                        local function unlockPlayer()
                                            if hrp and hrp.Parent then hrp.Anchored = false end
                                            pcall(function() if controls then controls:Enable() end end)
                                                for ct, v in pairs(saved.core) do
                                                    pcall(function() StarterGui:SetCoreGuiEnabled(ct, v) end)
                                                    end
                                                        for _, g in ipairs(saved.guis) do
                                                            if g and g.Parent then g.Enabled = true end
                                                        end
                                                    end
                                                    
                                                    local function finish()
                                                        if finished then return end
                                                        finished = true
                                                        pcall(function() RunService:UnbindFromRenderStep(BIND) end)
                                                            if whiteF then whiteF.BackgroundTransparency = 0 end
                                                            if blackF then blackF.BackgroundTransparency = 1 end
                                                            if world then world:Destroy() end
                                                            restoreLighting()
                                                            if charConn then charConn:Disconnect() end
                                                            local cam = getCam()
                                                            cam.CameraType = Enum.CameraType.Custom
                                                            cam.FieldOfView = 70
                                                            local char = player.Character
                                                            local hum = char and char:FindFirstChildOfClass("Humanoid")
                                                            if hum then cam.CameraSubject = hum end
                                                            unlockPlayer()
                                                            for _, s in ipairs({ music, stepSnd, windSnd, rumbleSnd }) do
                                                                if s then s:Destroy() end
                                                            end
                                                            player:SetAttribute("IntroTerminada", true)
                                                            if gui then
                                                                if phraseL then phraseL.TextTransparency = 1; phraseL.TextStrokeTransparency = 1 end
                                                                if skipB then skipB.Visible = false end
                                                                local tw = TweenService:Create(whiteF, TweenInfo.new(1.6, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 })
                                                                tw:Play()
                                                                tw.Completed:Connect(function() gui:Destroy() end)
                                                                end
                                                                end
                                                                    
                                                                    local dustFired = false
                                                                    
                                                                    local function update(t)
                                                                        local doorP = ease((t - T_OPEN0) / (T_OPEN1 - T_OPEN0))
                                                                        
                                                                        -- Figura
                                                                        local root, zf, yf, wph = figureRoot(t)
                                                                        for _, u in ipairs(Fig.upd) do u(t, root, wph) end
                                                                        workspace:BulkMoveTo(Fig.parts, Fig.cfs)
                                                                        
                                                                        -- polvo y sonido en cada pisada + cuervos
                                                                        footPart.CFrame = CFrame.new(root.Position + Vector3.new(0, 0.1, 0.8))
                                                                        local stepIdx = math.floor(wph / math.pi)
                                                                        if stepIdx ~= lastStep then
                                                                            lastStep = stepIdx
                                                                            footDust:Emit(7)
                                                                            if stepSnd then
                                                                                stepSnd.PlaybackSpeed = r(0.85, 1.1)
                                                                                stepSnd:Play()
                                                                            end
                                                                        end
                                                                        updateCrows(t)
                                                                        
                                                                        -- Manos (empiezan abiertas y se van cerrando)
                                                                        local cfL, cfR = handFrames(t)
                                                                        local clench = smooth((t - 10) / 24) * 0.7 + doorP * 0.25
                                                                        updateHand(handL, cfL, clench, t)
                                                                        updateHand(handR, cfR, clench * 0.95, t + 2)
                                                                        
                                                                        -- Puertas, cadenas, rocas, escombros
                                                                        updateDoors(doorP)
                                                                        updateChains(t)
                                                                        for _, k in ipairs(rocks) do
                                                                            local o = Vector3.new(math.sin(t * 0.31 + k.ph) * k.amp, math.sin(t * 0.23 + k.ph * 1.7) * k.amp * 1.4 + t * 0.08, math.cos(t * 0.27 + k.ph * 0.6) * k.amp)
                                                                            k.model:PivotTo(CFrame.new(o) * k.base * CFrame.Angles(t * 0.012 * k.sp, t * 0.02 * k.sp, t * 0.01))
                                                                        end
                                                                        updateDebris(t)
                                                                        
                                                                        -- Polvo al abrirse las puertas
                                                                        if t >= T_OPEN0 and not dustFired then
                                                                            dustFired = true
                                                                            doorDust:Emit(90)
                                                                        end
                                                                        doorDust.Rate = (t > T_OPEN0 and t < T_OPEN1) and 26 or 0
                                                                        
                                                                        -- Luz que crece al abrirse la puerta + destellos de relámpago en las nubes
                                                                        local flick = math.max(0, math.noise(t * 5.5, 21.7) - 0.3) * 16
                                                                        glowLight.Brightness = 3 + 9 * doorP + flick
                                                                        glow.Size = Vector3.new(1, 1, 1) * (80 + 30 * doorP)
                                                                        fxBloom.Intensity = 0.6 + 0.95 * doorP + flick * 0.02
                                                                        fxCC.Brightness = -0.04 + 0.1 * doorP
                                                                        fxRays.Intensity = 0.2 + 0.32 * doorP
                                                                        atm.Color = Color3.fromRGB(176 + 40 * doorP, 170 + 34 * doorP, 163 + 22 * doorP)
                                                                        for _, b in ipairs(beams) do
                                                                            b.beam.Transparency = NumberSequence.new(lerp(b.base, 0.8, doorP))
                                                                        end
                                                                        
                                                                        -- Cámara: baja, lenta, mirando muy arriba. Al abrirse las puertas sube hacia la luz.
                                                                        local k = smooth(t / 32)
                                                                        local lift = smooth((t - T_OPEN0) / (T_OPEN1 - T_OPEN0))
                                                                        local dist = 13 - 6.5 * smooth(t / 30)
                                                                        local zc = zf - dist
                                                                        local height = 0.8 + 1.1 * k
                                                                        local yc = STEP_H * (zc / STEP_D + 1) + height + math.abs(math.sin(wph + 0.4)) * 0.03 + 2.5 * lift
                                                                        local xc = math.sin(t * 0.17) * 1.8 + 2.2 * (1 - smooth(t / 12))
                                                                        local shakeAmp = 0.04 + 0.4 * smooth((t - T_OPEN0) / 3) * (1 - smooth((t - T_OPEN1) / 3))
                                                                        local nx, ny = math.noise(t * 1.1, 0.3) * shakeAmp, math.noise(t * 1.3, 7.1) * shakeAmp
                                                                        local pitch = math.rad(34 + 7 * k + 12 * lift) + math.noise(t * 0.9, 3.3) * 0.004 * shakeAmp * 20
                                                                        local yaw = math.sin(t * 0.21) * 0.035
                                                                        local camPos = P(xc + nx, yc + ny, zc)
                                                                        local dir = Vector3.new(math.sin(yaw), math.tan(pitch), 1).Unit
                                                                        local cam = getCam()
                                                                        if cam.CameraType ~= Enum.CameraType.Scriptable then
                                                                            cam.CameraType = Enum.CameraType.Scriptable
                                                                        end
                                                                        cam.CFrame = CFrame.lookAt(camPos, camPos + dir) * CFrame.Angles(0, 0, math.sin(t * 0.13) * 0.012 + nx * 0.01)
                                                                        cam.Focus = CFrame.new(camPos + dir * 30)
                                                                        cam.FieldOfView = 68 + 16 * k + 8 * doorP
                                                                        fxDOF.FocusDistance = (camPos - root.Position).Magnitude
                                                                        camLight.CFrame = CFrame.new(camPos)
                                                                        rimLight.CFrame = CFrame.new(root.Position + Vector3.new(0, 3, 9))
                                                                        
                                                                        -- Fundidos, frases opcionales y flash final
                                                                        blackF.BackgroundTransparency = smooth(t / 2.5)
                                                                        local shown = false
                                                                        for _, fr in ipairs(CFG.Frases) do
                                                                            local a = textAlpha(t, fr.a, fr.b, 1.6)
                                                                            if a > 0 then
                                                                                phraseL.Text = fr.texto
                                                                                phraseL.TextTransparency = 1 - a
                                                                                phraseL.TextStrokeTransparency = 1 - a * 0.6
                                                                                shown = true
                                                                            end
                                                                        end
                                                                        if not shown then
                                                                            phraseL.TextTransparency = 1
                                                                            phraseL.TextStrokeTransparency = 1
                                                                        end
                                                                        whiteF.BackgroundTransparency = 1 - smooth((t - T_FLASH) / 3)
                                                                        if music then music.Volume = 0.8 * smooth(t / 3) * (1 - smooth((t - (DUR - 2)) / 2)) end
                                                                        if windSnd then windSnd.Volume = 0.5 * smooth(t / 4) * (1 - smooth((t - (DUR - 2)) / 2)) end
                                                                        if rumbleSnd then rumbleSnd.Volume = 0.9 * doorP * (1 - smooth((t - (DUR - 2)) / 2)) end
                                                                    end
                                                                    
                                                                    local function run()
                                                                        if running then return end
                                                                        running = true
                                                                        local ok, err = pcall(function()
                                                                            buildGui() -- pantalla negra primero, para que no se vea nada raro mientras carga
                                                                            if not game:IsLoaded() then game.Loaded:Wait() end
                                                                            repeat task.wait(0.1) until player.Character and player.Character:FindFirstChild("HumanoidRootPart")
                                                                            local readyStart = os.clock()
                                                                            while not workspace:GetAttribute("BattlefieldReady") and os.clock()-readyStart < 90 do task.wait(0.25) end
                                                                            task.wait(2.1) -- espera que desaparezca la carga del mapa
                                                                            lockPlayer()
                                                                            setupLighting()
                                                                            getCam().CameraType = Enum.CameraType.Scriptable
                                                                            world = Instance.new("Folder")
                                                                            world.Name = "IntroCinematica"
                                                                            world.Parent = workspace
                                                                            
                                                                            if CFG.MusicaId ~= "" then
                                                                                music = Instance.new("Sound")
                                                                                music.SoundId = "rbxassetid://" .. CFG.MusicaId
                                                                                music.Volume = 0
                                                                                music.Looped = false
                                                                                music.Parent = SoundService
                                                                                music:Play()
                                                                            end
                                                                            
                                                                            local function mkSound(id, looped)
                                                                                if id == "" then return nil end
                                                                                local s = Instance.new("Sound")
                                                                                s.SoundId = "rbxassetid://" .. id
                                                                                s.Volume = 0
                                                                                s.Looped = looped
                                                                                s.Parent = SoundService
                                                                                return s
                                                                            end
                                                                            windSnd = mkSound(CFG.VientoId, true)
                                                                            if windSnd then windSnd:Play() end
                                                                            rumbleSnd = mkSound(CFG.RetumboId, true)
                                                                            if rumbleSnd then rumbleSnd:Play() end
                                                                            stepSnd = mkSound(CFG.PasosId, false)
                                                                            if stepSnd then stepSnd.Volume = 0.6 end
                                                                            
                                                                            buildStairs();  task.wait()
                                                                            buildArch();    task.wait()
                                                                            buildDoors()
                                                                            buildGlow();    task.wait()
                                                                            buildRocks();   task.wait()
                                                                            buildChains();  task.wait()
                                                                            buildHands();   task.wait()
                                                                            buildFigure();  task.wait()
                                                                            buildBanners(); task.wait()
                                                                            buildCrows();   task.wait()
                                                                            buildSky();     task.wait()
                                                                            
                                                                            UserInputService.InputBegan:Connect(function(input, processed)
                                                                                if CFG.PermitirSaltar and not processed and input.KeyCode == Enum.KeyCode.Space then
                                                                                    skipRequested = true
                                                                                end
                                                                            end)
                                                                            
                                                                            startClock = os.clock()
                                                                            RunService:BindToRenderStep(BIND, Enum.RenderPriority.Last.Value, function()
                                                                                if finished then return end
                                                                                local t = os.clock() - startClock
                                                                                if skipRequested or t >= DUR then
                                                                                    finish()
                                                                                    return
                                                                                end
                                                                                local good, e = pcall(update, t)
                                                                                if not good then
                                                                                    warn("[IntroCinematica] error en update: ", e)
                                                                                    finish()
                                                                                end
                                                                            end)
                                                                        end)
                                                                        if not ok then
                                                                            warn("[IntroCinematica] no se pudo iniciar: ", err)
                                                                            finish()
                                                                        end
                                                                    end
                                                                    
                                                                    -- Para lanzarla manualmente desde otro LocalScript: _G.IntroEpica.Play()
                                                                    _G.IntroEpica = { Play = run, Skip = function() skipRequested = true end }
                                                                        
                                                                        if CFG.AutoIniciar then
                                                                            task.defer(run)
                                                                        end
                                                                        
