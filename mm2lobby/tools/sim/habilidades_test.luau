--!nonstrict
-- Roda o serviço Habilidades no simulador: o ADM tem todas liberadas, comprar com moedas (e faltar moeda), equipar
-- só o que tem, usar só na partida e com o papel certo, recarga, cada efeito (velocidade com rastro, fantasma
-- sumindo e voltando, raio-x, pato de borracha escolhendo quem seguir e marcando) e desfazer ao morrer.
-- Uso (da pasta mm2lobby): lune run tools/sim/habilidades_test.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Mundo = require("./mundo")

local Vector3, CFrame, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum
local novo = Mundo.novo
local jogo = Mundo.jogo
local tarefas = Mundo.task
local Players = jogo:GetService("Players")
local RS = jogo:GetService("ReplicatedStorage")
local SSS = jogo:GetService("ServerScriptService")

local falhas = {}
local function confere(ok, texto: string)
	if ok then
		print("  ok  " .. texto)
	else
		print("FALHOU " .. texto)
		table.insert(falhas, texto)
	end
end

local function pasta(pai, nome)
	local f = novo("Folder", pai)
	f.Name = nome
	return f
end
local shared = pasta(RS, "Shared")
local pastaConfig = pasta(shared, "Config")
local moduloConfig = Mundo.modulo(pastaConfig, "LobbyConfig", "src/shared/LobbyConfig.luau")
Mundo.modulo(pastaConfig, "Itens", "src/shared/Itens.luau")
Mundo.modulo(pasta(shared, "Modules"), "Modelos", "src/shared/Modelos.luau")
local servicos = pasta(pasta(SSS, "Server"), "Services")
local moduloEspeciais = Mundo.modulo(servicos, "Especiais", "src/server/services/Especiais.luau")
local moduloHabilidades = Mundo.modulo(servicos, "Habilidades", "src/server/services/Habilidades.luau")
pasta(RS, "LobbyRemotos")
local Config = Mundo.exigir(moduloConfig)
local H = Config.Habilidades.lista

local function peca(pai, nome, tamanho, cf)
	local p = novo("Part", pai)
	p.Name = nome
	p.Anchored = true
	p.Size = tamanho
	p.CFrame = cf
	return p
end
local function jogador(nome: string, id: number, cf)
	local p = novo("Player")
	p.Name = nome
	local d = Mundo.interno(p)
	d.props.DisplayName, d.props.UserId = nome, id
	p.Parent = Players
	novo("Backpack", p).Name = "Backpack"
	local c = novo("Model", Mundo.workspace)
	c.Name = nome
	local raiz = peca(c, "HumanoidRootPart", Vector3.new(2, 2, 1), cf)
	raiz.Transparency = 1
	peca(c, "Torso", Vector3.new(2, 2, 1), cf)
	local cabeca = peca(c, "Head", Vector3.new(1.2, 1.2, 1.2), cf * CFrame.new(0, 1.6, 0))
	local rosto = novo("Decal", cabeca)
	rosto.Name = "face"
	c.PrimaryPart = raiz
	novo("Humanoid", c)
	p.Character = c
	return p
end

-- Contexto do servidor (como o Main.server.luau monta).
local avisos, acoes, dados = {}, {}, {}
local ctx = {
	Config = Config,
	Dados = {
		de = function(p)
			return dados[p]
		end,
		enviar = function() end,
		aoCarregar = function(fn)
			for _, p in Players:GetPlayers() do
				tarefas.spawn(fn, p)
			end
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

-- A Ana é a dona do jogo (ADM). Beto e Caio são jogadores comuns.
Mundo.interno(jogo).props.CreatorId = 1
Mundo.interno(jogo).props.CreatorType = Enum.CreatorType.User
Mundo.carregarAsset = function()
	local pacote = novo("Model")
	local malha = novo("MeshPart", pacote)
	malha.Size = Vector3.new(0.5, 1, 0.6)
	return pacote
end
local ana = jogador("Ana", 1, CFrame.new(0, 3, 0))
local beto = jogador("Beto", 2, CFrame.new(30, 3, 0))
local caio = jogador("Caio", 3, CFrame.new(0, 3, -40))
for _, p in { ana, beto, caio } do
	dados[p] = { moedas = 500, especiais = {}, habilidades = {}, habilidade = "", equipado = {}, stats = {} }
end
local Especiais = Mundo.exigir(moduloEspeciais)
ctx.Especiais = Especiais
tarefas.spawn(function()
	Especiais.iniciar(ctx)
end)
local Habilidades = Mundo.exigir(moduloHabilidades)
ctx.Habilidades = Habilidades
tarefas.spawn(function()
	Habilidades.iniciar(ctx)
end)
Mundo.avancar(0.5)

print("== quem tem o quê")
local deAna = aviso(ana, "habilidades")
confere(deAna and deAna.adm == true and deAna.possui.pato and deAna.possui.fantasma and deAna.possui.raiox and deAna.possui.velocidade,
	"o ADM tem todas as habilidades liberadas")
local deBeto = aviso(beto, "habilidades")
confere(deBeto and deBeto.adm == false and next(deBeto.possui) == nil, "jogador comum começa sem nenhuma")

print("== comprar e equipar")
acao("habilidadeComprar", beto, "pato")
confere(dados[beto].moedas == 500 and not dados[beto].habilidades.pato, "sem moedas suficientes não compra (900)")
confere(string.find((aviso(beto, "toast") or {}).texto or "", "Faltam 400 moedas", 1, true) ~= nil, "avisa quanto falta")
acao("habilidadeComprar", beto, "velocidade")
confere(dados[beto].moedas == 500 - H.velocidade.preco and dados[beto].habilidades.velocidade == true, "compra a Velocidade com moedas")
confere(beto:GetAttribute("Habilidade") == "velocidade", "a primeira comprada já vem equipada")
acao("habilidadeEquipar", beto, "fantasma")
confere(beto:GetAttribute("Habilidade") == "velocidade", "não equipa o que não tem")
acao("habilidadeEquipar", ana, "fantasma")
confere(ana:GetAttribute("Habilidade") == "fantasma", "o ADM equipa qualquer uma sem comprar")
acao("habilidadeComprar", ana, "pato")
confere(dados[ana].moedas == 500, "o ADM não paga")

print("== usar só na partida")
acao("habilidadeUsar", beto, Vector3.new(30, 3, -20))
confere(beto:GetAttribute("HabilidadePronta") == nil, "fora da partida não usa")
beto:SetAttribute("Papel", "xerife")
beto:SetAttribute("NaPartida", true)
Mundo.avancar(0.1)
local humBeto = beto.Character:FindFirstChildOfClass("Humanoid")
local velocidadeBase = humBeto.WalkSpeed
acao("habilidadeUsar", beto, Vector3.new(30, 3, -20))
confere(humBeto.WalkSpeed == velocidadeBase + H.velocidade.ganho, string.format("Velocidade: corre mais (%d)", humBeto.WalkSpeed))
confere(beto.Character.HumanoidRootPart:FindFirstChild("RastroVelocidade") ~= nil, "Velocidade: deixa rastro")
confere(type(beto:GetAttribute("HabilidadePronta")) == "number" and type(beto:GetAttribute("HabilidadeFim")) == "number", "o cliente fica sabendo da recarga")
Mundo.avancar(H.velocidade.duracao + 0.2)
confere(humBeto.WalkSpeed == velocidadeBase and beto.Character.HumanoidRootPart:FindFirstChild("RastroVelocidade") == nil,
	"Velocidade: no fim volta ao normal e o rastro some")
local prontaAntes = beto:GetAttribute("HabilidadePronta")
acao("habilidadeUsar", beto, Vector3.new(30, 3, -20))
confere(humBeto.WalkSpeed == velocidadeBase and beto:GetAttribute("HabilidadePronta") == prontaAntes, "a recarga segura o segundo uso")
Mundo.avancar(H.velocidade.recarga)
acao("habilidadeUsar", beto, Vector3.new(30, 3, -20))
confere(humBeto.WalkSpeed == velocidadeBase + H.velocidade.ganho, "depois da recarga usa de novo")
beto:SetAttribute("NaPartida", false)
Mundo.avancar(0.1)
confere(humBeto.WalkSpeed == velocidadeBase, "morrer ou sair da partida desfaz na hora")

print("== fantasma")
ana:SetAttribute("Papel", "assassino")
ana:SetAttribute("NaPartida", true)
Mundo.avancar(0.1)
local c = ana.Character
local faca = novo("Tool", c)
faca.Name = "Faca"
local lamina = peca(faca, "Lamina", Vector3.new(0.2, 1, 0.1), CFrame.new(0, 3, -1))
acao("habilidadeUsar", ana, Vector3.new(0, 3, -10))
confere(c.Torso.Transparency == 1 and c.Head.Transparency == 1 and c.Head.face.Transparency == 1 and lamina.Transparency == 1,
	"Fantasma: corpo, rosto e arma somem")
confere(c:GetAttribute("Invisivel") == true and c.Humanoid.DisplayDistanceType == Enum.HumanoidDisplayDistanceType.None, "Fantasma: o nome some")
confere(c.HumanoidRootPart.Transparency == 1 and c.HumanoidRootPart:GetAttribute("TranspAntes") == nil, "a raiz fica como estava")
faca.Parent = ana.Backpack
Mundo.avancar(0.1)
confere(lamina.Transparency == 0, "arma guardada na mochila volta a aparecer")
faca.Parent = c
Mundo.avancar(0.1)
confere(lamina.Transparency == 1, "arma sacada no meio some de novo")
Mundo.avancar(H.fantasma.duracao)
confere(c.Torso.Transparency == 0 and c.Head.face.Transparency == 0 and lamina.Transparency == 0 and c:GetAttribute("Invisivel") == nil,
	"Fantasma: no fim tudo volta")
confere(c.Humanoid.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None, "o nome volta")

print("== pato de borracha")
acao("habilidadeEquipar", ana, "pato")
caio:SetAttribute("NaPartida", true)
caio:SetAttribute("Papel", "inocente")
beto:SetAttribute("NaPartida", true)
Mundo.avancar(H.fantasma.recarga)
table.clear(avisos)
-- A Ana mira no Caio (à frente); o Beto está mais perto, mas fora da mira.
acao("habilidadeUsar", ana, Vector3.new(0, 3, -40))
local pato = aviso(nil, "pato")
confere(pato and pato.quem == ana.UserId and pato.alvo == caio.UserId, "o pato segue quem está na mira")
confere(pato and type(pato.ate) == "number" and typeof(pato.de) == "Vector3", "todos recebem o pato para desenhar")
confere(caio:GetAttribute("MarcadoPor") == ana.UserId, "a pessoa fica marcada enquanto o pato segue")
Mundo.avancar(H.pato.duracao + 0.2)
confere(caio:GetAttribute("MarcadoPor") == nil, "no fim do pato a marca sai")
-- Sem ninguém na mira: segue o mais perto.
Mundo.avancar(H.pato.recarga)
table.clear(avisos)
acao("habilidadeUsar", ana, Vector3.new(0, 3, 40))
pato = aviso(nil, "pato")
confere(pato and pato.alvo == beto.UserId, "sem ninguém na mira, segue quem está mais perto")
-- Bots também podem ser seguidos e marcados.
local cBot = novo("Model", Mundo.workspace)
cBot.Name = "Bot Teste"
peca(cBot, "HumanoidRootPart", Vector3.new(2, 2, 1), CFrame.new(0, 3, -15))
novo("Humanoid", cBot)
local botFalso = { UserId = -5, DisplayName = "Bot Teste", Character = cBot, atributos = { NaPartida = true } }
function botFalso:GetAttribute(k)
	return self.atributos[k]
end
function botFalso:SetAttribute(k, v)
	self.atributos[k] = v
end
ctx.Bots = { ativos = function()
	return { botFalso }
end }
Mundo.avancar(H.pato.recarga)
table.clear(avisos)
acao("habilidadeUsar", ana, Vector3.new(0, 3, -15))
pato = aviso(nil, "pato")
confere(pato and pato.alvo == -5 and botFalso.atributos.MarcadoPor == ana.UserId, "o pato segue e marca um bot")
ctx.Bots = nil
-- Papel errado: o Beto (xerife) com o pato não consegue.
dados[beto].habilidades.pato = true
acao("habilidadeEquipar", beto, "pato")
table.clear(avisos)
Mundo.avancar(H.velocidade.recarga)
acao("habilidadeUsar", beto, Vector3.new(0, 3, -40))
confere(aviso(nil, "pato") == nil and string.find((aviso(beto, "toast") or {}).texto or "", "não funciona", 1, true) ~= nil,
	"o pato é só do assassino")

print("== raio-x e treino")
beto:SetAttribute("Papel", "treino")
dados[beto].habilidades.raiox = true
acao("habilidadeEquipar", beto, "raiox")
table.clear(avisos)
acao("habilidadeUsar", beto, Vector3.new(0, 3, 0))
local rx = aviso(beto, "raiox")
confere(rx and rx.duracao == H.raiox.duracao, "Raio-X: só quem usou recebe o efeito")
confere(aviso(ana, "raiox") == nil, "os outros não recebem o raio-x")

print("== resultado")
confere(#Mundo.erros == 0, string.format("nenhum erro nos scripts (%d)", #Mundo.erros))
for _, e in Mundo.erros do
	print("    " .. tostring(e))
end
if #falhas > 0 then
	print(#falhas .. " falha(s)")
	process.exit(1)
end
print("tudo certo")
