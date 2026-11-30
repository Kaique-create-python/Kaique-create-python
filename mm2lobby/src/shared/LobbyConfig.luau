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
	Maps = { "Mansão Sombria", "Expresso Meia-Noite", "Fábrica Abandonada" },

	-- Ciclo do lobby (enquanto as partidas não existem, o mapa votado é anunciado e o ciclo recomeça).
	Rodada = { intermissao = 25, anuncio = 6, partida = 8, minimoJogadores = 2 },

	-- Moedas: saldo inicial, prêmio diário (a cada 20 h, com sequência) e o obby (a cada 5 min).
	Economia = { inicial = 500, diaria = { 100, 120, 140, 160, 200, 240, 300 }, diariaHoras = 20, obby = 25, obbyMinutos = 5 },

	-- Segredos: cada um paga uma vez por conta.
	Segredos = {
		estante = { nome = "Passagem da estante", premio = 100 },
		porao = { nome = "Sala do detetive", premio = 150 },
		campanario = { nome = "Mirante do campanário", premio = 100 },
	},

	Leaderboards = { "Wins", "Murderer", "Sheriff" },
}

return table.freeze(LobbyConfig)
