--!nonstrict
-- Roda o servidor da partida (services/Partida e o laço da Rodada) no simulador com jogadores de mentira:
-- papéis e armas, moedas no saco, facada, tiro no assassino, tiro num inocente (revólver cai e vira herói),
-- faca lançada, queda do mapa, treino sozinho, prêmios e a volta ao lobby. Uso (da pasta mm2lobby):
--   lune run tools/sim/partida_test.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Mundo = require("./mundo")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local novo = Mundo.novo
local jogo = Mundo.jogo
local tarefas = Mundo.task
local Players = jogo:GetService("Players")
local RS = jogo:GetService("ReplicatedStorage")
local SS = jogo:GetService("ServerStorage")
local SSS = jogo:GetService("ServerScriptService")
local Lighting = jogo:GetService("Lighting")
local CollectionService = jogo:GetService("CollectionService")
math.randomseed(11)

local falhas = {}
local function confere(ok, texto: string)
	if ok then
		print("  ok  " .. texto)
	else
		print("FALHOU " .. texto)
		table.insert(falhas, texto)
	end
end

-- =====================================================================================================
-- Montagem
-- =====================================================================================================
local function pasta(pai, nome)
	local f = novo("Folder", pai)
	f.Name = nome
	return f
end
local shared = pasta(RS, "Shared")
local pastaConfig = pasta(shared, "Config")
local moduloConfig = Mundo.modulo(pastaConfig, "LobbyConfig", "src/shared/LobbyConfig.luau")
local moduloItens = Mundo.modulo(pastaConfig, "Itens", "src/shared/Itens.luau")
Mundo.modulo(pasta(shared, "Modules"), "Modelos", "src/shared/Modelos.luau")
local servicos = pasta(pasta(SSS, "Server"), "Services")
local moduloPartida = Mundo.modulo(servicos, "Partida", "src/server/services/Partida.luau")
local moduloRodada = Mundo.modulo(servicos, "Rodada", "src/server/services/Rodada.luau")
local remotos = pasta(RS, "LobbyRemotos")
novo("Atmosphere", Lighting)
Lighting.ClockTime = 14

-- Mapa de teste: chão, uma parede, nascimentos e pontos de moeda (as mesmas pastas da vila).
local mapas = pasta(SS, "Mapas")
local vila = novo("Model", mapas)
vila.Name = "Vilarejo"
vila:SetAttribute("PisoMinimo", -40)
local function peca(pai, nome, tamanho, cf, colide)
	local p = novo("Part", pai)
	p.Name = nome
	p.Anchored = true
	p.Size = tamanho
	p.CFrame = cf
	p.CanCollide = colide ~= false
	p.CanQuery = colide ~= false
	if colide == false then
		p.Transparency = 1
	end
	return p
end
peca(vila, "Chao", Vector3.new(400, 2, 400), CFrame.new(0, -1, -1600))
peca(vila, "Parede", Vector3.new(2, 12, 30), CFrame.new(40, 6, -1600))
local spawns = pasta(vila, "Spawns")
for i = 0, 5 do
	peca(spawns, "Spawn", Vector3.new(2, 0.4, 2), CFrame.new(i * 10 - 25, 0.2, -1580), false)
end
local spots = pasta(vila, "MoedaSpots")
for i = 0, 7 do
	peca(spots, "Spot", Vector3.new(2, 0.4, 2), CFrame.new(i * 6 - 21, 0.2, -1620), false)
end
-- Nascimentos do lobby (para a volta).
for i = 0, 2 do
	local s = peca(Mundo.workspace, "LobbySpawn", Vector3.new(4, 1, 4), CFrame.new(i * 6, 0.5, 300))
	s:AddTag("MM2_LobbySpawn")
end

local Config = Mundo.exigir(moduloConfig)
local Itens = Mundo.exigir(moduloItens)
local P = Config.Partida

-- Jogadores com personagem simples (raiz, tronco, cabeça, humanoide) e mochila.
local function jogador(nome: string, id: number)
	local p = novo("Player")
	p.Name = nome
	local d = Mundo.interno(p)
	d.props.DisplayName, d.props.UserId = nome, id
	p.Parent = Players
	local mochila = novo("Backpack", p)
	mochila.Name = "Backpack"
	local c = novo("Model", Mundo.workspace)
	c.Name = nome
	local raiz = peca(c, "HumanoidRootPart", Vector3.new(2, 2, 1), CFrame.new(id * 5, 3, 300))
	peca(c, "Torso", Vector3.new(2, 2, 1), CFrame.new(id * 5, 3, 300))
	peca(c, "Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(id * 5, 4.6, 300))
	c.PrimaryPart = raiz
	novo("Humanoid", c)
	p.Character = c
	return p
end
local function raiz(p)
	return p.Character.HumanoidRootPart
end
local function humanoide(p)
	return p.Character:FindFirstChildOfClass("Humanoid")
end
local function ferramentas(p)
	local lista = {}
	for _, lugar in { p.Backpack, p.Character } do
		for _, t in lugar:GetChildren() do
			if t:IsA("Tool") then
				table.insert(lista, t)
			end
		end
	end
	return lista
end
local function empunhar(p, tipo)
	for _, t in ferramentas(p) do
		if t:GetAttribute("Arma") == tipo then
			t.Parent = p.Character
			return t
		end
	end
	return nil
end
local function por(p, cf)
	p.Character:PivotTo(cf)
end

-- Contexto do servidor (o mesmo formato que Main.server.luau monta).
local avisos, pagamentos, placares, acoes = {}, {}, {}, {}
local dados = {}
local ctx = {
	Config = Config, Itens = Itens, remotos = remotos,
	Dados = {
		de = function(p)
			return dados[p]
		end,
		dar = function(p, n, motivo)
			table.insert(pagamentos, { jogador = p, n = n, motivo = motivo })
		end,
	},
	Placares = {
		registrar = function(p, stat, valor)
			table.insert(placares, { jogador = p, stat = stat, valor = valor })
		end,
	},
	avisar = function(p, tipo, d)
		table.insert(avisos, { para = p, tipo = tipo, dados = d })
	end,
	avisarTodos = function(tipo, d)
		table.insert(avisos, { para = "todos", tipo = tipo, dados = d })
	end,
	toast = function(p, texto)
		table.insert(avisos, { para = p, tipo = "toast", dados = { texto = texto } })
	end,
	registrar = function(nome, fn)
		acoes[nome] = fn
	end,
}
local function acao(nome, p, ...)
	local args = table.pack(...)
	tarefas.spawn(function()
		acoes[nome](p, table.unpack(args, 1, args.n))
	end)
	Mundo.avancar(0.05)
end
local function aviso(p, tipo)
	for i = #avisos, 1, -1 do
		local a = avisos[i]
		if a.tipo == tipo and (p == nil or a.para == p) then
			return a.dados
		end
	end
	return nil
end
local function pago(p)
	local total = 0
	for _, x in pagamentos do
		if x.jogador == p then
			total += x.n
		end
	end
	return total
end

local Partida = Mundo.exigir(moduloPartida)
ctx.Partida = Partida
tarefas.spawn(function()
	Partida.iniciar(ctx)
end)
Mundo.avancar(0.1)
confere(acoes.facaGolpe ~= nil and acoes.facaLancar ~= nil and acoes.tiro ~= nil, "a partida registra golpe, lançar e tiro")

local function papeis(lista)
	local r = {}
	for _, p in lista do
		r[p:GetAttribute("Papel")] = r[p:GetAttribute("Papel")] or {}
		table.insert(r[p:GetAttribute("Papel")], p)
	end
	return r
end
local function rodar(slot)
	local caixa = { fim = nil, resultado = nil }
	tarefas.spawn(function()
		caixa.resultado = Partida.rodar(slot, function(f)
			caixa.fim = f
		end)
	end)
	Mundo.avancar(0.2)
	return caixa
end

-- =====================================================================================================
-- 1) Três jogadores: facada num inocente, o xerife acerta o assassino
-- =====================================================================================================
print("== rodada 1: facada e tiro no assassino")
local ana, beto, caio = jogador("Ana", 1), jogador("Beto", 2), jogador("Caio", 3)
for _, p in { ana, beto, caio } do
	dados[p] = { equipado = { faca = "faca_ouro", arma = "arma_eclipse" }, stats = { vitorias = 0, assassino = 0, xerife = 0 } }
end
confere(Partida.preparar(1) == true, "o mapa é copiado no anúncio")
local mapa = Mundo.workspace:FindFirstChild("MapaAtual")
confere(mapa ~= nil and mapa:FindFirstChild("Spawns") ~= nil, "MapaAtual no Workspace com os nascimentos")
local r1 = rodar(1)
local pap = papeis({ ana, beto, caio })
local assassino, xerife, inocente = pap.assassino and pap.assassino[1], pap.xerife and pap.xerife[1], pap.inocente and pap.inocente[1]
confere(assassino and xerife and inocente, "um assassino, um xerife e um inocente")
for _, p in { ana, beto, caio } do
	confere(p:GetAttribute("NaPartida") == true, p.Name .. " está na partida")
	confere(raiz(p).Position.Z < -1500, p.Name .. " nasceu na vila")
	confere(aviso(p, "papel") ~= nil, p.Name .. " recebe o papel")
end
confere(typeof(r1.fim) == "number", "a Rodada recebe o fim da partida")
confere(Lighting.ClockTime ~= 14, "a luz do mapa votado entra")
local faca = empunhar(assassino, "faca")
local arma = empunhar(xerife, "arma")
confere(faca ~= nil and faca:GetAttribute("Item") == "faca_ouro", "o assassino recebe a faca com a skin equipada")
confere(arma ~= nil and arma:GetAttribute("Item") == "arma_eclipse", "o xerife recebe o revólver com a skin equipada")
confere(#ferramentas(inocente) == 0, "o inocente não tem arma")
confere(faca and faca:FindFirstChild("Handle") and faca:FindFirstChild("Visual") and faca.Visual:FindFirstChild("Cabo"), "a faca tem cabo e o visual")
confere(arma and arma:FindFirstChild("Boca", true) ~= nil, "o revólver marca a boca do cano")
-- Moedas.
Mundo.avancar(4)
local moedasMapa = CollectionService:GetTagged("MoedaPartida")
confere(#moedasMapa >= 2, string.format("moedas aparecem pela vila (%d)", #moedasMapa))
if moedasMapa[1] then
	por(inocente, CFrame.new(moedasMapa[1].Position))
	Mundo.avancar(0.4)
	local m = aviso(inocente, "moedaPartida")
	confere(m and m.saco >= 1 and m.max == P.maxMoedas, "a moeda vai para o saco do inocente")
end
-- Facada: o assassino de frente para o inocente, a 3 studs.
local alvo = Vector3.new(0, 3, -1640)
por(inocente, CFrame.new(alvo))
por(assassino, CFrame.lookAt(alvo + Vector3.new(0, 0, 3), alvo))
por(xerife, CFrame.new(-30, 3, -1640))
acao("facaGolpe", assassino)
confere(inocente:GetAttribute("NaPartida") == false and humanoide(inocente).Health == 0, "a facada elimina o inocente")
confere((aviso(inocente, "eliminado") or {}).como == "faca", "o inocente fica sabendo que foi a faca")
confere(r1.resultado == nil, "a partida continua com o xerife vivo")
-- Golpe de quem não é assassino não faz nada.
acao("facaGolpe", xerife)
confere(xerife:GetAttribute("NaPartida") == true and assassino:GetAttribute("NaPartida") == true, "só o assassino golpeia")
-- Tiro do xerife na cabeça do assassino (linha livre).
por(assassino, CFrame.new(0, 3, -1660))
por(xerife, CFrame.lookAt(Vector3.new(0, 3, -1640), Vector3.new(0, 3, -1660)))
-- Ajuda de mira longe demais da linha do tiro não vale (o cliente não escolhe quem morre).
acao("tiro", xerife, assassino.Character.Head.Position + Vector3.new(14, 0, 0), assassino.UserId)
confere(assassino:GetAttribute("NaPartida") == true, "a ajuda de mira não vale longe da linha do tiro")
Mundo.avancar(P.recargaTiro + 0.2)
table.clear(avisos)
-- Ajuda de mira: o ponto passa 3 studs ao lado (no servidor o assassino aparece atrasado), mas o cliente diz em quem
-- mirou e ele está à vista e perto da linha: conta o acerto.
acao("tiro", xerife, assassino.Character.Head.Position + Vector3.new(3, 0, 0), assassino.UserId)
local tiro = aviso(nil, "tiro")
confere(tiro and typeof(tiro.de) == "Vector3" and typeof(tiro.ate) == "Vector3", "o tiro manda o rastro para todos")
confere(assassino:GetAttribute("NaPartida") == false, "o tiro elimina o assassino")
Mundo.avancar(0.5)
confere(r1.resultado and r1.resultado.vencedor == "inocentes", "os inocentes vencem")
local res = aviso(xerife, "resultado")
confere(res and res.vencedor == "inocentes" and res.assassino == assassino.Name and res.xerife == xerife.Name, "o resultado diz quem era quem")
confere(pago(xerife) >= P.premioVitoria + P.premioXerife, string.format("o xerife ganha vitória e prêmio de xerife (%d)", pago(xerife)))
confere(pago(assassino) == 0, "o assassino não ganha nada")
local registrouXerife = false
for _, x in placares do
	registrouXerife = registrouXerife or (x.jogador == xerife and x.stat == "xerife")
end
confere(registrouXerife, "o placar de xerife registra")
Partida.limpar()
confere(Mundo.workspace:FindFirstChild("MapaAtual") == nil, "o mapa some no fim")
confere(Lighting.ClockTime == 14, "a luz do lobby volta")
for _, p in { ana, beto, caio } do
	confere(p:GetAttribute("Papel") == nil and p:GetAttribute("NaPartida") == false and #ferramentas(p) == 0, p.Name .. " sai sem papel e sem arma")
end
confere(raiz(xerife).Position.Z > 200, "quem estava vivo volta para o lobby")

-- =====================================================================================================
-- 2) Quatro jogadores: o xerife acerta um inocente, o revólver cai, outro inocente vira herói, faca lançada
-- =====================================================================================================
print("== rodada 2: tiro errado, herói e faca lançada")
local davi = jogador("Davi", 4)
dados[davi] = { equipado = { faca = "faca_cozinha", arma = "revolver_servico" }, stats = { vitorias = 0, assassino = 0, xerife = 0 } }
for _, p in { ana, beto, caio, davi } do
	humanoide(p).Health = 100
	por(p, CFrame.new(0, 3, 300))
end
table.clear(avisos)
table.clear(pagamentos)
Partida.preparar(2)
local r2 = rodar(2)
pap = papeis({ ana, beto, caio, davi })
assassino, xerife = pap.assassino[1], pap.xerife[1]
local inoA, inoB = pap.inocente[1], pap.inocente[2]
confere(inoA and inoB, "dois inocentes nesta rodada")
empunhar(assassino, "faca")
empunhar(xerife, "arma")
por(inoA, CFrame.new(0, 3, -1660))
por(inoB, CFrame.new(-60, 3, -1600))
por(assassino, CFrame.new(60, 3, -1560))
por(xerife, CFrame.lookAt(Vector3.new(0, 3, -1640), Vector3.new(0, 3, -1660)))
acao("tiro", xerife, inoA.Character.Head.Position)
confere(inoA:GetAttribute("NaPartida") == false and xerife:GetAttribute("NaPartida") == false, "acertar um inocente derruba os dois")
confere((aviso(xerife, "eliminado") or {}).como == "castigo", "o xerife sai por castigo")
local caido = Mundo.workspace.MapaAtual:FindFirstChild("RevolverCaido")
confere(caido ~= nil and typeof(caido:GetAttribute("Onde")) == "Vector3", "o revólver cai no chão")
confere(aviso(nil, "armaCaida") ~= nil, "todos ficam sabendo do revólver caído")
-- O outro inocente anda até o revólver.
por(inoB, CFrame.new(caido:GetAttribute("Onde")))
Mundo.avancar(0.4)
confere(inoB:GetAttribute("Papel") == "heroi", "o inocente que pega vira herói")
local troca = aviso(inoB, "papel")
confere(troca and troca.papel == "heroi" and troca.troca == true, "o herói recebe o aviso de troca de papel")
confere(empunhar(inoB, "arma") ~= nil, "o herói recebe o revólver")
confere(Mundo.workspace.MapaAtual:FindFirstChild("RevolverCaido") == nil, "o revólver some do chão")
-- O assassino lança a faca no herói de 18 studs.
local posHeroi = Vector3.new(-20, 3, -1600)
por(inoB, CFrame.new(posHeroi))
por(assassino, CFrame.lookAt(posHeroi + Vector3.new(18, 0, 0), posHeroi))
local origemFaca = raiz(assassino).Position + Vector3.new(0, 1.2, 0)
acao("facaLancar", assassino, (inoB.Character.Head.Position - origemFaca).Unit)
confere(Mundo.workspace.MapaAtual:FindFirstChild("FacaLancada") ~= nil or inoB:GetAttribute("NaPartida") == false, "a faca sai voando")
Mundo.avancar(0.6)
confere(inoB:GetAttribute("NaPartida") == false, "a faca lançada acerta o herói")
Mundo.avancar(0.5)
confere(r2.resultado and r2.resultado.vencedor == "assassino", "o assassino vence quando não sobra ninguém")
confere(pago(assassino) >= P.premioVitoria, "o assassino ganha o prêmio de vitória")
local abates = 0
for _, x in placares do
	if x.jogador == assassino and x.stat == "assassino" then
		abates = x.valor
	end
end
confere(abates >= 1, "o placar do assassino conta o abate")
Partida.limpar()

-- =====================================================================================================
-- 3) Queda do mapa e treino sozinho
-- =====================================================================================================
print("== rodada 3: queda do mapa")
for _, p in { ana, beto, caio, davi } do
	humanoide(p).Health = 100
end
Partida.preparar(1)
local r3 = rodar(1)
pap = papeis({ ana, beto, caio, davi })
local quem = pap.inocente[1]
por(quem, CFrame.new(0, -60, -1600))
Mundo.avancar(0.4)
confere(quem:GetAttribute("NaPartida") == false and (aviso(quem, "eliminado") or {}).como == "queda", "cair do mapa elimina")
-- Encerrar pelo tempo.
Mundo.avancar(P.duracao + 1)
confere(r3.resultado and r3.resultado.vencedor == "inocentes", "o tempo acaba e os inocentes vencem")
Partida.limpar()

print("== treino com um jogador só")
for _, p in { beto, caio, davi } do
	p.Parent = nil
end
humanoide(ana).Health = 100
table.clear(pagamentos)
Partida.preparar(3)
local r4 = rodar(3)
confere(ana:GetAttribute("Papel") == "treino", "sozinho vira treino")
confere(empunhar(ana, "faca") ~= nil, "no treino tem a faca")
local armaTreino = nil
for _, t in ferramentas(ana) do
	if t:GetAttribute("Arma") == "arma" then
		armaTreino = t
	end
end
confere(armaTreino ~= nil, "no treino tem o revólver")
Mundo.avancar(P.duracaoTreino + 1)
confere(r4.resultado and r4.resultado.vencedor == "treino", "o treino acaba pelo tempo")
confere((aviso(ana, "resultado") or {}).treino == true, "o resultado avisa que foi treino")
Partida.limpar()

-- =====================================================================================================
-- 4) O laço da Rodada inteiro com dois jogadores
-- =====================================================================================================
print("== laço da rodada (intermissão, anúncio, partida, resultados)")
for _, p in { beto } do
	p.Parent = Players
end
for _, p in { ana, beto } do
	humanoide(p).Health = 100
	por(p, CFrame.new(0, 3, 300))
end
local Rodada = Mundo.exigir(moduloRodada)
tarefas.spawn(function()
	Rodada.iniciar(ctx)
end)
Mundo.avancar(1)
confere(remotos:GetAttribute("Fase") == "intermissao", "começa na intermissão")
Mundo.avancar(Config.Rodada.intermissao + 0.5)
confere(remotos:GetAttribute("Fase") == "anuncio", "anuncia o mapa")
confere(Mundo.workspace:FindFirstChild("MapaAtual") ~= nil, "o mapa já está no Workspace no anúncio")
Mundo.avancar(Config.Rodada.anuncio + 0.5)
confere(remotos:GetAttribute("Fase") == "partida", "a partida começa")
confere(ana:GetAttribute("NaPartida") == true and beto:GetAttribute("NaPartida") == true, "os dois estão na partida")
Mundo.avancar(P.duracao + 1)
confere(remotos:GetAttribute("Fase") == "resultados", "mostra os resultados")
Mundo.avancar(Config.Rodada.resultados + 1)
confere(remotos:GetAttribute("Fase") == "intermissao", "volta para a intermissão")
confere(Mundo.workspace:FindFirstChild("MapaAtual") == nil, "o mapa foi apagado")

print("== resultado")
confere(#Mundo.erros == 0, string.format("nenhum erro nos scripts (%d)", #Mundo.erros))
for _, e in Mundo.erros do
	print(e)
end
confere(#Mundo.avisos == 0, string.format("nenhum warn (%d)", #Mundo.avisos))
if #falhas > 0 then
	print(string.format("%d falha(s)", #falhas))
	process.exit(1)
end
print("tudo certo")
