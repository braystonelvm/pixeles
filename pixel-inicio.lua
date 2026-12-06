-- Sistema Logger Total + HUD de Posición en Vivo + Copiado al Portapapeles
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- Limpiar versión anterior si vuelves a ejecutar el script
if PlayerGui:FindFirstChild("TelemetriaLoggerGUI") then
	PlayerGui.TelemetriaLoggerGUI:Destroy()
end

-- ==========================================
-- CONFIGURACIÓN DEL REGISTRADOR
-- ==========================================
local CONFIG = {
	IntervaloMovimiento = 1.5,  -- Segundos entre cada registro automático de posición en el historial
	DistanciaMinimaMov = 3,     -- Studs mínimos que debes moverte para registrar en el historial
	MaxLogsEnPantalla = 100,    -- Límite de líneas visibles en la UI
	MaxLogsEnMemoria = 1000,    -- Límite de líneas guardadas para copiar
	RangoDeteccionEnemigos = 60,-- Distancia en studs para detectar NPCs cercanos
	TeclaToggleUI = Enum.KeyCode.F4 -- Tecla para ocultar/mostrar la ventana
}

local LogsGuardados = {}
local Pausado = false

-- ==========================================
-- INTERFAZ GRÁFICA (GUI)
-- ==========================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "TelemetriaLoggerGUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = PlayerGui

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 560, 0, 360)
MainFrame.Position = UDim2.new(0.02, 0, 0.5, -180)
MainFrame.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
MainFrame.BackgroundTransparency = 0.12
MainFrame.BorderSizePixel = 1
MainFrame.BorderColor3 = Color3.fromRGB(75, 85, 110)
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui

-- Barra Superior
local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 30)
TopBar.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(0.38, 0, 1, 0)
Title.Position = UDim2.new(0.015, 0, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "📡 LOGGER [F4 Ocultar]"
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.Font = Enum.Font.Code
Title.TextSize = 13
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TopBar

-- Función auxiliar para crear botones en la barra superior
local function CrearBotonTop(texto, color, offsetX, ancho)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, ancho, 0, 22)
	btn.Position = UDim2.new(1, offsetX, 0, 4)
	btn.BackgroundColor3 = color
	btn.Text = texto
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.Code
	btn.TextSize = 11
	btn.BorderSizePixel = 0
	btn.Parent = TopBar
	return btn
end

local BtnPosNow  = CrearBotonTop("POS NOW", Color3.fromRGB(45, 110, 180), -315, 68)
local BtnCopiar  = CrearBotonTop("COPIAR",  Color3.fromRGB(40, 145, 90),  -242, 75)
local BtnPausa   = CrearBotonTop("PAUSAR",  Color3.fromRGB(180, 120, 30), -162, 75)
local BtnLimpiar = CrearBotonTop("LIMPIAR", Color3.fromRGB(170, 50, 50),  -82,  75)

-- Panel Fijo de Estado en Vivo del Muñeco (HUD)
local LiveHUD = Instance.new("Frame")
LiveHUD.Size = UDim2.new(1, -10, 0, 42)
LiveHUD.Position = UDim2.new(0, 5, 0, 34)
LiveHUD.BackgroundColor3 = Color3.fromRGB(25, 30, 40)
LiveHUD.BorderSizePixel = 1
LiveHUD.BorderColor3 = Color3.fromRGB(55, 65, 85)
LiveHUD.Parent = MainFrame

local LiveLabel1 = Instance.new("TextLabel")
LiveLabel1.Size = UDim2.new(1, -10, 0, 20)
LiveLabel1.Position = UDim2.new(0, 6, 0, 1)
LiveLabel1.BackgroundTransparency = 1
LiveLabel1.Text = "📍 Posición: Cargando... | Rotación: 0°"
LiveLabel1.TextColor3 = Color3.fromRGB(110, 230, 255)
LiveLabel1.Font = Enum.Font.Code
LiveLabel1.TextSize = 12
LiveLabel1.TextXAlignment = Enum.TextXAlignment.Left
LiveLabel1.Parent = LiveHUD

local LiveLabel2 = Instance.new("TextLabel")
LiveLabel2.Size = UDim2.new(1, -10, 0, 20)
LiveLabel2.Position = UDim2.new(0, 6, 0, 20)
LiveLabel2.BackgroundTransparency = 1
LiveLabel2.Text = "🏃 Estado: -- | Vel: 0 | Vida: --/--"
LiveLabel2.TextColor3 = Color3.fromRGB(160, 255, 160)
LiveLabel2.Font = Enum.Font.Code
LiveLabel2.TextSize = 12
LiveLabel2.TextXAlignment = Enum.TextXAlignment.Left
LiveLabel2.Parent = LiveHUD

-- Área de Logs Desplazable
local ScrollFrame = Instance.new("ScrollingFrame")
ScrollFrame.Size = UDim2.new(1, -10, 1, -85)
ScrollFrame.Position = UDim2.new(0, 5, 0, 80)
ScrollFrame.BackgroundTransparency = 1
ScrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
ScrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
ScrollFrame.ScrollBarThickness = 6
ScrollFrame.Parent = MainFrame

local UIListLayout = Instance.new("UIListLayout")
UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
UIListLayout.Padding = UDim.new(0, 2)
UIListLayout.Parent = ScrollFrame

-- ==========================================
-- FUNCIÓN CENTRAL DE REGISTRO
-- ==========================================
local ColoresCategoria = {
	MOV = Color3.fromRGB(120, 220, 255),
	COMBATE = Color3.fromRGB(255, 110, 110),
	EVENTOS = Color3.fromRGB(255, 210, 90),
	VARS = Color3.fromRGB(150, 255, 150),
	SISTEMA = Color3.fromRGB(200, 160, 255)
}

local function Registrar(categoria, mensaje)
	if Pausado then return end
	
	local tiempo = os.date("%H:%M:%S")
	local textoFormateado = string.format("[%s] [%s] %s", tiempo, categoria, mensaje)
	
	table.insert(LogsGuardados, textoFormateado)
	if #LogsGuardados > CONFIG.MaxLogsEnMemoria then
		table.remove(LogsGuardados, 1)
	end
	
	print(textoFormateado)
	
	local Label = Instance.new("TextLabel")
	Label.Size = UDim2.new(1, -10, 0, 0)
	Label.AutomaticSize = Enum.AutomaticSize.Y
	Label.BackgroundTransparency = 1
	Label.Text = textoFormateado
	Label.TextColor3 = ColoresCategoria[categoria] or Color3.new(1, 1, 1)
	Label.Font = Enum.Font.Code
	Label.TextSize = 12
	Label.TextWrapped = true
	Label.TextXAlignment = Enum.TextXAlignment.Left
	Label.Parent = ScrollFrame
	
	local hijos = ScrollFrame:GetChildren()
	if #hijos > CONFIG.MaxLogsEnPantalla then
		for _, child in ipairs(hijos) do
			if child:IsA("TextLabel") then
				child:Destroy()
				break
			end
		end
	end
	
	ScrollFrame.CanvasPosition = Vector2.new(0, ScrollFrame.AbsoluteCanvasSize.Y)
end

-- ==========================================
-- ACCIONES DE BOTONES UI
-- ==========================================
BtnPosNow.MouseButton1Click:Connect(function()
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		local p = root.Position
		Registrar("MOV", string.format("📌 MARCADOR MANUAL -> Vector3.new(%.2f, %.2f, %.2f)", p.X, p.Y, p.Z))
	end
end)

BtnCopiar.MouseButton1Click:Connect(function()
	local textoCompleto = table.concat(LogsGuardados, "\n")
	if textoCompleto == "" then
		textoCompleto = "Sin registros todavía."
	end
	
	local copiado = false
	if setclipboard then
		pcall(function()
			setclipboard(textoCompleto)
			copiado = true
		end)
	elseif toclipboard then
		pcall(function()
			toclipboard(textoCompleto)
			copiado = true
		end)
	end
	
	if copiado then
		BtnCopiar.Text = "¡COPIADO!"
		BtnCopiar.BackgroundColor3 = Color3.fromRGB(30, 180, 110)
		task.delay(1.5, function()
			if BtnCopiar then
				BtnCopiar.Text = "COPIAR"
				BtnCopiar.BackgroundColor3 = Color3.fromRGB(40, 145, 90)
			end
		end)
	else
		-- Respaldo visual si el entorno bloquea setclipboard
		local CopyBox = Instance.new("TextBox")
		CopyBox.Size = UDim2.new(0.9, 0, 0.7, 0)
		CopyBox.Position = UDim2.new(0.05, 0, 0.2, 0)
		CopyBox.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
		CopyBox.TextColor3 = Color3.new(1, 1, 1)
		CopyBox.Font = Enum.Font.Code
		CopyBox.TextSize = 11
		CopyBox.MultiLine = true
		CopyBox.ClearTextOnFocus = false
		CopyBox.Text = textoCompleto
		CopyBox.Parent = MainFrame
		CopyBox:CaptureFocus()
		CopyBox.SelectionStart = 1
		CopyBox.CursorPosition = #textoCompleto + 1
		
		CopyBox.FocusLost:Connect(function()
			CopyBox:Destroy()
		end)
	end
end)

BtnPausa.MouseButton1Click:Connect(function()
	Pausado = not Pausado
	BtnPausa.Text = Pausado and "REANUDAR" or "PAUSAR"
	BtnPausa.BackgroundColor3 = Pausado and Color3.fromRGB(40, 160, 80) or Color3.fromRGB(180, 120, 30)
end)

BtnLimpiar.MouseButton1Click:Connect(function()
	for _, child in ipairs(ScrollFrame:GetChildren()) do
		if child:IsA("TextLabel") then child:Destroy() end
	end
	LogsGuardados = {}
end)

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == CONFIG.TeclaToggleUI then
		MainFrame.Visible = not MainFrame.Visible
	end
end)

-- ==========================================
-- 1. ACTUALIZACIÓN DEL HUD EN VIVO Y MOVIMIENTOS
-- ==========================================
local UltimaPosicion = Vector3.zero
local TiempoAcumulado = 0
local TiempoHUD = 0

RunService.Heartbeat:Connect(function(dt)
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	
	-- Actualizar panel fijo de posición cada 0.1s
	TiempoHUD += dt
	if TiempoHUD >= 0.1 then
		TiempoHUD = 0
		if root and hum then
			local pos = root.Position
			local _, yaw, _ = root.CFrame:ToOrientation()
			local grados = math.floor(math.deg(yaw))
			local velReal = math.floor(root.AssemblyLinearVelocity.Magnitude)
			local estado = hum:GetState().Name
			
			LiveLabel1.Text = string.format("📍 Pos: X=%.1f, Y=%.1f, Z=%.1f | Rot: %d°", pos.X, pos.Y, pos.Z, grados)
			LiveLabel2.Text = string.format("🏃 Estado: %s | Vel: %d (Base:%d) | HP: %d/%d", estado, velReal, math.floor(hum.WalkSpeed), math.floor(hum.Health), math.floor(hum.MaxHealth))
		else
			LiveLabel1.Text = "📍 Posición: Muñeco no disponible"
		end
	end

	-- Registrar en el historial si te moviste
	TiempoAcumulado += dt
	if TiempoAcumulado >= CONFIG.IntervaloMovimiento then
		TiempoAcumulado = 0
		if root then
			local dist = (root.Position - UltimaPosicion).Magnitude
			if dist >= CONFIG.DistanciaMinimaMov then
				UltimaPosicion = root.Position
				Registrar("MOV", string.format("Posición: X=%.1f, Y=%.1f, Z=%.1f (Movido %.1f studs)", root.Position.X, root.Position.Y, root.Position.Z, dist))
			end
		end
	end
end)

-- ==========================================
-- 2. MONITOREO DEL PERSONAJE Y PODERES
-- ==========================================
local function MonitorearPersonaje(character)
	local humanoid = character:WaitForChild("Humanoid")
	local rootPart = character:WaitForChild("HumanoidRootPart")
	UltimaPosicion = rootPart.Position
	
	Registrar("SISTEMA", "Personaje cargado. Monitoreo activo.")

	humanoid.StateChanged:Connect(function(_, nuevoEstado)
		Registrar("MOV", "Estado cambiado a: " .. nuevoEstado.Name)
	end)

	humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
		Registrar("VARS", "Velocidad (WalkSpeed) cambió a: " .. humanoid.WalkSpeed)
	end)

	local vidaAnterior = humanoid.Health
	humanoid.HealthChanged:Connect(function(nuevaVida)
		local diff = math.floor(nuevaVida - vidaAnterior)
		if diff ~= 0 then
			local tipo = diff > 0 and "Curación +" or "Daño recibido "
			Registrar("COMBATE", string.format("%s%d (Vida: %d/%d)", tipo, diff, math.floor(nuevaVida), math.floor(humanoid.MaxHealth)))
		end
		vidaAnterior = nuevaVida
	end)

	local function ConectarTool(tool)
		if not tool:IsA("Tool") then return end
		tool.Equipped:Connect(function()
			Registrar("COMBATE", "Poder/Arma EQUIPADO: " .. tool.Name)
		end)
		tool.Unequipped:Connect(function()
			Registrar("COMBATE", "Poder/Arma GUARDADO: " .. tool.Name)
		end)
		tool.Activated:Connect(function()
			Registrar("COMBATE", "⚡ Poder/Arma ACTIVADO: " .. tool.Name)
		end)
	end

	for _, item in ipairs(character:GetChildren()) do ConectarTool(item) end
	character.ChildAdded:Connect(ConectarTool)
	
	local backpack = LocalPlayer:WaitForChild("Backpack")
	for _, item in ipairs(backpack:GetChildren()) do ConectarTool(item) end
	backpack.ChildAdded:Connect(ConectarTool)

	local animator = humanoid:WaitForChild("Animator")
	animator.AnimationPlayed:Connect(function(track)
		local animName = track.Animation and track.Animation.Name or "SinNombre"
		local animId = track.Animation and track.Animation.AnimationId or ""
		Registrar("COMBATE", string.format("Animación ejecutada: %s (%s)", animName, animId))
	end)
end

-- ==========================================
-- 3. TECLAS Y CLICS (HABILIDADES POR INPUT)
-- ==========================================
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		local k = input.KeyCode
		if k ~= Enum.KeyCode.W and k ~= Enum.KeyCode.A and k ~= Enum.KeyCode.S and k ~= Enum.KeyCode.D and k ~= CONFIG.TeclaToggleUI then
			Registrar("COMBATE", "Tecla de habilidad presionada: " .. k.Name)
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		Registrar("COMBATE", "Click Izquierdo (Ataque básico / Acción)")
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		Registrar("COMBATE", "Click Derecho (Habilidad secundaria / Bloqueo)")
	end
end)

-- ==========================================
-- 4. VARIABLES (LEADERSTATS Y ATRIBUTOS)
-- ==========================================
local function MonitorearVariables()
	LocalPlayer.AttributeChanged:Connect(function(attr)
		Registrar("VARS", string.format("Atributo Jugador [%s] = %s", attr, tostring(LocalPlayer:GetAttribute(attr))))
	end)

	local function ConectarStats(folder)
		if folder.Name == "leaderstats" or folder:IsA("Folder") then
			for _, val in ipairs(folder:GetChildren()) do
				if val:IsA("ValueBase") then
					val.Changed:Connect(function(nuevoValor)
						Registrar("VARS", string.format("Variable [%s.%s] cambió a: %s", folder.Name, val.Name, tostring(nuevoValor)))
					end)
				end
			end
		end
	end

	for _, child in ipairs(LocalPlayer:GetChildren()) do ConectarStats(child) end
	LocalPlayer.ChildAdded:Connect(ConectarStats)
end

-- ==========================================
-- 5. ENEMIGOS / NPCS CERCANOS
-- ==========================================
local EnemigosRastreados = {}

local function RegistrarEnemigo(modelo)
	if EnemigosRastreados[modelo] then return end
	if modelo == LocalPlayer.Character then return end
	if Players:GetPlayerFromCharacter(modelo) then return end
	
	local hum = modelo:FindFirstChildOfClass("Humanoid")
	local root = modelo:FindFirstChild("HumanoidRootPart") or modelo.PrimaryPart
	if not hum or not root then return end

	EnemigosRastreados[modelo] = true
	local vidaPrev = hum.Health

	hum.HealthChanged:Connect(function(nuevaVida)
		local char = LocalPlayer.Character
		local miRoot = char and char:FindFirstChild("HumanoidRootPart")
		if miRoot and (root.Position - miRoot.Position).Magnitude <= CONFIG.RangoDeteccionEnemigos then
			local diff = math.floor(nuevaVida - vidaPrev)
			if diff < 0 then
				Registrar("COMBATE", string.format("⚔️ Enemigo [%s] recibió %d daño (Vida restante: %d)", modelo.Name, math.abs(diff), math.floor(nuevaVida)))
			end
		end
		vidaPrev = nuevaVida
	end)

	hum.Died:Connect(function()
		Registrar("EVENTOS", "💀 Enemigo derrotado: " .. modelo.Name)
		EnemigosRastreados[modelo] = nil
	end)
end

for _, obj in ipairs(Workspace:GetDescendants()) do
	if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") then
		RegistrarEnemigo(obj)
	end
end

Workspace.DescendantAdded:Connect(function(obj)
	if obj:IsA("Model") then
		task.wait(0.1)
		if obj:FindFirstChildOfClass("Humanoid") then
			RegistrarEnemigo(obj)
		end
	end
end)

-- ==========================================
-- 6. EVENTOS DE RED (REMOTEEVENTS)
-- ==========================================
local function MonitorearEventos(contenedor)
	for _, obj in ipairs(contenedor:GetDescendants()) do
		if obj:IsA("RemoteEvent") then
			obj.OnClientEvent:Connect(function(...)
				local args = {...}
				local resumenArgs = {}
				for _, v in ipairs(args) do
					table.insert(resumenArgs, tostring(v))
				end
				Registrar("EVENTOS", string.format("RemoteEvent recibido [%s] | Datos: (%s)", obj.Name, table.concat(resumenArgs, ", ")))
			end)
		end
	end
end

MonitorearEventos(ReplicatedStorage)

-- ==========================================
-- INICIALIZACIÓN
-- ==========================================
if LocalPlayer.Character then
	MonitorearPersonaje(LocalPlayer.Character)
end
LocalPlayer.CharacterAdded:Connect(MonitorearPersonaje)
MonitorearVariables()

Registrar("SISTEMA", "Logger v2 listo: HUD en vivo + Botón Copiar.")
