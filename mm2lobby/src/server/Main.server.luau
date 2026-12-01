-- Lobby · servidor. Cria os remotos, liga os serviços e repassa as ações dos jogadores (com limite de pedidos).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("LobbyConfig"))
local Itens = require(Shared.Config:WaitForChild("Itens"))
local Services = script.Parent:WaitForChild("Services")

local remotos = Instance.new("Folder")
remotos.Name = "LobbyRemotos"
local acao = Instance.new("RemoteEvent")
acao.Name = "Acao"
acao.Parent = remotos
local aviso = Instance.new("RemoteEvent")
aviso.Name = "Aviso"
aviso.Parent = remotos
remotos.Parent = ReplicatedStorage

local ctx = { Config = Config, Itens = Itens, remotos = remotos, acoes = {} }
function ctx.avisar(player: Player, tipo: string, dados: any?)
	if player.Parent == Players then
		aviso:FireClient(player, tipo, dados)
	end
end
function ctx.avisarTodos(tipo: string, dados: any?)
	aviso:FireAllClients(tipo, dados)
end
function ctx.registrar(nome: string, fn: (Player, ...any) -> ())
	ctx.acoes[nome] = fn
end
function ctx.toast(player: Player, texto: string, tipo: string?)
	ctx.avisar(player, "toast", { texto = texto, tipo = tipo or "info" })
end

-- Balde de fichas por jogador: 12 ações de reserva, 6 por segundo.
local baldes: { [Player]: { fichas: number, em: number } } = {}
acao.OnServerEvent:Connect(function(player, nome, ...)
	if type(nome) ~= "string" then
		return
	end
	local fn = ctx.acoes[nome]
	if not fn then
		return
	end
	local agora = os.clock()
	local balde = baldes[player] or { fichas = 12, em = agora }
	balde.fichas = math.min(12, balde.fichas + (agora - balde.em) * 6)
	balde.em = agora
	baldes[player] = balde
	if balde.fichas < 1 then
		return
	end
	balde.fichas -= 1
	local ok, erro = pcall(fn, player, ...)
	if not ok then
		warn("[Lobby] ação", nome, erro)
	end
end)
Players.PlayerRemoving:Connect(function(player)
	baldes[player] = nil
end)

local ordem = { "Dados", "Especiais", "Habilidades", "Placares", "Partida", "Bots", "Rodada", "Baus", "Trocas", "Obby", "Segredos", "Assentos", "Atualizacao" }
for _, nome in ordem do
	ctx[nome] = require(Services:WaitForChild(nome))
end
for _, nome in ordem do
	local ok, erro = pcall(ctx[nome].iniciar, ctx)
	if not ok then
		warn("[Lobby] serviço", nome, "não iniciou:", erro)
	end
end
print("[Lobby] serviços prontos")
