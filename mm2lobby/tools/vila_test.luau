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
confere(pecas <= 13000, string.format("peças dentro do orçamento (%d)", pecas))
confere(luzes <= 110 and sombras <= 30, string.format("luzes dentro do orçamento (%d, %d com sombra)", luzes, sombras))
-- Vila cheia: casas, sobrados com escada, lojas e o moinho com as pás prontas para girar.
local casas, sobrados, lojas = 0, 0, {}
for _, m in vila:GetChildren() do
	if m:IsA("Model") and m:FindFirstChild("Entrada") then
		casas += 1
		if m:FindFirstChild("Entrepiso") and m:FindFirstChild("Rampa") then
			sobrados += 1
		end
		local loja = string.match(m.Name, "^(%a+)_%d+$")
		if loja and loja ~= "Casa" then
			lojas[loja] = true
		end
	end
end
confere(casas >= 30, string.format("casas com porta (%d)", casas))
confere(sobrados >= 8, string.format("sobrados com escada (%d)", sobrados))
confere(lojas.Padaria and lojas.Armazem and lojas.Botica and lojas.Ferraria, "padaria, armazém, botica e ferraria")
local pas = vila:FindFirstChild("Moinho") and vila.Moinho:FindFirstChild("Pas")
confere(pas ~= nil and pas:FindFirstChild("Eixo") ~= nil and #pas:GetChildren() > 10, "pás do moinho agrupadas com o eixo (giram no cliente)")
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
-- Escada dos sobrados: em cada degrau, o corpo (2 de largura, até 5 de altura acima do degrau) não bate em nada que
-- colide na casa (contando as grades invisíveis), e no alto há patamar com piso.
local escadasOk, escadasTotal, problemas = 0, 0, {}
for _, m in vila:GetChildren() do
	if m:IsA("Model") and m:FindFirstChild("Rampa") then
		escadasTotal += 1
		local colidem = {}
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.CanCollide and p.Name ~= "Degrau" and p.Name ~= "Rampa" then
				table.insert(colidem, p)
			end
		end
		local degraus = {}
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and p.Name == "Degrau" then
				table.insert(degraus, p)
			end
		end
		table.sort(degraus, function(x, y)
			return x.CFrame.Position.Y < y.CFrame.Position.Y
		end)
		local livreAqui = true
		for _, dg in degraus do
			local topo = dg.CFrame * CFrame.new(0, dg.Size.Y / 2, 0)
			for _, lado in { -0.9, 0, 0.9 } do
				for _, altura in { 0.6, 2.5, 4.8 } do
					local q = (topo * CFrame.new(lado, altura, 0)).Position
					for _, p in colidem do
						if dentro(p, q) then
							livreAqui = false
							table.insert(problemas, string.format("%s: %s em cima do degrau", m.Name, p.Name))
						end
					end
				end
			end
		end
		-- Patamar: 1.5 depois do último degrau, na altura do piso de cima, tem piso embaixo e espaço em cima.
		local ultimo = degraus[#degraus]
		local alto = ultimo.CFrame * CFrame.new(0, ultimo.Size.Y / 2, 0) * CFrame.new(0, 0, ultimo.Size.Z / 2 + 1.5)
		local temPiso = false
		for _, p in colidem do
			if p.Name == "Entrepiso" and dentro(p, (alto * CFrame.new(0, -0.2, 0)).Position) then
				temPiso = true
			end
			if dentro(p, (alto * CFrame.new(0, 2.5, 0)).Position) then
				livreAqui = false
				table.insert(problemas, string.format("%s: %s no patamar", m.Name, p.Name))
			end
		end
		if not temPiso then
			livreAqui = false
			table.insert(problemas, m.Name .. ": sem piso no patamar")
		end
		if livreAqui and #degraus >= 10 then
			escadasOk += 1
		end
	end
end
confere(escadasTotal >= 8 and escadasOk == escadasTotal, string.format("dá para subir as escadas dos sobrados (%d de %d)", escadasOk, escadasTotal))
local vistosEscada = {}
for _, t in problemas do
	if not vistosEscada[t] then
		vistosEscada[t] = true
		print("    " .. t)
	end
end
if #falhas > 0 then
	print(#falhas .. " falha(s)")
	process.exit(1)
end
print("tudo certo")
