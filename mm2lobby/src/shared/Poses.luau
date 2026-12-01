--!nonstrict
-- Poses feitas à mão por cima das animações do Roblox (no cliente): golpe de faca, faca lançada, mira e tranco do
-- revólver, o aperto no boneco de neve e o jeito de carregar o boneco (os dois braços em volta dele, como no desenho).
-- Motor6D.Transform não replica, então cada cliente desenha para todos os personagens e todo mundo vê igual.
-- O Animator reescreve Transform a cada quadro antes do RunService.Stepped; por isso as poses são escritas no Stepped
-- (escritas no RenderStepped, a animação apagava tudo e nada aparecia). Funciona em R15 (ombro, cotovelo e cintura) e R6.
-- Ângulos em graus, no espaço do tronco: frente = levanta o braço para a frente, lado = abre (+) ou fecha (-),
-- giro = torce o braço, cotovelo = dobra o antebraço para a frente. O braço esquerdo é o espelho do direito.
local Poses = {}
local R = math.rad

local ZERO = { frente = 0, lado = 0, giro = 0, cotovelo = 0 }
local function b(frente, lado, giro, cotovelo)
	return { frente = frente, lado = lado, giro = giro or 0, cotovelo = cotovelo or 0 }
end

-- Ações: chaves no tempo (s). D = braço direito, E = esquerdo (nil = não mexe), cintura = giro do tronco, peso =
-- quanto a pose manda sobre a animação. "aditivo" soma por cima do que já está (tranco do tiro).
Poses.ACOES = {
	golpe = {
		duracao = 0.38,
		chaves = {
			{ t = 0, D = ZERO, cintura = 0, peso = 0 },
			{ t = 0.09, D = b(150, 28, -20, 85), cintura = 20, peso = 1 },
			{ t = 0.18, D = b(38, -42, 25, 8), cintura = -24, peso = 1 },
			{ t = 0.28, D = b(48, -30, 15, 22), cintura = -12, peso = 1 },
			{ t = 0.38, D = ZERO, cintura = 0, peso = 0 },
		},
	},
	lancar = {
		duracao = 0.5,
		chaves = {
			{ t = 0, D = ZERO, cintura = 0, peso = 0 },
			{ t = 0.16, D = b(172, 18, 0, 105), cintura = 26, peso = 1 },
			{ t = 0.25, D = b(72, -14, 0, 0), cintura = -26, peso = 1 },
			{ t = 0.36, D = b(42, -22, 0, 12), cintura = -14, peso = 1 },
			{ t = 0.5, D = ZERO, cintura = 0, peso = 0 },
		},
	},
	-- Tiro: o braço direito estica e aponta para o alvo (peso = quanto aponta); D é o tranco somado por cima.
	tiro = {
		duracao = 0.6,
		apontar = true,
		chaves = {
			{ t = 0, D = ZERO, cintura = 0, peso = 0 },
			{ t = 0.05, D = ZERO, cintura = 0, peso = 1 },
			{ t = 0.09, D = b(16, 0, 0, 0), cintura = 0, peso = 1 },
			{ t = 0.22, D = ZERO, cintura = 0, peso = 1 },
			{ t = 0.45, D = ZERO, cintura = 0, peso = 1 },
			{ t = 0.6, D = ZERO, cintura = 0, peso = 0 },
		},
	},
	-- Aperto no Bob: os dois braços espremem o boneco para dentro (e ele cospe o nariz).
	boneco = {
		duracao = 0.42,
		aditivo = true,
		chaves = {
			{ t = 0, D = ZERO, E = ZERO, cintura = 0, peso = 1 },
			{ t = 0.06, D = b(6, -16, 0, 22), E = b(6, -16, 0, 22), cintura = 0, peso = 1 },
			{ t = 0.14, D = b(4, -10, 0, 14), E = b(4, -10, 0, 14), cintura = 0, peso = 1 },
			{ t = 0.42, D = ZERO, E = ZERO, cintura = 0, peso = 1 },
		},
	},
}
-- Carregando o Bob: braços descem pelos lados dele, um pouco para a frente, com os antebraços segurando a bola do meio.
Poses.CARREGAR = { D = b(22, -6, 18, 60), E = b(22, -6, 18, 60) }

local function suave(x: number): number
	return x * x * (3 - 2 * x)
end
local function misturar(a, c, t: number)
	if not a or not c then
		return a or c
	end
	return {
		frente = a.frente + (c.frente - a.frente) * t, lado = a.lado + (c.lado - a.lado) * t, giro = a.giro + (c.giro - a.giro) * t,
		cotovelo = a.cotovelo + (c.cotovelo - a.cotovelo) * t,
	}
end

-- Pose da ação no instante t: { D, E, cintura, peso, aditivo }.
function Poses.quadro(nome: string, t: number)
	local acao = Poses.ACOES[nome]
	local chaves = acao.chaves
	local a, c = chaves[1], chaves[#chaves]
	for i = 1, #chaves - 1 do
		if t >= chaves[i].t and t <= chaves[i + 1].t then
			a, c = chaves[i], chaves[i + 1]
			break
		end
	end
	local k = if c.t > a.t then suave(math.clamp((t - a.t) / (c.t - a.t), 0, 1)) else 1
	return {
		D = misturar(a.D, c.D, k), E = misturar(a.E, c.E, k), cintura = a.cintura + (c.cintura - a.cintura) * k,
		peso = a.peso + (c.peso - a.peso) * k, aditivo = acao.aditivo == true, apontar = acao.apontar == true,
	}
end

-- Rotação do ombro (no espaço do tronco) e do cotovelo (no espaço do braço). lado: 1 direito, -1 esquerdo.
function Poses.ombro(p, lado: number): CFrame
	return CFrame.Angles(0, 0, R(p.lado * lado)) * CFrame.Angles(R(p.frente), 0, 0) * CFrame.Angles(0, R(p.giro * lado), 0)
end
function Poses.cotovelo(p): CFrame
	return CFrame.Angles(R(p.cotovelo), 0, 0)
end
function Poses.cintura(graus: number): CFrame
	return CFrame.Angles(0, R(graus), 0)
end

-- =====================================================================================================================
-- Aplicação nos personagens (só roda no cliente; o módulo pode ser carregado em ferramentas sem o "game").
-- =====================================================================================================================
local ativos = {} -- [personagem] = { nome, inicio }
local mexidos = {} -- [personagem] = true (juntas com pose escrita)
local memoria = setmetatable({}, { __mode = "k" }) -- [junta] = { escrito, base }
local ligado = false

local function juntas(personagem: Model)
	local function m(pai: string, nome: string)
		local p = personagem:FindFirstChild(pai)
		local j = p and p:FindFirstChild(nome)
		return if j and j:IsA("Motor6D") then j else nil
	end
	if personagem:FindFirstChild("UpperTorso") then
		return { ombroD = m("RightUpperArm", "RightShoulder"), ombroE = m("LeftUpperArm", "LeftShoulder"), cotD = m("RightLowerArm", "RightElbow"),
			cotE = m("LeftLowerArm", "LeftElbow"), cintura = m("UpperTorso", "Waist") }
	end
	return { ombroD = m("Torso", "Right Shoulder"), ombroE = m("Torso", "Left Shoulder") }
end

-- A animação do Roblox reescreve Transform a cada passo; se não reescreveu, vale a base guardada.
local function baseDe(j: Motor6D): CFrame
	local mem = memoria[j]
	if mem and j.Transform == mem.escrito then
		return mem.base
	end
	return j.Transform
end
-- Rotação no espaço do pai convertida para o Transform da junta (gira em volta do pivô).
local function emJunta(j: Motor6D, rot: CFrame): CFrame
	local r0 = j.C0 - j.C0.Position
	return r0:Inverse() * rot * r0
end
-- Rotação (no espaço do pai da junta) que leva o braço pendurado (-Y) a apontar para o ponto "alvo" do mundo.
function Poses.apontar(paiCFrame: CFrame, c0: CFrame, alvo: Vector3): CFrame?
	local ombro = (paiCFrame * c0).Position
	local d = paiCFrame:VectorToObjectSpace(alvo - ombro)
	if d.Magnitude < 0.5 then
		return nil
	end
	d = d.Unit
	local baixo = Vector3.new(0, -1, 0)
	local eixo = baixo:Cross(d)
	local cosA = math.clamp(baixo:Dot(d), -1, 1)
	if eixo.Magnitude < 1e-4 then
		return if cosA > 0 then CFrame.identity else CFrame.Angles(math.pi, 0, 0)
	end
	return CFrame.fromAxisAngle(eixo.Unit, math.acos(cosA))
end
local function escrever(j: Motor6D?, final: CFrame?, base: CFrame?)
	if j and final then
		j.Transform = final
		memoria[j] = { escrito = final, base = base }
	end
end
local function soltar(personagem: Model)
	local js = juntas(personagem)
	for _, j in js do
		local mem = memoria[j]
		if mem and j.Transform == mem.escrito then
			j.Transform = mem.base
		end
		memoria[j] = nil
	end
end

local function quadroPersonagem(personagem: Model, agora: number)
	local js = juntas(personagem)
	local carregando = personagem:GetAttribute("Boneco") == true
	local acao = ativos[personagem]
	local q = nil
	if acao then
		local t = agora - acao.inicio
		if t > Poses.ACOES[acao.nome].duracao then
			ativos[personagem] = nil
			acao = nil
		else
			q = Poses.quadro(acao.nome, t)
		end
	end
	if not carregando and not q then
		return false
	end
	local function junta(j: Motor6D?, alvoCarregar: CFrame?, alvoAcao: CFrame?)
		if not j then
			return
		end
		local base = baseDe(j)
		local final = base
		if alvoCarregar then
			final = emJunta(j, alvoCarregar)
		end
		if alvoAcao and q then
			if q.aditivo then
				final = final * emJunta(j, CFrame.identity:Lerp(alvoAcao, q.peso))
			else
				final = final:Lerp(emJunta(j, alvoAcao), q.peso)
			end
		end
		escrever(j, final, base)
	end
	local C = Poses.CARREGAR
	-- Mira: o ombro direito vai da pose atual até apontar para o alvo, com o tranco somado em cima.
	local ombroD = js.ombroD
	local mira = if q and q.apontar and acao and acao.alvo and ombroD and ombroD.Part0
		then Poses.apontar(ombroD.Part0.CFrame, ombroD.C0, acao.alvo)
		else nil
	if mira and ombroD and q then
		local base = baseDe(ombroD)
		local final = if carregando then emJunta(ombroD, Poses.ombro(C.D, 1)) else base
		final = emJunta(ombroD, Poses.ombro(q.D, 1)) * final:Lerp(emJunta(ombroD, mira), q.peso)
		escrever(ombroD, final, base)
	else
		junta(ombroD, if carregando then Poses.ombro(C.D, 1) else nil, q and q.D and Poses.ombro(q.D, 1))
	end
	junta(js.ombroE, if carregando then Poses.ombro(C.E, -1) else nil, q and q.E and Poses.ombro(q.E, -1))
	junta(js.cotD, if carregando then Poses.cotovelo(C.D) else nil, q and q.D and Poses.cotovelo(q.D))
	junta(js.cotE, if carregando then Poses.cotovelo(C.E) else nil, q and q.E and Poses.cotovelo(q.E))
	if q and q.cintura ~= 0 then
		junta(js.cintura, nil, Poses.cintura(q.cintura))
	end
	return true
end

local function ligar()
	if ligado then
		return
	end
	ligado = true
	local Players = game:GetService("Players")
	game:GetService("RunService").Stepped:Connect(function()
		local agora = os.clock()
		local vistos = {}
		for _, outro in Players:GetPlayers() do
			local c = outro.Character
			if c then
				vistos[c] = true
				if quadroPersonagem(c, agora) then
					mexidos[c] = true
				elseif mexidos[c] then
					mexidos[c] = nil
					soltar(c)
				end
			end
		end
		for c in mexidos do
			if not vistos[c] then
				mexidos[c] = nil
			end
		end
	end)
end

-- Começa uma ação no personagem (golpe, lancar, tiro, boneco). alvo: ponto do mundo para onde o braço aponta (tiro).
function Poses.tocar(personagem: Model?, nome: string, alvo: Vector3?)
	if not personagem or not Poses.ACOES[nome] then
		return
	end
	ligar()
	ativos[personagem] = { nome = nome, inicio = os.clock(), alvo = if typeof(alvo) == "Vector3" then alvo else nil }
end
-- Liga o laço para quem carrega o Bob (atributo "Boneco" no personagem, posto pelo servidor).
function Poses.iniciar()
	ligar()
end

return Poses
