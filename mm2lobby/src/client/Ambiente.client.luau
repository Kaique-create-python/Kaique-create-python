--!nonstrict
-- Lobby · ambiente no cliente.
-- 1. Reflexo nas poças: embaixo de cada poça o chão tem um buraco; aqui é montada uma cópia espelhada do que está
--    perto (lanternas, fonte, prédios, personagens), que aparece através da água. Funciona sem RTX em qualquer
--    aparelho; só as duas poças mais perto da câmera ficam ativas.
-- 2. Pisar na poça: som de passo na água (biblioteca licenciada do Roblox, ProSoundEffects), respingo e onda.
-- 3. Chamas das lanternas e velas tremendo.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

-- No jogo de verdade este script começa antes de o mapa terminar de chegar: espera tudo carregar e ainda ouve
-- o que chegar depois (poças, chamas e peças novas entram nas listas quando aparecem).
if not game:IsLoaded() then
	game.Loaded:Wait()
end
local camera = workspace.CurrentCamera
local lobby = workspace:WaitForChild("Lobby")

-- =====================================================================================================
-- Chamas
-- =====================================================================================================
local luzes = {}
local function registrarChama(chama: Instance)
	for _, luz in chama:GetDescendants() do
		if luz:IsA("Light") then
			table.insert(luzes, { luz = luz, base = luz.Brightness, semente = #luzes * 7.31 })
		end
	end
	if chama:IsA("BasePart") then
		table.insert(luzes, { peca = chama, base = chama.Transparency, semente = #luzes * 3.17 })
	end
end
for _, chama in CollectionService:GetTagged("Lobby_Chama") do
	registrarChama(chama)
end
CollectionService:GetInstanceAddedSignal("Lobby_Chama"):Connect(registrarChama)

-- =====================================================================================================
-- Poças: mundo espelhado
-- =====================================================================================================
local espelho = Instance.new("Folder")
espelho.Name = "ReflexosDasPocas"
espelho.Parent = camera

local function espelhar(cf: CFrame, plano: number, cunha: boolean?): CFrame
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	local m = CFrame.new(x, 2 * plano - y, z, r00, -r01, r02, -r10, r11, -r12, r20, -r21, r22)
	if cunha then
		m *= CFrame.Angles(0, 0, math.pi)
	end
	return m
end

local PULAR = { Agua = true, Piso = true, BordaMolhada = true, Area = true, Folha = true }
local CELULA = 32
local grade, pocas = {}, {}
local function celula(x: number, z: number): string
	return math.floor(x / CELULA) .. "," .. math.floor(z / CELULA)
end
local indexadas = {}
local aoChegarPeca: ((BasePart) -> ())? = nil -- definido junto do reflexo
local function indexar(item: Instance)
	if item:IsA("BasePart") and not indexadas[item] and not PULAR[item.Name] and not string.find(item.Name, "^Ground")
		and not string.find(item.Name, "^Walkway") then
		local chave = celula(item.Position.X, item.Position.Z)
		grade[chave] = grade[chave] or {}
		table.insert(grade[chave], item)
		indexadas[item] = chave
		if aoChegarPeca then
			aoChegarPeca(item)
		end
	end
end
local function desindexar(item: Instance)
	local chave = indexadas[item]
	if chave then
		indexadas[item] = nil
		local lista = grade[chave]
		local i = lista and table.find(lista, item)
		if i then
			table.remove(lista, i)
		end
	end
end
local function novaPoca(area: Instance)
	if area:IsA("BasePart") and not table.find(pocas, area) then
		table.insert(pocas, area)
	end
end
for _, area in CollectionService:GetTagged("Lobby_Poca") do
	novaPoca(area)
end
CollectionService:GetInstanceAddedSignal("Lobby_Poca"):Connect(novaPoca)
CollectionService:GetInstanceRemovedSignal("Lobby_Poca"):Connect(function(area)
	local i = table.find(pocas, area)
	if i then
		table.remove(pocas, i)
	end
end)
lobby.DescendantAdded:Connect(indexar)
lobby.DescendantRemoving:Connect(desindexar)
task.spawn(function()
	for i, item in lobby:GetDescendants() do
		indexar(item)
		if i % 2000 == 0 then
			task.wait()
		end
	end
end)

local copias = {} -- [original] = { copia, usos, plano }
local zonas = {} -- [poça] = { plano, partes }
local fila = {}
local total = 0
local LIMITE = 280
local function valeRefletir(parte: BasePart, plano: number, centro: Vector3): boolean
	if parte.Transparency >= 0.98 or not parte.Parent then
		return false
	end
	local cf, tam = parte.CFrame, parte.Size
	local _, _, _, _, _, _, r10, r11, r12 = cf:GetComponents()
	local meiaAltura = math.abs(r10) * tam.X / 2 + math.abs(r11) * tam.Y / 2 + math.abs(r12) * tam.Z / 2
	local baixo = cf.Position.Y - meiaAltura
	if baixo < plano + 0.05 and tam.Y < 3 then
		return false -- chão e coisas rasas não entram no reflexo
	end
	if (cf.Position - centro).Magnitude > 75 then
		return false
	end
	return math.max(tam.X, tam.Y, tam.Z) >= 1.2 or parte.Material == Enum.Material.Neon
end
local function copiar(parte: BasePart, plano: number)
	local ok, copia = pcall(function()
		return parte:Clone()
	end)
	if not ok or not copia then
		return nil
	end
	for _, filho in copia:GetDescendants() do
		if filho:IsA("Light") or filho:IsA("ParticleEmitter") or filho:IsA("Fire") or filho:IsA("Sound") or filho:IsA("BaseScript")
			or filho:IsA("ProximityPrompt") then
			filho:Destroy()
		end
	end
	copia.Anchored, copia.CanCollide, copia.CanQuery, copia.CanTouch, copia.CastShadow = true, false, false, false, false
	copia.CFrame = espelhar(parte.CFrame, plano, parte:IsA("WedgePart"))
	copia.Parent = espelho
	return copia
end
local function soltar(parte: BasePart)
	local e = copias[parte]
	if e then
		e.usos -= 1
		if e.usos <= 0 then
			if e.copia then
				e.copia:Destroy()
				total -= 1
			end
			copias[parte] = nil
		end
	end
end
local function ativar(poca: BasePart)
	local plano = poca:GetAttribute("Plano") or poca.Position.Y
	local centro = poca.Position
	local achadas = {}
	local cx, cz = math.floor(centro.X / CELULA), math.floor(centro.Z / CELULA)
	for dx = -3, 3 do
		for dz = -3, 3 do
			for _, parte in grade[(cx + dx) .. "," .. (cz + dz)] or {} do
				if valeRefletir(parte, plano, centro) then
					table.insert(achadas, parte)
				end
			end
		end
	end
	-- Primeiro o que brilha e o que está perto.
	table.sort(achadas, function(a, b)
		local ga = if a.Material == Enum.Material.Neon then 0 else 1
		local gb = if b.Material == Enum.Material.Neon then 0 else 1
		if ga ~= gb then
			return ga < gb
		end
		return (a.Position - centro).Magnitude < (b.Position - centro).Magnitude
	end)
	local zona = { plano = plano, partes = {} }
	for _, parte in achadas do
		local e = copias[parte]
		if e then
			e.usos += 1
		else
			copias[parte] = { usos = 1, plano = plano }
			table.insert(fila, parte)
		end
		table.insert(zona.partes, parte)
	end
	zonas[poca] = zona
end
-- Peça que chegou depois de a poça ficar ativa entra no reflexo dela também.
aoChegarPeca = function(parte: BasePart)
	for poca, zona in zonas do
		if not copias[parte] and valeRefletir(parte, zona.plano, poca.Position) then
			copias[parte] = { usos = 1, plano = zona.plano }
			table.insert(fila, parte)
			table.insert(zona.partes, parte)
		end
	end
end
local function desativar(poca: BasePart)
	local zona = zonas[poca]
	if zona then
		for _, parte in zona.partes do
			soltar(parte)
		end
		zonas[poca] = nil
	end
end

local relogioZonas = 0
local function passoReflexo(dt: number)
	relogioZonas -= dt
	if relogioZonas <= 0 then
		relogioZonas = 0.5
		local olho = camera.CFrame.Position
		local perto = {}
		for _, poca in pocas do
			local d = (poca.Position - olho).Magnitude
			if poca.Parent and d < 110 then
				table.insert(perto, { poca, d })
			end
		end
		table.sort(perto, function(a, b)
			return a[2] < b[2]
		end)
		local quer = {}
		for i = 1, math.min(2, #perto) do
			quer[perto[i][1]] = true
		end
		for poca in zonas do
			if not quer[poca] then
				desativar(poca)
			end
		end
		for poca in quer do
			if not zonas[poca] then
				ativar(poca)
			end
		end
	end
	local verba = 40
	while verba > 0 and #fila > 0 do
		local parte = table.remove(fila, 1)
		local e = copias[parte]
		if e and not e.copia and total < LIMITE then
			e.copia = copiar(parte, e.plano)
			if e.copia then
				total += 1
			end
		end
		verba -= 1
	end
end

-- Personagens refletidos: uma cópia por jogador perto de uma poça ativa, movida a cada quadro.
local corpos = {}
local function refletirPersonagens()
	local plano, centros = nil, {}
	for poca, zona in zonas do
		plano = zona.plano
		table.insert(centros, poca.Position)
	end
	local vivos = {}
	if plano then
		for _, outro in Players:GetPlayers() do
			local modelo = outro.Character
			local raiz = modelo and modelo:FindFirstChild("HumanoidRootPart")
			if raiz then
				local perto = false
				for _, c in centros do
					if (raiz.Position - c).Magnitude < 60 then
						perto = true
						break
					end
				end
				if perto then
					vivos[modelo] = true
					local corpo = corpos[modelo]
					if not corpo then
						local arquivavel = modelo.Archivable
						modelo.Archivable = true
						local ok, clone = pcall(function()
							return modelo:Clone()
						end)
						modelo.Archivable = arquivavel
						if ok and clone then
							local ligacoes, partes = {}, {}
							local originais, copiados = modelo:GetDescendants(), clone:GetDescendants()
							for i, item in copiados do
								if item:IsA("BasePart") then
									item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch, item.CastShadow = true, false, false, false, false
									local fonte = originais[i]
									if fonte and fonte.ClassName == item.ClassName and fonte.Name == item.Name and fonte.Name ~= "HumanoidRootPart" then
										table.insert(ligacoes, { fonte, item })
										table.insert(partes, item)
									else
										item.Transparency = 1
									end
								end
							end
							for _, item in copiados do
								if item:IsA("BaseScript") or item:IsA("Sound") or item:IsA("Light") or item:IsA("ParticleEmitter") then
									item:Destroy()
								end
							end
							local h = clone:FindFirstChildOfClass("Humanoid")
							if h then
								h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
								h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
								pcall(function()
									h.EvaluateStateMachine = false
								end)
							end
							clone.Name = "Reflexo de " .. modelo.Name
							clone.Parent = espelho
							corpo = { clone = clone, ligacoes = ligacoes, partes = partes, quadros = {} }
							corpos[modelo] = corpo
						end
					end
					if corpo then
						for i, l in corpo.ligacoes do
							corpo.quadros[i] = espelhar(l[1].CFrame, plano)
						end
						workspace:BulkMoveTo(corpo.partes, corpo.quadros, Enum.BulkMoveMode.FireCFrameChanged)
					end
				end
			end
		end
	end
	for modelo, corpo in corpos do
		if not vivos[modelo] then
			corpo.clone:Destroy()
			corpos[modelo] = nil
		end
	end
end

-- =====================================================================================================
-- Pisar na água
-- =====================================================================================================
local PASSOS = { 9117942768, 9117943121, 9117943083, 9117943465, 9117943611 } -- Puddle Impact Small Footsteps (PSE)
local PULO = { 9117940443, 9117940312 } -- Puddle Impact Big Puddle Splash (PSE)
local function dentroDaPoca(posicao: Vector3): (BasePart?, number?)
	for _, poca in pocas do
		local plano = poca:GetAttribute("Plano") or poca.Position.Y
		local local_ = poca.CFrame:PointToObjectSpace(posicao)
		local rx, rz = poca.Size.X / 2, poca.Size.Z / 2
		if (local_.X / rx) ^ 2 + (local_.Z / rz) ^ 2 < 0.85 and posicao.Y - plano < 4.5 and posicao.Y - plano > 0 then
			return poca, plano
		end
	end
	return nil
end
local function onda(posicao: Vector3, forte: boolean)
	local anel = Instance.new("Part")
	anel.Name = "Onda"
	anel.Shape = Enum.PartType.Cylinder
	anel.Anchored, anel.CanCollide, anel.CanQuery, anel.CanTouch, anel.CastShadow = true, false, false, false, false
	anel.Material = Enum.Material.Glass
	anel.Color = Color3.fromRGB(220, 235, 255)
	anel.Transparency = 0.55
	anel.Size = Vector3.new(0.02, 0.4, 0.4)
	anel.CFrame = CFrame.new(posicao) * CFrame.Angles(0, 0, math.rad(90))
	anel.Parent = espelho
	local final = if forte then 4.5 else 2.6
	TweenService:Create(anel, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.02, final, final), Transparency = 1 }):Play()
	task.delay(0.65, function()
		anel:Destroy()
	end)
end
local respingos = {}
local function respingo(raiz: BasePart, plano: number, forte: boolean)
	local lista = if forte then PULO else PASSOS
	local som = Instance.new("Sound")
	som.SoundId = "rbxassetid://" .. lista[math.random(1, #lista)]
	som.Volume = if forte then 0.8 else 0.55
	som.PlaybackSpeed = 0.92 + math.random() * 0.18
	som.RollOffMaxDistance = 60
	som.Parent = raiz
	som:Play()
	task.delay(3, function()
		som:Destroy()
	end)
	local pe = Vector3.new(raiz.Position.X, plano + 0.03, raiz.Position.Z)
	onda(pe, forte)
	local gotas = respingos[raiz]
	if not gotas or not gotas.Parent then
		local anexo = Instance.new("Attachment")
		anexo.Name = "Respingo"
		anexo.Parent = raiz
		gotas = Instance.new("ParticleEmitter")
		gotas.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		gotas.Color = ColorSequence.new(Color3.fromRGB(210, 228, 255))
		gotas.Size = NumberSequence.new(0.12, 0.04)
		gotas.Transparency = NumberSequence.new(0.2, 1)
		gotas.Lifetime = NumberRange.new(0.3, 0.55)
		gotas.Speed = NumberRange.new(4, 7)
		gotas.SpreadAngle = Vector2.new(35, 35)
		gotas.Acceleration = Vector3.new(0, -40, 0)
		gotas.EmissionDirection = Enum.NormalId.Top
		gotas.Rate = 0
		gotas.Parent = anexo
		respingos[raiz] = gotas
	end
	gotas.Parent.WorldPosition = pe
	gotas:Emit(if forte then 16 else 7)
end
local estadoPes = {} -- [raiz] = { relogio, noAr }
local function passoPes(dt: number)
	local olho = camera.CFrame.Position
	for _, outro in Players:GetPlayers() do
		local modelo = outro.Character
		local raiz = modelo and modelo:FindFirstChild("HumanoidRootPart")
		local humanoide = modelo and modelo:FindFirstChildOfClass("Humanoid")
		if raiz and humanoide and humanoide.Health > 0 and (raiz.Position - olho).Magnitude < 80 then
			local e = estadoPes[raiz] or { relogio = 0, noAr = false }
			estadoPes[raiz] = e
			local v = raiz.AssemblyLinearVelocity
			local noAr = math.abs(v.Y) > 4
			local poca, plano = dentroDaPoca(raiz.Position)
			if poca then
				if e.noAr and not noAr and v.Y > -1 then
					respingo(raiz, plano, true)
					e.relogio = 0.3
				end
				local rapidez = Vector3.new(v.X, 0, v.Z).Magnitude
				e.relogio -= dt
				if not noAr and rapidez > 2 and e.relogio <= 0 then
					respingo(raiz, plano, false)
					e.relogio = math.clamp(0.36 * 16 / rapidez, 0.22, 0.5)
				end
			end
			e.noAr = noAr
		end
	end
	for raiz in estadoPes do
		if not raiz.Parent then
			estadoPes[raiz] = nil
			respingos[raiz] = nil
		end
	end
end

RunService.Heartbeat:Connect(function(dt)
	local t = os.clock()
	for _, l in luzes do
		local n = math.noise(t * 5, l.semente)
		if l.luz then
			if l.luz.Parent then
				l.luz.Brightness = l.base * (0.86 + 0.14 * n + 0.04 * math.sin(t * 23 + l.semente))
			end
		elseif l.peca and l.peca.Parent then
			l.peca.Transparency = math.clamp(l.base + 0.12 * math.max(0, n), 0, 0.5)
		end
	end
	passoReflexo(dt)
	refletirPersonagens()
	passoPes(dt)
end)
