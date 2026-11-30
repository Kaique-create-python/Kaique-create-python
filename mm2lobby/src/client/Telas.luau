--!nonstrict
-- Telas do lobby no estilo Stud UI (kit MIT em ReplicatedStorage.Shared.StudUI). Só monta as instâncias (não usa
-- serviços), então roda igual no jogo e na prévia (tools/ui_preview). O controlador (LobbyUI.client.luau) liga
-- os botões, os dados e as animações (StudMotion).

local Telas = {}

local RGB = Color3.fromRGB
local function id(n: number): string
	return "rbxassetid://" .. n
end
-- Ícones Check-UI (Outline, MIT). Os caminhos estão em StudUI/CheckUIIcons.
Telas.ICONES = {
	bau = id(96112047202196), mochila = id(128512969418141), troca = id(91526512763195), presente = id(112283631133933),
	moeda = id(81781760189273), lupa = id(113888173779365), calendario = id(133003669234880), relogio = id(77081812380832),
	trofeu = id(85191169051998), coroa = id(99075977473111), estrela = id(105103627769338), pergaminho = id(75827005467818),
	tocha = id(109016948142871), chave = id(129307069570851), cadeado = id(99673707827333), check = id(75340450258025),
	caveira = id(83738751439313), espada = id(115124820780410), caixaOuro = id(139143761498395), jogadores = id(118172592365461),
	amigo = id(104726247016522),
}
local I = Telas.ICONES

-- Raridade do catálogo -> visual do kit (gradiente do nome e do painel).
Telas.RARIDADE_KIT = { comum = "Common", incomum = "Uncommon", raro = "Rare", epico = "Epic", lendario = "Legendary", prisma = "Prisma" }

function Telas.preparar(UI)
	local seq = UI.seq
	if not UI.Rarities.Prisma then
		UI.Rarities.Prisma = { order = 9, text = seq(RGB(255, 170, 230), RGB(255, 120, 200), RGB(170, 120, 255)),
			tab = { fond = seq({ 0, RGB(255, 150, 220) }, { 0.35, RGB(255, 110, 170) }, { 0.7, RGB(170, 110, 255) }, { 1, RGB(90, 170, 255) }),
				biseau = seq(RGB(110, 40, 170), RGB(70, 20, 120)), bord = RGB(40, 8, 60), texte = RGB(40, 8, 50) } }
	end
	-- Texto das moedas: dourado (o kit tem o verde do dinheiro).
	UI.TextGradients.Moedas = UI.TextGradients.Moedas or seq({ 0, RGB(255, 246, 150) }, { 0.45, RGB(255, 214, 60) }, { 1, RGB(255, 160, 20) })
	UI.ButtonThemes.ouro = UI.ButtonThemes.ouro or { fond = seq({ 0, RGB(255, 244, 140) }, { 0.4, RGB(255, 210, 60) }, { 1, RGB(255, 150, 10) }),
		biseau = seq(RGB(178, 96, 0), RGB(120, 60, 0)), bord = RGB(60, 30, 0), texte = RGB(66, 34, 0), reflet = RGB(110, 70, 20),
		lueur = RGB(255, 220, 120), liserE = RGB(255, 240, 170) }
end

-- Item 3D dentro de um ViewportFrame (o mesmo modelo de peças do catálogo), inclinado como os ícones-adesivo.
function Telas.vitrine(UI, Modelos, item, pai: Instance, tamanho: UDim2, posicao: UDim2?, z: number?)
	local vp = UI.new("ViewportFrame", {
		Name = "Vitrine", BackgroundTransparency = 1, Size = tamanho, Position = posicao or UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = z or 6, Ambient = RGB(150, 150, 170), LightColor = RGB(255, 248, 235),
		LightDirection = Vector3.new(-0.6, -1, -0.8),
	}, pai)
	local modelo = Modelos.criar(item)
	-- O modelo é centrado na origem: girar cada peça em volta dela é o mesmo que PivotTo (e roda no Lune).
	local giro = CFrame.Angles(0, 0, math.rad(32)) * CFrame.Angles(math.rad(-18), math.rad(-14), 0)
	for _, parte in modelo:GetDescendants() do
		if parte:IsA("BasePart") then
			parte.CFrame = giro * parte.CFrame
		end
	end
	modelo.Parent = vp
	-- Contorno de adesivo: cópia preta um pouco maior, logo atrás do item (igual à linha grossa dos ícones).
	local contorno = Instance.new("Model")
	contorno.Name = "Contorno"
	for _, parte in modelo:GetDescendants() do
		if parte:IsA("BasePart") and parte.Transparency < 1 then
			local sombra = parte:Clone()
			for _, extra in sombra:GetChildren() do
				extra:Destroy()
			end
			sombra.Size = parte.Size + Vector3.new(0.13, 0.13, 0.13)
			sombra.CFrame = CFrame.new(0, 0, -0.3) * parte.CFrame
			sombra.Color = RGB(12, 10, 18)
			sombra.Material = Enum.Material.SmoothPlastic
			sombra:SetAttribute("Prisma", nil)
			sombra.Parent = contorno
		end
	end
	contorno.Parent = vp
	local camera = UI.new("Camera", { Name = "Camera", FieldOfView = 30, CFrame = CFrame.lookAt(Vector3.new(0, 0.1, 5.1), Vector3.new(0, 0.05, 0)) }, vp)
	vp.CurrentCamera = camera
	return vp
end

-- Moedas com ícone (HUD e preços).
local function moedas(UI, pai, valor: string, p)
	p = p or {}
	local f = UI.new("Frame", { Name = p.Name or "Moedas", BackgroundTransparency = 1, Size = p.Size or UDim2.fromOffset(240, 46),
		Position = p.Position or UDim2.new(), AnchorPoint = p.AnchorPoint or Vector2.zero, ZIndex = p.ZIndex or 2 }, pai)
	UI.Image(f, I.moeda, { Name = "Icone", Size = UDim2.fromOffset(p.Icon or 44, p.Icon or 44), Position = UDim2.new(0, (p.Icon or 44) / 2, 0.5, 0),
		Rotation = -8, ZIndex = f.ZIndex + 1 })
	UI.ShadowText(f, valor, { Name = "Valor", Font = "Gotham", TextSize = p.TextSize or 36, Stroke = RGB(70, 34, 0), Thickness = 3,
		Gradient = UI.TextGradients.Moedas, AlignX = Enum.TextXAlignment.Left, Size = UDim2.new(1, -((p.Icon or 44) + 8), 1, 0),
		Position = UDim2.new(0, (p.Icon or 44) + 8, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), ZIndex = f.ZIndex + 2 })
	return f
end
Telas.moedas = moedas

--[[ HUD: status da rodada no alto, menu à esquerda (diária + 4 blocos), moedas embaixo à esquerda e o
	cronômetro do obby (escondido) debaixo do status. ]]
function Telas.hud(UI, gui, dados)
	dados = dados or {}
	local refs = {}
	-- Status (alto, centro): placa azul com relógio + faixa com o voto.
	local topo = UI.new("Frame", { Name = "BarraHaut", BackgroundTransparency = 1, Size = UDim2.fromOffset(330, 130),
		Position = UDim2.new(0.5, 0, 0, 4), AnchorPoint = Vector2.new(0.5, 0) }, gui)
	refs.escala = { UI.new("UIScale", { Name = "WindowScale", Scale = 0.8 }, topo) }
	refs.status = UI.Button(topo, { Name = "Status", Theme = "blue", Size = Vector2.new(300, 78), Position = UDim2.new(0.5, 0, 0, 39),
		Icon = I.relogio, IconSize = 0.78, Text = dados.status or "Intermissão 0:18", TextSize = 32 })
	refs.voto = UI.Pill(topo, dados.voto or 'Pise num botão do palco para <font color="#FFD23F">votar</font>', { Name = "Voto",
		Position = UDim2.new(0.5, 0, 0, 92), TextSize = 17 })
	refs.obby = UI.Pill(topo, dados.obby or 'Obby <font color="#FFD23F">0:42</font>   etapa 5/12', { Name = "Obby",
		Position = UDim2.new(0.5, 0, 0, 124), TextSize = 17 })
	refs.obby.Visible = dados.obby ~= nil

	-- Menu (esquerda): diária larga em cima, 2x2 blocos grandes.
	local menu = UI.new("Frame", { Name = "MenuGauche", BackgroundTransparency = 1, Size = UDim2.fromOffset(220, 292),
		Position = UDim2.new(0, 14, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5) }, gui)
	table.insert(refs.escala, UI.new("UIScale", { Name = "WindowScale" }, menu))
	refs.diaria = UI.Button(menu, { Name = "Diaria", Theme = "green", Size = Vector2.new(220, 64), Position = UDim2.fromOffset(110, 32),
		Icon = I.presente, IconSize = 0.86, Text = "Diária", TextSize = 34 })
	refs.badgeDiaria = UI.NotifBadge(refs.diaria, { Position = UDim2.new(1, -4, 0, 4) })
	refs.badgeDiaria.Visible = dados.diariaPronta ~= false
	local blocos = {
		{ "Baus", "Baús", "red", I.bau, 53, 125 },
		{ "Inventario", "Itens", "blue", I.mochila, 167, 125 },
		{ "Trocas", "Trocas", "purple", I.troca, 53, 239 },
		{ "Segredos", "Segredos", "yellow", I.lupa, 167, 239 },
	}
	refs.menu = {}
	for _, b in blocos do
		refs.menu[b[1]] = UI.Button(menu, { Name = b[1], Theme = b[3], Size = Vector2.new(106, 106), Position = UDim2.fromOffset(b[5], b[6]),
			IconLayout = "Big", Icon = b[4], Text = b[2], TextSize = 26 })
	end

	-- Moedas (embaixo, esquerda), sem placa atrás.
	local dinheiro = UI.new("Frame", { Name = "HudArgent", BackgroundTransparency = 1, Size = UDim2.fromOffset(267, 64),
		Position = UDim2.new(0, 0, 1, 0), AnchorPoint = Vector2.new(0, 1) }, gui)
	table.insert(refs.escala, UI.new("UIScale", { Name = "WindowScale" }, dinheiro))
	refs.moedas = moedas(UI, dinheiro, dados.moedas or "1.250", { Position = UDim2.fromOffset(12, 6), Size = UDim2.fromOffset(250, 46) })
	return refs
end

-- Janela da loja de baús: um cartão por baú com as chances escritas e o botão de abrir com o preço em moedas.
function Telas.baus(UI, gui, Itens, dados)
	dados = dados or {}
	local win = UI.Window(gui, { Name = "Fenetre", Size = Vector2.new(662, 470), Title = "Baús", Header = "pink", Icon = I.bau, Visible = dados.visivel })
	UI.Pill(win.Entete, string.format('Você tem <font color="#FFD23F">%s</font> moedas', dados.moedas or "1.250"), { Name = "Saldo", Width = 250,
		Position = UDim2.new(0.5, 0, 0, win.HeaderHeight), ZIndex = 20 })
	local lista = UI.ScrollList(win.Corps, { Size = UDim2.new(1, -8, 1, -8), Padding = 9, PadTop = 22 })
	local refs = { janela = win, cartoes = {} }
	for indice, bau in Itens.BAUS do
		local partes = {}
		for _, raridade in Itens.RARIDADES do
			local chance = bau.chances[raridade.id]
			if chance then
				table.insert(partes, string.format('%s <font color="#FFD23F">%d%%</font>', raridade.nome, chance))
			end
		end
		local melhor = "comum"
		for _, raridade in Itens.RARIDADES do
			if bau.chances[raridade.id] then
				melhor = raridade.id
			end
		end
		local possiveis = 0
		for raridadeId in bau.chances do
			possiveis += #Itens.daRaridade(raridadeId)
		end
		local card = UI.ProductCard(lista, { Name = "Carte_" .. bau.id, Title = bau.nome, Rarity = Telas.RARIDADE_KIT[bau.id] or "Common",
			Icon = I.bau, Description = table.concat(partes, "  "), Stock = string.format("%d itens possíveis", possiveis), LayoutOrder = indice })
		local rarityLabel = card:FindFirstChild("Rarete")
		if rarityLabel then
			rarityLabel.Text = "Até " .. Itens.RARIDADE[melhor].nome
			local degrade = rarityLabel:FindFirstChildOfClass("UIGradient")
			if degrade then
				degrade.Color = UI.Rarities[Telas.RARIDADE_KIT[melhor]].text
			end
		end
		local descricao = card:FindFirstChild("Description")
		if descricao then
			descricao.RichText = true
			descricao.TextSize = 19
		end
		refs.cartoes[bau.id] = UI.Button(card, { Name = "Abrir", Style = "Glossy", Theme = "cash", Size = Vector2.new(170, 49),
			Position = UDim2.fromOffset(617 - 100, 168 - 34), Text = tostring(bau.preco), FixedTextSize = 30, Icon = I.moeda, IconSize = 0.86,
			IconRotation = -8, ZIndex = 5 })
	end
	return refs
end

-- Inventário: grade de itens (3D) com raridade na etiqueta; equipado = contorno verde-limão + visto.
function Telas.inventario(UI, Modelos, gui, Itens, dados)
	dados = dados or {}
	local win = UI.Window(gui, { Name = "Fenetre", Size = Vector2.new(640, 470), Title = "Itens", Header = "blue", Icon = I.mochila,
		Visible = dados.visivel, Position = UDim2.new(0.5, -60, 0.5, 0) })
	local refs = { janela = win, slots = {}, abas = {} }
	-- Abas fora da borda direita (Tudo / Facas / Revólveres).
	local abas = UI.new("Frame", { Name = "Onglets", BackgroundTransparency = 1, Size = UDim2.fromOffset(100, 240),
		Position = UDim2.new(1, 4, 0, win.HeaderHeight + 14), ZIndex = 3 }, win.Fenetre)
	for indice, aba in { { "Tudo", "Tudo", "purple", I.estrela }, { "Facas", "Facas", "orange", I.espada }, { "Armas", "Revólveres", "blue", I.caveira } } do
		refs.abas[aba[1]] = UI.Button(abas, { Name = aba[1], Style = "Chunky", Theme = aba[3], Size = Vector2.new(96, 70),
			Position = UDim2.fromOffset(48 + (indice == 1 and -6 or 0), 35 + (indice - 1) * 78), IconLayout = "Top", Icon = aba[4],
			Text = aba[2], TextSize = 16 })
	end
	local grade = UI.ScrollList(win.Corps, { Size = UDim2.new(1, -8, 1, -64), Grid = Vector2.new(140, 126), GridGap = 12, PadTop = 16, PadLeft = 12 })
	refs.grade = grade
	for indice, entrada in dados.itens or {} do
		local item = Itens.POR_ID[entrada.id]
		if item then
			local raridade = Itens.RARIDADE[item.raridade]
			local slot = UI.ItemSlot(grade, { Name = "Case_" .. item.id, Size = Vector2.new(140, 126), Title = item.nome, Tag = raridade.nome,
				TagColor = raridade.cor, Quantity = if (entrada.n or 1) > 1 then "x" .. entrada.n else nil, Selected = entrada.equipado,
				Check = entrada.equipado, LayoutOrder = indice })
			local icone = slot:FindFirstChild("Icone")
			if icone then
				icone.Visible = false
			end
			local coche = slot:FindFirstChild("Coche")
			if coche then
				coche.Position = UDim2.new(1, -14, 0, 14)
			end
			Telas.vitrine(UI, Modelos, item, slot, UDim2.fromOffset(118, 92), UDim2.new(0.5, 0, 0.5, -10), slot.ZIndex + 2)
			refs.slots[item.id] = slot
		end
	end
	-- Rodapé: o que está equipado.
	local rodape = UI.InsetBox(win.Corps, { Name = "Equipado", Size = UDim2.new(1, -20, 0, 46), Position = UDim2.new(0, 10, 1, -54), ZIndex = 4 })
	refs.equipado = UI.Text(rodape, dados.equipado or 'Faca: <font color="#FFD23F">Lâmina do Barão</font>    Revólver: <font color="#FFD23F">Revólver de Serviço</font>',
		{ Name = "Texte", Size = UDim2.new(1, -20, 1, -8), TextSize = 19, Rich = true, Stroke = UI.Colors.StrokePill, Thickness = 2, ZIndex = 6 })
	return refs
end

-- Recompensa diária: 6 dias em painéis de studs + o dia 7 colorido (o menu mais "barulhento", como na referência).
function Telas.diaria(UI, gui, Config, dados)
	dados = dados or {}
	local win = UI.Window(gui, { Name = "Fenetre", Size = Vector2.new(800, 470), Title = "Recompensa diária", TitleWidth = 460, Header = "blue",
		Icon = I.calendario, Visible = dados.visivel })
	local refs = { janela = win, botoes = {} }
	local dia = dados.dia or 2 -- próximo dia a pegar
	local pronto = dados.pronto ~= false
	local cores = { "cyan", "cyan", "cyan", "violet", "violet", "amber" }
	for n = 1, 7 do
		local hero = n == 7
		local x = if hero then 590 else 14 + ((n - 1) % 3) * 192
		local y = if hero then 10 else 10 + math.floor((n - 1) / 3) * 192
		local painel = UI.StudPanel(win.Corps, { Name = "Jour" .. n, Size = UDim2.fromOffset(hero and 198 or 184, hero and 376 or 184),
			Position = UDim2.fromOffset(x, y), Gradient = hero and "rainbow" or cores[n], Rotation = hero and 45 or 90, ZIndex = 3 })
		UI.Text(painel, "DIA " .. n, { Name = "Jour", Size = UDim2.new(1, -10, 0, 32), Position = UDim2.new(0.5, 0, 0, 22), TextSize = 28,
			Thickness = 3, ZIndex = 9 })
		UI.Sunburst(painel, hero and 230 or 150, { Position = UDim2.fromScale(0.5, hero and 0.42 or 0.47), ZIndex = 5 })
		UI.Image(painel, if hero then I.caixaOuro else I.moeda, { Size = UDim2.fromOffset(hero and 130 or 84, hero and 130 or 84),
			Position = UDim2.fromScale(0.5, hero and 0.42 or 0.47), Rotation = -10, ZIndex = 7 })
		UI.Text(painel, string.format("%d MOEDAS!", Config.Economia.diaria[n]), { Name = "Nom", Size = UDim2.new(1, -10, 0, 28),
			Position = UDim2.new(0.5, 0, 1, hero and -84 or -64), TextSize = hero and 26 or 22, Thickness = 3, ZIndex = 9 })
		local estado, tema, texto
		if n < dia then
			estado, tema, texto = "pego", "gray", "PEGO"
		elseif n == dia and pronto then
			estado, tema, texto = "pronto", "green", "PEGAR!"
		else
			estado, tema, texto = "bloqueado", "gray", if n == dia then "EM 3:12:40" else "DIA " .. n
		end
		local botao = UI.Button(painel, { Name = "Bouton", Theme = tema, Style = "Chunky", Size = Vector2.new(hero and 170 or 156, 44),
			Position = UDim2.new(0.5, 0, 1, -30), Text = texto, TextSize = 22, ZIndex = 10 })
		if estado ~= "pronto" then
			UI.SetDisabled(botao, estado == "bloqueado")
		end
		if estado == "pego" then
			UI.Image(painel, I.check, { Name = "Coche", Size = UDim2.fromOffset(48, 48), Position = UDim2.new(1, -24, 0, 24), Rotation = 8, ZIndex = 12 })
		end
		refs.botoes[n] = botao
	end
	return refs
end

-- Revelação do baú: faixa dourada com raios girando, o item em 3D, o nome na cor da raridade e os botões.
function Telas.revelacao(UI, Modelos, gui, Itens, dados)
	dados = dados or {}
	local item = Itens.POR_ID[dados.item or "faca_lua"]
	local raridade = Itens.RARIDADE[item.raridade]
	local banner = UI.StudPanel(gui, { Name = "Recompense", Size = UDim2.fromOffset(560, 300), Position = UDim2.new(0.5, 0, 0.5, -10),
		AnchorPoint = Vector2.new(0.5, 0.5), Gradient = if item.raridade == "prisma" then "cosmic" else "gold", Rotation = 90, ZIndex = 3 })
	local escala = UI.new("UIScale", { Name = "WindowScale" }, banner)
	local raios = UI.new("Frame", { Name = "Rayons", BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.new(1, -6, 1, -6),
		Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 4 }, banner)
	UI.Sunburst(raios, 460, { Position = UDim2.fromScale(0.5, 0.46), Transparency = 0.45, ZIndex = 4 })
	UI.ShadowText(banner, raridade.nome .. "!", { Name = "Titre", TextSize = 46, Thickness = 3.5, Size = UDim2.new(1, -20, 0, 54),
		Position = UDim2.new(0.5, 0, 0, 36), Gradient = UI.Rarities[Telas.RARIDADE_KIT[item.raridade]].text, Stroke = RGB(50, 26, 0), ZIndex = 12 })
	local slot = UI.ItemSlot(banner, { Name = "Case", Size = Vector2.new(150, 136), Position = UDim2.new(0.5, 0, 0.5, -4), AnchorPoint = Vector2.new(0.5, 0.5),
		Title = item.nome, Tag = raridade.nome, TagColor = raridade.cor, ZIndex = 8, Button = false })
	slot:FindFirstChild("Icone").Visible = false
	Telas.vitrine(UI, Modelos, item, slot, UDim2.fromOffset(132, 100), UDim2.new(0.5, 0, 0.5, -12), slot.ZIndex + 2)
	local refs = { banner = banner, escala = escala, slot = slot }
	refs.equipar = UI.Button(banner, { Name = "Equipar", Theme = "green", Size = Vector2.new(190, 58), Position = UDim2.new(0.5, -105, 1, -36),
		Text = "Equipar", TextSize = 30, ZIndex = 12 })
	refs.denovo = UI.Button(banner, { Name = "DeNovo", Theme = "ouro", Style = "Chunky", Size = Vector2.new(190, 58), Position = UDim2.new(0.5, 105, 1, -36),
		Text = dados.denovo or "De novo  500", TextSize = 26, Icon = I.moeda, IconSize = 0.8, ZIndex = 12 })
	return refs
end

-- Slot pequeno de item (troca e faixa de inventário): moldura escura, raios e o item em 3D.
function Telas.slotItem(UI, Modelos, Itens, pai, itemId: string, p)
	p = p or {}
	local item = Itens.POR_ID[itemId]
	local raridade = item and Itens.RARIDADE[item.raridade]
	local tamanho = p.Size or Vector2.new(80, 80)
	local slot = UI.ItemSlot(pai, { Name = p.Name or ("Case_" .. itemId), Size = tamanho, Title = p.Title or "", Tag = p.Tag,
		TagColor = raridade and raridade.cor, Quantity = p.Quantity, LayoutOrder = p.LayoutOrder or 0, Position = p.Position,
		AnchorPoint = p.AnchorPoint, Button = p.Button, TitleMax = 14 })
	local nome = slot:FindFirstChild("Nom")
	if nome and (p.Title == nil or p.Title == "") then
		nome.Visible = false
	end
	local icone = slot:FindFirstChild("Icone")
	if icone then
		icone.Visible = false
	end
	if item then
		local lado = math.min(tamanho.X, tamanho.Y)
		Telas.vitrine(UI, Modelos, item, slot, UDim2.fromOffset(lado * 0.95, lado * 0.8), UDim2.new(0.5, 0, 0.5, -2), slot.ZIndex + 2)
		local faixa = UI.new("Frame", { Name = "Faixa", BackgroundColor3 = raridade.cor, BorderSizePixel = 0, Size = UDim2.new(1, -6, 0, 4),
			Position = UDim2.new(0, 3, 1, -7), ZIndex = slot.ZIndex + 3 }, slot)
		local _ = faixa
	end
	return slot
end

-- Troca: o que cada lado põe, o seu inventário embaixo e os botões.
function Telas.trocas(UI, Modelos, gui, Itens, dados)
	dados = dados or {}
	local outro = dados.outro or "Júlia"
	local win = UI.Window(gui, { Name = "Fenetre", Size = Vector2.new(760, 470), Title = "Troca com " .. outro, TitleWidth = 520,
		Header = "purple", Icon = I.troca, Visible = dados.visivel })
	local refs = { janela = win, lados = {} }
	for indice, lado in { { "Voce", "Você oferece", dados.minha or {} , dados.prontoEu }, { "Outro", outro .. " oferece", dados.dele or {}, dados.prontoOutro } } do
		local x = if indice == 1 then 10 else 385
		local caixa = UI.InsetBox(win.Corps, { Name = lado[1], Size = UDim2.fromOffset(360, 206), Position = UDim2.fromOffset(x, 12), ZIndex = 3 })
		UI.Text(caixa, lado[2], { Name = "Titre", Size = UDim2.new(1, -20, 0, 30), Position = UDim2.new(0.5, 0, 0, 22), TextSize = 24, Thickness = 2.6, ZIndex = 6 })
		local grade = UI.new("Frame", { Name = "Grade", BackgroundTransparency = 1, Size = UDim2.fromOffset(344, 168), Position = UDim2.fromOffset(8, 42), ZIndex = 4 }, caixa)
		UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(80, 80), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, grade)
		for ordem, itemId in lado[3] do
			Telas.slotItem(UI, Modelos, Itens, grade, itemId, { LayoutOrder = ordem, Button = false })
		end
		local estado = UI.Pill(caixa, if lado[4] then '<font color="#B4FF8C">Pronto!</font>' else "Escolhendo…", { Name = "Estado", Width = 150,
			Position = UDim2.new(0.5, 0, 1, 0), TextSize = 17, ZIndex = 8 })
		refs.lados[lado[1]] = { caixa = caixa, grade = grade, estado = estado }
	end
	local faixa = UI.InsetBox(win.Corps, { Name = "Inventario", Size = UDim2.new(1, -20, 0, 84), Position = UDim2.fromOffset(10, 244), ZIndex = 3 })
	refs.dica = UI.Text(refs.lados.Voce.caixa, "Toque nos seus itens embaixo para oferecer", { Name = "Dica", Font = "Bold", Size = UDim2.new(1, -24, 0, 20),
		Position = UDim2.new(0.5, 0, 1, -42), TextSize = 15, Color = UI.Colors.Secondary, Thickness = 2, ZIndex = 5 })
	local lista = UI.ScrollList(faixa, { Name = "Lista", Direction = "X", Size = UDim2.new(1, -12, 1, -8), Position = UDim2.fromOffset(6, 6),
		Padding = 8, PadTop = 2, PadLeft = 4, ZIndex = 4 })
	refs.inventario = lista
	for ordem, entrada in dados.inventario or {} do
		Telas.slotItem(UI, Modelos, Itens, lista, entrada.id, { LayoutOrder = ordem, Size = Vector2.new(66, 66),
			Quantity = if (entrada.n or 1) > 1 then "x" .. entrada.n else nil })
	end
	refs.pronto = UI.Button(win.Corps, { Name = "Pronto", Theme = if dados.prontoEu then "gray" else "green", Size = Vector2.new(220, 56),
		Position = UDim2.new(0.5, -120, 1, -30), Text = if dados.prontoEu then "Desfazer" else "Pronto", TextSize = 30, ZIndex = 6 })
	refs.confirmar = UI.Button(win.Corps, { Name = "Confirmar", Theme = "yellow", Style = "Chunky", Size = Vector2.new(220, 56),
		Position = UDim2.new(0.5, 120, 1, -30), Text = dados.confirmar or "Confirmar", TextSize = 28, ZIndex = 6 })
	UI.SetDisabled(refs.confirmar, not dados.podeConfirmar)
	return refs
end

-- Segredos: cada um vira um cartão com dica; achado = painel colorido + visto; não achado = escuro + cadeado.
Telas.SEGREDOS = {
	{ id = "estante", icone = I.pergaminho, dica = "No porão do detetive, um livro não é como os outros." },
	{ id = "porao", icone = I.lupa, dica = "A cripta do jardim desce mais fundo do que parece." },
	{ id = "campanario", icone = I.chave, dica = "Atrás da estante, o túnel leva ao alto da torre." },
}
function Telas.segredos(UI, gui, Config, dados)
	dados = dados or {}
	local achados = dados.achados or {}
	local win = UI.Window(gui, { Name = "Fenetre", Size = Vector2.new(620, 452), Title = "Segredos", Header = "gold", Icon = I.lupa, Visible = dados.visivel })
	local total = 0
	for _, s in Telas.SEGREDOS do
		if achados[s.id] then
			total += 1
		end
	end
	UI.Pill(win.Entete, string.format('Achados: <font color="#FFD23F">%d de %d</font>', total, #Telas.SEGREDOS), { Name = "Contagem", Width = 210,
		Position = UDim2.new(0.5, 0, 0, win.HeaderHeight), ZIndex = 20 })
	local refs = { janela = win, cartoes = {} }
	for indice, segredo in Telas.SEGREDOS do
		local info = Config.Segredos[segredo.id]
		local achado = achados[segredo.id] == true
		local cartao = UI.InsetBox(win.Corps, { Name = "Carte_" .. segredo.id, Size = UDim2.new(1, -24, 0, 104),
			Position = UDim2.fromOffset(12, 22 + (indice - 1) * 114), ZIndex = 3, Transparency = if achado then 0.1 else 0.3 })
		local painel = UI.StudPanel(cartao, { Name = "Panneau", Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(10, 10),
			Gradient = if achado then "violet" else "blue", ZIndex = 4 })
		UI.Sunburst(painel, 110, { Position = UDim2.fromScale(0.5, 0.5), ZIndex = 5, Transparency = if achado then 0.5 else 0.8 })
		UI.Image(painel, segredo.icone, { Size = UDim2.fromOffset(70, 70), Rotation = -10, ZIndex = 6, Color = if achado then nil else RGB(40, 44, 60) })
		UI.Text(cartao, if achado then info.nome else "???", { Name = "Nom", Size = UDim2.fromOffset(300, 32), Position = UDim2.fromOffset(108, 26),
			AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, TextSize = 26, Thickness = 2.8, ZIndex = 6 })
		local dica = UI.Text(cartao, segredo.dica, { Name = "Dica", Font = "Bold", Size = UDim2.fromOffset(330, 44), Position = UDim2.fromOffset(108, 66),
			AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, TextSize = 17, Color = UI.Colors.Secondary, Thickness = 2, ZIndex = 6 })
		dica.TextWrapped = true
		local premio = Telas.moedas(UI, cartao, "+" .. info.premio, { Name = "Premio", Size = UDim2.fromOffset(110, 36), Position = UDim2.new(1, -118, 0, 14),
			Icon = 30, TextSize = 26, ZIndex = 6 })
		local _ = premio
		UI.Image(cartao, if achado then I.check else I.cadeado, { Name = "Estado", Size = UDim2.fromOffset(46, 46), Position = UDim2.new(1, -36, 1, -32),
			Rotation = 8, ZIndex = 8 })
		refs.cartoes[segredo.id] = cartao
	end
	return refs
end

-- Roleta do baú: faixa escura com itens lado a lado e marcadores dourados em cima e embaixo do centro.
function Telas.roleta(UI, Modelos, gui, Itens, plano: { string }, titulo: string)
	local raiz = UI.new("Frame", { Name = "Roleta", BackgroundTransparency = 1, Size = UDim2.fromOffset(900, 260), Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 2 }, gui)
	local escala = UI.new("UIScale", { Name = "WindowScale" }, raiz)
	UI.ShadowText(raiz, titulo, { Name = "Titre", TextSize = 44, Thickness = 3.5, Size = UDim2.new(1, 0, 0, 52), Position = UDim2.new(0.5, 0, 0, 24), ZIndex = 10 })
	local faixa = UI.InsetBox(raiz, { Name = "Faixa", Size = UDim2.fromOffset(900, 170), Position = UDim2.fromOffset(0, 66), ZIndex = 3, Transparency = 0.05 })
	faixa.ClipsDescendants = true
	local trilho = UI.new("Frame", { Name = "Trilho", BackgroundTransparency = 1, Size = UDim2.fromOffset(#plano * 138, 150), Position = UDim2.fromOffset(0, 10),
		ZIndex = 4 }, faixa)
	local slots = {}
	for indice, itemId in plano do
		local item = Itens.POR_ID[itemId]
		slots[indice] = Telas.slotItem(UI, Modelos, Itens, trilho, itemId, { Size = Vector2.new(126, 146), Title = item and item.nome or "",
			Tag = item and Itens.RARIDADE[item.raridade].nome, Position = UDim2.fromOffset((indice - 1) * 138 + 6, 2), Button = false })
	end
	for _, y in { 58, 250 } do
		local marca = UI.new("Frame", { Name = "Marca", BackgroundColor3 = RGB(255, 214, 60), BorderSizePixel = 0, Size = UDim2.fromOffset(22, 22),
			Position = UDim2.fromOffset(450, y), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, ZIndex = 12 }, raiz)
		UI.Stroke(marca, RGB(70, 34, 0), 3)
	end
	return { raiz = raiz, escala = escala, trilho = trilho, slots = slots, passo = 138 }
end

-- Faixa dourada de aviso (segredo achado, prêmio do obby): igual à faixa de recompensa do kit.
function Telas.faixa(UI, gui, titulo: string, texto: string, icone: string?)
	local banner = UI.StudPanel(gui, { Name = "Recompense", Size = UDim2.fromOffset(520, 190), Position = UDim2.new(0.5, 0, 0, 96),
		AnchorPoint = Vector2.new(0.5, 0), Gradient = "gold", ZIndex = 3 })
	banner.Visible = false
	UI.new("UIScale", { Name = "WindowScale" }, banner)
	local raios = UI.new("Frame", { Name = "Rayons", BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.new(1, -6, 1, -6),
		Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 4 }, banner)
	UI.Sunburst(raios, 420, { Position = UDim2.fromScale(0.5, 0.5), ZIndex = 4 })
	UI.ShadowText(banner, titulo, { Name = "Titre", TextSize = 40, Thickness = 3.5, Size = UDim2.new(1, -30, 0, 48), Position = UDim2.new(0.5, 0, 0, 34),
		Stroke = RGB(60, 30, 0), ZIndex = 12 })
	if icone then
		UI.Image(banner, icone, { Name = "Icone", Size = UDim2.fromOffset(84, 84), Position = UDim2.new(0.5, 0, 0, 104), Rotation = -10, ZIndex = 10 })
	end
	UI.Text(banner, texto, { Name = "Texte", Size = UDim2.new(1, -30, 0, 32), Position = UDim2.new(0.5, 0, 1, -24), TextSize = 26, Rich = true,
		Stroke = RGB(60, 30, 0), Thickness = 3, ZIndex = 12 })
	return banner
end

return Telas
