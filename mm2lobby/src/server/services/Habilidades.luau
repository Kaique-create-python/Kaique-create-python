--!strict
-- Habilidades (como as do clássico de mistério): compra com moedas na aba Habilidades, equipa uma e usa na partida
-- pelo botão ao lado do "Lançar" (F no PC), com recarga. O ADM tem todas liberadas sem comprar.
--   Velocidade: corre mais e deixa um rastro de luz (WalkSpeed e um Trail na raiz, para todos verem).
--   Raio-X: contorno de todo mundo através das paredes, só na tela de quem usou (o servidor só libera e conta a recarga).
--   Fantasma: some o corpo, a arma e o nome para todos (o próprio dono se vê meio transparente na tela dele).
--   Pato de Borracha (só o assassino): um pato segue a pessoa mais perto da mira, chiando a cada pulo; ela fica marcada
--   para o assassino enquanto ele segue. Cada aparelho desenha o pato pulando; aqui se escolhe quem ele segue.
-- O servidor confere tudo: dono da habilidade, partida, papel, vida e recarga. Ao sair da partida (morte ou fim)
-- os efeitos são desfeitos na hora.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("LobbyConfig"))
local H = Config.Habilidades

local Habilidades = {}

function Habilidades.iniciar(ctx)
	local Dados = ctx.Dados

	local function ehAdm(player: Player): boolean
		local Especiais = ctx.Especiais
		return Especiais ~= nil and Especiais.ehAdm ~= nil and Especiais.ehAdm(player) == true
	end
	local function dadosDe(player: Player): any
		local data = Dados.de(player)
		if data then
			if type(data.habilidades) ~= "table" then
				data.habilidades = {}
			end
			if type(data.habilidade) ~= "string" then
				data.habilidade = ""
			end
		end
		return data
	end
	local function possui(player: Player, id: string): boolean
		if not H.lista[id] then
			return false
		end
		if ehAdm(player) then
			return true
		end
		local data = dadosDe(player)
		return data ~= nil and data.habilidades[id] == true
	end
	-- O que o cliente precisa para a aba e o botão da partida.
	local function enviar(player: Player)
		local data = dadosDe(player)
		if not data then
			return
		end
		local tem = {}
		for _, id in H.ordem do
			if possui(player, id) then
				tem[id] = true
			end
		end
		player:SetAttribute("Habilidade", if data.habilidade ~= "" and possui(player, data.habilidade) then data.habilidade else nil)
		ctx.avisar(player, "habilidades", { possui = tem, equipada = data.habilidade, adm = ehAdm(player) })
	end
	Habilidades.enviar = enviar
	if Dados.aoCarregar then
		Dados.aoCarregar(enviar)
	end

	ctx.registrar("habilidadeComprar", function(player: Player, id: any)
		local h = if type(id) == "string" then H.lista[id] else nil
		if not h then
			return
		end
		if possui(player, id) then
			enviar(player)
			return
		end
		local data = dadosDe(player)
		if not data then
			return
		end
		if (data.moedas or 0) < h.preco then
			ctx.toast(player, string.format("Faltam %d moedas para %s.", h.preco - (data.moedas or 0), h.nome), "erro")
			return
		end
		data.moedas -= h.preco
		data.habilidades[id] = true
		if data.habilidade == "" then
			data.habilidade = id
		end
		ctx.toast(player, string.format("%s é sua! Equipe na aba Habilidades e use na partida.", h.nome), "ok")
		if Dados.enviar then
			Dados.enviar(player)
		end
		enviar(player)
	end)

	ctx.registrar("habilidadeEquipar", function(player: Player, id: any)
		if type(id) ~= "string" or not possui(player, id) then
			return
		end
		local data = dadosDe(player)
		if not data then
			return
		end
		data.habilidade = id
		enviar(player)
	end)

	-- =================================================================================================
	-- Efeitos (cada um devolve a função que desfaz, ou nil se não deu para começar)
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
	local function visivel(x: Instance): boolean
		return (x:IsA("BasePart") and x.Name ~= "HumanoidRootPart") or x:IsA("Decal")
	end
	-- Some (ou volta) com as partes e decalques guardando a transparência de antes num atributo.
	local function sumir(x: Instance)
		if visivel(x) then
			if x:GetAttribute("TranspAntes") == nil then
				x:SetAttribute("TranspAntes", (x :: any).Transparency)
			end
			(x :: any).Transparency = 1
		end
	end
	local function voltar(raiz: Instance)
		for _, x in raiz:GetDescendants() do
			local antes = x:GetAttribute("TranspAntes")
			if antes ~= nil and visivel(x) then
				(x :: any).Transparency = antes
				x:SetAttribute("TranspAntes", nil)
			end
		end
	end

	local EFEITOS = {}
	function EFEITOS.velocidade(_player: Player, _c: Model, hum: Humanoid, raiz: BasePart, h): (() -> ())?
		local base = hum.WalkSpeed
		hum.WalkSpeed = base + (h.ganho or 10)
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Name, a1.Name = "RastroCima", "RastroBaixo"
		a0.Position, a1.Position = Vector3.new(0, 0.9, 0.35), Vector3.new(0, -1.5, 0.35)
		a0.Parent, a1.Parent = raiz, raiz
		local rastro = Instance.new("Trail")
		rastro.Name = "RastroVelocidade"
		rastro.Attachment0, rastro.Attachment1 = a0, a1
		rastro.Lifetime = 0.55
		rastro.MinLength = 0.1
		rastro.Color = ColorSequence.new(Color3.fromRGB(255, 238, 170), Color3.fromRGB(120, 200, 255))
		rastro.Transparency = NumberSequence.new(0.15, 1)
		rastro.LightEmission = 0.7
		rastro.Parent = raiz
		som(raiz, Config.Sons.lancar, 0.5, 50, 1.4)
		return function()
			if hum.Parent then
				hum.WalkSpeed = base
			end
			rastro:Destroy()
			a0:Destroy()
			a1:Destroy()
		end
	end

	function EFEITOS.raiox(player: Player, _c: Model, _hum: Humanoid, _raiz: BasePart, h): (() -> ())?
		ctx.avisar(player, "raiox", { duracao = h.duracao })
		return function() end
	end

	function EFEITOS.fantasma(player: Player, c: Model, hum: Humanoid, raiz: BasePart, _h): (() -> ())?
		for _, x in c:GetDescendants() do
			sumir(x)
		end
		local nome = hum.DisplayDistanceType
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		c:SetAttribute("Invisivel", true)
		-- Arma sacada no meio some também; a que foi guardada na mochila volta a aparecer lá.
		local entrou = c.DescendantAdded:Connect(function(x)
			task.defer(function()
				if c:GetAttribute("Invisivel") and x.Parent then
					sumir(x)
				end
			end)
		end)
		local saiu = c.ChildRemoved:Connect(function(filho)
			if filho:IsA("Tool") then
				voltar(filho)
			end
		end)
		som(raiz, Config.Sons.pegar, 0.45, 30, 0.7)
		return function()
			entrou:Disconnect()
			saiu:Disconnect()
			c:SetAttribute("Invisivel", nil)
			voltar(c)
			local mochila = player:FindFirstChildOfClass("Backpack")
			if mochila then
				voltar(mochila)
			end
			if hum.Parent then
				hum.DisplayDistanceType = nome
			end
		end
	end

	function EFEITOS.pato(player: Player, c: Model, _hum: Humanoid, raiz: BasePart, h, alvo: any): (() -> ())?
		local cabeca = c:FindFirstChild("Head")
		local origem = if cabeca and cabeca:IsA("BasePart") then cabeca.Position else raiz.Position
		local dir = raiz.CFrame.LookVector
		if typeof(alvo) == "Vector3" and ((alvo :: Vector3) - origem).Magnitude > 1 then
			dir = ((alvo :: Vector3) - origem).Unit
		end
		-- Quem o pato segue: quem está mais perto da linha da mira (até o alcance); sem ninguém na mira, o mais perto.
		local escolhido: any = nil
		local melhor = math.huge
		-- Jogadores e os bots da partida (os bots também podem ser seguidos e marcados).
		local candidatos: { any } = Players:GetPlayers()
		if ctx.Bots and ctx.Bots.ativos then
			for _, bot in ctx.Bots.ativos() do
				table.insert(candidatos, bot)
			end
		end
		for _, outro in candidatos do
			local oc = outro.Character
			local r = oc and oc:FindFirstChild("HumanoidRootPart")
			local oh = oc and oc:FindFirstChildOfClass("Humanoid")
			if outro ~= player and outro:GetAttribute("NaPartida") and r and r:IsA("BasePart") and oh and oh.Health > 0 then
				local d = r.Position - origem
				local distancia = d.Magnitude
				if distancia <= (h.alcance or 90) then
					local frente = d:Dot(dir)
					local lateral = (d - dir * frente).Magnitude
					local nota = if frente > 0 and lateral <= 12 then lateral else 1000 + distancia
					if nota < melhor then
						escolhido, melhor = outro, nota
					end
				end
			end
		end
		local destino = origem + dir * 20
		if typeof(alvo) == "Vector3" then
			local ate = (alvo :: Vector3) - origem
			destino = origem + ate.Unit * math.min(ate.Magnitude, 40)
		end
		local fim = workspace:GetServerTimeNow() + h.duracao
		ctx.avisarTodos("pato", { quem = player.UserId, alvo = if escolhido then escolhido.UserId else nil, de = raiz.Position, destino = destino,
			ate = fim })
		if escolhido then
			escolhido:SetAttribute("MarcadoPor", player.UserId)
			ctx.toast(player, string.format("O pato está seguindo %s.", escolhido.DisplayName), "info")
		else
			ctx.toast(player, "Ninguém por perto: o pato ficou pulando sozinho.", "info")
		end
		return function()
			if escolhido and escolhido:GetAttribute("MarcadoPor") == player.UserId then
				escolhido:SetAttribute("MarcadoPor", nil)
			end
		end
	end

	-- =================================================================================================
	-- Usar
	-- =================================================================================================
	local ativos: { [Player]: () -> () } = {}
	local pronta: { [Player]: number } = {}
	local function encerrar(player: Player)
		local desfazer = ativos[player]
		if desfazer then
			ativos[player] = nil
			desfazer()
		end
	end
	Habilidades.encerrar = encerrar

	local function podeUsar(player: Player, h): boolean
		local papel = player:GetAttribute("Papel")
		return papel == "treino" or table.find(h.quem, papel) ~= nil
	end
	ctx.registrar("habilidadeUsar", function(player: Player, alvo: any)
		local id = player:GetAttribute("Habilidade")
		local h = if type(id) == "string" then H.lista[id] else nil
		if not h or not possui(player, id :: string) or not player:GetAttribute("NaPartida") then
			return
		end
		if not podeUsar(player, h) then
			ctx.toast(player, string.format("%s não funciona com esse papel.", h.nome), "erro")
			return
		end
		local agora = os.clock()
		if agora < (pronta[player] or 0) or ativos[player] then
			return
		end
		local c = player.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		local raiz = c and c:FindFirstChild("HumanoidRootPart")
		if not c or not hum or hum.Health <= 0 or not raiz or not raiz:IsA("BasePart") then
			return
		end
		local desfazer = EFEITOS[id :: string](player, c, hum, raiz, h, alvo)
		if not desfazer then
			return
		end
		pronta[player] = agora + h.recarga
		local relogio = workspace:GetServerTimeNow()
		player:SetAttribute("HabilidadeFim", relogio + h.duracao)
		player:SetAttribute("HabilidadePronta", relogio + h.recarga)
		ativos[player] = desfazer
		task.delay(h.duracao, function()
			if ativos[player] == desfazer then
				encerrar(player)
			end
		end)
	end)

	-- Entrou na partida: a habilidade começa pronta. Saiu (morte ou fim): desfaz o efeito na hora.
	local function ligar(player: Player)
		player:GetAttributeChangedSignal("NaPartida"):Connect(function()
			if player:GetAttribute("NaPartida") then
				pronta[player] = 0
				player:SetAttribute("HabilidadePronta", nil)
			else
				encerrar(player)
			end
			player:SetAttribute("HabilidadeFim", nil)
		end)
		player.CharacterRemoving:Connect(function()
			encerrar(player)
		end)
	end
	Players.PlayerAdded:Connect(ligar)
	for _, player in Players:GetPlayers() do
		ligar(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		encerrar(player)
		pronta[player] = nil
	end)
end

return Habilidades
