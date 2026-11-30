--!strict
-- Bancos: cada assento (peça Seat com a tag Lobby_Assento, posta na montagem do mapa) ganha um prompt "Sentar".
-- O assento não reage ao toque (CanTouch desligado), então ninguém senta sem querer passando perto; pular levanta.
local CollectionService = game:GetService("CollectionService")

local Assentos = {}

function Assentos.iniciar(ctx)
	for _, assento in CollectionService:GetTagged(ctx.Config.Tags.Bench) do
		if assento:IsA("Seat") then
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Sentar"
			prompt.ObjectText = "Banco"
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 6
			prompt.RequiresLineOfSight = false
			prompt.Parent = assento
			prompt.Triggered:Connect(function(player)
				local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if humanoid and humanoid.Health > 0 and not humanoid.Sit and assento.Occupant == nil then
					assento:Sit(humanoid)
				end
			end)
			assento:GetPropertyChangedSignal("Occupant"):Connect(function()
				prompt.Enabled = assento.Occupant == nil
			end)
		end
	end
end

return Assentos
