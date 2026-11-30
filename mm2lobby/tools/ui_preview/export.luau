-- Prévia da interface sem o Studio: monta as telas com o kit de verdade (StudUI + Telas) no Lune e grava cada cena
-- como JSON (árvore de GuiObjects com UDim2, degradês, contornos, textos, imagens e as peças dos ViewportFrames).
-- O desenho fica com tools/ui_preview/page.html (Chromium). Uso: lune run tools/ui_preview/export.luau <saída>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local saida = process.args[1] or "ui_preview_out"
local Instance, Color3, Vector2, Vector3, UDim2, Enum = roblox.Instance, roblox.Color3, roblox.Vector2, roblox.Vector3, roblox.UDim2, roblox.Enum
local env = {
	Instance = roblox.Instance, Color3 = roblox.Color3, ColorSequence = roblox.ColorSequence, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
	NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, NumberRange = roblox.NumberRange,
	UDim = roblox.UDim, UDim2 = roblox.UDim2, Vector2 = roblox.Vector2, Vector3 = roblox.Vector3, CFrame = roblox.CFrame,
	Enum = roblox.Enum, Font = roblox.Font, Rect = roblox.Rect,
}
local function carregar(caminho: string)
	return luau.load(fs.readFile(caminho), { debugName = caminho, environment = env })()
end
local UI = carregar("src/shared/StudUI/StudUI.luau")
local Itens = carregar("src/shared/Itens.luau")
local Modelos = carregar("src/shared/Modelos.luau")
local Config = carregar("src/shared/LobbyConfig.luau")
local Telas = carregar("src/client/Telas.luau")
Telas.preparar(UI)

local function prop(node, key: string, default)
	local ok, value = pcall(function()
		return node[key]
	end)
	if ok and value ~= nil then
		return value
	end
	return default
end
local function c3(c)
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end
local function u2(u)
	return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset }
end
local function corSeq(cs)
	local out = {}
	for _, k in cs.Keypoints do
		table.insert(out, { k.Time, c3(k.Value) })
	end
	return out
end
local function numSeq(ns)
	local out = {}
	for _, k in ns.Keypoints do
		table.insert(out, { k.Time, k.Value })
	end
	return out
end
local function fonte(f)
	local familia = string.match(f.Family, "families/([%w]+)%.json") or "Montserrat"
	return { familia, f.Weight.Value, f.Style.Name }
end

local imagens = {}
local function exportar(node)
	local d = { class = node.ClassName, name = node.Name, children = {}, strokes = {} }
	if node:IsA("GuiObject") then
		d.size = u2(prop(node, "Size", UDim2.new()))
		d.pos = u2(prop(node, "Position", UDim2.new()))
		local ap = prop(node, "AnchorPoint", Vector2.zero)
		d.anchor = { ap.X, ap.Y }
		d.rot = prop(node, "Rotation", 0)
		d.z = prop(node, "ZIndex", 1)
		d.visible = prop(node, "Visible", true)
		d.order = prop(node, "LayoutOrder", 0)
		d.bg = c3(prop(node, "BackgroundColor3", Color3.new(1, 1, 1)))
		d.bgT = prop(node, "BackgroundTransparency", 0)
		d.clip = prop(node, "ClipsDescendants", false) or node:IsA("ScrollingFrame") or node:IsA("CanvasGroup")
		local auto = prop(node, "AutomaticSize", Enum.AutomaticSize.None)
		d.autoX = auto == Enum.AutomaticSize.X or auto == Enum.AutomaticSize.XY
		if node:IsA("TextLabel") or node:IsA("TextButton") then
			d.text = {
				value = prop(node, "Text", ""), size = prop(node, "TextSize", 14), scaled = prop(node, "TextScaled", false),
				color = c3(prop(node, "TextColor3", Color3.new(0, 0, 0))), transp = prop(node, "TextTransparency", 0),
				font = fonte(prop(node, "FontFace", roblox.Font.new("rbxasset://fonts/families/Montserrat.json"))),
				alignX = prop(node, "TextXAlignment", Enum.TextXAlignment.Center).Name, alignY = prop(node, "TextYAlignment", Enum.TextYAlignment.Center).Name,
				rich = prop(node, "RichText", false), wrapped = prop(node, "TextWrapped", false),
			}
		elseif node:IsA("ImageLabel") or node:IsA("ImageButton") then
			local image = prop(node, "Image", "")
			local numero = tonumber(string.match(image, "(%d+)"))
			if numero then
				imagens[numero] = true
			end
			d.image = { id = numero, color = c3(prop(node, "ImageColor3", Color3.new(1, 1, 1))), transp = prop(node, "ImageTransparency", 0),
				scale = prop(node, "ScaleType", Enum.ScaleType.Stretch).Name, tile = u2(prop(node, "TileSize", UDim2.fromScale(1, 1))) }
		elseif node:IsA("CanvasGroup") then
			d.group = { transp = prop(node, "GroupTransparency", 0) }
		elseif node:IsA("ViewportFrame") then
			-- O Lune não guarda a referência CurrentCamera; a câmera é a filha "Camera" da vitrine (no jogo, a mesma).
			local camera = prop(node, "CurrentCamera", nil) or node:FindFirstChildOfClass("Camera")
			local partes = {}
			for _, parte in node:GetDescendants() do
				if parte:IsA("BasePart") and prop(parte, "Transparency", 0) < 1 then
					local forma = if parte:IsA("Part") then prop(parte, "Shape", Enum.PartType.Block).Name else "Block"
					table.insert(partes, { shape = forma, size = { parte.Size.X, parte.Size.Y, parte.Size.Z }, cf = { parte.CFrame:GetComponents() },
						color = c3(parte.Color), material = parte.Material.Name, transp = prop(parte, "Transparency", 0),
						prisma = parte:GetAttribute("Prisma") == true })
				end
			end
			d.viewport = { ambient = c3(prop(node, "Ambient", Color3.fromRGB(200, 200, 200))), light = c3(prop(node, "LightColor", Color3.new(1, 1, 1))),
				dir = { node.LightDirection.X, node.LightDirection.Y, node.LightDirection.Z },
				camera = camera and { cf = { camera.CFrame:GetComponents() }, fov = camera.FieldOfView } or nil, parts = partes }
		end
	end
	for _, child in node:GetChildren() do
		local classe = child.ClassName
		if classe == "UICorner" then
			d.corner = { child.CornerRadius.Scale, child.CornerRadius.Offset }
		elseif classe == "UIStroke" then
			if prop(child, "Enabled", true) then
				local cor = c3(child.Color)
				local grad = child:FindFirstChildOfClass("UIGradient")
				if grad then
					cor = c3(grad.Color.Keypoints[1].Value)
				end
				table.insert(d.strokes, { color = cor, thickness = child.Thickness, transp = child.Transparency, mode = child.ApplyStrokeMode.Name })
			end
		elseif classe == "UIGradient" then
			if prop(child, "Enabled", true) then
				d.gradient = { color = corSeq(child.Color), transp = numSeq(child.Transparency), rot = child.Rotation,
					offset = { child.Offset.X, child.Offset.Y } }
			end
		elseif classe == "UIScale" then
			d.scale = child.Scale
		elseif classe == "UIPadding" then
			d.padding = { child.PaddingLeft.Scale, child.PaddingLeft.Offset, child.PaddingRight.Scale, child.PaddingRight.Offset,
				child.PaddingTop.Scale, child.PaddingTop.Offset, child.PaddingBottom.Scale, child.PaddingBottom.Offset }
		elseif classe == "UIListLayout" then
			d.layout = { kind = "list", dir = child.FillDirection.Name, pad = { child.Padding.Scale, child.Padding.Offset },
				h = child.HorizontalAlignment.Name, v = child.VerticalAlignment.Name }
		elseif classe == "UIGridLayout" then
			d.layout = { kind = "grid", cell = u2(child.CellSize), gap = u2(child.CellPadding) }
		elseif classe == "UITextSizeConstraint" then
			d.textMax, d.textMin = child.MaxTextSize, child.MinTextSize
		elseif child:IsA("GuiObject") then
			table.insert(d.children, exportar(child))
		end
	end
	return d
end

-- Escala de janela do kit: min(largura/1050, altura/620) entre 0,52 e 1,18; o alto do HUD fica a 0,8 disso.
local function escalar(gui, w: number, h: number)
	local k = math.clamp(math.min(w / 1050, h / 620), 0.52, 1.18)
	for _, item in gui:GetDescendants() do
		if item:IsA("UIScale") and item.Name == "WindowScale" then
			local base = item:GetAttribute("Base") or item.Scale
			item:SetAttribute("Base", base)
			item.Scale = base * k
		end
	end
end

local exemplo = {
	{ id = "faca_lua", n = 1, equipado = true }, { id = "arma_rubi", n = 1 }, { id = "faca_prisma", n = 1 }, { id = "faca_prata", n = 2 },
	{ id = "arma_ouro", n = 1, equipado = true }, { id = "faca_navalha", n = 3 }, { id = "arma_duelo", n = 1 }, { id = "faca_corvo", n = 1 },
}
local cenas = {}
local function cena(nome: string, w: number, h: number, janela: boolean, montar)
	local gui = Instance.new("ScreenGui")
	gui.Name = nome
	montar(gui)
	escalar(gui, w, h)
	local raiz = exportar(gui)
	table.insert(cenas, { nome = nome, w = w, h = h, janela = janela, root = raiz })
end
local function hud(gui, extra)
	local dados = { moedas = "1.250", diariaPronta = true }
	for k, v in extra or {} do
		dados[k] = v
	end
	Telas.hud(UI, gui, dados)
end
for _, tela in { { "celular", 844, 390 }, { "pc", 1280, 720 } } do
	local sufixo, w, h = tela[1], tela[2], tela[3]
	cena("hud_" .. sufixo, w, h, false, function(gui)
		hud(gui, { voto = 'Seu voto: <font color="#FFD23F">Mansão Sombria</font>', obby = 'Obby <font color="#FFD23F">0:42</font>   etapa 5/12' })
	end)
	cena("baus_" .. sufixo, w, h, true, function(gui)
		hud(gui)
		Telas.baus(UI, gui, Itens, { visivel = true, moedas = "1.250" })
	end)
	cena("itens_" .. sufixo, w, h, true, function(gui)
		hud(gui)
		Telas.inventario(UI, Modelos, gui, Itens, { visivel = true, itens = exemplo })
	end)
	cena("diaria_" .. sufixo, w, h, true, function(gui)
		hud(gui)
		Telas.diaria(UI, gui, Config, { visivel = true, dia = 3, pronto = true })
	end)
	cena("trocas_" .. sufixo, w, h, true, function(gui)
		Telas.trocas(UI, Modelos, gui, Itens, { visivel = true, outro = "Júlia", minha = { "faca_prata", "arma_duelo" },
			dele = { "arma_rubi", "faca_corvo", "faca_navalha" }, prontoOutro = true, inventario = exemplo })
	end)
	cena("segredos_" .. sufixo, w, h, true, function(gui)
		Telas.segredos(UI, gui, Config, { visivel = true, achados = { estante = true } })
	end)
	cena("roleta_" .. sufixo, w, h, true, function(gui)
		local plano = {}
		for i = 1, 9 do
			plano[i] = exemplo[(i * 3) % #exemplo + 1].id
		end
		Telas.roleta(UI, Modelos, gui, Itens, plano, "Baú Lendário")
	end)
	cena("faixa_" .. sufixo, w, h, false, function(gui)
		hud(gui)
		local f = Telas.faixa(UI, gui, "Segredo encontrado!", 'Passagem da estante  <font color="#FFD23F">+100 moedas</font>', Telas.ICONES.pergaminho)
		f.Visible = true
	end)
	cena("revelacao_" .. sufixo, w, h, true, function(gui)
		hud(gui)
		Telas.revelacao(UI, Modelos, gui, Itens, { item = "faca_lua", denovo = "De novo  1.200" })
	end)
end

fs.writeDir(saida)
for _, c in cenas do
	fs.writeFile(saida .. "/" .. c.nome .. ".json", serde.encode("json", c))
end
local lista = {}
for numero in imagens do
	table.insert(lista, numero)
end
table.sort(lista)
fs.writeFile(saida .. "/imagens.json", serde.encode("json", lista))
print(string.format("%d cenas, %d imagens", #cenas, #lista))
