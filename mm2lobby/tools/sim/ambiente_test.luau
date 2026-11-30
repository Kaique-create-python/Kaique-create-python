--!nonstrict
-- Roda src/client/Ambiente.client.luau no simulador: uma poça, uma lanterna e o jogador andando por cima da água.
-- Confere o reflexo (cópias espelhadas embaixo do plano), o som e o respingo dos passos e a chama tremendo.
-- Uso (da pasta mm2lobby): lune run tools/sim/ambiente_test.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Mundo = require("./mundo")

local Vector3, CFrame, Color3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local novo = Mundo.novo
local jogo = Mundo.jogo
local Players = jogo:GetService("Players")

local falhas = {}
local function confere(ok: any, texto: string)
	print((if ok then "  ok  " else "FALHOU ") .. texto)
	if not ok then
		table.insert(falhas, texto)
	end
end
-- Como a replicação do Roblox: a peça chega já com nome, tamanho e posição.
local function parte(pai, nome, tamanho, cf, material)
	local p = novo("Part")
	p.Name, p.Size, p.CFrame, p.Anchored = nome, tamanho, cf, true
	if material then
		p.Material = material
	end
	p.Parent = pai
	return p
end

-- Como no Roblox de verdade: o script do jogador começa com o mapa ainda chegando.
Mundo.carregado = false
local lobby = novo("Model", Mundo.workspace)
lobby.Name = "Lobby"
parte(lobby, "GroundSouth", Vector3.new(100, 2, 100), CFrame.new(0, -1, 0))
local area, chama, luz
local function chegaMapa()
	area = novo("Part")
	area.Name, area.Size, area.CFrame, area.Anchored, area.Transparency = "Area", Vector3.new(8, 0.2, 6), CFrame.new(10, -0.1, 0), true, 1
	area:SetAttribute("Plano", 0)
	area.Parent = lobby
	area:AddTag("Lobby_Poca")
	chama = novo("Part")
	chama.Name, chama.Size, chama.CFrame, chama.Material = "GasMantleFlame", Vector3.new(1, 0.8, 0.8), CFrame.new(16, 12, 2), roblox.Enum.Material.Neon
	luz = novo("PointLight", chama)
	luz.Brightness = 2
	chama.Parent = lobby
	chama:AddTag("Lobby_Chama")
	parte(lobby, "Folha", Vector3.new(0.5, 0.04, 0.3), CFrame.new(12, 0.1, 1))
end

local eu = novo("Player")
eu.Name = "kaique_dev"
Mundo.interno(eu).props.UserId = 111
eu.Parent = Players
Players.LocalPlayer = eu
local personagem = novo("Model", Mundo.workspace)
personagem.Name = "Kaique"
local raiz = parte(personagem, "HumanoidRootPart", Vector3.new(2, 2, 1), CFrame.new(6, 3, 0))
local tronco = parte(personagem, "Torso", Vector3.new(2, 2, 1), CFrame.new(6, 3, 0))
personagem.PrimaryPart = raiz
novo("Humanoid", personagem)
eu.Character = personagem
Mundo.camera.CFrame = CFrame.new(0, 8, 12)

Mundo.rodar("LocalScript", novo("PlayerScripts", eu), "Ambiente", "src/client/Ambiente.client.luau")
Mundo.avancar(0.3)
chegaMapa() -- a poça e a chama chegam depois do script começar
Mundo.carregado = true
jogo.Loaded:Fire()
Mundo.avancar(0.3)
-- E o poste da lanterna só chega depois do jogo "carregado" (como peças que chegam por último).
parte(lobby, "LampPostLower", Vector3.new(0.9, 8, 0.9), CFrame.new(16, 5, 2), roblox.Enum.Material.Metal)
Mundo.avancar(1)

local espelho = Mundo.camera:FindFirstChild("ReflexosDasPocas")
confere(espelho ~= nil, "pasta dos reflexos criada na câmera")
local poste = espelho and espelho:FindFirstChild("LampPostLower")
confere(poste ~= nil, "a lanterna perto da poça aparece no reflexo")
confere(poste and math.abs(poste.CFrame.Position.Y - (-5)) < 1e-3, "reflexo espelhado no plano da água (y 5 -> -5)")
confere(espelho and espelho:FindFirstChild("Folha") == nil, "folhas e chão não entram no reflexo")
confere(espelho and espelho:FindFirstChild("Reflexo de Kaique") ~= nil, "o personagem aparece refletido")
local b0 = luz.Brightness
Mundo.avancar(0.3)
confere(luz.Brightness ~= b0 and luz.Brightness > 1 and luz.Brightness < 2.4, "chama da lanterna tremendo")

-- Anda por cima da água a 16 studs/s por 1 segundo.
local antes = #Mundo.sons
raiz.AssemblyLinearVelocity = Vector3.new(16, 0, 0)
for _ = 1, 30 do
	raiz.CFrame = raiz.CFrame + Vector3.new(16 / 30, 0, 0)
	tronco.CFrame = raiz.CFrame
	Mundo.avancar(1 / 30)
end
local passos = 0
for i = antes + 1, #Mundo.sons do
	if string.find(Mundo.sons[i].id, "911794", 1, true) then
		passos += 1
	end
end
confere(passos >= 2 and passos <= 5, string.format("passos na água fazem som (%d em 1 s)", passos))
confere(Mundo.workspace:FindFirstChild("Onda", true) ~= nil or espelho:FindFirstChild("Onda") ~= nil, "onda na água a cada passo")

-- Fora da poça: sem som.
raiz.CFrame = CFrame.new(-30, 3, 0)
antes = #Mundo.sons
Mundo.avancar(1)
confere(#Mundo.sons == antes, "fora da poça não faz som de água")
-- Pulo caindo na poça: respingo forte.
raiz.CFrame = CFrame.new(10, 3, 0)
raiz.AssemblyLinearVelocity = Vector3.new(0, -20, 0)
Mundo.avancar(0.1)
raiz.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
Mundo.avancar(0.1)
local forte = false
for i = antes + 1, #Mundo.sons do
	if Mundo.sons[i].id == "rbxassetid://9117940443" or Mundo.sons[i].id == "rbxassetid://9117940312" then
		forte = true
	end
end
confere(forte, "cair do pulo na poça faz o respingo forte")
confere(#Mundo.erros == 0, string.format("nenhum erro nos scripts (%d)", #Mundo.erros))
local _ = Color3
if #falhas > 0 then
	process.exit(1)
end
print("tudo certo")
