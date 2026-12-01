--!strict
-- Configuração do lobby: caminhos, tags que a montagem do mapa já deixou nas peças, tempos e prêmios.
-- (O mapa veio com tags MM2_*; os nomes ficam porque os scripts e a cena dependem deles. O que aparece para o
-- jogador usa nomes próprios.)

local LobbyConfig = {
	UniverseId = 10774214423,
	PlaceId = 122033314086516,

	Paths = {
		LobbyRoot = "Workspace.Lobby",
		SpawnsFolder = "Workspace.Lobby.Spawns",
		VotingStage = "Workspace.Lobby.VotingStage",
		CrateShowroom = "Workspace.Lobby.CrateShowroom",
		TradingLounge = "Workspace.Lobby.TradingLounge",
		HallOfFame = "Workspace.Lobby.HallOfFame",
		WaitingObby = "Workspace.Lobby.WaitingObby",
		SecretRoom = "Workspace.Lobby.SecretDetectiveRoom",
	},

	Tags = {
		LobbySpawn = "MM2_LobbySpawn",
		VotePad = "MM2_VotePad",
		MapBoard = "MM2_MapBoard",
		RoundStatusBoard = "MM2_RoundStatusBoard",
		CratePad = "MM2_CratePad",
		CrateSign = "MM2_CrateSign",
		TradePad = "MM2_TradePad",
		Leaderboard = "MM2_Leaderboard",
		PodiumAnchor = "MM2_PodiumAnchor",
		PlaceholderRig = "MM2_PlaceholderRig",
		ObbyStartPad = "MM2_ObbyStartPad",
		ObbyPlatform = "MM2_ObbyPlatform",
		ObbyFinishPad = "MM2_ObbyFinishPad",
		SecretRoomPad = "MM2_SecretRoomPad",
		FloatingProp = "MM2_FloatingProp",
		ClockHand = "MM2_ClockHand",
		Bench = "Lobby_Assento",
	},

	VotingSlots = { 1, 2, 3 },
	-- As três opções do palco são a mesma vila com luz diferente.
	Maps = { "Vila ao Entardecer", "Vila à Meia-Noite", "Vila na Neblina" },

	-- Ciclo do lobby: intermissão com votação, anúncio (o mapa é copiado), partida e resultado.
	Rodada = { intermissao = 80, anuncio = 6, resultados = 8, minimoJogadores = 2 },

	-- Bots: com menos de "ate" jogadores de verdade, a partida completa com bots até "total" participantes (sozinho:
	-- você contra 5 bots). Mesmas regras dos jogadores; não ganham moedas nem entram no placar. reacao = segundos que
	-- o xerife bot demora para atirar depois de ver a faca; erroMira = studs de erro do tiro dele; calma = segundos do
	-- começo em que o assassino bot só passeia (dá tempo de todo mundo se espalhar).
	Bots = {
		ate = 4, total = 6, alcanceVisao = 70, reacao = { 0.7, 1.4 }, erroMira = 2.2, velocidadeAssassino = 15, calma = 6,
		nomes = { "Lia", "Téo", "Nina", "Davi", "Bia", "Rui", "Malu", "Caio", "Iara", "Noé", "Zeca", "Lara" },
	},

	-- Partida: tempos, recargas, alcances e prêmios. mapas[slot] é o nome do Model em ServerStorage.Mapas.
	Partida = {
		duracao = 360, duracaoTreino = 75, maxMoedas = 40, moedasNoMapa = 22, moedaIntervalo = 1.6,
		recargaGolpe = 0.9, recargaLancar = 3.5, recargaTiro = 2.6, alcanceGolpe = 5.5, velocidadeFaca = 120, alcanceFaca = 220, alcanceTiro = 320,
		ajudaMira = 5,
		premioVitoria = 20, premioXerife = 30,
		mapas = { "Vilarejo", "Vilarejo", "Vilarejo" },
		iluminacao = {
			{ ClockTime = 17.7, Brightness = 2.4 },
			{ ClockTime = 0.4, Brightness = 1.2, ["Atmosphere.Density"] = 0.36 },
			{ ClockTime = 7.2, Brightness = 1.6, ["Atmosphere.Density"] = 0.62, ["Atmosphere.Haze"] = 3 },
		},
	},

	-- Moedas: saldo inicial, prêmio diário (a cada 20 h, com sequência) e o obby (a cada 5 min).
	Economia = { inicial = 500, diaria = { 100, 120, 140, 160, 200, 240, 300 }, diariaHoras = 20, obby = 25, obbyMinutos = 5 },

	-- Segredos: cada um paga uma vez por conta.
	Segredos = {
		estante = { nome = "Passagem da estante", premio = 100 },
		porao = { nome = "Sala do detetive", premio = 150 },
		campanario = { nome = "Mirante do campanário", premio = 100 },
	},

	Leaderboards = { "Wins", "Murderer", "Sheriff" },

	-- Sons enviados para a conta do dono pela Open Cloud (tools/subir_assets.py, ids em assets/ids.json):
	-- tiro = "gunshot" (Dragon Studio, Pixabay), corte = "slashkut" (freesound_community, Pixabay), pato = o chiado do pato de
	-- borracha que o dono mandou. Os outros são da biblioteca licenciada do Roblox (Pro Sound Effects).
	Sons = {
		tiro = 92489548043250, corte = 94455718694816, lancar = 9126229280, queda = 9113480915, pegar = 9116357621, moeda = 9113849492,
		bonecoPop = 9117848644, bonecoNeve = 9119311802, bonecoChao = 9119310905, pato = 117649607669179,
	},

	-- Habilidades (aba no menu, como as do clássico de mistério): compra com moedas (o ADM tem todas), equipa uma e usa
	-- na partida pelo botão ao lado do "Lançar" (F no PC). duracao e recarga em segundos; quem = papéis que podem usar
	-- (no treino, sozinho no servidor, todas valem).
	Habilidades = {
		ordem = { "velocidade", "raiox", "fantasma", "pato" },
		lista = {
			velocidade = { nome = "Velocidade", texto = "Corre bem mais rápido por uns segundos e deixa um rastro de luz por onde passa.",
				duracao = 5, recarga = 30, preco = 300, ganho = 11, quem = { "assassino", "xerife", "heroi" } },
			raiox = { nome = "Raio-X", texto = "Vê todo mundo através das paredes. Só você vê o contorno.", duracao = 8, recarga = 35, preco = 450,
				quem = { "assassino", "xerife", "heroi" } },
			fantasma = { nome = "Fantasma", texto = "Fica invisível: some o corpo, a arma e o nome. Na sua tela você se vê meio transparente.",
				duracao = 6, recarga = 40, preco = 600, quem = { "assassino", "xerife", "heroi" } },
			pato = { nome = "Pato de Borracha",
				texto = "Lança um pato que segue quem está mais perto da sua mira e chia a cada pulo. A pessoa fica marcada para você enquanto ele segue.",
				duracao = 7, recarga = 30, preco = 900, quem = { "assassino" }, alcance = 90, volume = 0.32 },
		},
	},

	-- ADM: o dono do jogo (ou cargo 254+ no grupo dono) e os ids abaixo. Só eles abrem o painel de dar itens.
	Admins = {} :: { number },

	-- Itens especiais. Bob Místico: o boneco de neve do desenho (malha do GLB enviada pela Open Cloud), carregado
	-- no peito; tocar atira o nariz de cenoura, que derruba quem acertar (sem dano, só no lobby).
	Especiais = {
		modeloBoneco = 123672057912884, alturaBoneco = 3.1, posicaoBoneco = { 0, 0.9, -1.15 },
		-- A cenoura voa no celular de cada um: maior que o nariz (tamanhoCenoura) e mais lenta para dar para ver.
		recargaBoneco = 0.7, velocidadeCenoura = 72, quedaCenoura = 24, alcanceCenoura = 240, tamanhoCenoura = 2.2, empurrao = 58, pulo = 34,
		tombo = 1.2,
	},
}

return table.freeze(LobbyConfig)
