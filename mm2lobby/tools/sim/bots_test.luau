--!nonstrict
-- Partida com bots no simulador: um jogador sozinho, a partida completa com 5 bots, todos entram nos papéis, os
-- bots andam, o assassino (bot ou você) mata, o xerife bot atira ao ver a faca, a rodada acaba sem travar, bot não
-- ganha moeda e some no fim. Uso (da pasta mm2lobby):
--   lune run tools/sim/bots_test.luau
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
math.randomseed(7)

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
local moduloBots = Mundo.modulo(servicos, "Bots", "src/server/services/Bots.luau")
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
local Bots = Mundo.exigir(moduloBots)
ctx.Bots = Bots
tarefas.spawn(function()
	Partida.iniciar(ctx)
	Bots.iniciar(ctx)
end)
Mundo.avancar(0.2)

local ana = jogador("Ana", 1)
dados[ana] = { equipado = { faca = "faca_cozinha", arma = "revolver_servico" }, stats = { vitorias = 0, assassino = 0, xerife = 0 } }

local resultado = nil
local viuXerifeBot = false
local function rodada(semente: number)
	math.randomseed(semente)
	print(string.format("== rodada com sorteio %d", semente))
	-- Renasce (no Roblox o personagem volta sozinho depois de morrer).
	humanoide(ana).Health = 100
	por(ana, CFrame.new(5, 3, 300))
	print("== sozinho: a partida completa com bots")
	confere(Bots.quantos(1) == Config.Bots.total - 1, string.format("sozinho entram %d bots", Bots.quantos(1)))
	confere(Bots.quantos(Config.Bots.ate) == 0, "com gente suficiente não entra bot")
	confere(Partida.preparar(1), "o mapa é preparado")
	Mundo.avancar(0.5)
	resultado = nil
	avisos = avisos
	table.clear(pagamentos)
	tarefas.spawn(function()
		resultado = Partida.rodar(1, nil)
	end)
	Mundo.avancar(0.5)
	local e = Partida.estadoAtual()
	confere(e ~= nil and not e.treino, "não é treino: é partida de verdade")
	local participantes, assassinos, xerifes = 0, 0, 0
	for _, papel in e.papel do
		participantes += 1
		if papel == "assassino" then
			assassinos += 1
		elseif papel == "xerife" then
			xerifes += 1
		end
	end
	confere(participantes == Config.Bots.total and assassinos == 1 and xerifes == 1, string.format("%d participantes, 1 assassino e 1 xerife", participantes))
	local papelAna = aviso(ana, "papel")
	confere(papelAna and papelAna.bots == Config.Bots.total - 1, "o cartão do papel avisa que tem bots")
	local bots = {}
	for ator in e.papel do
		if ator ~= ana then
			table.insert(bots, ator)
		end
	end
	confere(#bots == Config.Bots.total - 1, "os bots estão na partida")
	local nomesOk = true
	for _, bot in bots do
		nomesOk = nomesOk and string.sub(bot.DisplayName, 1, 4) == "Bot " and bot.UserId < 0 and bot.Character ~= nil
			and bot.Character:GetAttribute("BotId") == bot.UserId and table.find(bot.Character:GetTags(), "LobbyBot") ~= nil
	end
	confere(nomesOk, "cada bot tem \"Bot\" no nome, id negativo e a etiqueta para o cliente achar")

	print("== os bots andam")
	local antes = {}
	for _, bot in bots do
		antes[bot] = bot.Character.HumanoidRootPart.Position
	end
	Mundo.avancar(4)
	local andaram = 0
	for _, bot in bots do
		if e.vivo[bot] and (bot.Character.HumanoidRootPart.Position - antes[bot]).Magnitude > 2 then
			andaram += 1
		end
	end
	confere(andaram >= 3, string.format("os bots saem andando pela vila (%d)", andaram))

	print("== matar e ser morto")
	local assassino, xerife = e.assassino, e.xerife
	local function naFrente(de, outro, distancia)
		local cf = CFrame.new(0, 3, -1560)
		de.Character:PivotTo(cf)
		outro.Character:PivotTo(cf * CFrame.new(0, 0, -distancia))
	end
	local function botComum()
		for _, bot in Bots.ativos() do
			if bot ~= assassino and bot ~= xerife and e.vivo[bot] then
				return bot
			end
		end
		return nil
	end
	local vitima = botComum()
	if assassino == ana then
		naFrente(ana, vitima, 3)
		empunhar(ana, "faca")
		acao("facaGolpe", ana)
	else
		naFrente(assassino, vitima, 3)
		for _, t in assassino.mochila:GetChildren() do
			t.Parent = assassino.Character
		end
		tarefas.spawn(function()
			Partida.acoes.golpe(assassino)
		end)
		Mundo.avancar(0.05)
	end
	confere(vitima and e.vivo[vitima] == false and vitima:GetAttribute("NaPartida") == false, "a faca mata um bot")
	local golpe = aviso(nil, "golpe")
	confere(golpe and golpe.quem == assassino.UserId, "todos veem o golpe de quem matou (jogador ou bot)")
	if assassino ~= ana then
		assassino.proximoLance = math.huge
		assassino.humanoide.WalkSpeed = 0
		assassino.trocaAlvo = math.huge
		assassino.alvo = nil
	end
	Mundo.avancar(4.5)
	confere(vitima.Character == nil or vitima.Character.Parent == nil, "o corpo do bot some depois")

	print("== xerife bot")
	-- Xerife bot vê a faca na mão do assassino e atira (com tempo de reação).
	if xerife ~= ana and e.vivo[xerife] and e.vivo[assassino] then
		table.clear(avisos)
		-- O assassino fica parado e sem lançar (senão ele mata o xerife antes de o teste ver o tiro).
		if assassino ~= ana then
			assassino.proximoLance = math.huge
			assassino.humanoide.WalkSpeed = 0
		end
		naFrente(xerife, assassino, 15)
		if assassino == ana then
			empunhar(ana, "faca")
		else
			for _, t in assassino.mochila:GetChildren() do
				t.Parent = assassino.Character
			end
		end
		local tiroBot = nil
		for _ = 1, 30 do
			Mundo.avancar(0.1)
			local t = aviso(nil, "tiro")
			if t and t.quem == xerife.UserId then
				tiroBot = t
				break
			end
			naFrente(xerife, assassino, 15)
		end
		confere(tiroBot ~= nil, "o xerife bot atira em quem está com a faca na mão")
		viuXerifeBot = true
		if assassino ~= ana then
			assassino.proximoLance = 0
			assassino.humanoide.WalkSpeed = Config.Bots.velocidadeAssassino
		end
	elseif xerife == ana and e.vivo[assassino] then
		naFrente(ana, assassino, 12)
		empunhar(ana, "arma")
		acao("tiro", ana, assassino.Character.Head.Position, assassino.UserId)
		confere(e.vivo[assassino] == false, "o xerife (você) acerta o assassino bot")
	end

	print("== a rodada termina")
	for _ = 1, 400 do
		if resultado then
			break
		end
		Mundo.avancar(0.5)
	end
	confere(resultado ~= nil and (resultado.vencedor == "inocentes" or resultado.vencedor == "assassino"), string.format("a partida acaba com vencedor (%s)",
		tostring(resultado and resultado.vencedor)))
	local pagosABot = 0
	for _, x in pagamentos do
		if x.jogador ~= ana then
			pagosABot += 1
		end
	end
	confere(pagosABot == 0, "bot não ganha moeda")
	Partida.limpar()
	Mundo.avancar(0.2)
	confere(#CollectionService:GetTagged("LobbyBot") == 0 and #Bots.ativos() == 0, "no fim da rodada os bots somem")

end
rodada(7)
rodada(3)
if not viuXerifeBot then
	rodada(11)
end
confere(viuXerifeBot, "em alguma rodada o xerife foi bot e atirou")

print("== resultado")
confere(#Mundo.erros == 0, string.format("nenhum erro nos scripts (%d)", #Mundo.erros))
for _, erro in Mundo.erros do
	print("    " .. tostring(erro))
end
if #falhas > 0 then
	print(#falhas .. " falha(s)")
	process.exit(1)
end
print("tudo certo")
