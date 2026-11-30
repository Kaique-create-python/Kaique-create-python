-- Monta dist/lobby.rbxl: o mapa da Gemini (base/lobby_gemini.rbxl) com os scripts do lobby nas pastas que ele já
-- tem. Uso (da pasta mm2lobby): lune run tools/build_place.luau
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Instance = roblox.Instance

local game = roblox.deserializePlace(fs.readFile("base/lobby_gemini.rbxl"))

local function pasta(pai, nome: string)
	local f = pai:FindFirstChild(nome)
	if not f then
		f = Instance.new("Folder")
		f.Name = nome
		f.Parent = pai
	end
	return f
end
-- Cria (ou troca o código de) um script com o conteúdo do arquivo.
local function script(classe: string, pai, nome: string, arquivo: string)
	local s = pai:FindFirstChild(nome)
	if s and s.ClassName ~= classe then
		s:Destroy()
		s = nil
	end
	if not s then
		s = Instance.new(classe)
		s.Name = nome
		s.Parent = pai
	end
	s.Source = fs.readFile(arquivo)
	return s
end

-- ReplicatedStorage.Shared (o mapa já tem Shared/Config/LobbyConfig da Gemini: a versão daqui substitui)
local shared = pasta(game:GetService("ReplicatedStorage"), "Shared")
local config = pasta(shared, "Config")
script("ModuleScript", config, "LobbyConfig", "src/shared/LobbyConfig.luau")
script("ModuleScript", config, "Itens", "src/shared/Itens.luau")
script("ModuleScript", pasta(shared, "Modules"), "Modelos", "src/shared/Modelos.luau")
local studUI = pasta(shared, "StudUI")
for _, nome in { "StudUI", "StudMotion", "CheckUIIcons" } do
	script("ModuleScript", studUI, nome, "src/shared/StudUI/" .. nome .. ".luau")
end

-- ServerScriptService.Server: Main + Modules/ProfileStore + Services/*
local server = pasta(game:GetService("ServerScriptService"), "Server")
script("Script", server, "Main", "src/server/Main.server.luau")
script("ModuleScript", pasta(server, "Modules"), "ProfileStore", "src/server/ProfileStore.luau")
local servicos = pasta(server, "Services")
for _, nome in { "Dados", "Rodada", "Baus", "Trocas", "Placares", "Obby", "Segredos", "Assentos" } do
	script("ModuleScript", servicos, nome, "src/server/services/" .. nome .. ".luau")
end

-- StarterPlayerScripts.Client.UI.LobbyUI (+ Telas dentro)
local jogador = game:GetService("StarterPlayer"):FindFirstChildOfClass("StarterPlayerScripts")
local ui = pasta(pasta(jogador, "Client"), "UI")
local lobbyUI = script("LocalScript", ui, "LobbyUI", "src/client/LobbyUI.client.luau")
script("ModuleScript", lobbyUI, "Telas", "src/client/Telas.luau")

fs.writeDir("dist")
fs.writeFile("dist/lobby.rbxl", roblox.serializePlace(game))

-- Confere o arquivo gravado.
local volta = roblox.deserializePlace(fs.readFile("dist/lobby.rbxl"))
local total = 0
for _, d in volta:GetDescendants() do
	if d:IsA("LuaSourceContainer") then
		total += 1
	end
end
print(string.format("dist/lobby.rbxl gravado: %d scripts", total))
