--[[
	PARKOUR DEL CIELO · 500 NIVELES
	==================================
	Un único Script que construye todo el parkour cuando pulsas Play en Roblox Studio.

	CÓMO USARLO
	  1. Abre Roblox Studio > nueva experiencia (Baseplate o vacía).
	  2. En el Explorador, clic derecho en ServerScriptService > Insert Object > Script.
	  3. Borra lo que trae y pega TODO este archivo.
	  4. Pulsa Play. El mapa se genera en ~2-5 segundos.
	  (Para guardar progreso: Game Settings > Security > "Enable Studio Access to API Services".)

	QUÉ INCLUYE
	  · 500 niveles suspendidos en el cielo, 10 mundos temáticos de 50 niveles.
	  · Respawn (punto de reaparición) cada 50 niveles: 0, 50, 100 ... 450 y meta final en 500.
	  · Obstáculos: saltos, plataformas móviles, troncos rodantes, troncos giratorios,
	    barredoras de tronco, plataformas que desaparecen, lava, trampolines, cintas y vigas.
	  · Niveles de MOTO (7, 17, 27 ...): huecos enormes que solo se cruzan a toda velocidad.
	  · Objetos usables: Bobina de Velocidad, Bobina de Gravedad, Cohete y Moto.
	  · Progreso guardado con DataStore (respawn, récord y objetos).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local DataStoreService = game:GetService("DataStoreService")
local Debris = game:GetService("Debris")

---------------------------------------------------------------------
-- CONFIGURACIÓN (cámbiala a tu gusto)
---------------------------------------------------------------------
local CONFIG = {
	TOTAL_NIVELES = 500,
	RESPAWN_CADA = 50,
	MOTO_CADA = 10, -- un nivel de moto cada 10 niveles...
	MOTO_DESFASE = 7, -- ...en los niveles 7, 17, 27, 37...
	ALTURA_BASE = 300, -- todo flota a esta altura sobre el vacío
	SUBIDA_POR_NIVEL = 0.4,
	VELOCIDAD_NORMAL = 16,
	VELOCIDAD_BOBINA = 30,
	VELOCIDAD_MOTO = 72,
	SALTO = 50,
	SEMILLA = 2026, -- misma semilla = mismo mapa siempre
	DATASTORE = "ParkourCielo_v1",
	QUITAR_BASEPLATE = true, -- borra el Baseplate y SpawnLocations de la plantilla
}

local rng = Random.new(CONFIG.SEMILLA)

local THEMES = {
	{ nombre = "Pradera", main = Color3.fromRGB(106, 190, 48), alt = Color3.fromRGB(255, 214, 65) },
	{ nombre = "Océano", main = Color3.fromRGB(40, 160, 230), alt = Color3.fromRGB(240, 250, 255) },
	{ nombre = "Desierto", main = Color3.fromRGB(230, 190, 110), alt = Color3.fromRGB(200, 90, 40) },
	{ nombre = "Caramelo", main = Color3.fromRGB(255, 120, 200), alt = Color3.fromRGB(120, 230, 255) },
	{ nombre = "Bosque", main = Color3.fromRGB(46, 120, 60), alt = Color3.fromRGB(170, 115, 60) },
	{ nombre = "Hielo", main = Color3.fromRGB(180, 230, 255), alt = Color3.fromRGB(90, 140, 255) },
	{ nombre = "Volcán", main = Color3.fromRGB(70, 60, 60), alt = Color3.fromRGB(255, 110, 30) },
	{ nombre = "Neón", main = Color3.fromRGB(35, 35, 60), alt = Color3.fromRGB(0, 255, 200) },
	{ nombre = "Tormenta", main = Color3.fromRGB(100, 100, 130), alt = Color3.fromRGB(255, 255, 90) },
	{ nombre = "Galaxia", main = Color3.fromRGB(70, 25, 120), alt = Color3.fromRGB(255, 80, 255) },
}

local LOG_COLOR = Color3.fromRGB(125, 80, 42)
local LAVA_COLOR = Color3.fromRGB(255, 90, 20)
local WHITE = Color3.new(1, 1, 1)

local ITEMS = {
	SpeedCoil = { nombre = "Bobina de Velocidad", tip = "Corres casi el doble de rápido", color = Color3.fromRGB(60, 200, 255) },
	GravityCoil = { nombre = "Bobina de Gravedad", tip = "Saltas más alto y caes más lento", color = Color3.fromRGB(170, 90, 255) },
	Cohete = { nombre = "Cohete", tip = "Haz clic para impulsarte (cada 4 s)", color = Color3.fromRGB(255, 140, 0) },
	Moto = { nombre = "Moto", tip = "Equípala para ir a toda velocidad", color = Color3.fromRGB(230, 40, 50) },
}

-- Objetos que ofrece cada respawn según el nivel
local function itemsForCheckpoint(L)
	local list = { "SpeedCoil" }
	if L >= 50 then
		table.insert(list, "GravityCoil")
	end
	if L >= 100 then
		table.insert(list, "Cohete")
	end
	return list
end

---------------------------------------------------------------------
-- ESTADO GLOBAL
---------------------------------------------------------------------
local state = {} -- [Player] = {respawn, record, items, active, cooldown, rocketReady}
local checkpointCF = {} -- [nivel] = CFrame donde reaparecer
local checkpointTopY = {}
local worldMinY = {}
local moversByWorld = {}
local built = false

-- funciones declaradas más abajo
local respawnPlayer, giveItem, onLevelReached, onCheckpoint

---------------------------------------------------------------------
-- UTILIDADES DE CONSTRUCCIÓN
---------------------------------------------------------------------
if CONFIG.QUITAR_BASEPLATE then
	local bp = workspace:FindFirstChild("Baseplate")
	if bp then
		bp:Destroy()
	end
	for _, inst in workspace:GetChildren() do
		if inst:IsA("SpawnLocation") then
			inst:Destroy()
		end
	end
end

local oldMap = workspace:FindFirstChild("ParkourCielo")
if oldMap then
	oldMap:Destroy()
end
local mapFolder = Instance.new("Folder")
mapFolder.Name = "ParkourCielo"
mapFolder.Parent = workspace

local world = 0
local theme = THEMES[1]
local currentFolder = mapFolder

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function newPart(props, parent)
	local p = Instance.new(props.ClassName or "Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	if props.Shape then
		p.Shape = props.Shape
	end
	for k, v in props do
		if k ~= "ClassName" and k ~= "Shape" then
			p[k] = v
		end
	end
	p.Parent = parent or currentFolder
	return p
end

local function addLabel(part, text, color, size, maxDist, offsetY)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(size.X, size.Y)
	bb.StudsOffset = Vector3.new(0, offsetY or 4, 0)
	bb.MaxDistance = maxDist or 80
	bb.LightInfluence = 0
	bb.Adornee = part
	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.fromScale(1, 1)
	tl.BackgroundTransparency = 1
	tl.Text = text
	tl.TextScaled = true
	tl.Font = Enum.Font.FredokaOne
	tl.TextColor3 = color or WHITE
	tl.TextStrokeTransparency = 0
	tl.Parent = bb
	bb.Parent = part
	return bb
end

-- Crea un bloque cuyo borde cercano (Z menor) toca `nearTop` en su cara superior.
-- Devuelve la pieza y el punto del borde lejano (para encadenar el siguiente).
local function block(nearTop, size, props)
	props = props or {}
	props.Size = size
	props.CFrame = CFrame.new(nearTop + Vector3.new(0, -size.Y / 2, size.Z / 2))
	props.Color = props.Color or theme.main
	local p = newPart(props)
	worldMinY[world] = math.min(worldMinY[world] or math.huge, nearTop.Y)
	return p, nearTop + Vector3.new(0, 0, size.Z)
end

local function addMover(m)
	moversByWorld[world] = moversByWorld[world] or {}
	table.insert(moversByWorld[world], m)
end

local function playerFromHit(hit)
	return Players:GetPlayerFromCharacter(hit.Parent)
end

-- Fuerza un cambio de velocidad en el personaje (funciona aunque el cliente controle la física)
local function impulse(hrp, velocity, duration, onlyVertical)
	local att = hrp:FindFirstChild("RootAttachment") or hrp:FindFirstChildOfClass("Attachment")
	if not att then
		att = Instance.new("Attachment")
		att.Parent = hrp
	end
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.MaxForce = math.huge
	if onlyVertical then
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
		lv.LineDirection = Vector3.yAxis
		lv.LineVelocity = velocity.Y
	else
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.VectorVelocity = velocity
	end
	lv.Parent = hrp
	Debris:AddItem(lv, duration)
end

---------------------------------------------------------------------
-- COMPORTAMIENTOS DE PIEZAS
---------------------------------------------------------------------
local function makeKill(part)
	part.Touched:Connect(function(hit)
		local plr = playerFromHit(hit)
		if plr then
			respawnPlayer(plr)
		end
	end)
end

local function makeFade(part)
	local busy = false
	local baseT = part.Transparency
	part.Touched:Connect(function(hit)
		if busy or not playerFromHit(hit) then
			return
		end
		busy = true
		task.delay(0.5, function()
			part.Transparency = 0.85
			part.CanCollide = false
			task.wait(2.5)
			part.Transparency = baseT
			part.CanCollide = true
			busy = false
		end)
	end)
end

local padCooldown = {}
local function makePad(part, power)
	part.Touched:Connect(function(hit)
		local plr = playerFromHit(hit)
		if not plr then
			return
		end
		local now = os.clock()
		if (padCooldown[plr] or 0) > now then
			return
		end
		padCooldown[plr] = now + 0.5
		local hrp = hit.Parent:FindFirstChild("HumanoidRootPart")
		if hrp then
			impulse(hrp, Vector3.new(0, power, 0), 0.15, true)
		end
	end)
end

local function makeGiver(part, key)
	part.Touched:Connect(function(hit)
		local plr = playerFromHit(hit)
		if plr then
			giveItem(plr, key)
		end
	end)
end

local function makeMeta(part, L)
	part.Touched:Connect(function(hit)
		local plr = playerFromHit(hit)
		if plr then
			onLevelReached(plr, L)
		end
	end)
end

local function giverStand(pos, key)
	local info = ITEMS[key]
	local giver = newPart({
		Size = Vector3.new(3.5, 1, 3.5),
		CFrame = CFrame.new(pos),
		Color = info.color,
		Material = Enum.Material.Neon,
		Name = "Dispensador_" .. key,
	})
	addLabel(giver, info.nombre .. "\n(tócame)", info.color, Vector2.new(170, 60), 70, 3.5)
	makeGiver(giver, key)
	return giver
end

---------------------------------------------------------------------
-- TIPOS DE NIVEL
-- Cada constructor recibe p (punto del borde final del tramo anterior, en su cara
-- superior), el número de nivel L y la dificultad d (0..1). Devuelve el nuevo p.
---------------------------------------------------------------------
local BUILDERS = {}

-- Saltos entre plataformas pequeñas
function BUILDERS.saltos(p, _L, d)
	local n = rng:NextInteger(3, 5)
	local w = lerp(7, 4, d)
	for i = 1, n do
		local q = Vector3.new(
			math.clamp(p.X + rng:NextNumber(-3, 3), -5, 5),
			p.Y + rng:NextNumber(-1, 1.2),
			p.Z + rng:NextNumber(3.5, 4 + 2 * d)
		)
		local _, e = block(q, Vector3.new(w, 1, w), { Color = (i % 2 == 0) and theme.alt or theme.main })
		p = e
	end
	return p
end

-- Plataformas que se mueven de lado a lado
function BUILDERS.moviles(p, _L, d)
	local n = d > 0.5 and 3 or 2
	local w = lerp(8, 5, d)
	for _ = 1, n do
		local q = Vector3.new(0, p.Y + rng:NextNumber(-0.5, 1), p.Z + 4)
		local part, e = block(q, Vector3.new(w, 1, w), { Color = theme.alt, Material = Enum.Material.Metal })
		addMover({
			kind = "slide",
			part = part,
			base = part.CFrame,
			axis = Vector3.xAxis,
			amp = rng:NextNumber(7, 11),
			w = lerp(0.8, 1.6, d),
			phase = rng:NextNumber(0, math.pi * 2),
		})
		p = Vector3.new(0, e.Y, e.Z)
	end
	local _, e = block(Vector3.new(0, p.Y, p.Z + 4), Vector3.new(8, 1, 6))
	return e
end

-- Troncos que ruedan hacia ti por una pasarela: ¡sáltalos!
function BUILDERS.troncos(p, _L, d)
	local len = 40
	local walk, e = block(
		Vector3.new(0, p.Y, p.Z + 4),
		Vector3.new(10, 1, len),
		{ Color = theme.main, Material = Enum.Material.WoodPlanks }
	)
	local n = 2 + math.floor(d * 3)
	local r = 1.8
	local amp = len / 2 - 2
	local speed = lerp(8, 16, d)
	for i = 1, n do
		local base = CFrame.new(0, e.Y + r, walk.Position.Z)
		local log = newPart({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(12, r * 2, r * 2),
			CFrame = base,
			Color = LOG_COLOR,
			Material = Enum.Material.Wood,
			Name = "TroncoRodante",
		})
		addMover({ kind = "barrel", part = log, base = base, amp = amp, speed = speed, r = r, phase = (i - 1) * (2 * amp / n) })
	end
	return e
end

-- Puente hecho de un tronco gigante que gira sobre sí mismo
function BUILDERS.giratorio(p, _L, d)
	local _, e = block(Vector3.new(0, p.Y, p.Z + 4), Vector3.new(8, 1, 6))
	local len = lerp(20, 32, d)
	local r = 2.5
	local center = Vector3.new(0, e.Y - r, e.Z + 1 + len / 2)
	local base = CFrame.new(center) * CFrame.Angles(0, math.pi / 2, 0)
	local log = newPart({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(len, r * 2, r * 2),
		CFrame = base,
		Color = LOG_COLOR,
		Material = Enum.Material.Wood,
		Name = "TroncoGiratorio",
	})
	local dir = rng:NextNumber() < 0.5 and -1 or 1
	addMover({ kind = "spinX", part = log, base = base, w = lerp(0.6, 1.6, d) * dir })
	local _, e2 = block(Vector3.new(0, e.Y, center.Z + len / 2 + 1), Vector3.new(8, 1, 6))
	return e2
end

-- Plataforma con troncos que barren en círculo
function BUILDERS.barredora(p, _L, d)
	local size = 22
	local plat, e = block(Vector3.new(0, p.Y, p.Z + 4), Vector3.new(size, 1, size), { Color = theme.alt })
	local top = plat.Position + Vector3.new(0, 0.5, 0)
	newPart({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3, 3, 3),
		CFrame = CFrame.new(top + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Color = Color3.fromRGB(60, 60, 60),
		Material = Enum.Material.Metal,
		Name = "Eje",
	})
	local arms = d > 0.6 and 2 or 1
	local w = lerp(1.2, 2.4, d)
	for k = 1, arms do
		local log = newPart({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(size - 1, 2, 2),
			CFrame = CFrame.new(top + Vector3.new(0, 1.6, 0)),
			Color = LOG_COLOR,
			Material = Enum.Material.Wood,
			Name = "TroncoBarredor",
		})
		addMover({ kind = "spinY", part = log, base = CFrame.new(top + Vector3.new(0, 1.6, 0)), w = w, phase = (k - 1) * math.pi / 2 })
	end
	return e
end

-- Plataformas de cristal que desaparecen al pisarlas
function BUILDERS.desaparecen(p, _L, d)
	local n = rng:NextInteger(4, 6)
	for _ = 1, n do
		local q = Vector3.new(
			math.clamp(p.X + rng:NextNumber(-3, 3), -5, 5),
			p.Y + rng:NextNumber(-0.5, 0.8),
			p.Z + rng:NextNumber(3.5, 4 + 1.5 * d)
		)
		local part, e = block(q, Vector3.new(6, 0.6, 6), {
			Color = Color3.fromRGB(150, 230, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.25,
			Name = "Desaparece",
		})
		makeFade(part)
		p = e
	end
	return p
end

-- Pasarela con franjas de lava
function BUILDERS.lava(p, _L, d)
	local len = 36
	local walk, e = block(
		Vector3.new(0, p.Y, p.Z + 4),
		Vector3.new(10, 1, len),
		{ Color = Color3.fromRGB(60, 60, 60), Material = Enum.Material.Slate }
	)
	local strips = 4
	local sw = lerp(2, 4.5, d)
	for i = 1, strips do
		local z = walk.Position.Z - len / 2 + i * (len / (strips + 1))
		local lava = newPart({
			Size = Vector3.new(10.2, 0.4, sw),
			CFrame = CFrame.new(0, e.Y + 0.2, z),
			Color = LAVA_COLOR,
			Material = Enum.Material.Neon,
			Name = "Lava",
		})
		makeKill(lava)
	end
	return e
end

-- Trampolín que te lanza a una plataforma más alta
function BUILDERS.trampolin(p, _L, d)
	local pad, e = block(
		Vector3.new(0, p.Y, p.Z + 4),
		Vector3.new(7, 1, 7),
		{ Color = Color3.fromRGB(255, 60, 180), Material = Enum.Material.Neon, Name = "Trampolin" }
	)
	makePad(pad, 95)
	local h = lerp(12, 18, d)
	local _, e2 = block(Vector3.new(0, e.Y + h, e.Z + 3), Vector3.new(12, 1, 12), { Color = theme.alt })
	return e2
end

-- Cinta transportadora que te empuja hacia atrás
function BUILDERS.cinta(p, _L, d)
	local belt, e = block(
		Vector3.new(0, p.Y, p.Z + 4),
		Vector3.new(8, 1, 30),
		{ Color = Color3.fromRGB(40, 40, 40), Material = Enum.Material.DiamondPlate, Name = "Cinta" }
	)
	belt.AssemblyLinearVelocity = Vector3.new(0, 0, -lerp(5, 10, d))
	return e
end

-- Vigas estrechas en zigzag
function BUILDERS.vigas(p, _L, d)
	local w = lerp(2.5, 1.2, d)
	for i = 1, 4 do
		local x = (i % 2 == 0) and 3 or -3
		local _, e = block(Vector3.new(x, p.Y, p.Z + 3), Vector3.new(w, 1, 10), { Color = theme.alt })
		p = e
	end
	return p
end

-- Nivel de MOTO: estación con moto + carretera flotante con huecos enormes
function BUILDERS.moto(p, _L, d)
	local st, e = block(
		Vector3.new(0, p.Y, p.Z + 4),
		Vector3.new(14, 1, 12),
		{ Color = Color3.fromRGB(30, 30, 40), Material = Enum.Material.Metal, Name = "EstacionMoto" }
	)
	giverStand(st.Position + Vector3.new(0, 1, 0), "Moto")
	local segs = 3 + math.floor(d * 2)
	for _ = 1, segs do
		local gap = lerp(14, 22, d) * rng:NextNumber(0.9, 1.05)
		local _, e2 = block(
			Vector3.new(0, e.Y + rng:NextNumber(-1, 1), e.Z + gap),
			Vector3.new(10, 1, 40),
			{ Color = theme.main, Material = Enum.Material.Asphalt, Name = "Carretera" }
		)
		e = e2
	end
	return e
end

local lastKind = nil
local function chooseKind(L)
	if L % CONFIG.MOTO_CADA == CONFIG.MOTO_DESFASE then
		return "moto"
	end
	local pool = { "saltos", "moviles" }
	if L > 5 then
		table.insert(pool, "troncos")
		table.insert(pool, "giratorio")
	end
	if L > 15 then
		table.insert(pool, "desaparecen")
		table.insert(pool, "cinta")
	end
	if L > 40 then
		table.insert(pool, "barredora")
		table.insert(pool, "lava")
		table.insert(pool, "trampolin")
	end
	if L > 100 then
		table.insert(pool, "vigas")
	end
	local k
	repeat
		k = pool[rng:NextInteger(1, #pool)]
	until k ~= lastKind
	lastKind = k
	return k
end

local function buildLevel(p, L)
	local d = (L - 1) / (CONFIG.TOTAL_NIVELES - 1)
	p = BUILDERS[chooseKind(L)](p, L, d)
	local meta, e = block(Vector3.new(0, p.Y + 0.5, p.Z + 4), Vector3.new(10, 1, 8), {
		Color = WHITE,
		Name = "Meta_" .. L,
	})
	addLabel(meta, "Nivel " .. L, theme.alt, Vector2.new(160, 50), 90, 3)
	makeMeta(meta, L)
	return e
end

local function buildCheckpoint(p, L)
	local final = L == CONFIG.TOTAL_NIVELES
	local size = 30
	local plat, e = block(Vector3.new(0, p.Y, p.Z + 5), Vector3.new(size, 2, size), {
		Color = final and Color3.fromRGB(255, 200, 40) or Color3.fromRGB(80, 200, 120),
		Material = final and Enum.Material.Foil or Enum.Material.Grass,
		Name = "Respawn_" .. L,
	})
	local top = plat.Position + Vector3.new(0, 1, 0)
	checkpointCF[L] = CFrame.new(top + Vector3.new(0, 4, 0))
	checkpointTopY[L] = top.Y

	local pad
	if L == 0 then
		pad = Instance.new("SpawnLocation")
		pad.Anchored = true
		pad.Neutral = true
		pad.Duration = 0
		pad.Size = Vector3.new(8, 0.4, 8)
		pad.CFrame = CFrame.new(top + Vector3.new(0, 0.2, 0))
		pad.Color = Color3.fromRGB(0, 255, 120)
		pad.Material = Enum.Material.Neon
		pad.TopSurface = Enum.SurfaceType.Smooth
		pad.Parent = currentFolder
	else
		pad = newPart({
			Size = Vector3.new(8, 0.4, 8),
			CFrame = CFrame.new(top + Vector3.new(0, 0.2, 0)),
			Color = Color3.fromRGB(0, 255, 120),
			Material = Enum.Material.Neon,
			Name = "PadRespawn",
		})
	end
	pad.Touched:Connect(function(hit)
		local plr = playerFromHit(hit)
		if plr then
			onCheckpoint(plr, L)
		end
	end)

	-- Pilares decorativos en las esquinas
	for _, c in { Vector3.new(-13, 0, -13), Vector3.new(13, 0, -13), Vector3.new(-13, 0, 13), Vector3.new(13, 0, 13) } do
		newPart({
			Size = Vector3.new(2, 10, 2),
			CFrame = CFrame.new(top + c + Vector3.new(0, 5, 0)),
			Color = final and Color3.fromRGB(255, 220, 90) or WHITE,
			Material = Enum.Material.Marble,
			Name = "Pilar",
		})
	end

	local nextTheme = THEMES[(math.floor(L / CONFIG.RESPAWN_CADA) % #THEMES) + 1]
	local text
	if L == 0 then
		text = "PARKOUR DEL CIELO\n500 NIVELES · ¡suerte!"
	elseif final then
		text = "🏆 ¡META! 🏆\nHas superado los 500 niveles"
	else
		text = "RESPAWN · NIVEL " .. L .. "\nMundo " .. (L / CONFIG.RESPAWN_CADA + 1) .. ": " .. nextTheme.nombre
	end
	addLabel(pad, text, final and Color3.fromRGB(255, 220, 60) or WHITE, Vector2.new(420, 130), 250, 9)

	if not final then
		local list = itemsForCheckpoint(L)
		for i, key in list do
			local x = (i - (#list + 1) / 2) * 7
			giverStand(top + Vector3.new(x, 0.5, 9), key)
		end
	end
	return e
end

local function setupSky()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.5
	local atm = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atm.Density = 0.25
	atm.Haze = 1
	atm.Color = Color3.fromRGB(199, 220, 255)
	atm.Parent = Lighting
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.7
	clouds.Density = 0.6
	clouds.Parent = workspace.Terrain
end

local function buildMap()
	setupSky()
	local folders = {}
	local function folderFor(w)
		if not folders[w] then
			local f = Instance.new("Folder")
			f.Name = string.format("Mundo %02d - %s", w + 1, THEMES[(w % #THEMES) + 1].nombre)
			f.Parent = mapFolder
			folders[w] = f
		end
		return folders[w]
	end

	world, theme, currentFolder = 0, THEMES[1], folderFor(0)
	local p = buildCheckpoint(Vector3.new(0, CONFIG.ALTURA_BASE, -20), 0)

	for L = 1, CONFIG.TOTAL_NIVELES do
		world = math.floor((L - 1) / CONFIG.RESPAWN_CADA)
		theme = THEMES[(world % #THEMES) + 1]
		currentFolder = folderFor(world)
		p = buildLevel(p, L) + Vector3.new(0, CONFIG.SUBIDA_POR_NIVEL, 0)
		if L % CONFIG.RESPAWN_CADA == 0 then
			p = buildCheckpoint(p, L)
		end
		if L % 10 == 0 then
			task.wait()
		end
	end
	built = true
	print(("[ParkourCielo] Mapa construido: %d niveles, %d respawns."):format(CONFIG.TOTAL_NIVELES, CONFIG.TOTAL_NIVELES // CONFIG.RESPAWN_CADA))
end

---------------------------------------------------------------------
-- OBJETOS (herramientas)
---------------------------------------------------------------------
local function buildBike(char, hrp)
	local model = Instance.new("Model")
	model.Name = "MotoModelo"
	local function bp(size, offset, color, shape, material)
		local part = Instance.new("Part")
		if shape then
			part.Shape = shape
		end
		part.Size = size
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.Anchored = false
		part.CFrame = hrp.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hrp
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
		return part
	end
	local red = Color3.fromRGB(220, 30, 40)
	local black = Color3.fromRGB(25, 25, 25)
	local metal = Color3.fromRGB(190, 190, 190)
	bp(Vector3.new(1.4, 1.2, 4.6), CFrame.new(0, -1.4, 0), red, nil, Enum.Material.Metal) -- chasis
	bp(Vector3.new(0.8, 2.6, 2.6), CFrame.new(0, -1.75, -2.3), black, Enum.PartType.Cylinder) -- rueda delantera
	local rear = bp(Vector3.new(0.8, 2.6, 2.6), CFrame.new(0, -1.75, 2.3), black, Enum.PartType.Cylinder) -- rueda trasera
	bp(Vector3.new(2.8, 0.3, 0.3), CFrame.new(0, -0.3, -1.9), metal, nil, Enum.Material.Metal) -- manillar
	bp(Vector3.new(1.2, 0.6, 1.8), CFrame.new(0, -0.6, 0.6), black) -- asiento
	bp(Vector3.new(0.6, 0.6, 0.2), CFrame.new(0, -1.1, -2.4), Color3.fromRGB(255, 255, 180), nil, Enum.Material.Neon) -- faro

	-- Estela de velocidad
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.6, 0)
	a0.Parent = rear
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.6, 0)
	a1.Parent = rear
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.35
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 120, 40), Color3.fromRGB(255, 230, 80))
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Parent = rear

	model.Parent = char
end

local function setActive(plr, key, on)
	local s = state[plr]
	local char = plr.Character
	if not s or not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp then
		return
	end
	s.active[key] = on or nil

	local speed = CONFIG.VELOCIDAD_NORMAL
	if s.active.SpeedCoil then
		speed = CONFIG.VELOCIDAD_BOBINA
	end
	if s.active.Moto then
		speed = CONFIG.VELOCIDAD_MOTO
	end
	hum.WalkSpeed = speed

	if key == "GravityCoil" then
		local vf = hrp:FindFirstChild("FuerzaBobinaGravedad")
		if on and not vf then
			local att = hrp:FindFirstChild("RootAttachment") or Instance.new("Attachment", hrp)
			vf = Instance.new("VectorForce")
			vf.Name = "FuerzaBobinaGravedad"
			vf.Attachment0 = att
			vf.RelativeTo = Enum.ActuatorRelativeTo.World
			vf.ApplyAtCenterOfMass = true
			vf.Force = Vector3.new(0, hrp.AssemblyMass * workspace.Gravity * 0.6, 0)
			vf.Parent = hrp
		elseif not on and vf then
			vf:Destroy()
		end
	elseif key == "Moto" then
		local m = char:FindFirstChild("MotoModelo")
		if on and not m then
			buildBike(char, hrp)
		elseif not on and m then
			m:Destroy()
		end
	end
end

local function rocket(plr)
	local s = state[plr]
	local char = plr.Character
	if not s or not char then
		return
	end
	local now = os.clock()
	if (s.rocketReady or 0) > now then
		return
	end
	s.rocketReady = now + 4
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	impulse(hrp, hrp.CFrame.LookVector * 45 + Vector3.new(0, 70, 0), 0.25, false)
	local fx = Instance.new("ParticleEmitter")
	fx.Color = ColorSequence.new(Color3.fromRGB(255, 160, 0), Color3.fromRGB(255, 40, 0))
	fx.Rate = 200
	fx.Lifetime = NumberRange.new(0.2, 0.4)
	fx.Speed = NumberRange.new(10, 20)
	fx.EmissionDirection = Enum.NormalId.Bottom
	fx.Parent = hrp
	Debris:AddItem(fx, 0.6)
end

local function giveTool(plr, key)
	local info = ITEMS[key]
	local backpack = plr:FindFirstChildOfClass("Backpack")
	local char = plr.Character
	if not info or not backpack then
		return
	end
	if backpack:FindFirstChild(info.nombre) or (char and char:FindFirstChild(info.nombre)) then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name = info.nombre
	tool.ToolTip = info.tip
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	tool:SetAttribute("Item", key)
	tool.Equipped:Connect(function()
		setActive(plr, key, true)
	end)
	tool.Unequipped:Connect(function()
		setActive(plr, key, false)
	end)
	if key == "Cohete" then
		tool.Activated:Connect(function()
			rocket(plr)
		end)
	end
	tool.Parent = backpack
end

---------------------------------------------------------------------
-- JUGADORES, PROGRESO Y RESPAWN
---------------------------------------------------------------------
local store = nil
pcall(function()
	store = DataStoreService:GetDataStore(CONFIG.DATASTORE)
end)

local function notify(plr, text, color)
	local pg = plr:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "AvisoParkour"
	gui.ResetOnSpawn = false
	local tl = Instance.new("TextLabel")
	tl.AnchorPoint = Vector2.new(0.5, 0)
	tl.Position = UDim2.fromScale(0.5, 0.12)
	tl.Size = UDim2.fromScale(0.6, 0.08)
	tl.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
	tl.BackgroundTransparency = 0.2
	tl.TextColor3 = color or WHITE
	tl.TextScaled = true
	tl.Font = Enum.Font.FredokaOne
	tl.Text = text
	Instance.new("UICorner").Parent = tl
	tl.Parent = gui
	gui.Parent = pg
	Debris:AddItem(gui, 3)
end

local function save(plr)
	local s = state[plr]
	if not store or not s then
		return
	end
	local items = {}
	for k in s.items do
		table.insert(items, k)
	end
	local ok, err = pcall(function()
		store:SetAsync("u" .. plr.UserId, { r = s.respawn, rec = s.record, items = items })
	end)
	if not ok then
		warn("[ParkourCielo] No se pudo guardar: " .. tostring(err))
	end
end

local function stats(plr)
	return plr:FindFirstChild("leaderstats")
end

local function setNivel(plr, n)
	plr:SetAttribute("Nivel", n)
	local ls = stats(plr)
	if ls then
		ls.Nivel.Value = n
	end
end

respawnPlayer = function(plr)
	local s = state[plr]
	local char = plr.Character
	if not s or not char then
		return
	end
	local now = os.clock()
	if s.cooldown > now then
		return
	end
	s.cooldown = now + 1
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local cf = checkpointCF[s.respawn] or checkpointCF[0]
	if not hrp or not cf then
		return
	end
	hrp.AssemblyLinearVelocity = Vector3.zero
	char:PivotTo(cf)
	setNivel(plr, s.respawn)
end

onLevelReached = function(plr, L)
	local s = state[plr]
	if not s then
		return
	end
	local cur = plr:GetAttribute("Nivel") or 0
	if L <= cur then
		return
	end
	setNivel(plr, L)
	if L > s.record then
		s.record = L
		local ls = stats(plr)
		if ls then
			ls["Récord"].Value = L
		end
	end
	if L % CONFIG.RESPAWN_CADA == 0 then
		onCheckpoint(plr, L)
	end
end

onCheckpoint = function(plr, L)
	local s = state[plr]
	if not s or L <= s.respawn then
		return
	end
	s.respawn = L
	local ls = stats(plr)
	if ls then
		ls.Respawn.Value = L
	end
	if L >= CONFIG.TOTAL_NIVELES then
		notify(plr, "🏆 ¡HAS COMPLETADO LOS 500 NIVELES! 🏆", Color3.fromRGB(255, 220, 60))
	else
		notify(plr, "✅ ¡Respawn guardado en el nivel " .. L .. "!", Color3.fromRGB(120, 255, 150))
	end
	task.spawn(save, plr)
end

giveItem = function(plr, key)
	local s = state[plr]
	if not s then
		return
	end
	if not s.items[key] then
		s.items[key] = true
		notify(plr, "🎁 ¡Conseguiste: " .. ITEMS[key].nombre .. "! Equípalo desde tu barra", ITEMS[key].color)
		task.spawn(save, plr)
	end
	giveTool(plr, key)
end

local function onCharacter(plr, char)
	local s = state[plr]
	if not s then
		return
	end
	s.active = {}
	local hum = char:WaitForChild("Humanoid", 10)
	local hrp = char:WaitForChild("HumanoidRootPart", 10)
	if not hum or not hrp then
		return
	end
	hum.UseJumpPower = true
	hum.JumpPower = CONFIG.SALTO
	hum.WalkSpeed = CONFIG.VELOCIDAD_NORMAL
	plr:WaitForChild("Backpack", 10)
	for key in s.items do
		giveTool(plr, key)
	end
	while not checkpointCF[s.respawn] do
		task.wait(0.25)
	end
	task.wait()
	if char.Parent then
		char:PivotTo(checkpointCF[s.respawn])
		setNivel(plr, s.respawn)
	end
end

local function onPlayerAdded(plr)
	local s = { respawn = 0, record = 0, items = {}, active = {}, cooldown = 0 }
	if store then
		local ok, data = pcall(function()
			return store:GetAsync("u" .. plr.UserId)
		end)
		if ok and type(data) == "table" then
			local r = tonumber(data.r) or 0
			s.respawn = math.clamp(r - r % CONFIG.RESPAWN_CADA, 0, CONFIG.TOTAL_NIVELES)
			s.record = tonumber(data.rec) or 0
			if type(data.items) == "table" then
				for _, k in data.items do
					if ITEMS[k] then
						s.items[k] = true
					end
				end
			end
		end
	end
	state[plr] = s

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	for _, info in { { "Nivel", s.respawn }, { "Respawn", s.respawn }, { "Récord", s.record } } do
		local v = Instance.new("IntValue")
		v.Name = info[1]
		v.Value = info[2]
		v.Parent = ls
	end
	ls.Parent = plr
	plr:SetAttribute("Nivel", s.respawn)

	plr.CharacterAdded:Connect(function(char)
		onCharacter(plr, char)
	end)
	if plr.Character then
		task.spawn(onCharacter, plr, plr.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, plr in Players:GetPlayers() do
	task.spawn(onPlayerAdded, plr)
end

Players.PlayerRemoving:Connect(function(plr)
	save(plr)
	state[plr] = nil
	padCooldown[plr] = nil
end)

game:BindToClose(function()
	for _, plr in Players:GetPlayers() do
		save(plr)
	end
end)

---------------------------------------------------------------------
-- ANIMACIÓN DE OBSTÁCULOS (solo en los mundos donde hay jugadores)
---------------------------------------------------------------------
local function updateMover(m, t)
	local part = m.part
	if m.kind == "slide" then
		local a = m.w * t + m.phase
		part.CFrame = m.base + m.axis * (m.amp * math.sin(a))
		part.AssemblyLinearVelocity = m.axis * (m.amp * m.w * math.cos(a))
	elseif m.kind == "barrel" then
		local off = m.amp - ((t * m.speed + m.phase) % (2 * m.amp))
		part.CFrame = m.base * CFrame.new(0, 0, off) * CFrame.Angles(off / m.r, 0, 0)
		part.AssemblyLinearVelocity = Vector3.new(0, 0, -m.speed)
		part.AssemblyAngularVelocity = Vector3.new(-m.speed / m.r, 0, 0)
	elseif m.kind == "spinX" then
		part.CFrame = m.base * CFrame.Angles(m.w * t, 0, 0)
		part.AssemblyAngularVelocity = m.base.XVector * m.w
	elseif m.kind == "spinY" then
		part.CFrame = m.base * CFrame.Angles(0, m.w * t + m.phase, 0)
		part.AssemblyAngularVelocity = Vector3.new(0, m.w, 0)
	end
end

local activeWorlds = {}
task.spawn(function()
	while true do
		local set = {}
		for _, plr in Players:GetPlayers() do
			local w = math.floor((plr:GetAttribute("Nivel") or 0) / CONFIG.RESPAWN_CADA)
			set[w - 1], set[w], set[w + 1] = true, true, true
		end
		activeWorlds = set
		task.wait(1)
	end
end)

RunService.Heartbeat:Connect(function()
	local t = os.clock()
	for w in activeWorlds do
		local list = moversByWorld[w]
		if list then
			for _, m in list do
				updateMover(m, t)
			end
		end
	end
end)

-- Si caes al vacío vuelves al último respawn
task.spawn(function()
	while true do
		task.wait(0.3)
		for _, plr in Players:GetPlayers() do
			local s = state[plr]
			local char = plr.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if s and hrp then
				local limit = CONFIG.ALTURA_BASE - 40
				if built then
					local w = math.clamp(math.floor((plr:GetAttribute("Nivel") or 0) / CONFIG.RESPAWN_CADA), 0, #THEMES - 1)
					local wy = worldMinY[w] or CONFIG.ALTURA_BASE
					local cy = checkpointTopY[w * CONFIG.RESPAWN_CADA] or wy
					limit = math.min(wy, cy) - 40
				end
				if hrp.Position.Y < limit then
					respawnPlayer(plr)
				end
			end
		end
	end
end)

buildMap()
