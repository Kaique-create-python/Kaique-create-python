--!nonstrict
-- Modelo 3D de cada faca e revólver, feito só de peças (sem malha nem imagem). Cada item tem o seu desenho:
-- lâminas montadas com triângulos (perfil de verdade, fio mais claro, sulco), guardas, cabos com rebites e trama,
-- revólveres com tambor estriado, câmaras, cão, gatilho, guarda-mato, mira e talas de madeira.
-- Convenção: deitado no eixo X (ponta/cano para +X), Y para cima, a face de mostrar é +Z. Centrado perto da origem.
-- "Cabo" é a pegada (a Partida põe a mão nela) e "Boca" marca a saída do cano. Peças com o atributo Prisma trocam
-- de cor no cliente.

local Modelos = {}

local MATERIAIS = {
	Metal = Enum.Material.Metal, Glass = Enum.Material.Glass, Neon = Enum.Material.Neon, Wood = Enum.Material.Wood,
	SmoothPlastic = Enum.Material.SmoothPlastic,
}
local BRANCO, PRETO = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local function claro(c: Color3, t: number): Color3
	return c:Lerp(BRANCO, t)
end
local function escuro(c: Color3, t: number): Color3
	return c:Lerp(PRETO, t)
end
local R = math.rad
local V3, CF = Vector3.new, CFrame.new

-- =====================================================================================================================
-- Kit de modelagem: cria peças dentro do modelo e marca as que brilham em Prisma.
-- =====================================================================================================================
local function novoKit(modelo: Model, prisma: boolean)
	local k = {}
	local function parte(classe: string, nome: string, tamanho: Vector3, cf: CFrame, cor: Color3, material: Enum.Material, op)
		op = op or {}
		local p = Instance.new(classe)
		p.Name = nome
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Size = V3(math.max(tamanho.X, 0.02), math.max(tamanho.Y, 0.02), math.max(tamanho.Z, 0.02))
		p.CFrame = cf
		p.Color = cor
		p.Material = material
		p.Reflectance = op.reflexo or 0
		p.Transparency = op.transp or 0
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if op.forma then
			p.Shape = op.forma
		end
		if prisma and op.prisma then
			p:SetAttribute("Prisma", true)
		end
		p.Parent = modelo
		return p
	end
	function k.bloco(nome, tamanho, cf, cor, material, op)
		return parte("Part", nome, tamanho, cf, cor, material, op)
	end
	-- Cilindro com o eixo em X (o padrão do Roblox).
	function k.cil(nome, comprimento, diametro, cf, cor, material, op)
		op = op or {}
		op.forma = Enum.PartType.Cylinder
		return parte("Part", nome, V3(comprimento, diametro, diametro), cf, cor, material, op)
	end
	-- Cilindro com o eixo em Z (botões, rebites, parafusos vistos de lado).
	function k.disco(nome, espessura, diametro, cf, cor, material, op)
		return k.cil(nome, espessura, diametro, cf * CFrame.Angles(0, R(90), 0), cor, material, op)
	end
	function k.bola(nome, d, cf, cor, material, op)
		op = op or {}
		op.forma = Enum.PartType.Ball
		return parte("Part", nome, V3(d, d, d), cf, cor, material, op)
	end
	function k.cunha(nome, tamanho, cf, cor, material, op)
		return parte("WedgePart", nome, tamanho, cf, cor, material, op)
	end
	-- Triângulo qualquer (pontos Vector3) com espessura, feito de duas cunhas.
	function k.tri(nome, a: Vector3, b: Vector3, c: Vector3, esp: number, cor, material, op)
		local ab, ac, bc = b - a, c - a, c - b
		if ab:Cross(ac).Magnitude < 1e-5 then
			return
		end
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
		local l1, l2 = math.abs(ab:Dot(tras)), math.abs(ac:Dot(tras))
		if l1 > 1e-3 then
			parte("WedgePart", nome, V3(esp, altura, l1), CFrame.fromMatrix((a + b) / 2, direita, cima, tras), cor, material, op)
		end
		if l2 > 1e-3 then
			parte("WedgePart", nome, V3(esp, altura, l2), CFrame.fromMatrix((a + c) / 2, -direita, cima, -tras), cor, material, op)
		end
	end
	-- Fita entre duas linhas de pontos (x, y) no plano z: cada trecho vira dois triângulos.
	function k.fita(nome, linhaA, linhaB, esp, z, cor, material, op)
		for i = 1, #linhaA - 1 do
			local a0, a1 = V3(linhaA[i].X, linhaA[i].Y, z), V3(linhaA[i + 1].X, linhaA[i + 1].Y, z)
			local b0, b1 = V3(linhaB[i].X, linhaB[i].Y, z), V3(linhaB[i + 1].X, linhaB[i + 1].Y, z)
			k.tri(nome, a0, b0, b1, esp, cor, material, op)
			k.tri(nome, a0, b1, a1, esp, cor, material, op)
		end
	end
	-- Anel (toro aproximado) no plano XY local de cf.
	function k.anel(nome, cf, raio, grossura, n, cor, material, op)
		local passo = 2 * math.pi / n
		local lado = 2 * raio * math.tan(passo / 2) + grossura * 0.35
		for i = 0, n - 1 do
			local a = i * passo
			k.bloco(nome, V3(lado, grossura, grossura), cf * CFrame.Angles(0, 0, a) * CF(0, raio, 0), cor, material, op)
		end
	end
	return k
end

local function lerp2(a: Vector2, b: Vector2, t: number): Vector2
	return a + (b - a) * t
end

-- Lâmina: espinha e fio são listas de Vector2 da base até a ponta (mesmo tamanho). Corpo, chanfro do fio mais
-- claro, sulco escuro opcional e um fio de luz opcional.
local function lamina(k, espinha, fio, op)
	local esp = op.esp or 0.09
	local cor = op.cor
	local material = op.material or Enum.Material.Metal
	local meio = {}
	for i = 1, #espinha do
		meio[i] = lerp2(fio[i], espinha[i], op.chanfro or 0.34)
	end
	k.fita("Lamina", espinha, meio, esp, 0, cor, material, { prisma = true, reflexo = op.reflexo or 0.12, transp = op.transp })
	k.fita("Fio", meio, fio, esp * 0.55, 0, op.corFio or claro(cor, 0.35), material, { prisma = true, reflexo = 0.3, transp = op.transp })
	if op.sulco then
		local de, ate = op.sulco[1], op.sulco[2]
		local a, b = {}, {}
		for i = de, ate do
			a[#a + 1] = lerp2(espinha[i], fio[i], 0.2)
			b[#b + 1] = lerp2(espinha[i], fio[i], 0.34)
		end
		k.fita("Sulco", a, b, esp + 0.014, 0, op.corSulco or escuro(cor, 0.35), material, { prisma = true })
	end
	if op.brilho then
		local a, b = {}, {}
		for i = 1, #fio do
			a[i] = fio[i]
			b[i] = lerp2(fio[i], meio[i], 0.3)
		end
		k.fita("Brilho", a, b, esp * 0.62, 0, op.brilho, Enum.Material.Neon, { prisma = true })
	end
end

-- Lâmina de dois gumes: metade de cima e metade de baixo a partir da linha do meio (tons diferentes = aresta central).
local function laminaDupla(k, meio, cima, baixo, op)
	lamina(k, meio, cima, { esp = op.esp, cor = claro(op.cor, 0.12), material = op.material, chanfro = 0.45, corFio = op.corFio, transp = op.transp })
	lamina(k, meio, baixo, { esp = op.esp, cor = escuro(op.cor, 0.12), material = op.material, chanfro = 0.45, corFio = op.corFio, brilho = op.brilho,
		transp = op.transp })
	k.bloco("Aresta", V3((meio[#meio] - meio[1]).Magnitude * 0.9, 0.025, (op.esp or 0.09) + 0.01),
		CF((meio[1].X + meio[#meio].X) / 2 - 0.05, (meio[1].Y + meio[#meio].Y) / 2, 0), claro(op.cor, 0.45), op.material or Enum.Material.Metal,
		{ prisma = true, reflexo = 0.3 })
end

local function P(x, y)
	return Vector2.new(x, y)
end

-- Cabo redondo com anéis (fio enrolado), do ponto x0 até x1 (x0 > x1, indo para trás).
local function caboEnrolado(k, x0, x1, d, corCabo, corFio, n)
	local comp = x0 - x1
	local cabo = k.cil("Cabo", comp, d, CF((x0 + x1) / 2, 0, 0), corCabo, Enum.Material.Fabric)
	for i = 1, n do
		local x = x1 + comp * (i - 0.5) / n
		k.cil("Enrolado", 0.035, d + 0.035, CF(x, 0, 0), corFio, Enum.Material.Metal, { prisma = true })
	end
	return cabo
end

-- =====================================================================================================================
-- Facas
-- =====================================================================================================================
local FACAS = {}

FACAS.faca_cozinha = function(k, v, mat)
	lamina(k, { P(0, 0.3), P(0.8, 0.3), P(1.5, 0.27), P(2.0, 0.17), P(2.3, 0.02) },
		{ P(0, -0.32), P(0.8, -0.32), P(1.5, -0.27), P(2.0, -0.14), P(2.3, 0.02) }, { cor = v.lamina, material = mat, esp = 0.07 })
	k.bloco("Reforco", V3(0.18, 0.64, 0.18), CF(-0.09, -0.01, 0), claro(v.detalhe, 0.1), Enum.Material.Metal, { prisma = true, reflexo = 0.2 })
	local cabo = k.bloco("Cabo", V3(1.25, 0.42, 0.07), CF(-0.82, -0.04, 0), escuro(v.detalhe, 0.15), Enum.Material.Metal)
	for _, z in { -0.075, 0.075 } do
		k.bloco("Tala", V3(1.22, 0.4, 0.08), CF(-0.82, -0.04, z), v.cabo, Enum.Material.Wood)
	end
	k.cil("Ponteira", 0.26, 0.42, CF(-1.44, -0.04, 0) * CFrame.Angles(0, R(90), 0), v.cabo, Enum.Material.Wood)
	for _, x in { -0.4, -0.85, -1.27 } do
		k.disco("Rebite", 0.26, 0.09, CF(x, -0.04, 0), claro(v.detalhe, 0.2), Enum.Material.Metal, { reflexo = 0.3 })
	end
	return cabo
end

FACAS.faca_abridor = function(k, v, mat)
	laminaDupla(k, { P(0, 0), P(1.5, 0), P(2.3, 0) }, { P(0, 0.13), P(1.5, 0.1), P(2.3, 0) }, { P(0, -0.13), P(1.5, -0.1), P(2.3, 0) },
		{ cor = v.lamina, material = mat, esp = 0.05 })
	k.bloco("Guarda", V3(0.1, 0.5, 0.14), CF(-0.05, 0, 0), v.detalhe, Enum.Material.Metal, { prisma = true, reflexo = 0.2 })
	for _, y in { -0.27, 0.27 } do
		k.bola("Esfera", 0.14, CF(-0.05, y, 0), v.detalhe, Enum.Material.Metal, { prisma = true })
	end
	local x = -0.1
	local cabo
	for i, d in { 0.2, 0.26, 0.19, 0.29, 0.22, 0.26, 0.18 } do
		local comp = if i % 2 == 0 then 0.1 else 0.17
		local p = k.cil(if i == 4 then "Cabo" else "Torneado", comp, d, CF(x - comp / 2, 0, 0), v.cabo, Enum.Material.Metal, { reflexo = 0.15 })
		if i == 4 then
			cabo = p
		end
		x -= comp
	end
	k.anel("Argola", CF(x - 0.16, 0, 0), 0.16, 0.05, 10, v.detalhe, Enum.Material.Metal, { prisma = true })
	k.bola("Gema", 0.1, CF(x - 0.16, 0, 0), claro(v.detalhe, 0.3), Enum.Material.Glass, { prisma = true })
	return cabo
end

FACAS.faca_mordomo = function(k, v, mat)
	lamina(k, { P(0, 0.18), P(1.4, 0.18), P(2.3, 0.16), P(2.75, 0.08), P(2.9, 0.0) },
		{ P(0, -0.22), P(1.4, -0.2), P(2.3, -0.13), P(2.75, -0.05), P(2.9, 0.0) }, { cor = v.lamina, material = mat, esp = 0.06, sulco = { 1, 3 } })
	k.cil("Reforco", 0.16, 0.36, CF(-0.08, -0.02, 0), v.detalhe, Enum.Material.Metal, { prisma = true, reflexo = 0.2 })
	local cabo = k.cil("Cabo", 1.1, 0.34, CF(-0.72, -0.02, 0), v.cabo, Enum.Material.SmoothPlastic)
	k.cil("Virola", 0.08, 0.38, CF(-1.3, -0.02, 0), claro(v.detalhe, 0.2), Enum.Material.Metal, { prisma = true })
	k.bola("Ponta", 0.34, CF(-1.38, -0.02, 0), v.cabo, Enum.Material.SmoothPlastic)
	for _, x in { -0.45, -0.95 } do
		k.cil("Friso", 0.03, 0.36, CF(x, -0.02, 0), claro(v.detalhe, 0.2), Enum.Material.Metal)
	end
	return cabo
end

FACAS.faca_navalha = function(k, v, mat)
	lamina(k, { P(0, 0.12), P(0.8, 0.13), P(1.55, 0.14) }, { P(0, -0.24), P(0.8, -0.27), P(1.55, -0.3) },
		{ cor = v.lamina, material = mat, esp = 0.06, chanfro = 0.45 })
	k.bloco("Ponta", V3(0.06, 0.44, 0.065), CF(1.55, -0.08, 0), escuro(v.lamina, 0.1), mat, { prisma = true })
	k.bloco("Espiga", V3(0.42, 0.11, 0.06), CF(-0.2, 0.05, 0) * CFrame.Angles(0, 0, R(-8)), escuro(v.lamina, 0.15), Enum.Material.Metal)
	k.bloco("Dedo", V3(0.16, 0.06, 0.06), CF(-0.32, 0.12, 0), escuro(v.lamina, 0.15), Enum.Material.Metal)
	-- Cabo aberto (as duas talas de marfim), dobrado para baixo no pino.
	local pivo = CF(-0.42, 0.02, 0) * CFrame.Angles(0, 0, R(18))
	local cabo = k.bloco("Cabo", V3(1.7, 0.3, 0.05), pivo * CF(-0.85, 0, 0), escuro(v.cabo, 0.1), Enum.Material.SmoothPlastic)
	for _, z in { -0.05, 0.05 } do
		k.bloco("Tala", V3(1.7, 0.3, 0.05), pivo * CF(-0.85, 0, z), v.cabo, Enum.Material.SmoothPlastic, { reflexo = 0.1 })
		k.cil("TalaPonta", 0.05, 0.3, pivo * CF(-1.7, 0, z) * CFrame.Angles(0, R(90), 0), v.cabo, Enum.Material.SmoothPlastic)
	end
	for _, x in { 0, -1.68 } do
		k.disco("Pino", 0.17, 0.08, pivo * CF(x, 0, 0), v.detalhe, Enum.Material.Metal, { prisma = true })
	end
	k.bloco("Espacador", V3(0.18, 0.26, 0.05), pivo * CF(-1.6, 0, 0), v.detalhe, Enum.Material.Metal, { prisma = true })
	return cabo
end

FACAS.faca_jardim = function(k, v, mat)
	-- Lâmina de cima (curva, fio para baixo) e mandíbula de baixo, cruzando no pino.
	lamina(k, { P(0, 0.14), P(0.5, 0.24), P(1.0, 0.22), P(1.35, 0.1), P(1.55, -0.08) },
		{ P(0, -0.05), P(0.5, 0.03), P(1.0, 0.04), P(1.35, -0.02), P(1.55, -0.08) }, { cor = v.lamina, material = mat, esp = 0.07 })
	k.fita("Mandibula", { P(0, -0.05), P(0.5, -0.06), P(0.95, -0.05), P(1.15, -0.02) }, { P(0, -0.3), P(0.5, -0.3), P(0.95, -0.2), P(1.15, -0.02) }, 0.11,
		-0.06, escuro(v.lamina, 0.25), Enum.Material.Metal, { prisma = true })
	k.disco("Pino", 0.3, 0.2, CF(0, -0.05, 0), v.detalhe, Enum.Material.Metal, { prisma = true })
	k.disco("Porca", 0.06, 0.26, CF(0, -0.05, 0.15), claro(v.detalhe, 0.2), Enum.Material.Metal, { prisma = true })
	-- Cabos abrindo para trás.
	local cima = CF(-0.05, 0.02, 0) * CFrame.Angles(0, 0, R(-169))
	local baixo = CF(-0.05, -0.12, -0.06) * CFrame.Angles(0, 0, R(166))
	k.bloco("Haste", V3(0.5, 0.12, 0.08), cima * CF(0.25, 0, 0), escuro(v.lamina, 0.2), Enum.Material.Metal)
	k.bloco("Haste", V3(0.5, 0.12, 0.1), baixo * CF(0.25, 0, 0), escuro(v.lamina, 0.2), Enum.Material.Metal)
	local cabo = k.bloco("Cabo", V3(1.1, 0.22, 0.2), cima * CF(1.0, 0, 0), v.cabo, Enum.Material.SmoothPlastic)
	k.bloco("Empunhadura", V3(1.1, 0.24, 0.22), baixo * CF(1.0, 0, 0), v.cabo, Enum.Material.SmoothPlastic)
	for _, base in { cima, baixo } do
		k.bola("Ponteira", 0.26, base * CF(1.58, 0, 0), escuro(v.cabo, 0.25), Enum.Material.SmoothPlastic)
		for i = 0, 3 do
			k.bloco("Sulco", V3(0.03, 0.25, 0.23), base * CF(0.6 + i * 0.25, 0, 0), escuro(v.cabo, 0.35), Enum.Material.SmoothPlastic)
		end
	end
	-- Mola em V e a trava.
	k.bloco("Mola", V3(0.4, 0.04, 0.05), CF(-0.35, -0.02, 0) * CFrame.Angles(0, 0, R(14)), v.detalhe, Enum.Material.Metal, { prisma = true })
	k.bloco("Mola", V3(0.4, 0.04, 0.05), CF(-0.35, -0.12, 0) * CFrame.Angles(0, 0, R(-14)), v.detalhe, Enum.Material.Metal, { prisma = true })
	k.bloco("Trava", V3(0.12, 0.2, 0.06), CF(-0.62, -0.06, 0.12), claro(v.detalhe, 0.2), Enum.Material.Metal, { prisma = true })
	return cabo
end

FACAS.faca_prata = function(k, v, mat)
	laminaDupla(k, { P(0, 0), P(1.3, 0), P(2.25, 0) }, { P(0, 0.26), P(1.3, 0.2), P(2.25, 0) }, { P(0, -0.26), P(1.3, -0.2), P(2.25, 0) },
		{ cor = v.lamina, material = mat, esp = 0.08, brilho = v.brilho })
	if v.brilho then
		k.bloco("Runa", V3(1.25, 0.04, 0.1), CF(0.7, 0, 0), v.brilho, Enum.Material.Neon, { prisma = true })
	end
	k.bloco("Guarda", V3(0.16, 0.98, 0.2), CF(-0.06, 0, 0), v.detalhe, Enum.Material.Metal, { prisma = true, reflexo = 0.2 })
	for _, lado in { -1, 1 } do
		k.bloco("Volta", V3(0.22, 0.09, 0.16), CF(0.06, lado * 0.5, 0) * CFrame.Angles(0, 0, R(lado * 35)), v.detalhe, Enum.Material.Metal, { prisma = true })
		k.bola("Esfera", 0.16, CF(0.17, lado * 0.56, 0), claro(v.detalhe, 0.25), Enum.Material.Metal, { prisma = true })
	end
	k.bola("Joia", 0.2, CF(-0.04, 0, 0), v.brilho or v.detalhe, Enum.Material.Glass, { prisma = true })
	k.bloco("Escudete", V3(0.2, 0.3, 0.24), CF(-0.08, 0, 0) * CFrame.Angles(R(45), 0, 0), escuro(v.detalhe, 0.2), Enum.Material.Metal, { prisma = true })
	local cabo = caboEnrolado(k, -0.14, -1.06, 0.24, v.cabo, claro(v.lamina, 0.2), 9)
	k.cil("Virola", 0.07, 0.3, CF(-1.1, 0, 0), v.detalhe, Enum.Material.Metal, { prisma = true })
	k.bola("Pomo", 0.3, CF(-1.26, 0, 0), v.brilho or v.detalhe, Enum.Material.Glass, { prisma = true })
	for i = 0, 3 do
		k.bloco("Garra", V3(0.2, 0.04, 0.04), CF(-1.22, 0, 0) * CFrame.Angles(R(i * 90 + 45), 0, 0) * CF(0, 0.14, 0), v.detalhe, Enum.Material.Metal,
			{ prisma = true })
	end
	return cabo
end

FACAS.faca_corvo = function(k, v, mat)
	lamina(k, { P(0, 0.17), P(0.55, 0.28), P(1.1, 0.24), P(1.55, 0.04), P(1.85, -0.36) },
		{ P(0, -0.16), P(0.55, -0.06), P(1.05, -0.06), P(1.45, -0.2), P(1.85, -0.36) },
		{ cor = v.lamina, material = mat, esp = 0.08, corFio = claro(v.detalhe, 0.25), chanfro = 0.4, sulco = { 1, 3 } })
	-- Guarda de penas.
	for i, ang in { 20, 45, 70 } do
		for _, lado in { -1, 1 } do
			k.cunha("Pena", V3(0.06, 0.08, 0.34 + i * 0.04), CF(-0.05, lado * 0.15, 0) * CFrame.Angles(0, 0, R(lado * ang))
				* CFrame.Angles(R(lado > 0 and -90 or 90), 0, 0) * CF(0, 0, 0.12), escuro(v.detalhe, 0.25 + i * 0.1), Enum.Material.Metal, { prisma = true })
		end
	end
	k.bloco("Guarda", V3(0.14, 0.42, 0.18), CF(-0.05, 0, 0), escuro(v.detalhe, 0.3), Enum.Material.Metal, { prisma = true })
	-- Cabo curvo para baixo terminando na argola.
	local c1 = CF(-0.12, -0.02, 0) * CFrame.Angles(0, 0, R(8)) * CF(-0.4, 0, 0)
	local cabo = k.bloco("Cabo", V3(0.8, 0.3, 0.2), c1, v.cabo, Enum.Material.SmoothPlastic)
	local c2 = c1 * CF(-0.4, 0, 0) * CFrame.Angles(0, 0, R(18)) * CF(-0.25, 0, 0)
	k.bloco("CaboFim", V3(0.5, 0.28, 0.19), c2, v.cabo, Enum.Material.SmoothPlastic)
	for i = 0, 4 do
		k.bloco("Corda", V3(0.03, 0.32, 0.22), c1 * CF(-0.32 + i * 0.16, 0, 0) * CFrame.Angles(0, 0, R(20)), escuro(v.detalhe, 0.4), Enum.Material.Fabric)
	end
	k.anel("Argola", c2 * CF(-0.42, 0, 0), 0.2, 0.07, 10, escuro(v.detalhe, 0.15), Enum.Material.Metal, { prisma = true })
	k.bola("Olho", 0.07, CF(-0.06, 0.12, 0.1), v.brilho or claro(v.detalhe, 0.4), Enum.Material.Neon, { prisma = true })
	return cabo
end

FACAS.faca_rubi = function(k, v, mat)
	-- Lâmina ondulada (kris): a linha do meio vai e volta.
	local espinha, fio, meio = {}, {}, {}
	local n = 7
	for i = 0, n do
		local t = i / n
		local x = t * 2.35
		local onda = if i == n then 0 else math.sin(i * math.pi / 1.5) * 0.07
		local larg = 0.27 * (1 - t) ^ 0.8
		meio[i + 1] = P(x, onda)
		espinha[i + 1] = P(x, onda + larg)
		fio[i + 1] = P(x, onda - larg)
	end
	laminaDupla(k, meio, espinha, fio, { cor = v.lamina, material = mat, esp = 0.08, brilho = v.brilho, transp = 0.05 })
	-- Guarda assimétrica de latão.
	k.bloco("Guarda", V3(0.16, 0.5, 0.2), CF(-0.07, 0.03, 0), v.detalhe, Enum.Material.Metal, { prisma = true, reflexo = 0.2 })
	k.cunha("GuardaBico", V3(0.2, 0.36, 0.3), CF(-0.03, -0.38, 0) * CFrame.Angles(0, R(90), R(180)), v.detalhe, Enum.Material.Metal, { prisma = true })
	k.bola("Gema", 0.16, CF(0.02, 0.12, 0.1), claro(v.lamina, 0.2), Enum.Material.Glass, { prisma = true })
	-- Cabo curvo ("pistola") com anéis de latão.
	local c1 = CF(-0.15, 0, 0) * CFrame.Angles(0, 0, R(6)) * CF(-0.42, 0, 0)
	local cabo = k.bloco("Cabo", V3(0.84, 0.28, 0.22), c1, v.cabo, Enum.Material.SmoothPlastic)
	local c2 = c1 * CF(-0.42, 0, 0) * CFrame.Angles(0, 0, R(24)) * CF(-0.18, 0, 0)
	k.bloco("Curva", V3(0.36, 0.3, 0.22), c2, v.cabo, Enum.Material.SmoothPlastic)
	for i = 0, 2 do
		k.bloco("Anel", V3(0.05, 0.32, 0.25), c1 * CF(-0.3 + i * 0.3, 0, 0), v.detalhe, Enum.Material.Metal, { prisma = true })
	end
	k.cil("Taca", 0.14, 0.3, c2 * CF(-0.2, 0, 0), v.detalhe, Enum.Material.Metal, { prisma = true })
	k.bola("Rubi", 0.34, c2 * CF(-0.36, 0, 0), v.lamina, Enum.Material.Glass, { prisma = true, reflexo = 0.2 })
	return cabo
end

FACAS.faca_ametista = function(k, v, mat)
	-- Lâmina de cristal facetado: faixas de cima e de baixo com tons trocados e uma aresta clara.
	local meio = { P(0, 0), P(0.7, 0.02), P(1.5, 0.01), P(2.35, 0) }
	local cima = { P(0, 0.24), P(0.7, 0.3), P(1.5, 0.2), P(2.35, 0) }
	local baixo = { P(0, -0.24), P(0.7, -0.26), P(1.5, -0.18), P(2.35, 0) }
	k.fita("Faceta", meio, cima, 0.1, 0, claro(v.lamina, 0.15), mat, { prisma = true, transp = 0.08, reflexo = 0.2 })
	k.fita("Faceta", meio, baixo, 0.1, 0, escuro(v.lamina, 0.15), mat, { prisma = true, transp = 0.08, reflexo = 0.2 })
	for i = 1, 3 do
		k.tri("Brilho", V3(meio[i].X + 0.1, meio[i].Y + 0.02, 0.06), V3(meio[i + 1].X - 0.1, meio[i + 1].Y + 0.02, 0.06),
			V3((meio[i].X + meio[i + 1].X) / 2, (cima[i].Y + cima[i + 1].Y) / 2 - 0.05, 0.06), 0.02, v.brilho or claro(v.lamina, 0.5), Enum.Material.Neon,
			{ prisma = true })
	end
	-- Guarda de cristais.
	for i, ang in { -55, -25, 0, 25, 55 } do
		local comp = 0.3 + (3 - math.abs(i - 3)) * 0.1
		k.bloco("Cristal", V3(0.12, comp, 0.12), CF(-0.05, 0, 0) * CFrame.Angles(0, 0, R(ang)) * CF(0, 0.16 + comp / 2, 0) * CFrame.Angles(0, R(45), 0),
			claro(v.detalhe, 0.1), Enum.Material.Glass, { prisma = true, transp = 0.1 })
		k.bloco("Cristal", V3(0.1, comp * 0.8, 0.1), CF(-0.05, 0, 0) * CFrame.Angles(0, 0, R(180 + ang)) * CF(0, 0.16 + comp * 0.4, 0)
			* CFrame.Angles(0, R(45), 0), v.detalhe, Enum.Material.Glass, { prisma = true, transp = 0.1 })
	end
	k.bloco("Guarda", V3(0.16, 0.36, 0.2), CF(-0.05, 0, 0), escuro(v.cabo, 0.1), Enum.Material.Metal)
	local cabo = caboEnrolado(k, -0.13, -1.0, 0.24, v.cabo, v.detalhe, 7)
	-- Pomo: ponta de cristal (pirâmide).
	local base = -1.04
	local cantos = { V3(base, 0.13, 0.13), V3(base, 0.13, -0.13), V3(base, -0.13, -0.13), V3(base, -0.13, 0.13) }
	local ponta = V3(base - 0.42, 0, 0)
	for i = 1, 4 do
		k.tri("Pomo", cantos[i], cantos[i % 4 + 1], ponta, 0.03, if i % 2 == 0 then v.lamina else claro(v.lamina, 0.25), mat, { prisma = true })
	end
	return cabo
end

FACAS.faca_lua = function(k, v, mat)
	-- Foice: lâmina em crescente que sai da frente do cabo, sobe e volta por cima (o fio é a curva de dentro).
	local espinha, fio = {}, {}
	local c, raio = P(0.25, 0.72), 0.78
	local n = 9
	for i = 0, n do
		local t = i / n
		local a = R(-95 + t * 255)
		local larg = if i == n then 0 else 0.32 * (1 - t) ^ 0.75 + 0.03
		local dir = P(math.cos(a), math.sin(a))
		espinha[i + 1] = c + dir * (raio + larg / 2)
		fio[i + 1] = c + dir * (raio - larg / 2)
	end
	lamina(k, espinha, fio, { cor = v.lamina, material = mat, esp = 0.08, corFio = claro(v.detalhe, 0.3), brilho = v.brilho, chanfro = 0.4 })
	-- Disco da lua no encaixe.
	k.disco("Lua", 0.12, 0.5, CF(0.2, -0.02, 0), v.detalhe, Enum.Material.Metal, { prisma = true, reflexo = 0.2 })
	k.disco("Sombra", 0.13, 0.4, CF(0.27, 0.04, 0.005), escuro(v.cabo, 0.2), Enum.Material.SmoothPlastic)
	-- Cabo comprido com anéis e o pomo de estrela.
	local cabo = caboEnrolado(k, 0.02, -1.25, 0.22, v.cabo, v.detalhe, 6)
	for i = 0, 1 do
		k.bloco("Estrela", V3(0.36, 0.07, 0.07), CF(-1.42, 0, 0) * CFrame.Angles(0, 0, R(45 + i * 90)), v.brilho or v.detalhe, Enum.Material.Neon,
			{ prisma = true })
	end
	k.bola("Nucleo", 0.14, CF(-1.42, 0, 0), claro(v.detalhe, 0.3), Enum.Material.Neon, { prisma = true })
	return cabo
end

FACAS.faca_ouro = function(k, v, mat)
	lamina(k, { P(0, 0.24), P(1.2, 0.26), P(2.0, 0.18), P(2.5, 0.0) }, { P(0, -0.24), P(1.2, -0.2), P(2.0, -0.12), P(2.5, 0.0) },
		{ cor = v.lamina, material = mat, esp = 0.08, sulco = { 1, 3 }, corSulco = escuro(v.lamina, 0.45), brilho = v.brilho })
	-- Guarda em cruz com volutas e o arco de mão (D) até o pomo.
	k.bloco("Guarda", V3(0.16, 0.82, 0.2), CF(-0.07, 0, 0), v.detalhe, Enum.Material.Metal, { prisma = true, reflexo = 0.2 })
	k.bola("Voluta", 0.18, CF(0.0, 0.43, 0), v.detalhe, Enum.Material.Metal, { prisma = true })
	k.bola("Rubi", 0.18, CF(-0.04, 0, 0.08), Color3.fromRGB(210, 30, 50), Enum.Material.Glass, { reflexo = 0.2 })
	local cabo = caboEnrolado(k, -0.15, -1.05, 0.24, v.cabo, v.detalhe, 8)
	local centro = CF(-0.6, -0.15, 0)
	for i = 0, 6 do
		local a = R(-8 - i * 27)
		k.bloco("Arco", V3(0.2, 0.07, 0.08), centro * CFrame.Angles(0, 0, a) * CF(0.46, 0, 0) * CFrame.Angles(0, 0, R(90)), v.detalhe, Enum.Material.Metal,
			{ prisma = true })
	end
	k.bola("Pomo", 0.32, CF(-1.2, 0, 0), v.detalhe, Enum.Material.Metal, { prisma = true, reflexo = 0.25 })
	for i = 0, 3 do
		k.bloco("Coroa", V3(0.04, 0.12, 0.04), CF(-1.36, 0, 0) * CFrame.Angles(R(i * 90), 0, 0) * CF(0, 0.1, 0) * CFrame.Angles(0, 0, R(-30)), v.detalhe,
			Enum.Material.Metal, { prisma = true })
	end
	return cabo
end

FACAS.faca_prisma = function(k, v, mat)
	-- Três placas de cristal flutuando sobre um núcleo de luz.
	local placas = {
		{ { P(0.05, 0.05), P(0.75, 0.08) }, { P(0.05, 0.27), P(0.75, 0.25) } },
		{ { P(0.85, 0.06), P(1.6, 0.07) }, { P(0.85, 0.24), P(1.6, 0.18) } },
		{ { P(1.7, 0.06), P(2.45, 0.0) }, { P(1.7, 0.16), P(2.45, 0.0) } },
	}
	for _, pl in placas do
		k.fita("Placa", pl[1], pl[2], 0.07, 0, v.lamina, mat, { prisma = true })
		local baixo = { P(pl[1][1].X, -pl[1][1].Y), P(pl[1][2].X, -pl[1][2].Y) }
		local fundo = { P(pl[2][1].X, -pl[2][1].Y), P(pl[2][2].X, -pl[2][2].Y) }
		k.fita("Placa", baixo, fundo, 0.07, 0, v.lamina, mat, { prisma = true })
	end
	k.cil("Nucleo", 2.3, 0.07, CF(1.2, 0, 0), BRANCO, Enum.Material.Neon, { prisma = true })
	k.anel("Aro", CF(-0.08, 0, 0) * CFrame.Angles(0, R(90), 0), 0.24, 0.06, 12, v.detalhe, Enum.Material.Neon, { prisma = true })
	local cabo = k.bloco("Cabo", V3(0.95, 0.24, 0.2), CF(-0.6, 0, 0), v.cabo, Enum.Material.SmoothPlastic)
	for i = 0, 3 do
		k.bloco("Linha", V3(0.05, 0.26, 0.22), CF(-0.25 - i * 0.22, 0, 0), v.detalhe, Enum.Material.Neon, { prisma = true })
	end
	k.bloco("Pomo", V3(0.24, 0.24, 0.24), CF(-1.18, 0, 0) * CFrame.Angles(R(45), 0, R(45)), v.detalhe, Enum.Material.Neon, { prisma = true })
	return cabo
end

-- =====================================================================================================================
-- Revólveres e pistolas
-- =====================================================================================================================
-- Revólver de tambor. op: cano (comprimento), bolso (cabo bico-de-pássaro), gravado, gemas, corona, vidro, longo.
local function revolver(k, v, mat, op)
	op = op or {}
	local metal = v.lamina
	local det = v.detalhe
	local L = op.cano or 1.3
	local corpo = if op.vidro then Enum.Material.Glass else mat
	local transp = if op.vidro then 0.25 else 0
	-- Tambor com estrias, câmaras e pino.
	local tambor = CF(0, 0.12, 0)
	k.cil("Tambor", 0.56, 0.56, tambor, escuro(metal, 0.08), corpo, { prisma = true, transp = transp, reflexo = 0.15 })
	for i = 0, 5 do
		k.bloco("Estria", V3(0.4, 0.07, 0.03), tambor * CFrame.Angles(R(30 + i * 60), 0, 0) * CF(0, 0.27, 0), escuro(metal, 0.45), Enum.Material.Metal)
		k.cil("Camara", 0.03, 0.11, tambor * CFrame.Angles(R(i * 60), 0, 0) * CF(0.28, 0.16, 0), PRETO, Enum.Material.SmoothPlastic)
	end
	k.cil("Pino", 0.06, 0.08, tambor * CF(0.3, 0, 0), claro(metal, 0.2), Enum.Material.Metal)
	if op.vidro then
		k.cil("Nevoa", 0.5, 0.36, tambor, claro(det, 0.3), Enum.Material.Neon, { prisma = true, transp = 0.4 })
	end
	-- Armação.
	k.bloco("Ponte", V3(0.66, 0.09, 0.22), CF(0.02, 0.44, 0), metal, corpo, { prisma = true, transp = transp })
	k.bloco("Base", V3(0.66, 0.14, 0.24), CF(0.02, -0.2, 0), metal, corpo, { prisma = true, transp = transp })
	k.bloco("Escudo", V3(0.13, 0.64, 0.32), CF(-0.35, 0.12, 0), metal, corpo, { prisma = true, transp = transp })
	k.bloco("Frente", V3(0.16, 0.52, 0.24), CF(0.37, 0.13, 0), metal, corpo, { prisma = true, transp = transp })
	k.bloco("Massa", V3(0.3, 0.3, 0.26), CF(-0.3, -0.12, 0), metal, corpo, { prisma = true, transp = transp })
	-- Cano, nervura, mira, vareta do extrator, coroa e a boca escura.
	local x0 = 0.44
	local cano = k.cil("Cano", L, 0.2, CF(x0 + L / 2, 0.3, 0), metal, corpo, { prisma = true, transp = transp, reflexo = 0.2 })
	k.bloco("Nervura", V3(L, 0.06, 0.08), CF(x0 + L / 2, 0.41, 0), escuro(metal, 0.1), corpo, { prisma = true, transp = transp })
	k.cunha("Mira", V3(0.04, 0.1, 0.12), CF(x0 + L - 0.1, 0.48, 0) * CFrame.Angles(0, math.pi, 0), escuro(metal, 0.2), Enum.Material.Metal)
	if L > 0.7 then
		k.cil("Extrator", L * 0.72, 0.11, CF(x0 + L * 0.36, 0.15, 0), escuro(metal, 0.12), corpo, { prisma = true, transp = transp })
		k.cil("Vareta", 0.06, 0.13, CF(x0 + L * 0.72, 0.15, 0), claro(metal, 0.15), Enum.Material.Metal)
	end
	k.cil("Coroa", 0.05, 0.23, CF(x0 + L - 0.025, 0.3, 0), claro(metal, 0.1), Enum.Material.Metal, { prisma = true })
	k.cil("Alma", 0.03, 0.09, CF(x0 + L + 0.005, 0.3, 0), PRETO, Enum.Material.SmoothPlastic)
	k.bloco("Boca", V3(0.05, 0.05, 0.05), CF(x0 + L + 0.06, 0.3, 0), PRETO, Enum.Material.SmoothPlastic, { transp = 1 })
	-- Cão, mira traseira, trava do tambor e parafusos.
	local cao = CF(-0.4, 0.46, 0) * CFrame.Angles(0, 0, R(28))
	k.bloco("Cao", V3(0.1, 0.3, 0.09), cao, escuro(metal, 0.15), Enum.Material.Metal)
	k.bloco("Espora", V3(0.2, 0.06, 0.12), cao * CF(-0.06, 0.14, 0) * CFrame.Angles(0, 0, R(-20)), escuro(metal, 0.15), Enum.Material.Metal)
	for _, z in { -0.05, 0.05 } do
		k.bloco("Entalhe", V3(0.08, 0.05, 0.04), CF(-0.25, 0.5, z), escuro(metal, 0.3), Enum.Material.Metal)
	end
	k.bloco("Trava", V3(0.12, 0.06, 0.05), CF(-0.26, 0.18, 0.15), claro(metal, 0.2), Enum.Material.Metal, { prisma = true })
	for _, p in { P(-0.2, -0.12), P(0.26, -0.13), P(-0.3, 0.3) } do
		k.disco("Parafuso", 0.27, 0.06, CF(p.X, p.Y, 0), claro(det, 0.1), Enum.Material.Metal, { prisma = true })
	end
	-- Guarda-mato e gatilho.
	k.bloco("GuardaMato", V3(0.4, 0.05, 0.09), CF(-0.08, -0.52, 0), det, Enum.Material.Metal, { prisma = true })
	k.bloco("GuardaMato", V3(0.05, 0.3, 0.09), CF(0.13, -0.38, 0) * CFrame.Angles(0, 0, R(-12)), det, Enum.Material.Metal, { prisma = true })
	k.bloco("GuardaMato", V3(0.05, 0.2, 0.09), CF(-0.3, -0.43, 0) * CFrame.Angles(0, 0, R(25)), det, Enum.Material.Metal, { prisma = true })
	k.bloco("Gatilho", V3(0.05, 0.16, 0.06), CF(-0.06, -0.33, 0) * CFrame.Angles(0, 0, R(12)), escuro(metal, 0.2), Enum.Material.Metal)
	k.bloco("Gatilho", V3(0.05, 0.1, 0.06), CF(-0.09, -0.43, 0) * CFrame.Angles(0, 0, R(34)), escuro(metal, 0.2), Enum.Material.Metal)
	-- Cabo com talas, trama, medalhão, costas de metal e a soleira.
	local cabo
	if op.bolso then
		local c1 = CF(-0.5, -0.3, 0) * CFrame.Angles(0, 0, R(-35))
		cabo = k.bloco("Cabo", V3(0.34, 0.55, 0.28), c1 * CF(0, -0.15, 0), v.cabo, Enum.Material.SmoothPlastic, { reflexo = 0.08 })
		local c2 = c1 * CF(0, -0.42, 0) * CFrame.Angles(0, 0, R(-35))
		k.bloco("Bico", V3(0.3, 0.3, 0.27), c2 * CF(-0.02, -0.06, 0), v.cabo, Enum.Material.SmoothPlastic)
		k.disco("Bico", 0.27, 0.3, c2 * CF(-0.02, -0.2, 0), v.cabo, Enum.Material.SmoothPlastic)
		k.bloco("Costas", V3(0.05, 0.62, 0.2), c1 * CF(-0.18, -0.15, 0), det, Enum.Material.Metal, { prisma = true })
		k.disco("Medalhao", 0.3, 0.1, c1 * CF(0, -0.15, 0), det, Enum.Material.Metal, { prisma = true })
	else
		local c1 = CF(-0.6, -0.62, 0) * CFrame.Angles(0, 0, R(-22))
		cabo = k.bloco("Cabo", V3(0.36, 0.86, 0.28), c1, v.cabo, Enum.Material.Wood)
		k.bloco("Costas", V3(0.06, 0.88, 0.2), c1 * CF(-0.2, 0.02, 0), det, Enum.Material.Metal, { prisma = true })
		k.bloco("Frente", V3(0.05, 0.7, 0.2), c1 * CF(0.19, 0.08, 0), escuro(metal, 0.1), Enum.Material.Metal)
		k.bloco("Soleira", V3(0.44, 0.08, 0.3), c1 * CF(-0.02, -0.46, 0), det, Enum.Material.Metal, { prisma = true })
		k.disco("Argola", 0.06, 0.12, c1 * CF(-0.06, -0.53, 0) * CFrame.Angles(R(90), 0, 0), det, Enum.Material.Metal)
		for _, z in { -0.143, 0.143 } do
			for i = 0, 3 do
				for _, a in { 32, -32 } do
					k.bloco("Trama", V3(0.02, 0.42, 0.01), c1 * CF(-0.05 + (i - 1.5) * 0.07, -0.15, z) * CFrame.Angles(0, 0, R(a)), escuro(v.cabo, 0.4),
						Enum.Material.Wood)
				end
			end
			k.disco("Medalhao", 0.02, 0.13, c1 * CF(0, 0.2, z), det, Enum.Material.Metal, { prisma = true })
		end
	end
	-- Enfeites: gravação de luz, gemas, corona do eclipse.
	if op.gravado and v.brilho then
		for _, z in { -0.105, 0.105 } do
			k.bloco("Gravura", V3(L * 0.8, 0.025, 0.01), CF(x0 + L * 0.45, 0.3, z), v.brilho, Enum.Material.Neon, { prisma = true })
			k.bloco("Gravura", V3(0.5, 0.025, 0.01), CF(0.02, -0.2, z + (z > 0 and 0.01 or -0.01)), v.brilho, Enum.Material.Neon, { prisma = true })
		end
		for i = 0, 5 do
			k.bloco("Gravura", V3(0.36, 0.02, 0.015), tambor * CFrame.Angles(R(i * 60), 0, 0) * CF(0, 0.285, 0), v.brilho, Enum.Material.Neon, { prisma = true })
		end
	end
	if op.gemas then
		for _, z in { -0.15, 0.15 } do
			k.bola("Gema", 0.11, CF(-0.62, -0.5, z), op.gemas, Enum.Material.Glass, { prisma = true, reflexo = 0.2 })
		end
		k.bola("Gema", 0.1, CF(0.37, 0.13, 0.13), op.gemas, Enum.Material.Glass, { prisma = true })
	end
	if op.corona then
		-- Halo de eclipse em volta do tambor, de frente para quem olha de lado (e o mesmo do outro lado).
		for _, z in { -0.17, 0.17 } do
			k.anel("Corona", tambor * CF(0, 0, z), 0.42, 0.045, 16, op.corona, Enum.Material.Neon, { prisma = true })
			for i = 0, 7 do
				k.bloco("Raio", V3(0.03, 0.12, 0.03), tambor * CF(0, 0, z) * CFrame.Angles(0, 0, R(i * 45 + 22)) * CF(0, 0.52, 0), op.corona, Enum.Material.Neon,
					{ prisma = true })
			end
		end
	end
	return cabo, cano
end

-- Pistola antiga de um tiro (pederneira ou espoleta), coronha de madeira inteira, vareta e guarnições de latão.
local function pistolaAntiga(k, v, mat, op)
	op = op or {}
	local L = op.cano or 1.6
	local metal, det, madeira = v.lamina, v.detalhe, v.cabo
	local y = 0.22
	-- Cano oitavado (dois quadrados girados).
	local cano = k.bloco("Cano", V3(L, 0.18, 0.18), CF(0.25 + L / 2, y, 0), metal, mat, { prisma = true, reflexo = 0.15 })
	k.bloco("Oitavado", V3(L, 0.18, 0.18), CF(0.25 + L / 2, y, 0) * CFrame.Angles(R(45), 0, 0), escuro(metal, 0.08), mat, { prisma = true })
	if op.boca then
		-- Bacamarte: boca em sino.
		for i, d in { 0.24, 0.3, 0.38, 0.46 } do
			k.cil("Sino", 0.12, d, CF(0.25 + L - 0.32 + i * 0.1, y, 0), escuro(metal, i * 0.03), mat, { prisma = true, reflexo = 0.2 })
		end
		k.cil("Alma", 0.03, 0.34, CF(0.25 + L + 0.15, y, 0), PRETO, Enum.Material.SmoothPlastic)
		k.bloco("Boca", V3(0.05, 0.05, 0.05), CF(0.25 + L + 0.22, y, 0), PRETO, Enum.Material.SmoothPlastic, { transp = 1 })
	else
		k.cil("Coroa", 0.06, 0.22, CF(0.25 + L - 0.03, y, 0), claro(metal, 0.1), Enum.Material.Metal, { prisma = true })
		k.cil("Alma", 0.03, 0.08, CF(0.25 + L + 0.005, y, 0), PRETO, Enum.Material.SmoothPlastic)
		k.bloco("Boca", V3(0.05, 0.05, 0.05), CF(0.25 + L + 0.06, y, 0), PRETO, Enum.Material.SmoothPlastic, { transp = 1 })
		k.cunha("Mira", V3(0.03, 0.06, 0.1), CF(0.25 + L - 0.12, y + 0.12, 0) * CFrame.Angles(0, math.pi, 0), claro(det, 0.1), Enum.Material.Metal)
	end
	for _, x in { 0.6, 0.25 + L * 0.65 } do
		k.cil("Bracadeira", 0.06, 0.25, CF(x, y - 0.04, 0), det, Enum.Material.Metal, { prisma = true })
	end
	-- Coronha inteira sob o cano, ponteira de latão, vareta.
	local frente = 0.25 + L * (if op.boca then 0.62 else 0.82)
	k.bloco("Coronha", V3(frente + 0.15, 0.16, 0.2), CF((frente - 0.15) / 2, y - 0.15, 0), madeira, Enum.Material.Wood)
	k.bloco("Ponteira", V3(0.08, 0.17, 0.21), CF(frente, y - 0.15, 0), det, Enum.Material.Metal, { prisma = true })
	k.cil("Vareta", frente - 0.2, 0.05, CF(frente / 2 + 0.05, y - 0.26, 0), escuro(madeira, 0.2), Enum.Material.Wood)
	k.cil("VaretaPonta", 0.08, 0.07, CF(frente + 0.02, y - 0.26, 0), det, Enum.Material.Metal, { prisma = true })
	-- Fecho na face de mostrar (+Z).
	k.bloco("Fecho", V3(0.62, 0.22, 0.04), CF(-0.05, y - 0.05, 0.12), escuro(metal, 0.05), Enum.Material.Metal, { prisma = true })
	k.disco("Parafuso", 0.05, 0.06, CF(-0.25, y - 0.08, 0.15), claro(det, 0.2), Enum.Material.Metal)
	if op.pederneira then
		local cao = CF(-0.18, y + 0.1, 0.15) * CFrame.Angles(0, 0, R(-25))
		k.bloco("Cao", V3(0.08, 0.32, 0.06), cao, escuro(metal, 0.1), Enum.Material.Metal)
		k.bloco("Mandibula", V3(0.16, 0.05, 0.07), cao * CF(0.05, 0.12, 0), escuro(metal, 0.1), Enum.Material.Metal)
		k.bloco("Pedra", V3(0.08, 0.06, 0.08), cao * CF(0.1, 0.17, 0), Color3.fromRGB(60, 56, 52), Enum.Material.Slate)
		k.bloco("Bateria", V3(0.06, 0.26, 0.08), CF(0.12, y + 0.14, 0.15) * CFrame.Angles(0, 0, R(-12)), metal, Enum.Material.Metal, { prisma = true })
		k.bloco("Cacoleta", V3(0.16, 0.06, 0.09), CF(0.12, y + 0.02, 0.16), det, Enum.Material.Metal, { prisma = true })
		k.bloco("Mola", V3(0.22, 0.04, 0.03), CF(0.18, y - 0.12, 0.15) * CFrame.Angles(0, 0, R(8)), claro(metal, 0.15), Enum.Material.Metal)
	else
		local cao = CF(-0.2, y + 0.12, 0.13) * CFrame.Angles(0, 0, R(-30))
		k.bloco("Cao", V3(0.08, 0.3, 0.06), cao, escuro(metal, 0.1), Enum.Material.Metal)
		k.bloco("Espora", V3(0.16, 0.05, 0.08), cao * CF(-0.05, 0.14, 0), escuro(metal, 0.1), Enum.Material.Metal)
		k.cil("Chamine", 0.1, 0.06, CF(-0.04, y + 0.1, 0.1) * CFrame.Angles(0, 0, R(90)), claro(metal, 0.2), Enum.Material.Metal)
	end
	-- Guarda-mato e gatilho de latão.
	k.bloco("GuardaMato", V3(0.5, 0.05, 0.08), CF(-0.12, y - 0.45, 0), det, Enum.Material.Metal, { prisma = true })
	k.bloco("GuardaMato", V3(0.05, 0.24, 0.08), CF(0.12, y - 0.34, 0) * CFrame.Angles(0, 0, R(-20)), det, Enum.Material.Metal, { prisma = true })
	k.bloco("GuardaMato", V3(0.3, 0.05, 0.08), CF(-0.46, y - 0.38, 0) * CFrame.Angles(0, 0, R(25)), det, Enum.Material.Metal, { prisma = true })
	k.bloco("Gatilho", V3(0.05, 0.18, 0.05), CF(-0.08, y - 0.32, 0) * CFrame.Angles(0, 0, R(15)), det, Enum.Material.Metal, { prisma = true })
	-- Empunhadura curva com a soleira (pomo) de latão.
	local c1 = CF(-0.38, y - 0.15, 0) * CFrame.Angles(0, 0, R(28)) * CF(-0.3, 0, 0)
	local cabo = k.bloco("Cabo", V3(0.62, 0.3, 0.24), c1, madeira, Enum.Material.Wood)
	local c2 = c1 * CF(-0.3, 0, 0) * CFrame.Angles(0, 0, R(38)) * CF(-0.24, 0, 0)
	k.bloco("Curva", V3(0.5, 0.33, 0.25), c2, madeira, Enum.Material.Wood)
	k.bloco("Pomo", V3(0.12, 0.4, 0.28), c2 * CF(-0.28, 0, 0), det, Enum.Material.Metal, { prisma = true, reflexo = 0.2 })
	k.bola("PomoBola", 0.2, c2 * CF(-0.34, -0.08, 0), det, Enum.Material.Metal, { prisma = true })
	for _, z in { -0.13, 0.13 } do
		k.bloco("Escudete", V3(0.14, 0.09, 0.01), c1 * CF(0.05, 0.05, z), det, Enum.Material.Metal, { prisma = true })
	end
	if op.argola then
		k.anel("Argola", c2 * CF(-0.42, -0.12, 0) * CFrame.Angles(R(90), 0, 0), 0.09, 0.03, 8, det, Enum.Material.Metal, { prisma = true })
	end
	return cabo, cano
end

-- Pistola a vapor (violeta): corpo redondo, aletas, bobinas de cobre, câmara de luz, manômetro e tubos.
local function pistolaVapor(k, v, mat)
	local metal, det = v.lamina, v.detalhe
	local brilho = v.brilho or det
	k.cil("Corpo", 0.85, 0.5, CF(0.05, 0.2, 0), metal, mat, { prisma = true, reflexo = 0.2 })
	k.cil("Janela", 0.5, 0.52, CF(0.05, 0.2, 0), claro(brilho, 0.2), Enum.Material.Glass, { prisma = true, transp = 0.55 })
	k.cil("Camara", 0.48, 0.3, CF(0.05, 0.2, 0), brilho, Enum.Material.Neon, { prisma = true })
	for _, x in { -0.31, 0.41 } do
		k.cil("Aro", 0.08, 0.56, CF(x, 0.2, 0), det, Enum.Material.Metal, { prisma = true })
	end
	local L = 0.95
	local cano = k.cil("Cano", L, 0.2, CF(0.47 + L / 2, 0.24, 0), escuro(metal, 0.1), Enum.Material.Metal, { prisma = true })
	for i = 0, 2 do
		k.cil("Aleta", 0.04, 0.36, CF(0.62 + i * 0.12, 0.24, 0), claro(metal, 0.1), Enum.Material.Metal, { prisma = true })
	end
	for i = 0, 4 do
		k.cil("Bobina", 0.05, 0.27, CF(1.0 + i * 0.07, 0.24, 0), Color3.fromRGB(196, 110, 60), Enum.Material.Metal)
	end
	k.cil("Coroa", 0.08, 0.26, CF(0.47 + L - 0.04, 0.24, 0), det, Enum.Material.Metal, { prisma = true })
	k.cil("Alma", 0.03, 0.09, CF(0.47 + L + 0.005, 0.24, 0), brilho, Enum.Material.Neon, { prisma = true })
	k.bloco("Boca", V3(0.05, 0.05, 0.05), CF(0.47 + L + 0.06, 0.24, 0), PRETO, Enum.Material.SmoothPlastic, { transp = 1 })
	-- Manômetro em cima.
	local man = CF(-0.12, 0.55, 0)
	k.cil("Manometro", 0.14, 0.26, man * CFrame.Angles(0, R(90), 0), det, Enum.Material.Metal, { prisma = true })
	k.cil("Visor", 0.02, 0.2, man * CF(0, 0, 0.075) * CFrame.Angles(0, R(90), 0), Color3.fromRGB(240, 232, 210), Enum.Material.SmoothPlastic)
	k.bloco("Ponteiro", V3(0.02, 0.09, 0.01), man * CF(0.02, 0.02, 0.09) * CFrame.Angles(0, 0, R(-40)), PRETO, Enum.Material.SmoothPlastic)
	k.cil("Pescoco", 0.1, 0.08, man * CF(0, -0.1, 0) * CFrame.Angles(0, 0, R(90)), det, Enum.Material.Metal)
	-- Tubos de cobre até o cabo.
	k.cil("Tubo", 0.6, 0.06, CF(-0.2, -0.05, 0.16) * CFrame.Angles(0, 0, R(-60)), Color3.fromRGB(196, 110, 60), Enum.Material.Metal)
	k.cil("Tubo", 0.45, 0.06, CF(0.1, -0.1, -0.16) * CFrame.Angles(0, 0, R(-80)), Color3.fromRGB(196, 110, 60), Enum.Material.Metal)
	-- Alavanca (cão) e gatilho.
	k.bloco("Alavanca", V3(0.08, 0.3, 0.08), CF(-0.42, 0.42, 0) * CFrame.Angles(0, 0, R(30)), escuro(metal, 0.2), Enum.Material.Metal)
	k.bola("AlavancaBola", 0.12, CF(-0.5, 0.56, 0), det, Enum.Material.Metal, { prisma = true })
	k.bloco("GuardaMato", V3(0.42, 0.05, 0.09), CF(-0.1, -0.42, 0), det, Enum.Material.Metal, { prisma = true })
	k.bloco("GuardaMato", V3(0.05, 0.36, 0.09), CF(0.12, -0.26, 0) * CFrame.Angles(0, 0, R(-10)), det, Enum.Material.Metal, { prisma = true })
	k.bloco("Gatilho", V3(0.05, 0.18, 0.06), CF(-0.05, -0.24, 0) * CFrame.Angles(0, 0, R(14)), escuro(metal, 0.2), Enum.Material.Metal)
	-- Cabo com rebites.
	local c1 = CF(-0.5, -0.45, 0) * CFrame.Angles(0, 0, R(-18))
	local cabo = k.bloco("Cabo", V3(0.38, 0.9, 0.28), c1, v.cabo, Enum.Material.Wood)
	k.bloco("Soleira", V3(0.44, 0.1, 0.3), c1 * CF(0, -0.48, 0), det, Enum.Material.Metal, { prisma = true })
	for _, z in { -0.15, 0.15 } do
		for _, yy in { 0.25, -0.05, -0.32 } do
			k.disco("Rebite", 0.02, 0.07, c1 * CF(0.08, yy, z), det, Enum.Material.Metal, { prisma = true })
		end
		k.bloco("Placa", V3(0.2, 0.5, 0.01), c1 * CF(-0.04, -0.02, z), escuro(det, 0.2), Enum.Material.Metal, { prisma = true })
	end
	return cabo, cano
end

local ARMAS = {}
ARMAS.revolver_servico = function(k, v, mat)
	return revolver(k, v, mat, { cano = 1.3 })
end
ARMAS.arma_bolso = function(k, v, mat)
	return revolver(k, v, mat, { cano = 0.55, bolso = true })
end
ARMAS.arma_guarda = function(k, v, mat)
	return pistolaAntiga(k, v, mat, { cano = 1.45, argola = true })
end
ARMAS.arma_duelo = function(k, v, mat)
	return pistolaAntiga(k, v, mat, { cano = 1.85, pederneira = true })
end
ARMAS.arma_latao = function(k, v, mat)
	return pistolaAntiga(k, v, mat, { cano = 1.35, pederneira = true, boca = true })
end
ARMAS.arma_gravado = function(k, v, mat)
	return revolver(k, v, mat, { cano = 1.55, gravado = true })
end
ARMAS.arma_neblina = function(k, v, mat)
	return revolver(k, v, mat, { cano = 1.3, vidro = true })
end
ARMAS.arma_rubi = function(k, v, mat)
	return revolver(k, v, mat, { cano = 1.35, gravado = true, gemas = Color3.fromRGB(220, 30, 60) })
end
ARMAS.arma_violeta = function(k, v, mat)
	return pistolaVapor(k, v, mat)
end
ARMAS.arma_ouro = function(k, v, mat)
	return revolver(k, v, mat, { cano = 1.7, gravado = true, gemas = Color3.fromRGB(200, 20, 40) })
end
ARMAS.arma_eclipse = function(k, v, mat)
	return revolver(k, v, mat, { cano = 1.4, gravado = true, corona = v.brilho })
end
ARMAS.arma_prisma = function(k, v, mat)
	return revolver(k, v, mat, { cano = 1.45, gravado = true, corona = v.brilho })
end

function Modelos.criar(item): Model
	local visual = item.visual
	local prisma = item.raridade == "prisma"
	local material = MATERIAIS[visual.material] or Enum.Material.Metal
	local modelo = Instance.new("Model")
	modelo.Name = item.id
	local centro = Instance.new("Part")
	centro.Name = "Centro"
	centro.Anchored = true
	centro.CanCollide = false
	centro.CanQuery = false
	centro.CanTouch = false
	centro.Transparency = 1
	centro.Size = V3(0.2, 0.2, 0.2)
	centro.CFrame = CFrame.new()
	centro.Parent = modelo
	modelo.PrimaryPart = centro
	local k = novoKit(modelo, prisma)
	if item.tipo == "faca" then
		local construtor = FACAS[item.id] or FACAS.faca_cozinha
		construtor(k, visual, material)
	else
		local construtor = ARMAS[item.id] or ARMAS.revolver_servico
		construtor(k, visual, material)
	end
	-- Centraliza pela caixa de todas as peças visíveis (a vitrine e a miniatura giram em volta da origem).
	local menor, maior = V3(math.huge, math.huge, math.huge), V3(-math.huge, -math.huge, -math.huge)
	for _, p in modelo:GetChildren() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			local cf, s = p.CFrame, p.Size / 2
			local meia = V3(
				math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z,
				math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z,
				math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z
			)
			menor = menor:Min(cf.Position - meia)
			maior = maior:Max(cf.Position + meia)
		end
	end
	if menor.X < math.huge then
		local meio = (menor + maior) / 2
		for _, p in modelo:GetChildren() do
			if p:IsA("BasePart") and p ~= centro then
				p.CFrame = p.CFrame - meio
			end
		end
	end
	modelo:SetAttribute("Raridade", item.raridade)
	return modelo
end

-- =====================================================================================================================
-- Bob Místico: o boneco de neve do desenho (arma especial dos ADMs). Olha para -Z (a frente de quem segura), centrado
-- na origem, uns 3,1 studs de altura (bola de baixo na cintura, chapéu na altura do rosto). As peças do nariz se
-- chamam "Nariz" (somem quando ele atira e crescem de novo) e "NarizPonta" marca de onde a cenoura sai.
-- =====================================================================================================================
local function modeloVazio(nome: string)
	local modelo = Instance.new("Model")
	modelo.Name = nome
	local centro = Instance.new("Part")
	centro.Name = "Centro"
	centro.Anchored = true
	centro.CanCollide = false
	centro.CanQuery = false
	centro.CanTouch = false
	centro.Transparency = 1
	centro.Size = V3(0.2, 0.2, 0.2)
	centro.CFrame = CFrame.new()
	centro.Parent = modelo
	modelo.PrimaryPart = centro
	return modelo, novoKit(modelo, false)
end

-- Cilindro entre dois pontos (o eixo do cilindro vai de a até b).
local function haste(k, nome, a: Vector3, b: Vector3, d: number, cor, material, op)
	local meio = (a + b) / 2
	return k.cil(nome, (b - a).Magnitude, d, CFrame.lookAt(meio, b) * CFrame.Angles(0, R(90), 0), cor, material, op)
end

function Modelos.boneco(): Model
	local modelo, k = modeloVazio("BobMistico")
	local NEVE = Color3.fromRGB(238, 242, 250)
	local PRETO_OLHO = Color3.fromRGB(26, 20, 22)
	local VERDE, VERDE_ESC = Color3.fromRGB(104, 152, 52), Color3.fromRGB(62, 100, 34)
	local LARANJA = Color3.fromRGB(238, 118, 34)
	local VERMELHO = Color3.fromRGB(196, 46, 42)
	local GALHO = Color3.fromRGB(104, 68, 42)
	local bolas = {
		{ nome = "Base", y = -0.78, r = 0.75 },
		{ nome = "Meio", y = -0.12, r = 0.57 },
		{ nome = "Cabeca", y = 0.42, r = 0.45 },
	}
	for _, b in bolas do
		k.bola(b.nome, b.r * 2, CF(0, b.y, 0), NEVE, Enum.Material.SmoothPlastic)
	end
	-- Ponto na superfície da frente de uma bola e a direção para fora.
	local function frente(b, x: number, y: number, fora: number?)
		local dy = y - b.y
		local z = -math.sqrt(math.max(b.r * b.r - x * x - dy * dy, 0.0001))
		local centro = V3(0, b.y, 0)
		local p = V3(x, y, z)
		local normal = (p - centro).Unit
		return p + normal * (fora or 0), normal
	end
	local cabeca, meio, base = bolas[3], bolas[2], bolas[1]
	-- Olhos grandes e pretos com o brilho branco.
	for _, lado in { -1, 1 } do
		local p, n = frente(cabeca, lado * 0.17, 0.52, -0.05)
		k.bola("Olho", 0.25, CFrame.new(p), PRETO_OLHO, Enum.Material.SmoothPlastic, { reflexo = 0.15 })
		local brilho = p + n * 0.1 + V3(lado * 0.035 + 0.03, 0.05, 0)
		k.bola("Brilho", 0.07, CFrame.new(brilho), BRANCO, Enum.Material.Neon)
		k.bola("Brilho", 0.035, CFrame.new(p + n * 0.11 + V3(-0.04, -0.03, 0)), BRANCO, Enum.Material.SmoothPlastic)
	end
	-- Sorriso de pontinhos.
	for i = -2, 2 do
		local x = i * 0.065
		local p = frente(cabeca, x, 0.27 + math.abs(i) * 0.022, -0.005)
		k.bola("Boca", 0.055, CFrame.new(p), PRETO_OLHO, Enum.Material.SmoothPlastic)
	end
	-- Nariz de cenoura (para a frente), com sulquinhos.
	local raiz, n = frente(cabeca, 0, 0.39, -0.04)
	local cfNariz = CFrame.lookAt(raiz, raiz + n)
	local trechos = { { 0.13, 0.12 }, { 0.1, 0.12 }, { 0.065, 0.12 } }
	local z = 0
	for _, t in trechos do
		k.cil("Nariz", t[2], t[1], cfNariz * CF(0, 0, -(z + t[2] / 2)) * CFrame.Angles(0, R(90), 0), LARANJA, Enum.Material.SmoothPlastic)
		z += t[2]
	end
	k.bola("Nariz", 0.05, cfNariz * CF(0, 0, -z), LARANJA, Enum.Material.SmoothPlastic)
	for _, zz in { 0.11, 0.22 } do
		k.cil("Nariz", 0.015, 0.125 - zz * 0.18, cfNariz * CF(0, 0, -zz) * CFrame.Angles(0, R(90), 0), Color3.fromRGB(196, 90, 22), Enum.Material.SmoothPlastic)
	end
	local ponta = k.bloco("NarizPonta", V3(0.05, 0.05, 0.05), cfNariz * CF(0, 0, -z - 0.05), LARANJA, Enum.Material.SmoothPlastic, { transp = 1 })
	local _ = ponta
	-- Botões pretos com um brilhinho.
	for _, bt in { { meio, -0.04 }, { meio, -0.33 }, { base, -0.86 }, { base, -1.22 } } do
		local p, nb = frente(bt[1], 0, bt[2], -0.015)
		k.cil("Botao", 0.07, 0.16, CFrame.lookAt(p, p + nb) * CFrame.Angles(0, R(90), 0), Color3.fromRGB(40, 28, 26), Enum.Material.SmoothPlastic,
			{ reflexo = 0.1 })
		k.bola("Brilho", 0.035, CFrame.new(p + nb * 0.04 + V3(0.035, 0.035, 0)), BRANCO, Enum.Material.SmoothPlastic)
	end
	-- Bracinhos de galho com o punho listrado (verde e vermelho) e os dedinhos.
	for _, lado in { -1, 1 } do
		local inicio = V3(lado * 0.5, 0.0, 0.02)
		local fim = V3(lado * 1.0, 0.38, 0.02)
		haste(k, "Braco", inicio, fim, 0.085, GALHO, Enum.Material.Wood)
		local dir = (fim - inicio).Unit
		for i = 0, 3 do
			local a = inicio + dir * (0.07 + i * 0.05)
			haste(k, "Punho", a, a + dir * 0.05, 0.13, if i % 2 == 0 then Color3.fromRGB(84, 150, 62) else VERMELHO, Enum.Material.Fabric)
		end
		for _, ang in { 38, -32 } do
			local giro = CFrame.fromAxisAngle(V3(0, 0, 1), R(ang * lado))
			local d2 = giro:VectorToWorldSpace(dir)
			haste(k, "Dedo", fim - dir * 0.02, fim + d2 * 0.2, 0.05, GALHO, Enum.Material.Wood)
		end
		local galhinho = inicio + dir * 0.36
		haste(k, "Galhinho", galhinho, galhinho + V3(lado * 0.02, 0.15, 0), 0.04, GALHO, Enum.Material.Wood)
	end
	-- Chapéu verde: aba com o avesso escuro, copa em dois andares, faixa vermelha com tracinhos amarelos e
	-- zigue-zague laranja na copa e na aba.
	local yAba = 0.7
	k.cil("Aba", 0.1, 1.46, CF(0, yAba, 0) * CFrame.Angles(0, 0, R(90)), VERDE, Enum.Material.Fabric)
	k.cil("AbaAvesso", 0.05, 1.42, CF(0, yAba - 0.07, 0) * CFrame.Angles(0, 0, R(90)), Color3.fromRGB(30, 30, 28), Enum.Material.Fabric)
	k.cil("Copa", 0.3, 0.88, CF(0, yAba + 0.2, 0) * CFrame.Angles(0, 0, R(90)), VERDE, Enum.Material.Fabric)
	k.cil("Copa", 0.27, 0.84, CF(0, yAba + 0.48, 0) * CFrame.Angles(0, 0, R(90)), VERDE, Enum.Material.Fabric)
	k.cil("Tampo", 0.03, 0.8, CF(0, yAba + 0.62, 0) * CFrame.Angles(0, 0, R(90)), Color3.fromRGB(116, 166, 60), Enum.Material.Fabric)
	local yFaixa = yAba + 0.13
	k.cil("Faixa", 0.13, 0.93, CF(0, yFaixa, 0) * CFrame.Angles(0, 0, R(90)), VERMELHO, Enum.Material.Fabric)
	for i = 0, 13 do
		local a = i * (2 * math.pi / 14)
		k.bloco("Tracinho", V3(0.1, 0.028, 0.02), CFrame.Angles(0, a, 0) * CF(0, yFaixa, -0.468), Color3.fromRGB(246, 196, 64), Enum.Material.SmoothPlastic)
	end
	local LARANJA_LINHA = Color3.fromRGB(236, 120, 38)
	local n2 = 16
	for i = 0, n2 - 1 do
		local a0, a1 = i * 2 * math.pi / n2, (i + 1) * 2 * math.pi / n2
		local y0 = if i % 2 == 0 then yAba + 0.22 else yAba + 0.54
		local y1 = if i % 2 == 0 then yAba + 0.54 else yAba + 0.22
		local r = 0.445
		local p0 = V3(math.sin(a0) * r, y0, -math.cos(a0) * r)
		local p1 = V3(math.sin(a1) * r, y1, -math.cos(a1) * r)
		k.bloco("ZigueZague", V3(0.025, 0.025, (p1 - p0).Magnitude), CFrame.lookAt((p0 + p1) / 2, p1), LARANJA_LINHA, Enum.Material.SmoothPlastic)
	end
	local n3 = 22
	for i = 0, n3 - 1 do
		local a0, a1 = i * 2 * math.pi / n3, (i + 1) * 2 * math.pi / n3
		local r0 = if i % 2 == 0 then 0.5 else 0.68
		local r1 = if i % 2 == 0 then 0.68 else 0.5
		local p0 = V3(math.sin(a0) * r0, yAba + 0.06, -math.cos(a0) * r0)
		local p1 = V3(math.sin(a1) * r1, yAba + 0.06, -math.cos(a1) * r1)
		k.bloco("ZigueZague", V3(0.025, 0.02, (p1 - p0).Magnitude), CFrame.lookAt((p0 + p1) / 2, p1), LARANJA_LINHA, Enum.Material.SmoothPlastic)
	end
	-- Brotinho com a folha no alto.
	local topo = yAba + 0.63
	haste(k, "Broto", V3(0, topo, 0), V3(0.03, topo + 0.2, 0), 0.04, Color3.fromRGB(86, 82, 40), Enum.Material.Wood)
	local b0 = V3(0.03, topo + 0.18, 0)
	local folha = { b0, V3(0.04, topo + 0.32, 0), V3(0.17, topo + 0.42, 0), V3(0.15, topo + 0.26, 0) }
	k.tri("Folha", folha[1], folha[2], folha[3], 0.025, Color3.fromRGB(120, 176, 58), Enum.Material.SmoothPlastic)
	k.tri("Folha", folha[1], folha[3], folha[4], 0.025, Color3.fromRGB(104, 160, 50), Enum.Material.SmoothPlastic)
	haste(k, "Nervura", b0, folha[3], 0.012, VERDE_ESC, Enum.Material.SmoothPlastic)
	return modelo
end

-- A cenoura que o Bob atira (aponta para -Z), um pouco maior que o nariz para dar para ver voando.
-- Nariz de cenoura que o Bob atira (aponta para -Z, raiz "Centro"). escala 1 = o tamanho do nariz no boneco.
function Modelos.cenoura(escala: number?): Model
	local s = escala or 1
	local modelo, k = modeloVazio("Cenoura")
	local LARANJA = Color3.fromRGB(238, 118, 34)
	local partes = { { 0.24, 0.2 }, { 0.19, 0.2 }, { 0.13, 0.18 }, { 0.08, 0.14 } }
	local z = 0.36
	for _, t in partes do
		k.cil("Cenoura", t[2] * s, t[1] * s, CF(0, 0, (z - t[2] / 2) * s) * CFrame.Angles(0, R(90), 0), LARANJA, Enum.Material.SmoothPlastic)
		z -= t[2]
	end
	k.bola("Cenoura", 0.07 * s, CF(0, 0, z * s), LARANJA, Enum.Material.SmoothPlastic)
	for _, zz in { 0.2, 0.0, -0.18 } do
		k.cil("Sulco", 0.02 * s, (0.24 - (0.36 - zz) * 0.22) * s, CF(0, 0, zz * s) * CFrame.Angles(0, R(90), 0), Color3.fromRGB(196, 90, 22),
			Enum.Material.SmoothPlastic)
	end
	for i = 0, 2 do
		k.bloco("Rama", V3(0.05, 0.05, 0.3) * s, CF(0, 0, 0.42 * s) * CFrame.Angles(R(-30 + i * 30), 0, 0) * CF(0, 0, 0.12 * s),
			Color3.fromRGB(96, 156, 52), Enum.Material.SmoothPlastic)
	end
	return modelo
end

return Modelos
