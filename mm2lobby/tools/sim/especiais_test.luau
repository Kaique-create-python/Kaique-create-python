--!nonstrict
-- Roda o serviço Especiais (Bob Místico e o painel do ADM) no simulador: quem é ADM, a malha carregada, sacar o
-- boneco, o tiro da cenoura derrubando outro jogador, a recarga, dar e tirar pelo painel (só ADM), e o boneco
-- guardado durante a partida e devolvido no fim. Uso (da pasta mm2lobby):
--   lune run tools/sim/especiais_test.luau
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
local moduloEspeciais = Mundo.modulo(servicos, "Especiais", "src/server/services/Especiais.luau")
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


-- O dono do jogo é a Ana (id 1). LoadAsset devolve um pacote com a malha do tamanho do GLB.
Mundo.interno(jogo).props.CreatorId = 1
Mundo.interno(jogo).props.CreatorType = roblox.Enum.CreatorType.User
local pedidosAsset = 0
Mundo.carregarAsset = function(id)
	pedidosAsset += 1
	local pacote = novo("Model")
	pacote.Name = "Bob Mistico"
	local dentro = novo("Model", pacote)
	local malha = novo("MeshPart", dentro)
	malha.Name = "BobMistico2"
	malha.Size = Vector3.new(0.51, 0.998, 0.674)
	malha:SetAttribute("AssetId", id)
	return pacote
end

local ana, beto = jogador("Ana", 1), jogador("Beto", 2)
for _, p in { ana, beto } do
	dados[p] = { equipado = { faca = "faca_cozinha", arma = "revolver_servico" }, stats = { vitorias = 0, assassino = 0, xerife = 0 }, especiais = {} }
end
ctx.Dados.aoCarregar = function(fn)
	for _, p in Players:GetPlayers() do
		tarefas.spawn(fn, p)
	end
end
local Especiais = Mundo.exigir(moduloEspeciais)
ctx.Especiais = Especiais
tarefas.spawn(function()
	Especiais.iniciar(ctx)
end)
Mundo.avancar(0.5)

print("== quem é ADM e a malha")
confere(ana:GetAttribute("Adm") == true and beto:GetAttribute("Adm") == nil, "o dono do jogo é ADM e o outro não")
confere(ana:GetAttribute("Boneco") == true and beto:GetAttribute("Boneco") == nil, "o ADM tem o Bob, o outro não")
confere(pedidosAsset >= 1 and RS.Shared:FindFirstChild("BobMistico") ~= nil, "a malha do GLB carrega e vai para o cliente desenhar")
local function boneco(p)
	for _, lugar in { p.Backpack, p.Character } do
		for _, t in lugar:GetChildren() do
			if t:IsA("Tool") and t:GetAttribute("Especial") == "boneco" then
				return t
			end
		end
	end
	return nil
end
confere(boneco(ana) ~= nil and boneco(ana).Name == "Bob Místico", "o Bob está na mochila do ADM")
confere(boneco(beto) == nil, "quem não ganhou não tem o Bob")

print("== sacar e atirar")
local tool = boneco(ana)
tool.Parent = ana.Character
tool.Equipped:Fire()
Mundo.avancar(0.1)
local montado = ana.Character:FindFirstChild("BobMistico")
confere(montado ~= nil and ana.Character:GetAttribute("Boneco") == true, "sacar monta o Bob no peito")
local corpo = montado and montado:FindFirstChild("Corpo")
confere(corpo ~= nil and math.abs(corpo.Size.Y - Config.Especiais.alturaBoneco) < 0.01, "a malha fica com a altura certa")
confere(corpo ~= nil and corpo.Position.Z < raiz(ana).Position.Z - 0.8, "o Bob fica na frente do corpo")
confere(raiz(ana):FindFirstChild("NarizPonta") ~= nil, "a ponta do nariz marca de onde a cenoura sai")
-- Beto 20 studs na frente da Ana (a Ana olha para -Z).
por(ana, CFrame.new(0, 3, 300))
por(beto, CFrame.new(0, 3, 280))
table.clear(avisos)
acao("boneco", ana, beto.Character.Head.Position)
local disparo = aviso(nil, "bonecoTiro")
confere(disparo ~= nil, "todos veem o tranco do tiro")
confere(disparo ~= nil and typeof(disparo.de) == "Vector3" and typeof(disparo.vel) == "Vector3" and disparo.vel.Z < -50,
	"o aviso diz de onde e para onde a cenoura sai (cada celular desenha a sua)")
confere(Mundo.workspace:FindFirstChild("Cenoura", true) == nil, "o servidor não manda cenoura pela rede")
Mundo.avancar(0.6)
local acerto = aviso(beto, "bonecoAcerto")
confere(acerto ~= nil and acerto.quem == "Ana" and typeof(acerto.direcao) == "Vector3", "a cenoura acerta e derruba o Beto")
table.clear(avisos)
acao("boneco", ana, beto.Character.Head.Position)
confere(aviso(nil, "bonecoTiro") == nil, "a recarga segura o segundo tiro")
Mundo.avancar(1)
-- Alvo atrás: o cliente vira o corpo na hora, mas aqui a virada ainda não chegou; o tiro vai mesmo assim.
por(beto, CFrame.new(0, 3, 318))
table.clear(avisos)
acao("boneco", ana, beto.Character.Head.Position)
Mundo.avancar(0.6)
confere(aviso(beto, "bonecoAcerto") ~= nil, "atira para trás também (o servidor não exige o alvo na frente)")
Mundo.avancar(1)
tool.Parent = ana.Backpack
tool.Unequipped:Fire()
Mundo.avancar(0.1)
confere(ana.Character:FindFirstChild("BobMistico") == nil and ana.Character:GetAttribute("Boneco") == nil, "guardar tira o Bob do peito")
table.clear(avisos)
acao("boneco", ana, beto.Character.Head.Position)
confere(aviso(nil, "bonecoTiro") == nil, "sem o Bob na mão não atira")

print("== painel do ADM")
acao("admDar", beto, ana.UserId)
acao("admDar", beto, beto.UserId)
confere(boneco(beto) == nil and beto:GetAttribute("Boneco") == nil, "quem não é ADM não consegue dar")
acao("admDar", ana, beto.UserId)
confere(boneco(beto) ~= nil and beto:GetAttribute("Boneco") == true and dados[beto].especiais.boneco == true, "o ADM dá o Bob e fica salvo no perfil")
local t2 = boneco(beto)
t2.Parent = beto.Character
t2.Equipped:Fire()
Mundo.avancar(0.1)
acao("admTirar", ana, beto.UserId)
Mundo.avancar(0.1)
confere(boneco(beto) == nil and beto:GetAttribute("Boneco") == nil and dados[beto].especiais.boneco == nil, "o ADM tira o Bob e apaga do perfil")
confere(beto.Character:FindFirstChild("BobMistico") == nil, "tirar também some com o Bob do peito")
acao("admTirar", ana, ana.UserId)
confere(boneco(ana) ~= nil, "o ADM não perde o próprio Bob")

print("== guardado na partida")
Especiais.guardar(ana)
ana:SetAttribute("NaPartida", true)
confere(boneco(ana) == nil, "na partida o Bob fica guardado")
acao("admDar", ana, beto.UserId)
ana:SetAttribute("NaPartida", false)
Especiais.devolver(ana)
confere(boneco(ana) ~= nil, "no fim da partida o Bob volta")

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
