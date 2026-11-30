--!strict
-- Itens especiais dos ADMs. O Bob Místico é o boneco de neve do desenho (a malha do GLB que foi enviada para a conta
-- do dono): quem saca carrega o boneco no peito com os dois braços, e tocar atira o nariz de cenoura, que derruba
-- quem acertar (sem dano, só no lobby). ADM: o dono do jogo (ou cargo 254+ no grupo dono), os ids de Config.Admins
-- e qualquer um no Studio. O ADM dá e tira o boneco de outros pelo painel; quem ganha guarda no perfil.
local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Especiais = {}

local NOME_FERRAMENTA = "Bob Místico"

function Especiais.iniciar(ctx)
	local Config, Dados = ctx.Config, ctx.Dados
	local E = Config.Especiais
	local Modelos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Modelos"))
	local posicao = CFrame.new(E.posicaoBoneco[1], E.posicaoBoneco[2], E.posicaoBoneco[3])

	-- =================================================================================================
	-- Quem é ADM
	-- =================================================================================================
	local cacheAdm: { [Player]: boolean } = {}
	local function ehAdm(player: Player): boolean
		local salvo = cacheAdm[player]
		if salvo ~= nil then
			return salvo
		end
		local adm = RunService:IsStudio() or table.find(Config.Admins, player.UserId) ~= nil
		if not adm and game.CreatorType == Enum.CreatorType.User then
			adm = player.UserId == game.CreatorId
		elseif not adm and game.CreatorType == Enum.CreatorType.Group then
			local ok, cargo = pcall(player.GetRankInGroup, player, game.CreatorId)
			adm = ok and (cargo :: number) >= 254
		end
		cacheAdm[player] = adm
		return adm
	end
	Especiais.ehAdm = ehAdm

	local function temBoneco(player: Player): boolean
		if ehAdm(player) then
			return true
		end
		local data = Dados.de(player)
		return data ~= nil and data.especiais ~= nil and data.especiais.boneco == true
	end
	Especiais.temBoneco = temBoneco

	-- =================================================================================================
	-- A malha do Bob (carrega uma vez; se o Roblox não entregar, usa o boneco de peças de reserva)
	-- =================================================================================================
	local molde: Model? = nil
	local narizLocal = Vector3.new(0, 0.343, -0.79) -- ponta do nariz no espaço do boneco (já virado para -Z)
	task.spawn(function()
		for tentativa = 1, 6 do
			local ok, pacote = pcall(InsertService.LoadAsset, InsertService, E.modeloBoneco)
			if ok and pacote then
				local malha = pacote:FindFirstChildWhichIsA("MeshPart", true)
				if malha then
					local escala = E.alturaBoneco / malha.Size.Y
					local m = Instance.new("Model")
					m.Name = "BobMistico"
					malha.Name = "Corpo"
					malha.Size = malha.Size * escala
					-- O GLB olha para +X; gira para a frente de quem segura (-Z), centrado na origem.
					malha.CFrame = CFrame.Angles(0, math.rad(-90), 0)
					malha.Anchored = true
					malha.CanCollide = false
					malha.CanQuery = false
					malha.CanTouch = false
					malha.Parent = m
					m.PrimaryPart = malha
					narizLocal = Vector3.new(0, 0.1104 * escala, -0.2549 * escala)
					molde = m
					pacote:Destroy()
					-- Cópia para o cliente desenhar o Bob no painel do ADM.
					local vitrine = m:Clone()
					vitrine.Name = "BobMistico"
					vitrine.Parent = ReplicatedStorage:WaitForChild("Shared")
					return
				end
				pacote:Destroy()
			end
			warn("[Lobby] a malha do Bob Místico não carregou (tentativa " .. tentativa .. "):", pacote)
			task.wait(4)
		end
	end)
	local function novoBoneco(): Model
		if molde then
			return molde:Clone()
		end
		local reserva = Modelos.boneco()
		reserva.Name = "BobMistico"
		return reserva
	end

	-- =================================================================================================
	-- Ferramenta: sacar monta o boneco no peito (soldado na raiz), guardar tira
	-- =================================================================================================
	local function montar(personagem: Model)
		local raiz = personagem:FindFirstChild("HumanoidRootPart")
		if not raiz or not raiz:IsA("BasePart") or personagem:FindFirstChild("BobMistico") then
			return
		end
		local boneco = novoBoneco()
		local base = raiz.CFrame * posicao
		for _, p in boneco:GetDescendants() do
			if p:IsA("BasePart") then
				p.CFrame = base * p.CFrame
				p.Anchored = false
				p.Massless = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				local solda = Instance.new("WeldConstraint")
				solda.Part0 = raiz
				solda.Part1 = p
				solda.Parent = p
			end
		end
		local ponta = Instance.new("Attachment")
		ponta.Name = "NarizPonta"
		ponta.Parent = raiz
		ponta.CFrame = posicao * CFrame.new(narizLocal)
		boneco.Parent = personagem
		personagem:SetAttribute("Boneco", true)
	end
	local function desmontar(personagem: Model?)
		if not personagem then
			return
		end
		local b = personagem:FindFirstChild("BobMistico")
		if b then
			b:Destroy()
		end
		local raiz = personagem:FindFirstChild("HumanoidRootPart")
		local ponta = raiz and raiz:FindFirstChild("NarizPonta")
		if ponta then
			ponta:Destroy()
		end
		personagem:SetAttribute("Boneco", nil)
	end

	local function ferramenta(player: Player): Tool
		local tool = Instance.new("Tool")
		tool.Name = NOME_FERRAMENTA
		tool.ToolTip = "Toque para atirar o nariz de cenoura"
		tool.RequiresHandle = false
		tool.CanBeDropped = false
		tool:SetAttribute("Especial", "boneco")
		tool.Equipped:Connect(function()
			local c = player.Character
			if c then
				montar(c)
			end
		end)
		tool.Unequipped:Connect(function()
			desmontar(player.Character)
		end)
		tool.Destroying:Connect(function()
			if tool.Parent and tool.Parent == player.Character then
				desmontar(player.Character)
			end
		end)
		return tool
	end
	local function ferramentasDe(player: Player): { Tool }
		local lista = {}
		for _, lugar in { player:FindFirstChildOfClass("Backpack"), player.Character } do
			if lugar then
				for _, t in lugar:GetChildren() do
					if t:IsA("Tool") and t:GetAttribute("Especial") == "boneco" then
						table.insert(lista, t)
					end
				end
			end
		end
		return lista
	end
	local function entregar(player: Player)
		if #ferramentasDe(player) > 0 or player:GetAttribute("NaPartida") then
			return
		end
		local mochila = player:FindFirstChildOfClass("Backpack")
		if mochila then
			ferramenta(player).Parent = mochila
		end
	end
	local function recolher(player: Player)
		for _, t in ferramentasDe(player) do
			t:Destroy()
		end
		desmontar(player.Character)
	end
	function Especiais.guardar(player: Player)
		recolher(player)
	end
	function Especiais.devolver(player: Player)
		if temBoneco(player) then
			entregar(player)
		end
	end

	local function preparar(player: Player)
		player:SetAttribute("Adm", ehAdm(player) or nil)
		player:SetAttribute("Boneco", temBoneco(player) or nil)
		if temBoneco(player) and player.Character then
			task.defer(entregar, player)
		end
	end
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			task.wait(0.2)
			if temBoneco(player) then
				entregar(player)
			end
		end)
		preparar(player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(preparar, player)
	end
	Dados.aoCarregar(preparar)
	Players.PlayerRemoving:Connect(function(player)
		cacheAdm[player] = nil
	end)

	-- =================================================================================================
	-- Painel do ADM: dar e tirar o boneco (fica no perfil de quem ganhou)
	-- =================================================================================================
	local function alvoDe(adm: Player, userId: any): Player?
		if not ehAdm(adm) or type(userId) ~= "number" then
			return nil
		end
		return Players:GetPlayerByUserId(userId)
	end
	ctx.registrar("admDar", function(adm: Player, userId: any)
		local alvo = alvoDe(adm, userId)
		if not alvo then
			return
		end
		local data = Dados.de(alvo)
		if data then
			data.especiais = data.especiais or {}
			data.especiais.boneco = true
		end
		alvo:SetAttribute("Boneco", true)
		entregar(alvo)
		ctx.toast(adm, string.format("%s ganhou o Bob Místico.", alvo.DisplayName), "ok")
		if alvo ~= adm then
			ctx.toast(alvo, "Um ADM te deu o Bob Místico! Ele está na sua mochila.", "ok")
		end
		ctx.avisar(alvo, "especial", { item = "boneco", tem = true })
	end)
	ctx.registrar("admTirar", function(adm: Player, userId: any)
		local alvo = alvoDe(adm, userId)
		if not alvo or ehAdm(alvo) then
			return
		end
		local data = Dados.de(alvo)
		if data and data.especiais then
			data.especiais.boneco = nil
		end
		alvo:SetAttribute("Boneco", nil)
		recolher(alvo)
		ctx.toast(adm, string.format("O Bob Místico saiu de %s.", alvo.DisplayName), "info")
		ctx.avisar(alvo, "especial", { item = "boneco", tem = false })
	end)

	-- =================================================================================================
	-- Tiro: o nariz de cenoura sai voando (com um pouco de queda) e derruba quem acertar
	-- =================================================================================================
	local function som(pai: Instance, id: number, volume: number, alcance: number, velocidade: number?)
		local s = Instance.new("Sound")
		s.SoundId = "rbxassetid://" .. id
		s.Volume = volume
		s.PlaybackSpeed = velocidade or 1
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 8
		s.RollOffMaxDistance = alcance
		s.Parent = pai
		s:Play()
		task.delay(3, function()
			s:Destroy()
		end)
	end
	local function jogadorDe(parte: Instance): Player?
		local modelo = parte:FindFirstAncestorOfClass("Model")
		while modelo do
			local p = Players:GetPlayerFromCharacter(modelo)
			if p then
				return p
			end
			modelo = modelo:FindFirstAncestorOfClass("Model")
		end
		return nil
	end
	local recarga: { [Player]: number } = {}
	Players.PlayerRemoving:Connect(function(player)
		recarga[player] = nil
	end)
	ctx.registrar("boneco", function(player: Player, alvo: any)
		if typeof(alvo) ~= "Vector3" or player:GetAttribute("NaPartida") then
			return
		end
		local c = player.Character
		local raiz = c and c:FindFirstChild("HumanoidRootPart")
		if not c or not raiz or not raiz:IsA("BasePart") or not c:FindFirstChild("BobMistico") then
			return
		end
		local agora = os.clock()
		if agora < (recarga[player] or 0) then
			return
		end
		recarga[player] = agora + E.recargaBoneco
		local ponta = raiz:FindFirstChild("NarizPonta")
		local origem = if ponta and ponta:IsA("Attachment") then ponta.WorldPosition else raiz.Position + raiz.CFrame.LookVector * 2
		local direcao = (alvo :: Vector3) - origem
		if direcao.Magnitude < 1 or direcao.Unit:Dot(raiz.CFrame.LookVector) < -0.2 then
			direcao = raiz.CFrame.LookVector
		end
		direcao = direcao.Unit
		som(raiz, Config.Sons.bonecoPop, 0.9, 60, 1 + math.random() * 0.15)
		ctx.avisarTodos("bonecoTiro", { quem = player.UserId })

		local cenoura = Modelos.cenoura()
		local centro = cenoura.PrimaryPart :: BasePart
		for _, p in cenoura:GetDescendants() do
			if p:IsA("BasePart") then
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				if p ~= centro then
					p.Anchored = false
					p.Massless = true
					local solda = Instance.new("WeldConstraint")
					solda.Part0 = centro
					solda.Part1 = p
					solda.Parent = p
				end
			end
		end
		centro.Anchored = true
		centro.CFrame = CFrame.lookAt(origem, origem + direcao)
		cenoura.Parent = workspace
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { c, cenoura }
		local pos, vel = origem, direcao * E.velocidadeCenoura
		local percorrido = 0
		local conexao: RBXScriptConnection
		local function sumir(depois: number)
			task.delay(depois, function()
				cenoura:Destroy()
			end)
		end
		conexao = RunService.Heartbeat:Connect(function(dt)
			vel += Vector3.new(0, -E.quedaCenoura * dt, 0)
			local passo = vel * dt
			local r = workspace:Raycast(pos, passo, params)
			if r then
				conexao:Disconnect()
				local fixo = CFrame.lookAt(r.Position, r.Position + vel) * CFrame.new(0, 0, 0.15)
				centro.CFrame = fixo
				ctx.avisarTodos("neve", { onde = r.Position, normal = r.Normal })
				local atingido = jogadorDe(r.Instance)
				if atingido and atingido ~= player and not atingido:GetAttribute("NaPartida") then
					som(r.Instance, Config.Sons.bonecoNeve, 1, 70)
					ctx.avisar(atingido, "bonecoAcerto", { direcao = vel.Unit, quem = player.DisplayName })
					-- A cenoura fica espetada em quem levou.
					centro.Anchored = false
					centro.Massless = true
					local solda = Instance.new("WeldConstraint")
					solda.Part0 = r.Instance :: BasePart
					solda.Part1 = centro
					solda.Parent = centro
					sumir(4)
				else
					som(centro, Config.Sons.bonecoChao, 2, 50)
					sumir(3)
				end
				return
			end
			pos += passo
			percorrido += passo.Magnitude
			centro.CFrame = CFrame.lookAt(pos, pos + vel)
			if percorrido > E.alcanceCenoura then
				conexao:Disconnect()
				cenoura:Destroy()
			end
		end)
	end)
end

return Especiais
