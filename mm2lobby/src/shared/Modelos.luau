--!strict
-- Modelo 3D de cada faca e revólver, feito de peças (sem malha nem imagem): o cliente mostra nos ViewportFrames
-- do inventário, do baú e da troca. Tudo deitado no eixo X, centrado na origem. Peças com o atributo Prisma
-- trocam de cor no cliente.

local Modelos = {}

local MATERIAIS = {
	Metal = Enum.Material.Metal, Glass = Enum.Material.Glass, Neon = Enum.Material.Neon, Wood = Enum.Material.Wood,
	SmoothPlastic = Enum.Material.SmoothPlastic,
}

local function peca(pai: Instance, nome: string, tamanho: Vector3, cf: CFrame, cor: Color3, material: Enum.Material, forma: Enum.PartType?)
	local p = Instance.new("Part")
	p.Name = nome
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	if forma then
		p.Shape = forma
	end
	p.Size = tamanho
	p.CFrame = cf
	p.Color = cor
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = pai
	return p
end

function Modelos.criar(item): Model
	local visual = item.visual
	local prisma = item.raridade == "prisma"
	local material = MATERIAIS[visual.material] or Enum.Material.Metal
	local modelo = Instance.new("Model")
	modelo.Name = item.id
	local centro = peca(modelo, "Centro", Vector3.new(0.2, 0.2, 0.2), CFrame.new(), visual.lamina, Enum.Material.SmoothPlastic)
	centro.Transparency = 1
	modelo.PrimaryPart = centro
	local partes = {}
	if item.tipo == "faca" then
		table.insert(partes, peca(modelo, "Pomo", Vector3.new(0.38, 0.38, 0.38), CFrame.new(-1.62, 0, 0), visual.detalhe, Enum.Material.Metal, Enum.PartType.Ball))
		peca(modelo, "Cabo", Vector3.new(1.1, 0.36, 0.3), CFrame.new(-1.02, 0, 0), visual.cabo, Enum.Material.Wood)
		table.insert(partes, peca(modelo, "Guarda", Vector3.new(0.14, 0.78, 0.34), CFrame.new(-0.4, 0, 0), visual.detalhe, Enum.Material.Metal))
		table.insert(partes, peca(modelo, "Lamina", Vector3.new(1.9, 0.46, 0.12), CFrame.new(0.6, 0.02, 0), visual.lamina, material))
		table.insert(partes, peca(modelo, "Ponta", Vector3.new(0.33, 0.33, 0.12), CFrame.new(1.55, 0.02, 0) * CFrame.Angles(0, 0, math.rad(45)), visual.lamina, material))
		if visual.brilho then
			local fio = peca(modelo, "Fio", Vector3.new(1.85, 0.05, 0.08), CFrame.new(0.58, -0.19, 0), visual.brilho, Enum.Material.Neon)
			table.insert(partes, fio)
		end
	else
		table.insert(partes, peca(modelo, "Cano", Vector3.new(1.5, 0.22, 0.22), CFrame.new(0.78, 0.16, 0), visual.lamina, material, Enum.PartType.Cylinder))
		table.insert(partes, peca(modelo, "Tambor", Vector3.new(0.55, 0.52, 0.52), CFrame.new(-0.08, 0.08, 0), visual.detalhe, Enum.Material.Metal, Enum.PartType.Cylinder))
		table.insert(partes, peca(modelo, "Armacao", Vector3.new(1.1, 0.42, 0.26), CFrame.new(-0.18, 0.05, 0), visual.lamina, material))
		peca(modelo, "Cabo", Vector3.new(0.38, 0.98, 0.24), CFrame.new(-0.66, -0.44, 0) * CFrame.Angles(0, 0, math.rad(-20)), visual.cabo, Enum.Material.Wood)
		table.insert(partes, peca(modelo, "GuardaMato", Vector3.new(0.42, 0.06, 0.1), CFrame.new(-0.2, -0.32, 0), visual.detalhe, Enum.Material.Metal))
		table.insert(partes, peca(modelo, "Cao", Vector3.new(0.12, 0.22, 0.1), CFrame.new(-0.66, 0.3, 0) * CFrame.Angles(0, 0, math.rad(25)), visual.detalhe, Enum.Material.Metal))
		peca(modelo, "Mira", Vector3.new(0.06, 0.09, 0.06), CFrame.new(1.44, 0.31, 0), visual.detalhe, Enum.Material.Metal)
		if visual.brilho then
			table.insert(partes, peca(modelo, "Brilho", Vector3.new(1.25, 0.04, 0.27), CFrame.new(0.2, 0.27, 0), visual.brilho, Enum.Material.Neon))
		end
	end
	if prisma then
		for _, parte in partes do
			parte:SetAttribute("Prisma", true)
		end
	end
	modelo:SetAttribute("Raridade", item.raridade)
	return modelo
end

return Modelos
