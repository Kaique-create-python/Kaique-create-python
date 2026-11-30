-- Prévia das facas e armas (src/shared/Modelos.luau): monta cada item lado a lado e grava vistas para page.html.
-- Uso (da pasta mm2lobby): lune run tools/preview3d/armas.luau <saída>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local saida = process.args[1] or "armas_out"
local env = {
	Instance = roblox.Instance, Color3 = roblox.Color3, Vector2 = roblox.Vector2, Vector3 = roblox.Vector3, CFrame = roblox.CFrame,
	Enum = roblox.Enum, math = math, table = table, string = string, ipairs = ipairs, pairs = pairs,
}
local function carregar(caminho: string)
	return luau.load(fs.readFile(caminho), { debugName = caminho, environment = env })()
end
local Itens = carregar("src/shared/Itens.luau")
local Modelos = carregar("src/shared/Modelos.luau")

local function cor(c)
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end
local function forma(p)
	if p:IsA("WedgePart") then
		return "Wedge"
	end
	return p.Shape.Name
end

fs.writeDir(saida)
local resumo = {}
for _, tipo in { "faca", "arma" } do
	local partes = {}
	local lista = {}
	for _, item in Itens.LISTA do
		if item.tipo == tipo then
			table.insert(lista, item)
		end
	end
	local colunas = 4
	for i, item in lista do
		local modelo = Modelos.criar(item)
		local col, lin = (i - 1) % colunas, math.floor((i - 1) / colunas)
		local base = CFrame.new(col * 4.6 - 6.9, -lin * 2.7 + 2.7, 0)
		local n, temCabo, temBoca = 0, false, false
		for _, p in modelo:GetDescendants() do
			if p:IsA("BasePart") then
				n += 1
				temCabo = temCabo or p.Name == "Cabo"
				temBoca = temBoca or p.Name == "Boca"
				if p.Transparency < 1 then
					local cf = base * p.CFrame
					table.insert(partes, { s = forma(p), t = { p.Size.X, p.Size.Y, p.Size.Z }, c = { cf:GetComponents() }, k = cor(p.Color),
						m = p.Material.Name, a = p.Transparency, r = p.Reflectance })
				end
			end
		end
		table.insert(resumo, string.format("%-18s %3d peças%s%s", item.id, n, if temCabo then "" else "  SEM CABO",
			if tipo == "arma" and not temBoca then "  SEM BOCA" else ""))
	end
	fs.writeFile(saida .. "/" .. tipo .. ".json", serde.encode("json", {
		olho = { 0, 0, 30 }, alvo = { 0, 0, 0 }, partes = partes, luzes = {}, orto = 5.5, frente = true, estudio = true,
	}))
end
print(table.concat(resumo, "\n"))
