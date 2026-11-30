--!nonstrict
-- Partida · lado do jogador (estilo Mansão): revelação do papel, saco de moedas, botão de lançar a faca, rastro do
-- tiro, golpe animado, moedas girando, avisos de eliminado e do revólver caído e a tela de resultado. Quem decide
-- tudo é o servidor (services/Partida); aqui só se manda a mira e se desenha.
local CollectionService = game:GetService("CollectionService")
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

-- =====================================================================================================
-- Armas: golpe, lançamento e tiro (a mira vai para o servidor, que confere tudo)
-- =====================================================================================================
local mouse = player:GetMouse()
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

-- Golpe, faca lançada, tranco do tiro e o Bob: poses em Shared/Modules/Poses (todo cliente desenha para todos).
local function personagemDe(userId: any): Model?
	local outro = if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
	return outro and outro.Character or nil
end
RunService.RenderStepped:Connect(function(dt)
	-- Moedas da partida girando.
	for _, moeda in CollectionService:GetTagged("MoedaPartida") do
		if moeda:IsA("BasePart") then
			moeda.CFrame = moeda.CFrame * CFrame.Angles(dt * 3, 0, 0)
		end
	end
end)

local function lancarFaca()
	if not armaNaMao("faca") then
		Motion.Play(sons, "Refus")
		return
	end
	if not pronto("lancar", P.recargaLancar) then
		Motion.Float(lancar, "Recarregando…", C.pergaminho)
		return
	end
	local c = player.Character
	local cabeca = c and c:FindFirstChild("Head")
	local direcao
	if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		direcao = camera.CFrame.LookVector
	elseif cabeca then
		direcao = (mouse.Hit.Position - cabeca.Position)
	end
	if direcao and direcao.Magnitude > 0.1 then
		Poses.tocar(c, "lancar")
		acao:FireServer("facaLancar", direcao.Unit)
		-- Recarga no botão: escurece e volta.
		UI.SetDisabled(lancar, true)
		task.delay(P.recargaLancar, function()
			UI.SetDisabled(lancar, false)
		end)
	end
end
Motion.BindButton(lancar, 1.02, sons, lancarFaca)
UserInputService.InputBegan:Connect(function(entrada, ocupado)
	if not ocupado and (entrada.KeyCode == Enum.KeyCode.E or entrada.KeyCode == Enum.KeyCode.Q) then
		lancarFaca()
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
			if player:GetAttribute("NaPartida") or not pronto("boneco", E.recargaBoneco) then
				return
			end
			Poses.tocar(player.Character, "boneco")
			acao:FireServer("boneco", mouse.Hit.Position)
		end)
		return
	end
	if not tool:GetAttribute("Arma") then
		return
	end
	ligadas[tool] = true
	local tipo = tool:GetAttribute("Arma")
	tool.Activated:Connect(function()
		if tipo == "faca" then
			if pronto("golpe", P.recargaGolpe) then
				Poses.tocar(player.Character, "golpe")
				acao:FireServer("facaGolpe")
			end
		elseif tipo == "arma" then
			if pronto("tiro", P.recargaTiro) then
				Poses.tocar(player.Character, "tiro")
				acao:FireServer("tiro", mouse.Hit.Position)
			else
				Motion.Float(canto, "Recarregando…", C.pergaminho)
			end
		end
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
		cartao(UI.Maiusculas(tostring(d.mapa)) .. "  ·  " .. artigo, info.nome, info.cor, info.texto, 4, true)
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
	if typeof(d.de) == "Vector3" and typeof(d.ate) == "Vector3" then
		rastro(d.de, d.ate)
	end
	if d.quem ~= player.UserId then
		Poses.tocar(personagemDe(d.quem), "tiro")
	end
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
function tratar.bonecoTiro(d)
	if d.quem ~= player.UserId then
		Poses.tocar(personagemDe(d.quem), "boneco")
	end
end
function tratar.neve(d)
	if typeof(d.onde) ~= "Vector3" then
		return
	end
	local normal = if typeof(d.normal) == "Vector3" then d.normal else Vector3.yAxis
	for i = 1, 14 do
		local floco = Instance.new("Part")
		floco.Name = "Neve"
		floco.Shape = Enum.PartType.Ball
		local t = 0.18 + math.random() * 0.3
		floco.Size = Vector3.new(t, t, t)
		floco.Anchored, floco.CanCollide, floco.CanQuery, floco.CanTouch, floco.CastShadow = true, false, false, false, false
		floco.Material = Enum.Material.SmoothPlastic
		floco.Color = if i % 4 == 0 then RGB(214, 226, 240) else RGB(246, 249, 255)
		floco.CFrame = CFrame.new(d.onde)
		floco.Parent = workspace
		local espalha = (normal + Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5) * 1.6).Unit * (1.5 + math.random() * 2.5)
		TweenService:Create(floco, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ CFrame = CFrame.new(d.onde + espalha), Size = Vector3.new(0.05, 0.05, 0.05), Transparency = 0.6 }):Play()
		task.delay(0.6, function()
			floco:Destroy()
		end)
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
