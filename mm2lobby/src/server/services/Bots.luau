--!strict
-- Bots: com poucos jogadores de verdade (menos que Config.Bots.ate), a partida completa com bots até Config.Bots.total
-- participantes. Sozinho no servidor, você joga uma partida de verdade contra bots (antes era só um treino).
-- Eles seguem as mesmas regras (as mesmas ações de faca e revólver da Partida, com as mesmas recargas), têm "Bot" no
-- nome, não ganham moedas nem entram no placar e somem no fim da rodada.
--   Inocente: passeia pela vila (caminho do PathfindingService), foge de quem está com a faca na mão ou de uma morte
--   por perto e às vezes vai buscar o revólver caído (aí vira herói, pela própria Partida).
--   Xerife/herói: passeia; atira no assassino quando vê a faca na mão dele ou viu ele matar (com tempo de reação e
--   erro de mira, para dar para escapar).
--   Assassino: escolhe a vítima mais perto, persegue, saca a faca quando chega perto, golpeia e às vezes lança.
-- Um laço só cuida de todos (a cada 0,2 s); caminho recalculado quando o alvo anda ou o bot empaca.
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local Bots = {}
local TAG = "LobbyBot"

-- Animações padrão do R15 (da Roblox, públicas): o Animate dos jogadores não roda em NPC, então o servidor toca.
local ANIMACOES = {
	parado = "rbxassetid://507766666", andar = "rbxassetid://507777826", correr = "rbxassetid://507767714",
	segurar = "rbxassetid://507768375",
}
local PELES = { Color3.fromRGB(255, 205, 160), Color3.fromRGB(234, 184, 146), Color3.fromRGB(204, 142, 105), Color3.fromRGB(160, 105, 70),
	Color3.fromRGB(116, 76, 50) }
local ROUPAS = { Color3.fromRGB(40, 70, 130), Color3.fromRGB(130, 40, 50), Color3.fromRGB(50, 110, 70), Color3.fromRGB(110, 80, 40),
	Color3.fromRGB(80, 60, 110), Color3.fromRGB(60, 60, 64), Color3.fromRGB(150, 120, 70) }

-- O bot tem o jeitão de um Player para a Partida: Name, DisplayName, UserId (negativo), Character, atributos e a
-- mochila. Não tem Parent: ctx.avisar ignora, o Dados não acha perfil e o placar não conta.
local Bot = {}
Bot.__index = Bot
function Bot:SetAttribute(nome: string, valor: any)
	self.atributos[nome] = valor
	if nome == "NaPartida" and self.Character then
		self.Character:SetAttribute("NaPartida", valor)
	end
end
function Bot:GetAttribute(nome: string): any
	return self.atributos[nome]
end
function Bot:FindFirstChildOfClass(classe: string): Instance?
	return if classe == "Backpack" then self.mochila else nil
end

function Bots.iniciar(ctx)
	local Config = ctx.Config
	local B = Config.Bots
	local pasta = Instance.new("Folder")
	pasta.Name = "BotsMochilas"
	pasta.Parent = ServerStorage

	local lista: { any } = {} -- bots desta rodada
	local porPersonagem: { [Model]: any } = {}
	local porId: { [number]: any } = {}
	local proximoId = -1
	local preparando = false
	local laco: thread? = nil

	function Bots.quantos(humanos: number): number
		if not B or humanos >= B.ate then
			return 0
		end
		return math.max(0, B.total - humanos)
	end
	function Bots.dePersonagem(modelo: Instance): any
		return porPersonagem[modelo :: Model]
	end
	function Bots.porId(id: number): any
		return porId[id]
	end
	-- Os bots ainda vivos na partida (para o pato de borracha, por exemplo).
	function Bots.ativos(): { any }
		local vivos = {}
		for _, bot in lista do
			if bot.atributos.NaPartida then
				table.insert(vivos, bot)
			end
		end
		return vivos
	end

	-- =================================================================================================
	-- Corpo do bot: R15 padrão com cores sorteadas (ou um corpo simples, se o Roblox não montar)
	-- =================================================================================================
	local function sorteio<T>(t: { T }): T
		return t[math.random(1, #t)]
	end
	local function corpoR15(): Model?
		local desc = Instance.new("HumanoidDescription")
		local pele, camisa, calca = sorteio(PELES), sorteio(ROUPAS), sorteio(ROUPAS)
		desc.HeadColor, desc.LeftArmColor, desc.RightArmColor = pele, pele, pele
		desc.TorsoColor, desc.LeftLegColor, desc.RightLegColor = camisa, calca, calca
		local ok, rig = pcall(function()
			return (Players :: any):CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
		end)
		if not ok or not rig then
			ok, rig = pcall(function()
				return (Players :: any):CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
			end)
		end
		return if ok and typeof(rig) == "Instance" and rig:IsA("Model") then rig else nil
	end
	local function corpoSimples(): Model
		local m = Instance.new("Model")
		local function parte(nome: string, tamanho: Vector3, y: number, transparencia: number?): BasePart
			local p = Instance.new("Part")
			p.Name = nome
			p.Size = tamanho
			p.CFrame = CFrame.new(0, y, 0)
			p.Transparency = transparencia or 0
			p.Color = sorteio(ROUPAS)
			p.Parent = m
			return p
		end
		local raiz = parte("HumanoidRootPart", Vector3.new(2, 2, 1), 3, 1)
		for _, p in { parte("UpperTorso", Vector3.new(2, 2, 1), 3), parte("Head", Vector3.new(1.2, 1.2, 1.2), 4.6) } do
			local solda = Instance.new("WeldConstraint")
			solda.Part0, solda.Part1 = raiz, p
			solda.Parent = p
		end
		Instance.new("Humanoid").Parent = m
		m.PrimaryPart = raiz
		return m
	end
	local function animar(bot: any)
		local h = bot.humanoide :: Humanoid
		local animator = h:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = h
		local faixas = {}
		for nome, id in ANIMACOES do
			local a = Instance.new("Animation")
			a.AnimationId = id
			local ok, faixa = pcall(function()
				return (animator :: Animator):LoadAnimation(a)
			end)
			if ok and faixa then
				faixa.Priority = if nome == "segurar" then Enum.AnimationPriority.Action else Enum.AnimationPriority.Movement
				faixa.Looped = true
				faixas[nome] = faixa
			end
		end
		bot.faixas = faixas
		local atual: string? = nil
		local function tocar(nome: string)
			if atual == nome then
				return
			end
			if atual and faixas[atual] then
				faixas[atual]:Stop(0.2)
			end
			atual = nome
			if faixas[nome] then
				faixas[nome]:Play(0.2)
			end
		end
		tocar("parado")
		h.Running:Connect(function(velocidade: number)
			tocar(if velocidade > 13 then "correr" elseif velocidade > 0.5 then "andar" else "parado")
		end)
	end
	local function novoBot(nome: string): any
		local bot = setmetatable({ UserId = proximoId, Name = "Bot_" .. nome, DisplayName = "Bot " .. nome, Character = nil, Parent = nil,
			atributos = {}, mochila = Instance.new("Folder") }, Bot) :: any
		proximoId -= 1
		bot.mochila.Name = "Backpack"
		bot.mochila.Parent = pasta
		local ok, r15 = pcall(corpoR15)
		local c = if ok and r15 then r15 else corpoSimples()
		c.Name = bot.DisplayName
		local h = c:FindFirstChildOfClass("Humanoid") :: Humanoid
		h.DisplayName = bot.DisplayName
		h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		h.NameDisplayDistance = 60
		c:SetAttribute("BotId", bot.UserId)
		c:SetAttribute("Bot", true)
		c:AddTag(TAG)
		bot.Character = c
		bot.humanoide = h
		porPersonagem[c] = bot
		porId[bot.UserId] = bot
		return bot
	end

	-- Monta os bots no anúncio (o R15 do Roblox pode demorar um pouco para carregar).
	function Bots.preparar(humanos: number)
		Bots.limpar()
		local n = Bots.quantos(humanos)
		if n <= 0 then
			return
		end
		preparando = true
		task.spawn(function()
			local nomes = table.clone(B.nomes)
			for _ = 1, n do
				local i = math.random(1, #nomes)
				local nome = table.remove(nomes, i) or "Anônimo"
				table.insert(lista, novoBot(nome))
			end
			preparando = false
		end)
	end
	-- Os bots para a partida que vai começar (espera um pouco se ainda estão montando).
	function Bots.paraPartida(humanos: number): { any }
		if #lista == 0 and not preparando and Bots.quantos(humanos) > 0 then
			Bots.preparar(humanos)
		end
		local limite = os.clock() + 4
		while preparando and os.clock() < limite do
			task.wait(0.1)
		end
		local prontos = {}
		for _, bot in lista do
			local c = bot.Character
			if c then
				c.Parent = workspace
				local raiz = c:FindFirstChild("HumanoidRootPart")
				if raiz and raiz:IsA("BasePart") then
					pcall(function()
						raiz:SetNetworkOwner(nil)
					end)
				end
				if not bot.faixas then
					animar(bot)
				end
				table.insert(prontos, bot)
			end
		end
		return prontos
	end

	-- =================================================================================================
	-- Sentidos e movimento
	-- =================================================================================================
	local function raizDe(ator: any): BasePart?
		local c = ator and ator.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		return if r and r:IsA("BasePart") then r else nil
	end
	local function cabecaDe(ator: any): BasePart?
		local c = ator and ator.Character
		local h = c and c:FindFirstChild("Head")
		return if h and h:IsA("BasePart") then h else raizDe(ator)
	end
	local function facaNaMao(ator: any): boolean
		local c = ator and ator.Character
		local t = c and c:FindFirstChildOfClass("Tool")
		return t ~= nil and t:GetAttribute("Arma") == "faca"
	end
	-- Enxerga o outro? (perto o bastante e nada no caminho até o corpo dele)
	local function ve(bot: any, outro: any, alcance: number): boolean
		local de, ate = cabecaDe(bot), raizDe(outro)
		if not de or not ate or not outro.Character then
			return false
		end
		local d = ate.Position - de.Position
		if d.Magnitude > alcance then
			return false
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { bot.Character }
		local r = workspace:Raycast(de.Position, d, params)
		return r ~= nil and r.Instance:IsDescendantOf(outro.Character)
	end
	local function virar(bot: any, para: Vector3)
		local raiz = raizDe(bot)
		if raiz then
			local plano = Vector3.new(para.X - raiz.Position.X, 0, para.Z - raiz.Position.Z)
			if plano.Magnitude > 0.2 then
				raiz.CFrame = CFrame.lookAt(raiz.Position, raiz.Position + plano)
			end
		end
	end
	local function sacar(bot: any, tipo: string)
		local c = bot.Character
		local naMao = c and c:FindFirstChildOfClass("Tool")
		if naMao and naMao:GetAttribute("Arma") == tipo then
			return
		end
		if naMao then
			naMao.Parent = bot.mochila
		end
		for _, t in bot.mochila:GetChildren() do
			if t:IsA("Tool") and t:GetAttribute("Arma") == tipo then
				local ok = pcall(function()
					bot.humanoide:EquipTool(t)
				end)
				if not ok or t.Parent ~= c then
					t.Parent = c
				end
				if bot.faixas and bot.faixas.segurar then
					bot.faixas.segurar:Play(0.2)
				end
				return
			end
		end
	end
	local function guardar(bot: any)
		local c = bot.Character
		local naMao = c and c:FindFirstChildOfClass("Tool")
		if naMao then
			naMao.Parent = bot.mochila
			if bot.faixas and bot.faixas.segurar then
				bot.faixas.segurar:Stop(0.2)
			end
		end
	end

	-- Caminho até o destino (calculado num fio à parte) e o passo da vez.
	local function caminhar(bot: any, destino: Vector3)
		local raiz = raizDe(bot)
		if not raiz or bot.calculando then
			return
		end
		bot.calculando = true
		bot.destino = destino
		bot.calculadoEm = os.clock()
		task.spawn(function()
			local pontos = nil
			local ok = pcall(function()
				local path = PathfindingService:CreatePath({ AgentRadius = 1.6, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 4 })
				path:ComputeAsync(raiz.Position, destino)
				if path.Status == Enum.PathStatus.Success then
					pontos = path:GetWaypoints()
				end
			end)
			bot.calculando = false
			if ok and pontos and #pontos > 0 then
				bot.pontos, bot.indice = pontos, math.min(2, #pontos)
			else
				bot.pontos, bot.indice = { { Position = destino, Action = Enum.PathWaypointAction.Walk } }, 1
			end
		end)
	end
	-- Devolve true quando chegou ao fim do caminho.
	local function passo(bot: any): boolean
		local raiz = raizDe(bot)
		local pontos = bot.pontos
		if not raiz or not pontos then
			return true
		end
		local wp = pontos[bot.indice]
		while wp and (Vector3.new(wp.Position.X, raiz.Position.Y, wp.Position.Z) - raiz.Position).Magnitude < 2.6 do
			bot.indice += 1
			wp = pontos[bot.indice]
		end
		if not wp then
			bot.pontos = nil
			return true
		end
		if wp.Action == Enum.PathWaypointAction.Jump then
			bot.humanoide.Jump = true
		end
		bot.humanoide:MoveTo(wp.Position)
		return false
	end
	local function parar(bot: any)
		local raiz = raizDe(bot)
		if raiz then
			bot.humanoide:MoveTo(raiz.Position)
		end
		bot.pontos = nil
	end

	-- =================================================================================================
	-- Comportamento
	-- =================================================================================================
	local pontos: { Vector3 } = {}
	local function pontoAleatorio(): Vector3?
		return if #pontos > 0 then pontos[math.random(1, #pontos)] else nil
	end
	local function passear(bot: any, agora: number)
		if agora < (bot.paradoAte or 0) then
			return
		end
		local chegou = passo(bot)
		if (chegou and not bot.calculando) or agora - (bot.calculadoEm or 0) > 20 then
			if math.random() < 0.3 then
				bot.paradoAte = agora + 1 + math.random() * 2.5
				parar(bot)
				return
			end
			local destino = pontoAleatorio()
			if destino then
				caminhar(bot, destino)
			end
		end
	end
	local function fugir(bot: any, de: Vector3)
		local raiz = raizDe(bot)
		if not raiz then
			return
		end
		if not bot.pontos or not bot.fugindo or os.clock() - (bot.calculadoEm or 0) > 2.5 then
			local melhor, distancia = nil, -1
			for _ = 1, 8 do
				local p = pontoAleatorio()
				if p then
					local d = (p - de).Magnitude - (p - raiz.Position).Magnitude * 0.3
					if d > distancia then
						melhor, distancia = p, d
					end
				end
			end
			if melhor then
				bot.fugindo = true
				caminhar(bot, melhor)
			end
		end
		passo(bot)
	end

	local function vitimaMaisPerto(bot: any, e: any): any
		local raiz = raizDe(bot)
		local melhor, distancia = nil, math.huge
		for ator, vivo in e.vivo do
			local r = raizDe(ator)
			if vivo and ator ~= bot and r and raiz then
				local d = (r.Position - raiz.Position).Magnitude
				if d < distancia then
					melhor, distancia = ator, d
				end
			end
		end
		return melhor
	end

	local inicioPartida = 0
	local function assassino(bot: any, e: any, acoes: any, agora: number)
		local raiz = raizDe(bot)
		if not raiz then
			return
		end
		-- Começo da partida: só passeia, de faca guardada, para todo mundo se espalhar.
		if agora - inicioPartida < (B.calma or 0) then
			guardar(bot)
			passear(bot, agora)
			return
		end
		if not bot.alvo or not e.vivo[bot.alvo] or agora > (bot.trocaAlvo or 0) then
			bot.alvo = vitimaMaisPerto(bot, e)
			bot.trocaAlvo = agora + 4
		end
		local alvo = bot.alvo
		local alvoRaiz = alvo and raizDe(alvo)
		if not alvo or not alvoRaiz then
			guardar(bot)
			passear(bot, agora)
			return
		end
		local distancia = (alvoRaiz.Position - raiz.Position).Magnitude
		local enxerga = ve(bot, alvo, 90)
		if enxerga and distancia < 26 then
			sacar(bot, "faca")
		elseif distancia > 55 then
			guardar(bot)
		end
		if distancia < 4.2 then
			sacar(bot, "faca")
			virar(bot, alvoRaiz.Position)
			acoes.golpe(bot)
		elseif enxerga and distancia > 14 and distancia < 45 and agora > (bot.proximoLance or 0) and math.random() < 0.25 then
			bot.proximoLance = agora + 6
			sacar(bot, "faca")
			virar(bot, alvoRaiz.Position)
			local erro = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 3
			local de = raiz.Position + Vector3.new(0, 1.2, 0)
			acoes.lancar(bot, ((alvoRaiz.Position + erro) - de).Unit)
		end
		if not bot.destino or (bot.destino - alvoRaiz.Position).Magnitude > 5 or agora - (bot.calculadoEm or 0) > 1.2 then
			caminhar(bot, alvoRaiz.Position)
		end
		passo(bot)
	end

	local function xerife(bot: any, e: any, acoes: any, agora: number)
		-- Quem ele sabe que é o assassino: viu matar, ou está vendo com a faca na mão agora.
		for ator, vivo in e.vivo do
			if vivo and ator ~= bot and facaNaMao(ator) and ve(bot, ator, B.alcanceVisao) then
				bot.conhece = ator
			end
		end
		local suspeito = bot.conhece
		if suspeito and e.vivo[suspeito] then
			local sr = raizDe(suspeito)
			if sr and ve(bot, suspeito, B.alcanceVisao) then
				sacar(bot, "arma")
				parar(bot)
				virar(bot, sr.Position)
				if not bot.miraEm then
					bot.miraEm = agora + B.reacao[1] + math.random() * (B.reacao[2] - B.reacao[1])
				elseif agora >= bot.miraEm then
					local erro = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * B.erroMira
					acoes.tiro(bot, sr.Position + Vector3.new(0, 1, 0) + erro, nil)
					bot.miraEm = agora + Config.Partida.recargaTiro + 0.2
				end
				return
			end
			bot.miraEm = nil
			if sr and (not bot.destino or (bot.destino - sr.Position).Magnitude > 8 or agora - (bot.calculadoEm or 0) > 1.5) then
				caminhar(bot, sr.Position)
			end
			passo(bot)
			return
		end
		bot.miraEm = nil
		guardar(bot)
		passear(bot, agora)
	end

	local function inocente(bot: any, e: any, agora: number)
		local raiz = raizDe(bot)
		if not raiz then
			return
		end
		-- Perigo: faca na mão por perto e à vista, ou uma morte que ele viu há pouco.
		local perigo: Vector3? = if agora < (bot.medoAte or 0) then bot.medoDe else nil
		for ator, vivo in e.vivo do
			local r = raizDe(ator)
			if vivo and ator ~= bot and r and facaNaMao(ator) and (r.Position - raiz.Position).Magnitude < 34 and ve(bot, ator, 34) then
				perigo = r.Position
				bot.medoDe, bot.medoAte = perigo, agora + 4
			end
		end
		if perigo then
			fugir(bot, perigo)
			return
		end
		bot.fugindo = false
		-- Revólver caído: às vezes vai buscar (a Partida transforma em herói quem chega perto).
		local caida = e.armaCaida
		local onde = caida and caida:GetAttribute("Onde")
		if typeof(onde) == "Vector3" and e.papel[bot] == "inocente" then
			if bot.vaiNaArma == nil then
				bot.vaiNaArma = math.random() < 0.5
			end
			if bot.vaiNaArma then
				if not bot.destino or (bot.destino - onde).Magnitude > 3 then
					caminhar(bot, onde)
				end
				passo(bot)
				return
			end
		else
			bot.vaiNaArma = nil
		end
		passear(bot, agora)
	end

	-- Empacado: sem sair do lugar por um tempo, pega outro destino; muito tempo, aparece num ponto livre.
	local function destravar(bot: any, agora: number)
		local raiz = raizDe(bot)
		if not raiz then
			return
		end
		local querAndar = bot.pontos ~= nil
		if not bot.ultimoLugar or (raiz.Position - bot.ultimoLugar).Magnitude > 1.5 or not querAndar then
			bot.ultimoLugar, bot.paradoDesde = raiz.Position, agora
			return
		end
		if agora - bot.paradoDesde > 9 then
			local p = pontoAleatorio()
			if p then
				bot.Character:PivotTo(CFrame.new(p + Vector3.new(0, 3.5, 0)))
			end
			bot.ultimoLugar, bot.paradoDesde = nil, agora
		elseif agora - bot.paradoDesde > 3 then
			bot.humanoide.Jump = true
			local p = pontoAleatorio()
			if p then
				caminhar(bot, p)
			end
		end
	end

	-- Começa a cuidar dos bots desta partida (Partida.rodar chama depois de dar os papéis).
	function Bots.comecar(e: any)
		local Partida = ctx.Partida
		local acoes = Partida and Partida.acoes
		if #lista == 0 or not acoes then
			return
		end
		table.clear(pontos)
		local mapa = e.mapa
		if mapa then
			for _, d in mapa:GetDescendants() do
				if d:IsA("BasePart") and d.Parent and (d.Parent.Name == "MoedaSpots" or d.Parent.Name == "Spawns") then
					table.insert(pontos, d.Position)
				end
			end
		end
		inicioPartida = os.clock()
		for _, bot in lista do
			bot.humanoide.WalkSpeed = if e.papel[bot] == "assassino" then B.velocidadeAssassino else 16
		end
		laco = task.spawn(function()
			while Partida.estadoAtual and Partida.estadoAtual() == e and not e.acabou do
				local agora = os.clock()
				for _, bot in lista do
					local h = bot.humanoide
					if e.vivo[bot] and h and h.Parent and h.Health > 0 then
						local papel = e.papel[bot]
						if papel == "assassino" then
							assassino(bot, e, acoes, agora)
						elseif papel == "xerife" or papel == "heroi" then
							xerife(bot, e, acoes, agora)
						else
							inocente(bot, e, agora)
						end
						destravar(bot, agora)
					end
				end
				task.wait(0.2)
			end
		end)
	end

	-- Uma morte: quem viu sabe quem é o assassino (xerife) ou fica com medo (inocente).
	function Bots.aoMorrer(vitima: any, autor: any, onde: Vector3?)
		local bot = porId[vitima and vitima.UserId or 0]
		if bot and bot == vitima then
			bot.atributos.NaPartida = false
			task.delay(4, function()
				local c = bot.Character
				if c and c.Parent then
					c:Destroy()
				end
			end)
		end
		if not onde then
			return
		end
		for _, outro in lista do
			local r = raizDe(outro)
			if outro ~= vitima and outro ~= autor and r and (r.Position - onde).Magnitude < 60 then
				if autor and ve(outro, autor, 60) then
					outro.conhece = autor
				end
				outro.medoDe, outro.medoAte = onde, os.clock() + 5
			end
		end
	end

	-- Fim da rodada: os bots somem.
	function Bots.limpar()
		if laco then
			pcall(task.cancel, laco)
			laco = nil
		end
		for _, bot in lista do
			porId[bot.UserId] = nil
			local c = bot.Character
			if c then
				porPersonagem[c] = nil
				c:Destroy()
			end
			bot.mochila:Destroy()
		end
		table.clear(lista)
	end
end

return Bots
