--!strict
-- Catálogo de facas e revólveres, raridades e baús do lobby. Puro (sem serviços do Roblox): o servidor usa
-- para sortear e validar, o cliente para mostrar, e tests/itens_test.luau confere as chances.

local rgb = Color3.fromRGB

export type Visual = { lamina: Color3, cabo: Color3, detalhe: Color3, material: string, brilho: Color3? }
export type Item = { id: string, nome: string, tipo: string, raridade: string, visual: Visual, padrao: boolean? }

local Itens = {}

Itens.RARIDADES = {
	{ id = "comum", nome = "Comum", cor = rgb(167, 163, 174) },
	{ id = "incomum", nome = "Incomum", cor = rgb(79, 192, 122) },
	{ id = "raro", nome = "Raro", cor = rgb(76, 141, 240) },
	{ id = "epico", nome = "Épico", cor = rgb(170, 96, 240) },
	{ id = "lendario", nome = "Lendário", cor = rgb(240, 181, 58) },
	{ id = "prisma", nome = "Prisma", cor = rgb(255, 120, 200), prisma = true },
}
Itens.ORDEM = {}
Itens.RARIDADE = {}
for index, raridade in Itens.RARIDADES do
	Itens.ORDEM[raridade.id] = index
	Itens.RARIDADE[raridade.id] = raridade
end

local function v(lamina, cabo, detalhe, material, brilho): Visual
	return { lamina = lamina, cabo = cabo, detalhe = detalhe, material = material, brilho = brilho }
end

local STEEL, BRASS, WALNUT, IVORY, INK = rgb(196, 200, 208), rgb(201, 160, 82), rgb(92, 58, 36), rgb(232, 222, 200), rgb(24, 22, 28)

Itens.LISTA = {
	-- Iniciais (todo mundo tem; não entram em troca).
	{ id = "faca_cozinha", nome = "Faca de Cozinha", tipo = "faca", raridade = "comum", padrao = true, visual = v(STEEL, WALNUT, STEEL, "Metal") },
	{ id = "revolver_servico", nome = "Revólver de Serviço", tipo = "arma", raridade = "comum", padrao = true, visual = v(rgb(70, 72, 80), WALNUT, STEEL, "Metal") },
	-- Comuns
	{ id = "faca_abridor", nome = "Abridor de Cartas", tipo = "faca", raridade = "comum", visual = v(rgb(214, 214, 220), BRASS, BRASS, "Metal") },
	{ id = "faca_mordomo", nome = "Faca do Mordomo", tipo = "faca", raridade = "comum", visual = v(STEEL, INK, rgb(150, 150, 160), "Metal") },
	{ id = "arma_bolso", nome = "Revólver de Bolso", tipo = "arma", raridade = "comum", visual = v(rgb(120, 122, 130), IVORY, STEEL, "Metal") },
	{ id = "arma_guarda", nome = "Pistola do Guarda-Noturno", tipo = "arma", raridade = "comum", visual = v(rgb(54, 60, 70), rgb(70, 46, 30), rgb(120, 120, 128), "Metal") },
	-- Incomuns
	{ id = "faca_navalha", nome = "Navalha Vitoriana", tipo = "faca", raridade = "incomum", visual = v(rgb(220, 224, 232), IVORY, BRASS, "Metal") },
	{ id = "faca_jardim", nome = "Tesoura de Poda", tipo = "faca", raridade = "incomum", visual = v(rgb(170, 176, 160), rgb(46, 84, 58), rgb(60, 120, 80), "Metal") },
	{ id = "arma_duelo", nome = "Pistola de Duelo", tipo = "arma", raridade = "incomum", visual = v(rgb(150, 116, 64), WALNUT, BRASS, "Metal") },
	{ id = "arma_latao", nome = "Bacamarte de Latão", tipo = "arma", raridade = "incomum", visual = v(BRASS, rgb(80, 50, 30), rgb(150, 110, 50), "Metal") },
	-- Raros
	{ id = "faca_prata", nome = "Adaga de Prata", tipo = "faca", raridade = "raro", visual = v(rgb(236, 240, 248), rgb(40, 50, 80), rgb(120, 170, 255), "Metal", rgb(120, 170, 255)) },
	{ id = "faca_corvo", nome = "Lâmina do Corvo", tipo = "faca", raridade = "raro", visual = v(rgb(40, 42, 52), INK, rgb(90, 110, 160), "Metal") },
	{ id = "arma_gravado", nome = "Revólver Gravado", tipo = "arma", raridade = "raro", visual = v(rgb(210, 214, 224), rgb(30, 40, 70), rgb(90, 140, 240), "Metal", rgb(90, 140, 240)) },
	{ id = "arma_neblina", nome = "Revólver Neblina", tipo = "arma", raridade = "raro", visual = v(rgb(150, 170, 190), rgb(60, 70, 90), rgb(180, 210, 230), "Glass") },
	-- Épicos
	{ id = "faca_rubi", nome = "Punhal Rubi", tipo = "faca", raridade = "epico", visual = v(rgb(200, 30, 60), rgb(30, 20, 26), BRASS, "Glass", rgb(255, 50, 90)) },
	{ id = "faca_ametista", nome = "Adaga Ametista", tipo = "faca", raridade = "epico", visual = v(rgb(160, 90, 230), INK, rgb(210, 160, 255), "Glass", rgb(190, 120, 255)) },
	{ id = "arma_rubi", nome = "Revólver Rubi", tipo = "arma", raridade = "epico", visual = v(rgb(180, 26, 50), rgb(26, 18, 22), BRASS, "Metal", rgb(255, 60, 90)) },
	{ id = "arma_violeta", nome = "Pistola Violeta", tipo = "arma", raridade = "epico", visual = v(rgb(110, 60, 180), INK, rgb(200, 150, 255), "Metal", rgb(180, 110, 255)) },
	-- Lendários
	{ id = "faca_lua", nome = "Foice Lunar", tipo = "faca", raridade = "lendario", visual = v(rgb(220, 236, 255), rgb(30, 34, 60), rgb(255, 230, 150), "Neon", rgb(200, 225, 255)) },
	{ id = "faca_ouro", nome = "Lâmina do Barão", tipo = "faca", raridade = "lendario", visual = v(rgb(250, 200, 80), rgb(60, 20, 20), rgb(255, 236, 170), "Metal", rgb(255, 210, 110)) },
	{ id = "arma_ouro", nome = "Revólver do Barão", tipo = "arma", raridade = "lendario", visual = v(rgb(246, 196, 76), rgb(70, 24, 24), rgb(255, 236, 170), "Metal", rgb(255, 210, 110)) },
	{ id = "arma_eclipse", nome = "Revólver Eclipse", tipo = "arma", raridade = "lendario", visual = v(rgb(30, 26, 40), rgb(14, 12, 18), rgb(255, 170, 60), "Metal", rgb(255, 150, 50)) },
	-- Prisma (a cor gira no cliente)
	{ id = "faca_prisma", nome = "Lâmina Prisma", tipo = "faca", raridade = "prisma", visual = v(rgb(255, 255, 255), INK, rgb(255, 255, 255), "Neon", rgb(255, 255, 255)) },
	{ id = "arma_prisma", nome = "Revólver Prisma", tipo = "arma", raridade = "prisma", visual = v(rgb(255, 255, 255), INK, rgb(255, 255, 255), "Neon", rgb(255, 255, 255)) },
} :: { Item }

Itens.POR_ID = {} :: { [string]: Item }
for _, item in Itens.LISTA do
	Itens.POR_ID[item.id] = item
end
Itens.PADRAO = { faca = "faca_cozinha", arma = "revolver_servico" }

-- Baús: preço em moedas do jogo e chance (%) de cada raridade. As chances aparecem na tela antes de abrir.
Itens.BAUS = {
	{ id = "comum", nome = "Baú Comum", preco = 200, chances = { comum = 70, incomum = 25, raro = 5 } },
	{ id = "raro", nome = "Baú Raro", preco = 500, chances = { incomum = 50, raro = 38, epico = 10, lendario = 2 } },
	{ id = "lendario", nome = "Baú Lendário", preco = 1200, chances = { raro = 45, epico = 38, lendario = 15, prisma = 2 } },
	{ id = "prisma", nome = "Baú Prisma", preco = 2500, chances = { epico = 50, lendario = 40, prisma = 10 } },
}
Itens.BAU = {}
for _, bau in Itens.BAUS do
	Itens.BAU[bau.id] = bau
end

-- Itens que podem sair de um baú numa raridade (os iniciais nunca saem).
function Itens.daRaridade(raridade: string): { Item }
	local lista = {}
	for _, item in Itens.LISTA do
		if item.raridade == raridade and not item.padrao then
			table.insert(lista, item)
		end
	end
	return lista
end

-- Sorteio: primeiro a raridade pelas chances, depois um item dela. `aleatorio()` devolve [0, 1).
function Itens.sortear(bauId: string, aleatorio: () -> number): Item?
	local bau = Itens.BAU[bauId]
	if not bau then
		return nil
	end
	local total = 0
	for _, chance in bau.chances do
		total += chance
	end
	local alvo = aleatorio() * total
	local escolhida = nil
	for _, raridade in Itens.RARIDADES do
		local chance = bau.chances[raridade.id]
		if chance then
			if alvo < chance then
				escolhida = raridade.id
				break
			end
			alvo -= chance
		end
	end
	escolhida = escolhida or Itens.RARIDADES[1].id
	local lista = Itens.daRaridade(escolhida)
	if #lista == 0 then
		return nil
	end
	return lista[math.clamp(math.floor(aleatorio() * #lista) + 1, 1, #lista)]
end

return Itens
