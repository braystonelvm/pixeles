-- Sistema Logger v4 (Desempaquetador de Tablas + Filtro anti-spam de Snapshots)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

for _, gui in ipairs(PlayerGui:GetChildren()) do
	if gui.Name == "TelemetriaLoggerGUI" then
		gui:Destroy()
	end
end

-- ==========================================
-- CONFIGURACIÓN
-- ==========================================
local CONFIG = {
	IntervaloMovimiento = 1.0,
	DistanciaMinimaMov = 2,
	MaxLogsEnPantalla = 120,
	MaxLogsEnMemoria = 1500,
	RangoDeteccionEnemigos = 80,
	TeclaToggleUI = Enum.KeyCode.F4,
	-- Eventos de red de alta frecuencia que llenan el log de basura:
	EventosIgnorados = {
		["Snapshot"] = true
	}
}

local LogsGuardados = {}
local Pausado = false
local SnapshotsOcultos = 0

-- ==========================================
-- SERIALIZADOR DE TABLAS (PARA LEER DADOS REALES)
-- ==========================================
local function SerializarValor(val, profundidad)
	profundidad = profundidad or 0
	local tipo = typeof(val)
	
	if tipo == "table" then
		if profundidad >= 2 then return "{...}" end
		local partes = {}
		local count = 0
		for k, v in pairs(val) do
			count += 1
			if count > 8 then
				table.insert(partes, "...")
				break
			end
			table.insert(partes, tostring(k) .. "=" .. SerializarValor(v, profundidad + 1))
		end
		return "{" .. table.concat(partes, ", ") .. "}"
	elseif tipo == "Vector3" then
		return string.format("V3(%.1f, %.1f, %.1f)", val.X, val.Y, val.Z)
	elseif tipo == "CFrame" then
		return string.format("CF(%.1f, %.1f, %.1f)", val.X, val.Y, val.Z)
	elseif tipo == "Instance" then
		return val:GetFullName()
	elseif tipo == "buffer" then
		return string.format("buffer(%d bytes)", buffer.len(val))
	else
		return tostring(val)
	end
end

-- ==========================================
-- INTERFAZ GRÁFICA (GUI)
-- ==========================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "TelemetriaLoggerGUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = PlayerGui

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 560, 0, 390)
MainFrame.Position = UDim2.new(0.02, 0, 0.5, -195)
MainFrame.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
MainFrame.BackgroundTransparency = 0.1
MainFrame.BorderSizePixel = 2
MainFrame.BorderColor3 = Color3.fromRGB(80, 95, 125)
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 26)
TopBar.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -10, 1, 0)
Title.Position = UDim2.new(0, 8, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "📡 REGISTRO TOTAL v4 (Tablas Legibles) | [F4] Ocultar"
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.Font = Enum.Font.Code
Title.TextSize = 13
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TopBar

local ButtonBar = Instance.new("Frame")
ButtonBar.Size = UDim2.new(1, -10, 0, 28)
ButtonBar.Position = UDim2.new(0, 5, 0, 30)
ButtonBar.BackgroundTransparency = 1
ButtonBar.Parent = MainFrame

local ButtonLayout = Instance.new("UIListLayout")
ButtonLayout.FillDirection = Enum.FillDirection.Horizontal
ButtonLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
ButtonLayout.Padding = UDim.new(0, 6)
ButtonLayout.Parent = ButtonBar

local function CrearBoton(texto, color, ancho)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, ancho, 1, 0)
	btn.BackgroundColor3 = color
	btn.Text = texto
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.Code
	btn.TextSize = 12
	btn.BorderSizePixel = 0
	btn.Parent = ButtonBar
	return btn
end

local BtnCopiar  = CrearBoton("📋 COPIAR LOGS", Color3.fromRGB(35, 140, 85),  130)
local BtnPosNow  = CrearBoton("📌 GUARDAR POS", Color3.fromRGB(45, 110, 185), 130)
local BtnPausa   = CrearBoton("⏸ PAUSAR",      Color3.fromRGB(185, 120, 30), 115)
local BtnLimpiar = CrearBoton("🗑 LIMPIAR",     Color3.fromRGB(175, 50, 50),  115)

local LiveHUD = Instance.new("Frame")
LiveHUD.Size = UDim2.new(1, -10, 0, 42)
LiveHUD.Position = UDim2.new(0, 5, 0, 64)
LiveHUD.BackgroundColor3 = Color3.fromRGB(25, 30, 40)
LiveHUD.BorderSizePixel = 1
LiveHUD.BorderColor3 = Color3.fromRGB(55, 65, 85)
LiveHUD.Parent = MainFrame

local LiveLabel1 = Instance.new("TextLabel")
LiveLabel1.Size = UDim2.new(1, -10, 0, 20)
LiveLabel1.Position = UDim2.new(0, 6, 0, 1)
LiveLabel1.BackgroundTransparency = 1
LiveLabel1.Text = "📍 Pos: Cargando... | Rotación: 0°"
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

local ScrollFrame = Instance.new("ScrollingFrame")
ScrollFrame.Size = UDim2.new(1, -10, 1, -115)
ScrollFrame.Position = UDim2.new(0, 5, 0, 110)
ScrollFrame.BackgroundTransparency = 1
ScrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
ScrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
ScrollFrame.ScrollBarThickness = 6
ScrollFrame.Parent = MainFrame

local UIListLayout = Instance.new("UIListLayout")
UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
UIListLayout.Padding = UDim.new(0, 2)
UIListLayout.Parent = ScrollFrame

-- Ventana de Copia Manual
local CopyOverlay = Instance.new("Frame")
CopyOverlay.Size = UDim2.new(1, -20, 1, -70)
CopyOverlay.Position = UDim2.new(0, 10, 0, 62)
CopyOverlay.BackgroundColor3 = Color3.fromRGB(12, 14, 18)
CopyOverlay.BorderSizePixel = 2
CopyOverlay.BorderColor3 = Color3.fromRGB(45, 180, 110)
CopyOverlay.Visible = false
CopyOverlay.ZIndex = 10
CopyOverlay.Parent = MainFrame

local CopyInfo = Instance.new("TextLabel")
CopyInfo.Size = UDim2.new(1, -80, 0, 24)
CopyInfo.Position = UDim2.new(0, 8, 0, 2)
CopyInfo.BackgroundTransparency = 1
CopyInfo.Text = "✅ Texto seleccionado: Presiona Ctrl + C para copiar"
CopyInfo.TextColor3 = Color3.fromRGB(100, 255, 150)
CopyInfo.Font = Enum.Font.Code
CopyInfo.TextSize = 12
CopyInfo.TextXAlignment = Enum.TextXAlignment.Left
CopyInfo.ZIndex = 11
CopyInfo.Parent = CopyOverlay

local BtnCerrarCopy = Instance.new("TextButton")
BtnCerrarCopy.Size = UDim2.new(0, 65, 0, 20)
BtnCerrarCopy.Position = UDim2.new(1, -70, 0, 4)
BtnCerrarCopy.BackgroundColor3 = Color3.fromRGB(180, 50, 50)
BtnCerrarCopy.Text = "CERRAR"
BtnCerrarCopy.TextColor3 = Color3.new(1, 1, 1)
BtnCerrarCopy.Font = Enum.Font.Code
BtnCerrarCopy.TextSize = 11
BtnCerrarCopy.ZIndex = 11
BtnCerrarCopy.Parent = CopyOverlay

local CopyTextBox = Instance.new("TextBox")
CopyTextBox.Size = UDim2.new(1, -12, 1, -32)
CopyTextBox.Position = UDim2.new(0, 6, 0, 28)
CopyTextBox.BackgroundColor3 = Color3.fromRGB(22, 25, 32)
CopyTextBox.TextColor3 = Color3.new(1, 1, 1)
CopyTextBox.Font = Enum.Font.Code
CopyTextBox.TextSize = 11
CopyTextBox.MultiLine = true
CopyTextBox.TextWrapped = true
CopyTextBox.ClearTextOnFocus = false
CopyTextBox.TextXAlignment = Enum.TextXAlignment.Left
CopyTextBox.TextYAlignment = Enum.TextYAlignment.Top
CopyTextBox.ZIndex = 11
CopyTextBox.Parent = CopyOverlay

BtnCerrarCopy.MouseButton1Click:Connect(function()
	CopyOverlay.Visible = false
end)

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
-- BOTONES
-- ==========================================
BtnCopiar.MouseButton1Click:Connect(function()
	local textoCompleto = table.concat(LogsGuardados, "\n")
	if textoCompleto == "" then textoCompleto = "Sin registros todavía." end
	
	local copiadoDirecto = false
	local fnClip = setclipboard or toclipboard or (Clipboard and Clipboard.set)
	if fnClip then
		pcall(function()
			fnClip(textoCompleto)
			copiadoDirecto = true
		end)
	end
	
	if copiadoDirecto then
		BtnCopiar.Text = "✅ ¡COPIADO!"
		BtnCopiar.BackgroundColor3 = Color3.fromRGB(30, 185, 110)
		task.delay(1.5, function()
			if BtnCopiar then
				BtnCopiar.Text = "📋 COPIAR LOGS"
				BtnCopiar.BackgroundColor3 = Color3.fromRGB(35, 140, 85)
			end
		end)
	else
		CopyTextBox.Text = textoCompleto
		CopyOverlay.Visible = true
		CopyTextBox:CaptureFocus()
		CopyTextBox.SelectionStart = 1
		CopyTextBox.CursorPosition = #textoCompleto + 1
	end
end)

BtnPosNow.MouseButton1Click:Connect(function()
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		local p = root.Position
		Registrar("MOV", string.format("📌 MARCADOR -> Vector3.new(%.2f, %.2f, %.2f)", p.X, p.Y, p.Z))
	end
end)

BtnPausa.MouseButton1Click:Connect(function()
	Pausado = not Pausado
	BtnPausa.Text = Pausado and "▶ REANUDAR" or "⏸ PAUSAR"
	BtnPausa.BackgroundColor3 = Pausado and Color3.fromRGB(40, 160, 80) or Color3.fromRGB(185, 120, 30)
end)

BtnLimpiar.MouseButton1Click:Connect(function()
	for _, child in ipairs(ScrollFrame:GetChildren()) do
		if child:IsA("TextLabel") then child:Destroy() end
	end
	LogsGuardados = {}
	SnapshotsOcultos = 0
end)

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == CONFIG.TeclaToggleUI then
		MainFrame.Visible = not MainFrame.Visible
	end
end)

-- ==========================================
-- 1. HUD EN VIVO Y MOVIMIENTOS
-- ==========================================
local UltimaPosicion = Vector3.zero
local TiempoAcumulado = 0
local TiempoHUD = 0

RunService.Heartbeat:Connect(function(dt)
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	
	TiempoHUD += dt
	if TiempoHUD >= 0.1 then
		TiempoHUD = 0
		if root and hum then
			local pos = root.Position
			local _, yaw, _ = root.CFrame:ToOrientation()
			local grados = math.floor(math.deg(yaw))
			local velReal = math.floor(root.AssemblyLinearVelocity.Magnitude)
			local estado = hum:GetState().Name
			
			LiveLabel1.Text = string.format("📍 Pos: X=%.1f, Y=%.1f, Z=%.1f | Rot: %d° | Snapshots filtrados: %d", pos.X, pos.Y, pos.Z, grados, SnapshotsOcultos)
			LiveLabel2.Text = string.format("🏃 Estado: %s | Vel: %d (Base:%d) | HP: %d/%d", estado, velReal, math.floor(hum.WalkSpeed), math.floor(hum.Health), math.floor(hum.MaxHealth))
		else
			LiveLabel1.Text = "📍 Posición: Muñeco no disponible"
		end
	end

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
-- 2. PERSONAJE, PODERES Y ANIMACIONES
-- ==========================================
local function MonitorearPersonaje(character)
	local humanoid = character:WaitForChild("Humanoid")
	local rootPart = character:WaitForChild("HumanoidRootPart")
	UltimaPosicion = rootPart.Position
	
	Registrar("SISTEMA", "Personaje cargado: " .. character:GetFullName())

	humanoid.StateChanged:Connect(function(_, nuevoEstado)
		Registrar("MOV", "Estado: " .. nuevoEstado.Name)
	end)

	humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
		Registrar("VARS", "WalkSpeed cambió a: " .. humanoid.WalkSpeed)
	end)

	character.AttributeChanged:Connect(function(attr)
		Registrar("VARS", string.format("Atributo Personaje [%s] = %s", attr, tostring(character:GetAttribute(attr))))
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
		tool.Equipped:Connect(function() Registrar("COMBATE", "Poder EQUIPADO: " .. tool.Name) end)
		tool.Unequipped:Connect(function() Registrar("COMBATE", "Poder GUARDADO: " .. tool.Name) end)
		tool.Activated:Connect(function() Registrar("COMBATE", "⚡ Poder ACTIVADO: " .. tool.Name) end)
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
		Registrar("COMBATE", string.format("Animación: %s (%s)", animName, animId))
	end)
end

-- ==========================================
-- 3. TECLAS Y CLICS
-- ==========================================
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		local k = input.KeyCode
		if k ~= Enum.KeyCode.W and k ~= Enum.KeyCode.A and k ~= Enum.KeyCode.S and k ~= Enum.KeyCode.D and k ~= CONFIG.TeclaToggleUI then
			Registrar("COMBATE", "Tecla presionada: " .. k.Name)
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		Registrar("COMBATE", "Click Izquierdo")
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		Registrar("COMBATE", "Click Derecho")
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
						Registrar("VARS", string.format("Variable [%s.%s] = %s", folder.Name, val.Name, tostring(nuevoValor)))
					end)
				end
			end
		end
	end

	for _, child in ipairs(LocalPlayer:GetChildren()) do ConectarStats(child) end
	LocalPlayer.ChildAdded:Connect(ConectarStats)
end

-- ==========================================
-- 5. ENEMIGOS / OTROS JUGADORES EN COMBATE
-- ==========================================
local EntidadesRastreadas = {}

local function RegistrarEntidad(modelo)
	if EntidadesRastreadas[modelo] then return end
	if modelo == LocalPlayer.Character then return end
	
	local hum = modelo:FindFirstChildOfClass("Humanoid")
	local root = modelo:FindFirstChild("HumanoidRootPart") or modelo.PrimaryPart
	if not hum or not root then return end

	EntidadesRastreadas[modelo] = true
	local vidaPrev = hum.Health

	hum.HealthChanged:Connect(function(nuevaVida)
		local char = LocalPlayer.Character
		local miRoot = char and char:FindFirstChild("HumanoidRootPart")
		if miRoot and (root.Position - miRoot.Position).Magnitude <= CONFIG.RangoDeteccionEnemigos then
			local diff = math.floor(nuevaVida - vidaPrev)
			if diff < 0 then
				Registrar("COMBATE", string.format("⚔️ [%s] recibió %d daño (HP: %d)", modelo.Name, math.abs(diff), math.floor(nuevaVida)))
			end
		end
		vidaPrev = nuevaVida
	end)

	hum.Died:Connect(function()
		Registrar("EVENTOS", "💀 Derrotado: " .. modelo.Name)
		EntidadesRastreadas[modelo] = nil
	end)
end

for _, obj in ipairs(Workspace:GetDescendants()) do
	if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") then
		RegistrarEntidad(obj)
	end
end

Workspace.DescendantAdded:Connect(function(obj)
	if obj:IsA("Model") then
		task.wait(0.1)
		if obj:FindFirstChildOfClass("Humanoid") then
			RegistrarEntidad(obj)
		end
	end
end)

-- ==========================================
-- 6. EVENTOS DE RED (CON LECTURA DE TABLAS)
-- ==========================================
local function MonitorearEventos(contenedor)
	for _, obj in ipairs(contenedor:GetDescendants()) do
		if obj:IsA("RemoteEvent") then
			obj.OnClientEvent:Connect(function(...)
				if CONFIG.EventosIgnorados[obj.Name] then
					SnapshotsOcultos += 1
					return
				end
				
				local args = {...}
				local resumenArgs = {}
				for _, v in ipairs(args) do
					table.insert(resumenArgs, SerializarValor(v))
				end
				Registrar("EVENTOS", string.format("RemoteEvent [%s] | %s", obj.Name, table.concat(resumenArgs, " | ")))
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

Registrar("SISTEMA", "Logger v4 activo: Tablas expandidas y Snapshots filtrados.")
