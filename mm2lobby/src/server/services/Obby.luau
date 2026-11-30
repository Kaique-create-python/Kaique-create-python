--!strict
-- Obby de espera: pisar na largada começa o cronômetro; cada plataforma vira checkpoint; quem cai volta para o
-- último checkpoint; no topo, o tempo vai para o recorde e as moedas saem a cada 5 min (o valor está no próprio
-- pedestal, atributo RewardCoins).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Obby = {}

-- Topo e raio horizontal de uma peça em qualquer rotação (o obby usa discos e blocos).
local function medidas(parte: BasePart): (number, number)
	local cf, s = parte.CFrame, parte.Size / 2
	local alto = math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z
	local largo = math.max(
		math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z,
		math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z
	)
	return parte.Position.Y + alto, largo
end
Obby.medidas = medidas

function Obby.iniciar(ctx)
	local Tags, Dados = ctx.Config.Tags, ctx.Dados
	local largada = CollectionService:GetTagged(Tags.ObbyStartPad)[1]
	local chegada = CollectionService:GetTagged(Tags.ObbyFinishPad)[1]
	if not largada or not chegada or not largada:IsA("BasePart") or not chegada:IsA("BasePart") then
		warn("[Lobby] obby sem largada ou chegada")
		return
	end
	local etapas: { [number]: BasePart } = {}
	for _, parte in CollectionService:GetTagged(Tags.ObbyPlatform) do
		local etapa = parte:GetAttribute("Stage")
		if type(etapa) == "number" and parte:IsA("BasePart") then
			etapas[etapa] = parte
		end
	end
	local total = #etapas
	local corridas: { [Player]: { inicio: number, etapa: number } } = {}

	local function em(parte: BasePart, raiz: BasePart): boolean
		local topo, raio = medidas(parte)
		local d = raiz.Position - parte.Position
		local acima = raiz.Position.Y - topo
		return Vector2.new(d.X, d.Z).Magnitude <= raio + 0.6 and acima > 0.5 and acima < 5.5
	end

	local function checkpoint(corrida): BasePart
		return if corrida.etapa > 0 and etapas[corrida.etapa] then etapas[corrida.etapa] else largada :: BasePart
	end

	local acumulado = 0
	RunService.Heartbeat:Connect(function(dt)
		acumulado += dt
		if acumulado < 0.15 then
			return
		end
		acumulado = 0
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local raiz = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not raiz or not raiz:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
				corridas[player] = nil
				continue
			end
			local corrida = corridas[player]
			if em(largada :: BasePart, raiz) then
				if not corrida or corrida.etapa > 0 then
					corridas[player] = { inicio = os.clock(), etapa = 0 }
					ctx.avisar(player, "obby", { fase = "inicio", total = total })
				end
				continue
			end
			if not corrida then
				continue
			end
			for etapa, parte in etapas do
				if etapa > corrida.etapa and em(parte, raiz) then
					corrida.etapa = etapa
					ctx.avisar(player, "obby", { fase = "etapa", etapa = etapa, total = total })
				end
			end
			if em(chegada :: BasePart, raiz) then
				corridas[player] = nil
				local tempo = os.clock() - corrida.inicio
				local data = Dados.de(player)
				local premio = 0
				local recorde = false
				if data then
					if data.obby.melhor == 0 or tempo < data.obby.melhor then
						data.obby.melhor = math.floor(tempo * 100) / 100
						recorde = true
					end
					local espera = ctx.Config.Economia.obbyMinutos * 60
					if os.time() - data.obby.premioEm >= espera then
						data.obby.premioEm = os.time()
						local valor = (chegada :: BasePart):GetAttribute("RewardCoins")
						premio = if type(valor) == "number" then valor else ctx.Config.Economia.obby
					end
				end
				ctx.avisar(player, "obby", { fase = "fim", tempo = tempo, melhor = data and data.obby.melhor or tempo, recorde = recorde, premio = premio })
				if premio > 0 then
					Dados.dar(player, premio, "Obby concluído")
				else
					Dados.enviar(player)
				end
				continue
			end
			local alvo = checkpoint(corrida)
			local topo = medidas(alvo)
			local longe = (raiz.Position - (largada :: BasePart).Position).Magnitude > 160
			if longe then
				corridas[player] = nil
				ctx.avisar(player, "obby", { fase = "cancelado" })
			elseif raiz.Position.Y < topo - 9 then
				character:PivotTo(CFrame.new(alvo.Position.X, topo + 3.2, alvo.Position.Z) * raiz.CFrame.Rotation)
				raiz.AssemblyLinearVelocity = Vector3.zero
				ctx.avisar(player, "obby", { fase = "caiu", etapa = corrida.etapa, total = total })
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		corridas[player] = nil
	end)
end

return Obby
