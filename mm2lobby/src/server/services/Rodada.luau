--!strict
-- Palco de votação: pisar num botão vota no mapa daquele lugar (o voto fica até a votação acabar). O quadro de
-- status e as placas mostram fase, tempo e votos; o cliente lê os mesmos dados nos atributos de LobbyRemotos.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Rodada = {}

local function rotulo(parte: Instance, nome: string): TextLabel?
	local achado = parte:FindFirstChild(nome, true)
	return if achado and achado:IsA("TextLabel") then achado else nil
end

local function escrever(parte: Instance?, titulo: string?, subtitulo: string?)
	if not parte then
		return
	end
	local a, b = rotulo(parte, "TitleLabel"), rotulo(parte, "SubtitleLabel")
	if a and titulo then
		a.Text = titulo
	end
	if b and subtitulo then
		b.Text = subtitulo
	end
end

local function relogio(segundos: number): string
	segundos = math.max(0, math.ceil(segundos))
	return string.format("%d:%02d", segundos // 60, segundos % 60)
end
Rodada.relogio = relogio

function Rodada.iniciar(ctx)
	local Config = ctx.Config
	local remotos = ctx.remotos
	local pads, placas = {}, {}
	for _, pad in CollectionService:GetTagged(Config.Tags.VotePad) do
		local slot = pad:GetAttribute("Slot")
		if type(slot) == "number" and pad:IsA("BasePart") then
			pads[slot] = pad
		end
	end
	for _, placa in CollectionService:GetTagged(Config.Tags.MapBoard) do
		local slot = placa:GetAttribute("Slot")
		if type(slot) == "number" then
			placas[slot] = placa
		end
	end
	local quadro = CollectionService:GetTagged(Config.Tags.RoundStatusBoard)[1]
	local votos: { [Player]: number } = {}
	local fase, fim, vencedor = "intermissao", os.clock() + Config.Rodada.intermissao, 0

	local function contagem(): { number }
		local total = { 0, 0, 0 }
		for _, slot in votos do
			total[slot] += 1
		end
		return total
	end

	local function publicar()
		local total = contagem()
		local agora = os.clock()
		local resto = fim - agora
		local jogadores = #Players:GetPlayers()
		for slot, placa in placas do
			local n = total[slot] or 0
			escrever(placa, Config.Maps[slot], if n == 0 then "Sem votos" elseif n == 1 then "1 voto" else n .. " votos")
			local destaque = placa:FindFirstChildWhichIsA("SurfaceGui", true)
			local moldura = destaque and destaque:FindFirstChildWhichIsA("UIStroke", true)
			if moldura then
				moldura.Color = if fase ~= "intermissao" and slot == vencedor then Color3.fromRGB(242, 213, 143) else Color3.fromRGB(120, 104, 80)
				moldura.Thickness = if fase ~= "intermissao" and slot == vencedor then 4 else 2
			end
		end
		if fase == "intermissao" then
			local comBots = Config.Bots and jogadores < Config.Bots.ate
			local falta = if comBots then "Poucos jogadores: a partida completa com bots"
				elseif jogadores < Config.Rodada.minimoJogadores then string.format("Faltam %d jogador(es) para a partida", Config.Rodada.minimoJogadores - jogadores)
				else "Vote no próximo mapa"
			escrever(quadro, "Intermissão  " .. relogio(resto), falta)
		elseif fase == "anuncio" then
			escrever(quadro, "Mapa escolhido", Config.Maps[vencedor] or "")
		elseif fase == "partida" then
			escrever(quadro, (Config.Maps[vencedor] or "Partida") .. "  " .. relogio(resto), "Partida em andamento")
		else
			escrever(quadro, "Fim da rodada", "A próxima começa já")
		end
		remotos:SetAttribute("Fase", fase)
		remotos:SetAttribute("FaseFim", workspace:GetServerTimeNow() + resto)
		remotos:SetAttribute("Votos", table.concat(total, ","))
		remotos:SetAttribute("Mapa", Config.Maps[vencedor] or "")
		remotos:SetAttribute("Jogadores", jogadores)
	end

	local function sobre(pad: BasePart, raiz: BasePart): boolean
		local localPos = pad.CFrame:PointToObjectSpace(raiz.Position)
		local altura = raiz.Position.Y - (pad.Position.Y + pad.Size.Y / 2)
		return math.abs(localPos.X) <= pad.Size.X / 2 + 0.4 and math.abs(localPos.Z) <= pad.Size.Z / 2 + 0.4 and altura > 0 and altura < 6
	end

	Players.PlayerRemoving:Connect(function(player)
		votos[player] = nil
	end)

	local acumulado, publicadoEm = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		acumulado += dt
		if acumulado < 0.25 then
			return
		end
		acumulado = 0
		if fase == "intermissao" then
			for _, player in Players:GetPlayers() do
				local raiz = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if raiz and raiz:IsA("BasePart") then
					for slot, pad in pads do
						if sobre(pad, raiz) and votos[player] ~= slot then
							votos[player] = slot
							ctx.avisar(player, "voto", { slot = slot, mapa = Config.Maps[slot] })
							publicadoEm = 0
						end
					end
				end
			end
		end
		local agora = os.clock()
		if agora - publicadoEm >= 1 then
			publicadoEm = agora
			publicar()
		end
	end)

	local function escolher(): number
		local total = contagem()
		local maior, empatados = -1, {}
		for slot = 1, #Config.Maps do
			if total[slot] > maior then
				maior, empatados = total[slot], { slot }
			elseif total[slot] == maior then
				table.insert(empatados, slot)
			end
		end
		return empatados[math.random(1, #empatados)]
	end
	local function esperar(ate: number)
		while os.clock() < ate do
			task.wait(0.25)
		end
	end

	-- Ciclo: intermissão (votação) -> anúncio (o mapa é copiado) -> partida -> resultado -> intermissão.
	task.spawn(function()
		while true do
			table.clear(votos)
			vencedor = 0
			fase, fim = "intermissao", os.clock() + Config.Rodada.intermissao
			publicar()
			esperar(fim)
			if #Players:GetPlayers() == 0 then
				continue
			end
			vencedor = escolher()
			local comBots = Config.Bots ~= nil and #Players:GetPlayers() < Config.Bots.ate
			local treino = not comBots and #Players:GetPlayers() < Config.Rodada.minimoJogadores
			fase, fim = "anuncio", os.clock() + Config.Rodada.anuncio
			ctx.avisarTodos("rodada", { fase = "anuncio", mapa = Config.Maps[vencedor], treino = treino })
			publicar()
			local ok, pronto = pcall(ctx.Partida.preparar, vencedor)
			esperar(fim)
			if ok and pronto then
				fase, fim = "partida", os.clock() + Config.Partida.duracao
				publicar()
				local certo, erro = pcall(ctx.Partida.rodar, vencedor, function(novoFim: number)
					fim = novoFim
					publicar()
				end)
				if not certo then
					warn("[Lobby] a partida falhou:", erro)
				end
				fase, fim = "resultados", os.clock() + Config.Rodada.resultados
				publicar()
				esperar(fim)
			else
				warn("[Lobby] não deu para preparar o mapa:", pronto)
			end
			pcall(ctx.Partida.limpar)
		end
	end)
	publicar()
end

return Rodada
