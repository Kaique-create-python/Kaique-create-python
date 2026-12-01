--!nonstrict
-- Roda o cliente do lobby (src/client/LobbyUI.client.luau) no simulador: chegam os avisos do servidor, os botões são
-- tocados e confere-se o que o cliente pede de volta. Uso (da pasta mm2lobby):
--   lune run tools/sim/cliente_test.luau                 -> só os testes
--   lune run tools/sim/cliente_test.luau --fotos <pasta> -> também grava as cenas (render com tools/ui_preview/render.cjs)
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mundo = require("./mundo")
local Exportador = require("../ui_preview/exportador")(roblox)

local Vector3, CFrame, Vector2, Enum = roblox.Vector3, roblox.CFrame, roblox.Vector2, roblox.Enum
local novo = Mundo.novo
local jogo = Mundo.jogo
local Players = jogo:GetService("Players")
local RS = jogo:GetService("ReplicatedStorage")
local pastaFotos = if process.args[1] == "--fotos" then process.args[2] else nil
math.randomseed(7)

-- =====================================================================================================
-- Montagem: as mesmas pastas que tools/build_place.luau cria no lugar.
-- =====================================================================================================
local function pasta(pai, nome)
	local f = novo("Folder", pai)
	f.Name = nome
	return f
end
local shared = pasta(RS, "Shared")
local pastaUI = pasta(shared, "StudUI")
Mundo.modulo(pastaUI, "StudMotion", "src/shared/StudUI/StudMotion.luau")
Mundo.modulo(pasta(shared, "MansaoUI"), "Mansao", "src/shared/MansaoUI/Mansao.luau")
local config = pasta(shared, "Config")
Mundo.modulo(config, "LobbyConfig", "src/shared/LobbyConfig.luau")
Mundo.modulo(config, "Itens", "src/shared/Itens.luau")
local modulos = pasta(shared, "Modules")
Mundo.modulo(modulos, "Modelos", "src/shared/Modelos.luau")
Mundo.modulo(modulos, "Poses", "src/shared/Poses.luau")

local remotos = pasta(RS, "LobbyRemotos")
local acao = novo("RemoteEvent", remotos)
acao.Name = "Acao"
local aviso = novo("RemoteEvent", remotos)
aviso.Name = "Aviso"
remotos:SetAttribute("Fase", "intermissao")
remotos:SetAttribute("FaseFim", Mundo.EPOCA + 25)
remotos:SetAttribute("Votos", "0,0,0")
remotos:SetAttribute("Mapa", "")
remotos:SetAttribute("Jogadores", 2)

local function jogador(nome: string, exibido: string, id: number)
	local p = novo("Player")
	p.Name = nome
	local d = Mundo.interno(p)
	d.props.DisplayName, d.props.UserId = exibido, id
	p.Parent = Players
	return p
end
local eu = jogador("kaique_dev", "Kaique", 111)
Players.LocalPlayer = eu
local playerGui = novo("PlayerGui", eu)
playerGui.Name = "PlayerGui"
local playerScripts = novo("PlayerScripts", eu)
playerScripts.Name = "PlayerScripts"

-- Personagem R15 simples (o bastante para a tirolesa).
local personagem = novo("Model", Mundo.workspace)
personagem.Name = "Kaique"
local raiz = novo("Part", personagem)
raiz.Name = "HumanoidRootPart"
raiz.CFrame = CFrame.new(0, 3, 0)
personagem.PrimaryPart = raiz
local humanoide = novo("Humanoid", personagem)
local tronco = novo("Part", personagem)
tronco.Name = "UpperTorso"
tronco.CFrame = CFrame.new(0, 3.7, 0)
local ombros = {}
for _, lado in { "Right", "Left" } do
	local braco = novo("Part", personagem)
	braco.Name = lado .. "UpperArm"
	local ombro = novo("Motor6D", braco)
	ombro.Name = lado .. "Shoulder"
	ombro.Part0, ombro.Part1 = tronco, braco
	ombro.C0 = CFrame.new(if lado == "Right" then 1 else -1, 0.5, 0)
	table.insert(ombros, ombro)
end
eu.Character = personagem

-- =====================================================================================================
-- Ajudantes
-- =====================================================================================================
local falhas = {}
local function confere(ok: any, texto: string)
	if ok then
		print("  ok  " .. texto)
	else
		print("FALHOU " .. texto)
		table.insert(falhas, texto)
	end
end
local function ultimo(nome: string)
	for i = #Mundo.pedidos, 1, -1 do
		local p = Mundo.pedidos[i]
		if p.args[1] == nome then
			return p.args, i
		end
	end
	return nil
end
local function pediu(nome: string, ...)
	local args = ultimo(nome)
	if not args then
		return false
	end
	local esperado = table.pack(...)
	for i = 1, esperado.n do
		if args[i + 1] ~= esperado[i] then
			return false
		end
	end
	return true
end
local function avisar(tipo: string, dados)
	aviso.OnClientEvent:Fire(tipo, dados)
end
local function gui(nome: string)
	return playerGui:FindFirstChild(nome)
end
local function achar(raizBusca, caminho: string)
	local r = Mundo.achar(raizBusca, caminho)
	assert(r, "não achei " .. caminho)
	return r
end
local function texto(rotulo): string
	return if rotulo then rotulo.Text else ""
end
local function janelaAberta(nome: string): boolean
	local g = gui(nome)
	local f = g and g:FindFirstChild("Fenetre")
	return f ~= nil and f.Visible
end

local cenas = {}
local function foto(nome: string)
	if not pastaFotos then
		return
	end
	local vp = Mundo.camera.ViewportSize
	local raizCena = { class = "Frame", name = "Tela", children = {}, strokes = {} }
	local guis = {}
	for _, g in playerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			table.insert(guis, g)
		end
	end
	table.sort(guis, function(a, b)
		return a.DisplayOrder < b.DisplayOrder
	end)
	for _, g in guis do
		local n = Exportador.exportar(g)
		n.size, n.pos, n.anchor, n.rot, n.z, n.visible, n.order = { 1, 0, 1, 0 }, { 0, 0, 0, 0 }, { 0, 0 }, 0, g.DisplayOrder, true, 0
		n.bg, n.bgT, n.clip = { 0, 0, 0 }, 1, false
		table.insert(raizCena.children, n)
	end
	local blur = jogo:GetService("Lighting"):FindFirstChild("Flou_Menu")
	table.insert(cenas, { nome = nome, w = vp.X, h = vp.Y, janela = blur ~= nil and blur.Size > 1, root = raizCena })
end

-- =====================================================================================================
-- Roteiro
-- =====================================================================================================
print("== abre o cliente")
Mundo.tela(844, 390)
Mundo.rodar("LocalScript", playerScripts, "LobbyUI", "src/client/LobbyUI.client.luau", { Telas = "src/client/Telas.luau" })
Mundo.avancar(0.5)
confere(pediu("sincronizar"), "pede o estado ao servidor quando abre")
for _, nome in { "LobbyHUD", "LobbyAvisos", "MenuBaus", "MenuItens", "MenuDiaria", "MenuSegredos", "MenuJogadores", "MenuTroca", "LobbyRoleta",
	"MenuHabilidades" } do
	confere(gui(nome) ~= nil, "tela " .. nome .. " criada")
end
local hud = gui("LobbyHUD")

print("== estado do jogador")
local inventario = { faca_lua = 1, arma_rubi = 1, faca_prisma = 1, faca_prata = 2, arma_ouro = 1, faca_navalha = 3, arma_duelo = 1, faca_corvo = 1 }
local function estado(extra)
	local e = {
		moedas = 1250, inventario = table.clone(inventario), equipado = { faca = "faca_lua", arma = "arma_ouro" }, segredos = { estante = true },
		obby = { melhor = 0, premioEm = 0 }, diaria = { em = Mundo.EPOCA - 21 * 3600, sequencia = 2 }, stats = {},
	}
	for k, v in extra or {} do
		e[k] = v
	end
	avisar("estado", e)
end
estado()
Mundo.avancar(1)
confere(texto(achar(hud, "HudArgent/Moedas/Valor")) == "1.250", "moedas no HUD: 1.250")
confere(achar(hud, "MenuGauche/Diaria/Nouveau").Visible, "selo da diária aparece (passaram 21 h)")
confere(string.find(texto(achar(hud, "BarraHaut/Status/Texte")), "Intermissão", 1, true), "status mostra a intermissão")
foto("sim_hud")

print("== loja de baús")
Mundo.clicar(achar(hud, "MenuGauche/Baus"))
Mundo.avancar(0.6)
confere(janelaAberta("MenuBaus"), "loja abriu")
confere(hud.Enabled == false, "HUD some enquanto o menu está aberto")
local loja = gui("MenuBaus")
confere(string.find(texto(achar(loja, "Fenetre/Entete/Saldo/Texte")), "1.250", 1, true), "saldo na loja: 1.250")
foto("sim_loja")
local antes = #Mundo.pedidos
Mundo.clicar(achar(loja, "Fenetre/Corps/Liste/Carte_prisma/Abrir"))
Mundo.avancar(0.2)
confere(#Mundo.pedidos == antes, "sem moedas para o Baú Prisma: não pede nada ao servidor")
Mundo.clicar(achar(loja, "Fenetre/Corps/Liste/Carte_lendario/Abrir"))
confere(pediu("abrirBau", "lendario"), "pede para abrir o Baú Lendário")

print("== roleta e revelação")
avisar("bau", { bau = "lendario", item = "faca_prisma", quantidade = 2 })
inventario.faca_prisma = 2
estado({ moedas = 50 })
Mundo.avancar(2.2)
confere(not janelaAberta("MenuBaus"), "loja fecha quando a roleta começa")
confere(gui("LobbyRoleta"):FindFirstChild("Roleta") ~= nil, "roleta girando")
foto("sim_roleta")
Mundo.avancar(5)
local roleta = gui("LobbyRoleta")
confere(roleta:FindFirstChild("Recompense") ~= nil, "revelação do item aparece")
foto("sim_revelacao")
Mundo.clicar(achar(roleta, "Recompense/Equipar"))
confere(pediu("equipar", "faca_prisma"), "Equipar pede o item ganho")
Mundo.avancar(0.5)
confere(roleta:FindFirstChild("Recompense") == nil, "revelação fecha")
confere(hud.Enabled, "HUD volta")

print("== inventário")
estado({ moedas = 50, equipado = { faca = "faca_prisma", arma = "arma_ouro" } })
Mundo.clicar(achar(hud, "MenuGauche/Inventario"))
Mundo.avancar(0.6)
local itens = gui("MenuItens")
confere(janelaAberta("MenuItens"), "inventário abriu")
local grade = achar(itens, "Fenetre/Corps/Liste")
local primeiro
for _, slot in grade:GetChildren() do
	if slot:IsA("GuiObject") and (not primeiro or slot.LayoutOrder < primeiro.LayoutOrder) then
		primeiro = slot
	end
end
confere(primeiro and primeiro.Name == "Case_faca_prisma", "item equipado vem primeiro")
foto("sim_itens")
Mundo.clicar(achar(grade, "Case_arma_rubi"))
confere(pediu("equipar", "arma_rubi"), "tocar num item pede para equipar")
Mundo.clicar(achar(itens, "Fenetre/Onglets/Facas"))
Mundo.avancar(0.3)
local soFacas = true
for _, slot in grade:GetChildren() do
	if slot:IsA("GuiObject") and string.find(slot.Name, "arma_", 1, true) then
		soFacas = false
	end
end
confere(soFacas, "aba Facas só mostra facas")
Mundo.clicar(achar(itens, "Fenetre/Entete/Fermer"))
Mundo.avancar(0.5)
confere(not janelaAberta("MenuItens"), "X fecha o inventário")

print("== pedido de troca e troca")
jogador("julia_detetive", "Júlia", 222)
Mundo.clicar(achar(hud, "MenuGauche/Trocas"))
Mundo.avancar(0.6)
local jog = gui("MenuJogadores")
confere(achar(jog, "Fenetre/Corps/Liste"):FindFirstChild("Joueur_222") ~= nil, "lista mostra a Júlia")
foto("sim_jogadores")
Mundo.clicar(achar(jog, "Fenetre/Corps/Liste/Joueur_222/Pedir"))
confere(pediu("trocaPedir", 222), "Trocar pede troca com a Júlia")
Mundo.clicar(achar(jog, "Fenetre/Entete/Fermer"))
Mundo.avancar(0.5)
avisar("trocaPedido", { nome = "Júlia", userId = 222 })
Mundo.avancar(0.5)
local avisos = gui("LobbyAvisos")
confere(avisos:FindFirstChild("PedidoTroca") ~= nil, "pedido de troca aparece")
foto("sim_pedido")
Mundo.clicar(achar(avisos, "PedidoTroca/Aceitar"))
confere(pediu("trocaResponder", 222, true), "Aceitar responde sim")
local function troca(voce, outro, fase, confirmarEm)
	avisar("troca", { id = "T1", fase = fase or "montando", confirmarEm = confirmarEm or 0, voce = voce,
		outro = { nome = "Júlia", userId = 222, itens = outro.itens, pronto = outro.pronto, confirmou = outro.confirmou } })
end
troca({ itens = {}, pronto = false, confirmou = false }, { itens = { arma_violeta = 1, faca_ouro = 1 }, pronto = false, confirmou = false })
Mundo.avancar(0.6)
local janelaTroca = gui("MenuTroca")
confere(janelaAberta("MenuTroca"), "janela da troca abriu")
confere(string.find(texto(achar(janelaTroca, "Fenetre/Entete/Titre")), "Júlia", 1, true), "título com o nome da Júlia")
Mundo.clicar(achar(janelaTroca, "Fenetre/Corps/Inventario/Lista/Case_faca_prata"))
confere(pediu("trocaItem", "T1", "faca_prata", 1), "tocar no inventário oferece o item")
troca({ itens = { faca_prata = 1 }, pronto = true, confirmou = false }, { itens = { arma_violeta = 1, faca_ouro = 1 }, pronto = true, confirmou = false },
	"contando", Mundo.EPOCA + Mundo.tempo() + 3)
Mundo.avancar(0.5)
confere(string.find(texto(achar(janelaTroca, "Fenetre/Corps/Confirmar/Texte")), "Confirmar (3)", 1, true), "Confirmar conta 3 segundos")
foto("sim_troca")
Mundo.clicar(achar(janelaTroca, "Fenetre/Corps/Voce/Grade/Case_faca_prata"))
confere(pediu("trocaItem", "T1", "faca_prata", -1), "tocar no item oferecido tira da troca")
Mundo.avancar(3)
Mundo.clicar(achar(janelaTroca, "Fenetre/Corps/Confirmar"))
confere(pediu("trocaConfirmar", "T1"), "Confirmar depois da contagem")
avisar("trocaFim", { ok = true, motivo = "Troca feita!" })
Mundo.avancar(0.7)
confere(not janelaAberta("MenuTroca"), "janela da troca fecha no fim")
confere(not pediu("trocaCancelar", "T1"), "fim da troca não manda cancelar")
foto("sim_troca_feita")
Mundo.avancar(3.5)

print("== cancelar troca pelo X")
troca({ itens = {}, pronto = false, confirmou = false }, { itens = {}, pronto = false, confirmou = false })
avisar("troca", { id = "T2", fase = "montando", confirmarEm = 0, voce = { itens = {}, pronto = false, confirmou = false },
	outro = { nome = "Júlia", userId = 222, itens = {}, pronto = false, confirmou = false } })
Mundo.avancar(0.6)
Mundo.clicar(achar(janelaTroca, "Fenetre/Entete/Fermer"))
Mundo.avancar(0.5)
confere(pediu("trocaCancelar", "T2"), "X da troca cancela no servidor")

print("== diária")
Mundo.clicar(achar(hud, "MenuGauche/Diaria"))
Mundo.avancar(0.6)
local diaria = gui("MenuDiaria")
confere(janelaAberta("MenuDiaria"), "diária abriu")
confere(texto(achar(diaria, "Fenetre/Corps/Jour3/Bouton/Texte")) == "Resgatar", "dia 3 pronto para resgatar")
confere(texto(achar(diaria, "Fenetre/Corps/Jour1/Bouton/Texte")) == "Resgatado", "dia 1 já resgatado")
foto("sim_diaria")
Mundo.clicar(achar(diaria, "Fenetre/Corps/Jour3/Bouton"))
confere(pediu("diaria"), "Resgatar pede a recompensa")
avisar("moedas", { quantia = 140, motivo = "Recompensa diária, dia 3" })
estado({ moedas = 190, diaria = { em = Mundo.EPOCA + Mundo.tempo(), sequencia = 3 } })
Mundo.avancar(0.8)
confere(not janelaAberta("MenuDiaria"), "diária fecha depois de pegar")
confere(not achar(hud, "MenuGauche/Diaria/Nouveau").Visible, "selo da diária some")
foto("sim_diaria_ganha")
Mundo.avancar(3.5)

print("== segredos")
avisar("segredo", { id = "campanario", nome = "Mirante do campanário", premio = 100 })
estado({ moedas = 290, segredos = { estante = true, campanario = true } })
Mundo.avancar(0.6)
foto("sim_segredo")
Mundo.avancar(3.5)
Mundo.clicar(achar(hud, "MenuGauche/Segredos"))
Mundo.avancar(0.6)
local seg = gui("MenuSegredos")
confere(string.find(texto(achar(seg, "Fenetre/Entete/Contagem/Texte")), "2 de 3", 1, true), "segredos: 2 de 3")
foto("sim_segredos")
Mundo.clicar(achar(seg, "Fenetre/Entete/Fermer"))
Mundo.avancar(0.5)

print("== habilidades")
Mundo.clicar(achar(hud, "MenuGauche/Habilidades"))
Mundo.avancar(0.6)
local habGui = gui("MenuHabilidades")
local function botaoHabilidade(id: string)
	return achar(habGui, "Fenetre/Corps/Liste/Carte_" .. id .. "/Acao")
end
confere(habGui and achar(habGui, "Fenetre").Visible, "o menu abre a aba Habilidades")
for _, id in { "velocidade", "raiox", "fantasma", "pato" } do
	confere(Mundo.achar(habGui, "Fenetre/Corps/Liste/Carte_" .. id) ~= nil, "aba mostra a habilidade " .. id)
end
avisar("habilidades", { possui = { velocidade = true }, equipada = "velocidade", adm = false })
Mundo.avancar(0.2)
confere(texto(achar(botaoHabilidade("velocidade"), "Texte")) == "Equipada", "a equipada aparece como Equipada")
confere(texto(achar(botaoHabilidade("pato"), "Texte")) == "900", "a que não tem mostra o preço")
table.clear(Mundo.pedidos)
Mundo.clicar(botaoHabilidade("pato"))
Mundo.avancar(0.1)
confere(pediu("habilidadeComprar", "pato"), "o botão de preço compra")
avisar("habilidades", { possui = { velocidade = true, pato = true }, equipada = "velocidade", adm = false })
Mundo.avancar(0.2)
confere(texto(achar(botaoHabilidade("pato"), "Texte")) == "Equipar", "depois de comprar vira Equipar")
table.clear(Mundo.pedidos)
Mundo.clicar(botaoHabilidade("pato"))
Mundo.avancar(0.1)
confere(pediu("habilidadeEquipar", "pato"), "o botão de equipar equipa")
-- ADM: tudo liberado.
avisar("habilidades", { possui = { velocidade = true, raiox = true, fantasma = true, pato = true }, equipada = "pato", adm = true })
Mundo.avancar(0.2)
confere(texto(achar(botaoHabilidade("fantasma"), "Texte")) == "Equipar" and texto(achar(botaoHabilidade("pato"), "Texte")) == "Equipada",
	"para o ADM tudo vem liberado")
foto("sim_habilidades")
Mundo.clicar(achar(habGui, "Fenetre/Entete/Fermer"))
Mundo.avancar(0.5)

print("== obby, voto e avisos")
avisar("obby", { fase = "inicio", total = 12 })
Mundo.avancar(3)
avisar("obby", { fase = "etapa", etapa = 4, total = 12 })
avisar("voto", { slot = 2, mapa = "Vila à Meia-Noite" })
avisar("toast", { texto = "Faltam 300 moedas para o Baú Prisma.", tipo = "erro" })
Mundo.avancar(0.5)
confere(achar(hud, "BarraHaut/Obby").Visible, "cronômetro do obby aparece")
confere(string.find(texto(achar(hud, "BarraHaut/Obby/Texte")), "etapa 4/12", 1, true), "obby na etapa 4/12")
confere(string.find(texto(achar(hud, "BarraHaut/Voto/Texte")), "Meia-Noite", 1, true), "voto aparece no HUD")
foto("sim_obby")
avisar("obby", { fase = "fim", tempo = 41.7, melhor = 41.7, recorde = true, premio = 25 })
Mundo.avancar(0.6)
confere(not achar(hud, "BarraHaut/Obby").Visible, "cronômetro some no fim do obby")
foto("sim_obby_fim")
Mundo.avancar(3.5)

print("== elevador (cortina) e tirolesa")
avisar("fade", { texto = "O elevador range até o alto da torre…", duracao = 1.6 })
Mundo.avancar(0.5)
local cortina = achar(gui("LobbyAvisos"), "Cortina")
confere(cortina.Visible and cortina.BackgroundTransparency < 0.05, "tela escurece")
foto("sim_cortina")
Mundo.avancar(2.5)
confere(not cortina.Visible, "tela volta")
avisar("tirolesa", { de = Vector3.new(0, 72.5, -79.6), ate = Vector3.new(0, 8.6, -30), duracao = 4.6 })
Mundo.avancar(0.3)
local alinhar = raiz:FindFirstChildOfClass("AlignPosition")
confere(alinhar ~= nil, "tirolesa prende o personagem na corda")
confere(humanoide.PlatformStand == true, "personagem fica pendurado (PlatformStand)")
confere(ombros[1].Transform ~= CFrame.identity, "braços sobem para segurar a barra")
confere(Mundo.workspace:FindFirstChild("Roldana") ~= nil, "roldana aparece na corda")
Mundo.avancar(5)
confere(raiz:FindFirstChildOfClass("AlignPosition") == nil, "solta no fim da corda")
confere(humanoide.PlatformStand == false, "volta a andar")
confere(ombros[1].Transform == CFrame.identity, "braços voltam ao normal")

print("== anúncio do mapa e tela de computador")
remotos:SetAttribute("Fase", "anuncio")
remotos:SetAttribute("Mapa", "Vila à Meia-Noite")
remotos:SetAttribute("FaseFim", Mundo.EPOCA + Mundo.tempo() + 6)
avisar("rodada", { fase = "anuncio", mapa = "Vila à Meia-Noite" })
Mundo.tela(1280, 720)
Mundo.avancar(0.6)
confere(string.find(texto(achar(hud, "BarraHaut/Voto/Texte")), "Próximo mapa", 1, true), "HUD mostra o próximo mapa")
foto("sim_hud_pc")
Mundo.avancar(4)

print("== partida (lado do jogador)")
local cabeca = novo("Part", personagem)
cabeca.Name = "Head"
cabeca.CFrame = CFrame.new(0, 4.5, 0)
local mochila = novo("Backpack", eu)
mochila.Name = "Backpack"
Mundo.rodar("LocalScript", playerScripts, "Partida", "src/client/Partida.client.luau")
Mundo.avancar(0.3)
local hudPartida = gui("PartidaHUD")
confere(hudPartida ~= nil, "a tela da partida existe")
remotos:SetAttribute("Fase", "partida")
remotos:SetAttribute("Mapa", "Vila ao Entardecer")
remotos:SetAttribute("FaseFim", Mundo.EPOCA + Mundo.tempo() + 180)
eu:SetAttribute("Papel", "xerife")
eu:SetAttribute("NaPartida", true)
avisar("papel", { papel = "xerife", mapa = "Vila ao Entardecer", duracao = 180, maxMoedas = 40 })
Mundo.avancar(0.6)
local cartaoPapel = hudPartida:FindFirstChild("Cartao")
confere(cartaoPapel and texto(achar(cartaoPapel, "Titre")) == "Xerife", "o cartão mostra o papel")
confere(achar(hudPartida, "Canto").Visible, "o saco de moedas aparece")
confere(string.find(texto(achar(hud, "BarraHaut/Voto/Texte")), "Xerife", 1, true), "o HUD diz o papel")
confere(not achar(hud, "MenuGauche").Visible, "o menu do lobby some na partida")
avisar("moedaPartida", { saco = 3, max = 40 })
Mundo.avancar(0.2)
confere(texto(achar(hudPartida, "Canto/Saco/Texte")) == "3 / 40", "o saco conta as moedas")
foto("sim_partida_papel")
-- Revólver na mão: atira no ponto da tela (mouse no PC, dedo no celular), com recarga e ajuda de mira.
local paredeAlvo = novo("Part", Mundo.workspace)
paredeAlvo.Name = "ParedeAlvo"
paredeAlvo.Anchored = true
paredeAlvo.Size = Vector3.new(80, 40, 1)
paredeAlvo.CFrame = CFrame.new(0, 5, -60)
Mundo.camera.CFrame = CFrame.lookAt(Vector3.new(0, 5, 20), Vector3.new(0, 5, -60))
local uis = Mundo.servico("UserInputService")
local function perto(a: any, b: Vector3, folga: number): boolean
	return typeof(a) == "Vector3" and (a - b).Magnitude <= folga
end
local revolver = novo("Tool", mochila)
revolver.Name = "Revólver"
revolver:SetAttribute("Arma", "arma")
Mundo.avancar(0.1)
revolver.Parent = personagem
revolver.Equipped:Fire()
local centroTela = Vector2.new(Mundo.camera.ViewportSize.X / 2, Mundo.camera.ViewportSize.Y / 2)
Mundo.entrada(Enum.UserInputType.MouseButton1, centroTela)
table.clear(Mundo.pedidos)
revolver.Activated:Fire()
Mundo.avancar(0.1)
local tiro1 = ultimo("tiro")
confere(tiro1 and perto(tiro1[2], Vector3.new(0, 5, -59.5), 0.6), "no PC o tiro vai para o ponto sob o mouse")
confere(Mundo.workspace:FindFirstChild("Rastro") ~= nil, "o rastro sai na hora para quem atirou")
confere(ombros[1].Transform ~= CFrame.identity, "o braço direito aponta para o alvo")
revolver.Activated:Fire()
Mundo.avancar(0.1)
confere(#Mundo.pedidos == 1, "o revólver respeita a recarga")
-- Celular: o toque curto no mundo atira exatamente onde o dedo tocou (e o Activated do mesmo toque não repete).
Mundo.avancar(3)
local function tocar(viewport: Vector2)
	local inset = Vector2.new(0, 58)
	local gui = viewport - inset
	local toque = { UserInputType = Enum.UserInputType.Touch, Position = Vector3.new(gui.X, gui.Y, 0) }
	Mundo.entrada(Enum.UserInputType.Touch, nil)
	uis.InputBegan:Fire(toque, false)
	Mundo.avancar(0.08)
	uis.InputEnded:Fire(toque, false)
end
table.clear(Mundo.pedidos)
local pontoTela = Vector2.new(centroTela.X + 220, centroTela.Y - 60)
tocar(pontoTela)
revolver.Activated:Fire()
Mundo.avancar(0.6)
local tiro2 = ultimo("tiro")
local raioToque = Mundo.camera:ViewportPointToRay(pontoTela.X, pontoTela.Y)
local tEsperado = (-59.5 - raioToque.Origin.Z) / raioToque.Direction.Z
local esperado = raioToque.Origin + raioToque.Direction * tEsperado
confere(tiro2 and perto(tiro2[2], esperado, 0.6), "no celular o tiro vai para onde o dedo tocou")
confere(#Mundo.pedidos == 1, "o toque e o Activated do mesmo toque atiram uma vez só")
-- Ajuda de mira: tocar perto da Júlia gruda no peito dela e avisa o servidor em quem mirou.
local juliaChar = novo("Model", Mundo.workspace)
juliaChar.Name = "JuliaPersonagem"
novo("Humanoid", juliaChar)
local peitoJulia = novo("Part", juliaChar)
peitoJulia.Name = "UpperTorso"
peitoJulia.Size = Vector3.new(2, 2, 1)
peitoJulia.CFrame = CFrame.new(-12, 4, -30)
Players:GetPlayerByUserId(222).Character = juliaChar
Mundo.avancar(3)
table.clear(Mundo.pedidos)
local telaJulia = Mundo.camera:WorldToViewportPoint(peitoJulia.Position)
tocar(Vector2.new(telaJulia.X + 14, telaJulia.Y - 10))
Mundo.avancar(0.1)
local tiro3 = ultimo("tiro")
confere(tiro3 and perto(tiro3[2], peitoJulia.Position, 0.01) and tiro3[3] == 222, "a ajuda de mira gruda em quem está perto do dedo")
Players:GetPlayerByUserId(222).Character = nil
juliaChar:Destroy()
Mundo.entrada(Enum.UserInputType.MouseButton1, centroTela)
avisar("tiro", { de = Vector3.new(0, 4, 0), ate = Vector3.new(10, 3, -20), quem = 222 })
Mundo.avancar(0.05)
confere(Mundo.workspace:FindFirstChild("Rastro") ~= nil, "o rastro do tiro aparece")
Mundo.avancar(0.5)
confere(Mundo.workspace:FindFirstChild("Rastro") == nil, "o rastro some")
-- Faca: botão de lançar e golpe.
revolver.Parent = mochila
revolver.Unequipped:Fire()
local faca = novo("Tool", mochila)
faca.Name = "Faca"
faca:SetAttribute("Arma", "faca")
Mundo.avancar(0.1)
faca.Parent = personagem
faca.Equipped:Fire()
Mundo.avancar(0.1)
local botaoLancar = achar(hudPartida, "Canto/Lancar")
confere(botaoLancar.Visible, "com a faca na mão aparece o botão de lançar")
table.clear(Mundo.pedidos)
Mundo.clicar(botaoLancar)
Mundo.avancar(0.1)
local lancado = ultimo("facaLancar")
confere(lancado and typeof(lancado[2]) == "Vector3", "no PC o botão lança a faca na direção do mouse")
-- Celular: o botão arma a mira e o próximo toque no mundo lança para lá (dá para escolher onde, como no clássico).
Mundo.avancar(3.8)
Mundo.entrada(Enum.UserInputType.Touch, nil)
table.clear(Mundo.pedidos)
Mundo.clicar(botaoLancar)
Mundo.avancar(0.1)
local textoLancar = achar(botaoLancar, "Texte")
confere(ultimo("facaLancar") == nil and texto(textoLancar) == "Toque!", "no celular o botão arma a mira (não lança na hora)")
confere(Mundo.achar(hudPartida, "MiraLancar") == nil, "nenhum aviso no meio da tela")
Mundo.clicar(botaoLancar)
Mundo.avancar(0.1)
confere(texto(textoLancar) == "Lançar", "tocar no botão de novo cancela a mira")
Mundo.clicar(botaoLancar)
Mundo.avancar(0.1)
local alvoLanc = Vector2.new(centroTela.X - 200, centroTela.Y + 20)
tocar(alvoLanc)
Mundo.avancar(0.1)
local lancMobile = ultimo("facaLancar")
local raioL = Mundo.camera:ViewportPointToRay(alvoLanc.X, alvoLanc.Y)
local pontoL = raioL.Origin + raioL.Direction * ((-59.5 - raioL.Origin.Z) / raioL.Direction.Z)
local dirL = (pontoL - cabeca.Position).Unit
confere(lancMobile and typeof(lancMobile[2]) == "Vector3" and lancMobile[2]:Dot(dirL) > 0.999, "o toque escolhe para onde a faca vai")
confere(ultimo("facaGolpe") == nil and texto(textoLancar) == "Lançar", "o toque de mirar não golpeia e a mira desarma")
Mundo.entrada(Enum.UserInputType.MouseButton1, centroTela)
Mundo.avancar(0.3)
faca.Activated:Fire()
Mundo.avancar(0.1)
confere(ultimo("facaGolpe") ~= nil, "tocar com a faca golpeia")
-- Habilidade equipada na partida: botão ao lado do Lançar, recarga contando, F no PC.
local botaoHab = achar(hudPartida, "Canto/Habilidade")
eu:SetAttribute("Papel", "inocente")
eu:SetAttribute("Habilidade", "pato")
Mundo.avancar(0.1)
confere(not botaoHab.Visible, "o pato não aparece para quem não é assassino")
eu:SetAttribute("Papel", "assassino")
Mundo.avancar(0.1)
confere(botaoHab.Visible and texto(achar(botaoHab, "Texte")) == "Pato", "o assassino com o pato equipado vê o botão")
foto("sim_partida_habilidade")
table.clear(Mundo.pedidos)
Mundo.clicar(botaoHab)
Mundo.avancar(0.1)
local usou = ultimo("habilidadeUsar")
confere(usou and typeof(usou[2]) == "Vector3", "o botão usa a habilidade mirando")
eu:SetAttribute("HabilidadeFim", Mundo.EPOCA + Mundo.tempo() + 7)
eu:SetAttribute("HabilidadePronta", Mundo.EPOCA + Mundo.tempo() + 30)
Mundo.avancar(0.1)
confere(botaoHab:GetAttribute("Estilo") == "ouro", "ativa: o botão fica dourado")
Mundo.avancar(7.2)
confere(achar(botaoHab, "Recarga").Visible and tonumber(texto(achar(botaoHab, "Recarga/Conta"))) ~= nil, "na recarga aparece a contagem")
-- O pato pula atrás de quem segue e chia; quem lançou vê a pessoa marcada.
local juliaP = novo("Model", Mundo.workspace)
juliaP.Name = "JuliaPato"
novo("Humanoid", juliaP)
local raizJulia = novo("Part", juliaP)
raizJulia.Name = "HumanoidRootPart"
raizJulia.Size = Vector3.new(2, 2, 1)
raizJulia.CFrame = CFrame.new(20, 3, -10)
raizJulia.CanQuery = false
Players:GetPlayerByUserId(222).Character = juliaP
local chaoPato = novo("Part", Mundo.workspace)
chaoPato.Name = "ChaoPato"
chaoPato.Anchored = true
chaoPato.Size = Vector3.new(200, 1, 200)
chaoPato.CFrame = CFrame.new(0, -0.5, 0)
avisar("pato", { quem = eu.UserId, alvo = 222, de = Vector3.new(0, 3, 0), destino = Vector3.new(10, 0, -10), ate = Mundo.EPOCA + Mundo.tempo() + 2 })
Mundo.avancar(0.1)
local pato = Mundo.workspace:FindFirstChild("PatoDeBorracha")
confere(pato ~= nil and pato:FindFirstChild("Chiado", true) ~= nil, "o pato aparece com o chiado")
confere(juliaP:FindFirstChild("Marcado") ~= nil, "quem lançou vê a pessoa marcada")
Mundo.avancar(1.2)
local corpoPato = pato and pato.PrimaryPart
local distanciaPato = if corpoPato then (Vector3.new(corpoPato.Position.X, 0, corpoPato.Position.Z) - Vector3.new(20, 0, -10)).Magnitude else 99
confere(distanciaPato < 6, string.format("o pato vai atrás de quem ele segue (%.1f studs)", distanciaPato))
Mundo.avancar(1.2)
confere(Mundo.workspace:FindFirstChild("PatoDeBorracha") == nil and juliaP:FindFirstChild("Marcado") == nil, "no fim o pato some e a marca sai")
-- Raio-X: contorno em todo mundo através das paredes, só na sua tela.
avisar("raiox", { duracao = 1 })
Mundo.avancar(0.1)
confere(juliaP:FindFirstChild("RaioX") ~= nil, "o raio-x mostra os outros através das paredes")
Mundo.avancar(1.2)
confere(juliaP:FindFirstChild("RaioX") == nil, "o raio-x acaba")
-- Bots da partida (modelo com a etiqueta LobbyBot e BotId negativo): golpe, ajuda de mira, pato e raio-x.
local botC = novo("Model", Mundo.workspace)
botC.Name = "Bot Teo"
botC:SetAttribute("BotId", -7)
botC:AddTag("LobbyBot")
novo("Humanoid", botC)
local raizBot = novo("Part", botC)
raizBot.Name = "HumanoidRootPart"
raizBot.Size = Vector3.new(2, 2, 1)
raizBot.CFrame = CFrame.new(-8, 3, -24)
local troncoBot = novo("Part", botC)
troncoBot.Name = "UpperTorso"
troncoBot.Size = Vector3.new(2, 2, 1)
troncoBot.CFrame = CFrame.new(-8, 4, -24)
local bracoBot = novo("Part", botC)
bracoBot.Name = "RightUpperArm"
local ombroBot = novo("Motor6D", bracoBot)
ombroBot.Name = "RightShoulder"
ombroBot.Part0, ombroBot.Part1 = troncoBot, bracoBot
ombroBot.C0 = CFrame.new(1, 0.5, 0)
avisar("golpe", { quem = -7 })
Mundo.avancar(0.1)
confere(ombroBot.Transform ~= CFrame.identity, "o golpe de faca de um bot aparece nele")
avisar("raiox", { duracao = 1 })
Mundo.avancar(0.1)
confere(botC:FindFirstChild("RaioX") ~= nil, "o raio-x mostra os bots também")
Mundo.avancar(1.2)
avisar("pato", { quem = eu.UserId, alvo = -7, de = Vector3.new(0, 3, 0), destino = Vector3.new(0, 0, -10), ate = Mundo.EPOCA + Mundo.tempo() + 2 })
Mundo.avancar(1.4)
local patoBot = Mundo.workspace:FindFirstChild("PatoDeBorracha")
local pertoBot = patoBot and patoBot.PrimaryPart and (Vector3.new(patoBot.PrimaryPart.Position.X, 0, patoBot.PrimaryPart.Position.Z)
	- Vector3.new(-8, 0, -24)).Magnitude or 99
confere(pertoBot < 6 and botC:FindFirstChild("Marcado") ~= nil, string.format("o pato segue e marca um bot (%.1f studs)", pertoBot))
Mundo.avancar(1)
-- Ajuda de mira gruda no bot e manda o id dele.
eu:SetAttribute("Papel", "xerife")
eu:SetAttribute("Habilidade", nil)
for _, t in personagem:GetChildren() do
	if t:IsA("Tool") then
		t.Parent = mochila
	end
end
revolver.Parent = personagem
revolver.Equipped:Fire()
Mundo.avancar(3)
table.clear(Mundo.pedidos)
local telaBot = Mundo.camera:WorldToViewportPoint(troncoBot.Position)
tocar(Vector2.new(telaBot.X + 10, telaBot.Y + 8))
Mundo.avancar(0.1)
local tiroBot = ultimo("tiro")
confere(tiroBot and tiroBot[3] == -7, "a ajuda de mira gruda num bot")
revolver.Parent = mochila
botC:Destroy()
Players:GetPlayerByUserId(222).Character = nil
juliaP:Destroy()
chaoPato:Destroy()
eu:SetAttribute("Habilidade", nil)
eu:SetAttribute("HabilidadeFim", nil)
eu:SetAttribute("HabilidadePronta", nil)
eu:SetAttribute("Papel", "xerife")
foto("sim_partida_faca")
-- Fim da rodada.
avisar("resultado", { vencedor = "inocentes", motivo = "O assassino foi pego.", assassino = "Beto", xerife = "Kaique", papel = "xerife", moedas = 53 })
Mundo.avancar(0.6)
local cartaoFinal
for _, c in hudPartida:GetChildren() do
	if c.Name == "Cartao" then
		cartaoFinal = c
	end
end
local quantos = 0
for _, c in hudPartida:GetChildren() do
	if c.Name == "Cartao" then
		quantos += 1
	end
end
confere(quantos == 1, "o cartão novo tira o anterior")
confere(cartaoFinal and texto(achar(cartaoFinal, "Titre")) == "Os inocentes venceram", "o resultado mostra quem venceu")
confere(cartaoFinal and string.find(texto(achar(cartaoFinal, "Texte")), "+53 moedas", 1, true), "o resultado mostra as moedas ganhas")
foto("sim_partida_resultado")
eu:SetAttribute("NaPartida", false)
eu:SetAttribute("Papel", nil)
remotos:SetAttribute("Fase", "intermissao")
remotos:SetAttribute("FaseFim", Mundo.EPOCA + Mundo.tempo() + 25)
Mundo.avancar(8)
confere(not achar(hudPartida, "Canto").Visible, "o saco some depois da partida")
confere(achar(hud, "MenuGauche").Visible, "o menu do lobby volta")
confere(hudPartida:FindFirstChild("Cartao") == nil, "os cartões somem sozinhos")

print("== Bob Místico e painel do ADM")
local amigo = Players:GetPlayerByUserId(222)
eu:SetAttribute("Adm", true)
eu:SetAttribute("Boneco", true)
Mundo.avancar(0.3)
local botaoAdm = achar(hud, "MenuGauche/Adm")
confere(botaoAdm.Visible, "o ADM ganha o botão do painel no menu")
Mundo.clicar(botaoAdm)
Mundo.avancar(0.6)
confere(janelaAberta("MenuAdm"), "o painel do ADM abre")
local linhaAmigo = Mundo.achar(gui("MenuAdm"), "Fenetre/Corps/Liste/Joueur_222")
confere(linhaAmigo ~= nil and texto(achar(linhaAmigo, "Acao/Texte")) == "Dar o Bob", "quem não tem o Bob aparece com o botão de dar")
confere(Mundo.achar(gui("MenuAdm"), "Fenetre/Corps/Liste/Joueur_111/Acao") == nil, "o próprio ADM não tem botão")
confere(Mundo.achar(gui("MenuAdm"), "Fenetre/Corps/Item/Vitrine/Miniatura") ~= nil, "o painel mostra o Bob em 3D")
foto("sim_adm")
table.clear(Mundo.pedidos)
Mundo.clicar(achar(linhaAmigo, "Acao"))
Mundo.avancar(0.1)
confere(pediu("admDar", 222), "o botão pede para dar o Bob")
amigo:SetAttribute("Boneco", true)
Mundo.avancar(0.2)
local linhaNova = Mundo.achar(gui("MenuAdm"), "Fenetre/Corps/Liste/Joueur_222")
confere(linhaNova and texto(achar(linhaNova, "Acao/Texte")) == "Tirar", "depois de dar, o botão vira tirar")
Mundo.clicar(achar(gui("MenuAdm"), "Fenetre/Entete/Fermer"))
Mundo.avancar(0.5)
-- Bob na mão: tocar atira o nariz para a mira.
local bob = novo("Tool", mochila)
bob.Name = "Bob Místico"
bob:SetAttribute("Especial", "boneco")
Mundo.avancar(0.1)
for _, t in personagem:GetChildren() do
	if t:IsA("Tool") then
		t.Parent = mochila
	end
end
bob.Parent = personagem
bob.Equipped:Fire()
-- O servidor monta o Bob (malha "Corpo") e a ponta do nariz na raiz.
local bobMontado = novo("Model", personagem)
bobMontado.Name = "BobMistico"
local corpoBob = novo("MeshPart", bobMontado)
corpoBob.Name = "Corpo"
corpoBob.Size = Vector3.new(2, 3.1, 2)
corpoBob.CanQuery = false
corpoBob.CFrame = CFrame.new(0, 3.9, -1.15)
local nariz = novo("Attachment", raiz)
nariz.Name = "NarizPonta"
nariz.Position = Vector3.new(0, 1.2, -2.2)
Mundo.avancar(1)
Mundo.entrada(Enum.UserInputType.MouseButton1, centroTela)
table.clear(Mundo.pedidos)
bob.Activated:Fire()
Mundo.avancar(0.05)
local tiroBob = ultimo("boneco")
confere(tiroBob and perto(tiroBob[2], Vector3.new(0, 5, -59.5), 0.6), "tocar com o Bob manda a mira")
confere(corpoBob.Size.Y > 3.2 and corpoBob.Size.X < 1.95, "o Bob é espremido quando atira")
confere(Mundo.workspace:FindFirstChild("CenouraVoando") ~= nil, "a cenoura sai voando na hora")
bob.Activated:Fire()
Mundo.avancar(0.1)
confere(#Mundo.pedidos == 1, "o Bob respeita a recarga")
Mundo.avancar(1.1)
confere(math.abs(corpoBob.Size.Y - 3.1) < 0.02, "o Bob volta ao tamanho")
confere(Mundo.workspace:FindFirstChild("Neve") ~= nil or Mundo.workspace:FindFirstChild("SomCenoura") ~= nil, "a cenoura bate na parede e espirra neve")
Mundo.avancar(3)
confere(Mundo.workspace:FindFirstChild("CenouraVoando") == nil, "a cenoura some depois")
-- A cenoura de outra pessoa também aparece voando aqui.
avisar("bonecoTiro", { quem = 222, de = Vector3.new(10, 4, -10), vel = Vector3.new(0, 0, -72) })
Mundo.avancar(0.05)
confere(Mundo.workspace:FindFirstChild("CenouraVoando") ~= nil, "vê a cenoura dos outros voando")
Mundo.avancar(3.5)
-- R15 de hoje: as juntas são AnimationConstraint (sem Motor6D). As poses têm que mexer nelas também.
local r15 = novo("Model", Mundo.workspace)
r15.Name = "JuliaR15"
novo("Humanoid", r15)
local function parteR15(nome, cf)
	local parte = novo("Part", r15)
	parte.Name = nome
	parte.Size = Vector3.new(1, 1.2, 1)
	parte.CFrame = cf
	return parte
end
local troncoR15 = parteR15("UpperTorso", CFrame.new(30, 4, 30))
local juntasR15 = {}
local function juntaR15(nome, pai, filho, c0, c1)
	local a0 = novo("Attachment", pai)
	a0.Name = nome .. "RigAttachment"
	a0.CFrame = c0
	local a1 = novo("Attachment", filho)
	a1.Name = nome .. "RigAttachment"
	a1.CFrame = c1
	local j = novo("AnimationConstraint", filho)
	j.Name = nome
	j.Attachment0, j.Attachment1 = a0, a1
	juntasR15[nome] = j
end
for _, lado in { "Right", "Left" } do
	local x = if lado == "Right" then 1 else -1
	local cima = parteR15(lado .. "UpperArm", troncoR15.CFrame * CFrame.new(x * 1.5, 0, 0))
	local baixo = parteR15(lado .. "LowerArm", cima.CFrame * CFrame.new(0, -1, 0))
	juntaR15(lado .. "Shoulder", troncoR15, cima, CFrame.new(x, 0.5, 0), CFrame.new(-x * 0.5, 0.4, 0))
	juntaR15(lado .. "Elbow", cima, baixo, CFrame.new(0, -0.3, 0), CFrame.new(0, 0.3, 0))
end
Players:GetPlayerByUserId(222).Character = r15
r15:SetAttribute("Boneco", true)
Mundo.avancar(0.1)
confere(juntasR15.RightShoulder.Transform ~= CFrame.identity and juntasR15.LeftShoulder.Transform ~= CFrame.identity
	and juntasR15.RightElbow.Transform ~= CFrame.identity, "R15 com AnimationConstraint: os braços seguram o Bob")
r15:SetAttribute("Boneco", nil)
Mundo.avancar(0.1)
confere(juntasR15.RightShoulder.Transform == CFrame.identity, "guardar o Bob solta os braços do R15")
avisar("golpe", { quem = 222 })
Mundo.avancar(0.1)
confere(juntasR15.RightShoulder.Transform ~= CFrame.identity, "o golpe de faca dos outros aparece no R15")
Mundo.avancar(0.6)
confere(juntasR15.RightShoulder.Transform == CFrame.identity, "depois do golpe o braço volta")
Players:GetPlayerByUserId(222).Character = nil
r15:Destroy()
avisar("neve", { onde = Vector3.new(4, 3, -30), normal = Vector3.new(0, 0, 1) })
Mundo.avancar(0.05)
confere(Mundo.workspace:FindFirstChild("Neve") ~= nil, "a neve espirra no acerto")
Mundo.avancar(0.8)
confere(Mundo.workspace:FindFirstChild("Neve") == nil, "a neve some")
avisar("bonecoAcerto", { direcao = Vector3.new(0, 0, -1), quem = "Lia" })
Mundo.avancar(0.2)
confere(humanoide.PlatformStand == true, "levar a cenoura derruba")
foto("sim_cenourada")
Mundo.avancar(1.6)
confere(humanoide.PlatformStand == false, "depois do tombo levanta")

print("== resultado")
confere(#Mundo.erros == 0, string.format("nenhum erro nos scripts (%d)", #Mundo.erros))
confere(#Mundo.avisos == 0, string.format("nenhum warn (%d)", #Mundo.avisos))
if pastaFotos then
	fs.writeDir(pastaFotos)
	for _, c in cenas do
		fs.writeFile(pastaFotos .. "/" .. c.nome .. ".json", serde.encode("json", c))
	end
	local lista = {}
	for numero in Exportador.imagens do
		table.insert(lista, numero)
	end
	table.sort(lista)
	fs.writeFile(pastaFotos .. "/imagens.json", serde.encode("json", lista))
	print(string.format("%d cenas gravadas em %s", #cenas, pastaFotos))
end
if #falhas > 0 then
	print(string.format("%d falha(s)", #falhas))
	process.exit(1)
end
print("tudo certo")
