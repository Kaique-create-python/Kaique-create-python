-- Prévia do Bob Místico e das poses (src/shared/Poses.luau) num boneco R15 de blocos com as cores do desenho:
-- carregando o boneco de frente e de lado, o boneco sozinho, e quadros do golpe de faca e da faca lançada.
-- Uso (da pasta mm2lobby): lune run tools/preview3d/boneco.luau <saída>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Vector3, CFrame, Color3 = roblox.Vector3, roblox.CFrame, roblox.Color3

local saida = process.args[1] or "boneco_out"
local env = {
	Instance = roblox.Instance, Color3 = roblox.Color3, Vector2 = roblox.Vector2, Vector3 = roblox.Vector3, CFrame = roblox.CFrame,
	Enum = roblox.Enum, math = math, table = table, string = string, setmetatable = setmetatable,
}
local function carregar(caminho)
	return luau.load(fs.readFile(caminho), { debugName = caminho, environment = env })()
end
local Modelos = carregar("src/shared/Modelos.luau")
local Itens = carregar("src/shared/Itens.luau")
local Poses = carregar("src/shared/Poses.luau")
local RGB = Color3.fromRGB

local function cor(c)
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end
local function registro(p, cf)
	local forma = if p:IsA("WedgePart") then "Wedge" else p.Shape.Name
	return { s = forma, t = { p.Size.X, p.Size.Y, p.Size.Z }, c = { cf:GetComponents() }, k = cor(p.Color), m = p.Material.Name, a = p.Transparency,
		r = p.Reflectance }
end
local function caixa(lista, tamanho, cf, c, forma)
	table.insert(lista, { s = forma or "Block", t = { tamanho.X, tamanho.Y, tamanho.Z }, c = { cf:GetComponents() }, k = cor(c), m = "SmoothPlastic", a = 0,
		r = 0 })
end
local function modelo(lista, m, base)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			table.insert(lista, registro(p, base * p.CFrame))
		end
	end
end

-- Boneco R15 de blocos (raiz na origem, olhando para -Z). pose = { D, E, cintura } como em Poses.quadro.
local PELE, CAMISA, CALCA, GORRO = RGB(245, 205, 75), RGB(70, 110, 210), RGB(110, 200, 70), RGB(70, 110, 220)
local function personagem(lista, raiz, pose, naMao)
	caixa(lista, Vector3.new(2, 0.4, 1), raiz * CFrame.new(0, -0.15, 0), CALCA)
	local cintura = if pose and pose.cintura then Poses.cintura(pose.cintura) else CFrame.identity
	local tronco = raiz * CFrame.new(0, 0.05, 0) * cintura * CFrame.new(0, 0.8, 0)
	caixa(lista, Vector3.new(2, 1.6, 1), tronco, CAMISA)
	caixa(lista, Vector3.new(1.2, 1.2, 1.2), tronco * CFrame.new(0, 1.4, 0), PELE)
	caixa(lista, Vector3.new(1.3, 0.55, 1.3), tronco * CFrame.new(0, 1.95, 0), GORRO)
	caixa(lista, Vector3.new(1.4, 0.25, 1.4), tronco * CFrame.new(0, 1.72, 0), RGB(150, 240, 90))
	caixa(lista, Vector3.new(0.4, 0.4, 0.4), tronco * CFrame.new(0, 2.35, 0), RGB(150, 240, 90), "Ball")
	for _, olho in { -0.25, 0.25 } do
		caixa(lista, Vector3.new(0.15, 0.2, 0.05), tronco * CFrame.new(olho, 1.5, -0.61), RGB(20, 20, 20))
	end
	for _, lado in { 1, -1 } do
		local p = pose and (if lado == 1 then pose.D else pose.E)
		local pivo = CFrame.new(lado * 1.0, 0.6, 0)
		local rot = if p then Poses.ombro(p, lado) else CFrame.identity
		-- Mira (tiro): o braço direito aponta para pose.alvo, com o tranco (pose.D) somado em cima.
		if lado == 1 and pose and pose.alvo then
			local mira = Poses.apontar(tronco, pivo, pose.alvo)
			if mira then
				rot = (if p then Poses.ombro(p, 1) else CFrame.identity) * mira
				p = { frente = 0, lado = 0, giro = 0, cotovelo = 0 }
			end
		end
		local braco = tronco * pivo * rot * CFrame.new(lado * 0.5, -0.45, 0)
		caixa(lista, Vector3.new(1, 1.2, 1), braco, PELE)
		local cot = if p then Poses.cotovelo(p) else CFrame.identity
		local ante = braco * CFrame.new(0, -0.5, 0) * cot * CFrame.new(0, -0.5, 0)
		caixa(lista, Vector3.new(0.95, 1.0, 0.95), ante, PELE)
		local mao = ante * CFrame.new(0, -0.62, 0)
		caixa(lista, Vector3.new(0.9, 0.3, 0.9), mao, PELE)
		if lado == 1 and naMao then
			-- Ferramenta na mão como a Partida monta: +X do modelo vira +Z do cabo; Grip com a lâmina um pouco para cima.
			local m = Modelos.criar(naMao)
			local pegada = m:FindFirstChild("Cabo")
			local centro = pegada.CFrame.Position
			local a = if naMao.tipo == "faca" then math.rad(90) else 0 -- igual à Partida: faca de lâmina para cima, revólver reto
			local c, s = math.cos(a), math.sin(a)
			local grip = CFrame.new(0, 0, 0, -1, 0, 0, 0, c, s, 0, s, -c)
			local maoGrip = mao * CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0)
			modelo(lista, m, maoGrip * grip:Inverse() * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.new(-centro))
		end
		caixa(lista, Vector3.new(1, 2, 1), raiz * CFrame.new(lado * 0.5, -1.35, 0), CALCA)
	end
end

local vistas = {}
local glbAtual = nil
local function vista(nome, olho, alvo, montar)
	local lista = {}
	caixa(lista, Vector3.new(30, 0.2, 30), CFrame.new(0, -2.45, 0), RGB(90, 120, 70))
	glbAtual = nil
	montar(lista)
	vistas[nome] = { olho = { olho.X, olho.Y, olho.Z }, alvo = { alvo.X, alvo.Y, alvo.Z }, partes = lista, luzes = {}, estudio = true, fov = 40,
		glbs = glbAtual }
end
local raiz = CFrame.new()
-- O boneco de verdade é o GLB (malha que o Roblox importou: +X é a frente; no jogo gira 90° para olhar para -Z).
local ESCALA = 3.1 / 0.998
local OFFSET = CFrame.new(0, 0.9, -1.15)
local function comBoneco(lista)
	personagem(lista, raiz, { D = Poses.CARREGAR.D, E = Poses.CARREGAR.E, cintura = 0 })
	glbAtual = { { arquivo = "boneco.glb", c = { (raiz * OFFSET * CFrame.Angles(0, math.rad(90), 0)):GetComponents() }, escala = ESCALA } }
end
vista("boneco_frente", Vector3.new(0, 1.0, -10), Vector3.new(0, 0.4, -0.6), comBoneco)
vista("boneco_34", Vector3.new(-6.5, 2.6, -7), Vector3.new(0, 0.5, -0.7), comBoneco)
vista("boneco_lado", Vector3.new(-10, 1.2, -0.7), Vector3.new(0, 0.4, -0.7), comBoneco)
vista("boneco_pecas", Vector3.new(2.2, 0.6, -5.2), Vector3.new(0, 0.1, 0), function(lista)
	modelo(lista, Modelos.boneco(), CFrame.new(0, -0.9, 0) * CFrame.Angles(0, math.rad(-10), 0))
end)
local faca = Itens.POR_ID.faca_ouro
for _, t in { 0.09, 0.18 } do
	vista(string.format("golpe_%02d", math.floor(t * 100)), Vector3.new(-6.5, 2.4, -6.5), Vector3.new(0, 0.9, 0), function(lista)
		personagem(lista, raiz, Poses.quadro("golpe", t), faca)
	end)
end
-- Segurando a faca parado: a animação de ferramenta do Roblox estica o braço direito para a frente (~90°).
vista("faca_segurando", Vector3.new(-6.5, 2.2, -6.5), Vector3.new(0, 1.1, -0.8), function(lista)
	personagem(lista, raiz, { D = { frente = 90, lado = 0, giro = 0, cotovelo = 0 }, cintura = 0 }, faca)
end)
vista("lancar_16", Vector3.new(-7, 2.4, -4.5), Vector3.new(0, 1.2, 0), function(lista)
	personagem(lista, raiz, Poses.quadro("lancar", 0.16), faca)
end)
-- Aperto no Bob (carregar + o aperto somado no pico).
local function somar(a, b)
	return { frente = a.frente + b.frente, lado = a.lado + b.lado, giro = a.giro + b.giro, cotovelo = a.cotovelo + b.cotovelo }
end
vista("boneco_aperto", Vector3.new(0, 1.0, -10), Vector3.new(0, 0.4, -0.6), function(lista)
	local q = Poses.quadro("boneco", 0.06)
	personagem(lista, raiz, { D = somar(Poses.CARREGAR.D, q.D), E = somar(Poses.CARREGAR.E, q.E), cintura = 0 })
	glbAtual = { { arquivo = "boneco.glb", c = { (raiz * OFFSET * CFrame.Angles(0, math.rad(90), 0)):GetComponents() }, escala = ESCALA } }
end)
-- Mira do revólver: alvo na frente e à direita, e na frente um pouco acima.
local revolver = Itens.POR_ID[Itens.PADRAO.arma]
for nome, alvo in { mira_direita = Vector3.new(6, 1.5, -9), mira_frente = Vector3.new(-1.5, 2.5, -9) } do
	vista(nome, Vector3.new(-9, 3.2, -1), Vector3.new(0.5, 1.4, -4), function(lista)
		local q = Poses.quadro("tiro", 0.09)
		personagem(lista, raiz, { D = q.D, cintura = 0, alvo = alvo }, revolver)
		caixa(lista, Vector3.new(1.2, 1.2, 1.2), CFrame.new(alvo), RGB(230, 60, 60), "Ball")
	end)
end
fs.writeDir(saida)
for nome, v in vistas do
	fs.writeFile(saida .. "/" .. nome .. ".json", serde.encode("json", v))
end
print("ok")
