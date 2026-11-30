--!strict
-- Hall da fama: três placares (vitórias, abates como assassino, abates como xerife) lidos de OrderedDataStores
-- a cada 2 min, e o pódio com o avatar dos três primeiros em vitórias. A pontuação é escrita quando as partidas
-- existirem (Placares.registrar); enquanto isso os placares dizem que ainda não há partidas.
local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Placares = {}
local LOJAS = { Wins = "LobbyTop_Vitorias_v1", Murderer = "LobbyTop_Assassino_v1", Sheriff = "LobbyTop_Xerife_v1" }
local STAT = { vitorias = "Wins", assassino = "Murderer", xerife = "Sheriff" }

local nomes: { [number]: string } = {}
local function nomeDe(userId: number): string
	if nomes[userId] then
		return nomes[userId]
	end
	local ok, nome = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	nomes[userId] = if ok and type(nome) == "string" then nome else "Jogador"
	return nomes[userId]
end

function Placares.iniciar(ctx)
	local lojas = {}
	for tipo, nome in LOJAS do
		local ok, loja = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, nome)
		if ok then
			lojas[tipo] = loja
		end
	end

	-- Chamado pelo sistema de partidas: grava o total do jogador no placar daquele tipo.
	function Placares.registrar(player: Player, stat: string, total: number)
		local loja = lojas[STAT[stat] or ""]
		if loja then
			task.spawn(pcall, loja.SetAsync, loja, "User_" .. player.UserId, math.floor(total))
		end
	end

	local function linhas(placa: Instance, rows: { string })
		local container = placa:FindFirstChild("RowsContainer", true)
		if not container then
			return
		end
		for indice = 1, 5 do
			local label = container:FindFirstChild("PlaceholderRow_" .. indice)
			if label and label:IsA("TextLabel") then
				label.Text = rows[indice] or ""
			end
		end
	end

	local podio: { [number]: { userId: number, modelo: Model? } } = {}
	local function colocarNoPodio(rank: number, userId: number, vitorias: number)
		if podio[rank] and podio[rank].userId == userId then
			return
		end
		local ancora
		for _, item in CollectionService:GetTagged(ctx.Config.Tags.PodiumAnchor) do
			if item:GetAttribute("Rank") == rank and item:IsA("BasePart") then
				ancora = item
			end
		end
		if not ancora then
			return
		end
		local ok, modelo = pcall(Players.CreateHumanoidModelFromUserIdAsync, Players, userId)
		if not ok or not modelo then
			return
		end
		if podio[rank] and podio[rank].modelo then
			(podio[rank].modelo :: Model):Destroy()
		end
		modelo.Name = "Podio_" .. rank
		local humanoid = modelo:FindFirstChildOfClass("Humanoid")
		local raiz = modelo:FindFirstChild("HumanoidRootPart")
		for _, parte in modelo:GetDescendants() do
			if parte:IsA("BasePart") then
				parte.Anchored = true
				parte.CanCollide = false
			end
		end
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
		local pe = ancora:GetAttribute("FeetY")
		local altura = (if humanoid then humanoid.HipHeight else 2) + (if raiz and raiz:IsA("BasePart") then raiz.Size.Y / 2 else 1)
		local base = if type(pe) == "number" then pe else ancora.Position.Y
		modelo:PivotTo(CFrame.new(ancora.Position.X, base + altura, ancora.Position.Z) * ancora.CFrame.Rotation)
		local placa = Instance.new("BillboardGui")
		placa.Size = UDim2.fromOffset(180, 40)
		placa.StudsOffsetWorldSpace = Vector3.new(0, 4.2, 0)
		placa.MaxDistance = 60
		local texto = Instance.new("TextLabel")
		texto.Size = UDim2.fromScale(1, 1)
		texto.BackgroundTransparency = 1
		texto.Text = string.format("%s\n%d vitórias", nomeDe(userId), vitorias)
		texto.TextColor3 = Color3.fromRGB(242, 213, 143)
		texto.TextStrokeTransparency = 0.35
		texto.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
		texto.TextSize = 16
		texto.Parent = placa
		placa.Parent = raiz or modelo
		modelo.Parent = ancora.Parent
		podio[rank] = { userId = userId, modelo = modelo }
		-- Some o boneco de exemplo daquele degrau.
		for _, parte in CollectionService:GetTagged(ctx.Config.Tags.PlaceholderRig) do
			if parte:IsA("BasePart") and (parte:GetAttribute("Rank") == rank or (parte.Parent and parte.Parent:GetAttribute("Rank") == rank)) then
				parte.Transparency = 1
				parte.CanCollide = false
			end
		end
	end

	local function atualizar()
		for _, placa in CollectionService:GetTagged(ctx.Config.Tags.Leaderboard) do
			local tipo = placa:GetAttribute("BoardType")
			local loja = lojas[tipo]
			if loja then
				local ok, paginas = pcall(loja.GetSortedAsync, loja, false, 5)
				local rows = {}
				if ok and paginas then
					local entradas = paginas:GetCurrentPage()
					for indice, entrada in entradas do
						local userId = tonumber(string.match(entrada.key, "(%d+)$"))
						if userId then
							table.insert(rows, string.format("#%d  %s  •  %d", indice, nomeDe(userId), entrada.value))
							if tipo == "Wins" and indice <= 3 then
								task.spawn(colocarNoPodio, indice, userId, entrada.value)
							end
						end
					end
				end
				if #rows == 0 then
					rows = { if ok then "Nenhuma partida registrada ainda" else "Placar indisponível agora" }
				end
				linhas(placa, rows)
			end
		end
	end
	task.spawn(function()
		while true do
			atualizar()
			task.wait(120)
		end
	end)
end

return Placares
