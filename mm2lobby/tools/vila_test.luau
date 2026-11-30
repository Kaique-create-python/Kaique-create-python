-- Confere a vila montada em dist/lobby.rbxl: pastas que a Partida usa, nascimentos com espaço livre e chão, pontos de
-- moeda fora das paredes e com chão embaixo, tudo dentro do limite, e o peso do mapa (peças e luzes).
-- Uso (da pasta mm2lobby, depois do build): lune run tools/vila_test.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local game = roblox.deserializePlace(fs.readFile("dist/lobby.rbxl"))
local falhas = {}
local function confere(ok, texto)
	print((if ok then "  ok  " else "FALHOU ") .. texto)
	if not ok then
		table.insert(falhas, texto)
	end
end

local vila = game:GetService("ServerStorage"):FindFirstChild("Mapas") and game:GetService("ServerStorage").Mapas:FindFirstChild("Vilarejo")
confere(vila ~= nil and vila:IsA("Model"), "ServerStorage.Mapas.Vilarejo existe")
if not vila then
	process.exit(1)
end
local piso = vila:GetAttribute("PisoMinimo")
confere(type(piso) == "number", "atributo PisoMinimo")
local spawns, spots = vila:FindFirstChild("Spawns"), vila:FindFirstChild("MoedaSpots")
confere(spawns and #spawns:GetChildren() >= 16, string.format("nascimentos suficientes (%d)", spawns and #spawns:GetChildren() or 0))
confere(spots and #spots:GetChildren() >= 40, string.format("pontos de moeda suficientes (%d)", spots and #spots:GetChildren() or 0))

local solidas, pecas, luzes, sombras, chamas, nascedouros = {}, 0, 0, 0, 0, 0
for _, d in vila:GetDescendants() do
	if d:IsA("BasePart") then
		pecas += 1
		if d.CanCollide and d.Transparency < 1 then
			table.insert(solidas, d)
		end
		if table.find(d:GetTags(), "Lobby_Chama") then
			chamas += 1
		end
	elseif d:IsA("PointLight") or d:IsA("SpotLight") then
		luzes += 1
		if d.Shadows then
			sombras += 1
		end
	end
	if d:IsA("SpawnLocation") then
		nascedouros += 1
	end
end
confere(nascedouros == 0, "nenhum SpawnLocation dentro do mapa")
confere(pecas <= 9000, string.format("peças dentro do orçamento (%d)", pecas))
confere(luzes <= 80 and sombras <= 30, string.format("luzes dentro do orçamento (%d, %d com sombra)", luzes, sombras))
confere(chamas >= 40, string.format("chamas marcadas para tremular (%d)", chamas))

-- Ponto dentro de uma peça (caixa orientada; bolas e cilindros contam como a caixa, o que é mais rígido).
local function dentro(p, ponto)
	local o = p.CFrame:PointToObjectSpace(ponto)
	local m = p.Size / 2
	return math.abs(o.X) < m.X and math.abs(o.Y) < m.Y and math.abs(o.Z) < m.Z
end
local function bate(ponto)
	for _, p in solidas do
		if dentro(p, ponto) then
			return p
		end
	end
	return nil
end
local function chaoAbaixo(ponto, ate)
	for k = 0, math.floor(ate / 0.25) do
		local q = ponto - Vector3.new(0, k * 0.25, 0)
		if bate(q) then
			return k * 0.25
		end
	end
	return nil
end

local centro = vila:FindFirstChild("Chao") and vila.Chao:FindFirstChild("Grama") and vila.Chao.Grama.CFrame.Position or Vector3.new(0, 0, -1600)
local problemasSpawn = {}
for _, s in spawns:GetChildren() do
	local base = s.CFrame.Position
	local rel = base - centro
	if math.abs(rel.X) > 119 or math.abs(rel.Z) > 119 then
		table.insert(problemasSpawn, s:GetFullName() .. " fora do limite")
	end
	-- O personagem nasce a +3,5 do ponto: corpo de 2x5x1 com folga.
	for _, dy in { 1.2, 3, 5.4 } do
		for _, dx in { -1, 0, 1 } do
			for _, dz in { -1, 0, 1 } do
				local q = base + Vector3.new(dx, dy, dz)
				local p = bate(q)
				if p then
					table.insert(problemasSpawn, string.format("%s: corpo bate em %s", tostring(base), p:GetFullName()))
				end
			end
		end
	end
	if not chaoAbaixo(base + Vector3.new(0, 0.6, 0), 3) then
		table.insert(problemasSpawn, string.format("%s: sem chão embaixo", tostring(base)))
	end
end
confere(#problemasSpawn == 0, "todo nascimento tem espaço livre e chão")
for i = 1, math.min(8, #problemasSpawn) do
	print("    " .. problemasSpawn[i])
end
local problemasMoeda = {}
for _, s in spots:GetChildren() do
	local moeda = s.CFrame.Position + Vector3.new(0, 1.6, 0)
	local rel = moeda - centro
	if math.abs(rel.X) > 119 or math.abs(rel.Z) > 119 then
		table.insert(problemasMoeda, tostring(moeda) .. " fora do limite")
	end
	local p = bate(moeda)
	if p then
		table.insert(problemasMoeda, string.format("%s dentro de %s", tostring(moeda), p:GetFullName()))
	end
	if not chaoAbaixo(moeda, 4) then
		table.insert(problemasMoeda, string.format("%s sem chão embaixo", tostring(moeda)))
	end
end
confere(#problemasMoeda == 0, "toda moeda fica livre e com chão embaixo")
for i = 1, math.min(8, #problemasMoeda) do
	print("    " .. problemasMoeda[i])
end
-- Portas: anda de 3 studs fora até 3 dentro pelo meio do vão (corpo de 2 de largura, até 5 de altura).
local portas, travadas = 0, {}
for _, e in vila:GetDescendants() do
	if e:IsA("BasePart") and e.Name == "Entrada" then
		portas += 1
		local piso = e:GetAttribute("Piso") or 1.5
		local base = e.CFrame * CFrame.new(0, -e.Size.Y / 2, 0)
		for passo = -3, 3, 0.5 do
			for _, lado in { -0.9, 0, 0.9 } do
				for _, altura in { 0.9, 2.5, 4.6 } do
					local q = (base * CFrame.new(lado, altura, passo)).Position
					local alturaReal = q.Y - (centro.Y + piso)
					local p = bate(q)
					if p and alturaReal > 0.5 then
						table.insert(travadas, string.format("%s: %s no caminho", e.Parent.Name, p:GetFullName()))
					end
				end
			end
		end
	end
end
confere(portas >= 15, string.format("portas marcadas (%d)", portas))
confere(#travadas == 0, "dá para entrar em todas as portas")
local vistos = {}
for _, t in travadas do
	if not vistos[t] then
		vistos[t] = true
		print("    " .. t)
	end
end
if #falhas > 0 then
	print(#falhas .. " falha(s)")
	process.exit(1)
end
print("tudo certo")
