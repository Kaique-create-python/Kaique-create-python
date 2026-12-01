--!strict
-- Partida (estilo detetive): um assassino com faca, um xerife com revólver, o resto inocente. O mapa sai de
-- ServerStorage.Mapas, os jogadores vão para os pontos de nascimento da vila, moedas aparecem pelo mapa e vão para
-- o saco de cada um (até 40). Inocentes vencem se o assassino morrer ou o tempo acabar; o assassino vence se não
-- sobrar ninguém. Se o xerife acertar um inocente, ele também morre e o revólver cai no chão: qualquer inocente
-- pode pegar e virar herói. Com poucos jogadores, a partida completa com bots (services/Bots): eles entram nos papéis,
-- morrem e matam pelas mesmas ações daqui. Sem bots e com um jogador só, a rodada vira treino.
-- Toda decisão é do servidor; o cliente só manda "golpe", "lançar" e "tiro" com a mira.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Partida = {}

-- Ids dos sons em Config.Sons (o tiro e o corte foram enviados para a conta do dono; o resto é da biblioteca).
local SONS = {} :: { [string]: number }

local function som(pai: Instance, id: number, volume: number, alcance: number?, velocidade: number?)
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Volume = volume
	s.PlaybackSpeed = velocidade or 1
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 8
	s.RollOffMaxDistance = alcance or 90
	s.Parent = pai
	s:Play()
	task.delay(4, function()
		s:Destroy()
	end)
end

type Estado = {
	papel: { [Player]: string },
	vivo: { [Player]: boolean },
	saco: { [Player]: number },
	abates: { [Player]: number },
	recarga: { [Player]: { [string]: number } },
	treino: boolean,
	fim: number,
	acabou: string?,
	motivo: string?,
	heroi: Player?,
	assassino: Player?,
	xerife: Player?,
	quemMatouAssassino: Player?,
	mapa: Model?,
	moedas: { BasePart },
	spots: { BasePart },
	armaCaida: Model?,
	conexoes: { RBXScriptConnection },
}

function Partida.iniciar(ctx)
	local Config, Itens, Dados = ctx.Config, ctx.Itens, ctx.Dados
	local P = Config.Partida
	for nome, id in Config.Sons do
		SONS[nome] = id
	end
	local Modelos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Modelos"))
	local mapas = ServerStorage:WaitForChild("Mapas", 10)
	local estado: Estado? = nil
	local preparado: Model? = nil
	local luzOriginal: { [string]: any } = {}

	-- =================================================================================================
	-- Ferramentas: a faca e o revólver com a skin equipada (peças do catálogo soldadas no cabo).
	-- =================================================================================================
	local function ferramenta(player: Player, tipo: string): Tool
		local data = Dados.de(player)
		local id = data and data.equipado[tipo] or Itens.PADRAO[tipo]
		local item = Itens.POR_ID[id] or Itens.POR_ID[Itens.PADRAO[tipo]]
		local tool = Instance.new("Tool")
		tool.Name = if tipo == "faca" then "Faca" else "Revólver"
		tool.ToolTip = item.nome
		tool.CanBeDropped = false
		tool.RequiresHandle = true
		tool:SetAttribute("Arma", tipo)
		tool:SetAttribute("Item", item.id)
		local cabo = Instance.new("Part")
		cabo.Name = "Handle"
		cabo.Size = Vector3.new(0.3, 0.3, 0.3)
		cabo.Transparency = 1
		cabo.CanCollide = false
		cabo.CanQuery = false
		cabo.Massless = true
		cabo.CFrame = CFrame.new()
		cabo.Parent = tool
		local modelo = Modelos.criar(item)
		local pegada = modelo:FindFirstChild("Cabo")
		local centro = if pegada and pegada:IsA("BasePart") then pegada.Position else Vector3.zero
		-- O modelo é deitado em +X (lâmina/cano): vira +Z do cabo, com a pegada na origem.
		local giro = CFrame.Angles(0, -math.pi / 2, 0)
		for _, p in modelo:GetDescendants() do
			if p:IsA("BasePart") then
				p.CFrame = giro * (CFrame.new(-centro) * p.CFrame)
				p.Anchored = false
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.Massless = true
				local solda = Instance.new("WeldConstraint")
				solda.Part0 = cabo
				solda.Part1 = p
				solda.Parent = p
			end
		end
		modelo.Name = "Visual"
		modelo.Parent = tool
		-- Pegada: o revólver segue o braço (cano para a frente com o braço esticado); a faca fica de lâmina para cima com
		-- o braço esticado para a frente, como no jogo de mistério clássico (90°: a lâmina vai para o -Z da mão).
		local a = if tipo == "faca" then math.rad(90) else 0
		local c, s = math.cos(a), math.sin(a)
		tool.Grip = CFrame.new(0, 0, 0, -1, 0, 0, 0, c, s, 0, s, -c)
		return tool
	end

	local function tirarArmas(player: Player)
		for _, lugar in { player:FindFirstChildOfClass("Backpack"), player.Character } do
			if lugar then
				for _, t in lugar:GetChildren() do
					if t:IsA("Tool") and t:GetAttribute("Arma") then
						t:Destroy()
					end
				end
			end
		end
	end

	local function darArma(player: Player, tipo: string)
		local mochila = player:FindFirstChildOfClass("Backpack")
		if mochila then
			ferramenta(player, tipo).Parent = mochila
		end
	end

	local function raizDe(player: Player): BasePart?
		local c = player.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		return if r and r:IsA("BasePart") then r else nil
	end
	local function humanoideDe(player: Player): Humanoid?
		local c = player.Character
		return c and c:FindFirstChildOfClass("Humanoid") or nil
	end
	local function jogadorDe(parte: Instance): Player?
		local modelo = parte:FindFirstAncestorOfClass("Model")
		while modelo do
			local p = Players:GetPlayerFromCharacter(modelo)
			if p then
				return p
			end
			local bot = ctx.Bots and ctx.Bots.dePersonagem and ctx.Bots.dePersonagem(modelo)
			if bot then
				return bot :: any
			end
			modelo = modelo:FindFirstAncestorOfClass("Model")
		end
		return nil
	end

	-- =================================================================================================
	-- Mortes, revólver caído e fim
	-- =================================================================================================
	local verificar: () -> ()

	local function soltarArma(e: Estado, onde: Vector3)
		if e.armaCaida then
			e.armaCaida:Destroy()
		end
		local m = Instance.new("Model")
		m.Name = "RevolverCaido"
		local item = Itens.POR_ID[Itens.PADRAO.arma]
		local visual = Modelos.criar(item)
		local giro = math.random() * math.pi * 2
		for _, p in visual:GetDescendants() do
			if p:IsA("BasePart") then
				p.CFrame = CFrame.new(onde.X, onde.Y - 2.6, onde.Z) * CFrame.Angles(0, giro, 0) * CFrame.Angles(math.rad(90), 0, 0) * p.CFrame
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
			end
		end
		visual.Parent = m
		local brilho = Instance.new("Highlight")
		brilho.FillColor = Color3.fromRGB(110, 170, 255)
		brilho.OutlineColor = Color3.fromRGB(200, 225, 255)
		brilho.FillTransparency = 0.55
		brilho.Parent = m
		m:SetAttribute("Onde", onde)
		m.Parent = e.mapa or workspace
		e.armaCaida = m
		ctx.avisarTodos("armaCaida", { onde = onde })
	end

	local function matar(e: Estado, vitima: Player, autor: Player?, como: string)
		if not e.vivo[vitima] then
			return
		end
		e.vivo[vitima] = false
		local raiz = raizDe(vitima)
		local onde = if raiz then raiz.Position else nil
		local h = humanoideDe(vitima)
		if raiz then
			som(raiz, SONS.queda, 0.8, 60)
			if como == "faca" then
				som(raiz, SONS.corte, 0.75, 45, 0.82)
			end
		end
		if h and h.Health > 0 then
			h.Health = 0
		end
		vitima:SetAttribute("NaPartida", false)
		local papel = e.papel[vitima]
		if autor and autor ~= vitima then
			e.abates[autor] = (e.abates[autor] or 0) + 1
			if papel == "assassino" then
				e.quemMatouAssassino = autor
			end
		end
		ctx.avisar(vitima, "eliminado", { como = como })
		if (papel == "xerife" or papel == "heroi") and onde and not e.treino then
			soltarArma(e, onde)
		end
		tirarArmas(vitima)
		if ctx.Bots and ctx.Bots.aoMorrer then
			ctx.Bots.aoMorrer(vitima, autor, onde)
		end
		verificar()
	end

	local function encerrar(e: Estado, vencedor: string, motivo: string)
		if not e.acabou then
			e.acabou = vencedor
			e.motivo = motivo
		end
	end

	verificar = function()
		local e = estado
		if not e or e.acabou or e.treino then
			return
		end
		local assassinoVivo = e.assassino ~= nil and e.vivo[e.assassino :: Player] == true
		local outrosVivos = 0
		for player, vivo in e.vivo do
			if vivo and player ~= e.assassino then
				outrosVivos += 1
			end
		end
		if not assassinoVivo then
			encerrar(e, "inocentes", if e.quemMatouAssassino then "O assassino foi pego." else "O assassino saiu da partida.")
		elseif outrosVivos == 0 then
			encerrar(e, "assassino", "Não sobrou ninguém.")
		else
			-- Só sobraram bots: quem morreu não fica esperando o fim (a vitória vai para o assassino bot, que estava ganhando).
			local humanosVivos, temBots = 0, false
			for ator, vivo in e.vivo do
				if typeof(ator) == "Instance" then
					if vivo then
						humanosVivos += 1
					end
				else
					temBots = true
				end
			end
			if temBots and humanosVivos == 0 then
				encerrar(e, "assassino", "Só sobraram bots na partida.")
			end
		end
	end

	-- =================================================================================================
	-- Ações dos jogadores (faca, faca lançada, tiro)
	-- =================================================================================================
	local function pronto(e: Estado, player: Player, acao: string, espera: number): boolean
		local agora = os.clock()
		e.recarga[player] = e.recarga[player] or {}
		if agora < (e.recarga[player][acao] or 0) then
			return false
		end
		e.recarga[player][acao] = agora + espera
		return true
	end
	local function segurando(player: Player, tipo: string): Tool?
		local c = player.Character
		local t = c and c:FindFirstChildOfClass("Tool")
		return if t and t:GetAttribute("Arma") == tipo then t else nil
	end
	local function filtro(e: Estado, extra: { Instance }?): RaycastParams
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local lista: { Instance } = {}
		for _, m in e.moedas do
			table.insert(lista, m)
		end
		if e.armaCaida then
			table.insert(lista, e.armaCaida)
		end
		for _, x in extra or {} do
			table.insert(lista, x)
		end
		params.FilterDescendantsInstances = lista
		params.IgnoreWater = true
		return params
	end

	local function golpe(player: Player)
		local e = estado
		if not e or e.acabou or not e.vivo[player] then
			return
		end
		local podeFaca = e.papel[player] == "assassino" or e.treino
		if not podeFaca or not segurando(player, "faca") or not pronto(e, player, "golpe", P.recargaGolpe) then
			return
		end
		local raiz = raizDe(player)
		if not raiz then
			return
		end
		som(raiz, SONS.corte, 0.7, 55)
		ctx.avisarTodos("golpe", { quem = player.UserId })
		local melhor, distancia = nil, P.alcanceGolpe
		for outro, vivo in e.vivo do
			local r = raizDe(outro)
			if vivo and outro ~= player and r then
				local d = r.Position - raiz.Position
				local frente = raiz.CFrame.LookVector:Dot(d.Unit)
				if d.Magnitude < distancia and (frente > 0 or d.Magnitude < 2.2) then
					melhor, distancia = outro, d.Magnitude
				end
			end
		end
		if melhor then
			matar(e, melhor, player, "faca")
		end
	end
	ctx.registrar("facaGolpe", golpe)

	local function lancarFaca(player: Player, direcao: any)
		local e = estado
		if not e or e.acabou or not e.vivo[player] or typeof(direcao) ~= "Vector3" or direcao.Magnitude < 0.5 then
			return
		end
		local podeFaca = e.papel[player] == "assassino" or e.treino
		local tool = segurando(player, "faca")
		if not podeFaca or not tool or not pronto(e, player, "lancar", P.recargaLancar) then
			return
		end
		local raiz = raizDe(player)
		if not raiz then
			return
		end
		direcao = (direcao :: Vector3).Unit
		som(raiz, SONS.lancar, 0.7, 70)
		som(raiz, SONS.corte, 0.45, 50, 1.25)
		ctx.avisarTodos("lancar", { quem = player.UserId })
		local item = Itens.POR_ID[tool:GetAttribute("Item") :: string] or Itens.POR_ID[Itens.PADRAO.faca]
		local faca = Modelos.criar(item)
		faca.Name = "FacaLancada"
		-- Tudo soldado na peça do centro: mover só ela manda um CFrame por quadro, não um por peça da faca.
		local centroFaca = faca.PrimaryPart :: BasePart
		for _, p in faca:GetDescendants() do
			if p:IsA("BasePart") then
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CastShadow = false
				if p ~= centroFaca then
					p.Anchored = false
					p.Massless = true
					local solda = Instance.new("WeldConstraint")
					solda.Part0 = centroFaca
					solda.Part1 = p
					solda.Parent = p
				end
			end
		end
		centroFaca.Anchored = true
		faca.Parent = e.mapa or workspace
		local pos = raiz.Position + Vector3.new(0, 1.2, 0) + direcao * 2
		local percorrido = 0
		local params = filtro(e, { player.Character :: Instance, faca })
		local giro = 0
		local conexao: RBXScriptConnection
		local function pousar(cf: CFrame)
			centroFaca.CFrame = cf
		end
		conexao = RunService.Heartbeat:Connect(function(dt)
			if estado ~= e or e.acabou then
				conexao:Disconnect()
				faca:Destroy()
				return
			end
			local passo = P.velocidadeFaca * dt
			local r = workspace:Raycast(pos, direcao * passo, params)
			giro += dt * 20
			if r then
				conexao:Disconnect()
				local alvo = jogadorDe(r.Instance)
				if alvo and e.vivo[alvo] and alvo ~= player then
					if not e.treino then
						matar(e, alvo, player, "faca")
					end
					faca:Destroy()
				else
					-- Crava na parede e some depois.
					pousar(CFrame.lookAt(r.Position, r.Position + direcao) * CFrame.Angles(0, math.rad(90), 0))
					task.delay(3, function()
						faca:Destroy()
					end)
				end
				return
			end
			pos += direcao * passo
			percorrido += passo
			pousar(CFrame.lookAt(pos, pos + direcao) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, -giro))
			if percorrido > P.alcanceFaca then
				conexao:Disconnect()
				faca:Destroy()
			end
		end)
		table.insert(e.conexoes, conexao)
	end
	ctx.registrar("facaLancar", lancarFaca)

	local function atirar(player: Player, alvo: any, alvoId: any)
		local e = estado
		if not e or e.acabou or not e.vivo[player] or typeof(alvo) ~= "Vector3" then
			return
		end
		local papel = e.papel[player]
		local podeAtirar = papel == "xerife" or papel == "heroi" or e.treino
		local tool = segurando(player, "arma")
		if not podeAtirar or not tool or not pronto(e, player, "tiro", P.recargaTiro) then
			return
		end
		local raiz = raizDe(player)
		local cabeca = player.Character and player.Character:FindFirstChild("Head")
		if not raiz or not cabeca or not cabeca:IsA("BasePart") then
			return
		end
		local origem = cabeca.Position
		local direcao = (alvo :: Vector3) - origem
		if direcao.Magnitude < 0.5 then
			return
		end
		direcao = direcao.Unit * P.alcanceTiro
		local r: any = workspace:Raycast(origem, direcao, filtro(e, { player.Character :: Instance }))
		-- Ajuda de mira: o cliente diz em quem mirou. Aqui a pessoa aparece um pouco atrasada (rede), então o tiro
		-- conta nela se ela está perto da linha do tiro e à vista da cabeça de quem atirou (nada no caminho).
		if type(alvoId) == "number" then
			local outro: any = if alvoId < 0 then (ctx.Bots and ctx.Bots.porId and ctx.Bots.porId(alvoId)) else Players:GetPlayerByUserId(alvoId)
			local rOutro = if outro and outro ~= player and e.vivo[outro] then raizDe(outro) else nil
			if outro and rOutro then
				local paraEle = rOutro.Position - origem
				local frente = paraEle:Dot(direcao.Unit)
				local lateral = (paraEle - direcao.Unit * frente).Magnitude
				local antes = if r then (r.Position - origem).Magnitude else math.huge
				if frente > 0 and frente < P.alcanceTiro and lateral <= P.ajudaMira and paraEle.Magnitude <= antes + 4 then
					local bloqueio = workspace:Raycast(origem, paraEle, filtro(e, { player.Character :: Instance, outro.Character :: Instance }))
					if not bloqueio then
						r = { Instance = rOutro, Position = rOutro.Position }
					end
				end
			end
		end
		local fimTiro = if r then r.Position else origem + direcao
		local cano = tool:FindFirstChild("Boca", true) or tool:FindFirstChild("Cano", true)
		local de = if cano and cano:IsA("BasePart") then cano.Position else origem
		som(raiz, SONS.tiro, 0.55, 180)
		ctx.avisarTodos("tiro", { de = de, ate = fimTiro, quem = player.UserId })
		if not r or e.treino then
			return
		end
		local atingido = jogadorDe(r.Instance)
		if not atingido or atingido == player or not e.vivo[atingido] then
			return
		end
		if e.papel[atingido] == "assassino" then
			matar(e, atingido, player, "tiro")
		else
			-- Acertou um inocente: os dois morrem e o revólver cai.
			matar(e, atingido, player, "tiro")
			matar(e, player, nil, "castigo")
			ctx.toast(player, "Você acertou um inocente.", "erro")
		end
	end
	ctx.registrar("tiro", atirar)
	-- Os bots usam as mesmas ações (mesmas regras e recargas) e olham o estado da partida.
	Partida.acoes = { golpe = golpe, lancar = lancarFaca, tiro = atirar }
	function Partida.estadoAtual()
		return estado
	end

	-- =================================================================================================
	-- Rodada
	-- =================================================================================================
	-- Copia o mapa para o Workspace no anúncio (dá tempo de chegar aos celulares antes de a partida começar).
	function Partida.preparar(slot: number): boolean
		if preparado then
			preparado:Destroy()
			preparado = nil
		end
		local nome = P.mapas[slot] or P.mapas[1]
		local origem = mapas and mapas:FindFirstChild(nome)
		if not origem or not origem:IsA("Model") then
			warn("[Lobby] mapa não encontrado:", nome)
			return false
		end
		local copia = origem:Clone()
		copia.Name = "MapaAtual"
		copia.Parent = workspace
		preparado = copia
		if ctx.Bots and ctx.Bots.preparar then
			ctx.Bots.preparar(#Players:GetPlayers())
		end
		return true
	end

	-- Preset de luz da opção votada ("Atmosphere.Density" mexe no filho do Lighting).
	local function alvoDe(chave: string): (Instance?, string)
		local filho, prop = string.match(chave, "^(%w+)%.(%w+)$")
		if filho then
			return Lighting:FindFirstChildOfClass(filho), prop :: string
		end
		return Lighting, chave
	end
	local function iluminar(slot: number)
		local preset = P.iluminacao[slot]
		if not preset then
			return
		end
		for chave, valor in preset do
			local alvo, prop = alvoDe(chave)
			if alvo then
				if luzOriginal[chave] == nil then
					luzOriginal[chave] = (alvo :: any)[prop]
				end
				(alvo :: any)[prop] = valor
			end
		end
	end
	local function restaurarLuz()
		for chave, valor in luzOriginal do
			local alvo, prop = alvoDe(chave)
			if alvo then
				(alvo :: any)[prop] = valor
			end
		end
		table.clear(luzOriginal)
	end

	local function embaralhar<T>(lista: { T }): { T }
		for i = #lista, 2, -1 do
			local j = math.random(1, i)
			lista[i], lista[j] = lista[j], lista[i]
		end
		return lista
	end

	local function novaMoeda(e: Estado)
		if #e.moedas >= P.moedasNoMapa or #e.spots == 0 then
			return
		end
		local spot = e.spots[math.random(1, #e.spots)]
		for _, m in e.moedas do
			if (m.Position - spot.Position).Magnitude < 1 then
				return
			end
		end
		local moeda = Instance.new("Part")
		moeda.Name = "Moeda"
		moeda.Shape = Enum.PartType.Cylinder
		moeda.Size = Vector3.new(0.22, 1.5, 1.5)
		moeda.CFrame = CFrame.new(spot.Position + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, 0, math.rad(90))
		moeda.Color = Color3.fromRGB(236, 190, 80)
		moeda.Material = Enum.Material.Metal
		moeda.Anchored = true
		moeda.CanCollide = false
		moeda.CanQuery = false
		moeda.CanTouch = false
		moeda:AddTag("MoedaPartida")
		local luz = Instance.new("PointLight")
		luz.Color, luz.Range, luz.Brightness = Color3.fromRGB(255, 210, 120), 5, 0.6
		luz.Parent = moeda
		moeda.Parent = e.mapa
		table.insert(e.moedas, moeda)
	end

	-- Roda a partida até alguém vencer ou o tempo acabar. aoMudarFim(novo) avisa a Rodada do relógio.
	function Partida.rodar(slot: number, aoMudarFim: ((number) -> ())?)
		local mapa = preparado
		if not mapa then
			return { vencedor = "ninguem", motivo = "O mapa não carregou." }
		end
		local roster = {}
		for _, player in Players:GetPlayers() do
			local h = humanoideDe(player)
			if h and h.Health > 0 and raizDe(player) then
				table.insert(roster, player)
			end
		end
		if #roster == 0 then
			return { vencedor = "ninguem", motivo = "Ninguém entrou." }
		end
		local humanos = #roster
		local bots = if ctx.Bots and ctx.Bots.paraPartida then ctx.Bots.paraPartida(humanos) else {}
		for _, bot in bots do
			table.insert(roster, bot)
		end
		local treino = #bots == 0 and humanos < Config.Rodada.minimoJogadores
		local e: Estado = {
			papel = {}, vivo = {}, saco = {}, abates = {}, recarga = {}, treino = treino, fim = os.clock() + (if treino then P.duracaoTreino else P.duracao),
			acabou = nil, motivo = nil, heroi = nil, assassino = nil, xerife = nil, quemMatouAssassino = nil, mapa = mapa, moedas = {}, spots = {},
			armaCaida = nil, conexoes = {},
		}
		estado = e
		for _, d in mapa:GetDescendants() do
			if d:IsA("BasePart") and d.Parent and d.Parent.Name == "MoedaSpots" then
				table.insert(e.spots, d)
			end
		end
		iluminar(slot)
		-- Papéis.
		embaralhar(roster)
		for i, player in roster do
			local papel = if treino then "treino" elseif i == 1 then "assassino" elseif i == 2 then "xerife" else "inocente"
			e.papel[player] = papel
			e.vivo[player] = true
			e.saco[player] = 0
			player:SetAttribute("Papel", papel)
			player:SetAttribute("NaPartida", true)
		end
		e.assassino = if treino then nil else roster[1]
		e.xerife = if treino then nil else roster[2]
		-- Nascimento na vila.
		local pontos = {}
		for _, d in mapa:GetDescendants() do
			if d:IsA("BasePart") and d.Parent and d.Parent.Name == "Spawns" then
				table.insert(pontos, d)
			end
		end
		embaralhar(pontos)
		for i, player in roster do
			local ponto = pontos[((i - 1) % math.max(1, #pontos)) + 1]
			local c = player.Character
			if c and ponto then
				c:PivotTo(CFrame.new(ponto.Position + Vector3.new(0, 3.5, 0)) * ponto.CFrame.Rotation)
			end
			tirarArmas(player)
			-- Itens especiais (o Bob Místico) ficam guardados durante a partida e voltam no lobby.
			if ctx.Especiais and ctx.Especiais.guardar and typeof(player) == "Instance" then
				ctx.Especiais.guardar(player)
			end
			if treino then
				darArma(player, "faca")
				darArma(player, "arma")
			elseif e.papel[player] == "assassino" then
				darArma(player, "faca")
			elseif e.papel[player] == "xerife" then
				darArma(player, "arma")
			end
			ctx.avisar(player, "papel", { papel = e.papel[player], mapa = P.mapas[slot] or P.mapas[1], duracao = e.fim - os.clock(),
				maxMoedas = P.maxMoedas, bots = #bots })
		end
		if #bots > 0 and ctx.Bots.comecar then
			ctx.Bots.comecar(e)
		end
		if aoMudarFim then
			aoMudarFim(e.fim)
		end
		-- Quem morre por outro motivo (cair do mapa, resetar) sai da partida.
		for _, player in roster do
			local h = humanoideDe(player)
			if h then
				table.insert(e.conexoes, h.Died:Connect(function()
					if estado == e and e.vivo[player] then
						matar(e, player, nil, "queda")
					end
				end))
			end
		end
		table.insert(e.conexoes, Players.PlayerRemoving:Connect(function(player)
			if estado == e and e.vivo[player] ~= nil then
				e.vivo[player] = false
				if player == e.assassino and not e.acabou then
					encerrar(e, "inocentes", "O assassino saiu da partida.")
				end
				verificar()
			end
		end))
		-- Laço: moedas, revólver caído, queda do mapa e o relógio.
		local relogioMoeda = 0
		local pisoMinimo = (mapa:GetAttribute("PisoMinimo") :: number?) or (mapa:GetPivot().Position.Y - 40)
		while not e.acabou do
			local dt = task.wait(0.15)
			if os.clock() >= e.fim then
				encerrar(e, if e.treino then "treino" else "inocentes", if e.treino then "Fim do treino." else "O tempo acabou e os inocentes sobreviveram.")
				break
			end
			relogioMoeda -= dt
			if relogioMoeda <= 0 then
				relogioMoeda = P.moedaIntervalo
				novaMoeda(e)
			end
			for player, vivo in e.vivo do
				local raiz = raizDe(player)
				if vivo and raiz then
					if raiz.Position.Y < pisoMinimo then
						matar(e, player, nil, "queda")
					else
						for i = #e.moedas, 1, -1 do
							local m = e.moedas[i]
							if (m.Position - raiz.Position).Magnitude < 3.6 and e.saco[player] < P.maxMoedas then
								table.remove(e.moedas, i)
								som(raiz, SONS.moeda, 0.4, 25, 1.4)
								m.Transparency = 1
								task.delay(0.5, function()
									m:Destroy()
								end)
								e.saco[player] += 1
								ctx.avisar(player, "moedaPartida", { saco = e.saco[player], max = P.maxMoedas })
							end
						end
						-- Revólver caído: o primeiro inocente vivo que chegar perto pega.
						local caida = e.armaCaida
						local onde = caida and caida:GetAttribute("Onde")
						if caida and typeof(onde) == "Vector3" and e.papel[player] == "inocente" and (onde - raiz.Position).Magnitude < 4 then
							caida:Destroy()
							e.armaCaida = nil
							e.papel[player] = "heroi"
							e.heroi = player
							player:SetAttribute("Papel", "heroi")
							darArma(player, "arma")
							som(raiz, SONS.pegar, 0.8, 40)
							ctx.avisar(player, "papel", { papel = "heroi", mapa = P.mapas[slot] or P.mapas[1], duracao = e.fim - os.clock(), troca = true,
								maxMoedas = P.maxMoedas })
							ctx.avisarTodos("armaPega", {})
						end
					end
				end
			end
		end
		-- Resultado e prêmios.
		local vencedor = e.acabou or "ninguem"
		local premios: { [Player]: number } = {}
		for player in e.vivo do
			if player.Parent == Players then
				local ganho = e.saco[player] or 0
				local papel = e.papel[player]
				local venceu = (vencedor == "assassino" and papel == "assassino") or (vencedor == "inocentes" and papel ~= "assassino")
				local data = Dados.de(player)
				if data and not e.treino then
					if venceu then
						ganho += P.premioVitoria
						data.stats.vitorias += 1
						ctx.Placares.registrar(player, "vitorias", data.stats.vitorias)
					end
					if papel == "assassino" and (e.abates[player] or 0) > 0 then
						data.stats.assassino += e.abates[player]
						ctx.Placares.registrar(player, "assassino", data.stats.assassino)
					end
					if e.quemMatouAssassino == player then
						ganho += P.premioXerife
						data.stats.xerife += 1
						ctx.Placares.registrar(player, "xerife", data.stats.xerife)
					end
				end
				if ganho > 0 then
					Dados.dar(player, ganho, "Partida")
				end
				premios[player] = ganho
			end
		end
		local function nome(p: Player?): string?
			return p and p.DisplayName or nil
		end
		for player in e.vivo do
			if player.Parent == Players then
				ctx.avisar(player, "resultado", {
					vencedor = vencedor, motivo = e.motivo or "", assassino = nome(e.assassino), xerife = nome(e.xerife), heroi = nome(e.heroi),
					papel = e.papel[player], moedas = premios[player] or 0, treino = e.treino,
				})
			end
		end
		return { vencedor = vencedor, motivo = e.motivo }
	end

	-- Volta todo mundo para o lobby e apaga o mapa.
	function Partida.limpar()
		local e = estado
		estado = nil
		if ctx.Bots and ctx.Bots.limpar then
			ctx.Bots.limpar()
		end
		if e then
			for _, c in e.conexoes do
				c:Disconnect()
			end
		end
		local nascimentos = {}
		for _, s in CollectionService:GetTagged(Config.Tags.LobbySpawn) do
			if s:IsA("BasePart") then
				table.insert(nascimentos, s)
			end
		end
		for _, player in Players:GetPlayers() do
			tirarArmas(player)
			player:SetAttribute("Papel", nil)
			if player:GetAttribute("NaPartida") then
				player:SetAttribute("NaPartida", false)
				local c = player.Character
				local s = nascimentos[math.random(1, math.max(1, #nascimentos))]
				if c and s then
					c:PivotTo(CFrame.new(s.Position + Vector3.new(0, 3.5, 0)))
				end
			end
			if ctx.Especiais and ctx.Especiais.devolver then
				ctx.Especiais.devolver(player)
			end
		end
		if preparado then
			preparado:Destroy()
			preparado = nil
		end
		restaurarLuz()
	end

	-- Quem renasce durante a partida (morreu) já nasce no lobby: só garante o atributo e nada de armas.
	Players.PlayerAdded:Connect(function(player)
		player:SetAttribute("NaPartida", false)
	end)
end

return Partida
