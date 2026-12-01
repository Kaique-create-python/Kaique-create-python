--!nonstrict
-- Mansão UI: o kit de interface do lobby no clima do cenário (mansão vitoriana ao entardecer, lanternas a gás,
-- mogno, latão e veludo). Painéis de madeira escura com filete de latão, títulos em Merriweather e texto em
-- Source Sans, pergaminho para o texto claro. Só primitivas (Frames, textos e ViewportFrames com peças): nenhuma
-- imagem, então roda igual no jogo e na prévia (tools/ui_preview).
--
-- Mantém os nomes de que o controlador e os testes dependem (Fenetre, Entete, Corps, Fermer, WindowScale, Texte,
-- ButtonScale, Sons, Basculer) e as funções ScreenGui/SetButtonText/SetDisabled/Recolor/Pill/new, para o
-- StudMotion continuar cuidando de abrir, fechar e apertar.
local M = {}
local RGB = Color3.fromRGB
local BRANCO = Color3.new(1, 1, 1)

M.Cor = {
	madeira = RGB(22, 16, 13), -- fundo dos painéis (embaixo)
	madeira2 = RGB(40, 29, 22), -- fundo dos painéis (em cima)
	cartao = RGB(28, 21, 17), -- cartões dentro dos painéis
	fundo = RGB(14, 10, 8), -- fitas e caixas fundas
	latao = RGB(201, 160, 82),
	lataoClaro = RGB(242, 213, 143),
	lataoEscuro = RGB(122, 90, 38),
	pergaminho = RGB(243, 231, 207),
	texto2 = RGB(196, 180, 150),
	apagado = RGB(140, 126, 104),
	vinho = RGB(122, 28, 39),
	vinhoClaro = RGB(214, 92, 96),
	verde = RGB(36, 86, 62),
	verdeClaro = RGB(132, 206, 150),
	safira = RGB(52, 96, 150),
	contorno = RGB(10, 7, 5),
}
local C = M.Cor

local FAMILIA_TITULO = "rbxasset://fonts/families/Merriweather.json"
local FAMILIA_TEXTO = "rbxasset://fonts/families/SourceSansPro.json"
M.Fonte = {
	titulo = Font.new(FAMILIA_TITULO, Enum.FontWeight.Heavy),
	tituloBold = Font.new(FAMILIA_TITULO, Enum.FontWeight.Bold),
	italico = Font.new(FAMILIA_TITULO, Enum.FontWeight.Regular, Enum.FontStyle.Italic),
	texto = Font.new(FAMILIA_TEXTO, Enum.FontWeight.SemiBold),
	forte = Font.new(FAMILIA_TEXTO, Enum.FontWeight.Bold),
}

local function seq(...)
	local args = { ... }
	if typeof(args[1]) == "Color3" then
		if #args == 1 then
			return ColorSequence.new(args[1])
		end
		local kps = {}
		for i, c in args do
			table.insert(kps, ColorSequenceKeypoint.new((i - 1) / (#args - 1), c))
		end
		return ColorSequence.new(kps)
	end
	local kps = {}
	for _, par in args do
		table.insert(kps, ColorSequenceKeypoint.new(par[1], par[2]))
	end
	return ColorSequence.new(kps)
end
M.seq = seq

-- Maiúsculas com acento (string.upper do Luau só mexe em A-Z).
local ACENTOS = { ["á"] = "Á", ["à"] = "À", ["â"] = "Â", ["ã"] = "Ã", ["é"] = "É", ["ê"] = "Ê", ["í"] = "Í", ["ó"] = "Ó", ["ô"] = "Ô",
	["õ"] = "Õ", ["ú"] = "Ú", ["ü"] = "Ü", ["ç"] = "Ç" }
function M.Maiusculas(texto: string): string
	local saida = string.upper(texto)
	for de, para in ACENTOS do
		saida = string.gsub(saida, de, para)
	end
	return saida
end

local function new(classe, props, pai)
	local i = Instance.new(classe)
	for k, v in props or {} do
		i[k] = v
	end
	if pai then
		i.Parent = pai
	end
	return i
end
M.new = new

function M.Canto(pai, raio)
	return new("UICorner", { CornerRadius = if typeof(raio) == "UDim" then raio else UDim.new(0, raio or 6) }, pai)
end
function M.Contorno(pai, cor, espessura, transparencia, modo, nome)
	return new("UIStroke", { Name = nome or "UIStroke", Color = cor, Thickness = espessura or 1, Transparency = transparencia or 0,
		ApplyStrokeMode = modo or Enum.ApplyStrokeMode.Border }, pai)
end
function M.Degrade(pai, cores, rotacao, transparencia, nome)
	return new("UIGradient", { Name = nome or "UIGradient", Color = cores, Rotation = rotacao or 90,
		Transparency = transparencia or NumberSequence.new(0) }, pai)
end

--[[ Texto. p: Name, Fonte ("titulo"|"tituloBold"|"italico"|"texto"|"forte"), Tamanho, Cor, Size, Position, AnchorPoint,
	AlignX, AlignY, Rich, Quebra (TextWrapped), ZIndex, Sombra (contorno escuro leve, padrão sim), AutoX, Degrade ]]
function M.Texto(pai, texto, p)
	p = p or {}
	local t = new("TextLabel", {
		Name = p.Name or "Texte", BackgroundTransparency = 1, Text = texto or "", FontFace = M.Fonte[p.Fonte or "texto"] or M.Fonte.texto,
		TextSize = p.Tamanho or 16, TextColor3 = p.Cor or C.pergaminho, RichText = p.Rich == true, TextWrapped = p.Quebra == true,
		TextXAlignment = p.AlignX or Enum.TextXAlignment.Center, TextYAlignment = p.AlignY or Enum.TextYAlignment.Center,
		Size = p.Size or UDim2.fromScale(1, 1), Position = p.Position or UDim2.fromScale(0.5, 0.5),
		AnchorPoint = p.AnchorPoint or Vector2.new(0.5, 0.5), ZIndex = p.ZIndex or 6, Rotation = p.Rotation or 0,
	})
	if p.AutoX then
		t.AutomaticSize = Enum.AutomaticSize.X
	end
	if p.Truncar then
		t.TextTruncate = Enum.TextTruncate.AtEnd
	end
	if p.Sombra ~= false then
		M.Contorno(t, p.CorSombra or C.contorno, p.Espessura or 1.2, p.TranspSombra or 0.35, Enum.ApplyStrokeMode.Contextual)
	end
	if p.Degrade then
		M.Degrade(t, p.Degrade, 90)
	end
	t.Parent = pai
	return t
end

-- Losango de latão (canto dos painéis, régua dos títulos, marcadores).
function M.Losango(pai, tamanho, posicao, z, cor)
	local l = new("Frame", { Name = "Losango", BackgroundColor3 = cor or C.latao, BorderSizePixel = 0, Size = UDim2.fromOffset(tamanho, tamanho),
		Position = posicao, AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, ZIndex = z or 8 }, pai)
	M.Contorno(l, C.contorno, 1, 0.2)
	return l
end

-- Régua: dois filetes de latão com um losango no meio (embaixo dos títulos).
function M.Regua(pai, p)
	p = p or {}
	local largura = p.Largura or 220
	local f = new("Frame", { Name = p.Name or "Regua", BackgroundTransparency = 1, Size = UDim2.fromOffset(largura, 10),
		Position = p.Position or UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = p.ZIndex or 7 }, pai)
	for _, lado in { -1, 1 } do
		local linha = new("Frame", { Name = "Filete", BackgroundColor3 = BRANCO, BorderSizePixel = 0, Size = UDim2.new(0.5, -10, 0, 1),
			Position = UDim2.new(0.5, lado * 10, 0.5, 0), AnchorPoint = Vector2.new(if lado < 0 then 1 else 0, 0.5), ZIndex = f.ZIndex }, f)
		M.Degrade(linha, seq(C.latao, C.latao), 0, if lado < 0
			then NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
			else NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }))
	end
	M.Losango(f, 6, UDim2.fromScale(0.5, 0.5), f.ZIndex + 1)
	return f
end

--[[ Painel de madeira escura com filete de latão por fora, filete fino por dentro e losangos nos cantos.
	p: Name, Size, Position, AnchorPoint, ZIndex, Raio, Transparencia, Ornamentos, Cores (ColorSequence), LayoutOrder ]]
function M.Painel(pai, p)
	p = p or {}
	local z = p.ZIndex or 2
	local raio = p.Raio or 8
	local f = new("Frame", { Name = p.Name or "Painel", BackgroundColor3 = BRANCO, BackgroundTransparency = p.Transparencia or 0.03,
		BorderSizePixel = 0, Size = p.Size or UDim2.fromScale(1, 1), Position = p.Position or UDim2.new(), AnchorPoint = p.AnchorPoint or Vector2.zero,
		ZIndex = z, LayoutOrder = p.LayoutOrder or 0 })
	M.Canto(f, raio)
	M.Degrade(f, p.Cores or seq(C.madeira2, C.madeira), 90, nil, "Madeira")
	M.Contorno(f, p.CorBorda or C.latao, p.Borda or 1.5, 0.05)
	local filete = new("Frame", { Name = "Filete", BackgroundTransparency = 1, Size = UDim2.new(1, -10, 1, -10), Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = z }, f)
	M.Canto(filete, math.max(raio - 3, 2))
	M.Contorno(filete, p.CorBorda or C.latao, 1, 0.62)
	if p.Ornamentos ~= false then
		for _, canto in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
			M.Losango(f, 7, UDim2.new(canto[1], if canto[1] == 0 then 5 else -5, canto[2], if canto[2] == 0 then 5 else -5), z + 1, p.CorBorda)
		end
	end
	f.Parent = pai
	return f
end

-- Caixa funda (cartões e áreas dentro dos painéis).
function M.Caixa(pai, p)
	p = p or {}
	local f = new("Frame", { Name = p.Name or "Caixa", BackgroundColor3 = p.Cor or C.fundo, BackgroundTransparency = p.Transparencia or 0.25,
		BorderSizePixel = 0, Size = p.Size, Position = p.Position or UDim2.new(), AnchorPoint = p.AnchorPoint or Vector2.zero, ZIndex = p.ZIndex or 3,
		LayoutOrder = p.LayoutOrder or 0 })
	M.Canto(f, p.Raio or 6)
	M.Contorno(f, p.CorBorda or C.latao, 1, p.TranspBorda or 0.62)
	f.Parent = pai
	return f
end

-- Fita (pílula): fundo escuro, filete de latão, texto pergaminho. Com Largura fica fixa; sem, cresce com o texto.
function M.Fita(pai, texto, p)
	p = p or {}
	local h = p.Altura or 26
	local z = p.ZIndex or 20
	local f = new("Frame", { Name = p.Name or "Fita", BackgroundColor3 = C.fundo, BackgroundTransparency = p.Transparencia or 0.18, BorderSizePixel = 0,
		Size = if p.Largura then UDim2.fromOffset(p.Largura, h) else UDim2.fromOffset(0, h),
		AutomaticSize = if p.Largura then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
		Position = p.Position or UDim2.fromScale(0.5, 0), AnchorPoint = p.AnchorPoint or Vector2.new(0.5, 0.5), ZIndex = z }, pai)
	M.Canto(f, math.floor(h / 2))
	M.Contorno(f, C.latao, 1, 0.5)
	if p.Largura then
		M.Texto(f, texto, { Name = "Texte", Size = UDim2.new(1, -16, 1, 0), Tamanho = p.Tamanho or 15, Rich = true, Cor = p.Cor, ZIndex = z + 2,
			Fonte = p.Fonte or "texto" })
	else
		new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, f)
		M.Texto(f, texto, { Name = "Texte", Size = UDim2.fromScale(0, 1), Position = UDim2.new(), AnchorPoint = Vector2.zero, AutoX = true,
			Tamanho = p.Tamanho or 15, Rich = true, Cor = p.Cor, ZIndex = z + 2, Fonte = p.Fonte or "texto" })
	end
	return f
end

--[[ Botões. Estilos: ouro (latão, texto escuro: ação principal), escuro (madeira com filete), vinho (cancelar,
	perigo), verde (confirmar), apagado (sem dinheiro, já feito). ]]
M.Estilos = {
	ouro = { fundo = seq({ 0, RGB(250, 226, 160) }, { 0.45, RGB(214, 172, 92) }, { 1, RGB(150, 108, 44) }), texto = RGB(40, 24, 10),
		borda = RGB(92, 64, 24), sombra = false },
	escuro = { fundo = seq(RGB(58, 42, 32), RGB(30, 22, 17)), texto = C.pergaminho, borda = C.latao },
	vinho = { fundo = seq(RGB(170, 54, 66), RGB(104, 22, 34)), texto = C.pergaminho, borda = RGB(220, 150, 130) },
	verde = { fundo = seq(RGB(66, 136, 96), RGB(28, 74, 52)), texto = C.pergaminho, borda = RGB(170, 214, 170) },
	apagado = { fundo = seq(RGB(66, 60, 54), RGB(40, 36, 33)), texto = RGB(160, 150, 134), borda = RGB(104, 94, 80) },
}
-- Nomes antigos (StudUI) ainda usados pelo controlador.
local APELIDOS = { cash = "ouro", gray = "apagado", green = "verde", yellow = "ouro", red = "vinho", purple = "escuro", blue = "escuro", gold = "ouro" }
local function estiloDe(nome)
	return M.Estilos[APELIDOS[nome] or nome] or M.Estilos.escuro
end

-- p: Name, Size (Vector2), Position, AnchorPoint, Estilo, Texto, Tamanho, Fonte, ZIndex, LayoutOrder, AlignX, Recuo (px à esquerda do texto)
function M.Botao(pai, p)
	p = p or {}
	local tamanho = p.Size or Vector2.new(180, 44)
	local estilo = estiloDe(p.Estilo or p.Theme)
	local z = p.ZIndex or 5
	local b = new("TextButton", { Name = p.Name or "Bouton", Text = "", AutoButtonColor = false, BackgroundColor3 = BRANCO, BorderSizePixel = 0,
		Size = UDim2.fromOffset(tamanho.X, tamanho.Y), Position = p.Position or UDim2.new(), AnchorPoint = p.AnchorPoint or Vector2.new(0.5, 0.5),
		ZIndex = z, LayoutOrder = p.LayoutOrder or 0 })
	M.Canto(b, p.Raio or 6)
	M.Degrade(b, estilo.fundo, 90, nil, "Fond")
	M.Contorno(b, estilo.borda, 1.5, 0.05, Enum.ApplyStrokeMode.Border, "Bord")
	new("Frame", { Name = "Brilho", BackgroundColor3 = BRANCO, BackgroundTransparency = 0.72, BorderSizePixel = 0, Size = UDim2.new(1, -10, 0, 1),
		Position = UDim2.new(0.5, 0, 0, 2), AnchorPoint = Vector2.new(0.5, 0), ZIndex = z + 1 }, b)
	local recuo = p.Recuo or 0
	M.Texto(b, p.Texto or p.Text or "", { Name = "Texte", Fonte = p.Fonte or "tituloBold", Tamanho = p.Tamanho or p.TextSize or 18, Cor = estilo.texto,
		Sombra = estilo.sombra ~= false, Size = UDim2.new(1, -(16 + recuo), 1, 0), Position = UDim2.new(0.5, recuo / 2, 0.5, 0),
		AlignX = p.AlignX, ZIndex = z + 2, Rich = p.Rich })
	new("UIScale", { Name = "ButtonScale" }, b)
	b:SetAttribute("Estilo", APELIDOS[p.Estilo or p.Theme] or p.Estilo or p.Theme or "escuro")
	b.Parent = pai
	return b
end
function M.Recolor(b, nome)
	local estilo = estiloDe(nome)
	local fundo = b:FindFirstChild("Fond")
	if fundo then
		fundo.Color = estilo.fundo
	end
	local borda = b:FindFirstChild("Bord")
	if borda then
		borda.Color = estilo.borda
	end
	local t = b:FindFirstChild("Texte")
	if t then
		t.TextColor3 = estilo.texto
		local s = t:FindFirstChildOfClass("UIStroke")
		if s then
			s.Enabled = estilo.sombra ~= false
		end
	end
	b:SetAttribute("Estilo", APELIDOS[nome] or nome)
end
function M.SetButtonText(b, texto)
	local t = b:FindFirstChild("Texte")
	if t then
		t.Text = texto
	end
end
-- Desligado: fica com cara de apagado, mas continua recebendo o toque (para tremer e explicar o porquê).
function M.SetDisabled(b, desligado)
	if desligado then
		if not b:GetAttribute("EstiloLigado") then
			b:SetAttribute("EstiloLigado", b:GetAttribute("Estilo") or "escuro")
		end
		M.Recolor(b, "apagado")
	elseif b:GetAttribute("EstiloLigado") then
		M.Recolor(b, b:GetAttribute("EstiloLigado"))
		b:SetAttribute("EstiloLigado", nil)
	end
	b:SetAttribute("Desligado", desligado == true)
end
-- Compatível com o UI.Pill do kit antigo (o controlador usa na revelação).
function M.Pill(pai, texto, p)
	p = p or {}
	return M.Fita(pai, texto, { Name = p.Name, Position = p.Position, AnchorPoint = p.AnchorPoint, Largura = p.Width, Altura = p.Height,
		Tamanho = p.TextSize, ZIndex = p.ZIndex })
end

-- ScreenGui com a pasta "Sons" e o "Basculer" que o StudMotion usa.
function M.ScreenGui(nome, ordem, p)
	p = p or {}
	local g = new("ScreenGui", { Name = nome, ResetOnSpawn = false, IgnoreGuiInset = p.IgnoreGuiInset ~= false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = p.ScreenInsets or Enum.ScreenInsets.DeviceSafeInsets, DisplayOrder = ordem or 10 })
	if p.Menu ~= false then
		new("Folder", { Name = "Sons" }, g)
		new("BindableEvent", { Name = "Basculer" }, g)
	end
	g.Parent = p.Parent
	return g
end

-- Lista com rolagem (barra fina de latão). p: Name, Size, Position, Direcao ("Y"|"X"), Espaco, Grade (Vector2) + EspacoGrade, Recuo*
function M.Lista(pai, p)
	local x = p.Direcao == "X"
	local s = new("ScrollingFrame", { Name = p.Name or "Liste", BackgroundTransparency = 1, BorderSizePixel = 0, Size = p.Size,
		Position = p.Position or UDim2.fromOffset(0, 0), ScrollingDirection = if x then Enum.ScrollingDirection.X else Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4, ScrollBarImageColor3 = C.latao, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = if x then Enum.AutomaticSize.X else Enum.AutomaticSize.Y, ZIndex = p.ZIndex or 3 }, pai)
	new("UIPadding", { PaddingTop = UDim.new(0, p.RecuoTopo or 8), PaddingLeft = UDim.new(0, p.RecuoEsq or 8), PaddingRight = UDim.new(0, p.RecuoDir or 8),
		PaddingBottom = UDim.new(0, p.RecuoBase or 8) }, s)
	if p.Grade then
		new("UIGridLayout", { CellSize = UDim2.fromOffset(p.Grade.X, p.Grade.Y), CellPadding = UDim2.fromOffset(p.EspacoGrade or 10, p.EspacoGrade or 10),
			SortOrder = Enum.SortOrder.LayoutOrder }, s)
	else
		new("UIListLayout", { FillDirection = if x then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
			Padding = UDim.new(0, p.Espaco or 8), SortOrder = Enum.SortOrder.LayoutOrder }, s)
	end
	return s
end

--[[ Janela. p: Name, Size (Vector2), Titulo, Subtitulo, Position, Visible. Devolve { Fenetre, Entete, Corps, Titre, Fermer,
	WindowScale, HeaderHeight, Width, Height }. ]]
function M.Janela(gui, p)
	local W, H = p.Size.X, p.Size.Y
	local Hh = p.AlturaCabecalho or 74
	local fen = new("Frame", { Name = p.Name or "Fenetre", BackgroundTransparency = 1, Size = UDim2.fromOffset(W, H),
		Position = p.Position or UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Visible = p.Visible == true, ZIndex = 1 })
	local escala = new("UIScale", { Name = "WindowScale" }, fen)
	M.Painel(fen, { Name = "Painel", Size = UDim2.fromScale(1, 1), ZIndex = 1, Raio = 10 })
	local entete = new("Frame", { Name = "Entete", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, Hh), ZIndex = 4 }, fen)
	local titre = M.Texto(entete, p.Titulo or "", { Name = "Titre", Fonte = "titulo", Tamanho = p.TamanhoTitulo or 30, Size = UDim2.new(1, -120, 0, 38),
		Position = UDim2.new(0.5, 0, 0, if p.Subtitulo then 34 else 32), ZIndex = 6 })
	if p.Subtitulo then
		M.Texto(entete, M.Maiusculas(p.Subtitulo), { Name = "Sous", Fonte = "forte", Tamanho = 12, Cor = C.latao, Size = UDim2.new(1, -120, 0, 16),
			Position = UDim2.new(0.5, 0, 0, 12), ZIndex = 6 })
	end
	M.Regua(entete, { Largura = math.min(W - 160, 300), Position = UDim2.new(0.5, 0, 0, Hh - 14), ZIndex = 6 })
	local fermer = new("TextButton", { Name = "Fermer", Text = "", AutoButtonColor = false, BackgroundColor3 = BRANCO, BorderSizePixel = 0,
		Size = UDim2.fromOffset(36, 36), Position = UDim2.new(1, -30, 0, 30), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 8 }, entete)
	M.Canto(fermer, UDim.new(0.5, 0))
	M.Degrade(fermer, seq(RGB(60, 44, 34), RGB(28, 20, 16)), 90)
	M.Contorno(fermer, C.latao, 1.5, 0.05)
	M.Texto(fermer, "X", { Name = "X", Fonte = "forte", Tamanho = 18, ZIndex = 9 })
	new("UIScale", { Name = "ButtonScale" }, fermer)
	local corps = new("Frame", { Name = "Corps", BackgroundTransparency = 1, Size = UDim2.new(1, -24, 1, -(Hh + 12)), Position = UDim2.fromOffset(12, Hh),
		ZIndex = 3 }, fen)
	fen.Parent = gui
	return { Fenetre = fen, Entete = entete, Corps = corps, Titre = titre, Fermer = fermer, WindowScale = escala, HeaderHeight = Hh, Width = W, Height = H }
end

-- Moeda desenhada (círculo de ouro com aro e um losango no meio).
function M.Moeda(pai, p)
	p = p or {}
	local t = p.Tamanho or 28
	local z = p.ZIndex or 6
	local c = new("Frame", { Name = p.Name or "Moeda", BackgroundColor3 = BRANCO, BorderSizePixel = 0, Size = UDim2.fromOffset(t, t),
		Position = p.Position or UDim2.fromScale(0.5, 0.5), AnchorPoint = p.AnchorPoint or Vector2.new(0.5, 0.5), ZIndex = z, LayoutOrder = p.LayoutOrder or 0 }, pai)
	M.Canto(c, UDim.new(0.5, 0))
	M.Degrade(c, seq({ 0, RGB(255, 238, 168) }, { 0.5, RGB(222, 170, 66) }, { 1, RGB(150, 98, 28) }), 45)
	M.Contorno(c, RGB(70, 44, 12), math.max(1, t / 22), 0.05)
	local aro = new("Frame", { Name = "Aro", BackgroundTransparency = 1, Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = z + 1 }, c)
	M.Canto(aro, UDim.new(0.5, 0))
	M.Contorno(aro, RGB(150, 100, 30), math.max(1, t / 26), 0.25)
	local miolo = new("Frame", { Name = "Miolo", BackgroundColor3 = RGB(176, 122, 40), BorderSizePixel = 0, Size = UDim2.fromScale(0.26, 0.26),
		Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, ZIndex = z + 2 }, c)
	local _ = miolo
	return c
end

-- Selo de lacre vermelho (aviso de novidade). Nome "Nouveau" como o selo antigo.
function M.Selo(pai, p)
	p = p or {}
	local t = p.Tamanho or 22
	local s = new("Frame", { Name = p.Name or "Nouveau", BackgroundColor3 = BRANCO, BorderSizePixel = 0, Size = UDim2.fromOffset(t, t),
		Position = p.Position or UDim2.new(1, -4, 0, 4), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = p.ZIndex or 14 }, pai)
	M.Canto(s, UDim.new(0.5, 0))
	M.Degrade(s, seq(RGB(206, 58, 58), RGB(122, 20, 26)), 45)
	M.Contorno(s, RGB(60, 8, 12), 1.2, 0)
	M.Texto(s, "!", { Name = "TextLabel", Fonte = "titulo", Tamanho = math.floor(t * 0.62), Cor = RGB(255, 226, 200), ZIndex = s.ZIndex + 1 })
	new("UIScale", { Name = "Pulse" }, s)
	return s
end

--[[ Cartão de item. p: Name, Size (Vector2), Position, AnchorPoint, Titulo, Raridade ({ nome, cor }), Quantidade, Selecionado,
	Equipado, Botao (padrão true), ZIndex, LayoutOrder. Nomes que o controlador usa: Lisere/Selection, Coche, Nom, Etiqueta. ]]
function M.Slot(pai, p)
	local tamanho = p.Size or Vector2.new(120, 120)
	local z = p.ZIndex or 3
	local cor = p.Raridade and p.Raridade.cor or C.latao
	local b = new(if p.Botao == false then "Frame" else "ImageButton", { Name = p.Name or "Case", BackgroundColor3 = BRANCO, BorderSizePixel = 0,
		Size = UDim2.fromOffset(tamanho.X, tamanho.Y), Position = p.Position or UDim2.new(), AnchorPoint = p.AnchorPoint or Vector2.zero, ZIndex = z,
		LayoutOrder = p.LayoutOrder or 0 })
	if b:IsA("ImageButton") then
		b.AutoButtonColor = false
		b.Image = ""
	end
	M.Canto(b, 6)
	M.Degrade(b, seq(RGB(38, 28, 22), RGB(20, 15, 12)), 90)
	M.Contorno(b, cor, 1, 0.45, Enum.ApplyStrokeMode.Border, "Bord")
	-- Brilho da raridade subindo do pé do cartão.
	local brilho = new("Frame", { Name = "Brilho", BackgroundColor3 = cor, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0.6, 0),
		Position = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(0, 1), ZIndex = z }, b)
	M.Canto(brilho, 6)
	M.Degrade(brilho, seq(cor, cor), 90, NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.72) }))
	new("Frame", { Name = "Faixa", BackgroundColor3 = cor, BorderSizePixel = 0, Size = UDim2.new(1, -12, 0, 2), Position = UDim2.new(0.5, 0, 1, -3),
		AnchorPoint = Vector2.new(0.5, 1), ZIndex = z + 3 }, b)
	local lisere = new("Frame", { Name = "Lisere", BackgroundTransparency = 1, Size = UDim2.new(1, -4, 1, -4), Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = z + 4 }, b)
	M.Canto(lisere, 5)
	local sel = M.Contorno(lisere, C.lataoClaro, 2, 0, Enum.ApplyStrokeMode.Border, "Selection")
	sel.Enabled = p.Selecionado == true
	local pequeno = tamanho.Y < 100
	if p.Raridade then
		local etiqueta = M.Texto(b, M.Maiusculas(p.Raridade.nome), { Name = "Etiqueta", Fonte = "forte", Tamanho = if pequeno then 10 else 11, Cor = cor,
			Size = UDim2.new(1, -12, 0, 14), Position = UDim2.fromOffset(7, 5), AnchorPoint = Vector2.zero, AlignX = Enum.TextXAlignment.Left, ZIndex = z + 5 })
		etiqueta.Visible = p.MostrarRaridade ~= false
	end
	if p.Quantidade then
		M.Texto(b, p.Quantidade, { Name = "Quantite", Fonte = "forte", Tamanho = 13, Size = UDim2.fromOffset(40, 16), Position = UDim2.new(1, -7, 0, 5),
			AnchorPoint = Vector2.new(1, 0), AlignX = Enum.TextXAlignment.Right, ZIndex = z + 5 })
	end
	local nome = M.Texto(b, p.Titulo or "", { Name = "Nom", Fonte = "forte", Tamanho = if pequeno then 11 else 13, Size = UDim2.new(1, -10, 0, 16),
		Position = UDim2.new(0.5, 0, 1, if p.Equipado then -17 else -8), AnchorPoint = Vector2.new(0.5, 1), Truncar = true, ZIndex = z + 5 })
	nome.Visible = (p.Titulo or "") ~= ""
	-- "EQUIPADO" pendurado na borda de baixo, como uma plaquinha.
	local coche = M.Fita(b, "EQUIPADO", { Name = "Coche", Altura = 16, Tamanho = 10, Position = UDim2.new(0.5, 0, 1, 0), AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = z + 6, Cor = C.lataoClaro, Fonte = "forte", Transparencia = 0 })
	coche.Visible = p.Equipado == true
	new("UIScale", { Name = "ButtonScale" }, b)
	b.Parent = pai
	return b
end

-- =====================================================================================================
-- Miniaturas 3D (ícones do menu): modelos de peças e um ViewportFrame com a câmera enquadrando o modelo.
-- =====================================================================================================
local function peca(modelo, nome, tamanho, cf, cor, material, forma, transp)
	local x = Instance.new("Part")
	x.Name = nome
	x.Anchored = true
	x.Size = tamanho
	x.CFrame = cf
	x.Color = cor
	x.Material = material or Enum.Material.SmoothPlastic
	x.Transparency = transp or 0
	if forma then
		x.Shape = forma
	end
	x.Parent = modelo
	return x
end
local MAD, LAT, LATE = RGB(104, 62, 36), RGB(214, 170, 84), RGB(150, 104, 40)
M.Modelos = {}
-- Baú: corpo de madeira, tampa arredondada, cintas e fechadura de latão. cores = { madeira, metal }
function M.Modelos.bau(cores)
	cores = cores or {}
	local madeira, metal = cores.madeira or MAD, cores.metal or LAT
	local m = Instance.new("Model")
	m.Name = "Bau"
	peca(m, "Corpo", Vector3.new(2, 1.1, 1.3), CFrame.new(0, -0.25, 0), madeira, Enum.Material.Wood)
	peca(m, "Tampa", Vector3.new(2, 1.3, 1.3), CFrame.new(0, 0.3, 0), madeira, Enum.Material.Wood, Enum.PartType.Cylinder)
	for _, x in { -0.62, 0.62 } do
		peca(m, "Cinta", Vector3.new(0.14, 1.14, 1.34), CFrame.new(x, -0.25, 0), metal, Enum.Material.Metal)
		peca(m, "CintaTampa", Vector3.new(0.14, 1.36, 1.36), CFrame.new(x, 0.3, 0), metal, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	peca(m, "Fechadura", Vector3.new(0.34, 0.4, 0.08), CFrame.new(0, 0.05, -0.68), metal, Enum.Material.Metal)
	peca(m, "Buraco", Vector3.new(0.06, 0.12, 0.04), CFrame.new(0, 0.02, -0.73), RGB(20, 14, 10))
	for _, x in { -0.98, 0.98 } do
		peca(m, "Canto", Vector3.new(0.12, 0.3, 1.34), CFrame.new(x, -0.68, 0), metal, Enum.Material.Metal)
	end
	return m
end
-- Relógio de bolso: caixa dourada, mostrador, ponteiros e a coroa.
function M.Modelos.relogio()
	local m = Instance.new("Model")
	m.Name = "Relogio"
	local frente = CFrame.Angles(0, math.rad(90), 0)
	peca(m, "Caixa", Vector3.new(0.34, 1.9, 1.9), frente, LAT, Enum.Material.Metal, Enum.PartType.Cylinder)
	peca(m, "Mostrador", Vector3.new(0.36, 1.58, 1.58), frente, RGB(244, 234, 210), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	peca(m, "Aro", Vector3.new(0.38, 1.66, 1.66), frente * CFrame.new(0.01, 0, 0), LATE, Enum.Material.Metal, Enum.PartType.Cylinder, 0.75)
	for i = 0, 11 do
		local a = math.rad(i * 30)
		local r = 0.64
		peca(m, "Marca", Vector3.new(0.05, if i % 3 == 0 then 0.16 else 0.08, 0.04), CFrame.new(math.sin(a) * r, math.cos(a) * r, -0.2) * CFrame.Angles(0, 0, -a),
			RGB(40, 30, 24))
	end
	peca(m, "Hora", Vector3.new(0.07, 0.42, 0.04), CFrame.new(0.08, 0.17, -0.21) * CFrame.Angles(0, 0, math.rad(-35)), RGB(30, 22, 18))
	peca(m, "Minuto", Vector3.new(0.05, 0.6, 0.04), CFrame.new(-0.16, 0.22, -0.22) * CFrame.Angles(0, 0, math.rad(40)), RGB(30, 22, 18))
	peca(m, "Centro", Vector3.new(0.12, 0.12, 0.12), CFrame.new(0, 0, -0.22), LATE, Enum.Material.Metal, Enum.PartType.Ball)
	peca(m, "Coroa", Vector3.new(0.3, 0.24, 0.24), CFrame.new(0, 1.08, 0) * CFrame.Angles(0, 0, math.rad(90)), LAT, Enum.Material.Metal, Enum.PartType.Cylinder)
	peca(m, "Argola", Vector3.new(0.5, 0.5, 0.12), CFrame.new(0, 1.36, 0), LAT, Enum.Material.Metal, Enum.PartType.Ball)
	return m
end
-- Lupa: aro de latão em gomos, vidro azulado e cabo de madeira.
function M.Modelos.lupa()
	local m = Instance.new("Model")
	m.Name = "Lupa"
	local centro = Vector3.new(0.25, 0.3, 0)
	for i = 0, 15 do
		local a = math.rad(i * 22.5)
		peca(m, "Aro", Vector3.new(0.3, 0.16, 0.2), CFrame.new(centro + Vector3.new(math.cos(a) * 0.72, math.sin(a) * 0.72, 0)) * CFrame.Angles(0, 0, a + math.pi / 2),
			LAT, Enum.Material.Metal)
	end
	peca(m, "Vidro", Vector3.new(0.06, 1.36, 1.36), CFrame.new(centro) * CFrame.Angles(0, math.rad(90), 0), RGB(190, 220, 240), Enum.Material.Glass,
		Enum.PartType.Cylinder, 0.45)
	local cabo = CFrame.new(centro + Vector3.new(-0.95, -0.95, 0)) * CFrame.Angles(0, 0, math.rad(45))
	peca(m, "Cabo", Vector3.new(1.1, 0.26, 0.26), cabo, RGB(84, 46, 26), Enum.Material.Wood, Enum.PartType.Cylinder)
	peca(m, "Virola", Vector3.new(0.2, 0.3, 0.3), CFrame.new(centro + Vector3.new(-0.62, -0.62, 0)) * CFrame.Angles(0, 0, math.rad(45)), LAT, Enum.Material.Metal,
		Enum.PartType.Cylinder)
	return m
end
-- Carta lacrada (trocas): envelope de pergaminho, aba e o lacre vermelho.
function M.Modelos.carta()
	local m = Instance.new("Model")
	m.Name = "Carta"
	peca(m, "Envelope", Vector3.new(2, 1.3, 0.06), CFrame.new(), RGB(236, 222, 190))
	for _, lado in { -1, 1 } do
		peca(m, "Dobra", Vector3.new(1.2, 0.04, 0.02), CFrame.new(lado * 0.48, 0.3, -0.04) * CFrame.Angles(0, 0, math.rad(lado * 33)), RGB(170, 150, 116))
	end
	peca(m, "Lacre", Vector3.new(0.1, 0.56, 0.56), CFrame.new(0, -0.02, -0.07) * CFrame.Angles(0, math.rad(90), 0), RGB(150, 24, 32), Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder)
	peca(m, "LacreMeio", Vector3.new(0.12, 0.3, 0.3), CFrame.new(0, -0.02, -0.09) * CFrame.Angles(0, math.rad(90), 0), RGB(120, 16, 24), Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder)
	return m
end
-- Pilha de moedas (diária e preço).
function M.Modelos.moedas(n)
	local m = Instance.new("Model")
	m.Name = "Moedas"
	for i = 0, (n or 4) - 1 do
		peca(m, "Moeda", Vector3.new(0.16, 1, 1), CFrame.new(math.sin(i * 1.7) * 0.06, -0.5 + i * 0.17, math.cos(i * 1.3) * 0.06) * CFrame.Angles(0, 0, math.rad(90)),
			RGB(228, 182, 76), Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	return m
end

-- Raio (ícone das habilidades e da Velocidade): três barras douradas em zigue-zague com a ponta embaixo.
function M.Modelos.raio()
	local m = Instance.new("Model")
	m.Name = "Raio"
	local ouro, claro = RGB(255, 196, 60), RGB(255, 236, 150)
	-- Dois traços paralelos inclinados ligados por um degrau para a direita: o "Z" do raio.
	peca(m, "Cima", Vector3.new(0.52, 1.32, 0.3), CFrame.new(0.15, 0.62, 0) * CFrame.Angles(0, 0, math.rad(-27)), ouro, Enum.Material.Neon)
	peca(m, "Meio", Vector3.new(0.86, 0.34, 0.3), CFrame.new(0.08, 0.04, 0) * CFrame.Angles(0, 0, math.rad(8)), ouro, Enum.Material.Neon)
	peca(m, "Baixo", Vector3.new(0.38, 1.42, 0.3), CFrame.new(-0.02, -0.6, 0) * CFrame.Angles(0, 0, math.rad(-27)), ouro, Enum.Material.Neon)
	peca(m, "Ponta", Vector3.new(0.2, 0.2, 0.3), CFrame.new(-0.33, -1.24, 0) * CFrame.Angles(0, 0, math.rad(45)), claro, Enum.Material.Neon)
	peca(m, "Brilho", Vector3.new(0.12, 0.95, 0.06), CFrame.new(0.08, 0.66, -0.16) * CFrame.Angles(0, 0, math.rad(-27)), claro, Enum.Material.Neon)
	return m
end
-- Olho do Raio-X: branco, íris azul acesa, pupila e raios em volta.
function M.Modelos.olho()
	local m = Instance.new("Model")
	m.Name = "Olho"
	local azul = RGB(90, 200, 255)
	peca(m, "Branco", Vector3.new(1.5, 1.5, 1.5), CFrame.new(), RGB(244, 244, 248), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	local frente = CFrame.Angles(0, math.rad(90), 0)
	peca(m, "Iris", Vector3.new(0.1, 0.82, 0.82), CFrame.new(0, 0, -0.7) * frente, azul, Enum.Material.Neon, Enum.PartType.Cylinder)
	peca(m, "Pupila", Vector3.new(0.12, 0.38, 0.38), CFrame.new(0, 0, -0.75) * frente, RGB(14, 16, 22), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	peca(m, "Reflexo", Vector3.new(0.14, 0.14, 0.14), CFrame.new(0.14, 0.16, -0.8), RGB(255, 255, 255), Enum.Material.Neon, Enum.PartType.Ball)
	for i = 0, 7 do
		local a = math.rad(i * 45)
		peca(m, "Raio", Vector3.new(0.1, 0.42, 0.06), CFrame.new(math.sin(a) * 1.08, math.cos(a) * 1.08, -0.3) * CFrame.Angles(0, 0, -a), azul,
			Enum.Material.Neon)
	end
	return m
end
-- Fantasma: corpo branco meio transparente, barra ondulada, olhos e boca escuros.
function M.Modelos.fantasma()
	local m = Instance.new("Model")
	m.Name = "Fantasma"
	local branco = RGB(222, 232, 255)
	peca(m, "Cabeca", Vector3.new(1.6, 1.6, 1.6), CFrame.new(0, 0.35, 0), branco, Enum.Material.Neon, Enum.PartType.Ball, 0.08)
	peca(m, "Corpo", Vector3.new(1.05, 1.6, 1.6), CFrame.new(0, -0.3, 0) * CFrame.Angles(0, 0, math.rad(90)), branco, Enum.Material.Neon,
		Enum.PartType.Cylinder, 0.08)
	for i = 0, 3 do
		peca(m, "Barra", Vector3.new(0.48, 0.48, 0.48), CFrame.new(-0.6 + i * 0.4, -0.82 + (i % 2) * 0.06, 0), branco, Enum.Material.Neon,
			Enum.PartType.Ball, 0.08)
	end
	for _, x in { -0.3, 0.3 } do
		peca(m, "Olho", Vector3.new(0.26, 0.34, 0.1), CFrame.new(x, 0.5, -0.76), RGB(28, 26, 40), Enum.Material.SmoothPlastic)
	end
	peca(m, "Boca", Vector3.new(0.3, 0.3, 0.3), CFrame.new(0, 0.05, -0.74), RGB(28, 26, 40), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	return m
end
-- Pato de borracha (ícone e o pato da habilidade): corpo e cabeça amarelos, bico laranja, olhos, asas e o rabinho.
-- A frente (bico) olha para -Z.
function M.Modelos.pato()
	local m = Instance.new("Model")
	m.Name = "PatoDeBorracha"
	local amarelo, escuro, laranja = RGB(255, 212, 44), RGB(236, 176, 24), RGB(255, 128, 32)
	local corpo = peca(m, "Corpo", Vector3.new(1.5, 1.5, 1.5), CFrame.new(0, 0, 0.12), amarelo, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	peca(m, "Traseiro", Vector3.new(1.3, 1.3, 1.3), CFrame.new(0, 0.05, 0.5), amarelo, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	peca(m, "Rabo", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 0.45, 1.02), amarelo, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	peca(m, "Cabeca", Vector3.new(1, 1, 1), CFrame.new(0, 0.82, -0.36), amarelo, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	peca(m, "Bico", Vector3.new(0.56, 0.16, 0.46), CFrame.new(0, 0.74, -0.94), laranja, Enum.Material.SmoothPlastic)
	peca(m, "BicoBaixo", Vector3.new(0.46, 0.1, 0.36), CFrame.new(0, 0.64, -0.9), RGB(230, 104, 24), Enum.Material.SmoothPlastic)
	for _, x in { -0.25, 0.25 } do
		peca(m, "Olho", Vector3.new(0.17, 0.17, 0.17), CFrame.new(x, 0.97, -0.77), RGB(18, 16, 14), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		peca(m, "Brilho", Vector3.new(0.06, 0.06, 0.06), CFrame.new(x + 0.03, 1.01, -0.85), RGB(255, 255, 255), Enum.Material.Neon, Enum.PartType.Ball)
		peca(m, "Asa", Vector3.new(0.62, 0.62, 0.62), CFrame.new(x * 2.85, 0.05, 0.2), escuro, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	end
	m.PrimaryPart = corpo
	return m
end
-- O mesmo pato para ícone (miniatura): o amarelo aceso, porque a luz da miniatura deixa o amarelo cor de oliva.
function M.Modelos.patoIcone()
	local m = M.Modelos.pato()
	for _, x in m:GetDescendants() do
		if x:IsA("BasePart") and (x.Name == "Corpo" or x.Name == "Traseiro" or x.Name == "Rabo" or x.Name == "Cabeca" or x.Name == "Asa") then
			x.Material = Enum.Material.Neon
			x.Color = if x.Name == "Asa" then RGB(246, 190, 30) else RGB(255, 214, 50)
		end
	end
	return m
end

-- Gira o modelo (3/4) e enquadra a câmera. Devolve o ViewportFrame.
function M.Miniatura(pai, modelo, p)
	p = p or {}
	local vp = new("ViewportFrame", { Name = p.Name or "Miniatura", BackgroundTransparency = 1, Size = p.Size or UDim2.fromOffset(40, 40),
		Position = p.Position or UDim2.fromScale(0.5, 0.5), AnchorPoint = p.AnchorPoint or Vector2.new(0.5, 0.5), ZIndex = p.ZIndex or 7,
		Ambient = RGB(150, 132, 112), LightColor = RGB(255, 236, 206), LightDirection = Vector3.new(-0.5, -1, -0.7) }, pai)
	local giro = p.Giro or (CFrame.Angles(math.rad(-14), math.rad(-28), 0))
	local raio = 0
	for _, x in modelo:GetDescendants() do
		if x:IsA("BasePart") then
			x.CFrame = giro * x.CFrame
			raio = math.max(raio, x.CFrame.Position.Magnitude + x.Size.Magnitude / 2)
		end
	end
	modelo.Parent = vp
	local fov = 30
	local distancia = raio / math.sin(math.rad(fov / 2)) * (p.Folga or 0.9)
	local camera = new("Camera", { Name = "Camera", FieldOfView = fov, CFrame = CFrame.lookAt(Vector3.new(0, 0, -distancia), Vector3.zero) }, vp)
	vp.CurrentCamera = camera
	return vp
end

return M
