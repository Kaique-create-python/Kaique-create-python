-- Detalhes do mapa montados pelo build_place: poças com reflexo (o chão ganha um buraco e a água fica no plano do
-- chão; o cliente monta o mundo espelhado embaixo), poltronas das mesas de troca, lanternas com vidro e luz, e
-- miudezas (folhas, pombos, corvo, vasos, velas, fios de luz da pérgola).
return function(game, roblox)
	local Instance, CFrame, Vector3, Color3, Enum = roblox.Instance, roblox.CFrame, roblox.Vector3, roblox.Color3, roblox.Enum
	local RGB = Color3.fromRGB
	local lobby = game.Workspace.Lobby
	local semente = 20261130
	local function aleatorio(a: number, b: number): number
		semente = (semente * 1103515245 + 12345) % 2147483648
		return a + (b - a) * (semente / 2147483648)
	end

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
		x.CanCollide = p.Colide == true
		x.CanTouch = false
		x.CanQuery = p.Consulta == true
		x.CastShadow = p.Sombra ~= false
		x.Transparency = p.Transparencia or 0
		x.Reflectance = p.Reflexo or 0
		if p.Forma then
			x.Shape = p.Forma
		end
		x.Parent = pai
		return x
	end
	local function pasta(pai, nome: string)
		local f = Instance.new("Folder")
		f.Name = nome
		f.Parent = pai
		return f
	end
	local detalhes = pasta(lobby, "Detalhes")

	-- =================================================================================================
	-- Poças
	-- =================================================================================================
	-- Retângulos [x0,x1]x[z0,z1] que cobrem a caixa menos os buracos (grade nos cortes, juntando vizinhos).
	local function recortar(x0, x1, z0, z1, buracos)
		local xs, zs = { x0, x1 }, { z0, z1 }
		for _, b in buracos do
			for _, v in { b[1], b[2] } do
				if v > x0 and v < x1 then
					table.insert(xs, v)
				end
			end
			for _, v in { b[3], b[4] } do
				if v > z0 and v < z1 then
					table.insert(zs, v)
				end
			end
		end
		table.sort(xs)
		table.sort(zs)
		local function furado(cx, cz)
			for _, b in buracos do
				if cx > b[1] and cx < b[2] and cz > b[3] and cz < b[4] then
					return true
				end
			end
			return false
		end
		local faixas = {}
		for j = 1, #zs - 1 do
			local za, zb = zs[j], zs[j + 1]
			if zb - za > 1e-4 then
				local atual = nil
				for i = 1, #xs - 1 do
					local xa, xb = xs[i], xs[i + 1]
					if xb - xa > 1e-4 then
						if furado((xa + xb) / 2, (za + zb) / 2) then
							atual = nil
						elseif atual then
							atual[2] = xb
						else
							atual = { xa, xb, za, zb }
							table.insert(faixas, atual)
						end
					end
				end
			end
		end
		-- Junta faixas iguais em z seguidos.
		table.sort(faixas, function(a, b)
			if a[1] ~= b[1] then
				return a[1] < b[1]
			end
			if a[2] ~= b[2] then
				return a[2] < b[2]
			end
			return a[3] < b[3]
		end)
		local saida = {}
		for _, f in faixas do
			local ultimo = saida[#saida]
			if ultimo and math.abs(ultimo[1] - f[1]) < 1e-4 and math.abs(ultimo[2] - f[2]) < 1e-4 and math.abs(ultimo[4] - f[3]) < 1e-4 then
				ultimo[4] = f[4]
			else
				table.insert(saida, { f[1], f[2], f[3], f[4] })
			end
		end
		return saida
	end

	-- Troca uma peça de chão (sem rotação) por pedaços que deixam os buracos abertos. Perto das poças o chão
	-- fica fino (0,4), para a parede do buraco não esconder o reflexo.
	local function furarChao(chao, buracos, caixasFinas)
		local c, s = chao.CFrame.Position, chao.Size
		local x0, x1, z0, z1 = c.X - s.X / 2, c.X + s.X / 2, c.Z - s.Z / 2, c.Z + s.Z / 2
		local topo, base = c.Y + s.Y / 2, c.Y - s.Y / 2
		local function pedaco(r, espessura)
			local p = chao:Clone()
			for _, filho in p:GetChildren() do
				filho:Destroy()
			end
			local alto = math.min(espessura, topo - base)
			p.Size = Vector3.new(r[2] - r[1], alto, r[4] - r[3])
			p.CFrame = CFrame.new((r[1] + r[2]) / 2, topo - alto / 2, (r[3] + r[4]) / 2)
			p.Parent = chao.Parent
		end
		if #caixasFinas == 0 then
			for _, r in recortar(x0, x1, z0, z1, buracos) do
				pedaco(r, s.Y)
			end
			chao:Destroy()
			return
		end
		local finas = {}
		for _, caixa in caixasFinas do
			table.insert(finas, { math.max(caixa[1], x0), math.min(caixa[2], x1), math.max(caixa[3], z0), math.min(caixa[4], z1) })
		end
		for _, r in recortar(x0, x1, z0, z1, finas) do
			pedaco(r, s.Y)
		end
		for _, caixa in finas do
			if caixa[2] > caixa[1] and caixa[4] > caixa[3] then
				for _, r in recortar(caixa[1], caixa[2], caixa[3], caixa[4], buracos) do
					pedaco(r, 0.4)
				end
			end
		end
		chao:Destroy()
	end

	-- Formato de poça: fileiras de 0,3 stud com largura de elipse e borda irregular.
	local function formato(cx, cz, largura, comprimento)
		local fileiras = {}
		local n = math.floor(comprimento / 0.3)
		local fase = aleatorio(0, 6.28)
		for i = 0, n - 1 do
			local t = (i + 0.5) / n
			local meio = math.sqrt(math.max(0, 1 - (2 * t - 1) ^ 2)) * largura / 2
			local torto = math.sin(t * 7 + fase) * 0.12 * largura + aleatorio(-0.05, 0.05)
			local esq = cx - meio * (0.93 + 0.05 * math.sin(t * 11 + fase)) + torto
			local dir = cx + meio * (0.93 + 0.05 * math.cos(t * 9 + fase)) + torto
			if dir - esq > 0.5 then
				local za = cz - comprimento / 2 + i * 0.3
				table.insert(fileiras, { esq, dir, za, za + 0.3 })
			end
		end
		return fileiras
	end

	-- {x, z, largura, comprimento}: no meio das quatro calçadas (longe da borda da praça da fonte e do tapete) e no
	-- chão aberto do leste, perto do salão de trocas.
	local POCAS = { { 3, -40, 5, 4 }, { -42, -2, 6, 5 }, { 42, 3, 5, 6 }, { 0, 33.5, 5, 4 }, { 46, 22, 6, 5 }, { 49, 41, 5, 7 } }
	-- Confere cada poça antes de furar: nada pode encostar nela e o chão embaixo tem que ser um plano só.
	local function caixaDe(p)
		local cf, t = p.CFrame, p.Size
		local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
		local ex = math.abs(r00) * t.X / 2 + math.abs(r01) * t.Y / 2 + math.abs(r02) * t.Z / 2
		local ey = math.abs(r10) * t.X / 2 + math.abs(r11) * t.Y / 2 + math.abs(r12) * t.Z / 2
		local ez = math.abs(r20) * t.X / 2 + math.abs(r21) * t.Y / 2 + math.abs(r22) * t.Z / 2
		local c = cf.Position
		return c.X - ex, c.X + ex, c.Y - ey, c.Y + ey, c.Z - ez, c.Z + ez
	end
	for i, def in POCAS do
		local x0, x1 = def[1] - def[3] / 2 - 0.6, def[1] + def[3] / 2 + 0.6
		local z0, z1 = def[2] - def[4] / 2 - 0.6, def[2] + def[4] / 2 + 0.6
		local topos = {}
		for _, p in lobby:GetDescendants() do
			if p:IsA("BasePart") and (p.CanCollide or p.Transparency < 1) then
				local ax0, ax1, ay0, ay1, az0, az1 = caixaDe(p)
				if ax1 > x0 and ax0 < x1 and az1 > z0 and az0 < z1 and ay1 > -0.5 and ay0 < 2.5 then
					local chao = string.find(p.Name, "^Ground") or string.find(p.Name, "^Walkway")
					if chao then
						topos[string.format("%.2f", ay1)] = p.Name
					else
						error(string.format("a poça %d (%.0f, %.0f) encosta em %s", i, def[1], def[2], p:GetFullName()))
					end
				end
			end
		end
		local n, desc = 0, {}
		for topo, nome in topos do
			n += 1
			table.insert(desc, nome .. "@" .. topo)
		end
		local temCalcada = false
		for _, nome in topos do
			temCalcada = temCalcada or string.find(nome, "^Walkway") ~= nil
		end
		-- Em cima da calçada só pode haver a calçada (o chão de baixo dela não aparece).
		if n > 1 and not (n == 2 and temCalcada) then
			error(string.format("a poça %d fica entre chãos de alturas diferentes: %s", i, table.concat(desc, ", ")))
		end
		if temCalcada then
			for _, p in lobby:GetDescendants() do
				if p:IsA("BasePart") and string.find(p.Name, "^Walkway") then
					local ax0, ax1, _, _, az0, az1 = caixaDe(p)
					local sobre = x0 < ax1 and x1 > ax0 and z0 < az1 and z1 > az0
					if sobre and not (x0 >= ax0 and x1 <= ax1 and z0 >= az0 and z1 <= az1) then
						error(string.format("a poça %d passa da borda da calçada %s", i, p.Name))
					end
				end
			end
		end
	end
	local pocas = pasta(detalhes, "Pocas")
	local todosBuracos, caixas = {}, {}
	local definicoes = {}
	for i, def in POCAS do
		local fileiras = formato(def[1], def[2], def[3], def[4])
		for _, f in fileiras do
			table.insert(todosBuracos, f)
		end
		table.insert(caixas, { def[1] - def[3] / 2 - 3, def[1] + def[3] / 2 + 3, def[2] - def[4] / 2 - 3, def[2] + def[4] / 2 + 3 })
		definicoes[i] = fileiras
	end
	-- Chãos que passam por baixo das poças: o chão grande do pátio e as calçadas.
	local chaos = {}
	for _, p in lobby:GetDescendants() do
		if p:IsA("BasePart") and p.CanCollide and p.Size.X * p.Size.Z > 40 then
			local c, s = p.CFrame.Position, p.Size
			local topo = c.Y + s.Y / 2
			if math.abs(topo) < 0.2 and s.Y <= 2.5 then
				for _, caixa in caixas do
					if caixa[2] > c.X - s.X / 2 and caixa[1] < c.X + s.X / 2 and caixa[4] > c.Z - s.Z / 2 and caixa[3] < c.Z + s.Z / 2 then
						chaos[p] = true
					end
				end
			end
		end
	end
	local nomesChao = {}
	for chao in chaos do
		table.insert(nomesChao, chao.Name)
		local _, _, _, r00, r01, r02 = chao.CFrame:GetComponents()
		assert(math.abs(r00 - 1) < 1e-3 and math.abs(r01) < 1e-3 and math.abs(r02) < 1e-3, "chão girado: " .. chao.Name)
		-- Calçadas finas só ganham os buracos; o chão grosso ganha a borda fina também.
		furarChao(chao, todosBuracos, if chao.Size.Y > 1 then caixas else {})
	end
	-- Água: película fina e clara no plano do chão (o reflexo aparece por ela), borda escura de chão molhado.
	for i, fileiras in definicoes do
		local def = POCAS[i]
		local plano = 0
		for _, p in lobby:GetDescendants() do
			if p:IsA("BasePart") and p.CanCollide and p.Name:find("^Walkway") then
				local c, s = p.CFrame.Position, p.Size
				if math.abs(def[1] - c.X) < s.X / 2 and math.abs(def[2] - c.Z) < s.Z / 2 then
					plano = c.Y + s.Y / 2
				end
			end
		end
		local poca = pasta(pocas, "Poca_" .. i)
		local area = peca(poca, "Area", Vector3.new(def[3] + 0.6, 0.2, def[4] + 0.6), CFrame.new(def[1], plano - 0.1, def[2]), RGB(10, 16, 26),
			Enum.Material.SmoothPlastic, { Transparencia = 1, Sombra = false })
		area:AddTag("Lobby_Poca")
		area:SetAttribute("Plano", plano)
		for j, f in fileiras do
			peca(poca, "Agua", Vector3.new(f[2] - f[1], 0.12, f[4] - f[3]), CFrame.new((f[1] + f[2]) / 2, plano - 0.065, (f[3] + f[4]) / 2),
				RGB(9, 17, 30), Enum.Material.Glass, { Transparencia = 0.86, Reflexo = 0.16, Sombra = false, Colide = true })
			-- Fundo invisível que segura o jogador (a película é fina demais para a física).
			peca(poca, "Piso", Vector3.new(f[2] - f[1], 1, f[4] - f[3]), CFrame.new((f[1] + f[2]) / 2, plano - 0.6, (f[3] + f[4]) / 2),
				RGB(9, 17, 30), Enum.Material.SmoothPlastic, { Transparencia = 1, Colide = true, Sombra = false })
			for _, lado in { -1, 1 } do
				local x = if lado < 0 then f[1] - 0.2 else f[2] + 0.2
				peca(poca, "BordaMolhada", Vector3.new(0.45, 0.02, 0.32), CFrame.new(x, plano + 0.012, (f[3] + f[4]) / 2),
					RGB(38, 38, 44), Enum.Material.SmoothPlastic, { Transparencia = 0.35, Sombra = false })
			end
			if j == 1 or j == #fileiras then
				local z = if j == 1 then f[3] - 0.2 else f[4] + 0.2
				peca(poca, "BordaMolhada", Vector3.new(f[2] - f[1] + 0.4, 0.02, 0.4), CFrame.new((f[1] + f[2]) / 2, plano + 0.012, z),
					RGB(38, 38, 44), Enum.Material.SmoothPlastic, { Transparencia = 0.35, Sombra = false })
			end
		end
	end

	-- =================================================================================================
	-- Poltronas das mesas de troca (assento de verdade: sentar já deixa o jogador no lugar da troca)
	-- =================================================================================================
	local salao = lobby:FindFirstChild("TradingLounge")
	local poltronas = 0
	if salao then
		local VELUDO = { A = RGB(122, 22, 36), B = RGB(24, 70, 52) }
		local MADEIRA, LATAO = RGB(74, 40, 24), RGB(201, 160, 82)
		local almofadas = {}
		for _, d in salao:GetDescendants() do
			if string.match(d.Name, "^TradeSeatPad_(%d+)_([AB])$") then
				table.insert(almofadas, d)
			end
		end
		for _, almofada in almofadas do
			local mesa, lado = string.match(almofada.Name, "^TradeSeatPad_(%d+)_([AB])$")
			if mesa then
				local centro = almofada.CFrame.Position
				local tampo = salao:FindFirstChild("TableGreenFelt_" .. mesa, true)
				local alvo = if tampo then tampo.CFrame.Position else centro + Vector3.new(1, 0, 0)
				-- Tira a cadeira quadrada que estava ali.
				local velhos = {}
				for _, velho in salao:GetDescendants() do
					if velho:IsA("BasePart") and velho.Name:find("^Chair") then
						table.insert(velhos, velho)
					end
				end
				for _, velho in velhos do
					if velho.Parent then
						local d = velho.CFrame.Position - centro
						if math.abs(d.X) < 1.8 and math.abs(d.Z) < 1.8 then
							velho:Destroy()
						end
					end
				end
				local modelo = Instance.new("Model")
				modelo.Name = "Poltrona_" .. mesa .. "_" .. lado
				modelo.Parent = salao
				local base = CFrame.lookAt(Vector3.new(centro.X, 1.12, centro.Z), Vector3.new(alvo.X, 1.12, alvo.Z))
				local cor = VELUDO[lado]
				local function p(nome, tam, cf, c, mat, extra)
					return peca(modelo, nome, tam, base * cf, c, mat, extra)
				end
				local assento = p("Assento", Vector3.new(2.2, 0.5, 2.0), CFrame.new(0, 1.15, -0.1), cor, Enum.Material.Fabric,
					{ Classe = "Seat", Colide = true })
				assento:AddTag("Lobby_Assento")
				p("Moldura", Vector3.new(2.5, 0.55, 2.3), CFrame.new(0, 0.65, 0), MADEIRA, Enum.Material.Wood, { Colide = true })
				p("Saia", Vector3.new(2.56, 0.12, 2.36), CFrame.new(0, 0.38, 0), LATAO, Enum.Material.Metal)
				for _, x in { -1.05, 1.05 } do
					for _, z in { -0.95, 0.95 } do
						p("Perna", Vector3.new(0.5, 0.26, 0.26), CFrame.new(x, 0.15, z) * CFrame.Angles(0, 0, math.rad(90)), MADEIRA, Enum.Material.Wood,
							{ Forma = Enum.PartType.Cylinder })
						p("Pezinho", Vector3.new(0.22, 0.22, 0.22), CFrame.new(x, -0.05, z), LATAO, Enum.Material.Metal, { Forma = Enum.PartType.Ball })
					end
				end
				-- Encosto alto com capitonê (botões) e uma crista arredondada.
				p("Encosto", Vector3.new(2.4, 2.5, 0.45), CFrame.new(0, 2.45, 0.9) * CFrame.Angles(math.rad(-8), 0, 0), cor, Enum.Material.Fabric,
					{ Colide = true })
				p("Crista", Vector3.new(2.5, 0.55, 0.55), CFrame.new(0, 3.7, 1.05), MADEIRA,
					Enum.Material.Wood, { Forma = Enum.PartType.Cylinder })
				for linha = 0, 1 do
					for coluna = 0, 2 do
						local x = -0.7 + coluna * 0.7 + (if linha == 1 then 0.35 else 0)
						if linha == 0 or coluna < 2 then
							p("Botao", Vector3.new(0.14, 0.14, 0.14), CFrame.new(x, 2.2 + linha * 0.8, 0.64) * CFrame.Angles(math.rad(-8), 0, 0), LATAO,
								Enum.Material.Metal, { Forma = Enum.PartType.Ball })
						end
					end
				end
				-- Braços enrolados.
				for _, x in { -1.2, 1.2 } do
					p("Braco", Vector3.new(0.34, 0.9, 1.9), CFrame.new(x, 1.35, 0), MADEIRA, Enum.Material.Wood, { Colide = true })
					p("BracoRolo", Vector3.new(1.95, 0.5, 0.5), CFrame.new(x, 1.9, 0) * CFrame.Angles(0, math.rad(90), 0), cor, Enum.Material.Fabric,
						{ Forma = Enum.PartType.Cylinder })
					p("BracoPonta", Vector3.new(0.12, 0.42, 0.42), CFrame.new(x, 1.9, -0.98) * CFrame.Angles(0, math.rad(90), 0), LATAO,
						Enum.Material.Metal, { Forma = Enum.PartType.Cylinder })
				end
				-- Tachas de latão na frente.
				for k = 0, 8 do
					p("Tacha", Vector3.new(0.09, 0.09, 0.09), CFrame.new(-1.0 + k * 0.25, 0.75, -1.16), LATAO, Enum.Material.Metal,
						{ Forma = Enum.PartType.Ball })
				end
				poltronas += 1
			end
		end
		-- Vela em copo de vidro em cada mesa.
		for _, tampo in salao:GetDescendants() do
			if tampo:IsA("BasePart") and tampo.Name:find("^TableGreenFelt_") then
				local c = tampo.CFrame.Position + Vector3.new(1.3, 0.1, -1.3)
				peca(detalhes, "CopoVela", Vector3.new(0.45, 0.6, 0.45), CFrame.new(c + Vector3.new(0, 0.3, 0)), RGB(255, 236, 200), Enum.Material.Glass,
					{ Transparencia = 0.55, Forma = Enum.PartType.Block })
				peca(detalhes, "Vela", Vector3.new(0.25, 0.35, 0.25), CFrame.new(c + Vector3.new(0, 0.18, 0)), RGB(240, 232, 214), Enum.Material.SmoothPlastic)
				local chama = peca(detalhes, "ChamaVela", Vector3.new(0.1, 0.18, 0.1), CFrame.new(c + Vector3.new(0, 0.45, 0)), RGB(255, 190, 90),
					Enum.Material.Neon, { Sombra = false })
				chama:AddTag("Lobby_Chama")
				local luz = Instance.new("PointLight")
				luz.Color, luz.Range, luz.Brightness = RGB(255, 180, 100), 9, 1.2
				luz.Parent = chama
			end
		end
		-- Fios das lampadinhas da pérgola (curvinha entre cada lâmpada) e luz em algumas.
		local lampadas = {}
		for _, b in salao:GetDescendants() do
			if b:IsA("BasePart") and b.Name:find("^StringBulb_") then
				table.insert(lampadas, b)
			end
		end
		table.sort(lampadas, function(a, b)
			local pa, pb = a.CFrame.Position, b.CFrame.Position
			if math.abs(pa.Z - pb.Z) > 0.1 then
				return pa.Z < pb.Z
			end
			return pa.X < pb.X
		end)
		local function fio(a, b)
			local anterior = a
			for k = 1, 4 do
				local t = k / 4
				local ponto = a:Lerp(b, t) - Vector3.new(0, math.sin(math.pi * t) * 0.35, 0)
				local comprimento = (ponto - anterior).Magnitude
				peca(detalhes, "Fio", Vector3.new(0.05, 0.05, comprimento), CFrame.lookAt((anterior + ponto) / 2, ponto), RGB(20, 18, 18),
					Enum.Material.SmoothPlastic, { Sombra = false })
				anterior = ponto
			end
		end
		for k = 1, #lampadas - 1 do
			local a, b = lampadas[k].CFrame.Position, lampadas[k + 1].CFrame.Position
			if math.abs(a.Z - b.Z) < 0.1 then
				fio(a + Vector3.new(0, 0.2, 0), b + Vector3.new(0, 0.2, 0))
			end
		end
		for k, b in lampadas do
			b.Color = RGB(255, 214, 150)
			if k % 2 == 1 and not b:FindFirstChildOfClass("PointLight") then
				local luz = Instance.new("PointLight")
				luz.Color, luz.Range, luz.Brightness = RGB(255, 200, 130), 10, 0.8
				luz.Parent = b
			end
		end
		-- Vasos com plantas nos cantos do deque.
		local deque = salao:FindFirstChild("TradePatioDeck")
		if deque then
			local c, s = deque.CFrame.Position, deque.Size
			for _, dx in { -1, 1 } do
				for _, dz in { -1, 1 } do
					local pos = Vector3.new(c.X + dx * (s.X / 2 - 1.6), c.Y + s.Y / 2, c.Z + dz * (s.Z / 2 - 1.6))
					peca(detalhes, "Vaso", Vector3.new(1.5, 1.6, 1.6), CFrame.new(pos + Vector3.new(0, 0.75, 0)) * CFrame.Angles(0, 0, math.rad(90)),
						RGB(150, 84, 58), Enum.Material.Slate, { Forma = Enum.PartType.Cylinder, Colide = true })
					peca(detalhes, "VasoBorda", Vector3.new(0.25, 1.85, 1.85), CFrame.new(pos + Vector3.new(0, 1.55, 0)) * CFrame.Angles(0, 0, math.rad(90)),
						RGB(130, 70, 48), Enum.Material.Slate, { Forma = Enum.PartType.Cylinder })
					for f = 1, 5 do
						local tamanho = aleatorio(1.0, 1.5)
						peca(detalhes, "Folhagem", Vector3.new(tamanho, tamanho, tamanho),
							CFrame.new(pos + Vector3.new(aleatorio(-0.45, 0.45), 2.1 + aleatorio(0, 0.6), aleatorio(-0.45, 0.45))),
							RGB(44 + aleatorio(0, 20), 96 + aleatorio(0, 30), 46), Enum.Material.Grass, { Forma = Enum.PartType.Ball })
					end
				end
			end
		end
	end

	-- =================================================================================================
	-- Lanternas da praça: vidro nos quatro lados, luz no chão, chama que treme (cliente) e mariposas.
	-- =================================================================================================
	local lanternas = 0
	for _, lamp in lobby.Architecture.Lamps:GetChildren() do
		local chama = lamp:FindFirstChild("GasMantleFlame", true)
		if chama then
			local c = chama.CFrame.Position
			for k = 0, 3 do
				local giro = CFrame.Angles(0, k * math.pi / 2, 0)
				peca(lamp, "Vidro", Vector3.new(1.25, 1.9, 0.06), CFrame.new(c) * giro * CFrame.new(0, 0, -0.68), RGB(255, 226, 170), Enum.Material.Glass,
					{ Transparencia = 0.62, Reflexo = 0.08, Sombra = false })
			end
			chama:AddTag("Lobby_Chama")
			chama.Color = RGB(255, 196, 120)
			local luz = nil
			for _, d in lamp:GetDescendants() do
				if d:IsA("PointLight") then
					luz = d
				end
			end
			if luz then
				luz.Shadows = true
				luz.Color = RGB(255, 190, 120)
			end
			local foco = Instance.new("SpotLight")
			foco.Face = Enum.NormalId.Bottom
			foco.Angle, foco.Range, foco.Brightness = 80, 24, 1.6
			foco.Color = RGB(255, 196, 130)
			foco.Shadows = true
			foco.Parent = chama
			local mariposas = Instance.new("ParticleEmitter")
			mariposas.Name = "Mariposas"
			mariposas.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			mariposas.Color = roblox.ColorSequence.new(RGB(255, 236, 200))
			mariposas.Size = roblox.NumberSequence.new(0.12)
			mariposas.Lifetime = roblox.NumberRange.new(1.5, 3)
			mariposas.Rate = 2
			mariposas.Speed = roblox.NumberRange.new(1, 2.2)
			mariposas.SpreadAngle = roblox.Vector2.new(180, 180)
			mariposas.Drag = 2
			mariposas.LightEmission = 0.6
			mariposas.Parent = chama
			lanternas += 1
		end
	end

	-- =================================================================================================
	-- Miudezas: folhas caídas, pombos perto da fonte, um corvo numa lanterna.
	-- =================================================================================================
	local function livre(x, z)
		if x * x + z * z < 18 * 18 then
			return false -- fonte
		end
		for _, b in todosBuracos do
			if x > b[1] - 0.6 and x < b[2] + 0.6 and z > b[3] - 0.6 and z < b[4] + 0.6 then
				return false
			end
		end
		return true
	end
	local folhas = pasta(detalhes, "Folhas")
	local CORES = { RGB(166, 92, 40), RGB(190, 128, 50), RGB(120, 60, 34), RGB(150, 110, 52), RGB(98, 82, 40) }
	local nFolhas = 0
	while nFolhas < 140 do
		local x, z = aleatorio(-55, 55), aleatorio(-40, 60)
		if livre(x, z) then
			nFolhas += 1
			peca(folhas, "Folha", Vector3.new(aleatorio(0.35, 0.6), 0.04, aleatorio(0.22, 0.4)),
				CFrame.new(x, 0.1, z) * CFrame.Angles(math.rad(aleatorio(-6, 6)), math.rad(aleatorio(0, 360)), math.rad(aleatorio(-6, 6))),
				CORES[1 + math.floor(aleatorio(0, #CORES - 0.001))], Enum.Material.SmoothPlastic, { Sombra = false })
		end
	end
	local function passaro(pai, nome, pos, giro, corCorpo, escala)
		local m = Instance.new("Model")
		m.Name = nome
		m.Parent = pai
		local base = CFrame.new(pos) * CFrame.Angles(0, giro, 0)
		local function q(n, tam, cf, cor, mat, forma)
			return peca(m, n, tam * escala, base * CFrame.new(cf.Position * escala) * cf.Rotation, cor, mat, { Forma = forma })
		end
		q("Corpo", Vector3.new(0.5, 0.42, 0.75), CFrame.new(0, 0.32, 0), corCorpo, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		q("Cabeca", Vector3.new(0.28, 0.28, 0.28), CFrame.new(0, 0.62, -0.32), corCorpo, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		q("Bico", Vector3.new(0.08, 0.08, 0.18), CFrame.new(0, 0.6, -0.5), RGB(60, 50, 40), Enum.Material.SmoothPlastic, Enum.PartType.Block)
		q("Rabo", Vector3.new(0.3, 0.06, 0.35), CFrame.new(0, 0.38, 0.45) * CFrame.Angles(math.rad(15), 0, 0), corCorpo, Enum.Material.SmoothPlastic,
			Enum.PartType.Block)
		for _, x in { -0.08, 0.08 } do
			q("Pata", Vector3.new(0.04, 0.16, 0.04), CFrame.new(x, 0.08, 0), RGB(200, 110, 90), Enum.Material.SmoothPlastic, Enum.PartType.Block)
			q("Olho", Vector3.new(0.05, 0.05, 0.05), CFrame.new(x * 1.3, 0.66, -0.43), RGB(10, 10, 10), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		end
		return m
	end
	local aves = pasta(detalhes, "Aves")
	for k, pos in { Vector3.new(19, 0.1, 5), Vector3.new(20.5, 0.1, 7), Vector3.new(-19.5, 0.1, -6), Vector3.new(4, 0.1, 19.5) } do
		passaro(aves, "Pombo_" .. k, pos, aleatorio(0, 6.28), RGB(126 + k * 4, 128 + k * 4, 140), 1)
	end
	local corvoLamp = lobby.Architecture.Lamps:FindFirstChild("Lamp_2")
	local topo = corvoLamp and corvoLamp:FindFirstChild("CrossFinial", true)
	if topo then
		passaro(aves, "Corvo", topo.CFrame.Position + Vector3.new(0, 0.12, 0), math.rad(140), RGB(20, 20, 26), 1.4)
	end

	return {
		pocas = #POCAS, chaos = table.concat(nomesChao, ", "), poltronas = poltronas, lanternas = lanternas, folhas = nFolhas,
	}
end
