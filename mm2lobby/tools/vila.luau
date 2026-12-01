-- Primeiro mapa da partida: a Vila do Corvo. Tudo feito com peças (sem malhas nem imagens): praça com poço, feira e
-- quadro de avisos; quatro quarteirões fechados por uma travessa de terra em anel, cada um com seis casas (sobrados com
-- escada perto da praça, padaria, armazém e botica no térreo) e um quintal com horta e varal no miolo; casas de quatro
-- estilos com interior mobiliado (sala, quarto, cozinha), ferraria, taverna, capela com torre do sino, moinho com pás
-- que giram (no cliente), cemitério, lago com píer, celeiro com plantação, portões, postes e a cerca viva do limite.
-- Pontos de nascimento ("Spawns") e de moedas ("MoedaSpots") ficam invisíveis.
-- O mapa fica em ServerStorage.Mapas e a Partida copia para o Workspace a cada rodada.
-- Convenção dos móveis: cf no chão, a frente olha para -Z e as costas ficam em +Z.
-- Uso: local vila, contagem = require("./vila")(roblox)
return function(roblox)
	local Instance, CFrame, Vector3, Color3, Enum, UDim2 = roblox.Instance, roblox.CFrame, roblox.Vector3, roblox.Color3, roblox.Enum,
		roblox.UDim2
	local RGB = Color3.fromRGB
	local M = Enum.Material
	local CILINDRO, BOLA = Enum.PartType.Cylinder, Enum.PartType.Ball
	local CENTRO = Vector3.new(0, 0, -1600)
	local BASE = CFrame.new(CENTRO)
	local function L(x: number, y: number, z: number)
		return BASE * CFrame.new(x, y, z)
	end
	local R = math.rad

	local semente = 7351
	local function rnd(a: number, b: number): number
		semente = (semente * 1103515245 + 12345) % 2147483648
		return a + (b - a) * (semente / 2147483648)
	end
	local function escolha(lista)
		return lista[math.clamp(math.floor(rnd(1, #lista + 1)), 1, #lista)]
	end

	local vila = Instance.new("Model")
	vila.Name = "Vilarejo"
	vila:SetAttribute("PisoMinimo", CENTRO.Y - 40)
	local function pasta(pai, nome)
		local f = Instance.new("Folder")
		f.Name = nome
		f.Parent = pai
		return f
	end
	local spawns = pasta(vila, "Spawns")
	local moedas = pasta(vila, "MoedaSpots")
	local contagem = { pecas = 0, luzes = 0, sombras = 0, spawns = 0, moedas = 0 }

	-- Áreas ocupadas (coordenadas da vila) para árvores e arbustos não nascerem dentro de nada.
	local ocupado = {}
	local function reservar(x0: number, x1: number, z0: number, z1: number)
		table.insert(ocupado, { x0, x1, z0, z1 })
	end
	local function livre(x: number, z: number, r: number): boolean
		for _, a in ocupado do
			if x + r > a[1] and x - r < a[2] and z + r > a[3] and z - r < a[4] then
				return false
			end
		end
		return true
	end

	-- =================================================================================================
	-- Peças básicas
	-- =================================================================================================
	local function peca(pai, nome, tamanho, cf, cor, material, p)
		p = p or {}
		local x = Instance.new(p.Classe or "Part")
		x.Name = nome
		x.Anchored = true
		x.Size = tamanho
		x.CFrame = cf
		x.Color = cor
		x.Material = material or M.SmoothPlastic
		x.TopSurface = Enum.SurfaceType.Smooth
		x.BottomSurface = Enum.SurfaceType.Smooth
		x.CanCollide = p.Colide ~= false
		x.CanTouch = false
		x.CanQuery = p.Consulta ~= false and p.Colide ~= false
		x.CastShadow = p.Sombra ~= false
		x.Transparency = p.Transparencia or 0
		x.Reflectance = p.Reflexo or 0
		if p.Forma then
			x.Shape = p.Forma
		end
		x.Parent = pai
		contagem.pecas += 1
		return x
	end
	-- Bola: o Roblox desenha a esfera pelo menor lado, então o tamanho é sempre igual nos três eixos.
	local function bola(pai, nome, diametro, cf, cor, material, p)
		p = p or {}
		p.Forma = BOLA
		return peca(pai, nome, Vector3.new(diametro, diametro, diametro), cf, cor, material, p)
	end
	-- Cilindro em pé (o eixo do cilindro do Roblox é o X).
	local function cilindro(pai, nome, altura, diametro, cf, cor, material, p)
		p = p or {}
		p.Forma = CILINDRO
		return peca(pai, nome, Vector3.new(altura, diametro, diametro), cf * CFrame.Angles(0, 0, R(90)), cor, material, p)
	end
	local function luz(pai, cor, alcance, brilho, sombra)
		local l = Instance.new("PointLight")
		l.Color = cor
		l.Range = alcance
		l.Brightness = brilho
		-- Sombra custa caro no celular: só as primeiras 26 luzes com sombra ganham sombra.
		if sombra and contagem.sombras >= 26 then
			sombra = false
		end
		l.Shadows = sombra == true
		l.Parent = pai
		contagem.luzes += 1
		if sombra then
			contagem.sombras += 1
		end
		return l
	end
	-- Triângulo qualquer com duas cunhas (o lado alto da cunha fica em +Z).
	local function triangulo(pai, nome, a, b, c, esp, cor, material, p)
		local ab, ac, bc = b - a, c - a, c - b
		local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
		if abd > acd and abd > bcd then
			c, a = a, c
		elseif acd > bcd and acd > abd then
			a, b = b, a
		end
		ab, ac, bc = b - a, c - a, c - b
		local direita = ac:Cross(ab).Unit
		local cima = bc:Cross(direita).Unit
		local tras = bc.Unit
		local altura = math.abs(ab:Dot(cima))
		local q = table.clone(p or {})
		q.Classe = "WedgePart"
		peca(pai, nome, Vector3.new(esp, altura, math.abs(ab:Dot(tras))), CFrame.fromMatrix((a + b) / 2, direita, cima, tras), cor, material, q)
		peca(pai, nome, Vector3.new(esp, altura, math.abs(ac:Dot(tras))), CFrame.fromMatrix((a + c) / 2, -direita, cima, -tras), cor, material, q)
	end
	local function ponto(pasta_, nome, cf)
		return peca(pasta_, nome, Vector3.new(2, 0.4, 2), cf, RGB(255, 255, 255), M.SmoothPlastic,
			{ Colide = false, Consulta = false, Transparencia = 1, Sombra = false })
	end
	local function spawnEm(cf)
		contagem.spawns += 1
		ponto(spawns, "Spawn", cf)
	end
	local function moedaEm(cf)
		contagem.moedas += 1
		ponto(moedas, "Spot", cf)
	end
	local FONTE = roblox.Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy)
	local function letreiro(parte, face, texto, corTexto)
		local g = Instance.new("SurfaceGui")
		g.Name = "Letreiro"
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 40
		g.LightInfluence = 1
		g.MaxDistance = 120
		g.Parent = parte
		local t = Instance.new("TextLabel")
		t.Name = "Texto"
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.9, 0.8)
		t.Position = UDim2.fromScale(0.05, 0.1)
		t.FontFace = FONTE
		t.Text = texto
		t.TextColor3 = corTexto or RGB(243, 226, 180)
		t.TextScaled = true
		t.TextStrokeColor3 = RGB(30, 20, 14)
		t.TextStrokeTransparency = 0.55
		t.Parent = g
	end

	-- Paleta
	local PEDRA, PEDRA2, PEDRA3 = RGB(128, 122, 114), RGB(104, 98, 92), RGB(150, 144, 134)
	local MADEIRA, MADEIRA_ESC, MADEIRA_CLARA = RGB(110, 72, 44), RGB(62, 40, 26), RGB(150, 110, 70)
	local FERRO = RGB(40, 38, 38)
	local LATAO = RGB(200, 160, 80)
	local REBOCO = { RGB(232, 222, 198), RGB(222, 206, 176), RGB(214, 220, 206), RGB(236, 214, 196) }
	local TIJOLO = { RGB(150, 72, 54), RGB(132, 80, 62), RGB(160, 96, 70) }
	local TELHADO = { RGB(82, 54, 46), RGB(66, 70, 82), RGB(110, 60, 44), RGB(74, 62, 54) }
	local VIDRO = RGB(196, 222, 236)
	local FOGO = RGB(255, 176, 96)
	local LUZ_VELA = RGB(255, 190, 120)
	local TECIDO = { RGB(140, 34, 40), RGB(34, 82, 120), RGB(46, 110, 70), RGB(190, 150, 60), RGB(120, 60, 120) }
	local FOLHAS = { RGB(56, 94, 44), RGB(70, 110, 50), RGB(48, 82, 40), RGB(84, 116, 52) }
	local FLORES = { RGB(210, 60, 70), RGB(240, 200, 60), RGB(230, 120, 170), RGB(150, 90, 200), RGB(250, 250, 240) }

	-- =================================================================================================
	-- Parede com aberturas: corta a parede em retângulos em volta das portas e janelas.
	-- origem = canto de baixo do começo da parede; X corre ao longo da parede e Z aponta para fora.
	-- =================================================================================================
	local function retangulos(comprimento, altura, aberturas)
		local xs, ys = { 0, comprimento }, { 0, altura }
		for _, a in aberturas do
			table.insert(xs, a[1])
			table.insert(xs, a[2])
			table.insert(ys, a[3])
			table.insert(ys, a[4])
		end
		table.sort(xs)
		table.sort(ys)
		local function aberto(x, y)
			for _, a in aberturas do
				if x > a[1] and x < a[2] and y > a[3] and y < a[4] then
					return true
				end
			end
			return false
		end
		local saida = {}
		for j = 1, #ys - 1 do
			local y0, y1 = ys[j], ys[j + 1]
			if y1 - y0 > 1e-3 then
				local atual
				for i = 1, #xs - 1 do
					local x0, x1 = xs[i], xs[i + 1]
					if x1 - x0 > 1e-3 then
						if aberto((x0 + x1) / 2, (y0 + y1) / 2) then
							atual = nil
						elseif atual then
							atual[2] = x1
						else
							atual = { x0, x1, y0, y1 }
							table.insert(saida, atual)
						end
					end
				end
			end
		end
		return saida
	end
	local function parede(pai, origem, comprimento, altura, esp, aberturas, cor, material)
		for _, r in retangulos(comprimento, altura, aberturas) do
			peca(pai, "Parede", Vector3.new(r[2] - r[1], r[4] - r[3], esp), origem * CFrame.new((r[1] + r[2]) / 2, (r[3] + r[4]) / 2, -esp / 2), cor,
				material)
		end
	end

	-- =================================================================================================
	-- Móveis e objetos pequenos
	-- =================================================================================================
	local function vela(pai, cf)
		cilindro(pai, "Vela", 0.5, 0.22, cf * CFrame.new(0, 0.25, 0), RGB(240, 232, 214), M.SmoothPlastic, { Colide = false, Sombra = false })
		local chama = peca(pai, "ChamaVela", Vector3.new(0.12, 0.2, 0.12), cf * CFrame.new(0, 0.6, 0), FOGO, M.Neon, { Colide = false, Sombra = false })
		chama:AddTag("Lobby_Chama")
		return chama
	end
	local function castical(pai, cf)
		cilindro(pai, "Pires", 0.06, 0.5, cf * CFrame.new(0, 0.03, 0), LATAO, M.Metal, { Colide = false, Sombra = false })
		return vela(pai, cf * CFrame.new(0, 0.06, 0))
	end
	local function lampiaoTeto(pai, cf, alcance)
		peca(pai, "Corrente", Vector3.new(0.08, 1.6, 0.08), cf * CFrame.new(0, -0.8, 0), FERRO, M.Metal, { Colide = false, Sombra = false })
		peca(pai, "Tampa", Vector3.new(1, 0.2, 1), cf * CFrame.new(0, -1.65, 0), FERRO, M.Metal, { Colide = false, Sombra = false })
		peca(pai, "Vidro", Vector3.new(0.8, 1, 0.8), cf * CFrame.new(0, -2.25, 0), RGB(255, 226, 170), M.Glass,
			{ Colide = false, Transparencia = 0.45, Sombra = false })
		for _, x in { -0.42, 0.42 } do
			for _, z in { -0.42, 0.42 } do
				peca(pai, "Haste", Vector3.new(0.08, 1.1, 0.08), cf * CFrame.new(x, -2.25, z), FERRO, M.Metal, { Colide = false, Sombra = false })
			end
		end
		peca(pai, "Fundo", Vector3.new(0.9, 0.15, 0.9), cf * CFrame.new(0, -2.85, 0), FERRO, M.Metal, { Colide = false, Sombra = false })
		local chama = peca(pai, "Chama", Vector3.new(0.3, 0.45, 0.3), cf * CFrame.new(0, -2.3, 0), FOGO, M.Neon, { Colide = false, Sombra = false })
		luz(chama, LUZ_VELA, alcance or 16, 1.2, true)
		chama:AddTag("Lobby_Chama")
	end
	local function mesa(pai, cf, cor)
		peca(pai, "Tampo", Vector3.new(4, 0.25, 2.8), cf * CFrame.new(0, 2.6, 0), cor or MADEIRA, M.Wood)
		for _, x in { -1.7, 1.7 } do
			for _, z in { -1.1, 1.1 } do
				peca(pai, "Perna", Vector3.new(0.25, 2.5, 0.25), cf * CFrame.new(x, 1.25, z), MADEIRA_ESC, M.Wood)
			end
		end
		peca(pai, "Toalha", Vector3.new(1.4, 0.04, 2.9), cf * CFrame.new(0, 2.74, 0), RGB(236, 228, 206), M.Fabric, { Colide = false, Sombra = false })
		castical(pai, cf * CFrame.new(0.2, 2.74, 0.1))
		for _, lado in { -1, 1 } do
			cilindro(pai, "Prato", 0.06, 0.9, cf * CFrame.new(lado * 1.1, 2.76, lado * 0.5), RGB(226, 222, 210), M.SmoothPlastic,
				{ Colide = false, Sombra = false })
			cilindro(pai, "Caneca", 0.45, 0.35, cf * CFrame.new(lado * 1.4, 2.95, -lado * 0.6), RGB(130, 110, 90), M.SmoothPlastic,
				{ Colide = false, Sombra = false })
		end
		bola(pai, "Pao", 0.6, cf * CFrame.new(-0.5, 2.9, 0.4), RGB(196, 140, 70), M.SmoothPlastic, { Colide = false, Sombra = false })
	end
	local function cadeira(pai, cf)
		peca(pai, "Assento", Vector3.new(1.6, 0.2, 1.6), cf * CFrame.new(0, 1.7, 0), MADEIRA, M.Wood)
		peca(pai, "Encosto", Vector3.new(1.6, 0.35, 0.2), cf * CFrame.new(0, 3.4, 0.7), MADEIRA, M.Wood)
		for _, x in { -0.65, 0.65 } do
			peca(pai, "Montante", Vector3.new(0.2, 1.8, 0.2), cf * CFrame.new(x, 2.6, 0.7), MADEIRA, M.Wood)
			for _, z in { -0.65, 0.65 } do
				peca(pai, "Perna", Vector3.new(0.18, 1.6, 0.18), cf * CFrame.new(x, 0.8, z), MADEIRA_ESC, M.Wood)
			end
		end
		peca(pai, "Travessa", Vector3.new(1.3, 0.25, 0.12), cf * CFrame.new(0, 2.7, 0.7), MADEIRA, M.Wood, { Colide = false })
	end
	local function poltrona(pai, cf, cor)
		peca(pai, "Base", Vector3.new(2.8, 1.2, 2.6), cf * CFrame.new(0, 0.9, 0), cor, M.Fabric)
		peca(pai, "Almofada", Vector3.new(2.1, 0.4, 2.1), cf * CFrame.new(0, 1.7, -0.15), cor:Lerp(RGB(255, 255, 255), 0.1), M.Fabric)
		peca(pai, "Encosto", Vector3.new(2.8, 2.7, 0.6), cf * CFrame.new(0, 2.6, 1.0), cor, M.Fabric)
		for _, x in { -1.2, 1.2 } do
			peca(pai, "Braco", Vector3.new(0.5, 0.9, 2.3), cf * CFrame.new(x, 1.95, -0.1), cor, M.Fabric)
			cilindro(pai, "Rolo", 2.3, 0.6, cf * CFrame.new(x, 2.4, -0.1) * CFrame.Angles(R(90), 0, 0), cor, M.Fabric, { Sombra = false })
			for _, z in { -1.1, 1.1 } do
				peca(pai, "Pe", Vector3.new(0.25, 0.3, 0.25), cf * CFrame.new(x, 0.15, z), MADEIRA_ESC, M.Wood, { Sombra = false })
			end
		end
		for k = 0, 2 do
			bola(pai, "Botao", 0.12, cf * CFrame.new(-0.7 + k * 0.7, 3.1, 0.68), LATAO, M.Metal, { Colide = false, Sombra = false })
		end
	end
	local function cama(pai, cf, cor)
		peca(pai, "Estrado", Vector3.new(3.6, 0.8, 6.6), cf * CFrame.new(0, 0.9, 0), MADEIRA, M.Wood)
		peca(pai, "Colchao", Vector3.new(3.3, 0.5, 6.2), cf * CFrame.new(0, 1.55, 0), RGB(232, 226, 210), M.Fabric)
		peca(pai, "Cobertor", Vector3.new(3.45, 0.3, 4.2), cf * CFrame.new(0, 1.75, -0.95), cor, M.Fabric)
		peca(pai, "Dobra", Vector3.new(3.45, 0.35, 0.6), cf * CFrame.new(0, 1.8, 1.25), RGB(246, 242, 232), M.Fabric)
		peca(pai, "Travesseiro", Vector3.new(2.4, 0.45, 1), cf * CFrame.new(0, 2.0, 2.45), RGB(246, 242, 232), M.Fabric)
		peca(pai, "Cabeceira", Vector3.new(3.8, 3.4, 0.35), cf * CFrame.new(0, 1.7, 3.3), MADEIRA_ESC, M.Wood)
		peca(pai, "CabeceiraTopo", Vector3.new(4.1, 0.3, 0.55), cf * CFrame.new(0, 3.5, 3.3), MADEIRA, M.Wood)
		peca(pai, "Pes", Vector3.new(3.8, 1.8, 0.3), cf * CFrame.new(0, 0.9, -3.3), MADEIRA_ESC, M.Wood)
		for _, x in { -1.85, 1.85 } do
			cilindro(pai, "Pilar", 3.9, 0.35, cf * CFrame.new(x, 1.95, 3.3), MADEIRA, M.Wood)
			bola(pai, "Pinha", 0.45, cf * CFrame.new(x, 4.0, 3.3), MADEIRA, M.Wood, { Sombra = false })
		end
	end
	local function criado(pai, cf)
		peca(pai, "Criado", Vector3.new(1.6, 2.2, 1.4), cf * CFrame.new(0, 1.1, 0), MADEIRA, M.Wood)
		peca(pai, "Gaveta", Vector3.new(1.3, 0.6, 0.06), cf * CFrame.new(0, 1.6, -0.72), MADEIRA_ESC, M.Wood, { Colide = false })
		bola(pai, "Puxador", 0.14, cf * CFrame.new(0, 1.6, -0.78), LATAO, M.Metal, { Colide = false, Sombra = false })
		castical(pai, cf * CFrame.new(0.35, 2.2, 0.1))
		peca(pai, "Livro", Vector3.new(0.7, 0.18, 0.9), cf * CFrame.new(-0.35, 2.29, 0) * CFrame.Angles(0, R(12), 0), escolha(TECIDO), M.SmoothPlastic,
			{ Colide = false, Sombra = false })
	end
	local function bau(pai, cf)
		peca(pai, "Bau", Vector3.new(3, 1.5, 1.6), cf * CFrame.new(0, 0.75, 0), RGB(120, 78, 44), M.WoodPlanks)
		peca(pai, "Tampa", Vector3.new(3.1, 0.5, 1.7), cf * CFrame.new(0, 1.75, 0), RGB(104, 66, 38), M.WoodPlanks)
		for _, x in { -1.1, 1.1 } do
			peca(pai, "Cinta", Vector3.new(0.2, 2.05, 1.75), cf * CFrame.new(x, 1.02, 0), FERRO, M.Metal, { Colide = false })
		end
		peca(pai, "Fecho", Vector3.new(0.35, 0.45, 0.1), cf * CFrame.new(0, 1.45, -0.86), LATAO, M.Metal, { Colide = false, Sombra = false })
	end
	local function armario(pai, cf)
		peca(pai, "Armario", Vector3.new(3.4, 7, 1.8), cf * CFrame.new(0, 3.6, 0), MADEIRA_ESC, M.Wood)
		peca(pai, "Rodape", Vector3.new(3.6, 0.3, 1.9), cf * CFrame.new(0, 0.15, 0), MADEIRA, M.Wood)
		peca(pai, "Coroa", Vector3.new(3.8, 0.35, 2.05), cf * CFrame.new(0, 7.2, 0), MADEIRA, M.Wood)
		for _, x in { -0.83, 0.83 } do
			peca(pai, "Almofada", Vector3.new(1.3, 2.4, 0.08), cf * CFrame.new(x, 5.1, -0.93), MADEIRA, M.Wood, { Colide = false, Sombra = false })
			peca(pai, "Almofada", Vector3.new(1.3, 2.4, 0.08), cf * CFrame.new(x, 2.3, -0.93), MADEIRA, M.Wood, { Colide = false, Sombra = false })
		end
		peca(pai, "Fresta", Vector3.new(0.06, 6.2, 0.1), cf * CFrame.new(0, 3.7, -0.92), RGB(30, 20, 14), M.Wood, { Colide = false, Sombra = false })
		for _, x in { -0.3, 0.3 } do
			bola(pai, "Puxador", 0.18, cf * CFrame.new(x, 3.8, -0.98), LATAO, M.Metal, { Colide = false, Sombra = false })
		end
	end
	local CORES_LIVRO = { RGB(120, 30, 30), RGB(30, 60, 100), RGB(40, 80, 50), RGB(110, 90, 40), RGB(70, 40, 80), RGB(90, 60, 40), RGB(40, 40, 46) }
	local function estante(pai, cf)
		peca(pai, "Fundo", Vector3.new(4, 7, 0.2), cf * CFrame.new(0, 3.5, 0.7), MADEIRA_ESC, M.Wood)
		for _, x in { -1.95, 1.95 } do
			peca(pai, "Lateral", Vector3.new(0.2, 7, 1.6), cf * CFrame.new(x, 3.5, 0), MADEIRA, M.Wood)
		end
		peca(pai, "Topo", Vector3.new(4.3, 0.3, 1.8), cf * CFrame.new(0, 7.1, 0), MADEIRA, M.Wood)
		for n = 0, 3 do
			local y = 0.6 + n * 1.75
			peca(pai, "Prateleira", Vector3.new(3.8, 0.15, 1.5), cf * CFrame.new(0, y, 0), MADEIRA, M.Wood)
			local x = -1.75
			while x < 1.5 do
				local larg = rnd(0.3, 0.5)
				local alt = rnd(0.85, 1.35)
				if rnd(0, 1) > 0.1 then
					local inclina = if rnd(0, 1) > 0.85 then R(rnd(8, 16)) else 0
					peca(pai, "Livro", Vector3.new(larg, alt, rnd(0.9, 1.1)), cf * CFrame.new(x + larg / 2, y + 0.08 + alt / 2, 0.05) * CFrame.Angles(0, 0, inclina),
						escolha(CORES_LIVRO), M.SmoothPlastic, { Colide = false, Sombra = false })
				end
				x += larg + 0.03
			end
		end
		cilindro(pai, "Vaso", 0.7, 0.55, cf * CFrame.new(1.2, 7.6, 0), RGB(70, 110, 120), M.SmoothPlastic, { Colide = false, Sombra = false })
	end
	local function lareira(pai, cf, teto)
		peca(pai, "Soleira", Vector3.new(5.4, 0.3, 1.4), cf * CFrame.new(0, 0.15, -1.7), PEDRA2, M.Slate)
		for _, x in { -2.1, 2.1 } do
			peca(pai, "Coluna", Vector3.new(1, 4.4, 2.2), cf * CFrame.new(x, 2.2, 0), TIJOLO[1], M.Brick)
		end
		peca(pai, "Verga", Vector3.new(5.2, 1, 2.2), cf * CFrame.new(0, 4.9, 0), TIJOLO[1], M.Brick)
		peca(pai, "Fundo", Vector3.new(3.2, 4.4, 0.5), cf * CFrame.new(0, 2.2, 0.85), RGB(40, 30, 26), M.Brick)
		peca(pai, "Consola", Vector3.new(5.8, 0.35, 2.6), cf * CFrame.new(0, 5.55, -0.1), MADEIRA, M.Wood)
		local alturaCoifa = teto - 5.7
		peca(pai, "Coifa", Vector3.new(4.2, alturaCoifa, 1.6), cf * CFrame.new(0, 5.7 + alturaCoifa / 2, 0.3), TIJOLO[1], M.Brick)
		for k = -1, 1 do
			peca(pai, "Lenha", Vector3.new(2.2, 0.35, 0.35), cf * CFrame.new(0, 0.35 + (k + 1) * 0.07, k * 0.28) * CFrame.Angles(0, R(k * 18), 0),
				RGB(80, 50, 30), M.Wood, { Colide = false, Forma = CILINDRO, Sombra = false })
		end
		local brasa = peca(pai, "Brasa", Vector3.new(1.8, 0.3, 0.9), cf * CFrame.new(0, 0.45, 0.1), RGB(255, 110, 40), M.Neon,
			{ Colide = false, Sombra = false })
		local fogo = Instance.new("Fire")
		fogo.Size = 3
		fogo.Heat = 6
		fogo.Color = RGB(255, 140, 60)
		fogo.SecondaryColor = RGB(255, 60, 20)
		fogo.Parent = brasa
		luz(brasa, RGB(255, 150, 70), 13, 1.4, false)
		brasa:AddTag("Lobby_Chama")
		castical(pai, cf * CFrame.new(-2.3, 5.72, -0.4))
		castical(pai, cf * CFrame.new(2.3, 5.72, -0.4))
		cilindro(pai, "Relogio", 0.25, 0.9, cf * CFrame.new(-0.4, 6.2, 0.3) * CFrame.Angles(R(90), 0, 0), RGB(236, 226, 200), M.SmoothPlastic,
			{ Colide = false, Sombra = false })
		peca(pai, "Jarro", Vector3.new(0.5, 0.7, 0.4), cf * CFrame.new(0.8, 6.08, 0.3), LATAO, M.Metal, { Colide = false, Sombra = false })
	end
	local function fogao(pai, cf, teto)
		peca(pai, "Corpo", Vector3.new(3, 2.4, 2), cf * CFrame.new(0, 1.5, 0), RGB(36, 34, 34), M.Metal)
		peca(pai, "Chapa", Vector3.new(3.2, 0.2, 2.2), cf * CFrame.new(0, 2.8, 0), RGB(28, 26, 26), M.DiamondPlate)
		for _, x in { -1.3, 1.3 } do
			for _, z in { -0.8, 0.8 } do
				peca(pai, "Pe", Vector3.new(0.3, 0.3, 0.3), cf * CFrame.new(x, 0.15, z), FERRO, M.Metal, { Sombra = false })
			end
		end
		peca(pai, "Porta", Vector3.new(1.1, 0.9, 0.08), cf * CFrame.new(-0.6, 1.5, -1.02), RGB(60, 56, 54), M.Metal, { Colide = false })
		peca(pai, "Brasa", Vector3.new(0.7, 0.4, 0.05), cf * CFrame.new(-0.6, 1.45, -1.07), RGB(255, 110, 40), M.Neon, { Colide = false, Sombra = false })
		cilindro(pai, "Cano", teto - 2.9, 0.6, cf * CFrame.new(0.8, 2.9 + (teto - 2.9) / 2, 0.5), RGB(40, 38, 38), M.Metal)
		cilindro(pai, "Panela", 0.7, 1.1, cf * CFrame.new(-0.7, 3.25, 0), RGB(70, 66, 62), M.Metal, { Colide = false })
		cilindro(pai, "Chaleira", 0.6, 0.8, cf * CFrame.new(0.5, 3.2, -0.4), RGB(160, 110, 60), M.Metal, { Colide = false })
		peca(pai, "Bico", Vector3.new(0.4, 0.12, 0.12), cf * CFrame.new(0.95, 3.35, -0.4) * CFrame.Angles(0, 0, R(30)), RGB(160, 110, 60), M.Metal,
			{ Colide = false, Sombra = false })
	end
	local function prateleira(pai, cf)
		for _, y in { 4.2, 5.8 } do
			peca(pai, "Tabua", Vector3.new(4, 0.18, 1), cf * CFrame.new(0, y, 0.2), MADEIRA, M.Wood, { Colide = false })
			for _, x in { -1.6, 1.6 } do
				peca(pai, "Mao", Vector3.new(0.15, 0.6, 0.7), cf * CFrame.new(x, y - 0.38, 0.35), MADEIRA_ESC, M.Wood, { Colide = false, Sombra = false })
			end
			for k = 0, 4 do
				local cor = escolha({ RGB(180, 120, 60), RGB(150, 170, 120), RGB(200, 190, 170), RGB(120, 70, 50), RGB(90, 120, 150) })
				local alt = rnd(0.5, 0.9)
				cilindro(pai, "Pote", alt, rnd(0.4, 0.55), cf * CFrame.new(-1.6 + k * 0.8, y + 0.09 + alt / 2, 0.2), cor, M.SmoothPlastic,
					{ Colide = false, Sombra = false })
			end
		end
	end
	local function tapete(pai, cf, sx, sz, cor)
		peca(pai, "Tapete", Vector3.new(sx, 0.06, sz), cf * CFrame.new(0, 0.04, 0), cor, M.Fabric, { Colide = false, Sombra = false })
		peca(pai, "TapeteBorda", Vector3.new(sx + 0.4, 0.05, sz + 0.4), cf * CFrame.new(0, 0.025, 0), RGB(190, 150, 70), M.Fabric,
			{ Colide = false, Sombra = false })
		if math.max(sx, sz) < 2 * math.min(sx, sz) then
			local lado = math.min(sx, sz) * 0.42
			peca(pai, "TapeteMeio", Vector3.new(lado, 0.07, lado), cf * CFrame.new(0, 0.045, 0) * CFrame.Angles(0, R(45), 0),
				cor:Lerp(RGB(240, 210, 150), 0.35), M.Fabric, { Colide = false, Sombra = false })
		end
	end
	local function quadro(pai, cf, cor)
		peca(pai, "Moldura", Vector3.new(2.6, 2, 0.15), cf, LATAO, M.Wood, { Colide = false })
		peca(pai, "Tela", Vector3.new(2.2, 1.6, 0.1), cf * CFrame.new(0, 0, -0.05), cor, M.SmoothPlastic, { Colide = false, Sombra = false })
		peca(pai, "Morro", Vector3.new(2.2, 0.55, 0.1), cf * CFrame.new(0, -0.52, -0.06), RGB(70, 100, 60), M.SmoothPlastic, { Colide = false, Sombra = false })
		bola(pai, "Sol", 0.4, cf * CFrame.new(0.6, 0.35, -0.08), RGB(250, 220, 150), M.SmoothPlastic, { Colide = false, Sombra = false })
	end
	local function barril(pai, cf)
		cilindro(pai, "Barril", 2.6, 2, cf * CFrame.new(0, 1.3, 0), RGB(120, 80, 46), M.Wood)
		cilindro(pai, "Bojo", 1.2, 2.15, cf * CFrame.new(0, 1.3, 0), RGB(126, 84, 48), M.Wood, { Sombra = false })
		for _, y in { 0.35, 2.25 } do
			cilindro(pai, "Aro", 0.15, 2.08, cf * CFrame.new(0, y, 0), RGB(60, 58, 56), M.Metal, { Colide = false, Sombra = false })
		end
		cilindro(pai, "Tampo", 0.05, 1.8, cf * CFrame.new(0, 2.6, 0), RGB(100, 66, 38), M.Wood, { Colide = false, Sombra = false })
	end
	local function caixote(pai, cf, t)
		t = t or 2
		peca(pai, "Caixote", Vector3.new(t, t, t), cf * CFrame.new(0, t / 2, 0), RGB(150, 112, 70), M.WoodPlanks)
		for _, y in { 0.15, t - 0.15 } do
			peca(pai, "Ripa", Vector3.new(t + 0.06, 0.2, t + 0.06), cf * CFrame.new(0, y, 0), RGB(110, 80, 50), M.Wood, { Colide = false, Sombra = false })
		end
		peca(pai, "Diagonal", Vector3.new(0.2, t * 1.3, 0.08), cf * CFrame.new(0, t / 2, -t / 2 - 0.04) * CFrame.Angles(0, 0, R(45)), RGB(110, 80, 50), M.Wood,
			{ Colide = false, Sombra = false })
	end
	local function relogioPendulo(pai, cf)
		peca(pai, "Caixa", Vector3.new(1.6, 6.6, 1), cf * CFrame.new(0, 3.3, 0), MADEIRA_ESC, M.Wood)
		peca(pai, "Capitel", Vector3.new(1.9, 0.4, 1.2), cf * CFrame.new(0, 6.8, 0), MADEIRA, M.Wood)
		cilindro(pai, "Mostrador", 0.1, 1.1, cf * CFrame.new(0, 5.6, -0.52) * CFrame.Angles(R(90), 0, 0), RGB(236, 226, 200), M.SmoothPlastic,
			{ Colide = false, Sombra = false })
		peca(pai, "Ponteiro", Vector3.new(0.06, 0.4, 0.04), cf * CFrame.new(0, 5.75, -0.6), FERRO, M.Metal, { Colide = false, Sombra = false })
		peca(pai, "Ponteiro", Vector3.new(0.3, 0.06, 0.04), cf * CFrame.new(0.13, 5.6, -0.6), FERRO, M.Metal, { Colide = false, Sombra = false })
		peca(pai, "Vidro", Vector3.new(1, 3, 0.05), cf * CFrame.new(0, 2.8, -0.52), VIDRO, M.Glass, { Transparencia = 0.6, Colide = false, Sombra = false })
		peca(pai, "Haste", Vector3.new(0.06, 1.8, 0.04), cf * CFrame.new(0, 3.2, -0.42), LATAO, M.Metal, { Colide = false, Sombra = false })
		cilindro(pai, "Pendulo", 0.05, 0.45, cf * CFrame.new(0, 2.25, -0.42) * CFrame.Angles(R(90), 0, 0), LATAO, M.Metal, { Colide = false, Sombra = false })
	end
	local function balcao(pai, cf, comprimento, altura)
		altura = altura or 3
		peca(pai, "Balcao", Vector3.new(comprimento, altura, 1.8), cf * CFrame.new(0, altura / 2, 0), MADEIRA, M.WoodPlanks)
		peca(pai, "Tampo", Vector3.new(comprimento + 0.3, 0.2, 2.1), cf * CFrame.new(0, altura + 0.1, 0), MADEIRA_CLARA, M.Wood)
		peca(pai, "Rodape", Vector3.new(comprimento + 0.1, 0.3, 1.9), cf * CFrame.new(0, 0.15, 0), MADEIRA_ESC, M.Wood, { Sombra = false })
		for k = 0, math.floor(comprimento / 2.5) - 1 do
			local x = -comprimento / 2 + 1.25 + k * 2.5
			local item = k % 3
			if item == 0 then
				cilindro(pai, "Panela", 0.6, 0.9, cf * CFrame.new(x, altura + 0.5, 0.2), RGB(60, 56, 54), M.Metal, { Colide = false, Sombra = false })
			elseif item == 1 then
				peca(pai, "TabuaCorte", Vector3.new(1.2, 0.1, 0.8), cf * CFrame.new(x, altura + 0.25, 0), MADEIRA_CLARA, M.Wood, { Colide = false, Sombra = false })
				bola(pai, "Cebola", 0.35, cf * CFrame.new(x + 0.2, altura + 0.45, 0.1), RGB(200, 150, 90), M.SmoothPlastic, { Colide = false, Sombra = false })
			else
				cilindro(pai, "Jarra", 0.8, 0.5, cf * CFrame.new(x, altura + 0.6, -0.2), RGB(190, 170, 140), M.SmoothPlastic, { Colide = false, Sombra = false })
			end
		end
	end
	local function banqueta(pai, cf)
		cilindro(pai, "Assento", 0.25, 1.3, cf * CFrame.new(0, 2.4, 0), MADEIRA, M.Wood)
		for k = 0, 2 do
			peca(pai, "Perna", Vector3.new(0.18, 2.35, 0.18), cf * CFrame.Angles(0, R(k * 120), 0) * CFrame.new(0, 1.15, -0.45) * CFrame.Angles(R(-6), 0, 0),
				MADEIRA_ESC, M.Wood, { Sombra = false })
		end
	end
	local function vaso(pai, cf)
		cilindro(pai, "Vaso", 1.2, 1.3, cf * CFrame.new(0, 0.6, 0), RGB(170, 92, 60), M.SmoothPlastic)
		cilindro(pai, "Borda", 0.2, 1.5, cf * CFrame.new(0, 1.2, 0), RGB(150, 80, 52), M.SmoothPlastic, { Sombra = false })
		bola(pai, "Planta", 1.5, cf * CFrame.new(0, 1.8, 0), escolha(FOLHAS), M.Grass, { Colide = false })
		for k = 0, 2 do
			bola(pai, "Flor", 0.35, cf * CFrame.Angles(0, R(k * 120 + 20), 0) * CFrame.new(0, 2.2, -0.55), escolha(FLORES), M.SmoothPlastic,
				{ Colide = false, Sombra = false })
		end
	end
	local function lenha(pai, cf)
		for fila = 0, 2 do
			for k = 0, 4 - fila do
				peca(pai, "Tora", Vector3.new(2.4, 0.6, 0.6), cf * CFrame.new(0, 0.3 + fila * 0.52, -1.2 + (k + fila * 0.5) * 0.6), escolha({ RGB(110, 76, 46),
					RGB(96, 66, 40), RGB(124, 86, 52) }), M.Wood, { Forma = CILINDRO, Sombra = fila == 0 })
			end
		end
		peca(pai, "Machado", Vector3.new(0.15, 2.2, 0.15), cf * CFrame.new(1.6, 1.0, 0.2) * CFrame.Angles(0, 0, R(-15)), MADEIRA_CLARA, M.Wood,
			{ Colide = false, Sombra = false })
		peca(pai, "Lamina", Vector3.new(0.6, 0.5, 0.1), cf * CFrame.new(1.85, 2.0, 0.2) * CFrame.Angles(0, 0, R(-15)), RGB(150, 150, 156), M.Metal,
			{ Colide = false, Sombra = false })
	end

	-- =================================================================================================
	-- Janela, porta e casa
	-- =================================================================================================
	-- lados = quais venezianas (-1 esquerda, 1 direita; nil = as duas). Peitoril, verga e venezianas não colidem.
	local function janela(pai, origem, x0, x1, y0, y1, esp, flores, lados)
		local cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
		local larg, alt = x1 - x0, y1 - y0
		local centro = origem * CFrame.new(cx, cy, -esp / 2)
		peca(pai, "Vidro", Vector3.new(larg, alt, 0.08), centro, VIDRO, M.Glass, { Transparencia = 0.55, Reflexo = 0.12, Sombra = false })
		for _, borda in { alt / 2, -alt / 2 } do
			peca(pai, "Caixilho", Vector3.new(larg + 0.3, 0.25, esp + 0.2), centro * CFrame.new(0, borda, 0), MADEIRA_ESC, M.Wood)
		end
		for _, lado in { -1, 1 } do
			peca(pai, "Caixilho", Vector3.new(0.25, alt, esp + 0.2), centro * CFrame.new(lado * larg / 2, 0, 0), MADEIRA_ESC, M.Wood)
		end
		peca(pai, "Travessa", Vector3.new(larg, 0.12, 0.14), centro, MADEIRA_ESC, M.Wood, { Colide = false, Sombra = false })
		peca(pai, "Travessa", Vector3.new(0.12, alt, 0.14), centro, MADEIRA_ESC, M.Wood, { Colide = false, Sombra = false })
		peca(pai, "Peitoril", Vector3.new(larg + 0.8, 0.25, 0.9), origem * CFrame.new(cx, y0 - 0.1, 0.4), PEDRA, M.Slate, { Colide = false })
		peca(pai, "Verga", Vector3.new(larg + 0.6, 0.35, 0.3), origem * CFrame.new(cx, y1 + 0.2, 0.1), PEDRA, M.Slate, { Sombra = false, Colide = false })
		-- Venezianas abertas com ripas.
		local corVen = escolha({ RGB(54, 84, 66), RGB(80, 46, 40), RGB(46, 62, 92), MADEIRA })
		for _, lado in lados or { -1, 1 } do
			local cfVen = origem * CFrame.new(cx + lado * (larg / 2 + larg / 4 + 0.15), cy, 0.12)
			peca(pai, "Veneziana", Vector3.new(larg / 2, alt, 0.15), cfVen, corVen, M.WoodPlanks, { Colide = false })
			peca(pai, "Ripa", Vector3.new(larg / 2 - 0.2, 0.14, 0.08), cfVen * CFrame.new(0, 0, 0.1), corVen:Lerp(RGB(0, 0, 0), 0.25), M.Wood,
				{ Colide = false, Sombra = false })
		end
		if flores then
			peca(pai, "Floreira", Vector3.new(larg, 0.7, 0.8), origem * CFrame.new(cx, y0 - 0.55, 0.75), MADEIRA, M.Wood, { Colide = false })
			local n = math.max(2, math.floor(larg / 0.85))
			local passo = larg / n
			peca(pai, "Folhagem", Vector3.new(larg - 0.2, 0.35, 0.6), origem * CFrame.new(cx, y0 - 0.1, 0.8), escolha(FOLHAS), M.Grass,
				{ Colide = false, Sombra = false })
			for k = 0, n - 1 do
				bola(pai, "Flor", 0.5, origem * CFrame.new(x0 + passo * (k + 0.5), y0 + 0.05 + rnd(0, 0.2), 0.75 + rnd(-0.15, 0.15)), escolha(FLORES),
					M.SmoothPlastic, { Colide = false, Sombra = false })
			end
		end
	end

	local numeroCasa = 0
	-- Placa pendurada na frente (taverna e lojas).
	local function placaPendurada(m, cfPlaca, texto)
		peca(m, "PlacaBraco", Vector3.new(0.2, 0.2, 2.2), cfPlaca * CFrame.new(0, 1.35, 0.6), FERRO, M.Metal, { Colide = false, Sombra = false })
		local placa = peca(m, "Placa", Vector3.new(4.6, 2.2, 0.25), cfPlaca, RGB(96, 62, 36), M.Wood, { Colide = false })
		letreiro(placa, Enum.NormalId.Front, texto)
		letreiro(placa, Enum.NormalId.Back, texto)
		peca(m, "PlacaMoldura", Vector3.new(4.9, 2.5, 0.2), cfPlaca, MADEIRA_ESC, M.Wood, { Colide = false, Sombra = false })
	end
	local NOME_LOJA = { padaria = "PADARIA", ferraria = "FERREIRO", armazem = "ARMAZÉM", botica = "BOTICA" }
	local MODELO_LOJA = { padaria = "Padaria", ferraria = "Ferraria", armazem = "Armazem", botica = "Botica" }
	-- Garrafas coloridas numa prateleira de parede (taverna e botica).
	local function garrafas(m, cfPrat, largura, cores)
		for _, y in { 5.2, 6.6 } do
			peca(m, "Prateleira", Vector3.new(largura, 0.18, 0.9), cfPrat * CFrame.new(0, y, 0.1), MADEIRA, M.Wood, { Colide = false })
			local n = math.floor(largura / 0.78)
			for k = 0, n - 1 do
				local cor = escolha(cores)
				cilindro(m, "Garrafa", 0.8, 0.36, cfPrat * CFrame.new(-largura / 2 + 0.4 + k * 0.78, y + 0.5, 0.1), cor, M.Glass,
					{ Colide = false, Sombra = false, Transparencia = 0.15 })
				cilindro(m, "Gargalo", 0.3, 0.14, cfPrat * CFrame.new(-largura / 2 + 0.4 + k * 0.78, y + 1.05, 0.1), cor, M.Glass, { Colide = false, Sombra = false })
			end
		end
	end

	-- Casa com sótão. x, z na vila; giro em graus (0 = porta para -Z). estilo: enxaimel, tijolo, pedra, madeira, celeiro.
	-- interior: sala, quarto, cozinha, taverna, celeiro, padaria, ferraria, armazem, botica.
	-- op.andares = 2: sobrado com escada (rampa com degraus) junto da parede esquerda e quarto em cima.
	-- op.quintal: lenha ou barril do lado de fora. Devolve o modelo e o CFrame da casa.
	local function casa(x, z, w, d, giro, estilo, interior, op)
		op = op or {}
		numeroCasa += 1
		local sobrado = op.andares == 2
		local cf = L(x, 0, z) * CFrame.Angles(0, R(giro), 0)
		local m = Instance.new("Model")
		m.Name = if interior == "taverna" then "Taverna" elseif interior == "celeiro" then "Celeiro"
			elseif MODELO_LOJA[interior] then MODELO_LOJA[interior] .. string.format("_%02d", numeroCasa) else string.format("Casa_%02d", numeroCasa)
		m.Parent = vila
		do
			local ex, ez = (w + 6) / 2, (d + 9) / 2
			if giro % 180 ~= 0 then
				ex, ez = ez, ex
			end
			reservar(x - ex, x + ex, z - ez, z + ez)
		end
		local esp, piso = 0.7, 1.3
		local H = if sobrado then 19 elseif interior == "taverna" or interior == "celeiro" then 12 else 10
		local ANDAR = 9.4 -- altura do piso de cima (acima do assoalho)
		local yJan2 = { ANDAR + 2.9, ANDAR + 6.3 } -- janelas do andar de cima (a partir do alicerce)
		local corParede, matParede
		if estilo == "tijolo" then
			corParede, matParede = escolha(TIJOLO), M.Brick
		elseif estilo == "pedra" then
			corParede, matParede = escolha({ PEDRA, PEDRA3 }), M.Cobblestone
		elseif estilo == "madeira" then
			corParede, matParede = escolha({ RGB(122, 84, 52), RGB(98, 70, 50) }), M.WoodPlanks
		elseif estilo == "celeiro" then
			corParede, matParede = RGB(140, 46, 38), M.WoodPlanks
		else
			corParede, matParede = escolha(REBOCO), M.Plaster
		end
		peca(m, "Alicerce", Vector3.new(w + 1.2, piso, d + 1.2), cf * CFrame.new(0, piso / 2, 0), PEDRA, M.Cobblestone)
		peca(m, "Assoalho", Vector3.new(w - 0.2, 0.2, d - 0.2), cf * CFrame.new(0, piso + 0.1, 0),
			if interior == "celeiro" then RGB(120, 96, 70) else RGB(130, 92, 58), M.WoodPlanks)
		local topo = piso + H
		local larguraPorta = if interior == "celeiro" then 7 else 4.4
		local altPorta = if interior == "celeiro" then 9 else 7.6
		local porta = { w / 2 - larguraPorta / 2, w / 2 + larguraPorta / 2, 0, altPorta }
		local janelasFrente = {}
		if w >= 16 and interior ~= "celeiro" then
			table.insert(janelasFrente, { 2.2, 5.6, 3.2, 6.6 })
			table.insert(janelasFrente, { w - 5.6, w - 2.2, 3.2, 6.6 })
		end
		-- Origens das quatro paredes (Z de cada origem aponta para fora da casa).
		local origemFrente = cf * CFrame.new(w / 2, piso, -d / 2) * CFrame.Angles(0, math.pi, 0)
		local origemFundo = cf * CFrame.new(-w / 2, piso, d / 2)
		local origemEsq = cf * CFrame.new(-w / 2, piso, -d / 2) * CFrame.Angles(0, R(-90), 0)
		local origemDir = cf * CFrame.new(w / 2, piso, d / 2) * CFrame.Angles(0, R(90), 0)
		local aberturasFrente = { porta }
		for _, j in janelasFrente do
			table.insert(aberturasFrente, j)
		end
		-- Andar de cima: duas janelas com venezianas e uma estreita no meio (em cima da porta).
		local janelasCima = {}
		if sobrado then
			table.insert(janelasCima, { 2.2, 5.6, yJan2[1], yJan2[2], nil })
			table.insert(janelasCima, { w - 5.6, w - 2.2, yJan2[1], yJan2[2], nil })
			table.insert(janelasCima, { w / 2 - 1.2, w / 2 + 1.2, yJan2[1], yJan2[2], {} })
			for _, j in janelasCima do
				table.insert(aberturasFrente, j)
			end
		end
		parede(m, origemFrente, w, H, esp, aberturasFrente, corParede, matParede)
		local janelaFundo = { w / 2 - 1.7, w / 2 + 1.7, 3.2, 6.6 }
		local janelaLado = { d / 2 - 1.7, d / 2 + 1.7, 3.2, 6.6 }
		if interior == "celeiro" then
			janelaFundo = { w / 2 - 1.5, w / 2 + 1.5, 7, 9.5 }
			janelaLado = { d / 2 - 1.5, d / 2 + 1.5, 7, 9.5 }
		end
		local fundoCima = { w / 2 - 1.7, w / 2 + 1.7, yJan2[1], yJan2[2] }
		local ladoCima = { d / 2 - 1.7, d / 2 + 1.7, yJan2[1], yJan2[2] }
		-- No sobrado a escada corre junto da parede esquerda, então ela só tem a janela de cima.
		local aberturasEsq = if sobrado then { ladoCima } else { janelaLado }
		parede(m, origemFundo, w, H, esp, if sobrado then { janelaFundo, fundoCima } else { janelaFundo }, corParede, matParede)
		parede(m, origemEsq, d, H, esp, aberturasEsq, corParede, matParede)
		parede(m, origemDir, d, H, esp, if sobrado then { janelaLado, ladoCima } else { janelaLado }, corParede, matParede)
		-- Na frente, cada janela só tem a veneziana do lado de longe da porta (a outra entraria no vão).
		for _, j in janelasFrente do
			janela(m, origemFrente, j[1], j[2], j[3], j[4], esp, true, { if (j[1] + j[2]) / 2 < w / 2 then -1 else 1 })
		end
		for _, j in janelasCima do
			janela(m, origemFrente, j[1], j[2], j[3], j[4], esp, j[5] == nil, j[5])
		end
		janela(m, origemFundo, janelaFundo[1], janelaFundo[2], janelaFundo[3], janelaFundo[4], esp, false)
		if sobrado then
			janela(m, origemFundo, fundoCima[1], fundoCima[2], fundoCima[3], fundoCima[4], esp, false)
			janela(m, origemEsq, ladoCima[1], ladoCima[2], ladoCima[3], ladoCima[4], esp, true)
			janela(m, origemDir, ladoCima[1], ladoCima[2], ladoCima[3], ladoCima[4], esp, true)
		else
			janela(m, origemEsq, janelaLado[1], janelaLado[2], janelaLado[3], janelaLado[4], esp, rnd(0, 1) > 0.5 and interior ~= "celeiro")
		end
		janela(m, origemDir, janelaLado[1], janelaLado[2], janelaLado[3], janelaLado[4], esp, rnd(0, 1) > 0.5 and interior ~= "celeiro")
		-- Cunhais de pedra nas quinas das casas de tijolo.
		if estilo == "tijolo" then
			-- Placas finas só do lado de fora, alternando o comprimento em cada face a cada fiada.
			for _, xs in { -1, 1 } do
				for _, zs in { -1 } do -- só as quinas da frente (as que a rua vê)
					for k = 0, math.floor(H / 1.6) - 1 do
						local y = piso + 0.4 + k * 1.6
						local naFrente = if k % 2 == 0 then 1.4 else 0.95
						local noLado = if k % 2 == 0 then 0.95 else 1.4
						peca(m, "Cunhal", Vector3.new(naFrente, 0.75, 0.3), cf * CFrame.new(xs * (w / 2 - naFrente / 2 + 0.15), y, zs * (d / 2 + 0.05)), PEDRA3,
							M.Slate, { Sombra = false })
						peca(m, "Cunhal", Vector3.new(0.3, 0.75, noLado), cf * CFrame.new(xs * (w / 2 + 0.05), y, zs * (d / 2 - noLado / 2 + 0.15)), PEDRA3,
							M.Slate, { Sombra = false })
					end
				end
			end
		end
		-- Enxaimel: vigas escuras na frente e nos fundos.
		if estilo == "enxaimel" then
			for _, origem in { origemFrente, origemFundo } do
				for _, y in (if sobrado then { 0.35, 8.2, ANDAR + 0.9, ANDAR + 7.0, H - 0.3 } else { 0.35, 8.2, H - 0.3 }) do
					local trechos = if origem == origemFrente and y < altPorta then { { 0, porta[1] }, { porta[2], w } } else { { 0, w } }
					for _, trecho in trechos do
						if trecho[2] - trecho[1] > 0.3 then
							peca(m, "Viga", Vector3.new(trecho[2] - trecho[1], 0.45, 0.25), origem * CFrame.new((trecho[1] + trecho[2]) / 2, y, 0.1), MADEIRA_ESC,
								M.Wood, { Colide = false, Sombra = false })
						end
					end
				end
				for _, xv in { 0.25, w - 0.25, w / 2 - 2.5, w / 2 + 2.5 } do
					peca(m, "Esteio", Vector3.new(0.45, H, 0.25), origem * CFrame.new(xv, H / 2, 0.1), MADEIRA_ESC, M.Wood, { Colide = false, Sombra = false })
				end
				local baseMao = if sobrado then ANDAR + 7.2 else 8.4
				local meio = (baseMao + H - 0.5) / 2
				local vao = H - 0.5 - baseMao
				for _, xv in { 1.3, w - 1.3, w / 2 - 4.2, w / 2 + 4.2 } do
					peca(m, "MaoFrancesa", Vector3.new(0.3, vao / math.cos(R(35)), 0.22), origem * CFrame.new(xv, meio, 0.12)
						* CFrame.Angles(0, 0, R(if xv < w / 2 then 35 else -35)), MADEIRA_ESC, M.Wood, { Colide = false, Sombra = false })
				end
			end
		end
		-- Forro e telhado de duas águas (cumeeira ao longo de X).
		peca(m, "Forro", Vector3.new(w, 0.4, d), cf * CFrame.new(0, topo + 0.2, 0), RGB(120, 86, 56), M.WoodPlanks)
		local sobe = d * 0.38
		local corTelha = if estilo == "celeiro" then RGB(70, 66, 64) else escolha(TELHADO)
		local meia = d / 2 + 1.2
		local inclinacao = math.atan(sobe / (d / 2))
		local comprimento = meia / math.cos(inclinacao)
		for _, lado in { -1, 1 } do
			local cfAgua = cf * CFrame.new(0, topo + 0.4 + sobe / 2 - 0.45, lado * (d / 4 + 0.6)) * CFrame.Angles(lado * inclinacao, 0, 0)
			peca(m, "Telhado", Vector3.new(w + 2.4, 0.6, comprimento), cfAgua, corTelha, M.Slate)
			for k = 1, 3 do
				peca(m, "Telhas", Vector3.new(w + 2.5, 0.12, 0.3), cfAgua * CFrame.new(0, 0.35, -comprimento / 2 + k * comprimento / 4),
					corTelha:Lerp(RGB(0, 0, 0), 0.25), M.Slate, { Colide = false, Sombra = false })
			end
			peca(m, "Testeira", Vector3.new(w + 2.4, 0.7, 0.2), cfAgua * CFrame.new(0, -0.2, lado * (comprimento / 2 - 0.1)), MADEIRA_ESC, M.Wood,
				{ Colide = false, Sombra = false })
		end
		peca(m, "Cumeeira", Vector3.new(w + 2.6, 0.5, 0.7), cf * CFrame.new(0, topo + 0.45 + sobe, 0), corTelha:Lerp(RGB(0, 0, 0), 0.3), M.Slate)
		-- Oitões (triângulos nas laterais) com a janelinha redonda do sótão acesa.
		for _, lado in { -1, 1 } do
			local xo = lado * (w / 2 - esp / 2)
			peca(m, "Oitao", Vector3.new(esp, sobe, d / 2), cf * CFrame.new(xo, topo + 0.4 + sobe / 2, -d / 4), corParede, matParede, { Classe = "WedgePart" })
			peca(m, "Oitao", Vector3.new(esp, sobe, d / 2), cf * CFrame.new(xo, topo + 0.4 + sobe / 2, d / 4) * CFrame.Angles(0, math.pi, 0), corParede,
				matParede, { Classe = "WedgePart" })
			cilindro(m, "Oculo", 0.3, 1.6, cf * CFrame.new(lado * (w / 2 + 0.05), topo + 0.4 + sobe * 0.4, 0) * CFrame.Angles(0, 0, R(90)), MADEIRA_ESC, M.Wood,
				{ Colide = false, Sombra = false })
			cilindro(m, "OculoVidro", 0.32, 1.2, cf * CFrame.new(lado * (w / 2 + 0.06), topo + 0.4 + sobe * 0.4, 0) * CFrame.Angles(0, 0, R(90)),
				RGB(255, 214, 150), M.Neon, { Colide = false, Sombra = false, Transparencia = 0.35 })
		end
		-- Chaminé de fora, encostada nos fundos, com fumaça.
		local xL = w / 2 - 3.6
		local temChamine = interior ~= "celeiro" and (interior ~= "quarto" or rnd(0, 1) > 0.4)
		if temChamine then
			local altChamine = topo + sobe + 1.8
			peca(m, "Chamine", Vector3.new(2.2, altChamine, 2.2), cf * CFrame.new(xL, altChamine / 2, d / 2 + 1.1), escolha(TIJOLO), M.Brick)
			local boca = peca(m, "BocaChamine", Vector3.new(2.6, 0.4, 2.6), cf * CFrame.new(xL, altChamine + 0.2, d / 2 + 1.1), PEDRA2, M.Slate)
			for _, dx in { -0.45, 0.45 } do
				cilindro(m, "Pote", 0.8, 0.6, cf * CFrame.new(xL + dx, altChamine + 0.8, d / 2 + 1.1), RGB(150, 80, 60), M.SmoothPlastic, { Sombra = false })
			end
			local fumaca = Instance.new("Smoke")
			fumaca.Color = RGB(200, 196, 190)
			fumaca.Opacity = 0.1
			fumaca.Size = 2.5
			fumaca.RiseVelocity = 3
			fumaca.Parent = boca
		end
		-- Batente, porta entreaberta para dentro, degrau, capacho e lampião.
		local origemPorta = origemFrente * CFrame.new(porta[1], 0, 0)
		local espBat = esp + 0.25
		peca(m, "Batente", Vector3.new(0.35, altPorta + 0.3, espBat), origemPorta * CFrame.new(0, (altPorta + 0.3) / 2, -esp / 2), MADEIRA_ESC, M.Wood)
		peca(m, "Batente", Vector3.new(0.35, altPorta + 0.3, espBat), origemPorta * CFrame.new(larguraPorta, (altPorta + 0.3) / 2, -esp / 2), MADEIRA_ESC, M.Wood)
		peca(m, "Verga", Vector3.new(larguraPorta + 0.7, 0.45, espBat), origemPorta * CFrame.new(larguraPorta / 2, altPorta + 0.2, -esp / 2), MADEIRA_ESC, M.Wood)
		local corPorta = escolha({ RGB(90, 56, 34), RGB(60, 80, 64), RGB(110, 40, 36), RGB(50, 64, 90) })
		if interior == "celeiro" then
			-- Celeiro: duas folhas grandes abertas para fora, com o X de tábuas.
			for _, lado in { 0, 1 } do
				local giroFolha = if lado == 0 then R(-110) else R(110)
				local base = origemPorta * CFrame.new(lado * larguraPorta, altPorta / 2, 0.15) * CFrame.Angles(0, giroFolha, 0)
					* CFrame.new((if lado == 0 then 1 else -1) * larguraPorta / 4, 0, 0)
				peca(m, "Folha", Vector3.new(larguraPorta / 2, altPorta, 0.3), base, RGB(140, 46, 38), M.WoodPlanks)
				for _, a in { 1, -1 } do
					peca(m, "Travessa", Vector3.new(0.3, math.sqrt((larguraPorta / 2) ^ 2 + altPorta ^ 2) - 0.6, 0.12), base * CFrame.new(0, 0, 0.2)
						* CFrame.Angles(0, 0, a * math.atan((larguraPorta / 2) / altPorta)), RGB(236, 226, 206), M.Wood, { Colide = false, Sombra = false })
				end
			end
		else
			local folha = origemPorta * CFrame.new(0.2, altPorta / 2 - 0.05, -esp - 0.2) * CFrame.Angles(0, R(100), 0) * CFrame.new((larguraPorta - 0.2) / 2, 0, 0)
			peca(m, "Porta", Vector3.new(larguraPorta - 0.2, altPorta - 0.1, 0.3), folha, corPorta, M.WoodPlanks)
			for _, y in { -2.2, 2.2 } do
				peca(m, "Dobradica", Vector3.new(1.4, 0.25, 0.36), folha * CFrame.new(-(larguraPorta - 0.2) / 2 + 0.7, y, 0), FERRO, M.Metal,
					{ Colide = false, Sombra = false })
			end
			bola(m, "Macaneta", 0.25, folha * CFrame.new((larguraPorta - 0.2) / 2 - 0.45, 0, -0.25), LATAO, M.Metal, { Colide = false, Sombra = false })
		end
		peca(m, "Degrau", Vector3.new(larguraPorta + 1.2, 0.65, 2), cf * CFrame.new(0, 0.33, -d / 2 - 1.4), PEDRA, M.Slate)
		-- Marca invisível da porta (o teste da vila atravessa cada uma para ver se dá para entrar).
		local entrada = peca(m, "Entrada", Vector3.new(larguraPorta, altPorta, 0.2), cf * CFrame.new(0, piso + altPorta / 2, -d / 2 + esp / 2), RGB(255, 255, 255),
			M.SmoothPlastic, { Colide = false, Consulta = false, Transparencia = 1, Sombra = false })
		entrada:SetAttribute("Piso", piso + 0.2)
		peca(m, "Capacho", Vector3.new(larguraPorta - 1.2, 0.05, 1.2), cf * CFrame.new(0, 0.68, -d / 2 - 1.3), RGB(150, 110, 70), M.Fabric,
			{ Colide = false, Sombra = false })
		local lamp = origemFrente * CFrame.new(w / 2 + larguraPorta / 2 + 1.1, altPorta + 1.2, 0)
		peca(m, "Suporte", Vector3.new(0.15, 0.15, 1.1), lamp * CFrame.new(0, 0.9, 0.55), FERRO, M.Metal, { Colide = false, Sombra = false })
		peca(m, "LampiaoPorta", Vector3.new(0.75, 1, 0.75), lamp * CFrame.new(0, 0.2, 1.05), RGB(255, 226, 170), M.Glass,
			{ Colide = false, Transparencia = 0.4, Sombra = false })
		peca(m, "Chapeu", Vector3.new(0.9, 0.2, 0.9), lamp * CFrame.new(0, 0.8, 1.05), FERRO, M.Metal, { Colide = false, Sombra = false })
		local chamaPorta = peca(m, "ChamaPorta", Vector3.new(0.3, 0.45, 0.3), lamp * CFrame.new(0, 0.2, 1.05), FOGO, M.Neon, { Colide = false, Sombra = false })
		if numeroCasa % 2 == 0 or interior == "taverna" then
			luz(chamaPorta, LUZ_VELA, 13, 1, false)
		end
		chamaPorta:AddTag("Lobby_Chama")
		if interior ~= "celeiro" then
			for _, lado in { -1, 1 } do
				vaso(m, cf * CFrame.new(lado * (larguraPorta / 2 + 1.6), 0, -d / 2 - 1.5))
			end
		end
		if op.quintal then
			if numeroCasa % 2 == 0 then
				lenha(vila, cf * CFrame.new(w / 2 + 1.3, 0, 1) * CFrame.Angles(0, R(90), 0))
			else
				barril(vila, cf * CFrame.new(-w / 2 - 1.5, 0, -d / 2 + 2))
				caixote(vila, cf * CFrame.new(-w / 2 - 1.6, 0, -d / 2 + 4.4) * CFrame.Angles(0, R(rnd(-20, 20)), 0), 1.8)
			end
		end
		if NOME_LOJA[interior] then
			placaPendurada(m, cf * CFrame.new(-(w / 2 - 3.5), piso + 9.2, -d / 2 - 1.6), NOME_LOJA[interior])
		end
		-- Interior (dentro = chão do assoalho, coordenadas da casa).
		local dentro = cf * CFrame.new(0, piso + 0.2, 0)
		local teto = if sobrado then ANDAR - 0.4 else H - 0.2
		local xi, zi = w / 2 - esp, d / 2 - esp -- meia largura e meia profundidade por dentro
		local COSTAS_ESQ, COSTAS_DIR = CFrame.Angles(0, R(-90), 0), CFrame.Angles(0, R(90), 0)
		if interior ~= "celeiro" then
			tapete(m, dentro * CFrame.new(if sobrado then 1 else -0.5, 0, 0.5), math.min(w - 7, if sobrado then 6 else 8), math.min(d - 7, 6), escolha(TECIDO))
			lampiaoTeto(m, dentro * CFrame.new(if sobrado then 1.5 else 0, teto, 0), 16)
		end
		if sobrado then
			-- Escada: rampa (cunha que sobe para o fundo) com degraus em cima, junto da parede esquerda.
			local larguraEscada = 3.2
			local xE = -xi + larguraEscada / 2
			local z0, z1 = -zi + 0.8, zi - 3
			local L = z1 - z0
			local zFuro = z0 + L * 0.32
			local corEscada = escolha({ MADEIRA, RGB(96, 64, 40) })
			peca(m, "Rampa", Vector3.new(larguraEscada, ANDAR, L), dentro * CFrame.new(xE, ANDAR / 2, (z0 + z1) / 2), corEscada, M.WoodPlanks,
				{ Classe = "WedgePart" })
			local n = 12
			for k = 1, n do
				local yTopo = ANDAR * k / n
				peca(m, "Degrau", Vector3.new(larguraEscada, ANDAR / n, L / n), dentro * CFrame.new(xE, yTopo - ANDAR / (2 * n), z0 + (k - 0.5) * L / n),
					MADEIRA_CLARA, M.Wood, { Sombra = false })
			end
			-- Piso de cima com o furo da escada; patamar no fundo (onde a rampa chega).
			for _, r in retangulos(2 * xi, 2 * zi, { { 0, larguraEscada, zFuro + zi, z1 + zi } }) do
				peca(m, "Entrepiso", Vector3.new(r[2] - r[1], 0.4, r[4] - r[3]), dentro * CFrame.new(-xi + (r[1] + r[2]) / 2, ANDAR - 0.2, -zi + (r[3] + r[4]) / 2),
					RGB(130, 92, 58), M.WoodPlanks)
			end
			-- Guarda-corpo em volta do furo (o lado do patamar fica aberto).
			local xG = -xi + larguraEscada + 0.1
			local comp = z1 - zFuro
			peca(m, "Corrimao", Vector3.new(0.3, 0.25, comp), dentro * CFrame.new(xG, ANDAR + 3.1, (zFuro + z1) / 2), MADEIRA_ESC, M.Wood)
			peca(m, "Guarda", Vector3.new(0.2, 3, comp), dentro * CFrame.new(xG, ANDAR + 1.5, (zFuro + z1) / 2), RGB(0, 0, 0), M.SmoothPlastic,
				{ Transparencia = 1, Sombra = false })
			peca(m, "Corrimao", Vector3.new(larguraEscada, 0.25, 0.3), dentro * CFrame.new(xE, ANDAR + 3.1, zFuro - 0.1), MADEIRA_ESC, M.Wood)
			peca(m, "Guarda", Vector3.new(larguraEscada, 3, 0.2), dentro * CFrame.new(xE, ANDAR + 1.5, zFuro - 0.1), RGB(0, 0, 0), M.SmoothPlastic,
				{ Transparencia = 1, Sombra = false })
			local zb = zFuro + 0.6
			while zb < z1 - 0.2 do
				peca(m, "Balaustre", Vector3.new(0.18, 3, 0.18), dentro * CFrame.new(xG, ANDAR + 1.5, zb), MADEIRA, M.Wood, { Colide = false, Sombra = false })
				zb += 1.1
			end
			-- Quarto em cima (lado direito, longe do furo).
			local cima = dentro * CFrame.new(0, ANDAR, 0)
			local tetoCima = H - 0.2 - ANDAR
			cama(m, cima * CFrame.new(xi - 2.0, 0, zi - 3.5), escolha(TECIDO))
			criado(m, cima * CFrame.new(xi - 4.7, 0, zi - 0.8))
			armario(m, cima * CFrame.new(xi - 1.0, 0, -zi + 2.4) * COSTAS_DIR)
			bau(m, cima * CFrame.new(0.5, 0, -zi + 1.2) * CFrame.Angles(0, math.pi, 0))
			tapete(m, cima * CFrame.new(1.5, 0, -0.5), math.min(w - 9, 6), 4, escolha(TECIDO))
			lampiaoTeto(m, cima * CFrame.new(1.5, tetoCima, 0), 15)
			moedaEm(cima * CFrame.new(1.5, 0.2, 2.2))
		end
		local corQuadro = escolha({ RGB(60, 90, 130), RGB(130, 90, 60), RGB(90, 60, 100) })
		local function cestoPaes(cfCesto)
			cilindro(m, "Cesto", 0.8, 2, cfCesto * CFrame.new(0, 0.4, 0), RGB(170, 130, 80), M.Fabric, { Colide = false })
			for k = 0, 4 do
				bola(m, "Pao", 0.7, cfCesto * CFrame.Angles(0, R(k * 72), 0) * CFrame.new(0, 0.9, -0.45), escolha({ RGB(196, 140, 70), RGB(176, 116, 56) }),
					M.SmoothPlastic, { Colide = false, Sombra = false })
			end
		end
		local function saco(cfSaco, cor)
			peca(m, "Saco", Vector3.new(1.5, 1.8, 1.1), cfSaco * CFrame.new(0, 0.9, 0), cor or RGB(214, 200, 168), M.Fabric)
			peca(m, "Boca", Vector3.new(1.0, 0.4, 0.7), cfSaco * CFrame.new(0, 2.0, 0), (cor or RGB(214, 200, 168)):Lerp(RGB(0, 0, 0), 0.15), M.Fabric,
				{ Colide = false, Sombra = false })
		end
		if interior == "padaria" then
			-- Forno de lenha abobadado no fundo, balcão de pães na frente e mesa de sovar.
			local cfForno = dentro * CFrame.new(xL, 0, zi - 2.2)
			peca(m, "FornoBase", Vector3.new(4.6, 2.6, 3.8), cfForno * CFrame.new(0, 1.3, 0), TIJOLO[2], M.Brick)
			bola(m, "Abobada", 4, cfForno * CFrame.new(0, 2.6, 0.2), TIJOLO[1], M.Brick)
			peca(m, "BocaForno", Vector3.new(1.6, 1.1, 0.2), cfForno * CFrame.new(0, 3.0, -1.82), RGB(40, 24, 16), M.Brick, { Colide = false })
			local brasa = peca(m, "Brasa", Vector3.new(1.3, 0.3, 0.1), cfForno * CFrame.new(0, 2.7, -1.9), RGB(255, 110, 40), M.Neon, { Colide = false, Sombra = false })
			luz(brasa, RGB(255, 150, 70), 12, 1.3, false)
			brasa:AddTag("Lobby_Chama")
			cilindro(m, "CanoForno", teto - 4.4, 0.8, cfForno * CFrame.new(0, 4.4 + (teto - 4.4) / 2, 0.8), PEDRA2, M.Slate)
			peca(m, "Pa", Vector3.new(0.15, 0.15, 4.5), cfForno * CFrame.new(-2.8, 2.2, -1.2) * CFrame.Angles(R(-35), 0, 0), MADEIRA_CLARA, M.Wood,
				{ Colide = false, Sombra = false })
			balcao(m, dentro * CFrame.new(xi - 3.6, 0, -zi + 4.2), 6, 3)
			for k = 0, 2 do
				cestoPaes(dentro * CFrame.new(xi - 5.6 + k * 2, 3.1, -zi + 4.2))
			end
			mesa(m, dentro * CFrame.new(0.2, 0, 1.4), MADEIRA_CLARA)
			for k = 0, 2 do
				saco(dentro * CFrame.new(-xi + 4.4 + k * 1.6, 0, zi - 1.0) * CFrame.Angles(0, R(rnd(-15, 15)), 0))
			end
			prateleira(m, dentro * CFrame.new(xi - 0.6, 0, 1.0) * COSTAS_DIR)
		elseif interior == "ferraria" then
			-- Forja com carvão aceso e coifa, bigorna no toco, tina d'água e as ferramentas na parede.
			local cfForja = dentro * CFrame.new(xL, 0, zi - 2.0)
			peca(m, "Forja", Vector3.new(4.6, 2.8, 3.4), cfForja * CFrame.new(0, 1.4, 0), PEDRA2, M.Cobblestone)
			local carvao = peca(m, "Carvao", Vector3.new(3.4, 0.25, 2.2), cfForja * CFrame.new(0, 2.9, -0.2), RGB(255, 96, 30), M.Neon, { Colide = false, Sombra = false })
			local fogo = Instance.new("Fire")
			fogo.Size = 2.5
			fogo.Heat = 5
			fogo.Color = RGB(255, 140, 60)
			fogo.SecondaryColor = RGB(255, 60, 20)
			fogo.Parent = carvao
			luz(carvao, RGB(255, 130, 60), 15, 1.6, false)
			carvao:AddTag("Lobby_Chama")
			peca(m, "Coifa", Vector3.new(4.2, 1.6, 3), cfForja * CFrame.new(0, 6.4, 0.2), PEDRA, M.Slate)
			peca(m, "Duto", Vector3.new(1.8, teto - 7.2, 1.8), cfForja * CFrame.new(0, 7.2 + (teto - 7.2) / 2, 0.8), PEDRA, M.Slate)
			peca(m, "Fole", Vector3.new(1.6, 0.7, 2.4), cfForja * CFrame.new(-3.3, 2.6, 0.2), RGB(90, 60, 40), M.Fabric)
			local cfBig = dentro * CFrame.new(1.6, 0, 0)
			cilindro(m, "Toco", 1.8, 1.6, cfBig * CFrame.new(0, 0.9, 0), RGB(100, 70, 44), M.Wood)
			peca(m, "Bigorna", Vector3.new(2, 0.7, 0.9), cfBig * CFrame.new(0, 2.15, 0), RGB(60, 60, 64), M.Metal)
			peca(m, "BigornaPe", Vector3.new(1.1, 0.5, 0.7), cfBig * CFrame.new(0, 1.85, 0), RGB(54, 54, 58), M.Metal)
			peca(m, "Chifre", Vector3.new(0.8, 0.45, 0.45), cfBig * CFrame.new(-1.3, 2.25, 0), RGB(60, 60, 64), M.Metal, { Forma = CILINDRO })
			peca(m, "Martelo", Vector3.new(0.14, 0.14, 1.3), cfBig * CFrame.new(0.4, 2.6, 0.1) * CFrame.Angles(0, R(30), 0), MADEIRA_CLARA, M.Wood,
				{ Colide = false, Sombra = false })
			peca(m, "Cabeca", Vector3.new(0.5, 0.3, 0.3), cfBig * CFrame.new(0.1, 2.62, -0.45) * CFrame.Angles(0, R(30), 0), FERRO, M.Metal,
				{ Colide = false, Sombra = false })
			cilindro(m, "Tina", 1.4, 2.4, dentro * CFrame.new(xi - 1.6, 0.7, -0.6), RGB(110, 76, 46), M.Wood)
			cilindro(m, "Agua", 0.1, 2.1, dentro * CFrame.new(xi - 1.6, 1.36, -0.6), RGB(56, 90, 100), M.Glass, { Colide = false, Sombra = false, Transparencia = 0.2 })
			-- Painel de ferramentas na parede direita.
			local cfPainel = dentro * CFrame.new(xi - 0.15, 0, -zi + 3.6) * COSTAS_DIR
			peca(m, "Painel", Vector3.new(4, 3, 0.2), cfPainel * CFrame.new(0, 4.5, 0), MADEIRA, M.WoodPlanks, { Colide = false })
			for k = 0, 4 do
				local cfF = cfPainel * CFrame.new(-1.6 + k * 0.8, 4.4, -0.2)
				peca(m, "Cabo", Vector3.new(0.12, 2.2, 0.12), cfF, MADEIRA_CLARA, M.Wood, { Colide = false, Sombra = false })
				peca(m, "Ferro", Vector3.new(if k % 2 == 0 then 0.5 else 0.25, 0.35, 0.12), cfF * CFrame.new(0, 1.1, 0), RGB(130, 130, 136), M.Metal,
					{ Colide = false, Sombra = false })
			end
			for k = 0, 3 do
				peca(m, "Barra", Vector3.new(3, 0.3, 0.3), dentro * CFrame.new(-0.5, 0.15 + k * 0.3, zi - 1.2 + (k % 2) * 0.3), RGB(90, 86, 84), M.Metal,
					{ Sombra = false })
			end
			for k = 0, 2 do
				peca(m, "Ferradura", Vector3.new(0.7, 0.8, 0.1), dentro * CFrame.new(xi - 0.2, 6.2, 1.2 + k * 1.1) * COSTAS_DIR, RGB(110, 108, 110), M.Metal,
					{ Colide = false, Sombra = false })
			end
			barril(m, dentro * CFrame.new(xi - 1.4, 0, zi - 1.4))
		elseif interior == "armazem" then
			-- Armazém: balcão, prateleiras de potes, barris, sacos, caixotes de maçã e queijos.
			balcao(m, dentro * CFrame.new(xi - 3.6, 0, -zi + 4.2), 6, 3)
			for k = 0, 2 do
				cilindro(m, "Queijo", 0.5, 1.1, dentro * CFrame.new(xi - 5.4 + k * 1.3, 3.45, -zi + 4.0), RGB(236, 196, 90), M.SmoothPlastic,
					{ Colide = false, Sombra = false })
			end
			prateleira(m, dentro * CFrame.new(xi - 0.6, 0, 0.8) * COSTAS_DIR)
			prateleira(m, dentro * CFrame.new(xi - 2.6, 0, zi - 0.6)) -- ao lado da janela dos fundos, não na frente dela
			for k = 0, 1 do
				local cfC = dentro * CFrame.new(xi - 1.4 - k * 2.3, 0, -zi + 1.4)
				caixote(m, cfC, 2)
				for t = 0, 3 do
					bola(m, "Maca", 0.6, cfC * CFrame.new(-0.45 + (t % 2) * 0.9, 2.2, -0.4 + math.floor(t / 2) * 0.8),
						escolha({ RGB(190, 40, 40), RGB(160, 30, 36), RGB(120, 170, 60) }), M.SmoothPlastic, { Colide = false, Sombra = false })
				end
			end
			barril(m, dentro * CFrame.new(xi - 1.4, 0, zi - 1.4))
			barril(m, dentro * CFrame.new(xi - 3.6, 0, zi - 1.4))
			for k = 0, 2 do
				saco(dentro * CFrame.new(-xi + 4.4 + k * 1.6, 0, zi - 1.0) * CFrame.Angles(0, R(rnd(-15, 15)), 0), escolha({ RGB(214, 200, 168), RGB(190, 170, 130) }))
			end
			for k = 0, 2 do
				peca(m, "Linguica", Vector3.new(0.3, 1.4, 0.3), dentro * CFrame.new(0.5 + k * 0.7, teto - 1, -zi + 4.2), RGB(140, 60, 50), M.SmoothPlastic,
					{ Colide = false, Sombra = false })
			end
		elseif interior == "botica" then
			-- Botica: garrafas coloridas no fundo, ervas secando no teto, almofariz e caldeirão.
			balcao(m, dentro * CFrame.new(xi - 3.6, 0, -zi + 4.2), 6, 3)
			garrafas(m, dentro * CFrame.new(xi - 3.3, 0, zi - 0.5), 5.4,
				{ RGB(60, 150, 90), RGB(150, 40, 60), RGB(60, 80, 170), RGB(200, 160, 40), RGB(140, 60, 160) })
			garrafas(m, dentro * CFrame.new(xi - 0.5, 0, 1.2) * COSTAS_DIR, 5, { RGB(60, 150, 90), RGB(150, 40, 60), RGB(200, 160, 40) })
			cilindro(m, "Almofariz", 0.6, 0.8, dentro * CFrame.new(xi - 4.8, 3.5, -zi + 4.2), PEDRA3, M.Slate, { Colide = false, Sombra = false })
			peca(m, "Pilao", Vector3.new(0.15, 0.9, 0.15), dentro * CFrame.new(xi - 4.7, 3.9, -zi + 4.2) * CFrame.Angles(0, 0, R(20)), PEDRA3, M.Slate,
				{ Colide = false, Sombra = false })
			local cfCald = dentro * CFrame.new(-0.6, 0, 1.6)
			bola(m, "Caldeirao", 2.2, cfCald * CFrame.new(0, 1.2, 0), RGB(40, 40, 44), M.Metal)
			local caldo = peca(m, "Caldo", Vector3.new(0.1, 1.5, 1.5), cfCald * CFrame.new(0, 2.2, 0) * CFrame.Angles(0, 0, R(90)), RGB(90, 220, 120), M.Neon,
				{ Colide = false, Sombra = false, Forma = CILINDRO })
			luz(caldo, RGB(120, 255, 150), 8, 0.8, false)
			for k = 0, 5 do
				peca(m, "Erva", Vector3.new(0.4, 1.2, 0.4), dentro * CFrame.new(-1.5 + k * 0.9, teto - 0.9, -1.5), escolha({ RGB(80, 120, 60), RGB(110, 130, 70) }),
					M.Grass, { Colide = false, Sombra = false })
			end
			estante(m, dentro * CFrame.new(xi - 0.85, 0, zi - 3.0) * COSTAS_DIR)
		elseif interior == "sala" and sobrado then
			lareira(m, dentro * CFrame.new(xL, 0, zi - 1.1), teto)
			poltrona(m, dentro * CFrame.new(xL, 0, zi - 5.6) * CFrame.Angles(0, math.pi, 0), escolha({ RGB(120, 30, 40), RGB(40, 80, 60), RGB(70, 50, 90) }))
			mesa(m, dentro * CFrame.new(-0.6, 0, -1.4))
			cadeira(m, dentro * CFrame.new(-0.6, 0, -3.6) * CFrame.Angles(0, math.pi, 0))
			cadeira(m, dentro * CFrame.new(-0.6, 0, 0.8))
			relogioPendulo(m, dentro * CFrame.new(xi - 0.6, 0, -zi + 2.4) * COSTAS_DIR)
		elseif interior == "quarto" then
			cama(m, dentro * CFrame.new(-xi + 2.0, 0, zi - 3.5), escolha(TECIDO))
			criado(m, dentro * CFrame.new(-xi + 5.0, 0, zi - 0.8))
			bau(m, dentro * CFrame.new(-xi + 2.0, 0, zi - 8.0))
			armario(m, dentro * CFrame.new(xi - 1.0, 0, -zi + 2.4) * COSTAS_DIR)
			estante(m, dentro * CFrame.new(-xi + 0.85, 0, -zi + 2.6) * COSTAS_ESQ)
			relogioPendulo(m, dentro * CFrame.new(xi - 0.6, 0, zi - 2.2) * COSTAS_DIR)
			quadro(m, dentro * CFrame.new(-xi + 2.0, 5.6, zi - 0.1), corQuadro)
		elseif interior == "cozinha" then
			fogao(m, dentro * CFrame.new(xL, 0, zi - 1.1), teto)
			balcao(m, dentro * CFrame.new(-xi + 1.0, 0, 0.5) * COSTAS_ESQ, math.min(d - 6, 8), 3)
			mesa(m, dentro * CFrame.new(0.8, 0, 0.8))
			cadeira(m, dentro * CFrame.new(0.8, 0, -1.4) * CFrame.Angles(0, math.pi, 0))
			cadeira(m, dentro * CFrame.new(0.8, 0, 3.0))
			prateleira(m, dentro * CFrame.new(xi - 0.6, 0, -zi + 3.2) * COSTAS_DIR)
			barril(m, dentro * CFrame.new(xi - 1.4, 0, -zi + 1.4))
			caixote(m, dentro * CFrame.new(-xi + 1.4, 0, -zi + 1.4), 1.8)
			caixote(m, dentro * CFrame.new(-xi + 1.4, 1.8, -zi + 1.4) * CFrame.Angles(0, R(20), 0), 1.4)
			quadro(m, dentro * CFrame.new(-xi + 0.1, 5.4, -d / 4) * COSTAS_ESQ, corQuadro)
		elseif interior == "taverna" then
			lareira(m, dentro * CFrame.new(xL, 0, zi - 1.1), teto)
			balcao(m, dentro * CFrame.new(-xi + 4.0, 0, 1.5) * CFrame.Angles(0, R(90), 0), 8, 3.4)
			for k = 0, 2 do
				barril(m, dentro * CFrame.new(-xi + 1.3, 0, -1.0 + k * 2.4))
				banqueta(m, dentro * CFrame.new(-xi + 6.0, 0, -1.2 + k * 2.4))
			end
			-- Prateleira de garrafas atrás do balcão.
			local cfPrat = dentro * CFrame.new(-xi + 0.5, 0, 1.5) * COSTAS_ESQ
			for _, y in { 5.2, 6.6 } do
				peca(m, "Prateleira", Vector3.new(7, 0.18, 0.9), cfPrat * CFrame.new(0, y, 0.1), MADEIRA, M.Wood, { Colide = false })
				for k = 0, 8 do
					local cor = escolha({ RGB(40, 90, 50), RGB(110, 60, 30), RGB(60, 40, 30), RGB(170, 150, 90) })
					cilindro(m, "Garrafa", 0.8, 0.36, cfPrat * CFrame.new(-3.1 + k * 0.78, y + 0.5, 0.1), cor, M.Glass,
						{ Colide = false, Sombra = false, Transparencia = 0.15 })
					cilindro(m, "Gargalo", 0.3, 0.14, cfPrat * CFrame.new(-3.1 + k * 0.78, y + 1.05, 0.1), cor, M.Glass, { Colide = false, Sombra = false })
				end
			end
			for _, t in { { 1.0, 1.8 }, { 6.0, -1.2 } } do
				mesa(m, dentro * CFrame.new(t[1], 0, t[2]))
				cadeira(m, dentro * CFrame.new(t[1], 0, t[2] - 2.2) * CFrame.Angles(0, math.pi, 0))
				cadeira(m, dentro * CFrame.new(t[1], 0, t[2] + 2.2))
			end
			lampiaoTeto(m, cf * CFrame.new(-4, topo, 2), 16)
			barril(m, dentro * CFrame.new(xi - 1.4, 0, -zi + 1.4))
			quadro(m, dentro * CFrame.new(xi - 0.1, 5.6, -d / 5) * COSTAS_DIR, corQuadro)
			placaPendurada(m, cf * CFrame.new(-(w / 2 - 3.5), piso + 9.2, -d / 2 - 1.6), "TAVERNA")
		elseif interior == "celeiro" then
			for k = 0, 5 do
				local fila = math.floor(k / 3)
				peca(m, "Feno", Vector3.new(3, 2.2, 2.2), dentro * CFrame.new(-xi + 2 + (k % 3) * 3.1, 1.1 + fila * 2.2, zi - 1.4 - fila * 0.3),
					RGB(212, 178, 92), M.Grass)
			end
			peca(m, "Mezanino", Vector3.new(w - 1.4, 0.4, 5), dentro * CFrame.new(0, 7.4, zi - 2.5), RGB(120, 86, 56), M.WoodPlanks)
			for _, xv in { -xi + 0.4, xi - 0.4 } do
				peca(m, "Pilar", Vector3.new(0.6, 7.4, 0.6), dentro * CFrame.new(xv, 3.7, zi - 5), MADEIRA_ESC, M.Wood)
			end
			-- Escada de subir (treliça) até o mezanino.
			peca(m, "Escada", Vector3.new(2, 8, 2), dentro * CFrame.new(xi - 1.6, 4, zi - 6.2), MADEIRA, M.Wood, { Classe = "TrussPart" })
			for k = 0, 2 do
				peca(m, "Feno", Vector3.new(3, 2.2, 2.2), dentro * CFrame.new(-xi + 2.5 + k * 3.3, 8.7, zi - 1.8), RGB(220, 186, 100), M.Grass)
			end
			lampiaoTeto(m, cf * CFrame.new(0, topo, -1), 18)
			barril(m, dentro * CFrame.new(xi - 1.4, 0, -zi + 1.4))
			caixote(m, dentro * CFrame.new(-xi + 1.4, 0, -zi + 1.4), 2)
			peca(m, "Forcado", Vector3.new(0.12, 5, 0.12), dentro * CFrame.new(-xi + 0.5, 2.5, -zi + 4) * CFrame.Angles(R(10), 0, 0), MADEIRA_CLARA, M.Wood,
				{ Colide = false, Sombra = false })
		else -- sala
			lareira(m, dentro * CFrame.new(xL, 0, zi - 1.1), teto)
			poltrona(m, dentro * CFrame.new(xL, 0, zi - 5.6) * CFrame.Angles(0, math.pi, 0), escolha({ RGB(120, 30, 40), RGB(40, 80, 60), RGB(70, 50, 90) }))
			mesa(m, dentro * CFrame.new(-2.4, 0, -0.6))
			cadeira(m, dentro * CFrame.new(-2.4, 0, -2.8) * CFrame.Angles(0, math.pi, 0))
			cadeira(m, dentro * CFrame.new(-2.4, 0, 1.6))
			estante(m, dentro * CFrame.new(-xi + 0.85, 0, zi - 2.6) * COSTAS_ESQ)
			relogioPendulo(m, dentro * CFrame.new(xi - 0.6, 0, -zi + 2.4) * COSTAS_DIR)
			quadro(m, dentro * CFrame.new(-xi + 0.1, 5.4, -d / 4) * COSTAS_ESQ, corQuadro)
		end
		-- Pontos: duas moedas dentro e um nascimento na frente.
		if NOME_LOJA[interior] then
			moedaEm(cf * CFrame.new(0, piso + 0.2, -d / 5))
			moedaEm(cf * CFrame.new(-1, piso + 0.2, 3.7))
		else
			moedaEm(cf * CFrame.new(w / 5, piso + 0.2, -d / 5))
			moedaEm(cf * CFrame.new(w / 5, piso + 0.2, d / 5))
		end
		spawnEm(cf * CFrame.new(0, 0.2, -d / 2 - 4.5) * CFrame.Angles(0, math.pi, 0))
		return m, cf
	end

	-- =================================================================================================
	-- Capela com torre do sino (frente em -Z antes de girar)
	-- =================================================================================================
	local function capela(cf)
		local m = Instance.new("Model")
		m.Name = "Capela"
		m.Parent = vila
		local w, d, H, esp, piso = 22, 34, 15, 1, 1.3
		local cor = RGB(176, 168, 152)
		peca(m, "Alicerce", Vector3.new(w + 2, piso, d + 2), cf * CFrame.new(0, piso / 2, 0), PEDRA2, M.Cobblestone)
		peca(m, "Piso", Vector3.new(w, 0.2, d), cf * CFrame.new(0, piso + 0.1, 0), RGB(150, 140, 128), M.Slate)
		for k = 0, 7 do
			peca(m, "Lajota", Vector3.new(w - 1, 0.05, 0.12), cf * CFrame.new(0, piso + 0.22, -d / 2 + 4 * k + 2), RGB(120, 112, 100), M.Slate,
				{ Colide = false, Sombra = false })
		end
		local frente = cf * CFrame.new(w / 2, piso, -d / 2) * CFrame.Angles(0, math.pi, 0)
		parede(m, frente, w, H, esp, { { w / 2 - 3, w / 2 + 3, 0, 10 } }, cor, M.Cobblestone)
		local fundo = cf * CFrame.new(-w / 2, piso, d / 2)
		local janelaAltar = { w / 2 - 2, w / 2 + 2, 4, 12 }
		parede(m, fundo, w, H, esp, { janelaAltar }, cor, M.Cobblestone)
		local vitrais = {}
		for k = 0, 3 do
			local z0 = 4.5 + k * 7.5
			table.insert(vitrais, { z0, z0 + 2.8, 4, 12 })
		end
		local esq = cf * CFrame.new(-w / 2, piso, -d / 2) * CFrame.Angles(0, R(-90), 0)
		local dir = cf * CFrame.new(w / 2, piso, d / 2) * CFrame.Angles(0, R(90), 0)
		parede(m, esq, d, H, esp, vitrais, cor, M.Cobblestone)
		parede(m, dir, d, H, esp, vitrais, cor, M.Cobblestone)
		local CORES_VITRAL = { RGB(180, 40, 50), RGB(40, 90, 180), RGB(220, 170, 40), RGB(60, 150, 80), RGB(130, 60, 170) }
		local function vitral(origem, v)
			for k = 0, 5 do
				peca(m, "Vitral", Vector3.new(v[2] - v[1], (v[4] - v[3]) / 6, 0.12),
					origem * CFrame.new((v[1] + v[2]) / 2, v[3] + (k + 0.5) * (v[4] - v[3]) / 6, -esp / 2), escolha(CORES_VITRAL), M.Glass,
					{ Transparencia = 0.3, Sombra = false })
			end
			peca(m, "Chumbo", Vector3.new(0.1, v[4] - v[3], 0.16), origem * CFrame.new((v[1] + v[2]) / 2, (v[3] + v[4]) / 2, -esp / 2), FERRO, M.Metal,
				{ Colide = false, Sombra = false })
			peca(m, "Arco", Vector3.new(v[2] - v[1] + 0.8, 0.7, esp + 0.3), origem * CFrame.new((v[1] + v[2]) / 2, v[4] + 0.35, -esp / 2), PEDRA2, M.Slate)
			peca(m, "Peitoril", Vector3.new(v[2] - v[1] + 0.8, 0.3, esp + 0.5), origem * CFrame.new((v[1] + v[2]) / 2, v[3] - 0.15, -esp / 2), PEDRA2, M.Slate)
		end
		for _, lado in { esq, dir } do
			for _, v in vitrais do
				vitral(lado, v)
			end
			-- Contrafortes entre os vitrais.
			for k = 0, 4 do
				local zc = 3 + k * 7.5
				peca(m, "Contraforte", Vector3.new(1.2, H * 0.75, 1.4), lado * CFrame.new(zc, H * 0.375, 0.7), PEDRA2, M.Cobblestone)
				peca(m, "Contraforte", Vector3.new(1.2, 2, 1), lado * CFrame.new(zc, H * 0.75 + 0.6, 0.45) * CFrame.Angles(R(-30), 0, 0), PEDRA2, M.Cobblestone,
					{ Sombra = false })
			end
		end
		vitral(fundo, janelaAltar)
		cilindro(m, "Rosacea", 0.3, 3.4, fundo * CFrame.new(w / 2, H + 3.4, 0.1) * CFrame.Angles(R(90), 0, 0), RGB(200, 60, 80), M.Glass,
			{ Transparencia = 0.2, Sombra = false })
		cilindro(m, "RosaceaAro", 0.25, 4, fundo * CFrame.new(w / 2, H + 3.4, 0.05) * CFrame.Angles(R(90), 0, 0), PEDRA2, M.Slate, { Sombra = false })
		-- Telhado alto (cumeeira ao longo de Z) e oitões de triângulo.
		local topo = piso + H
		local sobe = 9
		local inc = math.atan(sobe / (w / 2))
		local comp = (w / 2 + 1.5) / math.cos(inc)
		for _, lado in { -1, 1 } do
			local cfAgua = cf * CFrame.new(lado * (w / 4 + 0.7), topo + sobe / 2 - 0.5, 0) * CFrame.Angles(0, 0, -lado * inc)
			peca(m, "Telhado", Vector3.new(comp, 0.8, d + 3), cfAgua, RGB(60, 62, 72), M.Slate)
			for k = 1, 6 do
				peca(m, "Telhas", Vector3.new(0.3, 0.14, d + 3.1), cfAgua * CFrame.new(-comp / 2 + k * comp / 7, 0.45, 0), RGB(48, 50, 58), M.Slate,
					{ Colide = false, Sombra = false })
			end
		end
		peca(m, "Cumeeira", Vector3.new(0.8, 0.6, d + 3.2), cf * CFrame.new(0, topo + sobe + 0.1, 0), RGB(44, 46, 54), M.Slate)
		for _, zg in { -d / 2 + esp / 2, d / 2 - esp / 2 } do
			triangulo(m, "Oitao", cf * Vector3.new(-w / 2, topo, zg), cf * Vector3.new(w / 2, topo, zg), cf * Vector3.new(0, topo + sobe, zg), esp, cor,
				M.Cobblestone)
		end
		-- Torre oca com portas na frente e atrás.
		local torre = cf * CFrame.new(0, 0, -d / 2 - 4)
		local Ht = 26
		local portaTorre = { 2, 6, piso, 10.5 }
		parede(m, torre * CFrame.new(4, 0, -4) * CFrame.Angles(0, math.pi, 0), 8, Ht, 1, { portaTorre }, cor, M.Cobblestone)
		parede(m, torre * CFrame.new(-4, 0, 4), 8, Ht, 1, { portaTorre }, cor, M.Cobblestone)
		parede(m, torre * CFrame.new(-4, 0, -4) * CFrame.Angles(0, R(-90), 0), 8, Ht, 1, { { 3.4, 4.6, 15, 19 } }, cor, M.Cobblestone)
		parede(m, torre * CFrame.new(4, 0, 4) * CFrame.Angles(0, R(90), 0), 8, Ht, 1, { { 3.4, 4.6, 15, 19 } }, cor, M.Cobblestone)
		peca(m, "PisoTorre", Vector3.new(7.8, piso, 7.8), torre * CFrame.new(0, piso / 2, 0), PEDRA2, M.Slate)
		peca(m, "ArcoPorta", Vector3.new(5, 0.8, 1.4), torre * CFrame.new(0, 10.9, -4.2), PEDRA2, M.Slate)
		for _, xs in { -2.3, 2.3 } do
			peca(m, "Ombreira", Vector3.new(0.6, 9.2, 1.3), torre * CFrame.new(xs, piso + 4.6, -4.15), PEDRA2, M.Slate)
		end
		for k = 0, 1 do
			peca(m, "Escada", Vector3.new(8.4, 0.45 * (k + 1), 1.3), torre * CFrame.new(0, 0.225 * (k + 1), -5.95 + k * 1.2), PEDRA, M.Slate)
		end
		peca(m, "Cornija", Vector3.new(9, 0.8, 9), torre * CFrame.new(0, Ht + 0.4, 0), PEDRA2, M.Slate)
		for _, xz in { { -3.4, -3.4 }, { 3.4, -3.4 }, { -3.4, 3.4 }, { 3.4, 3.4 } } do
			peca(m, "Pilar", Vector3.new(1.2, 7, 1.2), torre * CFrame.new(xz[1], Ht + 4.3, xz[2]), cor, M.Cobblestone)
		end
		for _, lado in { -1, 1 } do
			peca(m, "Parapeito", Vector3.new(5.6, 1.2, 0.5), torre * CFrame.new(0, Ht + 1.4, lado * 3.6), cor, M.Cobblestone)
			peca(m, "Parapeito", Vector3.new(0.5, 1.2, 5.6), torre * CFrame.new(lado * 3.6, Ht + 1.4, 0), cor, M.Cobblestone)
		end
		peca(m, "Laje", Vector3.new(9, 0.8, 9), torre * CFrame.new(0, Ht + 8.2, 0), PEDRA2, M.Slate)
		peca(m, "Viga", Vector3.new(7.4, 0.5, 0.5), torre * CFrame.new(0, Ht + 7.4, 0), MADEIRA_ESC, M.Wood)
		cilindro(m, "Sino", 2.2, 2.4, torre * CFrame.new(0, Ht + 5.6, 0), RGB(176, 130, 60), M.Metal)
		bola(m, "SinoTopo", 2.3, torre * CFrame.new(0, Ht + 6.6, 0), RGB(176, 130, 60), M.Metal)
		cilindro(m, "SinoBoca", 0.35, 3, torre * CFrame.new(0, Ht + 4.55, 0), RGB(160, 116, 52), M.Metal)
		bola(m, "Badalo", 0.6, torre * CFrame.new(0, Ht + 4.2, 0), RGB(90, 80, 70), M.Metal, { Sombra = false })
		-- Agulha (pirâmide de quatro triângulos) e cruz.
		local baseY, pontaY = Ht + 8.6, Ht + 19
		local cantos = { Vector3.new(-4.3, baseY, -4.3), Vector3.new(4.3, baseY, -4.3), Vector3.new(4.3, baseY, 4.3), Vector3.new(-4.3, baseY, 4.3) }
		local ponta = torre * Vector3.new(0, pontaY, 0)
		for i = 1, 4 do
			triangulo(m, "Agulha", torre * cantos[i], torre * cantos[i % 4 + 1], ponta, 0.4, RGB(54, 56, 66), M.Slate)
		end
		peca(m, "Cruz", Vector3.new(0.4, 3, 0.4), torre * CFrame.new(0, pontaY + 1.3, 0), RGB(200, 170, 90), M.Metal)
		peca(m, "CruzBraco", Vector3.new(1.6, 0.4, 0.4), torre * CFrame.new(0, pontaY + 2, 0), RGB(200, 170, 90), M.Metal)
		-- Relógio da torre.
		cilindro(m, "RelogioTorre", 0.3, 3.4, torre * CFrame.new(0, 20, -4.1) * CFrame.Angles(R(90), 0, 0), RGB(236, 226, 200), M.SmoothPlastic,
			{ Sombra = false })
		cilindro(m, "RelogioAro", 0.25, 3.9, torre * CFrame.new(0, 20, -4.05) * CFrame.Angles(R(90), 0, 0), RGB(60, 50, 40), M.Metal, { Sombra = false })
		peca(m, "Ponteiro", Vector3.new(0.18, 1.3, 0.1), torre * CFrame.new(0, 20.5, -4.3), FERRO, M.Metal, { Colide = false, Sombra = false })
		peca(m, "Ponteiro", Vector3.new(0.9, 0.18, 0.1), torre * CFrame.new(0.35, 20, -4.3), FERRO, M.Metal, { Colide = false, Sombra = false })
		-- Dentro: bancos virados para o altar (+Z), altar, velas e tapete.
		local dentro = cf * CFrame.new(0, piso + 0.2, 0)
		for fila = 0, 5 do
			for _, lado in { -1, 1 } do
				local b = dentro * CFrame.new(lado * 5, 0, -9 + fila * 3.6)
				peca(m, "Banco", Vector3.new(7, 0.3, 1.4), b * CFrame.new(0, 1.7, 0), MADEIRA, M.Wood)
				peca(m, "Encosto", Vector3.new(7, 1.6, 0.25), b * CFrame.new(0, 2.6, -0.65), MADEIRA, M.Wood)
				for _, xb in { -3.3, 3.3 } do
					peca(m, "PeBanco", Vector3.new(0.3, 2.6, 1.5), b * CFrame.new(xb, 1.3, -0.05), MADEIRA_ESC, M.Wood)
				end
			end
		end
		peca(m, "Estrado", Vector3.new(14, 1, 6), dentro * CFrame.new(0, 0.5, d / 2 - 4.5), PEDRA2, M.Slate)
		peca(m, "Degrau", Vector3.new(6, 0.5, 1), dentro * CFrame.new(0, 0.25, d / 2 - 8), PEDRA2, M.Slate)
		peca(m, "Altar", Vector3.new(6, 3.4, 2.4), dentro * CFrame.new(0, 2.7, d / 2 - 4), RGB(220, 214, 200), M.Marble)
		peca(m, "Toalha", Vector3.new(6.2, 0.15, 2.6), dentro * CFrame.new(0, 4.45, d / 2 - 4), RGB(150, 30, 40), M.Fabric)
		peca(m, "Franja", Vector3.new(6.25, 0.8, 0.05), dentro * CFrame.new(0, 4.1, d / 2 - 5.33), RGB(210, 170, 80), M.Fabric, { Colide = false, Sombra = false })
		for _, xv in { -2.4, -1.2, 1.2, 2.4 } do
			cilindro(m, "Candelabro", 1.2, 0.3, dentro * CFrame.new(xv, 5.1, d / 2 - 4), LATAO, M.Metal, { Colide = false, Sombra = false })
			vela(m, dentro * CFrame.new(xv, 5.7, d / 2 - 4))
		end
		local brilhoAltar = peca(m, "BrilhoAltar", Vector3.new(0.2, 0.2, 0.2), dentro * CFrame.new(0, 6.6, d / 2 - 4.5), FOGO, M.Neon,
			{ Colide = false, Sombra = false, Transparencia = 1 })
		luz(brilhoAltar, LUZ_VELA, 16, 1.1, false)
		peca(m, "Livro", Vector3.new(1.2, 0.2, 0.9), dentro * CFrame.new(0, 4.62, d / 2 - 4.3) * CFrame.Angles(R(-10), 0, 0), RGB(90, 20, 24), M.SmoothPlastic,
			{ Colide = false, Sombra = false })
		tapete(m, dentro * CFrame.new(0, 0, -1), 2.6, d - 10, RGB(130, 26, 34))
		for _, z in { -7, 6 } do
			local alturaCorrente = sobe - 2.5
			peca(m, "CorrenteLonga", Vector3.new(0.08, alturaCorrente, 0.08), cf * CFrame.new(0, topo + 2 + alturaCorrente / 2, z), FERRO, M.Metal,
				{ Colide = false, Sombra = false })
			lampiaoTeto(m, cf * CFrame.new(0, topo + 2, z), 24)
		end
		moedaEm(dentro * CFrame.new(-9, 0, 12))
		moedaEm(dentro * CFrame.new(9, 0, -12))
		moedaEm(dentro * CFrame.new(0, 0, 4))
		spawnEm(dentro * CFrame.new(0, 0, -12))
		spawnEm(cf * CFrame.new(0, 0.2, -d / 2 - 14) * CFrame.Angles(0, math.pi, 0))
		return m
	end

	-- =================================================================================================
	-- Praça
	-- =================================================================================================
	local function poco(cf)
		local m = Instance.new("Model")
		m.Name = "Poco"
		m.Parent = vila
		for k = 0, 11 do
			peca(m, "Pedra", Vector3.new(2.1, 2.6, 1), cf * CFrame.Angles(0, R(k * 30), 0) * CFrame.new(0, 1.3, -3.4), escolha({ PEDRA, PEDRA2, PEDRA3 }),
				M.Cobblestone)
			peca(m, "Borda", Vector3.new(2.2, 0.3, 1.3), cf * CFrame.Angles(0, R(k * 30 + 15), 0) * CFrame.new(0, 2.75, -3.4), PEDRA3, M.Slate,
				{ Sombra = false })
		end
		cilindro(m, "Agua", 0.2, 6, cf * CFrame.new(0, 0.9, 0), RGB(30, 60, 80), M.Glass, { Transparencia = 0.2, Reflexo = 0.3 })
		for _, x in { -3.2, 3.2 } do
			peca(m, "Poste", Vector3.new(0.6, 7, 0.6), cf * CFrame.new(x, 3.5, 0), MADEIRA, M.Wood)
		end
		peca(m, "Eixo", Vector3.new(7, 0.5, 0.5), cf * CFrame.new(0, 6, 0), MADEIRA_ESC, M.Wood, { Forma = CILINDRO })
		peca(m, "Manivela", Vector3.new(0.25, 1.2, 0.25), cf * CFrame.new(3.75, 5.6, 0), FERRO, M.Metal, { Sombra = false })
		peca(m, "Corda", Vector3.new(0.12, 3.4, 0.12), cf * CFrame.new(0, 4.3, 0), RGB(170, 140, 90), M.Fabric, { Colide = false })
		cilindro(m, "Balde", 1, 1, cf * CFrame.new(0, 2.4, 0), RGB(120, 90, 60), M.Wood)
		cilindro(m, "AroBalde", 0.12, 1.05, cf * CFrame.new(0, 2.6, 0), FERRO, M.Metal, { Colide = false, Sombra = false })
		for _, lado in { -1, 1 } do
			peca(m, "Telhadinho", Vector3.new(8.4, 0.4, 4.2), cf * CFrame.new(0, 7.8, lado * 1.7) * CFrame.Angles(lado * R(30), 0, 0), RGB(90, 56, 40),
				M.WoodPlanks)
		end
		peca(m, "Cume", Vector3.new(8.6, 0.4, 0.5), cf * CFrame.new(0, 8.85, 0), MADEIRA_ESC, M.Wood)
		-- Canteiros de flores em volta.
		for a = 0, 3 do
			local c = cf * CFrame.Angles(0, R(a * 90 + 45), 0) * CFrame.new(0, 0, -7.5)
			cilindro(m, "Canteiro", 0.9, 3.4, c * CFrame.new(0, 0.45, 0), PEDRA, M.Cobblestone)
			cilindro(m, "Terra", 0.1, 3, c * CFrame.new(0, 0.92, 0), RGB(80, 56, 38), M.Ground, { Sombra = false })
			for k = 0, 6 do
				bola(m, "Flor", 0.55, c * CFrame.Angles(0, R(k * 51), 0) * CFrame.new(0, 1.2, -rnd(0.2, 1.1)), escolha(FLORES), M.SmoothPlastic,
					{ Colide = false, Sombra = false })
			end
			bola(m, "Moita", 1.4, c * CFrame.new(0, 1.4, 0), escolha(FOLHAS), M.Grass, { Colide = false })
		end
	end
	local function barraca(cf, corToldo)
		local m = Instance.new("Model")
		m.Name = "Barraca"
		m.Parent = vila
		peca(m, "Balcao", Vector3.new(7, 3.2, 2.6), cf * CFrame.new(0, 1.6, 0), MADEIRA, M.WoodPlanks)
		peca(m, "Tampo", Vector3.new(7.3, 0.2, 2.9), cf * CFrame.new(0, 3.3, 0), MADEIRA_CLARA, M.Wood)
		for _, x in { -3.3, 3.3 } do
			for _, z in { -1.2, 2.6 } do
				peca(m, "Poste", Vector3.new(0.4, 7.5, 0.4), cf * CFrame.new(x, 3.75, z), MADEIRA_ESC, M.Wood)
			end
		end
		for k = 0, 5 do
			peca(m, "Toldo", Vector3.new(7.6 / 6, 0.2, 4.8), cf * CFrame.new(-3.8 + (k + 0.5) * 7.6 / 6, 7.4, 0.7) * CFrame.Angles(R(-12), 0, 0),
				if k % 2 == 0 then corToldo else RGB(236, 228, 210), M.Fabric)
			peca(m, "Babado", Vector3.new(7.6 / 6, 0.6, 0.1), cf * CFrame.new(-3.8 + (k + 0.5) * 7.6 / 6, 6.65, -1.65),
				if k % 2 == 0 then RGB(236, 228, 210) else corToldo, M.Fabric, { Colide = false, Sombra = false })
		end
		for k = 0, 2 do
			local x = -2.2 + k * 2.2
			peca(m, "Cesto", Vector3.new(1.6, 0.6, 1.4), cf * CFrame.new(x, 3.7, 0), RGB(170, 130, 70), M.Fabric)
			local cor = escolha({ RGB(200, 40, 40), RGB(240, 170, 40), RGB(110, 170, 60), RGB(150, 90, 50), RGB(120, 40, 110) })
			for _ = 0, 5 do
				bola(m, "Fruta", 0.45, cf * CFrame.new(x + rnd(-0.5, 0.5), 4.15 + rnd(0, 0.15), rnd(-0.4, 0.4)), cor, M.SmoothPlastic,
					{ Colide = false, Sombra = false })
			end
		end
		peca(m, "Lousa", Vector3.new(1.8, 1.3, 0.12), cf * CFrame.new(2.6, 2.2, -1.36) * CFrame.Angles(R(-8), 0, 0), RGB(40, 44, 42), M.Slate,
			{ Colide = false, Sombra = false })
		caixote(m, cf * CFrame.new(4.6, 0, 1), 1.8)
		caixote(m, cf * CFrame.new(-4.6, 0, 0.6), 1.6)
		caixote(m, cf * CFrame.new(-4.6, 1.6, 0.6) * CFrame.Angles(0, R(25), 0), 1.2)
		moedaEm(cf * CFrame.new(0, 0.2, -3))
	end
	local function poste(pai, cf, sombra)
		peca(pai, "Base", Vector3.new(1.4, 0.8, 1.4), cf * CFrame.new(0, 0.4, 0), PEDRA2, M.Slate)
		cilindro(pai, "Haste", 10, 0.5, cf * CFrame.new(0, 5.4, 0), FERRO, M.Metal)
		cilindro(pai, "Anel", 0.3, 0.75, cf * CFrame.new(0, 1.1, 0), FERRO, M.Metal, { Sombra = false })
		peca(pai, "Braco", Vector3.new(0.25, 0.25, 1.8), cf * CFrame.new(0, 10.2, -0.8), FERRO, M.Metal)
		peca(pai, "Espiral", Vector3.new(0.15, 0.8, 0.15), cf * CFrame.new(0, 9.7, -0.35) * CFrame.Angles(R(-40), 0, 0), FERRO, M.Metal,
			{ Colide = false, Sombra = false })
		peca(pai, "Chapeu", Vector3.new(1.3, 0.3, 1.3), cf * CFrame.new(0, 10.15, -1.6), FERRO, M.Metal, { Sombra = false })
		peca(pai, "Lanterna", Vector3.new(0.9, 1.3, 0.9), cf * CFrame.new(0, 9.35, -1.6), RGB(255, 226, 170), M.Glass,
			{ Transparencia = 0.35, Colide = false, Sombra = false })
		peca(pai, "Fundo", Vector3.new(1, 0.2, 1), cf * CFrame.new(0, 8.65, -1.6), FERRO, M.Metal, { Sombra = false })
		local chama = peca(pai, "Chama", Vector3.new(0.4, 0.6, 0.4), cf * CFrame.new(0, 9.35, -1.6), FOGO, M.Neon, { Colide = false, Sombra = false })
		luz(chama, RGB(255, 196, 130), 24, 1.5, sombra)
		chama:AddTag("Lobby_Chama")
	end
	local function banco(pai, cf)
		peca(pai, "Assento", Vector3.new(6, 0.3, 1.6), cf * CFrame.new(0, 1.65, 0), MADEIRA, M.WoodPlanks)
		peca(pai, "Encosto", Vector3.new(6, 1.2, 0.25), cf * CFrame.new(0, 2.7, 0.75) * CFrame.Angles(R(-10), 0, 0), MADEIRA, M.WoodPlanks)
		for _, x in { -2.5, 2.5 } do
			peca(pai, "Pe", Vector3.new(0.35, 1.5, 1.4), cf * CFrame.new(x, 0.75, 0), FERRO, M.Metal)
			peca(pai, "Braco", Vector3.new(0.3, 0.25, 1.4), cf * CFrame.new(x, 2.25, 0), FERRO, M.Metal, { Sombra = false })
			peca(pai, "Apoio", Vector3.new(0.3, 2.2, 0.25), cf * CFrame.new(x, 2.4, 0.78), FERRO, M.Metal, { Sombra = false })
		end
	end
	local function arvore(cf, escala)
		local m = Instance.new("Model")
		m.Name = "Arvore"
		m.Parent = vila
		local alt = 9 * escala
		cilindro(m, "Tronco", alt, 1.4 * escala, cf * CFrame.new(0, alt / 2, 0), RGB(84, 60, 40), M.Wood)
		cilindro(m, "Raiz", 0.8, 2.2 * escala, cf * CFrame.new(0, 0.4, 0), RGB(78, 56, 38), M.Wood, { Sombra = false })
		for k = 0, 2 do
			local giro = R(k * 120 + rnd(-20, 20))
			peca(m, "Galho", Vector3.new(0.5 * escala, 4 * escala, 0.5 * escala), cf * CFrame.Angles(0, giro, 0) * CFrame.new(0, alt * 0.75, -1 * escala)
				* CFrame.Angles(R(-40), 0, 0), RGB(84, 60, 40), M.Wood, { Colide = false })
		end
		for _ = 1, 6 do
			bola(m, "Copa", rnd(5, 8) * escala, cf * CFrame.new(rnd(-2.2, 2.2) * escala, alt + rnd(-1, 2.5) * escala, rnd(-2.2, 2.2) * escala), escolha(FOLHAS),
				M.Grass, { Colide = false })
		end
	end
	local function pinheiro(cf, escala)
		local m = Instance.new("Model")
		m.Name = "Pinheiro"
		m.Parent = vila
		cilindro(m, "Tronco", 6 * escala, 1 * escala, cf * CFrame.new(0, 3 * escala, 0), RGB(78, 54, 36), M.Wood)
		local cor = escolha({ RGB(40, 72, 46), RGB(34, 64, 44), RGB(46, 80, 50) })
		for k = 0, 4 do
			cilindro(m, "Camada", 2.2 * escala, (8.5 - k * 1.6) * escala, cf * CFrame.new(0, (3.2 + k * 2) * escala, 0), cor, M.Grass, { Colide = false })
		end
		cilindro(m, "Ponta", 1.4 * escala, 1 * escala, cf * CFrame.new(0, 13.6 * escala, 0), cor, M.Grass, { Colide = false })
	end
	local function arbusto(cf)
		for _ = 1, 3 do
			local t = rnd(1.8, 3)
			bola(vila, "Arbusto", t, cf * CFrame.new(rnd(-1, 1), t * 0.35, rnd(-1, 1)), escolha(FOLHAS), M.Grass, { Colide = false })
		end
		if rnd(0, 1) > 0.6 then
			bola(vila, "Flor", 0.4, cf * CFrame.new(rnd(-1, 1), 2, rnd(-1, 1)), escolha(FLORES), M.SmoothPlastic, { Colide = false, Sombra = false })
		end
	end
	local function cerca(pai, de, ate)
		local d = ate - de
		local n = math.max(1, math.floor(d.Magnitude / 3))
		for k = 0, n do
			local p = de + d * (k / n)
			peca(pai, "Mourao", Vector3.new(0.4, 3.2, 0.4), CFrame.new(p + Vector3.new(0, 1.6, 0)), MADEIRA, M.Wood)
			peca(pai, "Ponta", Vector3.new(0.5, 0.2, 0.5), CFrame.new(p + Vector3.new(0, 3.25, 0)), MADEIRA_ESC, M.Wood, { Sombra = false })
		end
		for _, y in { 1.2, 2.4 } do
			peca(pai, "Ripa", Vector3.new(0.18, 0.35, d.Magnitude), CFrame.lookAt(de + d / 2 + Vector3.new(0, y, 0), ate + Vector3.new(0, y, 0)), MADEIRA_CLARA,
				M.Wood)
		end
	end
	local function carroca(pai, cf)
		peca(pai, "Caixa", Vector3.new(3.6, 0.3, 6), cf * CFrame.new(0, 2.2, 0), MADEIRA_CLARA, M.WoodPlanks)
		for _, x in { -1.75, 1.75 } do
			peca(pai, "Lateral", Vector3.new(0.2, 1.3, 6), cf * CFrame.new(x, 2.95, 0), MADEIRA, M.WoodPlanks)
		end
		peca(pai, "Traseira", Vector3.new(3.6, 1.3, 0.2), cf * CFrame.new(0, 2.95, 2.95), MADEIRA, M.WoodPlanks)
		for _, x in { -2.05, 2.05 } do
			peca(pai, "Roda", Vector3.new(0.3, 3.4, 3.4), cf * CFrame.new(x, 1.7, 0.8), MADEIRA_ESC, M.Wood, { Forma = CILINDRO })
			peca(pai, "Cubo", Vector3.new(0.5, 0.8, 0.8), cf * CFrame.new(x, 1.7, 0.8), FERRO, M.Metal, { Forma = CILINDRO, Sombra = false })
			for k = 0, 3 do
				peca(pai, "Raio", Vector3.new(0.34, 2.9, 0.18), cf * CFrame.new(x, 1.7, 0.8) * CFrame.Angles(R(k * 45), 0, 0), MADEIRA, M.Wood,
					{ Colide = false, Sombra = false })
			end
		end
		peca(pai, "Eixo", Vector3.new(4.4, 0.3, 0.3), cf * CFrame.new(0, 1.7, 0.8), FERRO, M.Metal, { Forma = CILINDRO, Sombra = false })
		for _, x in { -0.9, 0.9 } do
			peca(pai, "Varal", Vector3.new(0.25, 0.25, 5), cf * CFrame.new(x, 1.5, -5) * CFrame.Angles(R(-12), 0, 0), MADEIRA, M.Wood)
		end
		for k = 0, 2 do
			peca(pai, "Saco", Vector3.new(1.4, 1.1, 1.8), cf * CFrame.new(-0.7 + (k % 2) * 1.4, 2.9, -1.6 + k * 1.6) * CFrame.Angles(0, R(rnd(-15, 15)), 0),
				RGB(200, 180, 140), M.Fabric, { Sombra = false })
		end
	end
	local function varal(pai, a, b)
		local d = b - a
		for _, p in { a, b } do
			peca(pai, "PosteVaral", Vector3.new(0.35, 6, 0.35), CFrame.new(p + Vector3.new(0, 3, 0)), MADEIRA, M.Wood)
		end
		peca(pai, "Corda", Vector3.new(0.08, 0.08, d.Magnitude), CFrame.lookAt(a + d / 2 + Vector3.new(0, 5.6, 0), b + Vector3.new(0, 5.6, 0)),
			RGB(200, 190, 170), M.Fabric, { Colide = false, Sombra = false })
		local n = math.floor(d.Magnitude / 2.6)
		local lado = d.Unit:Cross(Vector3.new(0, 1, 0))
		for k = 1, n - 1 do
			local p = a + d * (k / n)
			local alt = rnd(1.6, 2.6)
			local centro = p + Vector3.new(0, 5.55 - alt / 2, 0)
			peca(pai, "Roupa", Vector3.new(rnd(1.4, 2), alt, 0.08), CFrame.lookAt(centro, centro + lado), escolha({ RGB(236, 232, 222), RGB(180, 200, 220),
				RGB(190, 80, 80), RGB(220, 200, 140), RGB(120, 150, 110) }), M.Fabric, { Colide = false })
		end
	end
	local function portao(cf, texto)
		local m = Instance.new("Model")
		m.Name = "Portao"
		m.Parent = vila
		for _, x in { -8.2, 8.2 } do
			peca(m, "Pilar", Vector3.new(2, 10, 2), cf * CFrame.new(x, 5, 0), PEDRA, M.Cobblestone)
			peca(m, "Capitel", Vector3.new(2.5, 0.6, 2.5), cf * CFrame.new(x, 10.3, 0), PEDRA2, M.Slate)
			bola(m, "Esfera", 1.3, cf * CFrame.new(x, 11.25, 0), PEDRA3, M.Slate)
			peca(m, "Lanterna", Vector3.new(0.9, 1.2, 0.9), cf * CFrame.new(x, 7.5, -1.5), RGB(255, 226, 170), M.Glass,
				{ Transparencia = 0.35, Colide = false, Sombra = false })
			peca(m, "Braco", Vector3.new(0.2, 0.2, 0.9), cf * CFrame.new(x, 8.3, -1.2), FERRO, M.Metal, { Colide = false, Sombra = false })
			local chama = peca(m, "Chama", Vector3.new(0.35, 0.5, 0.35), cf * CFrame.new(x, 7.5, -1.5), FOGO, M.Neon, { Colide = false, Sombra = false })
			luz(chama, LUZ_VELA, 16, 1.2, false)
			chama:AddTag("Lobby_Chama")
		end
		peca(m, "Viga", Vector3.new(18.6, 1.2, 1), cf * CFrame.new(0, 9.4, 0), MADEIRA_ESC, M.Wood)
		peca(m, "Telhadinho", Vector3.new(19.4, 0.4, 2.2), cf * CFrame.new(0, 10.2, 0), RGB(66, 62, 60), M.Slate)
		for _, x in { -3, 3 } do
			peca(m, "Corrente", Vector3.new(0.12, 1, 0.12), cf * CFrame.new(x, 8.3, 0), FERRO, M.Metal, { Colide = false, Sombra = false })
		end
		local placa = peca(m, "Placa", Vector3.new(8, 1.8, 0.25), cf * CFrame.new(0, 7, 0), RGB(96, 62, 36), M.Wood, { Colide = false })
		letreiro(placa, Enum.NormalId.Front, texto)
		letreiro(placa, Enum.NormalId.Back, texto)
	end
	local function placaDirecao(pai, cf, setas)
		cilindro(pai, "Poste", 8, 0.45, cf * CFrame.new(0, 4, 0), MADEIRA, M.Wood)
		for i, s in setas do
			local alt = 7.4 - (i - 1) * 1.15
			local cfSeta = cf * CFrame.Angles(0, R(s[2]), 0) * CFrame.new(0, alt, -1.7)
			local seta = peca(pai, "Seta", Vector3.new(0.18, 0.9, 3.2), cfSeta, MADEIRA_CLARA, M.Wood, { Colide = false })
			peca(pai, "Ponta", Vector3.new(0.18, 0.64, 0.64), cfSeta * CFrame.new(0, 0, -1.6) * CFrame.Angles(R(45), 0, 0), MADEIRA_CLARA, M.Wood,
				{ Colide = false, Sombra = false })
			letreiro(seta, Enum.NormalId.Right, s[1], RGB(54, 34, 20))
			letreiro(seta, Enum.NormalId.Left, s[1], RGB(54, 34, 20))
		end
	end

	-- =================================================================================================
	-- Moinho, cemitério e lago
	-- =================================================================================================
	local function moinho(cf)
		local m = Instance.new("Model")
		m.Name = "Moinho"
		m.Parent = vila
		local niveis = { { 11, 5, PEDRA, M.Cobblestone }, { 9.6, 5, REBOCO[1], M.Plaster }, { 8.4, 5, REBOCO[1], M.Plaster } }
		local y = 0
		for _, n in niveis do
			cilindro(m, "Torre", n[2], n[1], cf * CFrame.new(0, y + n[2] / 2, 0), n[3], n[4])
			cilindro(m, "Friso", 0.4, n[1] + 0.3, cf * CFrame.new(0, y + n[2], 0), MADEIRA_ESC, M.Wood, { Sombra = false })
			y += n[2]
		end
		peca(m, "Porta", Vector3.new(3, 5.6, 0.5), cf * CFrame.new(0, 2.8, -5.3), MADEIRA, M.WoodPlanks)
		peca(m, "Arco", Vector3.new(3.8, 0.6, 0.7), cf * CFrame.new(0, 5.8, -5.3), PEDRA2, M.Slate)
		for _, a in { 0, 120, 240 } do
			local cfJ = cf * CFrame.Angles(0, R(a), 0) * CFrame.new(0, 8.5, -4.75)
			peca(m, "Janela", Vector3.new(1.4, 1.8, 0.3), cfJ, RGB(255, 210, 140), M.Neon, { Colide = false, Sombra = false, Transparencia = 0.2 })
			peca(m, "Moldura", Vector3.new(1.8, 2.2, 0.25), cfJ * CFrame.new(0, 0, 0.08), MADEIRA_ESC, M.Wood, { Colide = false, Sombra = false })
		end
		-- Capô octogonal.
		local raio, baseY, pontaY = 5, y, y + 5
		local pontaV = cf * Vector3.new(0, pontaY, 0)
		for k = 0, 7 do
			local a0, a1 = R(k * 45 + 22.5), R((k + 1) * 45 + 22.5)
			triangulo(m, "Capo", cf * Vector3.new(math.sin(a0) * raio, baseY, math.cos(a0) * raio), cf * Vector3.new(math.sin(a1) * raio, baseY, math.cos(a1) * raio),
				pontaV, 0.4, RGB(84, 56, 44), M.WoodPlanks)
		end
		-- Pás: modelo "Pas" com a peça invisível "Eixo" (o Z dela é o eixo do cubo); o cliente gira tudo em volta dela.
		local cubo = cf * CFrame.new(0, y + 0.8, -5.6)
		peca(m, "EixoPas", Vector3.new(2, 0.7, 0.7), cubo * CFrame.new(0, 0, 1) * CFrame.Angles(0, R(90), 0), FERRO, M.Metal, { Forma = CILINDRO })
		local pas = Instance.new("Model")
		pas.Name = "Pas"
		pas.Parent = m
		local eixo = peca(pas, "Eixo", Vector3.new(0.4, 0.4, 0.4), cubo, RGB(0, 0, 0), M.SmoothPlastic,
			{ Colide = false, Consulta = false, Transparencia = 1, Sombra = false })
		pas.PrimaryPart = eixo
		local giram = { Colide = false, Consulta = false }
		peca(pas, "Cubo", Vector3.new(1.6, 1.6, 1.6), cubo * CFrame.Angles(0, R(90), 0), MADEIRA_ESC, M.Wood, { Forma = CILINDRO, Colide = false })
		for k = 0, 3 do
			local braco = cubo * CFrame.new(0, 0, -0.6) * CFrame.Angles(0, 0, R(k * 90 + 20))
			peca(pas, "Vara", Vector3.new(0.45, 12, 0.35), braco * CFrame.new(0, 6.3, 0), MADEIRA_ESC, M.Wood, giram)
			peca(pas, "Vela", Vector3.new(2.6, 8.6, 0.12), braco * CFrame.new(1.55, 7.4, -0.1), RGB(232, 220, 190), M.Fabric, giram)
			for r = 0, 4 do
				peca(pas, "Ripa", Vector3.new(2.9, 0.14, 0.2), braco * CFrame.new(1.55, 3.3 + r * 2.05, -0.2), MADEIRA, M.Wood,
					{ Colide = false, Consulta = false, Sombra = false })
			end
			peca(pas, "Borda", Vector3.new(0.14, 8.6, 0.2), braco * CFrame.new(2.85, 7.4, -0.2), MADEIRA, M.Wood,
				{ Colide = false, Consulta = false, Sombra = false })
		end
		for k = 0, 4 do
			peca(m, "Saco", Vector3.new(1.5, 1.2, 1.1), cf * CFrame.new(-3 + k * 0.9, 0.6 + (k % 2) * 0.1, -6.6 + (k % 2) * 0.4)
				* CFrame.Angles(0, R(rnd(-20, 20)), 0), RGB(214, 200, 168), M.Fabric)
		end
		moedaEm(cf * CFrame.new(4, 0.2, -7.5))
		spawnEm(cf * CFrame.new(0, 0.2, -9.5) * CFrame.Angles(0, math.pi, 0))
	end
	local function cemiterio(cf, largura, fundo)
		local m = Instance.new("Model")
		m.Name = "Cemiterio"
		m.Parent = vila
		-- Muro baixo com portão na frente (-Z).
		local function muro(a, b)
			local d = b - a
			peca(m, "Muro", Vector3.new(0.8, 1.8, d.Magnitude), CFrame.lookAt(cf * (a + d / 2 + Vector3.new(0, 0.9, 0)), cf * (b + Vector3.new(0, 0.9, 0))),
				PEDRA2, M.Cobblestone)
			peca(m, "Capa", Vector3.new(1.1, 0.25, d.Magnitude), CFrame.lookAt(cf * (a + d / 2 + Vector3.new(0, 1.9, 0)), cf * (b + Vector3.new(0, 1.9, 0))),
				PEDRA3, M.Slate, { Sombra = false })
		end
		local lx, lz = largura / 2, fundo / 2
		muro(Vector3.new(-lx, 0, lz), Vector3.new(lx, 0, lz))
		muro(Vector3.new(-lx, 0, -lz), Vector3.new(-lx, 0, lz))
		muro(Vector3.new(lx, 0, -lz), Vector3.new(lx, 0, lz))
		muro(Vector3.new(-lx, 0, -lz), Vector3.new(-2.5, 0, -lz))
		muro(Vector3.new(2.5, 0, -lz), Vector3.new(lx, 0, -lz))
		for _, xz in { { -lx, -lz }, { lx, -lz }, { -lx, lz }, { lx, lz }, { -2.5, -lz }, { 2.5, -lz } } do
			peca(m, "Pilar", Vector3.new(1.3, 2.8, 1.3), cf * CFrame.new(xz[1], 1.4, xz[2]), PEDRA, M.Cobblestone)
		end
		-- Portão de ferro entreaberto.
		for _, lado in { -1, 1 } do
			local folha = cf * CFrame.new(lado * 2.4, 1.6, -lz) * CFrame.Angles(0, R(lado * 55), 0) * CFrame.new(-lado * 1.1, 0, 0)
			peca(m, "Grade", Vector3.new(2.2, 0.15, 0.15), folha * CFrame.new(0, 1.2, 0), FERRO, M.Metal, { Sombra = false })
			peca(m, "Grade", Vector3.new(2.2, 0.15, 0.15), folha * CFrame.new(0, -1.2, 0), FERRO, M.Metal, { Sombra = false })
			for k = 0, 4 do
				peca(m, "Barra", Vector3.new(0.12, 2.9, 0.12), folha * CFrame.new(-0.9 + k * 0.45, 0.1, 0), FERRO, M.Metal, { Sombra = false })
			end
		end
		-- Túmulos.
		for fila = 0, 2 do
			for col = 0, 3 do
				local x = -lx + 3.5 + col * ((largura - 7) / 3) + rnd(-0.6, 0.6)
				local z = -lz + 6 + fila * ((fundo - 9) / 2)
				local t = cf * CFrame.new(x, 0, z) * CFrame.Angles(R(rnd(-5, 5)), R(rnd(-6, 6)), R(rnd(-6, 6)))
				peca(m, "Cova", Vector3.new(2.2, 0.35, 4), cf * CFrame.new(x, 0.17, z - 2.4), RGB(86, 70, 52), M.Ground, { Sombra = false })
				if (fila + col) % 3 == 0 then
					peca(m, "Cruz", Vector3.new(0.4, 3.2, 0.4), t * CFrame.new(0, 1.6, 0), PEDRA3, M.Slate)
					peca(m, "CruzBraco", Vector3.new(1.8, 0.4, 0.4), t * CFrame.new(0, 2.4, 0), PEDRA3, M.Slate)
				else
					peca(m, "Lapide", Vector3.new(1.8, 1.8, 0.4), t * CFrame.new(0, 1.1, 0), escolha({ PEDRA, PEDRA3, RGB(140, 140, 136) }), M.Slate)
					peca(m, "LapideTopo", Vector3.new(0.4, 1.8, 1.8), t * CFrame.new(0, 2, 0) * CFrame.Angles(0, R(90), 0), PEDRA3, M.Slate, { Forma = CILINDRO })
					peca(m, "LapideBase", Vector3.new(2.3, 0.3, 0.9), t * CFrame.new(0, 0.15, 0), PEDRA2, M.Slate, { Sombra = false })
				end
				if rnd(0, 1) > 0.6 then
					bola(m, "Flor", 0.4, cf * CFrame.new(x + rnd(-0.6, 0.6), 0.5, z - 1.2), escolha(FLORES), M.SmoothPlastic, { Colide = false, Sombra = false })
				end
			end
		end
		-- Árvore seca e lampião.
		local seca = cf * CFrame.new(lx - 3.5, 0, lz - 3.5)
		cilindro(m, "Tronco", 8, 1.1, seca * CFrame.new(0, 4, 0), RGB(70, 60, 54), M.Wood)
		for k = 0, 3 do
			peca(m, "Galho", Vector3.new(0.35, 4.5, 0.35), seca * CFrame.Angles(0, R(k * 90 + 30), 0) * CFrame.new(0, 6.5 + k * 0.4, -1.3)
				* CFrame.Angles(R(-50), 0, 0), RGB(70, 60, 54), M.Wood, { Colide = false })
		end
		poste(m, cf * CFrame.new(-lx + 2.5, 0, lz - 2.5) * CFrame.Angles(0, R(135), 0), false)
		moedaEm(cf * CFrame.new(0, 0.2, 0))
		moedaEm(cf * CFrame.new(-lx + 3, 0.2, lz - 4))
		spawnEm(cf * CFrame.new(0, 0.2, -lz - 3.5) * CFrame.Angles(0, math.pi, 0))
	end
	local function lago(cf, raio)
		local m = Instance.new("Model")
		m.Name = "Lago"
		m.Parent = vila
		local n = 20
		for k = 0, n - 1 do
			local a = R(k * 360 / n)
			local largura = 2 * math.pi * raio / n + 0.6
			peca(m, "Margem", Vector3.new(largura, 0.9 + rnd(0, 0.4), 1.8), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.45, -raio), escolha({ PEDRA, PEDRA2, PEDRA3 }),
				M.Cobblestone)
		end
		cilindro(m, "Agua", 0.3, raio * 2 - 0.4, cf * CFrame.new(0, 0.55, 0), RGB(56, 104, 116), M.Glass,
			{ Transparencia = 0.2, Reflexo = 0.25, Colide = false, Sombra = false })
		cilindro(m, "Fundo", 0.1, raio * 2 - 0.4, cf * CFrame.new(0, 0.06, 0), RGB(54, 70, 50), M.Ground, { Sombra = false })
		for _ = 1, 7 do
			local a, r = rnd(0, math.pi * 2), rnd(2, raio - 3)
			local cfV = cf * CFrame.new(math.sin(a) * r, 0.72, math.cos(a) * r)
			cilindro(m, "Vitoria", 0.05, rnd(1.2, 1.8), cfV, RGB(70, 130, 60), M.SmoothPlastic, { Colide = false, Sombra = false })
			if rnd(0, 1) > 0.6 then
				bola(m, "Lotus", 0.45, cfV * CFrame.new(0.2, 0.2, 0), RGB(240, 170, 200), M.SmoothPlastic, { Colide = false, Sombra = false })
			end
		end
		for k = 0, 13 do
			local a = R(150 + k * 6 + rnd(-2, 2))
			local cfJ = cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -(raio - 1.6 + rnd(-0.5, 0.5)))
			local alt = rnd(2, 3.4)
			cilindro(m, "Junco", alt, 0.12, cfJ * CFrame.new(0, alt / 2 + 0.4, 0) * CFrame.Angles(R(rnd(-8, 8)), 0, R(rnd(-8, 8))), RGB(110, 140, 70), M.Grass,
				{ Colide = false, Sombra = false })
			if k % 2 == 0 then
				cilindro(m, "Taboa", 0.6, 0.26, cfJ * CFrame.new(0, alt + 0.2, 0), RGB(110, 70, 40), M.Fabric, { Colide = false, Sombra = false })
			end
		end
		-- Píer de tábuas e o barquinho.
		local pier = cf * CFrame.new(0, 0, -raio + 4)
		peca(m, "Pier", Vector3.new(3.4, 0.3, 9), pier * CFrame.new(0, 1.35, 0), MADEIRA_CLARA, M.WoodPlanks)
		for k = 0, 7 do
			peca(m, "Fresta", Vector3.new(3.42, 0.32, 0.06), pier * CFrame.new(0, 1.35, -4 + k * 1.15), MADEIRA_ESC, M.Wood, { Colide = false, Sombra = false })
		end
		for _, x in { -1.55, 1.55 } do
			for _, z in { -4, 0, 4 } do
				cilindro(m, "Estaca", 2.4, 0.45, pier * CFrame.new(x, 0.7, z), MADEIRA_ESC, M.Wood)
			end
		end
		local barco = pier * CFrame.new(3.4, 0.75, 2) * CFrame.Angles(0, R(8), 0)
		peca(m, "Casco", Vector3.new(2.4, 0.8, 4.4), barco, RGB(120, 70, 44), M.WoodPlanks)
		peca(m, "Proa", Vector3.new(2.4, 0.8, 1.4), barco * CFrame.new(0, 0, -2.9) * CFrame.Angles(0, 0, math.pi), RGB(120, 70, 44), M.WoodPlanks,
			{ Classe = "WedgePart" })
		peca(m, "Banco", Vector3.new(2.3, 0.2, 0.7), barco * CFrame.new(0, 0.3, 0.4), MADEIRA_CLARA, M.Wood, { Sombra = false })
		peca(m, "Remo", Vector3.new(0.15, 0.15, 4.4), barco * CFrame.new(0.7, 0.55, 0) * CFrame.Angles(0, R(12), 0), MADEIRA_CLARA, M.Wood,
			{ Colide = false, Sombra = false })
		moedaEm(pier * CFrame.new(0, 1.5, 3))
		moedaEm(cf * CFrame.new(raio + 2.5, 0.2, 0))
		spawnEm(cf * CFrame.new(-raio - 3, 0.2, 0) * CFrame.Angles(0, R(-90), 0))
	end

	-- =================================================================================================
	-- Chão, ruas e limites
	-- =================================================================================================
	local chao = pasta(vila, "Chao")
	peca(chao, "Grama", Vector3.new(420, 4, 420), L(0, -2, 0), RGB(78, 104, 54), M.Grass)
	-- Rua de pedra com meio-fio e bueiros, ou travessa de terra batida com pedriscos (op.terra).
	local function rua(nome, x0, x1, z0, z1, op)
		op = op or {}
		local sx, sz = x1 - x0, z1 - z0
		local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
		if op.terra then
			peca(chao, nome, Vector3.new(sx, 0.16, sz), L(cx, 0.08, cz), RGB(124, 100, 74), M.Ground)
			for _ = 1, math.floor(sx * sz / 90) do
				local px, pz = rnd(x0 + 0.6, x1 - 0.6), rnd(z0 + 0.6, z1 - 0.6)
				peca(chao, "Pedrisco", Vector3.new(rnd(0.5, 1.1), 0.12, rnd(0.4, 0.9)), L(px, 0.18, pz) * CFrame.Angles(0, R(rnd(0, 180)), 0),
					escolha({ PEDRA, PEDRA2, PEDRA3 }), M.Slate, { Colide = false, Sombra = false })
			end
		else
			peca(chao, nome, Vector3.new(sx, 0.2, sz), L(cx, 0.1, cz), RGB(118, 112, 104), M.Cobblestone)
			local comprimento = math.max(sx, sz)
			for k = 1, math.floor(comprimento / 26) do
				local t = -comprimento / 2 + k * 26
				local px, pz = if sx > sz then cx + t else cx + 4.4, if sx > sz then cz + 4.4 else cz + t
				peca(chao, "Bueiro", Vector3.new(1.6, 0.05, 1.6), L(px, 0.22, pz), RGB(46, 44, 42), M.DiamondPlate, { Colide = false, Sombra = false })
			end
		end
		if not op.semMeioFio and not op.terra then
			if sx > sz then
				for _, lado in { -1, 1 } do
					peca(chao, "MeioFio", Vector3.new(sx, 0.35, 0.5), L(cx, 0.17, cz + lado * (sz / 2 + 0.25)), PEDRA2, M.Concrete, { Sombra = false })
				end
			else
				for _, lado in { -1, 1 } do
					peca(chao, "MeioFio", Vector3.new(0.5, 0.35, sz), L(cx + lado * (sx / 2 + 0.25), 0.17, cz), PEDRA2, M.Concrete, { Sombra = false })
				end
			end
		end
		reservar(x0 - 1, x1 + 1, z0 - 1, z1 + 1)
	end
	-- Ruas principais: da praça até o anel, o cruzamento (sem meio-fio) e depois até os portões e o adro da capela.
	rua("RuaNorte", -6, 6, -62, -23)
	rua("CruzamentoNorte", -6, 6, -70, -62, { semMeioFio = true })
	rua("AdroCapela", -6, 6, -76, -70, { semMeioFio = true })
	rua("RuaSul", -6, 6, 23, 62)
	rua("CruzamentoSul", -6, 6, 62, 70, { semMeioFio = true })
	rua("RuaSulFora", -6, 6, 70, 100)
	rua("RuaOeste", -62, -23, -6, 6)
	rua("CruzamentoOeste", -70, -62, -6, 6, { semMeioFio = true })
	rua("RuaOesteFora", -100, -70, -6, 6)
	rua("RuaLeste", 23, 62, -6, 6)
	rua("CruzamentoLeste", 62, 70, -6, 6, { semMeioFio = true })
	rua("RuaLesteFora", 70, 100, -6, 6)
	-- Anel de travessas de terra batida que fecha os quatro quarteirões.
	for _, lado in { -1, 1 } do
		rua("TravessaNorte", if lado < 0 then -70 else 6, if lado < 0 then -6 else 70, -70, -62, { terra = true })
		rua("TravessaSul", if lado < 0 then -70 else 6, if lado < 0 then -6 else 70, 62, 70, { terra = true })
		rua("TravessaOeste", -70, -62, if lado < 0 then -62 else 6, if lado < 0 then -6 else 62, { terra = true })
		rua("TravessaLeste", 62, 70, if lado < 0 then -62 else 6, if lado < 0 then -6 else 62, { terra = true })
	end
	cilindro(chao, "Praca", 0.25, 48, L(0, 0.12, 0), RGB(132, 126, 116), M.Cobblestone)
	cilindro(chao, "PracaAnel", 0.27, 30, L(0, 0.12, 0), RGB(150, 140, 126), M.Cobblestone, { Sombra = false })
	cilindro(chao, "PracaBorda", 0.3, 49.5, L(0, 0.08, 0), PEDRA2, M.Concrete)
	reservar(-25, 25, -25, 25)
	-- Limite: cerca viva alta com parede invisível, teto invisível e pinheiros do lado de fora. Mais fechado que antes:
	-- a vila agora é cheia de casas até a cerca (o norte vai mais longe por causa da capela e do moinho).
	local NORTE, SUL, OESTE, LESTE = -126, 106, -106, 106
	local meioZ, fundoZ, larguraX = (NORTE + SUL) / 2, SUL - NORTE, LESTE - OESTE
	local limite = pasta(vila, "Limite")
	for _, lado in { { 0, NORTE, larguraX + 3, 3 }, { 0, SUL, larguraX + 3, 3 }, { OESTE, meioZ, 3, fundoZ + 3 }, { LESTE, meioZ, 3, fundoZ + 3 } } do
		peca(limite, "CercaViva", Vector3.new(lado[3], 7, lado[4]), L(lado[1], 3.5, lado[2]), RGB(48, 82, 40), M.Grass)
		peca(limite, "CercaVivaTopo", Vector3.new(lado[3] + 0.6, 1, lado[4] + 0.6), L(lado[1], 7.2, lado[2]), RGB(56, 92, 46), M.Grass, { Sombra = false })
		peca(limite, "Parede", Vector3.new(lado[3], 60, lado[4]), L(lado[1], 30, lado[2]), RGB(0, 0, 0), M.SmoothPlastic, { Transparencia = 1, Sombra = false })
	end
	peca(limite, "Teto", Vector3.new(larguraX + 6, 2, fundoZ + 6), L(0, 61, meioZ), RGB(0, 0, 0), M.SmoothPlastic, { Transparencia = 1, Sombra = false })

	-- =================================================================================================
	-- Montagem
	-- =================================================================================================
	-- Quarteirões: em cada quadrante (sx, sz) seis casas: duas de frente para cada rua principal (as perto da praça são
	-- sobrados, alguns com loja embaixo) e duas de frente para a travessa do anel, com um quintal no miolo.
	-- Coordenadas do quadrante: a = distância da rua norte-sul, b = distância da rua leste-oeste.
	local QUADRANTES = {
		{ sx = 1, sz = -1, estilos = { "enxaimel", "tijolo", "pedra", "madeira", "enxaimel", "pedra" }, lojaA = "padaria", lojaB = "sala",
			dentro = { "quarto", "cozinha", "sala" } },
		{ sx = -1, sz = -1, estilos = { "pedra", "enxaimel", "enxaimel", "tijolo", "madeira", "enxaimel" }, lojaA = "sala", lojaB = "armazem",
			dentro = { "cozinha", "quarto", "cozinha" } },
		{ sx = 1, sz = 1, estilos = { "tijolo", "madeira", "enxaimel", "pedra", "tijolo", "madeira" }, lojaA = "botica", lojaB = "sala",
			dentro = { "sala", "cozinha", "quarto" } },
		{ sx = -1, sz = 1, estilos = { "enxaimel", "pedra", "pedra", "enxaimel", "pedra", "tijolo" }, lojaA = "sala", lojaB = "sala",
			dentro = { "quarto", "sala", "cozinha" } },
	}
	local function casaQ(q, a, b, w, d, da, db, estilo, interior, op)
		local dx, dz = da * q.sx, db * q.sz
		local giro = math.round(math.deg(math.atan2(-dx, -dz)))
		return casa(a * q.sx, b * q.sz, w, d, giro, estilo, interior, op)
	end
	local function Q(q, a, b)
		return L(a * q.sx, 0, b * q.sz)
	end
	local function reservarQ(q, a0, a1, b0, b1)
		reservar(math.min(a0 * q.sx, a1 * q.sx), math.max(a0 * q.sx, a1 * q.sx), math.min(b0 * q.sz, b1 * q.sz), math.max(b0 * q.sz, b1 * q.sz))
	end
	local quintal = pasta(vila, "Quintais")
	local postes = pasta(vila, "Postes")
	for _, q in QUADRANTES do
		local e = q.estilos
		casaQ(q, 17.5, 34, 18, 15, -1, 0, e[1], q.lojaA, { andares = 2 })
		casaQ(q, 17.5, 53.5, 16, 15, -1, 0, e[2], q.dentro[1])
		casaQ(q, 35, 17.5, 18, 15, 0, -1, e[3], q.lojaB, { andares = 2 })
		casaQ(q, 53.5, 17.5, 16, 15, 0, -1, e[4], q.dentro[2])
		casaQ(q, 51.5, 38, 16, 15, 1, 0, e[5], q.dentro[3])
		casaQ(q, 51.5, 54.5, 14, 15, 1, 0, e[6], "quarto")
		-- Quintal: horta com canteiros, varal, árvore, barril e um banco.
		for fila = 0, 2 do
			local b = 30.6 + fila * 2.7
			local cfCanteiro = Q(q, 35, b)
			peca(quintal, "Canteiro", Vector3.new(10, 0.45, 1.6), cfCanteiro * CFrame.new(0, 0.22, 0), RGB(92, 66, 44), M.Ground, { Sombra = false })
			for k = 0, 4 do
				local cfP = Q(q, 31 + k * 2, b) * CFrame.new(rnd(-0.2, 0.2), 0, 0)
				if fila == 1 then
					cilindro(quintal, "Cenoura", 1.1, 0.5, cfP * CFrame.new(0, 0.9, 0), RGB(96, 150, 56), M.Grass, { Colide = false, Sombra = false })
				else
					bola(quintal, "Repolho", 1.1, cfP * CFrame.new(0, 0.85, 0), escolha({ RGB(96, 140, 60), RGB(120, 160, 80) }), M.Grass,
						{ Colide = false, Sombra = false })
				end
			end
		end
		varal(quintal, CENTRO + Vector3.new(29.5 * q.sx, 0, 46 * q.sz), CENTRO + Vector3.new(29.5 * q.sx, 0, 59 * q.sz))
		arvore(Q(q, 36.5, 52), rnd(0.8, 1))
		barril(quintal, Q(q, 39.5, 41.5))
		banco(quintal, Q(q, 33, 41.6) * CFrame.Angles(0, if q.sz > 0 then math.pi else 0, 0))
		reservarQ(q, 26, 43, 27, 62)
		moedaEm(Q(q, 35, 44) * CFrame.new(0, 0.6, 0))
		-- Postes nas ruas principais (no vão entre as casas) e na esquina do anel.
		poste(postes, Q(q, 7.6, 44) * CFrame.Angles(0, R(if q.sx > 0 then 90 else -90), 0), false)
		poste(postes, Q(q, 44, 7.6) * CFrame.Angles(0, R(if q.sz > 0 then 0 else 180), 0), false)
		local esquina = CENTRO + Vector3.new(60.6 * q.sx, 0, 60.6 * q.sz)
		poste(postes, BASE * CFrame.lookAt(Vector3.new(60.6 * q.sx, 0, 60.6 * q.sz), Vector3.new(66 * q.sx, 0, 66 * q.sz)), false)
		reservar(esquina.X - CENTRO.X - 1, esquina.X - CENTRO.X + 1, esquina.Z - CENTRO.Z - 1, esquina.Z - CENTRO.Z + 1)
		-- Moedas e nascimento nas travessas.
		moedaEm(L(66 * q.sx, 0.4, 40 * q.sz))
		moedaEm(L(40 * q.sx, 0.4, 66 * q.sz))
		spawnEm(L(66 * q.sx, 0.4, 66 * q.sz))
	end
	-- Fora do anel: casas viradas para a travessa (oeste, leste e sul), a ferraria e a taverna.
	local FORA = {
		{ -81, -26, 16, 15, -90, "madeira", "cozinha" },
		{ -81, -48, 16, 15, -90, "pedra", "quarto" },
		{ -81, 20, 18, 15, -90, "pedra", "ferraria" },
		{ 81, -48, 16, 15, 90, "enxaimel", "sala" },
		{ 84, 19, 18, 14, 0, "tijolo", "cozinha" },
		{ 81, 44, 16, 15, 90, "madeira", "quarto" },
		{ -22, 81, 18, 15, 0, "enxaimel", "sala" },
		{ 22, 81, 18, 15, 0, "pedra", "cozinha" },
	}
	for _, f in FORA do
		casa(f[1], f[2], f[3], f[4], f[5], f[6], f[7], { quintal = true })
	end
	-- Taverna no fim da rua leste e o celeiro da fazenda.
	local _, cfTaverna = casa(86, -24, 22, 16, 180, "enxaimel", "taverna")
	carroca(vila, cfTaverna * CFrame.new(14.5, 0, -4) * CFrame.Angles(0, R(10), 0))
	for k = 0, 2 do
		barril(vila, cfTaverna * CFrame.new(-13.2, 0, -5 + k * 2.3))
	end
	local _, cfCeleiro = casa(-88, 44, 16, 14, -90, "celeiro", "celeiro")
	carroca(vila, cfCeleiro * CFrame.new(10.5, 0, -12) * CFrame.Angles(0, R(-30), 0))
	-- Capela no fim da rua norte, com a frente para a praça.
	capela(L(0, 0, -104) * CFrame.Angles(0, math.pi, 0))
	reservar(-14, 14, -124, -72)
	-- Praça: poço, feira, quadro de avisos, bancos, postes e a placa de direções.
	poco(L(0, 0, 0))
	local function olhandoCentro(x, z)
		return BASE * CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(0, 0, 0))
	end
	barraca(olhandoCentro(-9.5, -9.5), TECIDO[1])
	barraca(olhandoCentro(9.5, -9.5), TECIDO[2])
	barraca(olhandoCentro(9.5, 9.5), TECIDO[3])
	local praca = pasta(vila, "Praca")
	do
		local q = olhandoCentro(-10.5, 10.5)
		peca(praca, "Quadro", Vector3.new(5, 3.4, 0.4), q * CFrame.new(0, 4, 0), MADEIRA, M.Wood)
		peca(praca, "QuadroTelhado", Vector3.new(5.8, 0.3, 1.4), q * CFrame.new(0, 6, 0.1) * CFrame.Angles(R(-15), 0, 0), RGB(66, 62, 60), M.Slate)
		for k = 0, 4 do
			peca(praca, "Papel", Vector3.new(0.9, 1.1, 0.06), q * CFrame.new(-1.8 + k * 0.9, 4 + rnd(-0.6, 0.6), -0.24) * CFrame.Angles(0, 0, R(rnd(-8, 8))),
				escolha({ RGB(236, 226, 200), RGB(226, 214, 180), RGB(240, 236, 226) }), M.SmoothPlastic, { Colide = false, Sombra = false })
		end
		local cartaz = peca(praca, "Cartaz", Vector3.new(1.6, 1.9, 0.06), q * CFrame.new(1.2, 3.9, -0.26), RGB(236, 226, 200), M.SmoothPlastic,
			{ Colide = false, Sombra = false })
		letreiro(cartaz, Enum.NormalId.Front, "PROCURA-SE", RGB(110, 24, 28))
		for _, xp in { -2.3, 2.3 } do
			peca(praca, "PeQuadro", Vector3.new(0.4, 6, 0.4), q * CFrame.new(xp, 3, 0), MADEIRA_ESC, M.Wood)
		end
	end
	for a = 0, 3 do
		local ang = R(a * 90 + 45)
		banco(praca, olhandoCentro(math.sin(ang) * 21.5, math.cos(ang) * 21.5))
	end
	for _, p in { { 8.5, -19.5 }, { 19.5, 8.5 }, { -8.5, 19.5 }, { -19.5, -8.5 } } do
		poste(postes, olhandoCentro(p[1], p[2]), true)
	end
	local function rumo(x, z)
		local dx, dz = x - 8.5, z - 19.5
		return math.deg(math.atan2(-dx, -dz))
	end
	placaDirecao(praca, L(8.5, 0, 19.5), { { "CAPELA", rumo(0, -104) }, { "TAVERNA", rumo(86, -24) }, { "MOINHO", rumo(-44, -100) },
		{ "FAZENDA", rumo(-80, 89) }, { "LAGO", rumo(86, 84) } })
	-- Postes nas ruas de fora do anel (lanterna para o lado da rua).
	for _, p in { { 7.6, 84, 90 }, { -7.6, 92, -90 }, { -84, 7.6, 0 }, { -92, -7.6, 180 }, { 84, -7.6, 180 }, { 92, 7.6, 0 } } do
		poste(postes, L(p[1], 0, p[2]) * CFrame.Angles(0, R(p[3]), 0), false)
	end
	-- Portões nos fins das ruas (lanternas viradas para dentro da vila).
	portao(L(-101, 0, 0) * CFrame.Angles(0, R(-90), 0), "VILA DO CORVO")
	portao(L(101, 0, 0) * CFrame.Angles(0, R(90), 0), "VILA DO CORVO")
	portao(L(0, 0, 101), "VILA DO CORVO")
	reservar(-104, -98, -12, 12)
	reservar(98, 104, -12, 12)
	reservar(-12, 12, 98, 104)
	-- Moinho, cemitério e lago.
	moinho(BASE * CFrame.lookAt(Vector3.new(-44, 0, -100), Vector3.new(-10, 0, -40)))
	reservar(-58, -30, -114, -84)
	cemiterio(L(38, 0, -100) * CFrame.Angles(0, math.pi, 0), 26, 24)
	reservar(23, 53, -114, -86)
	lago(L(86, 0, 84), 11)
	reservar(72, 100, 70, 98)
	-- Plantação com espantalho, feno e cerca (canto sudoeste, atrás do celeiro).
	local roca = pasta(vila, "Plantacao")
	for fila = 0, 6 do
		local zf = 78 + fila * 3.1
		peca(roca, "Sulco", Vector3.new(30, 0.5, 1.6), L(-80, 0.25, zf), RGB(92, 66, 44), M.Ground, { Sombra = false })
		for k = 0, 9 do
			local px = -93.5 + k * 3 + rnd(-0.3, 0.3)
			if fila % 2 == 0 then
				bola(roca, "Repolho", 1.2, L(px, 0.95, zf), escolha({ RGB(96, 140, 60), RGB(120, 160, 80) }), M.Grass, { Colide = false, Sombra = false })
			else
				for t = 0, 2 do
					cilindro(roca, "Trigo", 1.8, 0.18, L(px + (t - 1) * 0.3, 1.4, zf + rnd(-0.2, 0.2)) * CFrame.Angles(R(rnd(-8, 8)), 0, R(rnd(-8, 8))),
						RGB(214, 182, 98), M.Grass, { Colide = false, Sombra = false })
				end
			end
		end
	end
	local cfEsp = L(-80, 0, 88.85)
	cilindro(roca, "EspantalhoPoste", 7, 0.4, cfEsp * CFrame.new(0, 3.5, 0), MADEIRA, M.Wood)
	peca(roca, "EspantalhoBracos", Vector3.new(5, 0.35, 0.35), cfEsp * CFrame.new(0, 5.2, 0), MADEIRA, M.Wood)
	peca(roca, "EspantalhoCorpo", Vector3.new(2, 2.6, 1), cfEsp * CFrame.new(0, 4.6, 0), RGB(120, 70, 50), M.Fabric)
	for _, lado in { -1, 1 } do
		peca(roca, "EspantalhoManga", Vector3.new(1.6, 0.8, 0.8), cfEsp * CFrame.new(lado * 1.7, 5.2, 0), RGB(150, 60, 60), M.Fabric, { Sombra = false })
	end
	bola(roca, "EspantalhoCabeca", 1.4, cfEsp * CFrame.new(0, 6.6, 0), RGB(200, 170, 110), M.Fabric)
	cilindro(roca, "EspantalhoAba", 0.2, 2.6, cfEsp * CFrame.new(0, 7.25, 0), RGB(70, 50, 36), M.Fabric)
	cilindro(roca, "EspantalhoChapeu", 1, 1.3, cfEsp * CFrame.new(0, 7.8, 0), RGB(70, 50, 36), M.Fabric)
	for _, xy in { { -61.4, 1.3 }, { -58.6, 1.3 }, { -60, 3.45 } } do
		peca(roca, "Feno", Vector3.new(3, 2.6, 2.6), L(xy[1], xy[2], 97) * CFrame.Angles(0, R(90), 0), RGB(212, 178, 92), M.Grass, { Forma = CILINDRO })
	end
	local c0 = CENTRO
	cerca(roca, c0 + Vector3.new(-100, 0, 74), c0 + Vector3.new(-84, 0, 74))
	cerca(roca, c0 + Vector3.new(-78, 0, 74), c0 + Vector3.new(-56, 0, 74))
	cerca(roca, c0 + Vector3.new(-100, 0, 74), c0 + Vector3.new(-100, 0, 103))
	cerca(roca, c0 + Vector3.new(-100, 0, 103), c0 + Vector3.new(-56, 0, 103))
	cerca(roca, c0 + Vector3.new(-56, 0, 74), c0 + Vector3.new(-56, 0, 88))
	reservar(-101, -55, 73, 104)
	moedaEm(L(-70, 0.6, 82.65))
	moedaEm(L(-86, 0.6, 92))
	moedaEm(L(-62, 0.6, 85.2))
	spawnEm(L(-62, 0.2, 79))
	-- Árvores e arbustos onde ainda houver espaço (agora sobra pouco: a vila é fechada).
	local arvores = 0
	for _ = 1, 400 do
		if arvores >= 34 then
			break
		end
		local x, z = rnd(OESTE + 6, LESTE - 6), rnd(NORTE + 6, SUL - 6)
		if livre(x, z, 4.5) then
			reservar(x - 3, x + 3, z - 3, z + 3)
			if rnd(0, 1) > 0.35 then
				arvore(L(x, 0, z), rnd(0.85, 1.25))
			else
				pinheiro(L(x, 0, z), rnd(0.9, 1.3))
			end
			arvores += 1
		end
	end
	local arbustos = 0
	for _ = 1, 400 do
		if arbustos >= 36 then
			break
		end
		local x, z = rnd(OESTE + 4, LESTE - 4), rnd(NORTE + 4, SUL - 4)
		if livre(x, z, 1.8) then
			reservar(x - 1.5, x + 1.5, z - 1.5, z + 1.5)
			arbusto(L(x, 0, z))
			arbustos += 1
		end
	end
	-- Pinheiros do lado de fora da cerca viva, para o mapa parecer cercado por mata.
	for k = 0, 47 do
		local lado = k % 4
		local t = math.floor(k / 4) / 11 + rnd(-0.03, 0.03)
		local fora = 8 + rnd(0, 12)
		local x, z
		if lado == 0 then
			x, z = OESTE + t * larguraX, NORTE - fora
		elseif lado == 1 then
			x, z = OESTE + t * larguraX, SUL + fora
		elseif lado == 2 then
			x, z = OESTE - fora, NORTE + t * fundoZ
		else
			x, z = LESTE + fora, NORTE + t * fundoZ
		end
		pinheiro(L(x, 0, z), rnd(1.2, 1.8))
	end
	-- Moedas e nascimentos nas ruas e na praça.
	for _, z in { -44, 44, 85 } do
		moedaEm(L(rnd(-3, 3), 0.4, z))
	end
	for _, x in { -44, 44, -85, 85 } do
		moedaEm(L(x, 0.4, rnd(-3, 3)))
	end
	for a = 0, 7 do
		moedaEm(BASE * CFrame.Angles(0, R(a * 45 + 22), 0) * CFrame.new(0, 0.4, -14.5))
	end
	for a = 0, 3 do
		spawnEm(BASE * CFrame.Angles(0, R(a * 90 + 20), 0) * CFrame.new(0, 0.4, -18))
	end
	for _, p in { { 0, -48 }, { 0, 50 }, { -50, 0 }, { 50, 0 } } do
		spawnEm(L(p[1], 0.4, p[2]))
	end
	contagem.arvores, contagem.arbustos = arvores, arbustos
	return vila, contagem
end
