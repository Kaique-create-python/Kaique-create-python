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
local UI = carregar("src/shared/MansaoUI/Mansao.luau")
local Itens = carregar("src/shared/Itens.luau")
local Modelos = carregar("src/shared/Modelos.luau")
local Config = carregar("src/shared/LobbyConfig.luau")
local Telas = carregar("src/client/Telas.luau")
Telas.preparar(UI)

local Exportador = luau.load(fs.readFile("tools/ui_preview/exportador.luau"), { debugName = "exportador" })()(roblox)
local exportar, imagens = Exportador.exportar, Exportador.imagens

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
	dados.itemMenu = Modelos.criar(Itens.POR_ID.faca_lua)
	Telas.hud(UI, gui, dados)
end
for _, tela in { { "celular", 844, 390 }, { "pc", 1280, 720 } } do
	local sufixo, w, h = tela[1], tela[2], tela[3]
	cena("hud_" .. sufixo, w, h, false, function(gui)
		hud(gui, { voto = 'Seu voto: <font color="#F2D58F">Mansão Sombria</font>', obby = 'Obby <font color="#F2D58F">0:42</font>   etapa 5/12' })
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
		Telas.trocas(UI, Modelos, gui, Itens, { visivel = true, outro = "Júlia", minha = { { id = "faca_prata" }, { id = "arma_duelo" } },
			dele = { { id = "arma_rubi" }, { id = "faca_corvo" }, { id = "faca_navalha", n = 2 } }, prontoOutro = true, inventario = exemplo })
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
		local f = Telas.faixa(UI, gui, "Segredo encontrado!", 'Passagem da estante  <font color="#F2D58F">+100 moedas</font>', "lupa")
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
