--!nonstrict
-- Telas do lobby no estilo Mansão (kit em ReplicatedStorage.Shared.MansaoUI.Mansao): madeira escura, latão,
-- pergaminho, títulos serifados e miniaturas 3D no lugar de figurinhas. Só monta as instâncias (não usa serviços),
-- então roda igual no jogo e na prévia (tools/ui_preview). O controlador (LobbyUI.client.luau) liga os botões, os
-- dados e as animações (StudMotion). Os nomes internos (Fenetre, Corps, Carte_*, Case_*...) são os que o
-- controlador e os testes procuram.

local Telas = {}

local RGB = Color3.fromRGB
local OURO = "#F2D58F" -- destaque em texto rico (latão claro)
Telas.OURO = OURO

-- Ícones viram miniaturas 3D (nome do modelo no kit).
Telas.ICONES = { presente = "relogio", estrela = "carta", troca = "carta", trofeu = "moedas", lupa = "lupa", bau = "bau", relogio = "relogio",
	carta = "carta", moedas = "moedas" }

-- Cores dos baús na miniatura (madeira e metal por nível).
local CORES_BAU = {
	comum = { madeira = RGB(104, 62, 36), metal = RGB(150, 150, 156) },
	raro = { madeira = RGB(52, 40, 60), metal = RGB(110, 150, 220) },
	lendario = { madeira = RGB(70, 22, 26), metal = RGB(226, 180, 80) },
	prisma = { madeira = RGB(30, 26, 44), metal = RGB(236, 170, 230) },
}

function Telas.preparar(_UI)
	-- O kit Mansão já vem pronto; fica para o controlador e a prévia chamarem como antes.
end

local function limpar(pai: Instance)
	for _, filho in pai:GetChildren() do
		if filho:IsA("GuiObject") then
			filho:Destroy()
		end
	end
end
Telas.limpar = limpar

local function quantidade(n: number?): string?
	return if (n or 1) > 1 then "x" .. n else nil
end

local function numero(n: number): string
	local s = tostring(math.floor(math.abs(n) + 0.5))
	local partes = {}
	while #s > 3 do
		table.insert(partes, 1, string.sub(s, -3))
		s = string.sub(s, 1, -4)
	end
	table.insert(partes, 1, s)
	return table.concat(partes, ".")
end

local function miniatura(UI, pai, nome: string?, p)
	local construtor = nome and UI.Modelos[nome]
	if not construtor then
		return nil
	end
	return UI.Miniatura(pai, construtor(p and p.Cores), p)
end
Telas.miniatura = miniatura

-- Item 3D dentro de um ViewportFrame (o mesmo modelo de peças do catálogo), inclinado e com luz quente.
function Telas.vitrine(UI, Modelos, item, pai: Instance, tamanho: UDim2, posicao: UDim2?, z: number?)
	local vp = UI.new("ViewportFrame", {
		Name = "Vitrine", BackgroundTransparency = 1, Size = tamanho, Position = posicao or UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = z or 6, Ambient = RGB(150, 136, 120), LightColor = RGB(255, 236, 206),
		LightDirection = Vector3.new(-0.6, -1, -0.8),
	}, pai)
	local modelo = Modelos.criar(item)
	-- O modelo é centrado na origem: girar cada peça em volta dela é o mesmo que PivotTo (e roda no Lune).
	local giro = CFrame.Angles(0, 0, math.rad(32)) * CFrame.Angles(math.rad(-18), math.rad(-14), 0)
	-- Quanto o item ocupa na tela (a câmera olha ao longo de Z): meia largura e meia altura.
	local meiaX, meiaY = 0.6, 0.6
	for _, parte in modelo:GetDescendants() do
		if parte:IsA("BasePart") then
			parte.CFrame = giro * parte.CFrame
			if parte.Transparency < 1 then
				local p = parte.CFrame.Position
				local folga = math.min(parte.Size.Magnitude, 0.8) / 2
				meiaX = math.max(meiaX, math.abs(p.X) + folga)
				meiaY = math.max(meiaY, math.abs(p.Y) + folga)
			end
		end
	end
	modelo.Parent = vp
	-- Câmera longe o bastante para o item caber inteiro, com margem, na proporção da vitrine.
	local proporcao = if tamanho.X.Offset > 0 and tamanho.Y.Offset > 0 then tamanho.X.Offset / tamanho.Y.Offset else 1
	local t = math.tan(math.rad(15))
	local distancia = math.max(meiaY / t, meiaX / (t * proporcao)) * 1.12
	local camera = UI.new("Camera", { Name = "Camera", FieldOfView = 30, CFrame = CFrame.lookAt(Vector3.new(0, 0.05, distancia), Vector3.new(0, 0.05, 0)) }, vp)
	vp.CurrentCamera = camera
	return vp
end

-- Moedas com a moeda desenhada e o número dourado (HUD e preços).
local function moedas(UI, pai, valor: string, p)
	p = p or {}
	local f = UI.new("Frame", { Name = p.Name or "Moedas", BackgroundTransparency = 1, Size = p.Size or UDim2.fromOffset(240, 44),
		Position = p.Position or UDim2.new(), AnchorPoint = p.AnchorPoint or Vector2.zero, ZIndex = p.ZIndex or 2 }, pai)
	local icone = p.Icon or 34
	UI.Moeda(f, { Tamanho = icone, Position = UDim2.new(0, icone / 2, 0.5, 0), ZIndex = f.ZIndex + 1 })
	UI.Texto(f, valor, { Name = "Valor", Fonte = "titulo", Tamanho = p.TextSize or 30, AlignX = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, -(icone + 8), 1, 0), Position = UDim2.new(0, icone + 8, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), ZIndex = f.ZIndex + 2,
		Degrade = UI.seq({ 0, RGB(255, 240, 190) }, { 0.55, RGB(236, 196, 110) }, { 1, RGB(196, 146, 60) }), Espessura = 1.6, TranspSombra = 0.1 })
	return f
end
Telas.moedas = moedas

--[[ HUD: status da rodada no alto (com relógio), menu de plaquinhas à esquerda com miniaturas 3D, moedas embaixo
	à esquerda e o cronômetro do obby (escondido) debaixo do status. dados.itemMenu = Model para o ícone de Itens. ]]
function Telas.hud(UI, gui, dados)
	dados = dados or {}
	local refs = {}
	local topo = UI.new("Frame", { Name = "BarraHaut", BackgroundTransparency = 1, Size = UDim2.fromOffset(330, 140),
		Position = UDim2.new(0.5, 0, 0, 6), AnchorPoint = Vector2.new(0.5, 0) }, gui)
	refs.escala = { UI.new("UIScale", { Name = "WindowScale", Scale = 0.8 }, topo) }
	refs.status = UI.Botao(topo, { Name = "Status", Estilo = "escuro", Size = Vector2.new(300, 52), Position = UDim2.new(0.5, 0, 0, 28),
		Texto = dados.status or "Intermissão 0:18", Tamanho = 22, Recuo = 30 })
	miniatura(UI, refs.status, "relogio", { Size = UDim2.fromOffset(40, 40), Position = UDim2.new(0, 28, 0.5, 0), ZIndex = 9 })
	refs.voto = UI.Fita(topo, dados.voto or ('Pise num botão do palco para <font color="' .. OURO .. '">votar</font>'), { Name = "Voto",
		Position = UDim2.new(0.5, 0, 0, 74), Tamanho = 15 })
	refs.obby = UI.Fita(topo, dados.obby or ('Obby <font color="' .. OURO .. '">0:42</font>  ·  etapa 5/12'), { Name = "Obby",
		Position = UDim2.new(0.5, 0, 0, 106), Tamanho = 15 })
	refs.obby.Visible = dados.obby ~= nil

	-- Menu: plaquinhas de madeira com miniatura 3D e o nome em letra serifada.
	local menu = UI.new("Frame", { Name = "MenuGauche", BackgroundTransparency = 1, Size = UDim2.fromOffset(200, 348),
		Position = UDim2.new(0, 14, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5) }, gui)
	table.insert(refs.escala, UI.new("UIScale", { Name = "WindowScale" }, menu))
	local itens = {
		{ "Diaria", "Diária", "relogio" },
		{ "Baus", "Baús", "bau" },
		{ "Inventario", "Itens", nil },
		{ "Trocas", "Trocas", "carta" },
		{ "Segredos", "Segredos", "lupa" },
		{ "Habilidades", "Habilidades", "raio" },
	}
	refs.menu = {}
	for i, b in itens do
		local botao = UI.Botao(menu, { Name = b[1], Estilo = "escuro", Size = Vector2.new(196, 50), Position = UDim2.fromOffset(98, 25 + (i - 1) * 58),
			Texto = b[2], Tamanho = 19, AlignX = Enum.TextXAlignment.Left, Recuo = 46 })
		if b[3] then
			miniatura(UI, botao, b[3], { Size = UDim2.fromOffset(42, 42), Position = UDim2.new(0, 28, 0.5, 0), ZIndex = 9 })
		elseif dados.itemMenu then
			UI.Miniatura(botao, dados.itemMenu, { Size = UDim2.fromOffset(44, 44), Position = UDim2.new(0, 28, 0.5, 0), ZIndex = 9,
				Giro = CFrame.Angles(0, 0, math.rad(35)) * CFrame.Angles(math.rad(-10), math.rad(-20), 0), Folga = 0.75 })
		end
		if b[1] == "Diaria" then
			refs.diaria = botao
		else
			refs.menu[b[1]] = botao
		end
	end
	refs.badgeDiaria = UI.Selo(refs.diaria, { Position = UDim2.new(1, -6, 0, 6) })
	refs.badgeDiaria.Visible = dados.diariaPronta ~= false

	-- Moedas (embaixo, esquerda) com uma sombra suave atrás para ler em cima do mundo.
	local dinheiro = UI.new("Frame", { Name = "HudArgent", BackgroundTransparency = 1, Size = UDim2.fromOffset(270, 60),
		Position = UDim2.new(0, 0, 1, 0), AnchorPoint = Vector2.new(0, 1) }, gui)
	table.insert(refs.escala, UI.new("UIScale", { Name = "WindowScale" }, dinheiro))
	local sombra = UI.new("Frame", { Name = "Fundo", BackgroundColor3 = RGB(10, 7, 5), BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 46),
		Position = UDim2.fromOffset(0, 8), ZIndex = 1 }, dinheiro)
	UI.Degrade(sombra, UI.seq(RGB(10, 7, 5), RGB(10, 7, 5)), 0,
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.7, 0.75), NumberSequenceKeypoint.new(1, 1) }))
	refs.moedas = moedas(UI, dinheiro, dados.moedas or "1.250", { Position = UDim2.fromOffset(14, 9), Size = UDim2.fromOffset(250, 44) })
	return refs
end

-- Loja de baús: um cartão por baú com miniatura, chances escritas e o botão de latão com o preço.
function Telas.baus(UI, gui, Itens, dados)
	dados = dados or {}
	local win = UI.Janela(gui, { Name = "Fenetre", Size = Vector2.new(640, 470), Titulo = "Baús", Subtitulo = "Abra com moedas", Visible = dados.visivel })
	local saldo = UI.Fita(win.Entete, string.format('<font color="%s">%s</font> moedas', OURO, dados.moedas or "1.250"), { Name = "Saldo",
		Position = UDim2.new(0, 22, 0, 34), AnchorPoint = Vector2.new(0, 0.5), Tamanho = 14 })
	local lista = UI.Lista(win.Corps, { Size = UDim2.fromScale(1, 1), Espaco = 10, RecuoTopo = 6 })
	local refs = { janela = win, cartoes = {}, paineis = {}, lista = lista, saldo = saldo:FindFirstChild("Texte") }
	for indice, bau in Itens.BAUS do
		local partes = {}
		local melhor = "comum"
		for _, raridade in Itens.RARIDADES do
			local chance = bau.chances[raridade.id]
			if chance then
				table.insert(partes, string.format('%s <font color="%s">%d%%</font>', raridade.nome, OURO, chance))
				melhor = raridade.id
			end
		end
		local possiveis = 0
		for raridadeId in bau.chances do
			possiveis += #Itens.daRaridade(raridadeId)
		end
		local cartao = UI.Caixa(lista, { Name = "Carte_" .. bau.id, Size = UDim2.new(1, -12, 0, 120), LayoutOrder = indice, Transparencia = 0.2 })
		UI.new("Frame", { Name = "Interieur", BackgroundColor3 = UI.Cor.latao, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
			ZIndex = 3 }, cartao)
		UI.Miniatura(cartao, UI.Modelos.bau(CORES_BAU[bau.id]), { Size = UDim2.fromOffset(104, 104), Position = UDim2.fromOffset(62, 60), ZIndex = 5 })
		UI.Texto(cartao, bau.nome, { Name = "Nom", Fonte = "tituloBold", Tamanho = 22, Size = UDim2.fromOffset(300, 28), Position = UDim2.fromOffset(122, 22),
			AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, ZIndex = 6 })
		local raridade = Itens.RARIDADE[melhor]
		UI.Texto(cartao, "ATÉ " .. UI.Maiusculas(raridade.nome), { Name = "Rarete", Fonte = "forte", Tamanho = 12, Cor = raridade.cor,
			Size = UDim2.fromOffset(300, 16), Position = UDim2.fromOffset(122, 44), AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, ZIndex = 6 })
		local chances = UI.Texto(cartao, table.concat(partes, "  ·  "), { Name = "Description", Tamanho = 14, Rich = true, Quebra = true, Cor = UI.Cor.texto2,
			Size = UDim2.fromOffset(300, 36), Position = UDim2.fromOffset(122, 76), AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, ZIndex = 6 })
		local _ = chances
		UI.Texto(cartao, string.format("%d itens possíveis", possiveis), { Name = "Stock", Tamanho = 13, Cor = UI.Cor.apagado, Fonte = "italico",
			Size = UDim2.fromOffset(200, 16), Position = UDim2.fromOffset(122, 104), AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, ZIndex = 6 })
		local botao = UI.Botao(cartao, { Name = "Abrir", Estilo = "ouro", Size = Vector2.new(140, 44), Position = UDim2.new(1, -82, 0.5, 0),
			Texto = numero(bau.preco), Tamanho = 20, Recuo = 24, ZIndex = 6 })
		UI.Moeda(botao, { Tamanho = 22, Position = UDim2.new(0, 24, 0.5, 0), ZIndex = 9 })
		refs.paineis[bau.id] = cartao
		refs.cartoes[bau.id] = botao
	end
	return refs
end

-- Habilidades: um cartão por habilidade com o ícone 3D, o que faz, tempo, recarga, quem usa e o botão (comprar com
-- moedas, equipar ou equipada). O ADM já tem todas.
Telas.ICONE_HABILIDADE = { velocidade = "raio", raiox = "olho", fantasma = "fantasma", pato = "patoIcone" }
local NOME_PAPEL = { assassino = "Assassino", xerife = "Xerife", heroi = "Herói", inocente = "Inocente" }
function Telas.quemUsa(quem: { string }): string
	local nomes = {}
	for _, papel in quem do
		-- O herói (quem pega o revólver caído) é um xerife: não precisa aparecer de novo.
		if not (papel == "heroi" and table.find(quem, "xerife")) then
			table.insert(nomes, NOME_PAPEL[papel] or papel)
		end
	end
	if #nomes <= 1 then
		return "Só " .. (nomes[1] or "")
	end
	return table.concat(nomes, ", ", 1, #nomes - 1) .. " e " .. nomes[#nomes]
end
function Telas.habilidades(UI, gui, Config, dados)
	dados = dados or {}
	local H = Config.Habilidades
	local win = UI.Janela(gui, { Name = "Fenetre", Size = Vector2.new(680, 500), Titulo = "Habilidades", Subtitulo = "Equipe uma e use na partida",
		Visible = dados.visivel })
	local saldo = UI.Fita(win.Entete, string.format('<font color="%s">%s</font> moedas', OURO, dados.moedas or "0"), { Name = "Saldo",
		Position = UDim2.new(0, 22, 0, 34), AnchorPoint = Vector2.new(0, 0.5), Tamanho = 14 })
	local lista = UI.Lista(win.Corps, { Size = UDim2.fromScale(1, 1), Espaco = 10, RecuoTopo = 6 })
	local refs = { janela = win, botoes = {}, lista = lista, saldo = saldo:FindFirstChild("Texte") }
	for indice, id in H.ordem do
		local h = H.lista[id]
		local cartao = UI.Caixa(lista, { Name = "Carte_" .. id, Size = UDim2.new(1, -12, 0, 120), LayoutOrder = indice, Transparencia = 0.2 })
		miniatura(UI, cartao, Telas.ICONE_HABILIDADE[id], { Size = UDim2.fromOffset(96, 96), Position = UDim2.fromOffset(60, 60), ZIndex = 5, Folga = 0.8 })
		UI.Texto(cartao, h.nome, { Name = "Nom", Fonte = "tituloBold", Tamanho = 21, Size = UDim2.fromOffset(330, 26), Position = UDim2.fromOffset(118, 20),
			AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, ZIndex = 6 })
		UI.Texto(cartao, UI.Maiusculas(string.format("%d s  ·  recarga %d s  ·  %s", h.duracao, h.recarga, Telas.quemUsa(h.quem))),
			{ Name = "Info", Fonte = "forte", Tamanho = 11, Cor = UI.Cor.latao, Size = UDim2.fromOffset(330, 16), Position = UDim2.fromOffset(118, 42),
				AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, Truncar = true, ZIndex = 6 })
		UI.Texto(cartao, h.texto, { Name = "Description", Tamanho = 14, Quebra = true, Cor = UI.Cor.texto2, Size = UDim2.fromOffset(340, 58),
			Position = UDim2.fromOffset(118, 82), AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, ZIndex = 6 })
		local botao = UI.Botao(cartao, { Name = "Acao", Estilo = "ouro", Size = Vector2.new(146, 44), Position = UDim2.new(1, -84, 0.5, 0),
			Texto = numero(h.preco), Tamanho = 19, Recuo = 24, ZIndex = 6 })
		UI.Moeda(botao, { Tamanho = 22, Position = UDim2.new(0, 24, 0.5, 0), ZIndex = 9 })
		refs.botoes[id] = botao
	end
	return refs
end
-- estado = { possui = { [id] = true }, equipada = id, adm = bool, moedas = número }.
function Telas.preencherHabilidades(UI, refs, Config, estado)
	estado = estado or {}
	local possui = estado.possui or {}
	for id, botao in refs.botoes do
		local h = Config.Habilidades.lista[id]
		local tem = estado.adm == true or possui[id] == true
		local moeda = botao:FindFirstChild("Moeda")
		local texto = botao:FindFirstChild("Texte")
		if tem then
			local equipada = estado.equipada == id
			UI.Recolor(botao, if equipada then "verde" else "escuro")
			UI.SetButtonText(botao, if equipada then "Equipada" else "Equipar")
			if moeda then
				moeda.Visible = false
			end
			if texto then
				texto.Position = UDim2.new(0.5, 0, 0.5, 0)
			end
			botao:SetAttribute("Acao", if equipada then nil else "equipar")
		else
			UI.Recolor(botao, "ouro")
			UI.SetButtonText(botao, numero(h.preco))
			if moeda then
				moeda.Visible = true
			end
			if texto then
				texto.Position = UDim2.new(0.5, 12, 0.5, 0)
			end
			botao:SetAttribute("Acao", "comprar")
		end
	end
	if refs.saldo and estado.moedas then
		refs.saldo.Text = string.format('<font color="%s">%s</font> moedas', OURO, numero(estado.moedas))
	end
end

-- Inventário: abas no alto, grade de cartões com o item em 3D e o que está equipado no rodapé.
function Telas.inventario(UI, Modelos, gui, Itens, dados)
	dados = dados or {}
	local win = UI.Janela(gui, { Name = "Fenetre", Size = Vector2.new(640, 470), Titulo = "Itens", Subtitulo = "Sua coleção", Visible = dados.visivel })
	local refs = { janela = win, slots = {}, abas = {} }
	local abas = UI.new("Frame", { Name = "Onglets", BackgroundTransparency = 1, Size = UDim2.new(1, -24, 0, 36),
		Position = UDim2.fromOffset(12, win.HeaderHeight + 2), ZIndex = 5 }, win.Fenetre)
	for indice, aba in { { "Tudo", "Tudo" }, { "Facas", "Facas" }, { "Armas", "Revólveres" } } do
		refs.abas[aba[1]] = UI.Botao(abas, { Name = aba[1], Estilo = if indice == 1 then "ouro" else "escuro", Size = Vector2.new(132, 32),
			Position = UDim2.new(0.5, (indice - 2) * 142, 0.5, 0), Texto = aba[2], Tamanho = 16, ZIndex = 6 })
	end
	local grade = UI.Lista(win.Corps, { Size = UDim2.new(1, 0, 1, -94), Position = UDim2.fromOffset(0, 40), Grade = Vector2.new(126, 124), EspacoGrade = 10,
		RecuoTopo = 6, RecuoEsq = 8 })
	refs.grade = grade
	Telas.preencherInventario(UI, Modelos, Itens, refs, dados.itens or {})
	local rodape = UI.Caixa(win.Corps, { Name = "Equipado", Size = UDim2.new(1, 0, 0, 42), Position = UDim2.new(0, 0, 1, -44), ZIndex = 4 })
	refs.equipado = UI.Texto(rodape, dados.equipado or string.format('Faca: <font color="%s">Lâmina do Barão</font>     Revólver: <font color="%s">Revólver de Serviço</font>', OURO, OURO),
		{ Name = "Texte", Size = UDim2.new(1, -20, 1, 0), Tamanho = 16, Rich = true, ZIndex = 6 })
	return refs
end

-- Apaga e refaz os itens da grade. itens = { { id, n, equipado } } já na ordem de exibição.
function Telas.preencherInventario(UI, Modelos, Itens, refs, itens)
	limpar(refs.grade)
	refs.slots = {}
	for indice, entrada in itens do
		local item = Itens.POR_ID[entrada.id]
		if item then
			local raridade = Itens.RARIDADE[item.raridade]
			local slot = UI.Slot(refs.grade, { Name = "Case_" .. item.id, Size = Vector2.new(126, 124), Titulo = item.nome, Raridade = raridade,
				Quantidade = quantidade(entrada.n), Selecionado = entrada.equipado, Equipado = entrada.equipado, LayoutOrder = indice })
			-- A vitrine fica entre a raridade (em cima) e o nome (embaixo; mais alto quando tem a plaquinha EQUIPADO).
			local alto = if entrada.equipado then 62 else 70
			Telas.vitrine(UI, Modelos, item, slot, UDim2.fromOffset(116, alto), UDim2.new(0.5, 0, 0, 21 + alto / 2), slot.ZIndex + 2)
			refs.slots[item.id] = slot
		end
	end
	return refs.slots
end

-- Check desenhado (duas barrinhas).
local function check(UI, pai, tamanho: number, posicao: UDim2, z: number)
	local f = UI.new("Frame", { Name = "Coche", BackgroundColor3 = UI.Cor.verde, BorderSizePixel = 0, Size = UDim2.fromOffset(tamanho, tamanho),
		Position = posicao, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = z }, pai)
	UI.Canto(f, UDim.new(0.5, 0))
	UI.Contorno(f, UI.Cor.verdeClaro, 1.2, 0.1)
	local cor = UI.Cor.pergaminho
	UI.new("Frame", { Name = "Curto", BackgroundColor3 = cor, BorderSizePixel = 0, Size = UDim2.fromOffset(tamanho * 0.32, 2.5),
		Position = UDim2.fromScale(0.36, 0.56), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, ZIndex = z + 1 }, f)
	UI.new("Frame", { Name = "Longo", BackgroundColor3 = cor, BorderSizePixel = 0, Size = UDim2.fromOffset(tamanho * 0.56, 2.5),
		Position = UDim2.fromScale(0.58, 0.47), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = -50, ZIndex = z + 1 }, f)
	return f
end

-- Recompensa diária: seis cartões e o sétimo maior, com pilhas de moedas em 3D.
function Telas.diaria(UI, gui, Config, dados)
	dados = dados or {}
	local win = UI.Janela(gui, { Name = "Fenetre", Size = Vector2.new(800, 470), Titulo = "Recompensa diária", Subtitulo = "Volte todo dia",
		Visible = dados.visivel })
	local refs = { janela = win, botoes = {}, dias = {} }
	for n = 1, 7 do
		local grande = n == 7
		local x = if grande then 568 else ((n - 1) % 3) * 186
		local y = if grande then 0 else math.floor((n - 1) / 3) * 186
		local tamanho = if grande then UDim2.fromOffset(208, 358) else UDim2.fromOffset(176, 172)
		local cartao = if grande
			then UI.Painel(win.Corps, { Name = "Jour" .. n, Size = tamanho, Position = UDim2.fromOffset(x, y), ZIndex = 3,
				Cores = UI.seq(RGB(70, 50, 30), RGB(30, 21, 15)) })
			else UI.Caixa(win.Corps, { Name = "Jour" .. n, Size = tamanho, Position = UDim2.fromOffset(x, y), ZIndex = 3, Transparencia = 0.2 })
		UI.Texto(cartao, "DIA " .. n, { Name = "Jour", Fonte = "forte", Tamanho = 13, Cor = UI.Cor.latao, Size = UDim2.new(1, -10, 0, 18),
			Position = UDim2.new(0.5, 0, 0, 16), ZIndex = 8 })
		UI.Miniatura(cartao, UI.Modelos.moedas(if grande then 9 else math.min(2 + n, 7)), { Size = UDim2.fromOffset(if grande then 150 else 82, if grande then 150 else 82),
			Position = UDim2.fromScale(0.5, if grande then 0.4 else 0.43), ZIndex = 6, Giro = CFrame.Angles(math.rad(-22), math.rad(-25), 0) })
		UI.Texto(cartao, string.format("%d moedas", Config.Economia.diaria[n]), { Name = "Nom", Fonte = "tituloBold", Tamanho = if grande then 22 else 17,
			Size = UDim2.new(1, -10, 0, 24), Position = UDim2.new(0.5, 0, 1, if grande then -84 else -58), ZIndex = 8 })
		local botao = UI.Botao(cartao, { Name = "Bouton", Estilo = "apagado", Size = Vector2.new(if grande then 170 else 150, 34),
			Position = UDim2.new(0.5, 0, 1, -24), Texto = "Dia " .. n, Tamanho = 15, Fonte = "forte", ZIndex = 9 })
		local coche = check(UI, cartao, 22, UDim2.new(1, -16, 0, 16), 12)
		coche.Visible = false
		refs.botoes[n] = botao
		refs.dias[n] = { painel = cartao, botao = botao, coche = coche, tema = "apagado" }
	end
	Telas.estadoDiaria(UI, refs, dados.dia or 2, dados.pronto ~= false, dados.espera or "Em 3:12:40")
	return refs
end

-- Dias já resgatados ficam com o visto; o dia da vez fica verde (ou mostra quanto falta); os seguintes apagados.
function Telas.estadoDiaria(UI, refs, dia: number, pronto: boolean, espera: string)
	for n, d in refs.dias do
		local tema, texto, desligado
		if n < dia then
			tema, texto, desligado = "apagado", "Resgatado", false
		elseif n == dia and pronto then
			tema, texto, desligado = "verde", "Resgatar", false
		else
			tema, texto, desligado = "apagado", if n == dia then espera else "Dia " .. n, true
		end
		if d.tema ~= tema then
			UI.Recolor(d.botao, tema)
			d.tema = tema
		end
		UI.SetButtonText(d.botao, texto)
		d.botao:SetAttribute("Desligado", desligado)
		d.coche.Visible = n < dia
	end
end

-- Revelação do baú: cartão com o brilho da raridade atrás do item em 3D, o nome e os botões.
function Telas.revelacao(UI, Modelos, gui, Itens, dados)
	dados = dados or {}
	local item = Itens.POR_ID[dados.item or "faca_lua"]
	local raridade = Itens.RARIDADE[item.raridade]
	local banner = UI.Painel(gui, { Name = "Recompense", Size = UDim2.fromOffset(440, 320), Position = UDim2.new(0.5, 0, 0.5, -6),
		AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3 })
	local escala = UI.new("UIScale", { Name = "WindowScale" }, banner)
	UI.Texto(banner, "VOCÊ ENCONTROU", { Name = "Sous", Fonte = "forte", Tamanho = 13, Cor = UI.Cor.latao, Size = UDim2.new(1, -40, 0, 16),
		Position = UDim2.new(0.5, 0, 0, 24), ZIndex = 8 })
	-- Estojo de veludo com a cor da raridade subindo do fundo (como uma joia exposta).
	local estojo = UI.Caixa(banner, { Name = "Estojo", Size = UDim2.fromOffset(300, 150), Position = UDim2.new(0.5, 0, 0, 114), AnchorPoint = Vector2.new(0.5, 0.5),
		Cor = RGB(30, 18, 20), Transparencia = 0.05, CorBorda = raridade.cor, TranspBorda = 0.25, ZIndex = 4 })
	local luz = UI.new("Frame", { Name = "Luz", BackgroundColor3 = raridade.cor, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 4 }, estojo)
	UI.Canto(luz, 6)
	UI.Degrade(luz, UI.seq(raridade.cor, raridade.cor), 90, NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 0.9),
		NumberSequenceKeypoint.new(1, 0.62) }))
	local vp = Telas.vitrine(UI, Modelos, item, banner, UDim2.fromOffset(260, 150), UDim2.new(0.5, 0, 0, 114), 6)
	local _ = vp
	UI.Texto(banner, item.nome, { Name = "Titre", Fonte = "titulo", Tamanho = 26, Size = UDim2.new(1, -40, 0, 32), Position = UDim2.new(0.5, 0, 0, 206),
		ZIndex = 8 })
	UI.Texto(banner, UI.Maiusculas(raridade.nome), { Name = "Rarete", Fonte = "forte", Tamanho = 14, Cor = raridade.cor, Size = UDim2.new(1, -40, 0, 18),
		Position = UDim2.new(0.5, 0, 0, 232), ZIndex = 8 })
	local refs = { banner = banner, escala = escala }
	refs.equipar = UI.Botao(banner, { Name = "Equipar", Estilo = "ouro", Size = Vector2.new(170, 44), Position = UDim2.new(0.5, -92, 1, -36),
		Texto = "Equipar", Tamanho = 19, ZIndex = 9 })
	refs.denovo = UI.Botao(banner, { Name = "DeNovo", Estilo = "escuro", Size = Vector2.new(170, 44), Position = UDim2.new(0.5, 92, 1, -36),
		Texto = dados.denovo or "De novo  500", Tamanho = 17, Recuo = 22, ZIndex = 9 })
	UI.Moeda(refs.denovo, { Tamanho = 20, Position = UDim2.new(0, 22, 0.5, 0), ZIndex = 12 })
	return refs
end

-- Cartão pequeno de item (troca, faixa do inventário, roleta).
function Telas.slotItem(UI, Modelos, Itens, pai, itemId: string, p)
	p = p or {}
	local item = Itens.POR_ID[itemId]
	local raridade = item and Itens.RARIDADE[item.raridade]
	local tamanho = p.Size or Vector2.new(76, 76)
	local slot = UI.Slot(pai, { Name = p.Name or ("Case_" .. itemId), Size = tamanho, Titulo = p.Title or "", Raridade = raridade,
		MostrarRaridade = p.Tag ~= nil, Quantidade = p.Quantity, LayoutOrder = p.LayoutOrder or 0, Position = p.Position, AnchorPoint = p.AnchorPoint,
		Botao = p.Button })
	if item then
		local lado = math.min(tamanho.X, tamanho.Y)
		local temNome = (p.Title or "") ~= ""
		Telas.vitrine(UI, Modelos, item, slot, UDim2.fromOffset(lado * 0.96, lado * (if temNome then 0.6 else 0.8)),
			UDim2.new(0.5, 0, 0.5, if temNome then -lado * 0.07 else 0), slot.ZIndex + 2)
	end
	return slot
end

-- Troca: o que cada lado põe, o seu inventário embaixo e os botões.
function Telas.trocas(UI, Modelos, gui, Itens, dados)
	dados = dados or {}
	local win = UI.Janela(gui, { Name = "Fenetre", Size = Vector2.new(760, 470), Titulo = "Troca", Subtitulo = "Proposta entre cavalheiros",
		Visible = dados.visivel })
	local refs = { janela = win, lados = {} }
	for indice, lado in { "Voce", "Outro" } do
		local x = if indice == 1 then 0 else 378
		local caixa = UI.Caixa(win.Corps, { Name = lado, Size = UDim2.fromOffset(358, 196), Position = UDim2.fromOffset(x, 0), ZIndex = 3, Transparencia = 0.2 })
		local titulo = UI.Texto(caixa, if indice == 1 then "Você oferece" else "", { Name = "Titre", Fonte = "tituloBold", Tamanho = 17,
			Size = UDim2.new(1, -20, 0, 24), Position = UDim2.new(0.5, 0, 0, 18), ZIndex = 6 })
		local grade = UI.new("Frame", { Name = "Grade", BackgroundTransparency = 1, Size = UDim2.fromOffset(340, 160), Position = UDim2.fromOffset(9, 34),
			ZIndex = 4 }, caixa)
		UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(78, 74), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, grade)
		local estado = UI.Fita(caixa, "Escolhendo…", { Name = "Estado", Largura = 140, Position = UDim2.new(0.5, 0, 1, 0), Tamanho = 14, ZIndex = 8 })
		refs.lados[lado] = { caixa = caixa, grade = grade, titulo = titulo, estado = estado:FindFirstChild("Texte") }
	end
	local faixa = UI.Caixa(win.Corps, { Name = "Inventario", Size = UDim2.new(1, 0, 0, 84), Position = UDim2.fromOffset(0, 212), ZIndex = 3 })
	refs.dica = UI.Texto(refs.lados.Voce.caixa, "Toque nos seus itens embaixo para oferecer", { Name = "Dica", Fonte = "italico", Size = UDim2.new(1, -24, 0, 20),
		Position = UDim2.new(0.5, 0, 0.55, 0), Tamanho = 14, Cor = UI.Cor.texto2, ZIndex = 5 })
	refs.vazio = UI.Texto(faixa, "Você ainda não tem itens para trocar. Abra um baú!", { Name = "Vazio", Fonte = "italico", Size = UDim2.new(1, -24, 0, 24),
		Tamanho = 15, Cor = UI.Cor.texto2, ZIndex = 6 })
	refs.inventario = UI.Lista(faixa, { Name = "Lista", Direcao = "X", Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), Espaco = 8,
		RecuoTopo = 3, RecuoEsq = 4, ZIndex = 4 })
	refs.pronto = UI.Botao(win.Corps, { Name = "Pronto", Estilo = "verde", Size = Vector2.new(210, 46), Position = UDim2.new(0.5, -114, 1, -26),
		Texto = "Pronto", Tamanho = 19, ZIndex = 6 })
	refs.prontoTema = "verde"
	refs.confirmar = UI.Botao(win.Corps, { Name = "Confirmar", Estilo = "ouro", Size = Vector2.new(210, 46), Position = UDim2.new(0.5, 114, 1, -26),
		Texto = "Confirmar", Tamanho = 19, ZIndex = 6 })
	Telas.preencherTroca(UI, Modelos, Itens, refs, dados)
	return refs
end

--[[ Atualiza a troca sem refazer a janela. dados: outro (nome), minha / dele = { { id, n } }, prontoEu, prontoOutro,
	confirmouEu, confirmouOutro, inventario = { { id, n } } (o que ainda dá para pôr), confirmar (texto), podeConfirmar.
	Devolve os cartões tocáveis: minha[id] (tirar da oferta) e inventario[id] (pôr na oferta). ]]
function Telas.preencherTroca(UI, Modelos, Itens, refs, dados)
	local outro = dados.outro or "Júlia"
	refs.janela.Titre.Text = "Troca com " .. outro
	refs.lados.Outro.titulo.Text = outro .. " oferece"
	local slots = { minha = {}, inventario = {} }
	for _, lado in { { "Voce", dados.minha or {}, dados.prontoEu, dados.confirmouEu }, { "Outro", dados.dele or {}, dados.prontoOutro, dados.confirmouOutro } } do
		local r = refs.lados[lado[1]]
		limpar(r.grade)
		for ordem, entrada in lado[2] do
			local slot = Telas.slotItem(UI, Modelos, Itens, r.grade, entrada.id, { LayoutOrder = ordem, Button = lado[1] == "Voce",
				Quantity = quantidade(entrada.n), Size = Vector2.new(78, 74) })
			if lado[1] == "Voce" then
				slots.minha[entrada.id] = slot
			end
		end
		r.estado.Text = if lado[4] then string.format('<font color="%s">Confirmou</font>', OURO)
			elseif lado[3] then '<font color="#9FD8A8">Pronto</font>' else "Escolhendo…"
	end
	limpar(refs.inventario)
	for ordem, entrada in dados.inventario or {} do
		slots.inventario[entrada.id] = Telas.slotItem(UI, Modelos, Itens, refs.inventario, entrada.id, { LayoutOrder = ordem, Size = Vector2.new(70, 70),
			Quantity = quantidade(entrada.n) })
	end
	refs.vazio.Visible = #(dados.inventario or {}) == 0 and #(dados.minha or {}) == 0
	refs.dica.Visible = #(dados.minha or {}) == 0 and not refs.vazio.Visible
	local tema = if dados.prontoEu then "apagado" else "verde"
	if refs.prontoTema ~= tema then
		UI.Recolor(refs.pronto, tema)
		refs.prontoTema = tema
	end
	UI.SetButtonText(refs.pronto, if dados.prontoEu then "Desfazer" else "Pronto")
	UI.SetButtonText(refs.confirmar, dados.confirmar or "Confirmar")
	UI.SetDisabled(refs.confirmar, not dados.podeConfirmar)
	refs.slots = slots
	return slots
end

-- Segredos: cada um é um cartão com medalhão (algarismo romano), nome, pista e prêmio.
Telas.SEGREDOS = {
	{ id = "estante", icone = "lupa", numeral = "I", dica = "No porão do detetive, um livro não é como os outros." },
	{ id = "porao", icone = "lupa", numeral = "II", dica = "A cripta do jardim desce mais fundo do que parece." },
	{ id = "campanario", icone = "relogio", numeral = "III", dica = "Atrás da estante, o túnel leva ao alto da torre." },
}
function Telas.segredos(UI, gui, Config, dados)
	dados = dados or {}
	local win = UI.Janela(gui, { Name = "Fenetre", Size = Vector2.new(620, 452), Titulo = "Segredos", Subtitulo = "Passagens da mansão",
		Visible = dados.visivel })
	local contagem = UI.Fita(win.Entete, "", { Name = "Contagem", Position = UDim2.new(0, 22, 0, 34), AnchorPoint = Vector2.new(0, 0.5), Tamanho = 14 })
	local refs = { janela = win, cartoes = {}, contagem = contagem:FindFirstChild("Texte") }
	Telas.preencherSegredos(UI, refs, Config, dados.achados or {})
	return refs
end

function Telas.preencherSegredos(UI, refs, Config, achados)
	for _, cartao in refs.cartoes do
		cartao:Destroy()
	end
	refs.cartoes = {}
	local total = 0
	for indice, segredo in Telas.SEGREDOS do
		local info = Config.Segredos[segredo.id]
		local achado = achados[segredo.id] == true
		if achado then
			total += 1
		end
		local cartao = UI.Caixa(refs.janela.Corps, { Name = "Carte_" .. segredo.id, Size = UDim2.new(1, 0, 0, 106),
			Position = UDim2.fromOffset(0, 6 + (indice - 1) * 116), ZIndex = 3, Transparencia = if achado then 0.12 else 0.35 })
		local medalha = UI.new("Frame", { Name = "Panneau", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Size = UDim2.fromOffset(74, 74),
			Position = UDim2.fromOffset(53, 53), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 5 }, cartao)
		UI.Canto(medalha, UDim.new(0.5, 0))
		UI.Degrade(medalha, if achado then UI.seq(RGB(250, 226, 160), RGB(160, 116, 48)) else UI.seq(RGB(54, 42, 34), RGB(28, 21, 17)), 45)
		UI.Contorno(medalha, if achado then RGB(90, 62, 22) else UI.Cor.latao, 1.5, if achado then 0 else 0.5)
		UI.Texto(medalha, if achado then segredo.numeral else "?", { Name = "Numeral", Fonte = "titulo", Tamanho = 28,
			Cor = if achado then RGB(60, 36, 12) else UI.Cor.apagado, Sombra = not achado, ZIndex = 7 })
		UI.Texto(cartao, if achado then info.nome else "???", { Name = "Nom", Fonte = "tituloBold", Tamanho = 20, Size = UDim2.fromOffset(300, 26),
			Position = UDim2.fromOffset(104, 26), AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, ZIndex = 6,
			Cor = if achado then UI.Cor.pergaminho else UI.Cor.texto2 })
		UI.Texto(cartao, segredo.dica, { Name = "Dica", Fonte = "italico", Size = UDim2.fromOffset(340, 40), Position = UDim2.fromOffset(104, 62),
			AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, Tamanho = 14, Cor = UI.Cor.texto2, Quebra = true, ZIndex = 6 })
		moedas(UI, cartao, "+" .. info.premio, { Name = "Premio", Size = UDim2.fromOffset(96, 30), Position = UDim2.new(1, -104, 0, 12), Icon = 24,
			TextSize = 20, ZIndex = 6 })
		UI.Texto(cartao, if achado then "DESCOBERTO" else "OCULTO", { Name = "Estado", Fonte = "forte", Tamanho = 12,
			Cor = if achado then UI.Cor.lataoClaro else UI.Cor.apagado, Size = UDim2.fromOffset(100, 16), Position = UDim2.new(1, -14, 1, -18),
			AnchorPoint = Vector2.new(1, 0.5), AlignX = Enum.TextXAlignment.Right, ZIndex = 6 })
		refs.cartoes[segredo.id] = cartao
	end
	refs.contagem.Text = string.format('Achados <font color="%s">%d de %d</font>', OURO, total, #Telas.SEGREDOS)
	return total
end

-- Roleta do baú: faixa laqueada com os itens lado a lado e o marcador de latão no centro.
function Telas.roleta(UI, Modelos, gui, Itens, plano: { string }, titulo: string)
	local raiz = UI.new("Frame", { Name = "Roleta", BackgroundTransparency = 1, Size = UDim2.fromOffset(900, 260), Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 2 }, gui)
	local escala = UI.new("UIScale", { Name = "WindowScale" }, raiz)
	UI.Texto(raiz, titulo, { Name = "Titre", Fonte = "titulo", Tamanho = 32, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.new(0.5, 0, 0, 24), ZIndex = 10 })
	UI.Regua(raiz, { Largura = 260, Position = UDim2.new(0.5, 0, 0, 50), ZIndex = 10 })
	local faixa = UI.Painel(raiz, { Name = "Faixa", Size = UDim2.fromOffset(900, 176), Position = UDim2.fromOffset(0, 66), ZIndex = 3, Ornamentos = false,
		Cores = UI.seq(RGB(30, 22, 17), RGB(14, 10, 8)) })
	faixa.ClipsDescendants = true
	local trilho = UI.new("Frame", { Name = "Trilho", BackgroundTransparency = 1, Size = UDim2.fromOffset(#plano * 138, 150), Position = UDim2.fromOffset(0, 13),
		ZIndex = 4 }, faixa)
	local slots = {}
	for indice, itemId in plano do
		local item = Itens.POR_ID[itemId]
		slots[indice] = Telas.slotItem(UI, Modelos, Itens, trilho, itemId, { Size = Vector2.new(126, 146), Title = item and item.nome or "",
			Tag = item and Itens.RARIDADE[item.raridade].nome, Position = UDim2.fromOffset((indice - 1) * 138 + 6, 2), Button = false })
	end
	UI.new("Frame", { Name = "Marca", BackgroundColor3 = UI.Cor.lataoClaro, BorderSizePixel = 0, Size = UDim2.fromOffset(2, 176), Position = UDim2.fromOffset(450, 154),
		AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 12 }, raiz)
	for _, y in { 66, 242 } do
		UI.Losango(raiz, 14, UDim2.fromOffset(450, y), 13, UI.Cor.lataoClaro)
	end
	return { raiz = raiz, escala = escala, trilho = trilho, slots = slots, passo = 138 }
end

-- Faixa de aviso (segredo achado, prêmio, troca feita): cartão de madeira com miniatura, título e texto.
function Telas.faixa(UI, gui, titulo: string, texto: string, icone: string?)
	local banner = UI.Painel(gui, { Name = "Recompense", Size = UDim2.fromOffset(480, 138), Position = UDim2.fromScale(0.5, 0.56),
		AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3 })
	banner.Visible = false
	UI.new("UIScale", { Name = "WindowScale" }, banner)
	local recuo = 28
	if icone and UI.Modelos[icone] then
		miniatura(UI, banner, icone, { Name = "Icone", Size = UDim2.fromOffset(96, 96), Position = UDim2.fromOffset(70, 69), ZIndex = 8 })
		recuo = 128
	end
	UI.Texto(banner, titulo, { Name = "Titre", Fonte = "titulo", Tamanho = 24, Size = UDim2.new(1, -(recuo + 24), 0, 32), Position = UDim2.fromOffset(recuo, 46),
		AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, ZIndex = 12 })
	UI.Regua(banner, { Largura = 120, Position = UDim2.fromOffset(recuo + 60, 70), ZIndex = 12 })
	UI.Texto(banner, texto, { Name = "Texte", Tamanho = 16, Rich = true, Quebra = true, Size = UDim2.new(1, -(recuo + 24), 0, 40),
		Position = UDim2.fromOffset(recuo, 96), AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, Cor = UI.Cor.texto2, ZIndex = 12 })
	return banner
end

-- Lista de jogadores do servidor para propor troca (retrato, nome e botão).
function Telas.jogadores(UI, gui, dados)
	dados = dados or {}
	local win = UI.Janela(gui, { Name = "Fenetre", Size = Vector2.new(600, 452), Titulo = "Propor troca", Subtitulo = "Jogadores neste servidor",
		Visible = dados.visivel })
	local refs = { janela = win, botoes = {} }
	refs.lista = UI.Lista(win.Corps, { Size = UDim2.new(1, 0, 1, -54), Espaco = 8, RecuoTopo = 6 })
	refs.vazio = UI.Texto(win.Corps, "Ninguém mais no servidor por enquanto. Chame um amigo!", { Name = "Vazio", Fonte = "italico",
		Size = UDim2.new(1, -60, 0, 60), Position = UDim2.new(0.5, 0, 0.42, 0), Tamanho = 18, Cor = UI.Cor.texto2, Quebra = true, ZIndex = 5 })
	local rodape = UI.Caixa(win.Corps, { Name = "Dica", Size = UDim2.new(1, 0, 0, 42), Position = UDim2.new(0, 0, 1, -44), ZIndex = 4 })
	UI.Texto(rodape, string.format('Ou sentem frente a frente numa <font color="%s">mesa do salão de trocas</font>', OURO), { Name = "Texte",
		Size = UDim2.new(1, -20, 1, 0), Tamanho = 15, Rich = true, ZIndex = 6 })
	Telas.preencherJogadores(UI, refs, dados.lista or {})
	return refs
end

-- lista = { { userId, nome, usuario, retrato } }. Devolve botoes[userId].
function Telas.preencherJogadores(UI, refs, lista)
	limpar(refs.lista)
	refs.botoes = {}
	refs.vazio.Visible = #lista == 0
	for ordem, j in lista do
		local linha = UI.Caixa(refs.lista, { Name = "Joueur_" .. j.userId, Size = UDim2.new(1, -12, 0, 72), ZIndex = 3, LayoutOrder = ordem, Transparencia = 0.2 })
		local moldura = UI.new("Frame", { Name = "Retrato", BackgroundColor3 = UI.Cor.fundo, Size = UDim2.fromOffset(54, 54), Position = UDim2.fromOffset(10, 9),
			ZIndex = 4 }, linha)
		UI.Canto(moldura, UDim.new(0.5, 0))
		UI.Contorno(moldura, UI.Cor.latao, 1.5, 0.1)
		local foto = UI.new("ImageLabel", { Name = "Photo", BackgroundTransparency = 1, Image = j.retrato or "", Size = UDim2.fromScale(1, 1), ZIndex = 5 }, moldura)
		UI.Canto(foto, UDim.new(0.5, 0))
		UI.Texto(linha, j.nome, { Name = "Nom", Fonte = "tituloBold", Tamanho = 19, Size = UDim2.fromOffset(260, 24), Position = UDim2.fromOffset(78, 26),
			AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, ZIndex = 6 })
		UI.Texto(linha, "@" .. j.usuario, { Name = "Pseudo", Tamanho = 14, Cor = UI.Cor.texto2, Size = UDim2.fromOffset(260, 18), Position = UDim2.fromOffset(78, 50),
			AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, ZIndex = 6 })
		refs.botoes[j.userId] = UI.Botao(linha, { Name = "Pedir", Estilo = "ouro", Size = Vector2.new(150, 40), Position = UDim2.new(1, -86, 0.5, 0),
			Texto = "Propor troca", Tamanho = 16, ZIndex = 6 })
	end
	return refs.botoes
end

-- Painel do ADM: o Bob Místico à esquerda (vitrine 3D que o LobbyUI põe em refs.vitrine) e a lista de quem está
-- no servidor com o botão de dar ou tirar o boneco.
function Telas.adm(UI, gui, dados)
	dados = dados or {}
	local win = UI.Janela(gui, { Name = "Fenetre", Size = Vector2.new(760, 480), Titulo = "Painel do ADM", Subtitulo = "Itens especiais",
		Visible = dados.visivel })
	local refs = { janela = win, botoes = {} }
	local item = UI.Caixa(win.Corps, { Name = "Item", Size = UDim2.new(0, 236, 1, 0), Position = UDim2.fromOffset(0, 0), ZIndex = 3, Transparencia = 0.15 })
	refs.vitrine = UI.new("Frame", { Name = "Vitrine", BackgroundTransparency = 1, Size = UDim2.new(1, -16, 0, 220), Position = UDim2.new(0.5, 0, 0, 8),
		AnchorPoint = Vector2.new(0.5, 0), ZIndex = 4 }, item)
	UI.Texto(item, "Bob Místico", { Name = "Nom", Fonte = "titulo", Tamanho = 24, Size = UDim2.new(1, -20, 0, 30), Position = UDim2.new(0.5, 0, 0, 244),
		ZIndex = 6 })
	UI.Regua(item, { Largura = 160, Position = UDim2.new(0.5, 0, 0, 266), ZIndex = 6 })
	UI.Texto(item, "O boneco de neve do desenho. Toque para atirar o nariz de cenoura: derruba quem acertar, sem dano, só no lobby.",
		{ Name = "Texte", Fonte = "italico", Tamanho = 15, Cor = UI.Cor.texto2, Quebra = true, Size = UDim2.new(1, -28, 0, 96),
			Position = UDim2.new(0.5, 0, 0, 324), ZIndex = 6 })
	refs.lista = UI.Lista(win.Corps, { Size = UDim2.new(1, -250, 1, 0), Position = UDim2.fromOffset(250, 0), Espaco = 8, RecuoTopo = 6 })
	Telas.preencherAdm(UI, refs, dados.lista or {})
	return refs
end

-- lista = { { userId, nome, usuario, retrato, tem, adm } }. Devolve botoes[userId] (ADMs não têm botão).
function Telas.preencherAdm(UI, refs, lista)
	limpar(refs.lista)
	refs.botoes = {}
	for ordem, j in lista do
		local linha = UI.Caixa(refs.lista, { Name = "Joueur_" .. j.userId, Size = UDim2.new(1, -12, 0, 66), ZIndex = 3, LayoutOrder = ordem, Transparencia = 0.2 })
		local moldura = UI.new("Frame", { Name = "Retrato", BackgroundColor3 = UI.Cor.fundo, Size = UDim2.fromOffset(48, 48), Position = UDim2.fromOffset(10, 9),
			ZIndex = 4 }, linha)
		UI.Canto(moldura, UDim.new(0.5, 0))
		UI.Contorno(moldura, if j.tem then UI.Cor.latao else UI.Cor.contorno, 1.5, 0.1)
		local foto = UI.new("ImageLabel", { Name = "Photo", BackgroundTransparency = 1, Image = j.retrato or "", Size = UDim2.fromScale(1, 1), ZIndex = 5 }, moldura)
		UI.Canto(foto, UDim.new(0.5, 0))
		UI.Texto(linha, j.nome, { Name = "Nom", Fonte = "tituloBold", Tamanho = 18, Size = UDim2.fromOffset(230, 22), Position = UDim2.fromOffset(70, 22),
			AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, Truncar = true, ZIndex = 6 })
		local estado = if j.adm then string.format('<font color="%s">ADM</font> · sempre tem o Bob', OURO)
			elseif j.tem then string.format('<font color="#9FD8A8">Tem o Bob Místico</font> · @%s', j.usuario)
			else string.format("Sem o Bob · @%s", j.usuario)
		UI.Texto(linha, estado, { Name = "Estado", Tamanho = 14, Cor = UI.Cor.texto2, Rich = true, Size = UDim2.fromOffset(250, 18), Position = UDim2.fromOffset(70, 45),
			AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, Truncar = true, ZIndex = 6 })
		if not j.adm then
			refs.botoes[j.userId] = UI.Botao(linha, { Name = "Acao", Estilo = if j.tem then "vinho" else "verde", Size = Vector2.new(128, 38),
				Position = UDim2.new(1, -74, 0.5, 0), Texto = if j.tem then "Tirar" else "Dar o Bob", Tamanho = 16, ZIndex = 6 })
		end
	end
	return refs.botoes
end

-- Pedido de troca que chegou: cartão à direita com retrato, nome, Aceitar / Recusar e a barra do tempo.
function Telas.pedidoTroca(UI, gui, nome: string, retrato: string?)
	local painel = UI.Painel(gui, { Name = "PedidoTroca", Size = UDim2.fromOffset(420, 156), Position = UDim2.new(1, -16, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5), ZIndex = 30 })
	local escala = UI.new("UIScale", { Name = "WindowScale" }, painel)
	local moldura = UI.new("Frame", { Name = "Retrato", BackgroundColor3 = UI.Cor.fundo, Size = UDim2.fromOffset(78, 78), Position = UDim2.fromOffset(20, 18),
		ZIndex = 32 }, painel)
	UI.Canto(moldura, UDim.new(0.5, 0))
	UI.Contorno(moldura, UI.Cor.latao, 1.5, 0.05)
	local foto = UI.new("ImageLabel", { Name = "Photo", BackgroundTransparency = 1, Image = retrato or "", Size = UDim2.fromScale(1, 1), ZIndex = 33 }, moldura)
	UI.Canto(foto, UDim.new(0.5, 0))
	UI.Texto(painel, "PROPOSTA DE TROCA", { Name = "Sous", Fonte = "forte", Tamanho = 12, Cor = UI.Cor.latao, Size = UDim2.fromOffset(280, 16),
		Position = UDim2.fromOffset(116, 26), AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, ZIndex = 34 })
	UI.Texto(painel, nome, { Name = "Nom", Fonte = "titulo", Tamanho = 22, Size = UDim2.fromOffset(280, 28), Position = UDim2.fromOffset(116, 50),
		AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, ZIndex = 34 })
	UI.Texto(painel, "quer trocar com você", { Name = "Texte", Fonte = "italico", Tamanho = 15, Cor = UI.Cor.texto2, Size = UDim2.fromOffset(280, 20),
		Position = UDim2.fromOffset(116, 76), AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, ZIndex = 34 })
	local refs = { painel = painel, escala = escala }
	refs.aceitar = UI.Botao(painel, { Name = "Aceitar", Estilo = "ouro", Size = Vector2.new(140, 40), Position = UDim2.fromOffset(186, 122),
		Texto = "Aceitar", Tamanho = 17, ZIndex = 36 })
	refs.recusar = UI.Botao(painel, { Name = "Recusar", Estilo = "escuro", Size = Vector2.new(110, 40), Position = UDim2.fromOffset(336, 122),
		Texto = "Recusar", Tamanho = 16, ZIndex = 36 })
	local trilho = UI.new("Frame", { Name = "Tempo", BackgroundColor3 = UI.Cor.fundo, BackgroundTransparency = 0.3, BorderSizePixel = 0,
		Size = UDim2.new(1, -24, 0, 3), Position = UDim2.new(0, 12, 1, -9), ZIndex = 33 }, painel)
	refs.tempo = UI.new("Frame", { Name = "Reste", BackgroundColor3 = UI.Cor.latao, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 34 }, trilho)
	return refs
end

-- Pilha de avisos curtos (o controlador põe abaixo do status, ou embaixo quando um menu está aberto).
function Telas.avisos(UI, gui)
	local pilha = UI.new("Frame", { Name = "Avisos", BackgroundTransparency = 1, Size = UDim2.fromOffset(640, 150), Position = UDim2.new(0.5, 0, 0, 96),
		AnchorPoint = Vector2.new(0.5, 0), ZIndex = 40 }, gui)
	UI.new("UIListLayout", { Name = "Pilha", Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder }, pilha)
	UI.new("UIScale", { Name = "WindowScale" }, pilha)
	return pilha
end
local CORES_AVISO = { erro = RGB(214, 92, 96), ok = RGB(132, 206, 150), info = RGB(201, 160, 82) }
function Telas.aviso(UI, pilha, texto: string, tipo: string?, ordem: number?)
	local f = UI.new("Frame", { Name = "Aviso", BackgroundColor3 = UI.Cor.fundo, BackgroundTransparency = 0.12, BorderSizePixel = 0,
		Size = UDim2.fromOffset(0, 34), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = ordem or 0, ZIndex = 42 }, pilha)
	UI.Canto(f, 4)
	UI.Contorno(f, UI.Cor.latao, 1, 0.55)
	UI.new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 14) }, f)
	UI.new("Frame", { Name = "Marca", BackgroundColor3 = CORES_AVISO[tipo or "info"] or CORES_AVISO.info, BorderSizePixel = 0, Size = UDim2.new(0, 3, 1, -10),
		Position = UDim2.new(0, -10, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), ZIndex = 43 }, f)
	UI.Texto(f, texto, { Name = "Texte", Size = UDim2.fromScale(0, 1), Position = UDim2.new(), AnchorPoint = Vector2.zero, AutoX = true, Tamanho = 16, Rich = true,
		ZIndex = 44 })
	return f
end

-- Cortina preta com texto (elevador, alçapão): o controlador anima a transparência.
function Telas.cortina(UI, gui)
	local fundo = UI.new("Frame", { Name = "Cortina", BackgroundColor3 = RGB(4, 3, 3), BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1), ZIndex = 50, Visible = false }, gui)
	local texto = UI.Texto(fundo, "", { Name = "Texte", Fonte = "italico", Size = UDim2.new(1, -40, 0, 40), Position = UDim2.fromScale(0.5, 0.5),
		Tamanho = 22, Cor = UI.Cor.pergaminho, ZIndex = 51 })
	texto.TextTransparency = 1
	return fundo, texto
end

return Telas
