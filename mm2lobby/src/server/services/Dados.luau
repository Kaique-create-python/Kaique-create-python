--!strict
-- Perfis dos jogadores com o ProfileStore (sessão travada: um servidor por vez é dono dos dados; autosave a cada
-- 300 s, que é a perda máxima numa queda; salva na saída e ao fechar o servidor). Se o perfil não carregar, o
-- jogador é desconectado com aviso: nunca joga sobre um perfil vazio.
local Players = game:GetService("Players")
local ProfileStore = require(script.Parent.Parent:WaitForChild("Modules"):WaitForChild("ProfileStore"))

local VERSAO = 1
local MODELO = {
	versao = VERSAO,
	moedas = 500,
	inventario = {} :: { [string]: number },
	equipado = { faca = "faca_cozinha", arma = "revolver_servico" },
	stats = { vitorias = 0, assassino = 0, xerife = 0 },
	obby = { melhor = 0, premioEm = 0 },
	segredos = {} :: { [string]: boolean },
	diaria = { em = 0, sequencia = 0 },
	trocas = 0,
	especiais = {} :: { [string]: boolean }, -- itens que um ADM deu (ex.: boneco = true)
	habilidades = {} :: { [string]: boolean }, -- habilidades compradas (o ADM tem todas sem comprar)
	habilidade = "", -- a equipada ("" = nenhuma)
}

local Dados = {}
local perfis: { [Player]: any } = {}
local prontos: { (Player) -> () } = {}
local loja = ProfileStore.New("LobbyJogadores_v1", MODELO)

function Dados.perfil(player: Player)
	local profile = perfis[player]
	return if profile and profile:IsActive() then profile else nil
end

function Dados.de(player: Player)
	local profile = Dados.perfil(player)
	return if profile then profile.Data else nil
end

function Dados.aoCarregar(fn: (Player) -> ())
	table.insert(prontos, fn)
	for player in perfis do
		task.spawn(fn, player)
	end
end

function Dados.iniciar(ctx)
	Dados.ctx = ctx
	local Itens = ctx.Itens

	-- ADM tem todas as facas e revólveres liberados (sem estar no perfil: não dá para trocar o que não é dele de fato).
	local function ehAdm(player: Player): boolean
		local Especiais = ctx.Especiais
		return Especiais ~= nil and Especiais.ehAdm ~= nil and Especiais.ehAdm(player) == true
	end
	Dados.ehAdm = ehAdm

	-- O que o cliente precisa para desenhar a interface (nunca é o cliente que manda valores para salvar).
	function Dados.enviar(player: Player)
		local data = Dados.de(player)
		if not data then
			return
		end
		player:SetAttribute("LobbyMoedas", data.moedas)
		local inventario = data.inventario
		if ehAdm(player) then
			inventario = table.clone(data.inventario)
			for id, item in Itens.POR_ID do
				if not item.padrao and (inventario[id] or 0) < 1 then
					inventario[id] = 1
				end
			end
		end
		ctx.avisar(player, "estado", {
			moedas = data.moedas, inventario = inventario, equipado = data.equipado, segredos = data.segredos,
			obby = data.obby, diaria = data.diaria, stats = data.stats,
		})
	end

	function Dados.dar(player: Player, quantia: number, motivo: string)
		local data = Dados.de(player)
		if not data or quantia <= 0 then
			return
		end
		data.moedas += math.floor(quantia)
		ctx.avisar(player, "moedas", { quantia = math.floor(quantia), motivo = motivo })
		Dados.enviar(player)
	end

	local function carregar(player: Player)
		local profile = loja:StartSessionAsync("User_" .. player.UserId, {
			Cancel = function()
				return player.Parent ~= Players
			end,
		})
		if profile == nil then
			player:Kick("Não deu para carregar seus dados agora. Entre de novo em alguns instantes.")
			return
		end
		if (profile.Data.versao or 0) > VERSAO then
			profile:EndSession()
			player:Kick("Este servidor está desatualizado. Entre de novo.")
			return
		end
		profile:AddUserId(player.UserId)
		profile:Reconcile()
		profile.OnSessionEnd:Connect(function()
			perfis[player] = nil
			player:Kick("Seus dados foram abertos em outro servidor. Entre de novo.")
		end)
		if player.Parent ~= Players then
			profile:EndSession()
			return
		end
		-- Itens que saíram do catálogo voltam como moedas (nunca somem calados).
		for id, quantidade in profile.Data.inventario do
			if not Itens.POR_ID[id] then
				profile.Data.inventario[id] = nil
				profile.Data.moedas += 100 * quantidade
			end
		end
		perfis[player] = profile
		Dados.enviar(player)
		for _, fn in prontos do
			task.spawn(fn, player)
		end
	end

	Players.PlayerAdded:Connect(carregar)
	for _, player in Players:GetPlayers() do
		task.spawn(carregar, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local profile = perfis[player]
		perfis[player] = nil
		if profile then
			profile:EndSession()
		end
	end)

	-- O cliente pede o estado quando a interface fica pronta (o primeiro aviso pode ter chegado antes).
	ctx.registrar("sincronizar", function(player: Player)
		Dados.enviar(player)
	end)

	ctx.registrar("equipar", function(player: Player, id: any)
		local data = Dados.de(player)
		local item = type(id) == "string" and Itens.POR_ID[id] or nil
		if not data or not item then
			return
		end
		if not item.padrao and (data.inventario[id] or 0) < 1 and not ehAdm(player) then
			return
		end
		data.equipado[item.tipo] = id
		Dados.enviar(player)
	end)

	-- Recompensa diária: a cada 20 h; voltando em até 48 h a sequência sobe (até 7 dias).
	ctx.registrar("diaria", function(player: Player)
		local data = Dados.de(player)
		if not data then
			return
		end
		local agora = os.time()
		local espera = ctx.Config.Economia.diariaHoras * 3600
		if agora - data.diaria.em < espera then
			local falta = espera - (agora - data.diaria.em)
			ctx.toast(player, string.format("Próxima recompensa em %dh%02d.", falta // 3600, (falta % 3600) // 60), "erro")
			return
		end
		local tabela = ctx.Config.Economia.diaria
		data.diaria.sequencia = if agora - data.diaria.em < 48 * 3600 then math.min(#tabela, data.diaria.sequencia + 1) else 1
		data.diaria.em = agora
		Dados.dar(player, tabela[data.diaria.sequencia], string.format("Recompensa diária, dia %d", data.diaria.sequencia))
	end)
end

return Dados
