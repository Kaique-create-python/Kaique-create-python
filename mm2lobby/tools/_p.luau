local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local V3 = roblox.Vector3
local game = roblox.deserializePlace(fs.readFile("base/lobby_gemini.rbxl"))
local lobby = game.Workspace.Lobby
print("lamps", #lobby.Architecture.Lamps:GetChildren())
for _, c in lobby.Architecture.Courtyard:GetChildren() do
	if c:IsA("BasePart") and c.Size.X * c.Size.Z > 60 then
		local p = c.CFrame.Position
		print(string.format("%s s=(%.1f,%.2f,%.1f) p=(%.1f,%.2f,%.1f) %s %s", c.Name, c.Size.X, c.Size.Y, c.Size.Z, p.X, p.Y, p.Z, c.Material.Name, c.ClassName))
	end
end
for _, c in game.Workspace:GetChildren() do print("ws", c.ClassName, c.Name) end
local function coluna(x, z)
	local lista = {}
	for _, p in game.Workspace:GetDescendants() do
		if p:IsA("BasePart") then
			for y = -40, 3, 0.5 do
				local l = p.CFrame:PointToObjectSpace(V3.new(x, y, z))
				if math.abs(l.X) <= p.Size.X / 2 and math.abs(l.Y) <= p.Size.Y / 2 and math.abs(l.Z) <= p.Size.Z / 2 then
					table.insert(lista, p.Name .. "@" .. string.format("%.2f", p.CFrame.Y + p.Size.Y / 2)); break
				end
			end
		end
	end
	print(string.format("coluna (%d,%d): %s", x, z, table.concat(lista, ", ")))
end
for _, c in { { 14, -30 }, { -14, -30 }, { 30, 0 }, { -30, 0 }, { 10, 30 }, { -10, 32 }, { 45, 20 }, { -45, -20 }, { 0, -36 }, { 35, -10 } } do coluna(c[1], c[2]) end
