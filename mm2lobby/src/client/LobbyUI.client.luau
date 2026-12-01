--!nonstrict
-- Lobby · interface do jogador. Monta as telas do kit Stud UI (pelo módulo Telas), liga cada botão a um pedido ao
-- servidor (LobbyRemotos.Acao) e desenha o que o servidor avisa (LobbyRemotos.Aviso). O cliente nunca decide
-- moedas nem itens: só pede e mostra. A tirolesa é a única coisa que ele move (o próprio personagem).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local pastaUI = Shared:WaitForChild("StudUI")
local UI = require(Shared:WaitForChild("MansaoUI"):WaitForChild("Mansao"))
local Motion = require(pastaUI:WaitForChild("StudMotion"))
local Config = require(Shared:WaitForChild("Config"):WaitForChild("LobbyConfig"))
local Itens = require(Shared.Config:WaitForChild("Itens"))
local Modelos = require(Shared:WaitForChild("Modules"):WaitForChild("Modelos"))
local Telas = require(script:WaitForChild("Telas"))
local remotos = ReplicatedStorage:WaitForChild("LobbyRemotos")
local acao = remotos:WaitForChild("Acao") :: RemoteEvent
local aviso = remotos:WaitForChild("Aviso") :: RemoteEvent
local I = Telas.ICONES
Telas.preparar(UI)

local RGB = Color3.fromRGB
local OURO, VERDE, BRANCO = RGB(255, 220, 90), RGB(180, 255, 140), RGB(255, 255, 255)

local function pedir(nome: string, ...)
	acao:FireServer(nome, ...)
end

local function agora(): number
	return workspace:GetServerTimeNow()
end

-- 1.250 (ponto nos milhares, como no Brasil)
local function numero(n: number): string
	local s = tostring(math.floor(math.abs(n) + 0.5))
	local partes = {}
	while #s > 3 do
		table.insert(partes, 1, string.sub(s, -3))
		s = string.sub(s, 1, -4)
	end
	table.insert(partes, 1, s)
	return (if n < 0 then "-" else "") .. table.concat(partes, ".")
end
local function relogio(segundos: number): string
	segundos = math.max(0, math.ceil(segundos))
	return string.format("%d:%02d", segundos // 60, segundos % 60)
end
local function relogioLongo(segundos: number): string
	segundos = math.max(0, math.ceil(segundos))
	return string.format("%d:%02d:%02d", segundos // 3600, (segundos % 3600) // 60, segundos % 60)
end
local function cronometro(segundos: number): string
	return string.format("%d:%04.1f", segundos // 60, segundos % 60)
end

-- O que o servidor mandou por último (só para desenhar).
local estado = { moedas = 0, inventario = {}, equipado = {}, segredos = {}, obby = { melhor = 0 }, diaria = { em = 0, sequencia = 0 }, stats = {},
	habilidades = { possui = {}, equipada = "", adm = false } }
local sujo = { inventario = true, segredos = true }

-- =====================================================================================================
-- Telas (uma ScreenGui por janela, como o kit pede)
-- =====================================================================================================
local function tela(nome: string, ordem: number): ScreenGui
	local gui = UI.ScreenGui(nome, ordem, { Parent = playerGui })
	Motion.CreateSounds(gui:WaitForChild("Sons"))
	return gui
end

local function ligar(botao: GuiButton, fn: () -> (), sons: Instance?, hover: number?)
	return Motion.BindButton(botao, hover or 1.02, sons, fn)
end

-- Peças Prisma (item mais raro) trocam de cor sem parar nos ViewportFrames.
local prismas = {}
local function registrarPrisma(raiz: Instance)
	for _, d in raiz:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Prisma") then
			prismas[d] = true
		end
	end
end
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for parte in prismas do
		if parte.Parent then
			parte.Color = Color3.fromHSV((t * 0.2 + parte.Position.X * 0.12) % 1, 0.55, 1)
		else
			prismas[parte] = nil
		end
	end
end)

local MANTER = { LobbyAvisos = true, LobbyRoleta = true }
local menus = {} -- todas as janelas (os avisos descem quando uma está aberta)
local function janela(nome: string, montar: (ScreenGui) -> any, aoAbrir: (() -> ())?)
	local gui = tela(nome, 10)
	local refs = montar(gui)
	local menu = Motion.Window(gui, refs.janela.Fenetre, { Keep = MANTER, OnOpen = aoAbrir })
	table.insert(menus, menu)
	return gui, refs, menu
end

-- HUD
local hudGui = tela("LobbyHUD", 5)
local hud = Telas.hud(UI, hudGui, { moedas = "0", diariaPronta = false, itemMenu = Modelos.criar(Itens.POR_ID[Itens.PADRAO.faca]) })
-- O ícone de Itens mostra a faca equipada.
local iconeFaca = Itens.PADRAO.faca
local function atualizarIconeItens(id: string?)
	local item = id and Itens.POR_ID[id]
	if not item or id == iconeFaca then
		return
	end
	iconeFaca = id
	local velho = hud.menu.Inventario:FindFirstChild("Miniatura")
	if velho then
		velho:Destroy()
	end
	UI.Miniatura(hud.menu.Inventario, Modelos.criar(item), { Size = UDim2.fromOffset(44, 44), Position = UDim2.new(0, 28, 0.5, 0), ZIndex = 9,
		Giro = CFrame.Angles(0, 0, math.rad(35)) * CFrame.Angles(math.rad(-10), math.rad(-20), 0), Folga = 0.75 })
end
for indice, escala in hud.escala do
	Motion.BindResponsive(escala, if indice == 1 then 0.8 else 1)
end
local sonsHud = hudGui.Sons
local textoVoto = hud.voto:FindFirstChild("Texte")
local textoObby = hud.obby:FindFirstChild("Texte")
hud.badgeDiaria.Visible = false
Motion.Sway(hud.badgeDiaria, 8, 5)

-- Avisos, faixas, cortina e pedidos de troca ficam por cima de tudo (e não somem quando um menu abre).
local avisosGui = tela("LobbyAvisos", 40)
local sonsAvisos = avisosGui.Sons
local pilha = Telas.avisos(UI, avisosGui)
Motion.BindResponsive(pilha:FindFirstChild("WindowScale"))
-- Os avisos ficam logo abaixo do status da rodada (139 px de altura x 0,8 x escala da tela). Com um menu aberto
-- (o status some), descem para baixo da tela para não cobrir o título da janela.
local function posicionarAvisos()
	local layout = pilha:FindFirstChild("Pilha")
	local aberto = false
	for _, menu in menus do
		aberto = aberto or menu.IsOpen
	end
	if aberto then
		pilha.AnchorPoint = Vector2.new(0.5, 1)
		pilha.Position = UDim2.new(0.5, 0, 1, -10)
		layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	else
		pilha.AnchorPoint = Vector2.new(0.5, 0)
		pilha.Position = UDim2.new(0.5, 0, 0, math.floor(10 + 139 * 0.8 * Motion.ScreenScale()))
		layout.VerticalAlignment = Enum.VerticalAlignment.Top
	end
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(posicionarAvisos)
posicionarAvisos()
local cortina, cortinaTexto = Telas.cortina(UI, avisosGui)
local cortinaContorno = cortinaTexto:FindFirstChildOfClass("UIStroke")
if cortinaContorno then
	cortinaContorno.Transparency = 1
end

local ordemAviso = 0
local function toast(texto: string, tipo: string?)
	posicionarAvisos()
	ordemAviso += 1
	local pill = Telas.aviso(UI, pilha, texto, tipo, ordemAviso)
	local atuais = {}
	for _, filho in pilha:GetChildren() do
		if filho:IsA("GuiObject") then
			table.insert(atuais, filho)
		end
	end
	table.sort(atuais, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	while #atuais > 3 do
		table.remove(atuais, 1):Destroy()
	end
	local escala = Instance.new("UIScale")
	escala.Scale = 0.6
	escala.Parent = pill
	TweenService:Create(escala, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	if tipo == "erro" then
		Motion.Play(sonsAvisos, "Refus")
	end
	task.delay(3.2, function()
		if not pill.Parent then
			return
		end
		local some = TweenInfo.new(0.3)
		for _, d in pill:GetDescendants() do
			if d:IsA("Frame") then
				TweenService:Create(d, some, { BackgroundTransparency = 1 }):Play()
			elseif d:IsA("TextLabel") then
				TweenService:Create(d, some, { TextTransparency = 1 }):Play()
			elseif d:IsA("UIStroke") then
				TweenService:Create(d, some, { Transparency = 1 }):Play()
			end
		end
		TweenService:Create(pill, some, { BackgroundTransparency = 1 }):Play()
		task.wait(0.32)
		pill:Destroy()
	end)
end

-- Faixa dourada (segredo, obby, troca feita): uma de cada vez.
local filaFaixas, mostrandoFaixa = {}, false
local function faixa(titulo: string, texto: string, icone: string?)
	table.insert(filaFaixas, { titulo, texto, icone })
	if mostrandoFaixa then
		return
	end
	mostrandoFaixa = true
	task.spawn(function()
		while #filaFaixas > 0 do
			local f = table.remove(filaFaixas, 1)
			local banner = Telas.faixa(UI, avisosGui, f[1], f[2], f[3])
			Motion.ShowBanner(banner, 2.6, sonsAvisos)
			banner:Destroy()
		end
		mostrandoFaixa = false
	end)
end

-- =====================================================================================================
-- Moedas no HUD (contam até o valor novo)
-- =====================================================================================================
local moedasMostradas = 0
local contador = Instance.new("NumberValue")
local function escreverMoedas(n: number)
	local quadro = hud.moedas
	for _, nome in { "Valor", "Ombre" } do
		local rotulo = quadro:FindFirstChild(nome)
		if rotulo then
			rotulo.Text = numero(n)
		end
	end
end
contador.Changed:Connect(function(valor)
	moedasMostradas = valor
	escreverMoedas(valor)
end)
local tweenMoedas
local function mostrarMoedas(alvo: number)
	if tweenMoedas then
		tweenMoedas:Cancel()
	end
	contador.Value = moedasMostradas
	tweenMoedas = TweenService:Create(contador, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = alvo })
	tweenMoedas:Play()
end
escreverMoedas(0)

-- =====================================================================================================
-- Loja de baús
-- =====================================================================================================
local girando = false
local sessao = nil -- troca aberta (último aviso "troca")
local lojaGui, loja, menuLoja = janela("MenuBaus", function(gui)
	return Telas.baus(UI, gui, Itens, { moedas = "0" })
end)
local temaPreco = {}
local function atualizarLoja()
	loja.saldo.Text = string.format('<font color="%s">%s</font> moedas', Telas.OURO, numero(estado.moedas))
	for id, botao in loja.cartoes do
		local tema = if estado.moedas >= Itens.BAU[id].preco then "cash" else "gray"
		if temaPreco[id] ~= tema then
			UI.Recolor(botao, tema)
			temaPreco[id] = tema
		end
	end
end
local function faltaMoedas(botao: GuiObject, preco: number, sons: Instance?): boolean
	if estado.moedas >= preco then
		return false
	end
	Motion.Shake(botao)
	Motion.Float(botao, "Faltam " .. numero(preco - estado.moedas) .. " moedas")
	Motion.Play(sons, "Refus")
	return true
end
for id, botao in loja.cartoes do
	ligar(botao, function()
		if girando or faltaMoedas(botao, Itens.BAU[id].preco, lojaGui.Sons) then
			return
		end
		pedir("abrirBau", id)
	end, lojaGui.Sons)
end
local function abrirLoja(bauId: string?)
	if sessao or girando then
		return
	end
	atualizarLoja()
	menuLoja.Open()
	local indice = 1
	for i, bau in Itens.BAUS do
		if bau.id == bauId then
			indice = i
		end
	end
	loja.lista.CanvasPosition = Vector2.new(0, (indice - 1) * 177)
	local cartao = bauId and loja.paineis[bauId]
	local interior = cartao and cartao:FindFirstChild("Interieur")
	if interior then
		interior.BackgroundTransparency = 0.7
		TweenService:Create(interior, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	end
end

-- =====================================================================================================
-- Inventário
-- =====================================================================================================
local filtro = "Tudo"
local itensGui, inv, menuItens
local function listaInventario()
	local lista = {}
	for _, item in Itens.LISTA do
		local n = if item.padrao then 1 else (estado.inventario[item.id] or 0)
		local passa = filtro == "Tudo" or (filtro == "Facas" and item.tipo == "faca") or (filtro == "Armas" and item.tipo == "arma")
		if n > 0 and passa then
			table.insert(lista, { id = item.id, n = n, equipado = estado.equipado[item.tipo] == item.id, item = item })
		end
	end
	table.sort(lista, function(a, b)
		if a.equipado ~= b.equipado then
			return a.equipado
		end
		local ra, rb = Itens.ORDEM[a.item.raridade], Itens.ORDEM[b.item.raridade]
		if ra ~= rb then
			return ra > rb
		end
		return a.item.nome < b.item.nome
	end)
	return lista
end
local function atualizarInventario()
	sujo.inventario = false
	local slots = Telas.preencherInventario(UI, Modelos, Itens, inv, listaInventario())
	for id, slot in slots do
		ligar(slot, function()
			local item = Itens.POR_ID[id]
			if estado.equipado[item.tipo] == id then
				Motion.Float(slot, "Já está equipado", BRANCO)
				return
			end
			pedir("equipar", id)
			Motion.Float(slot, "Equipado!", VERDE)
		end, itensGui.Sons, 1.03)
	end
	registrarPrisma(inv.grade)
	local faca = Itens.POR_ID[estado.equipado.faca or ""] or Itens.POR_ID[Itens.PADRAO.faca]
	local arma = Itens.POR_ID[estado.equipado.arma or ""] or Itens.POR_ID[Itens.PADRAO.arma]
	inv.equipado.Text = string.format('Faca: <font color="%s">%s</font>     Revólver: <font color="%s">%s</font>', Telas.OURO, faca.nome, Telas.OURO, arma.nome)
end
itensGui, inv, menuItens = janela("MenuItens", function(gui)
	return Telas.inventario(UI, Modelos, gui, Itens, {})
end, function()
	if sujo.inventario then
		atualizarInventario()
	end
end)
do
	-- Aba ativa em latão, as outras em madeira.
	local function marcarAba(ativa: string)
		for _, nome in { "Tudo", "Facas", "Armas" } do
			UI.Recolor(inv.abas[nome], if nome == ativa then "ouro" else "escuro")
		end
	end
	marcarAba("Tudo")
	for _, nome in { "Tudo", "Facas", "Armas" } do
		ligar(inv.abas[nome], function()
			filtro = nome
			marcarAba(nome)
			atualizarInventario()
		end, itensGui.Sons)
	end
end

-- =====================================================================================================
-- Recompensa diária
-- =====================================================================================================
local function calcularDiaria()
	local tabela = Config.Economia.diaria
	local espera = Config.Economia.diariaHoras * 3600
	local em, sequencia = estado.diaria.em or 0, estado.diaria.sequencia or 0
	local passou = agora() - em
	local pronto = passou >= espera
	local dia = if pronto and passou >= 48 * 3600 then 1 else math.min(#tabela, sequencia + 1)
	return dia, pronto, espera - passou
end
local diariaGui, diaria, menuDiaria
local function atualizarDiaria()
	local dia, pronto, falta = calcularDiaria()
	hud.badgeDiaria.Visible = pronto
	if menuDiaria and menuDiaria.IsOpen then
		Telas.estadoDiaria(UI, diaria, dia, pronto, "EM " .. relogioLongo(falta))
	end
end
diariaGui, diaria, menuDiaria = janela("MenuDiaria", function(gui)
	return Telas.diaria(UI, gui, Config, { dia = 1, pronto = false, espera = "" })
end, atualizarDiaria)
for n, botao in diaria.botoes do
	ligar(botao, function()
		local dia, pronto = calcularDiaria()
		if n == dia and pronto then
			pedir("diaria")
		elseif n < dia then
			Motion.Float(botao, "Já pego", BRANCO)
		else
			Motion.Shake(botao)
			Motion.Play(diariaGui.Sons, "Refus")
		end
	end, diariaGui.Sons)
end

-- =====================================================================================================
-- Segredos
-- =====================================================================================================
local seg, menuSegredos
local function atualizarSegredos()
	sujo.segredos = false
	Telas.preencherSegredos(UI, seg, Config, estado.segredos)
end
_, seg, menuSegredos = janela("MenuSegredos", function(gui)
	return Telas.segredos(UI, gui, Config, {})
end, function()
	if sujo.segredos then
		atualizarSegredos()
	end
end)

-- =====================================================================================================
-- Habilidades: comprar com moedas, equipar uma (o ADM já tem todas)
-- =====================================================================================================
local hab, menuHabilidades
local function atualizarHabilidades()
	local h = estado.habilidades
	Telas.preencherHabilidades(UI, hab, Config, { possui = h.possui, equipada = h.equipada, adm = h.adm, moedas = estado.moedas })
end
_, hab, menuHabilidades = janela("MenuHabilidades", function(gui)
	return Telas.habilidades(UI, gui, Config, { moedas = "0" })
end, atualizarHabilidades)
for id, botao in hab.botoes do
	ligar(botao, function()
		local qual = botao:GetAttribute("Acao")
		if qual == "comprar" then
			acao:FireServer("habilidadeComprar", id)
		elseif qual == "equipar" then
			acao:FireServer("habilidadeEquipar", id)
		end
	end, botao:FindFirstAncestorOfClass("ScreenGui"):FindFirstChild("Sons"))
end
atualizarHabilidades()

-- =====================================================================================================
-- Trocas: lista de jogadores, pedido recebido e a janela da troca
-- =====================================================================================================
local function retrato(userId: number): string
	return string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", userId)
end
local jogadoresGui, jog, menuJogadores
local enviados = {}
local function atualizarJogadores()
	local lista = {}
	for _, outro in Players:GetPlayers() do
		if outro ~= player then
			table.insert(lista, { userId = outro.UserId, nome = outro.DisplayName, usuario = outro.Name, retrato = retrato(outro.UserId) })
		end
	end
	table.sort(lista, function(a, b)
		return string.lower(a.nome) < string.lower(b.nome)
	end)
	local botoes = Telas.preencherJogadores(UI, jog, lista)
	for userId, botao in botoes do
		ligar(botao, function()
			if os.clock() - (enviados[userId] or 0) < 4 then
				Motion.Shake(botao)
				return
			end
			enviados[userId] = os.clock()
			pedir("trocaPedir", userId)
			UI.SetButtonText(botao, "Enviado!")
			UI.SetDisabled(botao, true)
			task.delay(4, function()
				if botao.Parent then
					UI.SetButtonText(botao, "Propor troca")
					UI.SetDisabled(botao, false)
				end
			end)
		end, jogadoresGui.Sons)
	end
end
jogadoresGui, jog, menuJogadores = janela("MenuJogadores", function(gui)
	return Telas.jogadores(UI, gui, {})
end, atualizarJogadores)
local function listaMudou()
	if menuJogadores.IsOpen then
		atualizarJogadores()
	end
end
Players.PlayerAdded:Connect(listaMudou)
Players.PlayerRemoving:Connect(function()
	task.defer(listaMudou)
end)

-- =====================================================================================================
-- Painel do ADM: dar e tirar o Bob Místico de quem está no servidor
-- =====================================================================================================
local admGui, adm, menuAdm
local function atualizarAdm()
	local lista = {}
	for _, outro in Players:GetPlayers() do
		table.insert(lista, { userId = outro.UserId, nome = outro.DisplayName, usuario = outro.Name, retrato = retrato(outro.UserId),
			tem = outro:GetAttribute("Boneco") == true, adm = outro:GetAttribute("Adm") == true })
	end
	table.sort(lista, function(a, b)
		if a.adm ~= b.adm then
			return a.adm
		end
		return string.lower(a.nome) < string.lower(b.nome)
	end)
	local botoes = Telas.preencherAdm(UI, adm, lista)
	for userId, botao in botoes do
		ligar(botao, function()
			local alvo = Players:GetPlayerByUserId(userId)
			if not alvo then
				return
			end
			pedir(if alvo:GetAttribute("Boneco") then "admTirar" else "admDar", userId)
			UI.SetDisabled(botao, true)
		end, admGui.Sons)
	end
end
local function vitrineAdm()
	local antiga = adm.vitrine:FindFirstChild("Miniatura")
	if antiga then
		antiga:Destroy()
	end
	local malha = Shared:FindFirstChild("BobMistico")
	local modelo = if malha then malha:Clone() else Modelos.boneco()
	UI.Miniatura(adm.vitrine, modelo, { Size = UDim2.fromScale(1, 1), ZIndex = 6, Giro = CFrame.Angles(math.rad(-6), math.rad(-24), 0), Folga = 0.92 })
end
admGui, adm, menuAdm = janela("MenuAdm", function(gui)
	return Telas.adm(UI, gui, {})
end, function()
	atualizarAdm()
	vitrineAdm()
end)
local function admMudou()
	if menuAdm.IsOpen then
		atualizarAdm()
	end
end
local function vigiarJogador(outro: Player)
	outro:GetAttributeChangedSignal("Boneco"):Connect(admMudou)
	outro:GetAttributeChangedSignal("Adm"):Connect(admMudou)
end
for _, outro in Players:GetPlayers() do
	vigiarJogador(outro)
end
Players.PlayerAdded:Connect(function(outro)
	vigiarJogador(outro)
	admMudou()
end)
Players.PlayerRemoving:Connect(function()
	task.defer(admMudou)
end)
Shared.ChildAdded:Connect(function(filho)
	if filho.Name == "BobMistico" and menuAdm.IsOpen then
		vitrineAdm()
	end
end)

local pedidoAtual = nil
local function mostrarPedido(d)
	if pedidoAtual then
		pedidoAtual.painel:Destroy()
	end
	local refs = Telas.pedidoTroca(UI, avisosGui, d.nome, retrato(d.userId))
	pedidoAtual = refs
	local entrada = Instance.new("NumberValue")
	entrada.Value = 0.6
	Motion.BindResponsive(refs.escala, 1, entrada)
	TweenService:Create(entrada, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 }):Play()
	Motion.Play(sonsAvisos, "Ouverture")
	local function fechar(resposta: boolean?)
		if pedidoAtual ~= refs then
			return
		end
		pedidoAtual = nil
		if resposta ~= nil then
			pedir("trocaResponder", d.userId, resposta)
		end
		refs.painel:Destroy()
	end
	ligar(refs.aceitar, function()
		fechar(true)
	end, sonsAvisos)
	ligar(refs.recusar, function()
		fechar(false)
	end, sonsAvisos)
	TweenService:Create(refs.tempo, TweenInfo.new(20, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) }):Play()
	task.delay(20, fechar)
end

local trocaGui, troca, menuTroca = janela("MenuTroca", function(gui)
	return Telas.trocas(UI, Modelos, gui, Itens, {})
end)
local function ordenarPorRaridade(lista)
	table.sort(lista, function(a, b)
		local ia, ib = Itens.POR_ID[a.id], Itens.POR_ID[b.id]
		local ra, rb = Itens.ORDEM[ia.raridade], Itens.ORDEM[ib.raridade]
		if ra ~= rb then
			return ra > rb
		end
		return ia.nome < ib.nome
	end)
	return lista
end
local function estadoConfirmar(): (string, boolean)
	if not sessao then
		return "Confirmar", false
	end
	if sessao.voce.confirmou then
		return "Esperando…", false
	end
	if sessao.fase == "contando" then
		local falta = sessao.confirmarEm - agora()
		if falta > 0 then
			return string.format("Confirmar (%d)", math.ceil(falta)), false
		end
		return "Confirmar", true
	end
	return "Confirmar", false
end
local function atualizarTroca()
	if not sessao then
		return
	end
	local minha, dele, total = {}, {}, 0
	for id, n in sessao.voce.itens do
		table.insert(minha, { id = id, n = n })
		total += n
	end
	for id, n in sessao.outro.itens do
		table.insert(dele, { id = id, n = n })
	end
	local inventario = {}
	for _, item in Itens.LISTA do
		local resta = if item.padrao then 0 else (estado.inventario[item.id] or 0) - (sessao.voce.itens[item.id] or 0)
		if resta > 0 then
			table.insert(inventario, { id = item.id, n = resta })
		end
	end
	local texto, pode = estadoConfirmar()
	local slots = Telas.preencherTroca(UI, Modelos, Itens, troca, {
		outro = sessao.outro.nome, minha = ordenarPorRaridade(minha), dele = ordenarPorRaridade(dele),
		prontoEu = sessao.voce.pronto, prontoOutro = sessao.outro.pronto, confirmouEu = sessao.voce.confirmou,
		confirmouOutro = sessao.outro.confirmou, inventario = ordenarPorRaridade(inventario), confirmar = texto, podeConfirmar = pode,
	})
	local id = sessao.id
	for itemId, slot in slots.inventario do
		ligar(slot, function()
			if total >= 8 then
				Motion.Float(slot, "Máximo de 8 itens")
				Motion.Play(trocaGui.Sons, "Refus")
				return
			end
			pedir("trocaItem", id, itemId, 1)
		end, trocaGui.Sons, 1.03)
	end
	for itemId, slot in slots.minha do
		ligar(slot, function()
			pedir("trocaItem", id, itemId, -1)
		end, trocaGui.Sons, 1.03)
	end
	registrarPrisma(troca.janela.Corps)
end
ligar(troca.pronto, function()
	if sessao then
		pedir("trocaPronto", sessao.id, not sessao.voce.pronto)
	end
end, trocaGui.Sons)
ligar(troca.confirmar, function()
	local _, pode = estadoConfirmar()
	if not pode then
		Motion.Shake(troca.confirmar)
		return
	end
	pedir("trocaConfirmar", sessao.id)
end, trocaGui.Sons)
-- Fechar a janela (X, Esc, morrer) cancela a troca.
troca.janela.Fenetre:GetPropertyChangedSignal("Visible"):Connect(function()
	if not troca.janela.Fenetre.Visible and sessao then
		pedir("trocaCancelar", sessao.id)
		sessao = nil
	end
end)

-- =====================================================================================================
-- Roleta do baú e revelação
-- =====================================================================================================
local roletaGui = tela("LobbyRoleta", 30)
local sonsRoleta = roletaGui.Sons
local function revelar(item, bau, fundo: TextButton)
	local r = Telas.revelacao(UI, Modelos, roletaGui, Itens, { item = item.id, denovo = "De novo  " .. numero(bau.preco) })
	local entrada = Instance.new("NumberValue")
	entrada.Value = 0.5
	Motion.BindResponsive(r.escala, 1, entrada)
	TweenService:Create(entrada, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 }):Play()
	registrarPrisma(r.banner)
	local dica = UI.Pill(roletaGui, "Toque fora para fechar", { Name = "Dica", Position = UDim2.new(0.5, 0, 1, -36), TextSize = 17, ZIndex = 20 })
	local fechado = false
	local function fechar()
		if fechado then
			return
		end
		fechado = true
		girando = false
		r.banner:Destroy()
		dica:Destroy()
		TweenService:Create(fundo, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
		task.delay(0.22, function()
			fundo:Destroy()
		end)
	end
	ligar(r.equipar, function()
		pedir("equipar", item.id)
		toast(item.nome .. " equipado!", "ok")
		fechar()
	end, sonsRoleta)
	r.banner.Active = true -- tocar no próprio painel não fecha; só fora dele
	ligar(r.denovo, function()
		if faltaMoedas(r.denovo, bau.preco, sonsRoleta) then
			return
		end
		fechar()
		girando = true
		pedir("abrirBau", bau.id)
		task.delay(3, function()
			-- Se o servidor recusar (sem moedas, pedido rápido demais), destrava.
			if girando and not roletaGui:FindFirstChild("Fundo") then
				girando = false
			end
		end)
	end, sonsRoleta)
	fundo.Activated:Connect(fechar)
end

local function rodarBau(d)
	local bau, ganho = Itens.BAU[d.bau], Itens.POR_ID[d.item]
	if not bau or not ganho then
		girando = false
		return
	end
	girando = true
	menuLoja.Close()
	local fundo = UI.new("TextButton", { Name = "Fundo", Text = "", AutoButtonColor = false, BackgroundColor3 = RGB(0, 0, 0),
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1 }, roletaGui)
	TweenService:Create(fundo, TweenInfo.new(0.25), { BackgroundTransparency = 0.4 }):Play()
	local sorte = Random.new()
	local ALVO, TOTAL = 38, 44
	local plano = {}
	for i = 1, TOTAL do
		local item = if i == ALVO then ganho else Itens.sortear(bau.id, function()
			return sorte:NextNumber()
		end)
		plano[i] = (item or ganho).id
	end
	local r = Telas.roleta(UI, Modelos, roletaGui, Itens, plano, bau.nome)
	Motion.BindResponsive(r.escala)
	registrarPrisma(r.trilho)
	local meio = 450
	local destino = meio - (6 + (ALVO - 1) * r.passo + 63) + sorte:NextInteger(-46, 46)
	local posicao = Instance.new("NumberValue")
	local ultimo = 0
	posicao.Changed:Connect(function(x)
		r.trilho.Position = UDim2.fromOffset(x, 10)
		local indice = (meio - x - 6) // r.passo
		if indice ~= ultimo then
			ultimo = indice
			Motion.Play(sonsRoleta, "Carte", 1.45 + sorte:NextNumber() * 0.2)
		end
	end)
	local giro = TweenService:Create(posicao, TweenInfo.new(5.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Value = destino })
	giro:Play()
	giro.Completed:Wait()
	local slot = r.slots[ALVO]
	local selecao = slot and slot:FindFirstChild("Lisere") and slot.Lisere:FindFirstChild("Selection")
	if selecao then
		selecao.Enabled = true
		Motion.PulseStroke(selecao, 2, 0.8, 6)
	end
	Motion.Play(sonsRoleta, "Achat")
	if ganho.raridade == "lendario" or ganho.raridade == "prisma" then
		Motion.Play(sonsRoleta, "Sino")
	end
	task.wait(0.9)
	r.raiz:Destroy()
	revelar(ganho, bau, fundo)
end

-- =====================================================================================================
-- Tirolesa (o servidor confere a largada; aqui o personagem desce preso na roldana)
-- =====================================================================================================
local naTirolesa = false
-- Braços para cima segurando a barra: gira cada ombro em volta do eixo "direita" do personagem (serve para R6 e
-- R15). Com PlatformStand o Animate para as animações, então o Transform escrito aqui fica valendo.
local OMBROS = { "RightShoulder", "LeftShoulder", "Right Shoulder", "Left Shoulder" }
local function ombros(personagem: Model)
	local lista = {}
	for _, nome in OMBROS do
		local junta = personagem:FindFirstChild(nome, true)
		if junta and (junta:IsA("Motor6D") or junta:IsA("AnimationConstraint")) then
			table.insert(lista, junta)
		end
	end
	return lista
end
local function erguerBracos(juntas, raiz: BasePart, angulo: number)
	for _, junta in juntas do
		local parte0 = junta.Part0
		if parte0 then
			local pivo = parte0.CFrame * junta.C0
			local eixo = pivo:VectorToObjectSpace(raiz.CFrame.RightVector)
			junta.Transform = CFrame.fromAxisAngle(eixo, angulo)
		end
	end
end

local function tirolesa(d)
	local personagem = player.Character
	local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart")
	local humanoide = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if naTirolesa or not raiz or not humanoide or humanoide.Health <= 0 or typeof(d.de) ~= "Vector3" or typeof(d.ate) ~= "Vector3" then
		return
	end
	naTirolesa = true
	local de, ate, duracao = d.de, d.ate, d.duracao or 4.6
	local caminho = ate - de
	local frente = Vector3.new(caminho.X, 0, caminho.Z).Unit
	-- A corda passa pelo ponto; a barra fica 1,6 abaixo e o centro do corpo 4,5 abaixo (mãos na barra).
	local QUEDA, BARRA = Vector3.new(0, 4.5, 0), Vector3.new(0, 1.6, 0)
	local anexo = Instance.new("Attachment")
	anexo.Name = "Tirolesa"
	anexo.Parent = raiz
	local puxar = Instance.new("AlignPosition")
	puxar.Mode = Enum.PositionAlignmentMode.OneAttachment
	puxar.Attachment0 = anexo
	puxar.MaxForce = 1e7
	puxar.MaxVelocity = 250
	puxar.Responsiveness = 120
	puxar.Position = de - QUEDA
	puxar.Parent = raiz
	local girar = Instance.new("AlignOrientation")
	girar.Mode = Enum.OrientationAlignmentMode.OneAttachment
	girar.Attachment0 = anexo
	girar.MaxTorque = 1e7
	girar.Responsiveness = 60
	girar.CFrame = CFrame.lookAt(Vector3.zero, frente)
	girar.Parent = raiz
	humanoide.PlatformStand = true
	local juntas = ombros(personagem)
	-- Roldana só no cliente: roda na corda, haste e a barra que o personagem segura.
	local roldana = Instance.new("Model")
	roldana.Name = "Roldana"
	local function peca(nome, tamanho, cor, material, forma)
		local p = Instance.new("Part")
		p.Name = nome
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Size, p.Color, p.Material = tamanho, cor, material
		if forma then
			p.Shape = forma
		end
		p.Parent = roldana
		return p
	end
	local roda = peca("Roda", Vector3.new(0.35, 0.9, 0.9), RGB(60, 58, 64), Enum.Material.Metal, Enum.PartType.Cylinder)
	local haste = peca("Haste", Vector3.new(0.16, 1.6, 0.16), RGB(120, 96, 60), Enum.Material.Metal)
	local barra = peca("Barra", Vector3.new(2.8, 0.22, 0.22), RGB(150, 120, 70), Enum.Material.Wood)
	roldana.Parent = workspace
	local vento = Instance.new("Sound")
	vento.SoundId = "rbxasset://sounds/action_falling.mp3"
	vento.Looped = true
	vento.Volume = 0
	vento.Parent = raiz
	vento:Play()
	local t0 = os.clock()
	local conexoes = {}
	local function terminar(pular: boolean)
		if not naTirolesa then
			return
		end
		naTirolesa = false
		for _, c in conexoes do
			c:Disconnect()
		end
		puxar:Destroy()
		girar:Destroy()
		anexo:Destroy()
		roldana:Destroy()
		vento:Destroy()
		for _, junta in juntas do
			if junta.Parent then
				junta.Transform = CFrame.identity
			end
		end
		if humanoide.Parent then
			humanoide.PlatformStand = false
			humanoide:ChangeState(Enum.HumanoidStateType.Freefall)
		end
		if pular and raiz.Parent then
			raiz.AssemblyLinearVelocity = frente * 22 + Vector3.new(0, 14, 0)
		end
	end
	table.insert(conexoes, RunService.Stepped:Connect(function()
		erguerBracos(juntas, raiz, math.rad(172))
	end))
	table.insert(conexoes, RunService.Heartbeat:Connect(function()
		if not raiz.Parent or humanoide.Health <= 0 then
			terminar(false)
			return
		end
		local k = math.clamp((os.clock() - t0) / duracao, 0, 1)
		local s = k * k * (3 - 2 * k)
		local ponto = de:Lerp(ate, s)
		puxar.Position = ponto - QUEDA
		erguerBracos(juntas, raiz, math.rad(172))
		local cf = CFrame.lookAt(ponto, ponto + caminho)
		roda.CFrame = cf * CFrame.Angles(-os.clock() * 20, 0, 0)
		haste.CFrame = CFrame.lookAt(ponto - BARRA / 2, ponto - BARRA / 2 + frente)
		barra.CFrame = CFrame.lookAt(ponto - BARRA, ponto - BARRA + frente)
		vento.Volume = 0.7 * math.sin(math.pi * k)
		vento.PlaybackSpeed = 0.85 + 0.5 * math.sin(math.pi * k)
		if k >= 1 then
			terminar(true)
		end
	end))
end

-- =====================================================================================================
-- Cortina (elevador e alçapão)
-- =====================================================================================================
local function escurecer(d)
	local duracao = d.duracao or 1.6
	cortina.Visible = true
	cortinaTexto.Text = d.texto or ""
	local entra = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(cortina, entra, { BackgroundTransparency = 0 }):Play()
	TweenService:Create(cortinaTexto, entra, { TextTransparency = 0 }):Play()
	if cortinaContorno then
		TweenService:Create(cortinaContorno, entra, { Transparency = 0 }):Play()
	end
	task.delay(duracao, function()
		local sai = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(cortina, sai, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(cortinaTexto, sai, { TextTransparency = 1 }):Play()
		if cortinaContorno then
			TweenService:Create(cortinaContorno, sai, { Transparency = 1 }):Play()
		end
		task.delay(0.52, function()
			if cortina.BackgroundTransparency > 0.99 then
				cortina.Visible = false
			end
		end)
	end)
end

-- =====================================================================================================
-- Rodada, voto e obby no HUD
-- =====================================================================================================
local meuVoto: number? = nil
local ultimaFase = nil
local corrida = nil -- obby em andamento: { inicio, etapa, total }
local function atualizarStatus()
	local fase = remotos:GetAttribute("Fase") or "intermissao"
	local resto = (remotos:GetAttribute("FaseFim") or 0) - agora()
	if fase ~= ultimaFase then
		if fase == "intermissao" then
			meuVoto = nil
		end
		ultimaFase = fase
	end
	local titulo, linha
	if fase == "intermissao" then
		titulo = "Intermissão " .. relogio(resto)
		local jogadores = remotos:GetAttribute("Jogadores") or 1
		if meuVoto then
			linha = string.format('Seu voto: <font color="#F2D58F">%s</font>', Config.Maps[meuVoto] or "")
		elseif Config.Bots and jogadores < Config.Bots.ate then
			linha = string.format('Poucos jogadores: a partida terá <font color="#F2D58F">%d bots</font>', Config.Bots.total - jogadores)
		elseif jogadores < Config.Rodada.minimoJogadores then
			linha = string.format('Esperando jogadores <font color="#F2D58F">%d/%d</font>', jogadores, Config.Rodada.minimoJogadores)
		else
			linha = 'Pise num botão do palco para <font color="#F2D58F">votar</font>'
		end
	elseif fase == "anuncio" then
		titulo = "Mapa escolhido"
		linha = string.format('Próximo mapa: <font color="#F2D58F">%s</font>', remotos:GetAttribute("Mapa") or "")
	elseif fase == "partida" then
		titulo = (remotos:GetAttribute("Mapa") or "Partida") .. "  " .. relogio(resto)
		local papel = player:GetAttribute("Papel")
		local nomes = { assassino = '<font color="#DE6064">Assassino</font>', xerife = '<font color="#78AAEC">Xerife</font>',
			inocente = '<font color="#84CE96">Inocente</font>', heroi = '<font color="#F2D58F">Herói</font>', treino = '<font color="#F2D58F">Treino</font>' }
		if player:GetAttribute("NaPartida") and papel then
			linha = "Você é " .. (nomes[papel] or papel)
		else
			linha = 'Partida em andamento: <font color="#F2D58F">espere a próxima</font>'
		end
	else
		titulo = "Fim da rodada"
		linha = 'A próxima rodada <font color="#F2D58F">já vai começar</font>'
	end
	UI.SetButtonText(hud.status, titulo)
	if textoVoto then
		textoVoto.Text = linha
	end
	if corrida and textoObby then
		textoObby.Text = string.format('Obby <font color="#F2D58F">%s</font>   etapa %d/%d', relogio(os.clock() - corrida.inicio), corrida.etapa, corrida.total)
	end
end
ligar(hud.status, function()
	toast("Pise num botão do palco de votação para escolher o próximo mapa.", "info")
end, sonsHud)

-- =====================================================================================================
-- Botões do HUD
-- =====================================================================================================
-- Na vila (partida) o menu some e nada de lojas ou trocas.
local menuEsquerda = hudGui:FindFirstChild("MenuGauche")
local function modoPartida()
	local naPartida = player:GetAttribute("NaPartida") == true
	if menuEsquerda then
		menuEsquerda.Visible = not naPartida
	end
	if naPartida then
		for _, menu in menus do
			menu.Close()
		end
	end
end
player:GetAttributeChangedSignal("NaPartida"):Connect(modoPartida)
player:GetAttributeChangedSignal("Papel"):Connect(atualizarStatus)

local function seLivre(fn)
	return function()
		if girando or sessao or player:GetAttribute("NaPartida") then
			Motion.Play(sonsHud, "Refus")
			return
		end
		fn()
	end
end
ligar(hud.diaria, seLivre(menuDiaria.Open), sonsHud)
ligar(hud.menu.Baus, seLivre(function()
	abrirLoja(nil)
end), sonsHud)
ligar(hud.menu.Inventario, seLivre(menuItens.Open), sonsHud)
ligar(hud.menu.Trocas, seLivre(menuJogadores.Open), sonsHud)
ligar(hud.menu.Segredos, seLivre(menuSegredos.Open), sonsHud)
ligar(hud.menu.Habilidades, seLivre(menuHabilidades.Open), sonsHud)

-- Botão do painel do ADM no menu da esquerda (só aparece para quem é ADM).
local function botaoAdm()
	if not player:GetAttribute("Adm") or hud.menu.Adm or not menuEsquerda then
		return
	end
	local b = UI.Botao(menuEsquerda, { Name = "Adm", Estilo = "escuro", Size = Vector2.new(196, 50), Position = UDim2.fromOffset(98, 25 + 6 * 58),
		Texto = "Painel ADM", Tamanho = 19, AlignX = Enum.TextXAlignment.Left, Recuo = 46 })
	menuEsquerda.Size = UDim2.fromOffset(200, 406)
	UI.Miniatura(b, Modelos.boneco(), { Size = UDim2.fromOffset(46, 46), Position = UDim2.new(0, 28, 0.5, 0), ZIndex = 9, Folga = 0.85,
		Giro = CFrame.Angles(math.rad(-8), math.rad(-25), 0) })
	hud.menu.Adm = b
	ligar(b, seLivre(menuAdm.Open), sonsHud)
end
player:GetAttributeChangedSignal("Adm"):Connect(botaoAdm)
botaoAdm()

-- =====================================================================================================
-- Avisos do servidor
-- =====================================================================================================
local ICONE_SEGREDO = {}
for _, s in Telas.SEGREDOS do
	ICONE_SEGREDO[s.id] = s.icone
end

local tratar = {}
function tratar.estado(d)
	estado.moedas = d.moedas or estado.moedas
	estado.inventario = d.inventario or {}
	estado.equipado = d.equipado or {}
	atualizarIconeItens(estado.equipado.faca)
	estado.segredos = d.segredos or {}
	estado.obby = d.obby or estado.obby
	estado.diaria = d.diaria or estado.diaria
	estado.stats = d.stats or {}
	mostrarMoedas(estado.moedas)
	atualizarLoja()
	atualizarDiaria()
	atualizarHabilidades()
	sujo.inventario, sujo.segredos = true, true
	if menuItens.IsOpen then
		atualizarInventario()
	end
	if menuSegredos.IsOpen then
		atualizarSegredos()
	end
	if sessao then
		atualizarTroca()
	end
end
function tratar.habilidades(d)
	estado.habilidades = { possui = if type(d.possui) == "table" then d.possui else {}, equipada = if type(d.equipada) == "string" then d.equipada else "",
		adm = d.adm == true }
	atualizarHabilidades()
end
function tratar.moedas(d)
	Motion.Float(hud.moedas, "+" .. numero(d.quantia or 0), OURO)
	Motion.Play(sonsHud, "Achat")
	if type(d.motivo) == "string" and string.find(d.motivo, "Recompensa diária", 1, true) then
		faixa("Recompensa diária!", string.format('%s  <font color="#F2D58F">+%s moedas</font>', d.motivo, numero(d.quantia or 0)), I.presente)
		if menuDiaria.IsOpen then
			menuDiaria.Close()
		end
	end
end
function tratar.toast(d)
	toast(tostring(d.texto or ""), d.tipo)
end
function tratar.voto(d)
	meuVoto = d.slot
	Motion.Play(sonsHud, "Carte")
	toast("Seu voto: " .. tostring(d.mapa), "ok")
	atualizarStatus()
end
function tratar.rodada(d)
	if d.fase == "anuncio" then
		faixa("Mapa escolhido!", string.format('<font color="#F2D58F">%s</font>', tostring(d.mapa)), I.estrela)
	end
end
function tratar.loja(d)
	abrirLoja(d.bau)
end
function tratar.bau(d)
	task.spawn(rodarBau, d)
end
function tratar.troca(d)
	local nova = not sessao or sessao.id ~= d.id
	sessao = d
	if nova then
		for _, menu in { menuLoja, menuItens, menuDiaria, menuSegredos, menuJogadores, menuAdm, menuHabilidades } do
			menu.Close()
		end
		if pedidoAtual then
			pedidoAtual.painel:Destroy()
			pedidoAtual = nil
		end
	end
	atualizarTroca()
	if not menuTroca.IsOpen then
		menuTroca.Open()
	end
end
function tratar.trocaFim(d)
	sessao = nil
	menuTroca.Close()
	if d.ok then
		faixa("Troca feita!", "Os itens já estão no seu inventário.", I.troca)
	else
		toast(tostring(d.motivo or "Troca cancelada."), "erro")
	end
end
function tratar.trocaPedido(d)
	mostrarPedido(d)
end
function tratar.segredo(d)
	sujo.segredos = true
	faixa("Segredo encontrado!", string.format('%s  <font color="#F2D58F">+%d moedas</font>', tostring(d.nome), d.premio or 0), ICONE_SEGREDO[d.id])
end
function tratar.obby(d)
	if d.fase == "inicio" then
		corrida = { inicio = os.clock(), etapa = 0, total = d.total or 0 }
		hud.obby.Visible = true
		toast("Obby! Chegue ao fim sem cair.", "info")
	elseif d.fase == "etapa" and corrida then
		corrida.etapa = d.etapa
		Motion.Play(sonsHud, "Carte")
	elseif d.fase == "caiu" then
		toast(string.format("Caiu! De volta à etapa %d.", d.etapa or 0), "erro")
	elseif d.fase == "fim" then
		corrida = nil
		hud.obby.Visible = false
		local linha = "Tempo " .. cronometro(d.tempo or 0)
		if d.recorde then
			linha ..= '  <font color="#F2D58F">Recorde!</font>'
		end
		if (d.premio or 0) > 0 then
			linha ..= string.format('  <font color="#F2D58F">+%d moedas</font>', d.premio)
		end
		faixa("Obby completo!", linha, I.trofeu)
	elseif d.fase == "cancelado" then
		corrida = nil
		hud.obby.Visible = false
	end
end
function tratar.fade(d)
	escurecer(d)
end
function tratar.tirolesa(d)
	task.spawn(tirolesa, d)
end

aviso.OnClientEvent:Connect(function(tipo, dados)
	local fn = tratar[tipo]
	if fn and type(dados) == "table" then
		local ok, erro = pcall(fn, dados)
		if not ok then
			warn("[Lobby] aviso", tipo, erro)
		end
	end
end)

-- Relógios: status da rodada (4x por segundo), diária e contagem da troca (1x por segundo).
task.spawn(function()
	local volta = 0
	while true do
		atualizarStatus()
		volta += 1
		if volta % 4 == 0 then
			atualizarDiaria()
			if sessao and sessao.fase == "contando" then
				local texto, pode = estadoConfirmar()
				UI.SetButtonText(troca.confirmar, texto)
				UI.SetDisabled(troca.confirmar, not pode)
			end
		end
		task.wait(0.25)
	end
end)
remotos:GetAttributeChangedSignal("Fase"):Connect(atualizarStatus)

pedir("sincronizar")
