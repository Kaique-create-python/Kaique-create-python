--!strict
-- Trocas entre dois jogadores do mesmo servidor. Começam pelo pedido no menu ou sentando frente a frente numa
-- mesa da área de trocas. Cada um põe até 8 itens; qualquer mudança desmarca o "pronto" dos dois; com os dois
-- prontos há 3 s de espera antes de confirmar. Na confirmação o servidor confere de novo os dois inventários e
-- troca tudo num bloco só (sem esperar nada no meio), salva os dois perfis e registra no log.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Trocas = {}
local MAX_ITENS, ESPERA, PEDIDO = 8, 3, 20

function Trocas.iniciar(ctx)
	local Itens, Dados = ctx.Itens, ctx.Dados
	local sessoes: { [string]: any } = {}
	local emSessao: { [Player]: string } = {}
	local pedidos: { [Player]: { de: Player, em: number } } = {}
	local ultimoPedido: { [Player]: number } = {}

	local function oferta(sessao, player: Player)
		return if sessao.a == player then sessao.ofertaA else sessao.ofertaB
	end
	local function outro(sessao, player: Player): Player
		return if sessao.a == player then sessao.b else sessao.a
	end

	local function enviar(sessao)
		for _, player in { sessao.a, sessao.b } do
			local rival = outro(sessao, player)
			ctx.avisar(player, "troca", {
				id = sessao.id, fase = sessao.fase, confirmarEm = sessao.confirmarEm,
				voce = { itens = oferta(sessao, player), pronto = sessao.pronto[player] == true, confirmou = sessao.confirmou[player] == true },
				outro = { nome = rival.DisplayName, userId = rival.UserId, itens = oferta(sessao, rival), pronto = sessao.pronto[rival] == true,
					confirmou = sessao.confirmou[rival] == true },
			})
		end
	end

	local function fechar(sessao, motivo: string?)
		if not sessoes[sessao.id] then
			return
		end
		sessoes[sessao.id] = nil
		for _, player in { sessao.a, sessao.b } do
			if emSessao[player] == sessao.id then
				emSessao[player] = nil
			end
			ctx.avisar(player, "trocaFim", { ok = false, motivo = motivo or "Troca cancelada." })
		end
	end

	local function abrir(a: Player, b: Player)
		if emSessao[a] or emSessao[b] or a == b or not Dados.de(a) or not Dados.de(b) then
			return
		end
		local sessao = {
			id = HttpService:GenerateGUID(false), a = a, b = b, ofertaA = {}, ofertaB = {}, pronto = {}, confirmou = {},
			fase = "montando", confirmarEm = 0,
		}
		sessoes[sessao.id] = sessao
		emSessao[a], emSessao[b] = sessao.id, sessao.id
		enviar(sessao)
	end

	local function daSessao(player: Player, id: any)
		local sessao = type(id) == "string" and sessoes[id] or nil
		if sessao and (sessao.a == player or sessao.b == player) then
			return sessao
		end
		return nil
	end

	local function mexeu(sessao)
		table.clear(sessao.pronto)
		table.clear(sessao.confirmou)
		sessao.fase, sessao.confirmarEm = "montando", 0
	end

	ctx.registrar("trocaPedir", function(player: Player, userId: any)
		local alvo = type(userId) == "number" and Players:GetPlayerByUserId(userId) or nil
		if not alvo or alvo == player or emSessao[player] or emSessao[alvo] then
			return
		end
		if os.clock() - (ultimoPedido[player] or 0) < 4 then
			ctx.toast(player, "Espere um pouco antes de pedir de novo.", "erro")
			return
		end
		ultimoPedido[player] = os.clock()
		pedidos[alvo] = { de = player, em = os.clock() }
		ctx.avisar(alvo, "trocaPedido", { nome = player.DisplayName, userId = player.UserId })
		ctx.toast(player, "Pedido de troca enviado para " .. alvo.DisplayName .. ".", "info")
	end)

	ctx.registrar("trocaResponder", function(player: Player, userId: any, aceitar: any)
		local pedido = pedidos[player]
		pedidos[player] = nil
		if not pedido or pedido.de.UserId ~= userId or os.clock() - pedido.em > PEDIDO or pedido.de.Parent ~= Players then
			return
		end
		if aceitar == true then
			abrir(pedido.de, player)
		else
			ctx.toast(pedido.de, player.DisplayName .. " recusou a troca.", "erro")
		end
	end)

	ctx.registrar("trocaItem", function(player: Player, id: any, itemId: any, delta: any)
		local sessao = daSessao(player, id)
		local item = type(itemId) == "string" and Itens.POR_ID[itemId] or nil
		local data = Dados.de(player)
		if not sessao or not item or item.padrao or not data or (delta ~= 1 and delta ~= -1) then
			return
		end
		local lista = oferta(sessao, player)
		local atual = lista[itemId] or 0
		local total = 0
		for _, n in lista do
			total += n
		end
		if delta == 1 and (atual + 1 > (data.inventario[itemId] or 0) or total >= MAX_ITENS) then
			if atual + 1 > (data.inventario[itemId] or 0) and Dados.ehAdm and Dados.ehAdm(player) then
				ctx.toast(player, "Arma liberada de ADM não entra em troca (só as que você ganhou ou comprou).", "erro")
			end
			return
		end
		lista[itemId] = if atual + delta > 0 then atual + delta else nil
		mexeu(sessao)
		enviar(sessao)
	end)

	ctx.registrar("trocaPronto", function(player: Player, id: any, pronto: any)
		local sessao = daSessao(player, id)
		if not sessao then
			return
		end
		sessao.pronto[player] = pronto == true
		table.clear(sessao.confirmou)
		if sessao.pronto[sessao.a] and sessao.pronto[sessao.b] then
			sessao.fase, sessao.confirmarEm = "contando", workspace:GetServerTimeNow() + ESPERA
		else
			sessao.fase, sessao.confirmarEm = "montando", 0
		end
		enviar(sessao)
	end)

	local function executar(sessao)
		local perfilA, perfilB = Dados.perfil(sessao.a), Dados.perfil(sessao.b)
		if not perfilA or not perfilB then
			fechar(sessao, "Um dos perfis não está ativo.")
			return
		end
		local a, b = perfilA.Data, perfilB.Data
		for id, n in sessao.ofertaA do
			if (a.inventario[id] or 0) < n then
				fechar(sessao, "Os itens mudaram. Troca cancelada.")
				return
			end
		end
		for id, n in sessao.ofertaB do
			if (b.inventario[id] or 0) < n then
				fechar(sessao, "Os itens mudaram. Troca cancelada.")
				return
			end
		end
		-- Bloco atômico: nada aqui espera.
		for id, n in sessao.ofertaA do
			a.inventario[id] -= n
			if a.inventario[id] <= 0 then
				a.inventario[id] = nil
			end
			b.inventario[id] = (b.inventario[id] or 0) + n
		end
		for id, n in sessao.ofertaB do
			b.inventario[id] -= n
			if b.inventario[id] <= 0 then
				b.inventario[id] = nil
			end
			a.inventario[id] = (a.inventario[id] or 0) + n
		end
		for _, tipo in { "faca", "arma" } do
			for _, data in { a, b } do
				local equipado = data.equipado[tipo]
				local item = Itens.POR_ID[equipado]
				if not item or (not item.padrao and (data.inventario[equipado] or 0) < 1) then
					data.equipado[tipo] = Itens.PADRAO[tipo]
				end
			end
		end
		a.trocas += 1
		b.trocas += 1
		sessoes[sessao.id] = nil
		emSessao[sessao.a], emSessao[sessao.b] = nil, nil
		print(string.format("[Lobby] troca %s: %d deu %s; %d deu %s", sessao.id, sessao.a.UserId, HttpService:JSONEncode(sessao.ofertaA),
			sessao.b.UserId, HttpService:JSONEncode(sessao.ofertaB)))
		perfilA:Save()
		perfilB:Save()
		for _, player in { sessao.a, sessao.b } do
			ctx.avisar(player, "trocaFim", { ok = true, motivo = "Troca feita!" })
			Dados.enviar(player)
		end
	end

	ctx.registrar("trocaConfirmar", function(player: Player, id: any)
		local sessao = daSessao(player, id)
		if not sessao or sessao.fase ~= "contando" or workspace:GetServerTimeNow() < sessao.confirmarEm then
			return
		end
		sessao.confirmou[player] = true
		if sessao.confirmou[sessao.a] and sessao.confirmou[sessao.b] then
			executar(sessao)
		else
			enviar(sessao)
		end
	end)

	ctx.registrar("trocaCancelar", function(player: Player, id: any)
		local sessao = daSessao(player, id)
		if sessao then
			fechar(sessao, player.DisplayName .. " cancelou a troca.")
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		pedidos[player] = nil
		ultimoPedido[player] = nil
		local id = emSessao[player]
		if id and sessoes[id] then
			fechar(sessoes[id], player.DisplayName .. " saiu do servidor.")
		end
	end)

	-- Mesas da área de trocas: dois jogadores frente a frente (lados A e B da mesma mesa) abrem a troca.
	local mesas: { [number]: { A: BasePart?, B: BasePart? } } = {}
	for _, pad in CollectionService:GetTagged(ctx.Config.Tags.TradePad) do
		local mesa, lado = pad:GetAttribute("TableIndex"), pad:GetAttribute("Side")
		if type(mesa) == "number" and (lado == "A" or lado == "B") and pad:IsA("BasePart") then
			mesas[mesa] = mesas[mesa] or {}
			mesas[mesa][lado] = pad
			local placa = Instance.new("BillboardGui")
			placa.Name = "Dica"
			placa.Size = UDim2.fromOffset(150, 28)
			placa.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
			placa.MaxDistance = 26
			placa.AlwaysOnTop = false
			local texto = Instance.new("TextLabel")
			texto.Size = UDim2.fromScale(1, 1)
			texto.BackgroundTransparency = 1
			texto.Text = "Fique aqui para trocar"
			texto.TextColor3 = Color3.fromRGB(242, 213, 143)
			texto.TextStrokeTransparency = 0.4
			texto.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold)
			texto.TextSize = 15
			texto.Parent = placa
			placa.Parent = pad
		end
	end
	local function quemEsta(pad: BasePart?): Player?
		if not pad then
			return nil
		end
		for _, player in Players:GetPlayers() do
			local raiz = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if raiz and raiz:IsA("BasePart") then
				local d = raiz.Position - pad.Position
				if Vector2.new(d.X, d.Z).Magnitude < 3.4 and math.abs(d.Y) < 5 then
					return player
				end
			end
		end
		return nil
	end
	local juntos: { [string]: number } = {}
	local acumulado = 0
	RunService.Heartbeat:Connect(function(dt)
		acumulado += dt
		if acumulado < 0.5 then
			return
		end
		acumulado = 0
		for indice, mesa in mesas do
			local a, b = quemEsta(mesa.A), quemEsta(mesa.B)
			if a and b and a ~= b and not emSessao[a] and not emSessao[b] then
				local chave = indice .. ":" .. a.UserId .. ":" .. b.UserId
				juntos[chave] = (juntos[chave] or 0) + 1
				if juntos[chave] == 3 then
					abrir(a, b)
				end
			else
				for chave in juntos do
					if string.sub(chave, 1, #tostring(indice) + 1) == indice .. ":" then
						juntos[chave] = nil
					end
				end
			end
		end
	end)
end

return Trocas
