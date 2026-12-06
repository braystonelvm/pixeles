-- LocalScript en StarterPlayer -> StarterPlayerScripts
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- ==========================================
-- CONFIGURACIÓN DEL REGISTRADOR
-- ==========================================
local CONFIG = {
	IntervaloMovimiento = 1.5, -- Segundos entre cada registro de posición/estado
	DistanciaMinimaMov = 2,    -- Studs mínimos que debes moverte para registrar posición
	MaxLogsEnPantalla = 80,    -- Límite de líneas en la UI para evitar lag
	RangoDeteccionEnemigos = 60, -- Distancia en studs para detectar NPCs cercanos
	TeclaToggleUI = Enum.KeyCode.F4 -- Tecla para ocultar/mostrar la ventana de logs
}

local LogsGuardados = {}
local Pausado = false
local FiltroActual = "TODOS" -- TODOS, MOV, COMBATE, EVENTOS, VARS

-- ==========================================
-- INTERFAZ GRÁFICA (GUI) DE DEPURACIÓN
-- ==========================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "TelemetriaLoggerGUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = PlayerGui

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 520, 0, 320)
MainFrame.Position = UDim2.new(0.02, 0, 0.5, -160)
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
MainFrame.BackgroundTransparency = 0.15
MainFrame.BorderSizePixel = 1
MainFrame.BorderColor3 = Color3.fromRGB(70, 80, 100)
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 30)
TopBar.BackgroundColor3 = Color3.fromRGB(30, 34, 44)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(0.5, 0, 1, 0)
Title.Position = UDim2.new(0.02, 0, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "📡 REGISTRO TOTAL [F4 Ocultar]"
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.Font = Enum.Font.Code
Title.TextSize = 14
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TopBar

local BtnPausa = Instance.new("TextButton")
BtnPausa.Size = UDim2.new(0, 75, 0, 22)
BtnPausa.Position = UDim2.new(1, -160, 0, 4)
BtnPausa.BackgroundColor3 = Color3.fromRGB(180, 120, 30)
BtnPausa.Text = "PAUSAR"
BtnPausa.TextColor3 = Color3.new(1, 1, 1)
BtnPausa.Font = Enum.Font.Code
BtnPausa.TextSize = 12
BtnPausa.Parent = TopBar

local BtnLimpiar = Instance.new("TextButton")
BtnLimpiar.Size = UDim2.new(0, 75, 0, 22)
BtnLimpiar.Position = UDim2.new(1, -80, 0, 4)
BtnLimpiar.BackgroundColor3 = Color3.fromRGB(170, 50, 50)
BtnLimpiar.Text = "LIMPIAR"
BtnLimpiar.TextColor3 = Color3.new(1, 1, 1)
BtnLimpiar.Font = Enum.Font.Code
BtnLimpiar.TextSize = 12
BtnLimpiar.Parent = TopBar

local ScrollFrame = Instance.new("ScrollingFrame")
ScrollFrame.Size = UDim2.new(1, -10, 1, -40)
ScrollFrame.Position = UDim2.new(0, 5, 0, 35)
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
	print(textoFormateado) -- También lo envía a la consola F9
	
	-- Crear etiqueta visual en la UI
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
	
	-- Limitar cantidad de elementos en pantalla
	local hijos = ScrollFrame:GetChildren()
	if #hijos > CONFIG.MaxLogsEnPantalla then
		for _, child in ipairs(hijos) do
			if child:IsA("TextLabel") then
				child:Destroy()
				break
			end
		end
	end
	
	-- Auto-scroll hacia abajo
	ScrollFrame.CanvasPosition = Vector2.new(0, ScrollFrame.AbsoluteCanvasSize.Y)
end

-- Controles de botones UI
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

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if input.KeyCode == CONFIG.TeclaToggleUI then
		MainFrame.Visible = not MainFrame.Visible
	end
end)

-- ==========================================
-- 1. RASTREO DE MOVIMIENTOS, ESTADO Y PODERES
-- ==========================================
local UltimaPosicion = Vector3.zero
local TiempoAcumulado = 0

local function MonitorearPersonaje(character)
	local humanoid = character:WaitForChild("Humanoid")
	local rootPart = character:WaitForChild("HumanoidRootPart")
	UltimaPosicion = rootPart.Position
	
	Registrar("SISTEMA", "Personaje cargado. Monitoreo activo.")

	-- Cambios de estado (Saltar, Caer, Nadar, Morir, Correr)
	humanoid.StateChanged:Connect(function(_, nuevoEstado)
		Registrar("MOV", "Estado cambiado a: " .. nuevoEstado.Name)
	end)

	-- Cambios de velocidad o salto (Buffs / Debuffs)
	humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
		Registrar("VARS", "Velocidad (WalkSpeed) cambió a: " .. humanoid.WalkSpeed)
	end)

	-- Cambios de vida del jugador
	local vidaAnterior = humanoid.Health
	humanoid.HealthChanged:Connect(function(nuevaVida)
		local diff = math.floor(nuevaVida - vidaAnterior)
		if diff ~= 0 then
			local tipo = diff > 0 and "Curación +" or "Daño recibido "
			Registrar("COMBATE", string.format("%s%d (Vida: %d/%d)", tipo, diff, math.floor(nuevaVida), math.floor(humanoid.MaxHealth)))
		end
		vidaAnterior = nuevaVida
	end)

	-- Detectar herramientas / poderes equipados o activados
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

	-- Detectar animaciones de habilidades/ataques
	local animator = humanoid:WaitForChild("Animator")
	animator.AnimationPlayed:Connect(function(track)
		local animName = track.Animation and track.Animation.Name or "SinNombre"
		local animId = track.Animation and track.Animation.AnimationId or ""
		Registrar("COMBATE", string.format("Animación ejecutada: %s (%s)", animName, animId))
	end)
end

-- Registro periódico de coordenadas exactas
RunService.Heartbeat:Connect(function(dt)
	TiempoAcumulado += dt
	if TiempoAcumulado >= CONFIG.IntervaloMovimiento then
		TiempoAcumulado = 0
		local char = LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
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
-- 2. RASTREO DE TECLAS (HABILIDADES POR INPUT)
-- ==========================================
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end -- Ignora si estás escribiendo en el chat
	if input.UserInputType == Enum.UserInputType.Keyboard then
		-- Filtrar teclas WASD para no saturar, registrar solo teclas de habilidades (Q, E, R, F, 1-9, etc.)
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
-- 3. RASTREO DE VARIABLES (LEADERSTATS Y ATRIBUTOS)
-- ==========================================
local function MonitorearVariables()
	-- Atributos propios del jugador
	LocalPlayer.AttributeChanged:Connect(function(attr)
		Registrar("VARS", string.format("Atributo Jugador [%s] = %s", attr, tostring(LocalPlayer:GetAttribute(attr))))
	end)

	-- Leaderstats (Dinero, Nivel, XP, Kills, etc.)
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
-- 4. RASTREO DE ENEMIGOS / NPCS CERCANOS
-- ==========================================
local EnemigosRastreados = {}

local function RegistrarEnemigo(modelo)
	if EnemigosRastreados[modelo] then return end
	if modelo == LocalPlayer.Character then return end
	if Players:GetPlayerFromCharacter(modelo) then return end -- Ignorar otros jugadores si solo quieres NPCs
	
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

-- Escanear enemigos existentes y nuevos en Workspace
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
-- 5. RASTREO DE EVENTOS (REMOTEEVENTS)
-- ==========================================
local function MonitorearEventos(contenedor)
	for _, obj in ipairs(contenedor:GetDescendants()) do
		if obj:IsA("RemoteEvent") then
			obj.OnClientEvent:Connect(function(...)
				local args = {...}
				local resumenArgs = {}
				for i, v in ipairs(args) do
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

Registrar("SISTEMA", "Logger inicializado correctamente.")
