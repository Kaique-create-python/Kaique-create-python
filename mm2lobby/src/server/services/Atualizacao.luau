--!strict
-- Troca de versão sem derrubar ninguém. Depois de publicar, o instalador manda pelo Open Cloud a mensagem
-- "LobbyAtualizar" com o número da versão nova. Cada servidor mais velho que isso avisa os jogadores e leva todos
-- para um servidor reservado (que já abre na versão nova); de lá eles voltam para um servidor público novo.
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")

local Atualizacao = {}
local TOPICO = "LobbyAtualizar"

local function levar(jogadores: { Player }, reservado: boolean)
	if #jogadores == 0 then
		return
	end
	local opcoes = Instance.new("TeleportOptions")
	opcoes.ShouldReserveServer = reservado
	local ok, erro = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, jogadores, opcoes)
	end)
	if not ok then
		warn("[Lobby] teleporte da atualização falhou:", erro)
		for _, jogador in jogadores do
			jogador:Kick("O lobby foi atualizado. Entre de novo para jogar a versão nova.")
		end
	end
end

function Atualizacao.iniciar(ctx)
	if RunService:IsStudio() then
		return
	end
	-- Servidor reservado criado pela atualização: devolve todo mundo para um servidor público (versão nova).
	if game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then
		local function devolver()
			task.wait(4)
			levar(Players:GetPlayers(), false)
		end
		Players.PlayerAdded:Connect(function(jogador)
			ctx.toast(jogador, "Atualizando o lobby… você volta num instante.", "info")
		end)
		task.spawn(function()
			while true do
				if #Players:GetPlayers() > 0 then
					devolver()
				end
				task.wait(3)
			end
		end)
		return
	end

	local atualizando = false
	local ok, erro = pcall(function()
		MessagingService:SubscribeAsync(TOPICO, function(mensagem)
			local versao = tonumber(mensagem.Data)
			if versao == nil then
				pcall(function()
					versao = HttpService:JSONDecode(mensagem.Data).versao
				end)
			end
			if atualizando or type(versao) ~= "number" or game.PlaceVersion >= versao then
				return
			end
			atualizando = true
			for _, jogador in Players:GetPlayers() do
				ctx.toast(jogador, "Versão nova do lobby! Levando você para ela em 5 segundos…", "ok")
			end
			task.wait(5)
			levar(Players:GetPlayers(), true)
			-- Quem entrar depois disso neste servidor velho também vai.
			Players.PlayerAdded:Connect(function(jogador)
				task.wait(2)
				levar({ jogador }, true)
			end)
		end)
	end)
	if not ok then
		warn("[Lobby] não deu para ouvir as atualizações:", erro)
	end
end

return Atualizacao
