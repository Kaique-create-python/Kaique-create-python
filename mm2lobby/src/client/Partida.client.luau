--!nonstrict
-- Partida · lado do jogador (estilo Mansão): revelação do papel, saco de moedas, botão de lançar a faca, rastro do
-- tiro, golpe animado, moedas girando, avisos de eliminado e do revólver caído e a tela de resultado. Quem decide
-- tudo é o servidor (services/Partida); aqui só se manda a mira e se desenha.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local UI = require(Shared:WaitForChild("MansaoUI"):WaitForChild("Mansao"))
local Motion = require(Shared:WaitForChild("StudUI"):WaitForChild("StudMotion"))
local Itens = require(Shared:WaitForChild("Config"):WaitForChild("Itens"))
local Modelos = require(Shared:WaitForChild("Modules"):WaitForChild("Modelos"))
local Config = require(Shared.Config:WaitForChild("LobbyConfig"))
local Poses = require(Shared:WaitForChild("Modules"):WaitForChild("Poses"))
local remotos = ReplicatedStorage:WaitForChild("LobbyRemotos")
local acao = remotos:WaitForChild("Acao") :: RemoteEvent
local aviso = remotos:WaitForChild("Aviso") :: RemoteEvent
local RGB = Color3.fromRGB
local C = UI.Cor
local P = Config.Partida
local E = Config.Especiais
Poses.iniciar()

local PAPEIS = {
	assassino = { nome = "Assassino", cor = RGB(222, 96, 100), texto = "Elimine todos sem ser pego. Toque para golpear; lance a faca de longe." },
	xerife = { nome = "Xerife", cor = RGB(120, 170, 236), texto = "Descubra o assassino e atire nele. Se acertar um inocente, você cai junto." },
	inocente = { nome = "Inocente", cor = RGB(132, 206, 150), texto = "Sobreviva, junte moedas e fique de olho em quem age estranho." },
	heroi = { nome = "Herói", cor = RGB(242, 213, 143), texto = "Você pegou o revólver. Agora é com você: ache o assassino." },
	treino = { nome = "Treino", cor = RGB(242, 213, 143), texto = "Sozinho no servidor: explore a vila e teste a faca e o revólver." },
}

local gui = UI.ScreenGui("PartidaHUD", 20, { Parent = playerGui })
Motion.CreateSounds(gui:WaitForChild("Sons"))
local sons = gui.Sons

-- =====================================================================================================
-- Revelação do papel e avisos grandes (cartão no meio, some sozinho)
-- =====================================================================================================
local atual: { painel: Instance, fundo: Instance? }? = nil
local function cartao(kicker: string, titulo: string, cor: Color3, texto: string, segundos: number, escurecer: boolean?)
	-- Um cartão por vez: o novo tira o anterior na hora (ex.: "Eliminado" e logo o resultado).
	if atual then
		atual.painel:Destroy()
		if atual.fundo then
			atual.fundo:Destroy()
		end
		atual = nil
	end
	local fundo
	if escurecer then
		fundo = UI.new("Frame", { Name = "Escuro", BackgroundColor3 = RGB(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1), ZIndex = 1 }, gui)
		TweenService:Create(fundo, TweenInfo.new(0.3), { BackgroundTransparency = 0.45 }):Play()
	end
	local painel = UI.Painel(gui, { Name = "Cartao", Size = UDim2.fromOffset(540, 210), Position = UDim2.fromScale(0.5, 0.42),
		AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 10 })
	local escala = UI.new("UIScale", { Name = "WindowScale" }, painel)
	local entrada = Instance.new("NumberValue")
	entrada.Value = 0.9
	Motion.BindResponsive(escala, 1, entrada)
	TweenService:Create(entrada, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Value = 1 }):Play()
	UI.Texto(painel, kicker, { Name = "Sous", Fonte = "forte", Tamanho = 14, Cor = C.latao, Size = UDim2.new(1, -40, 0, 18),
		Position = UDim2.new(0.5, 0, 0, 30), ZIndex = 12 })
	UI.Texto(painel, titulo, { Name = "Titre", Fonte = "titulo", Tamanho = 48, Cor = cor, Size = UDim2.new(1, -40, 0, 58),
		Position = UDim2.new(0.5, 0, 0, 78), ZIndex = 12, Espessura = 2, TranspSombra = 0.1 })
	UI.Regua(painel, { Largura = 260, Position = UDim2.new(0.5, 0, 0, 116), ZIndex = 12 })
	UI.Texto(painel, texto, { Name = "Texte", Fonte = "italico", Tamanho = 17, Cor = C.texto2, Quebra = true, Rich = true,
		Size = UDim2.new(1, -70, 0, 52), Position = UDim2.new(0.5, 0, 0, 156), ZIndex = 12 })
	atual = { painel = painel, fundo = fundo }
	task.delay(segundos, function()
		if not painel.Parent then
			return -- já trocado por outro cartão
		end
		local some = TweenInfo.new(0.35)
		for _, d in painel:GetDescendants() do
			if d:IsA("TextLabel") then
				TweenService:Create(d, some, { TextTransparency = 1 }):Play()
			elseif d:IsA("UIStroke") then
				TweenService:Create(d, some, { Transparency = 1 }):Play()
			elseif d:IsA("Frame") or d:IsA("ViewportFrame") then
				TweenService:Create(d, some, { BackgroundTransparency = 1 }):Play()
			end
		end
		TweenService:Create(painel, some, { BackgroundTransparency = 1 }):Play()
		if fundo then
			TweenService:Create(fundo, some, { BackgroundTransparency = 1 }):Play()
		end
		task.wait(0.4)
		if atual and atual.painel == painel then
			atual = nil
		end
		painel:Destroy()
		if fundo then
			fundo:Destroy()
		end
	end)
	return painel
end

-- =====================================================================================================
-- Saco de moedas e botão de lançar (embaixo à direita, fora do pulo do celular)
-- =====================================================================================================
local canto = UI.new("Frame", { Name = "Canto", BackgroundTransparency = 1, Size = UDim2.fromOffset(220, 230), Position = UDim2.new(1, -16, 1, -150),
	AnchorPoint = Vector2.new(1, 1), Visible = false }, gui)
Motion.BindResponsive(UI.new("UIScale", { Name = "WindowScale" }, canto))
local saco = UI.Fita(canto, "0 / 40", { Name = "Saco", Altura = 40, Largura = 150, Tamanho = 20, Position = UDim2.new(1, -75, 1, -20), Fonte = "forte" })
UI.Moeda(saco, { Tamanho = 26, Position = UDim2.new(0, 22, 0.5, 0), ZIndex = 26 })
local textoSaco = saco:FindFirstChild("Texte")
textoSaco.Position = UDim2.new(0.5, 14, 0.5, 0)
local lancar = UI.Botao(canto, { Name = "Lancar", Estilo = "vinho", Size = Vector2.new(96, 96), Position = UDim2.new(1, -54, 1, -116), Texto = "Lançar",
	Tamanho = 16, Fonte = "forte", ZIndex = 6, Raio = 48 })
lancar:FindFirstChild("Texte").Position = UDim2.new(0.5, 0, 1, -18)
UI.Miniatura(lancar, Modelos.criar(Itens.POR_ID[Itens.PADRAO.faca]), { Size = UDim2.fromOffset(62, 62), Position = UDim2.fromScale(0.5, 0.42), ZIndex = 9,
	Giro = CFrame.Angles(0, 0, math.rad(40)) * CFrame.Angles(math.rad(-10), math.rad(-15), 0), Folga = 0.7 })
lancar.Visible = false
-- Botão da habilidade equipada (ao lado do Lançar): ícone 3D, nome e a recarga contando por cima. F no PC.
local HAB = Config.Habilidades
local ICONE_HAB = { velocidade = "raio", raiox = "olho", fantasma = "fantasma", pato = "patoIcone" }
local NOME_CURTO = { pato = "Pato" }
local botaoHab = UI.Botao(canto, { Name = "Habilidade", Estilo = "escuro", Size = Vector2.new(84, 84), Position = UDim2.new(1, -158, 1, -112),
	Texto = "", Tamanho = 12, Fonte = "forte", ZIndex = 6, Raio = 42 })
botaoHab:FindFirstChild("Texte").Position = UDim2.new(0.5, 0, 1, -14)
local recargaHab = UI.new("Frame", { Name = "Recarga", BackgroundColor3 = RGB(0, 0, 0), BackgroundTransparency = 0.4, BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1), ZIndex = 14, Visible = false }, botaoHab)
UI.Canto(recargaHab, UDim.new(0.5, 0))
local contaHab = UI.Texto(recargaHab, "", { Name = "Conta", Fonte = "tituloBold", Tamanho = 28, Size = UDim2.fromScale(1, 1),
	Position = UDim2.fromScale(0.5, 0.5), ZIndex = 15 })
botaoHab.Visible = false

-- =====================================================================================================
-- Armas: golpe, lançamento e tiro (a mira vai para o servidor, que confere tudo)
-- =====================================================================================================
local camera = workspace.CurrentCamera
local recargas = {}
local function pronto(nome: string, espera: number): boolean
	local agora = os.clock()
	if agora < (recargas[nome] or 0) then
		return false
	end
	recargas[nome] = agora + espera
	return true
end
local function armaNaMao(tipo: string): Tool?
	local c = player.Character
	local t = c and c:FindFirstChildOfClass("Tool")
	return if t and t:GetAttribute("Arma") == tipo then t else nil
end

-- Golpe, faca lançada, mira e tranco do tiro e o Bob: poses em Shared/Modules/Poses (todo cliente desenha para todos).
local function personagemDe(userId: any): Model?
	if type(userId) == "number" and userId < 0 then
		-- Bot da partida (id negativo, no atributo BotId do modelo).
		for _, c in CollectionService:GetTagged("LobbyBot") do
			if c:IsA("Model") and c:GetAttribute("BotId") == userId then
				return c
			end
		end
		return nil
	end
	local outro = if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
	return outro and outro.Character or nil
end
-- Corpos que dá para mirar ou ver no raio-x: os outros jogadores e os bots (id = UserId ou BotId).
local function outrosCorpos(): { { c: Model, id: number } }
	local lista = {}
	for _, outro in Players:GetPlayers() do
		if outro ~= player and outro.Character then
			table.insert(lista, { c = outro.Character, id = outro.UserId })
		end
	end
	for _, c in CollectionService:GetTagged("LobbyBot") do
		local id = c:GetAttribute("BotId")
		if c:IsA("Model") and type(id) == "number" then
			table.insert(lista, { c = c, id = id })
		end
	end
	return lista
end
local function idDoCorpo(modelo: Instance?): number?
	if not modelo then
		return nil
	end
	local dono = Players:GetPlayerFromCharacter(modelo)
	if dono then
		return dono.UserId
	end
	local id = modelo:GetAttribute("BotId")
	return if type(id) == "number" then id else nil
end
RunService.RenderStepped:Connect(function(dt)
	-- Moedas da partida girando.
	for _, moeda in CollectionService:GetTagged("MoedaPartida") do
		if moeda:IsA("BasePart") then
			moeda.CFrame = moeda.CFrame * CFrame.Angles(dt * 3, 0, 0)
		end
	end
end)

-- Definidos mais abaixo: o rastro do tiro, a cenoura voando e o aperto no Bob.
local desenharRastro: (Vector3, Vector3) -> ()
local soltarCenoura: (Vector3, Vector3, Model?) -> ()
local apertarBoneco: (Model?) -> ()

-- =====================================================================================================
-- Mira: o ponto do mundo sob o dedo (celular) ou sob o mouse (PC), com uma ajuda que gruda em quem está perto
-- do dedo. Antes era mouse.Hit, que no celular fica preso no último toque (às vezes o do analógico) e mandava o
-- tiro e a cenoura para o lugar errado. Pontos de tela aqui são pixels do viewport (com a barra de cima).
-- =====================================================================================================
local AJUDA = 0.085 -- raio da ajuda de mira na tela, em fração da altura
local ultimoToque: { pos: Vector2, t: number }? = nil
local toquesAbertos = {}
local ultimoDisparo = 0

local function emViewport(posicao: Vector3): Vector2
	local inset = GuiService:GetGuiInset()
	return Vector2.new(posicao.X + inset.X, posicao.Y + inset.Y)
end
local function centroDaTela(): Vector2
	local v = camera.ViewportSize
	return Vector2.new(v.X / 2, v.Y / 2)
end
local function telaDaMira(): Vector2
	local tipo = UserInputService:GetLastInputType()
	if tipo == Enum.UserInputType.Touch then
		if ultimoToque and os.clock() - ultimoToque.t < 2 then
			return ultimoToque.pos
		end
		return centroDaTela()
	end
	if UserInputService.MouseEnabled and not string.find(tipo.Name, "Gamepad") then
		return UserInputService:GetMouseLocation()
	end
	return centroDaTela()
end
local function semMim(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	return params
end
-- Ponto do mundo sob um ponto da tela e, se houver, o id de quem foi mirado (jogador ou bot).
local function mirarEm(tela: Vector2): (Vector3, number?)
	local raio = camera:ViewportPointToRay(tela.X, tela.Y)
	local params = semMim()
	-- Ajuda: o peito mais perto do dedo (dentro do raio) e à vista da câmera vira o alvo.
	local melhor, melhorDist, melhorPonto = nil, camera.ViewportSize.Y * AJUDA, nil
	for _, corpo in outrosCorpos() do
		local oc = corpo.c
		local h = oc:FindFirstChildOfClass("Humanoid")
		local peito = oc:FindFirstChild("UpperTorso") or oc:FindFirstChild("Torso") or oc:FindFirstChild("HumanoidRootPart")
		if h and h.Health > 0 and peito and peito:IsA("BasePart") then
			local p, naTela = camera:WorldToViewportPoint(peito.Position)
			local dist = (Vector2.new(p.X, p.Y) - tela).Magnitude
			if naTela and p.Z > 0 and dist < melhorDist then
				local visto = workspace:Raycast(raio.Origin, peito.Position - raio.Origin, params)
				if visto and visto.Instance:IsDescendantOf(oc) then
					melhor, melhorDist, melhorPonto = corpo.id, dist, peito.Position
				end
			end
		end
	end
	if melhor and melhorPonto then
		return melhorPonto, melhor
	end
	-- Ninguém perto do dedo: o primeiro ponto visível no raio (paredes invisíveis não contam).
	local ignorar: { Instance } = { player.Character :: Instance }
	local origem, direcao = raio.Origin, raio.Direction * 1000
	for _ = 1, 8 do
		local r = workspace:Raycast(origem, direcao, params)
		if not r then
			break
		end
		if r.Instance.Transparency < 0.95 then
			return r.Position, idDoCorpo(r.Instance:FindFirstAncestorOfClass("Model"))
		end
		table.insert(ignorar, r.Instance)
		params.FilterDescendantsInstances = ignorar
	end
	return origem + direcao, nil
end
-- Vira o corpo para o alvo na hora do tiro (como no jogo de mistério clássico).
local function virarPara(ponto: Vector3)
	local c = player.Character
	local raiz = c and c:FindFirstChild("HumanoidRootPart")
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not raiz or not raiz:IsA("BasePart") or not h or h.Sit or h.PlatformStand then
		return
	end
	local plano = Vector3.new(ponto.X - raiz.Position.X, 0, ponto.Z - raiz.Position.Z)
	if plano.Magnitude > 0.5 then
		raiz.CFrame = CFrame.lookAt(raiz.Position, raiz.Position + plano)
	end
end

-- Lançar a faca escolhendo onde (como no jogo de mistério clássico): no celular o botão "Lançar" arma a mira e o
-- próximo toque no mundo lança para lá; no PC lança direto para o mouse (E, Q ou o botão).
local mirandoLancar = false
local prazoMira = 0
-- Sem aviso no meio da tela (atrapalhava): só o próprio botão muda para "Toque!" enquanto a mira está armada.
local function marcarMira(ligada: boolean)
	mirandoLancar = ligada
	prazoMira = os.clock() + 6
	local texto = lancar:FindFirstChild("Texte")
	if texto and texto:IsA("TextLabel") then
		texto.Text = if ligada then "Toque!" else "Lançar"
	end
end
-- Lança a faca no ponto da tela (com a mesma ajuda de mira do revólver).
local function executarLancamento(tela: Vector2)
	local c = player.Character
	local cabeca = c and c:FindFirstChild("Head")
	if not c or not cabeca or not cabeca:IsA("BasePart") then
		return
	end
	local ponto = mirarEm(tela)
	local direcao = ponto - cabeca.Position
	if direcao.Magnitude <= 0.1 then
		return
	end
	virarPara(ponto)
	Poses.tocar(c, "lancar")
	acao:FireServer("facaLancar", direcao.Unit)
	-- Recarga no botão: escurece e volta.
	UI.SetDisabled(lancar, true)
	task.delay(P.recargaLancar, function()
		UI.SetDisabled(lancar, false)
	end)
end

-- Usa a arma na mão: faca golpeia, revólver atira no ponto da tela, Bob cospe o nariz no ponto da tela.
local function disparar(tela: Vector2?, qual: Tool?)
	local c = player.Character
	local tool = if qual and c and qual.Parent == c then qual else c and c:FindFirstChildOfClass("Tool")
	if not c or not tool then
		return
	end
	local especial, tipo = tool:GetAttribute("Especial"), tool:GetAttribute("Arma")
	if especial ~= "boneco" and tipo ~= "faca" and tipo ~= "arma" then
		return
	end
	if os.clock() - ultimoDisparo < 0.2 then
		return
	end
	ultimoDisparo = os.clock()
	local mira = tela or telaDaMira()
	-- Mira de lançamento armada: este toque lança a faca para cá (em vez de golpear).
	if mirandoLancar and tipo == "faca" then
		marcarMira(false)
		if tela and pronto("lancar", P.recargaLancar) then
			executarLancamento(tela)
		end
		return
	end
	if especial == "boneco" then
		if player:GetAttribute("NaPartida") or not pronto("boneco", E.recargaBoneco) then
			return
		end
		local ponto = mirarEm(mira)
		virarPara(ponto)
		Poses.tocar(c, "boneco")
		apertarBoneco(c)
		-- A cenoura sai na hora para quem atirou; os outros a veem pelo aviso do servidor.
		local raiz = c:FindFirstChild("HumanoidRootPart")
		local ponta = raiz and raiz:FindFirstChild("NarizPonta")
		if raiz and raiz:IsA("BasePart") and ponta and ponta:IsA("Attachment") then
			local de = ponta.WorldPosition
			local dir = ponto - de
			dir = if dir.Magnitude > 1 then dir.Unit else raiz.CFrame.LookVector
			soltarCenoura(de, dir * E.velocidadeCenoura, c)
		end
		acao:FireServer("boneco", ponto)
	elseif tipo == "faca" then
		if pronto("golpe", P.recargaGolpe) then
			Poses.tocar(c, "golpe")
			acao:FireServer("facaGolpe")
		end
	elseif tipo == "arma" then
		if not pronto("tiro", P.recargaTiro) then
			Motion.Float(canto, "Recarregando…", C.pergaminho)
			return
		end
		local ponto, alvo = mirarEm(mira)
		virarPara(ponto)
		Poses.tocar(c, "tiro", ponto)
		-- Rastro na hora (o mesmo raio que o servidor faz: da cabeça até o ponto).
		local cabeca = c:FindFirstChild("Head")
		if cabeca and cabeca:IsA("BasePart") then
			local dir = ponto - cabeca.Position
			if dir.Magnitude > 0.5 then
				local r = workspace:Raycast(cabeca.Position, dir.Unit * P.alcanceTiro, semMim())
				local ate = if r then r.Position else cabeca.Position + dir.Unit * P.alcanceTiro
				local cano = tool:FindFirstChild("Boca", true) or tool:FindFirstChild("Cano", true)
				desenharRastro(if cano and cano:IsA("BasePart") then cano.Position else cabeca.Position, ate)
			end
		end
		acao:FireServer("tiro", ponto, alvo)
	end
end

-- Toque curto e parado no mundo = usar a arma ali (arrastar é mexer a câmera; o analógico é interface).
UserInputService.InputBegan:Connect(function(entrada, ocupado)
	if entrada.UserInputType == Enum.UserInputType.Touch and not ocupado then
		local pos = emViewport(entrada.Position)
		toquesAbertos[entrada] = { pos = pos, t = os.clock() }
		ultimoToque = { pos = pos, t = os.clock() }
	end
end)
UserInputService.InputEnded:Connect(function(entrada)
	local info = toquesAbertos[entrada]
	if not info then
		return
	end
	toquesAbertos[entrada] = nil
	local fim = emViewport(entrada.Position)
	if os.clock() - info.t <= 0.3 and (fim - info.pos).Magnitude <= 24 then
		disparar(fim)
	end
end)
-- Tool.Activated: no PC atira na hora (mouse); no celular o toque acima já atirou com a posição exata do dedo, e
-- isto só atira se o toque não chegou (reserva).
local function aoAtivar(tool: Tool)
	if UserInputService:GetLastInputType() == Enum.UserInputType.Touch then
		local pedido = os.clock()
		task.delay(0.35, function()
			if ultimoDisparo < pedido - 0.3 then
				disparar(nil, tool)
			end
		end)
		return
	end
	disparar(nil, tool)
end

local function lancarFaca()
	if not armaNaMao("faca") then
		marcarMira(false)
		Motion.Play(sons, "Refus")
		return
	end
	if UserInputService:GetLastInputType() == Enum.UserInputType.Touch then
		-- Celular: o botão arma (ou desarma) a mira; quem lança é o próximo toque no mundo.
		if mirandoLancar then
			marcarMira(false)
			return
		end
		if os.clock() < (recargas.lancar or 0) then
			Motion.Float(lancar, "Recarregando…", C.pergaminho)
			return
		end
		marcarMira(true)
		return
	end
	if not pronto("lancar", P.recargaLancar) then
		Motion.Float(lancar, "Recarregando…", C.pergaminho)
		return
	end
	executarLancamento(telaDaMira())
end
-- A mira desarma sozinha depois de um tempo ou se a faca sair da mão.
RunService.Heartbeat:Connect(function()
	if mirandoLancar and (os.clock() > prazoMira or not armaNaMao("faca")) then
		marcarMira(false)
	end
end)
Motion.BindButton(lancar, 1.02, sons, lancarFaca)

-- Habilidade: o botão mira no meio da tela (celular) ou no mouse (PC); o servidor confere papel, partida e recarga.
local function usarHabilidade()
	if not botaoHab.Visible then
		return
	end
	if workspace:GetServerTimeNow() < (player:GetAttribute("HabilidadePronta") or 0) then
		Motion.Float(botaoHab, "Recarregando…", C.pergaminho)
		return
	end
	local tela = if UserInputService:GetLastInputType() == Enum.UserInputType.Touch then centroDaTela() else telaDaMira()
	acao:FireServer("habilidadeUsar", (mirarEm(tela)))
end
Motion.BindButton(botaoHab, 1.02, sons, usarHabilidade)
local habMostrada, habEstado = nil, nil
RunService.Heartbeat:Connect(function()
	local id = player:GetAttribute("Habilidade")
	local h = if type(id) == "string" then HAB.lista[id] else nil
	local papel = player:GetAttribute("Papel")
	local mostrar = h ~= nil and player:GetAttribute("NaPartida") == true and (papel == "treino" or table.find(h.quem, papel) ~= nil)
	botaoHab.Visible = mostrar
	if not mostrar or not h then
		return
	end
	if habMostrada ~= id then
		habMostrada = id
		local velho = botaoHab:FindFirstChild("Miniatura")
		if velho then
			velho:Destroy()
		end
		local construtor = UI.Modelos[ICONE_HAB[id] or ""]
		if construtor then
			UI.Miniatura(botaoHab, construtor(), { Size = UDim2.fromOffset(50, 50), Position = UDim2.fromScale(0.5, 0.42), ZIndex = 9, Folga = 0.8 })
		end
		UI.SetButtonText(botaoHab, NOME_CURTO[id] or h.nome)
	end
	local agora = workspace:GetServerTimeNow()
	local fim, pronta = player:GetAttribute("HabilidadeFim") or 0, player:GetAttribute("HabilidadePronta") or 0
	local estadoAgora = if agora < fim then "ativa" elseif agora < pronta then "recarga" else "pronta"
	if estadoAgora ~= habEstado then
		habEstado = estadoAgora
		UI.Recolor(botaoHab, if estadoAgora == "ativa" then "ouro" else "escuro")
		recargaHab.Visible = estadoAgora == "recarga"
	end
	if estadoAgora == "recarga" then
		contaHab.Text = tostring(math.ceil(pronta - agora))
	end
end)

UserInputService.InputBegan:Connect(function(entrada, ocupado)
	if not ocupado and (entrada.KeyCode == Enum.KeyCode.E or entrada.KeyCode == Enum.KeyCode.Q) then
		lancarFaca()
	elseif not ocupado and entrada.KeyCode == Enum.KeyCode.F then
		usarHabilidade()
	end
end)


local ligadas = setmetatable({}, { __mode = "k" })
local function ligarFerramenta(tool: Instance)
	if not tool:IsA("Tool") or ligadas[tool] then
		return
	end
	if tool:GetAttribute("Especial") == "boneco" then
		-- Bob Místico: tocar atira o nariz de cenoura para onde o dedo/mouse aponta.
		ligadas[tool] = true
		tool.Activated:Connect(function()
			aoAtivar(tool)
		end)
		return
	end
	if not tool:GetAttribute("Arma") then
		return
	end
	ligadas[tool] = true
	local tipo = tool:GetAttribute("Arma")
	tool.Activated:Connect(function()
		aoAtivar(tool)
	end)
	tool.Equipped:Connect(function()
		lancar.Visible = tipo == "faca"
	end)
	tool.Unequipped:Connect(function()
		if tipo == "faca" then
			lancar.Visible = false
		end
	end)
end
local function ligarPersonagem(personagem: Model)
	personagem.ChildAdded:Connect(ligarFerramenta)
	for _, filho in personagem:GetChildren() do
		ligarFerramenta(filho)
	end
	local mochila = player:WaitForChild("Backpack", 5)
	if mochila then
		mochila.ChildAdded:Connect(ligarFerramenta)
	end
end
player.CharacterAdded:Connect(function(personagem)
	lancar.Visible = false
	ligarPersonagem(personagem)
end)
if player.Character then
	ligarPersonagem(player.Character)
end

-- Rastro do tiro: linha clara que some rápido e um clarão na boca do cano.
local function rastro(de: Vector3, ate: Vector3)
	local distancia = (ate - de).Magnitude
	if distancia < 0.1 then
		return
	end
	local linha = Instance.new("Part")
	linha.Name = "Rastro"
	linha.Anchored, linha.CanCollide, linha.CanQuery, linha.CanTouch, linha.CastShadow = true, false, false, false, false
	linha.Material = Enum.Material.Neon
	linha.Color = RGB(255, 236, 190)
	linha.Size = Vector3.new(0.08, 0.08, distancia)
	linha.CFrame = CFrame.lookAt((de + ate) / 2, ate)
	linha.Parent = workspace
	local clarao = Instance.new("Part")
	clarao.Name = "Clarao"
	clarao.Shape = Enum.PartType.Ball
	clarao.Anchored, clarao.CanCollide, clarao.CanQuery, clarao.CanTouch, clarao.CastShadow = true, false, false, false, false
	clarao.Material = Enum.Material.Neon
	clarao.Color = RGB(255, 210, 130)
	clarao.Size = Vector3.new(0.7, 0.7, 0.7)
	clarao.CFrame = CFrame.new(de)
	clarao.Parent = workspace
	local luz = Instance.new("PointLight")
	luz.Color, luz.Range, luz.Brightness = RGB(255, 200, 120), 14, 3
	luz.Parent = clarao
	TweenService:Create(linha, TweenInfo.new(0.22), { Transparency = 1 }):Play()
	TweenService:Create(clarao, TweenInfo.new(0.12), { Transparency = 1, Size = Vector3.new(1.4, 1.4, 1.4) }):Play()
	task.delay(0.25, function()
		linha:Destroy()
		clarao:Destroy()
	end)
end
desenharRastro = rastro

-- =====================================================================================================
-- Avisos do servidor
-- =====================================================================================================
local tratar = {}
function tratar.papel(d)
	local info = PAPEIS[d.papel] or PAPEIS.inocente
	canto.Visible = true
	textoSaco.Text = string.format("0 / %d", d.maxMoedas or P.maxMoedas)
	Motion.Play(sons, "Sino")
	if d.troca then
		cartao("AGORA VOCÊ É O", info.nome, info.cor, info.texto, 2.6, false)
	else
		local artigo = if d.papel == "inocente" or d.papel == "treino" then "VOCÊ É" else "VOCÊ É O"
		local bots = if type(d.bots) == "number" and d.bots > 0 then "  ·  COM BOTS" else ""
		cartao(UI.Maiusculas(tostring(d.mapa)) .. bots .. "  ·  " .. artigo, info.nome, info.cor, info.texto, 4, true)
	end
end
function tratar.moedaPartida(d)
	textoSaco.Text = string.format("%d / %d", d.saco or 0, d.max or P.maxMoedas)
	Motion.Play(sons, "Carte", 1.5)
end
function tratar.eliminado(d)
	canto.Visible = false
	lancar.Visible = false
	local texto = if d.como == "castigo" then "Você acertou um inocente e saiu da rodada." else "Espere a próxima rodada no lobby."
	cartao("FIM PARA VOCÊ", "Eliminado", C.vinhoClaro, texto, 3.2, true)
end
function tratar.tiro(d)
	if d.quem == player.UserId then
		return -- quem atirou já viu o rastro e a pose na hora
	end
	if typeof(d.de) == "Vector3" and typeof(d.ate) == "Vector3" then
		rastro(d.de, d.ate)
	end
	Poses.tocar(personagemDe(d.quem), "tiro", if typeof(d.ate) == "Vector3" then d.ate else nil)
end
function tratar.golpe(d)
	if d.quem ~= player.UserId then
		Poses.tocar(personagemDe(d.quem), "golpe")
	end
end
function tratar.lancar(d)
	if d.quem ~= player.UserId then
		Poses.tocar(personagemDe(d.quem), "lancar")
	end
end

-- =====================================================================================================
-- Bob Místico: o tranco de quem atira, a neve espirrando e o tombo de quem leva a cenoura
-- =====================================================================================================
-- Neve espirrando num ponto (onde a cenoura bate).
local function neveEm(onde: Vector3, normal: Vector3)
	for i = 1, 16 do
		local floco = Instance.new("Part")
		floco.Name = "Neve"
		floco.Shape = Enum.PartType.Ball
		local t = 0.18 + math.random() * 0.32
		floco.Size = Vector3.new(t, t, t)
		floco.Anchored, floco.CanCollide, floco.CanQuery, floco.CanTouch, floco.CastShadow = true, false, false, false, false
		floco.Material = Enum.Material.SmoothPlastic
		floco.Color = if i % 4 == 0 then RGB(214, 226, 240) else RGB(246, 249, 255)
		floco.CFrame = CFrame.new(onde)
		floco.Parent = workspace
		local espalha = (normal + Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5) * 1.6).Unit * (1.5 + math.random() * 2.5)
		TweenService:Create(floco, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ CFrame = CFrame.new(onde + espalha), Size = Vector3.new(0.05, 0.05, 0.05), Transparency = 0.6 }):Play()
		task.delay(0.6, function()
			floco:Destroy()
		end)
	end
end
local function somEm(id: number, onde: Vector3, volume: number, alcance: number)
	local ponto = Instance.new("Part")
	ponto.Name = "SomCenoura"
	ponto.Anchored, ponto.CanCollide, ponto.CanQuery, ponto.CanTouch = true, false, false, false
	ponto.Transparency = 1
	ponto.Size = Vector3.new(0.2, 0.2, 0.2)
	ponto.CFrame = CFrame.new(onde)
	ponto.Parent = workspace
	local som = Instance.new("Sound")
	som.SoundId = "rbxassetid://" .. id
	som.Volume = volume
	som.RollOffMode = Enum.RollOffMode.InverseTapered
	som.RollOffMinDistance = 8
	som.RollOffMaxDistance = alcance
	som.Parent = ponto
	som:Play()
	task.delay(3, function()
		ponto:Destroy()
	end)
end

-- O Bob é espremido pelos braços: afina dos lados, estica para cima e volta balançando (só a malha do GLB).
local tamanhoBob = setmetatable({}, { __mode = "k" })
apertarBoneco = function(personagem: Model?)
	local bob = personagem and personagem:FindFirstChild("BobMistico")
	local corpo = bob and bob:FindFirstChild("Corpo")
	if not corpo or not corpo:IsA("MeshPart") then
		return
	end
	local base = tamanhoBob[corpo] or corpo.Size
	tamanhoBob[corpo] = base
	TweenService:Create(corpo, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = base * Vector3.new(0.84, 1.14, 0.9) }):Play()
	task.delay(0.08, function()
		if corpo.Parent then
			TweenService:Create(corpo, TweenInfo.new(0.55, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Size = base }):Play()
		end
	end)
end

-- A cenoura voa no próprio celular de cada um (lisa, sem esperar a rede), com rastro, queda e giro; bate, espirra
-- neve, toca o som e fica espetada um pouco. Quem decide o acerto e o tombo é o servidor.
soltarCenoura = function(de: Vector3, vel: Vector3, dono: Model?)
	local escala = E.tamanhoCenoura
	local cenoura = Modelos.cenoura(escala)
	cenoura.Name = "CenouraVoando"
	local centro = cenoura.PrimaryPart :: BasePart
	for _, p in cenoura:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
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
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.14 * escala, 0), Vector3.new(0, -0.14 * escala, 0)
	a0.Parent, a1.Parent = centro, centro
	local trilha = Instance.new("Trail")
	trilha.Attachment0, trilha.Attachment1 = a0, a1
	trilha.Lifetime = 0.22
	trilha.Color = ColorSequence.new(RGB(255, 168, 86), RGB(255, 255, 255))
	trilha.Transparency = NumberSequence.new(0.15, 1)
	trilha.LightEmission = 0.4
	trilha.FaceCamera = true
	trilha.Parent = centro
	centro.CFrame = CFrame.lookAt(de, de + vel)
	cenoura.Parent = workspace
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if dono then { dono, cenoura } else { cenoura }
	local pos, v, percorrido, giro = de, vel, 0, 0
	local conexao: RBXScriptConnection
	conexao = RunService.RenderStepped:Connect(function(dt)
		v += Vector3.new(0, -E.quedaCenoura * dt, 0)
		local passo = v * dt
		local r = workspace:Raycast(pos, passo, params)
		if r then
			conexao:Disconnect()
			trilha.Enabled = false
			centro.CFrame = CFrame.lookAt(r.Position, r.Position + v) * CFrame.new(0, 0, 0.15 * escala)
			neveEm(r.Position, r.Normal)
			local modelo = r.Instance:FindFirstAncestorOfClass("Model")
			local gente = modelo ~= nil and modelo:FindFirstChildOfClass("Humanoid") ~= nil
			somEm(if gente then Config.Sons.bonecoNeve else Config.Sons.bonecoChao, r.Position, if gente then 1 else 2, 60)
			if gente and r.Instance:IsA("BasePart") then
				-- Espetada em quem levou: vai junto com a pessoa.
				centro.Anchored = false
				centro.Massless = true
				local solda = Instance.new("WeldConstraint")
				solda.Part0 = r.Instance
				solda.Part1 = centro
				solda.Parent = centro
			end
			task.delay(if gente then 3 else 2.5, function()
				cenoura:Destroy()
			end)
			return
		end
		pos += passo
		percorrido += passo.Magnitude
		giro += dt * 12
		centro.CFrame = CFrame.lookAt(pos, pos + v) * CFrame.Angles(0, 0, giro)
		if percorrido > E.alcanceCenoura then
			conexao:Disconnect()
			cenoura:Destroy()
		end
	end)
end

function tratar.bonecoTiro(d)
	if d.quem == player.UserId then
		return -- quem atirou já viu o aperto e a cenoura na hora
	end
	local outro = personagemDe(d.quem)
	Poses.tocar(outro, "boneco")
	apertarBoneco(outro)
	if typeof(d.de) == "Vector3" and typeof(d.vel) == "Vector3" then
		soltarCenoura(d.de, d.vel, outro)
	end
end
function tratar.neve(d)
	if typeof(d.onde) == "Vector3" then
		neveEm(d.onde, if typeof(d.normal) == "Vector3" then d.normal else Vector3.yAxis)
	end
end
function tratar.bonecoAcerto(d)
	local c = player.Character
	local raiz = c and c:FindFirstChild("HumanoidRootPart")
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not raiz or not h or h.Health <= 0 or not raiz:IsA("BasePart") then
		return
	end
	local dir = if typeof(d.direcao) == "Vector3" then Vector3.new(d.direcao.X, 0, d.direcao.Z) else Vector3.zero
	dir = if dir.Magnitude > 0.01 then dir.Unit else -raiz.CFrame.LookVector
	h.PlatformStand = true
	raiz.AssemblyLinearVelocity = dir * E.empurrao + Vector3.new(0, E.pulo, 0)
	raiz.AssemblyAngularVelocity = Vector3.new(math.random(-9, 9), math.random(-4, 4), math.random(-9, 9))
	-- Tela branquinha de neve que some.
	local branco = UI.new("Frame", { Name = "Nevou", BackgroundColor3 = RGB(240, 246, 255), BackgroundTransparency = 0.25, BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1), ZIndex = 40 }, gui)
	TweenService:Create(branco, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
	task.delay(1, function()
		branco:Destroy()
	end)
	cartao("CENOURADA", "Bob Místico", RGB(238, 132, 52), string.format("Você levou o nariz de cenoura de %s.", tostring(d.quem or "alguém")), 1.8,
		false)
	task.delay(E.tombo, function()
		if h.Parent then
			h.PlatformStand = false
			h:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

-- =====================================================================================================
-- Habilidades: raio-x (contorno através das paredes, só aqui), o pato de borracha pulando e o próprio fantasma
-- =====================================================================================================
local raioxAte = 0
local contornos = {}
RunService.Heartbeat:Connect(function()
	if os.clock() < raioxAte then
		for _, corpo in outrosCorpos() do
			local c = corpo.c
			if not contornos[c] then
				local contorno = Instance.new("Highlight")
				contorno.Name = "RaioX"
				contorno.FillColor = RGB(110, 200, 255)
				contorno.FillTransparency = 0.6
				contorno.OutlineColor = RGB(225, 245, 255)
				contorno.OutlineTransparency = 0
				contorno.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				contorno.Adornee = c
				contorno.Parent = c
				contornos[c] = contorno
			end
		end
	elseif next(contornos) then
		for _, contorno in contornos do
			contorno:Destroy()
		end
		table.clear(contornos)
	end
end)
function tratar.raiox(d)
	raioxAte = os.clock() + (tonumber(d.duracao) or 8)
end

-- Pato de borracha: pula atrás de quem ele segue (ou em volta do ponto da mira), chia a cada pulo e some no fim.
-- Quem lançou vê a pessoa marcada (contorno vermelho através das paredes) enquanto o pato segue.
local PULO_PATO, ALTURA_PATO, VEL_PATO = 0.45, 1.6, 30
local function chaoEm(pos: Vector3, ignorar: { Instance }): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignorar
	local r = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), params)
	return if r then r.Position.Y else nil
end
function tratar.pato(d)
	if typeof(d.de) ~= "Vector3" then
		return
	end
	local modelo = UI.Modelos.pato()
	modelo.Name = "PatoDeBorracha"
	local partes, relativos = {}, {}
	for _, x in modelo:GetDescendants() do
		if x:IsA("BasePart") then
			x.Anchored, x.CanCollide, x.CanQuery, x.CanTouch = true, false, false, false
			table.insert(partes, x)
			table.insert(relativos, x.CFrame)
		end
	end
	local chiado = Instance.new("Sound")
	chiado.Name = "Chiado"
	chiado.SoundId = "rbxassetid://" .. Config.Sons.pato
	chiado.Volume = HAB.lista.pato.volume
	-- Ouvido de longe: o pato costuma estar longe de quem lançou (antes ficava quase mudo a 30 studs).
	chiado.RollOffMode = Enum.RollOffMode.InverseTapered
	chiado.RollOffMinDistance = 18
	chiado.RollOffMaxDistance = 150
	chiado.Parent = modelo.PrimaryPart
	modelo.Parent = workspace
	local alvoChar = if type(d.alvo) == "number" then personagemDe(d.alvo) else nil
	local destino: Vector3 = if typeof(d.destino) == "Vector3" then d.destino else d.de
	local ate = tonumber(d.ate) or (workspace:GetServerTimeNow() + HAB.lista.pato.duracao)
	local marca: Highlight? = nil
	if d.quem == player.UserId and alvoChar then
		marca = Instance.new("Highlight")
		marca.Name = "Marcado"
		marca.FillColor = RGB(255, 70, 70)
		marca.FillTransparency = 0.55
		marca.OutlineColor = RGB(255, 200, 120)
		marca.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		marca.Adornee = alvoChar
		marca.Parent = alvoChar
	end
	local ignorar: { Instance } = { modelo }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignorar, p.Character)
		end
	end
	local pos: Vector3 = d.de
	local olhar = Vector3.new(0, 0, -1)
	local fase = 0
	local chao = chaoEm(pos, ignorar) or (pos.Y - 3)
	chiado:Play()
	local conexao: RBXScriptConnection
	conexao = RunService.RenderStepped:Connect(function(dt)
		if workspace:GetServerTimeNow() >= ate or not modelo.Parent then
			conexao:Disconnect()
			if marca then
				marca:Destroy()
			end
			for _, x in partes do
				TweenService:Create(x, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			end
			task.delay(0.3, function()
				modelo:Destroy()
			end)
			return
		end
		local meta = destino
		local raizAlvo = alvoChar and alvoChar.Parent and alvoChar:FindFirstChild("HumanoidRootPart")
		if raizAlvo and raizAlvo:IsA("BasePart") then
			meta = raizAlvo.Position - raizAlvo.CFrame.LookVector * 2.6 + raizAlvo.CFrame.RightVector * 1.2
		else
			local t = os.clock() * 1.6
			meta = destino + Vector3.new(math.cos(t) * 2, 0, math.sin(t) * 2)
		end
		local plano = Vector3.new(meta.X - pos.X, 0, meta.Z - pos.Z)
		if plano.Magnitude > 0.05 then
			pos += plano.Unit * math.min(plano.Magnitude, VEL_PATO * dt)
			olhar = plano.Unit
		end
		fase += dt / PULO_PATO
		if fase >= 1 then
			fase -= 1
			chiado:Play() -- cada pulo chia
			chao = chaoEm(pos, ignorar) or chao
		end
		local y = chao + 0.75 + math.sin(fase * math.pi) * ALTURA_PATO
		local onde = Vector3.new(pos.X, y, pos.Z)
		local base = CFrame.lookAt(onde, onde + olhar)
		local quadros = table.create(#partes)
		for i, rel in relativos do
			quadros[i] = base * rel
		end
		workspace:BulkMoveTo(partes, quadros, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

-- Fantasma: para os outros você some (o servidor some com as peças); na sua tela você se vê meio transparente.
local function verFantasma(c: Model)
	local function aplicar()
		if not c:GetAttribute("Invisivel") then
			return
		end
		for _, x in c:GetDescendants() do
			local antes = x:GetAttribute("TranspAntes")
			if type(antes) == "number" and antes < 1 and (x:IsA("BasePart") or x:IsA("Decal")) then
				(x :: any).Transparency = math.max(antes, 0.6)
			end
		end
	end
	c:GetAttributeChangedSignal("Invisivel"):Connect(function()
		task.delay(0.1, aplicar)
		task.delay(0.5, aplicar)
	end)
	c.DescendantAdded:Connect(function()
		if c:GetAttribute("Invisivel") then
			task.delay(0.1, aplicar)
		end
	end)
end
player.CharacterAdded:Connect(verFantasma)
if player.Character then
	verFantasma(player.Character)
end

-- =====================================================================================================
-- Moinho girando: as pás do mapa da vila (modelo "Pas" com a peça "Eixo") giram no eixo do cubo
-- =====================================================================================================
local pasGirando = {} -- { { eixo0: CFrame, partes, relativos, angulo } }
local function ligarMoinho(mapa: Instance)
	for _, m in mapa:GetDescendants() do
		if m:IsA("Model") and m.Name == "Pas" then
			local eixo = m:FindFirstChild("Eixo")
			if eixo and eixo:IsA("BasePart") then
				local partes, relativos = {}, {}
				for _, p in m:GetDescendants() do
					if p:IsA("BasePart") and p ~= eixo then
						table.insert(partes, p)
						table.insert(relativos, eixo.CFrame:ToObjectSpace(p.CFrame))
					end
				end
				table.insert(pasGirando, { eixo0 = eixo.CFrame, partes = partes, relativos = relativos, angulo = 0, modelo = m })
			end
		end
	end
end
workspace.ChildAdded:Connect(function(filho)
	if filho.Name == "MapaAtual" then
		task.wait(1)
		ligarMoinho(filho)
	end
end)
if workspace:FindFirstChild("MapaAtual") then
	task.defer(ligarMoinho, workspace.MapaAtual)
end
RunService.RenderStepped:Connect(function(dt)
	for i = #pasGirando, 1, -1 do
		local g = pasGirando[i]
		if not g.modelo.Parent then
			table.remove(pasGirando, i)
		else
			g.angulo += dt * 0.9
			local giro = g.eixo0 * CFrame.Angles(0, 0, g.angulo)
			local quadros = table.create(#g.partes)
			for k, rel in g.relativos do
				quadros[k] = giro * rel
			end
			workspace:BulkMoveTo(g.partes, quadros, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end)
function tratar.armaCaida()
	if player:GetAttribute("NaPartida") then
		local texto = if player:GetAttribute("Papel") == "inocente" then "O revólver caiu! Pegue ele e acabe com o assassino." else "O revólver caiu no chão."
		cartao("ATENÇÃO", "Revólver caído", PAPEIS.xerife.cor, texto, 2.4, false)
	end
end
function tratar.resultado(d)
	canto.Visible = false
	lancar.Visible = false
	local titulo, cor
	if d.treino then
		titulo, cor = "Treino concluído", C.lataoClaro
	elseif d.vencedor == "assassino" then
		titulo, cor = "O assassino venceu", PAPEIS.assassino.cor
	elseif d.vencedor == "inocentes" then
		titulo, cor = "Os inocentes venceram", PAPEIS.inocente.cor
	else
		titulo, cor = "Rodada encerrada", C.lataoClaro
	end
	local linhas = { tostring(d.motivo or "") }
	if d.assassino then
		table.insert(linhas, string.format('Assassino: <font color="#DE6064">%s</font>', d.assassino))
	end
	if d.xerife then
		table.insert(linhas, string.format('Xerife: <font color="#78AAEC">%s</font>', d.xerife))
	end
	if d.heroi then
		table.insert(linhas, string.format('Herói: <font color="#F2D58F">%s</font>', d.heroi))
	end
	if (d.moedas or 0) > 0 then
		table.insert(linhas, string.format('Você ganhou <font color="#F2D58F">+%d moedas</font>', d.moedas))
	end
	Motion.Play(sons, "Achat")
	cartao("FIM DA RODADA", titulo, cor, table.concat(linhas, "   ·   "), 7, true)
end

aviso.OnClientEvent:Connect(function(tipo, dados)
	local fn = tratar[tipo]
	if fn and type(dados) == "table" then
		local ok, erro = pcall(fn, dados)
		if not ok then
			warn("[Partida] aviso", tipo, erro)
		end
	end
end)
player:GetAttributeChangedSignal("NaPartida"):Connect(function()
	if not player:GetAttribute("NaPartida") then
		canto.Visible = false
		lancar.Visible = false
	end
end)
