--!nonstrict
-- Converte uma árvore de GuiObjects (instâncias do Lune ou do simulador tools/sim) no JSON que page.html desenha:
-- UDim2, degradês, contornos, textos, imagens e as peças dos ViewportFrames.
return function(roblox)
	local Color3, Vector2, UDim2, Enum = roblox.Color3, roblox.Vector2, roblox.UDim2, roblox.Enum
	local AMIGO = 104726247016522 -- retratos rbxthumb:// (avatar de outro jogador) viram o ícone de amigo na prévia
	local M = { imagens = {} }
	local imagens = M.imagens
	local function prop(node, key: string, default)
		local ok, value = pcall(function()
			return node[key]
		end)
		if ok and value ~= nil then
			return value
		end
		return default
	end
	local function c3(c)
		return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
	end
	local function u2(u)
		return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset }
	end
	local function corSeq(cs)
		local out = {}
		for _, k in cs.Keypoints do
			table.insert(out, { k.Time, c3(k.Value) })
		end
		return out
	end
	local function numSeq(ns)
		local out = {}
		for _, k in ns.Keypoints do
			table.insert(out, { k.Time, k.Value })
		end
		return out
	end
	local function fonte(f)
		local familia = string.match(f.Family, "families/([%w]+)%.json") or "Montserrat"
		return { familia, f.Weight.Value, f.Style.Name }
	end

	local function exportar(node)
		local d = { class = node.ClassName, name = node.Name, children = {}, strokes = {} }
		if node:IsA("GuiObject") then
			d.size = u2(prop(node, "Size", UDim2.new()))
			d.pos = u2(prop(node, "Position", UDim2.new()))
			local ap = prop(node, "AnchorPoint", Vector2.zero)
			d.anchor = { ap.X, ap.Y }
			d.rot = prop(node, "Rotation", 0)
			d.z = prop(node, "ZIndex", 1)
			d.visible = prop(node, "Visible", true)
			d.order = prop(node, "LayoutOrder", 0)
			d.bg = c3(prop(node, "BackgroundColor3", Color3.new(1, 1, 1)))
			d.bgT = prop(node, "BackgroundTransparency", 0)
			d.clip = prop(node, "ClipsDescendants", false) or node:IsA("ScrollingFrame") or node:IsA("CanvasGroup")
			local auto = prop(node, "AutomaticSize", Enum.AutomaticSize.None)
			d.autoX = auto == Enum.AutomaticSize.X or auto == Enum.AutomaticSize.XY
			if node:IsA("TextLabel") or node:IsA("TextButton") then
				d.text = {
					value = prop(node, "Text", ""), size = prop(node, "TextSize", 14), scaled = prop(node, "TextScaled", false),
					color = c3(prop(node, "TextColor3", Color3.new(0, 0, 0))), transp = prop(node, "TextTransparency", 0),
					font = fonte(prop(node, "FontFace", roblox.Font.new("rbxasset://fonts/families/Montserrat.json"))),
					alignX = prop(node, "TextXAlignment", Enum.TextXAlignment.Center).Name, alignY = prop(node, "TextYAlignment", Enum.TextYAlignment.Center).Name,
					rich = prop(node, "RichText", false), wrapped = prop(node, "TextWrapped", false),
				}
			elseif node:IsA("ImageLabel") or node:IsA("ImageButton") then
				local image = prop(node, "Image", "")
				local numero = if string.find(image, "^rbxthumb://") then AMIGO else tonumber(string.match(image, "(%d+)"))
				if numero then
					imagens[numero] = true
				end
				d.image = { id = numero, color = c3(prop(node, "ImageColor3", Color3.new(1, 1, 1))), transp = prop(node, "ImageTransparency", 0),
					scale = prop(node, "ScaleType", Enum.ScaleType.Stretch).Name, tile = u2(prop(node, "TileSize", UDim2.fromScale(1, 1))) }
			elseif node:IsA("CanvasGroup") then
				d.group = { transp = prop(node, "GroupTransparency", 0) }
			elseif node:IsA("ViewportFrame") then
				-- O Lune não guarda a referência CurrentCamera; a câmera é a filha "Camera" da vitrine (no jogo, a mesma).
				local camera = prop(node, "CurrentCamera", nil) or node:FindFirstChildOfClass("Camera")
				local partes = {}
				for _, parte in node:GetDescendants() do
					if parte:IsA("BasePart") and prop(parte, "Transparency", 0) < 1 then
						local forma = if parte:IsA("WedgePart") then "Wedge" elseif parte:IsA("Part") then prop(parte, "Shape", Enum.PartType.Block).Name else "Block"
						table.insert(partes, { shape = forma, size = { parte.Size.X, parte.Size.Y, parte.Size.Z }, cf = { parte.CFrame:GetComponents() },
							color = c3(parte.Color), material = parte.Material.Name, transp = prop(parte, "Transparency", 0),
							prisma = parte:GetAttribute("Prisma") == true })
					end
				end
				d.viewport = { ambient = c3(prop(node, "Ambient", Color3.fromRGB(200, 200, 200))), light = c3(prop(node, "LightColor", Color3.new(1, 1, 1))),
					dir = { node.LightDirection.X, node.LightDirection.Y, node.LightDirection.Z },
					camera = camera and { cf = { camera.CFrame:GetComponents() }, fov = camera.FieldOfView } or nil, parts = partes }
			end
		end
		for _, child in node:GetChildren() do
			local classe = child.ClassName
			if classe == "UICorner" then
				d.corner = { child.CornerRadius.Scale, child.CornerRadius.Offset }
			elseif classe == "UIStroke" then
				if prop(child, "Enabled", true) then
					local cor = c3(child.Color)
					local grad = child:FindFirstChildOfClass("UIGradient")
					if grad then
						cor = c3(grad.Color.Keypoints[1].Value)
					end
					table.insert(d.strokes, { color = cor, thickness = child.Thickness, transp = child.Transparency, mode = child.ApplyStrokeMode.Name })
				end
			elseif classe == "UIGradient" then
				if prop(child, "Enabled", true) then
					d.gradient = { color = corSeq(child.Color), transp = numSeq(child.Transparency), rot = child.Rotation,
						offset = { child.Offset.X, child.Offset.Y } }
				end
			elseif classe == "UIScale" then
				d.scale = child.Scale
			elseif classe == "UIPadding" then
				d.padding = { child.PaddingLeft.Scale, child.PaddingLeft.Offset, child.PaddingRight.Scale, child.PaddingRight.Offset,
					child.PaddingTop.Scale, child.PaddingTop.Offset, child.PaddingBottom.Scale, child.PaddingBottom.Offset }
			elseif classe == "UIListLayout" then
				d.layout = { kind = "list", dir = child.FillDirection.Name, pad = { child.Padding.Scale, child.Padding.Offset },
					h = child.HorizontalAlignment.Name, v = child.VerticalAlignment.Name }
			elseif classe == "UIGridLayout" then
				d.layout = { kind = "grid", cell = u2(child.CellSize), gap = u2(child.CellPadding) }
			elseif classe == "UITextSizeConstraint" then
				d.textMax, d.textMin = child.MaxTextSize, child.MinTextSize
			elseif child:IsA("GuiObject") then
				table.insert(d.children, exportar(child))
			end
		end
		return d
	end
	M.exportar = exportar
	return M
end
