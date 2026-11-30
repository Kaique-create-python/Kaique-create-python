-- Prévia 3D do lugar montado (dist/lobby.rbxl): exporta as peças perto de cada vista, as luzes e, nas poças, as
-- cópias espelhadas que o cliente monta (mesma regra do Ambiente.client.luau). page.html desenha com three.js.
-- Uso (da pasta mm2lobby): lune run tools/preview3d/export.luau <saída>
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local saida = process.args[1] or "preview3d_out"
local game = roblox.deserializePlace(fs.readFile("dist/lobby.rbxl"))
local lobby = game.Workspace.Lobby

-- Vistas: posição da câmera, para onde olha e o raio de peças exportadas.
local VISTAS = {
	{ nome = "poltronas", olho = Vector3.new(58, 7.5, 36), alvo = Vector3.new(68, 2.5, 46), raio = 34 },
	{ nome = "poca_lanterna", olho = Vector3.new(6, 4.5, -38), alvo = Vector3.new(16, 2.5, -26), raio = 60 },
	{ nome = "poca_calcada", olho = Vector3.new(24, 4, 10), alvo = Vector3.new(34, 1.5, -2), raio = 60 },
	{ nome = "lanterna", olho = Vector3.new(27, 11, -16), alvo = Vector3.new(22, 11.5, -22), raio = 22 },
	{ nome = "tunel", olho = Vector3.new(-26, -10.5, -75), alvo = Vector3.new(0, -10.5, -75), raio = 40 },
	-- Planta vista de cima (sem reflexos), poças em azul para conferir onde ficaram.
	{ nome = "planta", olho = Vector3.new(0, 150, 10), alvo = Vector3.new(0, 0, 10), raio = 110, orto = 75, planta = true },
}
local so = process.args[2]
if so then
	local filtradas = {}
	for _, v in VISTAS do
		if string.find(so, v.nome, 1, true) then
			table.insert(filtradas, v)
		end
	end
	VISTAS = filtradas
end

local function cor(c)
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end
local function forma(p)
	if p:IsA("WedgePart") then
		return "Wedge"
	elseif p:IsA("Part") then
		return p.Shape.Name
	end
	return "Block"
end
local function espelhar(cf, plano)
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	return CFrame.new(x, 2 * plano - y, z, r00, -r01, r02, -r10, r11, -r12, r20, -r21, r22)
end

local todas, luzes, pocas = {}, {}, {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 0.995 then
		table.insert(todas, d)
	elseif d:IsA("PointLight") or d:IsA("SpotLight") then
		local pai = d.Parent
		if pai and pai:IsA("BasePart") and d.Enabled then
			table.insert(luzes, { pos = pai.CFrame.Position, cor = cor(d.Color), alcance = d.Range, brilho = d.Brightness,
				spot = d:IsA("SpotLight") })
		end
	end
	if d:IsA("BasePart") and table.find(d:GetTags(), "Lobby_Poca") then
		table.insert(pocas, { centro = d.CFrame.Position, plano = d:GetAttribute("Plano") or 0 })
	end
end

local function registro(p, cf)
	local c = { cf:GetComponents() }
	return { s = forma(p), t = { p.Size.X, p.Size.Y, p.Size.Z }, c = c, k = cor(p.Color), m = p.Material.Name, a = p.Transparency,
		r = p.Reflectance }
end

fs.writeDir(saida)
local resumo = {}
for _, v in VISTAS do
	local partes = {}
	for _, p in todas do
		local pos = p.CFrame.Position
		local perto = if v.planta then math.abs(pos.X - v.alvo.X) < v.raio and math.abs(pos.Z - v.alvo.Z) < v.raio and pos.Y < 40
			else (pos - v.alvo).Magnitude < v.raio + p.Size.Magnitude / 2
		if perto then
			local r = registro(p, p.CFrame)
			if v.planta and p.Name == "Agua" then
				r.k, r.a, r.m = { 0, 210, 255 }, 0, "Neon"
			end
			table.insert(partes, r)
		end
	end
	-- Reflexos nas poças perto da vista.
	local refletidas = 0
	for _, poca in pocas do
		if not v.planta and (poca.centro - v.alvo).Magnitude < v.raio then
			for _, p in todas do
				local nome = p.Name
				if not (nome == "Agua" or nome == "Piso" or nome == "BordaMolhada" or nome == "Area" or nome == "Folha" or nome:find("^Ground")
					or nome:find("^Walkway")) then
					local cf, tam = p.CFrame, p.Size
					local _, _, _, _, _, _, r10, r11, r12 = cf:GetComponents()
					local meia = math.abs(r10) * tam.X / 2 + math.abs(r11) * tam.Y / 2 + math.abs(r12) * tam.Z / 2
					local baixo = cf.Position.Y - meia
					if not (baixo < poca.plano + 0.05 and tam.Y < 3) and (cf.Position - poca.centro).Magnitude <= 75
						and (math.max(tam.X, tam.Y, tam.Z) >= 1.2 or p.Material == roblox.Enum.Material.Neon) then
						local m = espelhar(cf, poca.plano)
						if p:IsA("WedgePart") then
							m = m * CFrame.Angles(0, 0, math.pi)
						end
						table.insert(partes, registro(p, m))
						refletidas += 1
					end
				end
			end
		end
	end
	local perto = {}
	for _, l in luzes do
		local d = (l.pos - v.alvo).Magnitude
		if d < v.raio + 10 then
			table.insert(perto, { l, d })
		end
	end
	table.sort(perto, function(a, b)
		return a[2] < b[2]
	end)
	local escolhidas = {}
	for i = 1, math.min(14, #perto) do
		local l = perto[i][1]
		table.insert(escolhidas, { p = { l.pos.X, l.pos.Y, l.pos.Z }, k = l.cor, r = l.alcance, b = l.brilho, spot = l.spot })
	end
	fs.writeFile(saida .. "/" .. v.nome .. ".json", serde.encode("json", {
		olho = { v.olho.X, v.olho.Y, v.olho.Z }, alvo = { v.alvo.X, v.alvo.Y, v.alvo.Z }, partes = partes, luzes = escolhidas,
		subterraneo = v.alvo.Y < -3, orto = v.orto,
	}))
	table.insert(resumo, string.format("%s: %d peças (%d refletidas), %d luzes", v.nome, #partes, refletidas, #escolhidas))
end
print(table.concat(resumo, "\n"))
