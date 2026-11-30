--!strict
-- Passagens secretas. No porão do detetive, puxar o livro de capa vermelha faz a estante sair da parede e correr
-- para o lado, abrindo um túnel até a base da torre do relógio; lá, o elevador velho sobe ao campanário (e um
-- alçapão desce de volta). Do campanário, a tirolesa leva de volta ao pátio. Cada segredo paga moedas uma vez
-- por conta, e a placa escondida no porão também.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Segredos = {}
local SONS = {
	livro = 9119196598, -- PSE Slide By, Books Across Table
	estante = 9116818665, -- PSE Metal Scrapes, Long Heavy Drags
	elevador = 9116982942, -- PSE Motor Whir, Floor Raising and Lowering
	grade = 9117907728, -- PSE Prison Door, Slide Close, Metal Ratchet
	sino = 9113804175, -- PSE Church Bell, Single Hit, Long Ringing Decay
}

local function tocar(pai: Instance, id: number, volume: number, alcance: number)
	local som = Instance.new("Sound")
	som.SoundId = "rbxassetid://" .. id
	som.Volume = volume
	som.RollOffMode = Enum.RollOffMode.InverseTapered
	som.RollOffMinDistance = 12
	som.RollOffMaxDistance = alcance
	som.Parent = pai
	som:Play()
	task.delay(12, som.Destroy, som)
end

local function prompt(pai: Instance, acao: string, objeto: string, segurar: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = acao
	p.ObjectText = objeto
	p.HoldDuration = segurar
	p.MaxActivationDistance = 7
	p.RequiresLineOfSight = false
	p.Parent = pai
	return p
end

function Segredos.iniciar(ctx)
	local Config, Dados = ctx.Config, ctx.Dados
	local lobby = workspace:WaitForChild("Lobby")
	local passagem = lobby:WaitForChild("PassagemSecreta", 10)
	local porao = lobby:WaitForChild("SecretDetectiveRoom")
	local estante = porao:FindFirstChild("EstanteSecreta")
	if not passagem or not estante or not estante:IsA("Model") then
		warn("[Lobby] passagem secreta não encontrada no mapa")
		return
	end

	local function premiar(player: Player, id: string)
		local data = Dados.de(player)
		local info = Config.Segredos[id]
		if not data or not info or data.segredos[id] then
			return
		end
		data.segredos[id] = true
		ctx.avisar(player, "segredo", { id = id, nome = info.nome, premio = info.premio })
		Dados.dar(player, info.premio, info.nome)
	end

	-- Estante: sai 1,6 da parede e corre 6,6 para o sul (o vão da porta fica no lado norte).
	local livro = estante:FindFirstChild("LivroSecreto", true) :: BasePart?
	local fechada = estante:GetPivot()
	local fora = fechada + Vector3.new(-1.6, 0, 0)
	local aberta = fora + Vector3.new(0, 0, 6.6)
	local livroRelativo = if livro then fechada:ToObjectSpace(livro.CFrame) else CFrame.identity
	local estado = "fechada"
	local function mover(alvo: CFrame, tempo: number)
		local inicio = estante:GetPivot()
		local t0 = os.clock()
		while true do
			local k = math.min(1, (os.clock() - t0) / tempo)
			estante:PivotTo(inicio:Lerp(alvo, k * k * (3 - 2 * k)))
			if k >= 1 then
				break
			end
			RunService.Heartbeat:Wait()
		end
	end
	local function alguemNoVao(): boolean
		for _, player in Players:GetPlayers() do
			local raiz = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if raiz and raiz:IsA("BasePart") then
				local p = raiz.Position
				if p.X > -34.5 and p.X < -26.5 and p.Z > -78.5 and p.Z < -71 and p.Y < -4 then
					return true
				end
			end
		end
		return false
	end
	local function abrir(player: Player?)
		if estado ~= "fechada" then
			return
		end
		estado = "abrindo"
		if livro then
			livro.CFrame = fechada * livroRelativo * CFrame.new(-0.25, 0, 0) * CFrame.Angles(0, 0, math.rad(-22))
			tocar(livro, SONS.livro, 1.2, 40)
		end
		task.spawn(function()
			task.wait(0.35)
			tocar(estante.PrimaryPart or estante, SONS.estante, 0.9, 70)
			mover(fora, 0.6)
			mover(aberta, 2.2)
			estado = "aberta"
			if player then
				premiar(player, "estante")
			end
			task.wait(14)
			while alguemNoVao() do
				task.wait(1)
			end
			estado = "fechando"
			tocar(estante.PrimaryPart or estante, SONS.estante, 0.8, 70)
			mover(fora, 2.2)
			mover(fechada, 0.6)
			if livro then
				livro.CFrame = fechada * livroRelativo
			end
			estado = "fechada"
		end)
	end
	if livro then
		prompt(livro, "Puxar", "Livro de capa vermelha", 0.4).Triggered:Connect(abrir)
	end
	local alavanca = passagem:FindFirstChild("AlavancaTunel", true)
	if alavanca then
		prompt(alavanca, "Abrir a estante", "Alavanca", 0.2).Triggered:Connect(abrir)
	end

	-- Elevador e alçapão: tela escurece no cliente, o personagem muda de andar e a tela volta.
	local viajando: { [Player]: boolean } = {}
	local function viajar(player: Player, destino: BasePart, texto: string, depois: (() -> ())?)
		if viajando[player] then
			return
		end
		viajando[player] = true
		ctx.avisar(player, "fade", { texto = texto, duracao = 1.6 })
		task.delay(0.6, function()
			local character = player.Character
			if character and character.Parent then
				character:PivotTo(destino.CFrame + Vector3.new(0, 3, 0))
				if depois then
					depois()
				end
			end
			task.delay(1, function()
				viajando[player] = nil
			end)
		end)
	end
	local base = passagem:FindFirstChild("AlavancaElevador", true)
	local chegadaTopo = passagem:FindFirstChild("ChegadaCampanario", true)
	local alcapao = passagem:FindFirstChild("AlcapaoCampanario", true)
	local chegadaBase = passagem:FindFirstChild("ChegadaTunel", true)
	local sino = lobby:FindFirstChild("BelfryBell", true)
	if base and chegadaTopo and chegadaTopo:IsA("BasePart") then
		prompt(base, "Subir", "Elevador do campanário", 0.5).Triggered:Connect(function(player)
			tocar(base, SONS.grade, 1, 40)
			tocar(base, SONS.elevador, 1, 50)
			viajar(player, chegadaTopo, "O elevador range até o alto da torre…", function()
				premiar(player, "campanario")
				if sino then
					tocar(sino, SONS.sino, 2.2, 600)
				end
			end)
		end)
	end
	if alcapao and chegadaBase and chegadaBase:IsA("BasePart") then
		prompt(alcapao, "Descer", "Alçapão", 0.5).Triggered:Connect(function(player)
			tocar(alcapao, SONS.grade, 1, 40)
			viajar(player, chegadaBase, "Você desce pela escada escondida…")
		end)
	end

	-- Tirolesa: o servidor confere que o jogador está no ponto de partida; o cliente faz a descida.
	local partida = passagem:FindFirstChild("TirolesaInicio", true)
	if partida and partida:IsA("BasePart") then
		prompt(partida, "Descer de tirolesa", "Tirolesa até o pátio", 0).Triggered:Connect(function(player)
			local raiz = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local de, ate = partida:GetAttribute("De"), partida:GetAttribute("Ate")
			if raiz and raiz:IsA("BasePart") and typeof(de) == "Vector3" and typeof(ate) == "Vector3" and (raiz.Position - partida.Position).Magnitude < 12 then
				ctx.avisar(player, "tirolesa", { de = de, ate = ate, duracao = 4.6 })
			end
		end)
	end

	-- Placa escondida no porão.
	local placa = CollectionService:GetTagged(Config.Tags.SecretRoomPad)[1]
	if placa and placa:IsA("BasePart") then
		local acumulado = 0
		RunService.Heartbeat:Connect(function(dt)
			acumulado += dt
			if acumulado < 0.3 then
				return
			end
			acumulado = 0
			for _, player in Players:GetPlayers() do
				local raiz = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if raiz and raiz:IsA("BasePart") then
					local d = raiz.Position - placa.Position
					if Vector2.new(d.X, d.Z).Magnitude < 2.6 and d.Y > 0 and d.Y < 6 then
						premiar(player, "porao")
					end
				end
			end
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		viajando[player] = nil
	end)
end

return Segredos
