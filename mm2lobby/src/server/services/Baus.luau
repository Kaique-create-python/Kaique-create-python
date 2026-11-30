--!strict
-- Salão dos baús: cada pedestal tem um prompt que abre a loja no baú certo; a compra é com moedas do jogo e o
-- sorteio acontece aqui no servidor (as chances aparecem na tela antes de abrir). A placa de cada pedestal
-- passa a mostrar o nome e o preço próprios.
local CollectionService = game:GetService("CollectionService")

local Baus = {}

local function escrever(parte: Instance, titulo: string, subtitulo: string)
	local a = parte:FindFirstChild("TitleLabel", true)
	local b = parte:FindFirstChild("SubtitleLabel", true)
	if a and a:IsA("TextLabel") then
		a.Text = titulo
	end
	if b and b:IsA("TextLabel") then
		b.Text = subtitulo
	end
end

function Baus.iniciar(ctx)
	local Itens, Dados = ctx.Itens, ctx.Dados
	local sorteio = Random.new()
	local ultimo: { [Player]: number } = {}

	for _, pad in CollectionService:GetTagged(ctx.Config.Tags.CratePad) do
		local indice = pad:GetAttribute("CrateIndex")
		local bau = type(indice) == "number" and Itens.BAUS[indice] or nil
		if bau and pad:IsA("BasePart") then
			pad:SetAttribute("CrateId", bau.id)
			pad:SetAttribute("PriceCoins", bau.preco)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "AbrirBau"
			prompt.ActionText = "Ver baú"
			prompt.ObjectText = string.format("%s · %d moedas", bau.nome, bau.preco)
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt.Parent = pad
			prompt.Triggered:Connect(function(player)
				ctx.avisar(player, "loja", { bau = bau.id })
			end)
		end
	end
	for _, placa in CollectionService:GetTagged(ctx.Config.Tags.CrateSign) do
		local indice = tonumber(string.match(placa.Name, "(%d+)$"))
		local bau = indice and Itens.BAUS[indice]
		if bau then
			placa:SetAttribute("CrateId", bau.id)
			placa:SetAttribute("PriceCoins", bau.preco)
			placa:SetAttribute("TierName", bau.nome)
			escrever(placa, bau.nome, string.format("%d moedas", bau.preco))
		end
	end

	ctx.registrar("abrirBau", function(player: Player, id: any)
		local bau = type(id) == "string" and Itens.BAU[id] or nil
		local data = Dados.de(player)
		if not bau or not data then
			return
		end
		local agora = os.clock()
		if agora - (ultimo[player] or 0) < 1.2 then
			return
		end
		ultimo[player] = agora
		if data.moedas < bau.preco then
			ctx.toast(player, string.format("Faltam %d moedas para o %s.", bau.preco - data.moedas, bau.nome), "erro")
			return
		end
		local item = Itens.sortear(bau.id, function()
			return sorteio:NextNumber()
		end)
		if not item then
			return
		end
		-- Cobra e entrega no mesmo bloco, sem esperar nada no meio.
		data.moedas -= bau.preco
		data.inventario[item.id] = (data.inventario[item.id] or 0) + 1
		ctx.avisar(player, "bau", { bau = bau.id, item = item.id, quantidade = data.inventario[item.id] })
		Dados.enviar(player)
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		ultimo[player] = nil
	end)
end

return Baus
