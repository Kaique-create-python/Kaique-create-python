-- Monta dist/lobby.rbxl: o mapa da Gemini (base/lobby_gemini.rbxl) com os scripts do lobby nas pastas que ele já
-- tem. Uso (da pasta mm2lobby): lune run tools/build_place.luau
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Instance = roblox.Instance

local game = roblox.deserializePlace(fs.readFile("base/lobby_gemini.rbxl"))

local function pasta(pai, nome: string)
	local f = pai:FindFirstChild(nome)
	if not f then
		f = Instance.new("Folder")
		f.Name = nome
		f.Parent = pai
	end
	return f
end
-- Cria (ou troca o código de) um script com o conteúdo do arquivo.
local function script(classe: string, pai, nome: string, arquivo: string)
	local s = pai:FindFirstChild(nome)
	if s and s.ClassName ~= classe then
		s:Destroy()
		s = nil
	end
	if not s then
		s = Instance.new(classe)
		s.Name = nome
		s.Parent = pai
	end
	s.Source = fs.readFile(arquivo)
	return s
end

-- ReplicatedStorage.Shared (o mapa já tem Shared/Config/LobbyConfig da Gemini: a versão daqui substitui)
local shared = pasta(game:GetService("ReplicatedStorage"), "Shared")
local config = pasta(shared, "Config")
script("ModuleScript", config, "LobbyConfig", "src/shared/LobbyConfig.luau")
script("ModuleScript", config, "Itens", "src/shared/Itens.luau")
script("ModuleScript", pasta(shared, "Modules"), "Modelos", "src/shared/Modelos.luau")
script("ModuleScript", pasta(shared, "Modules"), "Poses", "src/shared/Poses.luau")
local studUI = pasta(shared, "StudUI")
script("ModuleScript", studUI, "StudMotion", "src/shared/StudUI/StudMotion.luau")
script("ModuleScript", pasta(shared, "MansaoUI"), "Mansao", "src/shared/MansaoUI/Mansao.luau")

-- ServerScriptService.Server: Main + Modules/ProfileStore + Services/*
local server = pasta(game:GetService("ServerScriptService"), "Server")
script("Script", server, "Main", "src/server/Main.server.luau")
script("ModuleScript", pasta(server, "Modules"), "ProfileStore", "src/server/ProfileStore.luau")
local servicos = pasta(server, "Services")
for _, nome in { "Dados", "Especiais", "Habilidades", "Placares", "Partida", "Bots", "Rodada", "Baus", "Trocas", "Obby", "Segredos", "Assentos", "Atualizacao" } do
	script("ModuleScript", servicos, nome, "src/server/services/" .. nome .. ".luau")
end

-- StarterPlayerScripts.Client.UI.LobbyUI (+ Telas dentro)
local jogador = game:GetService("StarterPlayer"):FindFirstChildOfClass("StarterPlayerScripts")
local ui = pasta(pasta(jogador, "Client"), "UI")
local lobbyUI = script("LocalScript", ui, "LobbyUI", "src/client/LobbyUI.client.luau")
script("ModuleScript", lobbyUI, "Telas", "src/client/Telas.luau")
script("LocalScript", pasta(pasta(jogador, "Client"), "Controllers"), "Ambiente", "src/client/Ambiente.client.luau")
script("LocalScript", pasta(pasta(jogador, "Client"), "Controllers"), "Partida", "src/client/Partida.client.luau")

-- =====================================================================================================
-- Mapa: passagem secreta, bancos e gráficos
-- =====================================================================================================
local CFrame, Vector3, Color3, Enum = roblox.CFrame, roblox.Vector3, roblox.Color3, roblox.Enum
local RGB = Color3.fromRGB
local lobby = game.Workspace:FindFirstChild("Lobby")
assert(lobby, "o mapa não tem Workspace.Lobby")

local function peca(pai, nome: string, tamanho, cf, cor, material, p)
	p = p or {}
	local x = Instance.new(p.Classe or "Part")
	x.Name = nome
	x.Anchored = true
	x.Size = tamanho
	x.CFrame = cf
	x.Color = cor
	x.Material = material
	x.TopSurface = Enum.SurfaceType.Smooth
	x.BottomSurface = Enum.SurfaceType.Smooth
	x.CanCollide = p.Colide ~= false
	x.CanTouch = p.Toque == true
	x.CanQuery = p.Consulta ~= false
	x.CastShadow = p.Sombra ~= false
	x.Transparency = p.Transparencia or 0
	if p.Forma then
		x.Shape = p.Forma
	end
	x.Parent = pai
	return x
end
-- Caixa por cantos (x1..x2, y1..y2, z1..z2), sem rotação.
local function caixa(pai, nome, x1, x2, y1, y2, z1, z2, cor, material, p)
	return peca(pai, nome, Vector3.new(x2 - x1, y2 - y1, z2 - z1), CFrame.new((x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2), cor, material, p)
end
local function luz(pai, cor, alcance: number, brilho: number)
	local l = Instance.new("PointLight")
	l.Color = cor
	l.Range = alcance
	l.Brightness = brilho
	l.Shadows = true
	l.Parent = pai
	return l
end

-- Bancos: dois assentos invisíveis em cada banco (o servidor põe o prompt "Sentar").
local assentos = 0
for _, colisor in lobby:GetDescendants() do
	if colisor:IsA("BasePart") and colisor.Name == "SeatCollider" then
		for _, dx in { -1.7, 1.7 } do
			local a = peca(colisor.Parent, "Assento", Vector3.new(2, 0.2, 1.6), colisor.CFrame * CFrame.new(dx, 0.15, 0), RGB(90, 60, 40),
				Enum.Material.Wood, { Classe = "Seat", Colide = false, Transparencia = 1, Sombra = false })
			a:AddTag("Lobby_Assento")
			assentos += 1
		end
	end
end

-- Estante do porão vira um Model que o servidor move; um livro vermelho é o gatilho.
local porao = lobby:FindFirstChild("SecretDetectiveRoom")
assert(porao, "o mapa não tem SecretDetectiveRoom")
local estante = Instance.new("Model")
estante.Name = "EstanteSecreta"
local livros = {}
for _, d in porao:GetDescendants() do
	if d:IsA("BasePart") then
		local c = d.CFrame.Position
		if c.X > -32.6 and c.X < -30.2 and c.Z > -78.6 and c.Z < -63.4 and c.Y > -14 and c.Y < -3.6 then
			d.Parent = estante
			if string.find(d.Name, "^Book_") then
				table.insert(livros, d)
			end
		end
	end
end
estante.Parent = porao
estante.PrimaryPart = estante:FindFirstChild("BookcaseBack")
-- O livro da prateleira do meio mais perto da porta (z -75).
local alvo, melhor = nil, math.huge
for _, livro in livros do
	local c = livro.CFrame.Position
	local nota = math.abs(c.Y - (-8.4)) * 4 + math.abs(c.Z - (-75))
	if nota < melhor then
		alvo, melhor = livro, nota
	end
end
assert(alvo, "não achei os livros da estante")
alvo.Name = "LivroSecreto"
alvo.Color = RGB(165, 24, 32)
alvo.Material = Enum.Material.Fabric
alvo.CFrame = alvo.CFrame * CFrame.new(-0.12, 0, 0)

-- Porta na parede leste do porão (z -77,5 a -72,5; do chão -14 até -6).
local paredeE = porao:FindFirstChild("CellarWallE")
assert(paredeE, "não achei CellarWallE")
local function pedaco(nome, y1, y2, z1, z2)
	local x = paredeE:Clone()
	x.Name = nome
	x.Size = Vector3.new(1.6, y2 - y1, z2 - z1)
	x.CFrame = CFrame.new(-29.5, (y1 + y2) / 2, (z1 + z2) / 2)
	x.Parent = porao
end
pedaco("CellarWallE_Sul", -14.5, -1.5, -72.5, -55.5)
pedaco("CellarWallE_Norte", -14.5, -1.5, -85.5, -77.5)
pedaco("CellarWallE_Verga", -6, -1.5, -77.5, -72.5)
pedaco("CellarWallE_Soleira", -14.5, -14, -77.5, -72.5)
paredeE:Destroy()

-- Túnel até embaixo da torre, corredor e a sala do elevador.
local passagem = Instance.new("Folder")
passagem.Name = "PassagemSecreta"
passagem.Parent = lobby
local PEDRA, TIJOLO, CHAO = RGB(92, 88, 84), RGB(110, 74, 62), RGB(70, 66, 62)
local tunel = Instance.new("Folder")
tunel.Name = "Tunel"
tunel.Parent = passagem
caixa(tunel, "Chao", -28.7, 3.5, -15, -14, -78.5, -71.5, CHAO, Enum.Material.Cobblestone)
caixa(tunel, "ParedeSul", -28.7, 3.5, -14, -6, -72.5, -71.5, TIJOLO, Enum.Material.Brick)
caixa(tunel, "ParedeNorte", -28.7, -2.5, -14, -6, -78.5, -77.5, TIJOLO, Enum.Material.Brick)
caixa(tunel, "Fundo", 2.5, 3.5, -14, -6, -77.5, -72.5, TIJOLO, Enum.Material.Brick)
caixa(tunel, "Teto", -28.7, 3.5, -6, -5, -78.5, -71.5, PEDRA, Enum.Material.Slate)
caixa(tunel, "CorredorChao", -3.5, 3.5, -15, -14, -83, -78.5, CHAO, Enum.Material.Cobblestone)
caixa(tunel, "CorredorOeste", -3.5, -2.5, -14, -6, -83, -77.5, TIJOLO, Enum.Material.Brick)
caixa(tunel, "CorredorLeste", 2.5, 3.5, -14, -6, -83, -77.5, TIJOLO, Enum.Material.Brick)
caixa(tunel, "CorredorTeto", -3.5, 3.5, -6, -5, -83, -78.5, PEDRA, Enum.Material.Slate)
caixa(tunel, "SalaChao", -8, 8, -15, -14, -97, -83, CHAO, Enum.Material.Cobblestone)
caixa(tunel, "SalaSulOeste", -8, -2.5, -14, -4, -84, -83, PEDRA, Enum.Material.Slate)
caixa(tunel, "SalaSulLeste", 2.5, 8, -14, -4, -84, -83, PEDRA, Enum.Material.Slate)
caixa(tunel, "SalaSulVerga", -2.5, 2.5, -6, -4, -84, -83, PEDRA, Enum.Material.Slate)
caixa(tunel, "SalaNorte", -8, 8, -14, -4, -97, -96, PEDRA, Enum.Material.Slate)
caixa(tunel, "SalaOeste", -8, -7, -14, -4, -96, -84, PEDRA, Enum.Material.Slate)
caixa(tunel, "SalaLeste", 7, 8, -14, -4, -96, -84, PEDRA, Enum.Material.Slate)
caixa(tunel, "SalaTeto", -8, 8, -4, -3, -97, -83, PEDRA, Enum.Material.Slate)
-- Tochas no túnel e na sala.
local FOGO = RGB(255, 170, 90)
for i, x in { -24, -15, -6 } do
	local suporte = caixa(tunel, "Tocha_" .. i, x - 0.25, x + 0.25, -9.6, -8.4, -72.5 - 0.5, -72.5, RGB(40, 30, 22), Enum.Material.Wood, { Colide = false })
	local chama = peca(tunel, "Chama_" .. i, Vector3.new(0.35, 0.5, 0.35), CFrame.new(x, -8.1, -72.75), FOGO, Enum.Material.Neon, { Colide = false, Sombra = false })
	luz(chama, FOGO, 16, 1.4)
	local fogo = Instance.new("Fire")
	fogo.Size, fogo.Heat = 1.2, 4
	fogo.Parent = chama
	local _ = suporte
end
local lampiao = peca(tunel, "Lampiao", Vector3.new(0.8, 1, 0.8), CFrame.new(0, -4.6, -90), FOGO, Enum.Material.Neon, { Colide = false, Sombra = false })
luz(lampiao, FOGO, 22, 1.6)

-- Elevador velho (gaiola) na sala; alavanca ao lado.
local GRADE = RGB(52, 48, 46)
for _, x in { -2.5, 2.5 } do
	caixa(tunel, "GaiolaPilar", x - 0.2, x + 0.2, -14, -4, -94.2, -93.8, GRADE, Enum.Material.Metal)
	caixa(tunel, "GaiolaPilar", x - 0.2, x + 0.2, -14, -4, -88.2, -87.8, GRADE, Enum.Material.Metal)
end
for i = 0, 6 do
	local z = -94 + i
	caixa(tunel, "GaiolaBarra", -2.6, -2.4, -14, -4, z - 0.06, z + 0.06, GRADE, Enum.Material.Metal, { Colide = false })
	caixa(tunel, "GaiolaBarra", 2.4, 2.6, -14, -4, z - 0.06, z + 0.06, GRADE, Enum.Material.Metal, { Colide = false })
end
caixa(tunel, "GaiolaPiso", -2.5, 2.5, -14, -13.7, -94, -88, RGB(80, 60, 40), Enum.Material.WoodPlanks)

local function alavanca(nome: string, cf)
	local base = peca(passagem, nome, Vector3.new(1, 1.4, 0.4), cf, RGB(60, 56, 54), Enum.Material.Metal)
	peca(passagem, nome .. "_Cabo", Vector3.new(0.18, 1.5, 0.18), cf * CFrame.new(0, 0.6, -0.4) * CFrame.Angles(math.rad(-30), 0, 0),
		RGB(120, 30, 30), Enum.Material.Metal, { Colide = false })
	return base
end
alavanca("AlavancaTunel", CFrame.new(-26.5, -10.5, -72.7) * CFrame.Angles(0, math.rad(180), 0))
alavanca("AlavancaElevador", CFrame.new(4, -11, -87.8))

-- Chegadas (invisíveis), alçapão e o começo da tirolesa no campanário.
peca(passagem, "ChegadaTunel", Vector3.new(3, 0.2, 3), CFrame.new(0, -13.8, -90.5), RGB(255, 255, 255), Enum.Material.SmoothPlastic,
	{ Colide = false, Transparencia = 1, Consulta = false })
peca(passagem, "ChegadaCampanario", Vector3.new(3, 0.2, 3), CFrame.new(0, 69.6, -84), RGB(255, 255, 255), Enum.Material.SmoothPlastic,
	{ Colide = false, Transparencia = 1, Consulta = false })
peca(passagem, "AlcapaoCampanario", Vector3.new(3, 0.25, 3), CFrame.new(6, 69.52, -94), RGB(96, 66, 42), Enum.Material.WoodPlanks)
caixa(passagem, "AlcapaoArgola", 5.6, 6.4, 69.65, 69.75, -93.5, -93.3, RGB(60, 56, 54), Enum.Material.Metal, { Colide = false })

local DE, ATE = Vector3.new(0, 77, -79.4), Vector3.new(0, 8.2, -23.6)
local inicio = peca(passagem, "TirolesaInicio", Vector3.new(2.4, 0.3, 2.4), CFrame.new(0, 69.55, -81), RGB(150, 120, 70), Enum.Material.DiamondPlate)
inicio:SetAttribute("De", DE)
inicio:SetAttribute("Ate", ATE)
local CORDA = RGB(120, 92, 60)
local comprimento = (ATE - DE).Magnitude
peca(passagem, "Corda", Vector3.new(0.16, 0.16, comprimento), CFrame.lookAt((DE + ATE) / 2, ATE), CORDA, Enum.Material.Fabric,
	{ Colide = false, Consulta = false, Sombra = false })
caixa(passagem, "GanchoTopo", -0.12, 0.12, DE.Y - 0.1, 77.8, -79.52, -79.28, RGB(60, 56, 54), Enum.Material.Metal, { Colide = false })
-- Cavalete no pátio: dois postes e a travessa onde a corda termina (o jogador passa por baixo).
for _, x in { -2.6, 2.6 } do
	caixa(passagem, "CavalePoste", x - 0.3, x + 0.3, 0, ATE.Y + 0.5, ATE.Z - 0.3, ATE.Z + 0.3, RGB(96, 66, 42), Enum.Material.Wood)
end
caixa(passagem, "CavaleTravessa", -2.9, 2.9, ATE.Y + 0.2, ATE.Y + 0.7, ATE.Z - 0.3, ATE.Z + 0.3, RGB(96, 66, 42), Enum.Material.Wood)

-- Gráficos: luz Future com reflexos, pôr do sol, raios de sol, névoa leve.
local Lighting = game.Lighting
Lighting.Technology = Enum.Technology.Future
Lighting.EnvironmentDiffuseScale = 0.5
Lighting.EnvironmentSpecularScale = 0.75
Lighting.ClockTime = 18.3
Lighting.Brightness = 2.4
Lighting.ShadowSoftness = 0.25
local atmosfera = Lighting:FindFirstChildOfClass("Atmosphere")
if atmosfera then
	atmosfera.Density = 0.3
	atmosfera.Haze = 1.3
	atmosfera.Glare = 0.35
	atmosfera.Color = RGB(255, 205, 170)
	atmosfera.Decay = RGB(110, 90, 130)
end
local brilho = Lighting:FindFirstChildOfClass("BloomEffect")
if brilho then
	brilho.Intensity, brilho.Size, brilho.Threshold = 0.6, 24, 1.6
end
local cor = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
if cor then
	cor.Contrast, cor.Saturation, cor.TintColor = 0.08, 0.1, RGB(255, 244, 232)
end
if not Lighting:FindFirstChildOfClass("SunRaysEffect") then
	local raios = Instance.new("SunRaysEffect")
	raios.Intensity, raios.Spread = 0.07, 0.6
	raios.Parent = Lighting
end

-- Ambiente: névoa da fonte, vaga-lumes no jardim e sons.
local ambiente = Instance.new("Folder")
ambiente.Name = "Ambiente"
ambiente.Parent = lobby
local nevoa = peca(ambiente, "NevoaFonte", Vector3.new(14, 1, 14), CFrame.new(0, 2.2, 0), RGB(255, 255, 255), Enum.Material.SmoothPlastic,
	{ Colide = false, Transparencia = 1, Consulta = false, Sombra = false })
local p = Instance.new("ParticleEmitter")
p.Texture = "rbxasset://textures/particles/smoke_main.dds"
p.Color = roblox.ColorSequence.new(RGB(210, 230, 255))
p.Transparency = roblox.NumberSequence.new({ roblox.NumberSequenceKeypoint.new(0, 0.92), roblox.NumberSequenceKeypoint.new(0.4, 0.82),
	roblox.NumberSequenceKeypoint.new(1, 1) })
p.Size = roblox.NumberSequence.new(3, 6)
p.Lifetime = roblox.NumberRange.new(3, 5)
p.Rate = 5
p.Speed = roblox.NumberRange.new(0.5, 1.2)
p.SpreadAngle = roblox.Vector2.new(40, 40)
p.LightInfluence = 0.6
p.Shape = Enum.ParticleEmitterShape.Box
p.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
p.Parent = nevoa
local zonas = { Vector3.new(-30, 3, -30), Vector3.new(30, 3, -30), Vector3.new(-30, 3, 30), Vector3.new(30, 3, 30) }
for i, c in zonas do
	local z = peca(ambiente, "VagaLumes_" .. i, Vector3.new(22, 4, 22), CFrame.new(c), RGB(255, 255, 255), Enum.Material.SmoothPlastic,
		{ Colide = false, Transparencia = 1, Consulta = false, Sombra = false })
	local v = Instance.new("ParticleEmitter")
	v.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	v.Color = roblox.ColorSequence.new(RGB(220, 255, 140))
	v.LightEmission, v.LightInfluence = 1, 0
	v.Size = roblox.NumberSequence.new({ roblox.NumberSequenceKeypoint.new(0, 0), roblox.NumberSequenceKeypoint.new(0.2, 0.22),
		roblox.NumberSequenceKeypoint.new(0.8, 0.22), roblox.NumberSequenceKeypoint.new(1, 0) })
	v.Lifetime = roblox.NumberRange.new(4, 7)
	v.Rate = 3
	v.Speed = roblox.NumberRange.new(0.3, 0.8)
	v.SpreadAngle = roblox.Vector2.new(180, 180)
	v.Shape = Enum.ParticleEmitterShape.Box
	v.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	v.Parent = z
end
local function som(pai, nome: string, id: number, volume: number, alcance: number)
	local s = Instance.new("Sound")
	s.Name = nome
	s.SoundId = "rbxassetid://" .. id
	s.Volume = volume
	s.Looped = true
	s.Playing = true
	s.RollOffMaxDistance = alcance
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.Parent = pai
end
som(nevoa, "SomFonte", 9120557577, 0.5, 70) -- PSE fonte
som(game.Workspace, "SomGrilos", 9112764573, 0.18, 10000) -- PSE grilos (ambiente)

-- Confere se o túnel não atravessa outra coisa do mapa.
local tunelMin, tunelMax = Vector3.new(-28.6, -15, -97), Vector3.new(8, -3, -71.5)
for _, d in lobby:GetDescendants() do
	if d:IsA("BasePart") and not d:IsDescendantOf(passagem) and d.CanCollide then
		local c = d.CFrame.Position
		local m = d.Size / 2
		if c.X + m.X > tunelMin.X and c.X - m.X < tunelMax.X and c.Y + m.Y > tunelMin.Y and c.Y - m.Y < tunelMax.Y and c.Z + m.Z > tunelMin.Z
			and c.Z - m.Z < tunelMax.Z then
			print("aviso: o túnel encosta em " .. d:GetFullName())
		end
	end
end
print(string.format("assentos: %d, livro: %s, peças da estante: %d", assentos, alvo:GetFullName(), #estante:GetChildren()))

local Detalhes = require("./detalhes")
local feito = Detalhes(game, roblox)
print(string.format("detalhes: %d poças (chão furado: %s), %d poltronas, %d lanternas, %d folhas", feito.pocas, feito.chaos, feito.poltronas,
	feito.lanternas, feito.folhas))

-- Mapas da partida (ServerStorage.Mapas): a Partida copia o escolhido para o Workspace a cada rodada.
local mapas = pasta(game:GetService("ServerStorage"), "Mapas")
local velho = mapas:FindFirstChild("Vilarejo")
if velho then
	velho:Destroy()
end
local vila, contaVila = require("./vila")(roblox)
vila.Parent = mapas
print(string.format("vila: %d peças, %d luzes (%d com sombra), %d nascimentos, %d pontos de moeda, %d árvores, %d arbustos", contaVila.pecas,
	contaVila.luzes, contaVila.sombras, contaVila.spawns, contaVila.moedas, contaVila.arvores, contaVila.arbustos))

fs.writeDir("dist")
fs.writeFile("dist/lobby.rbxl", roblox.serializePlace(game))

-- Confere o arquivo gravado.
local volta = roblox.deserializePlace(fs.readFile("dist/lobby.rbxl"))
local total = 0
for _, d in volta:GetDescendants() do
	if d:IsA("LuaSourceContainer") then
		total += 1
	end
end
print(string.format("dist/lobby.rbxl gravado: %d scripts", total))
