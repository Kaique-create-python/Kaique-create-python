--!nonstrict
-- Um Roblox de mentira, do tamanho certo para rodar os scripts do lobby no Lune: instâncias com eventos, serviços
-- (Players, TweenService, RunService...), relógio virtual com task.wait/delay/spawn/defer e require de ModuleScripts
-- que apontam para os arquivos do repositório. Toda propriedade escrita é conferida numa instância real do Lune
-- (nome e tipo vêm do banco de reflexão do Roblox): um nome errado quebra o teste em vez de quebrar no jogo.
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local fs = require("@lune/fs")

local Enum = roblox.Enum
local Mundo = {}
Mundo.erros = {} -- erros de scripts (com rastro)
Mundo.avisos = {} -- warn()
Mundo.pedidos = {} -- RemoteEvent:FireServer
Mundo.sons = {} -- Sound:Play (SoundId)
Mundo.EPOCA = 1795996800 -- 30/11/2026 00:00 UTC
local relogio = 0

-- =====================================================================================================
-- Agenda (task.*) e sinais
-- =====================================================================================================
local fila = {}
local adiados = {}
local cancelados = setmetatable({}, { __mode = "k" })

local function retomar(co: thread, ...)
	if cancelados[co] or coroutine.status(co) ~= "suspended" then
		return
	end
	local ok, erro = coroutine.resume(co, ...)
	if not ok then
		local rastro = debug.traceback(co, tostring(erro))
		table.insert(Mundo.erros, rastro)
		print("[sim] ERRO: " .. rastro)
	end
end
Mundo.retomar = retomar

local tarefas = {}
local function fio(f): thread
	return if type(f) == "thread" then f else coroutine.create(f)
end
function tarefas.spawn(f, ...)
	local co = fio(f)
	retomar(co, ...)
	return co
end
function tarefas.defer(f, ...)
	local co = fio(f)
	table.insert(adiados, { co = co, args = table.pack(...) })
	return co
end
function tarefas.delay(t: number?, f, ...)
	local co = fio(f)
	table.insert(fila, { quando = relogio + (t or 0), co = co, args = table.pack(...) })
	return co
end
function tarefas.wait(t: number?)
	local co = coroutine.running()
	local inicio = relogio
	table.insert(fila, { quando = relogio + math.max(t or 0, 1 / 60), co = co, espera = inicio })
	coroutine.yield()
	return relogio - inicio
end
function tarefas.cancel(co: thread)
	cancelados[co] = true
end
Mundo.task = tarefas

local function rodarAgenda()
	local prontos = {}
	for i = #fila, 1, -1 do
		if fila[i].quando <= relogio + 1e-9 then
			table.insert(prontos, table.remove(fila, i))
		end
	end
	table.sort(prontos, function(a, b)
		return a.quando < b.quando
	end)
	for _, e in prontos do
		if e.espera then
			retomar(e.co, relogio - e.espera)
		else
			retomar(e.co, table.unpack(e.args, 1, e.args.n))
		end
	end
	while #adiados > 0 do
		local lote = adiados
		adiados = {}
		for _, e in lote do
			retomar(e.co, table.unpack(e.args, 1, e.args.n))
		end
	end
end

local Conexao = {}
Conexao.__index = Conexao
function Conexao:Disconnect()
	self.Connected = false
end

local Sinal = {}
Sinal.__index = Sinal
function Sinal.novo(nome: string)
	return setmetatable({ nome = nome, conexoes = {}, esperando = {} }, Sinal)
end
function Sinal:Connect(fn)
	assert(type(fn) == "function", "Connect precisa de uma função (" .. self.nome .. ")")
	local c = setmetatable({ Connected = true, fn = fn }, Conexao)
	table.insert(self.conexoes, c)
	return c
end
function Sinal:Once(fn)
	local c
	c = self:Connect(function(...)
		c:Disconnect()
		fn(...)
	end)
	return c
end
function Sinal:Wait()
	table.insert(self.esperando, coroutine.running())
	return coroutine.yield()
end
function Sinal:Fire(...)
	local vivas = {}
	for _, c in self.conexoes do
		if c.Connected then
			table.insert(vivas, c)
		end
	end
	self.conexoes = vivas
	for _, c in table.clone(vivas) do
		if c.Connected then
			retomar(coroutine.create(c.fn), ...)
		end
	end
	local esperando = self.esperando
	self.esperando = {}
	for _, co in esperando do
		retomar(co, ...)
	end
end
function Sinal:DesligarTudo()
	for _, c in self.conexoes do
		c.Connected = false
	end
	self.conexoes = {}
end
Mundo.Sinal = Sinal

-- =====================================================================================================
-- Instâncias
-- =====================================================================================================
local INTERNO = newproxy(false)
local Fake = {}
local function ehFake(x): boolean
	return type(x) == "table" and getmetatable(x) == Fake
end
Mundo.ehFake = ehFake

local padroes, validadores = {}, {}
local function real(cache, classe: string)
	local p = cache[classe]
	if p == nil then
		local ok, inst = pcall(roblox.Instance.new, classe)
		p = if ok then inst else false
		cache[classe] = p
	end
	return p
end

local function isA(d, classe: string): boolean
	if d.classe == classe then
		return true
	end
	local p = real(padroes, d.classe)
	if p then
		local ok, r = pcall(p.IsA, p, classe)
		return ok and r == true
	end
	return false
end

-- Valores que o Lune não tem padrão no banco de reflexão.
local INICIAIS = {
	Humanoid = { Health = 100, MaxHealth = 100, WalkSpeed = 16, JumpPower = 50, HipHeight = 2, PlatformStand = false },
	Player = { UserId = 1, DisplayName = "Jogador", AccountAge = 30 },
}

local function ler(d, chave: string)
	if chave == "Parent" then
		return true, d.pai
	elseif chave == "Name" then
		return true, d.nome
	elseif chave == "ClassName" then
		return true, d.classe
	end
	local v = d.props[chave]
	if v ~= nil then
		return true, v
	end
	if d.nulos[chave] then
		return true, nil
	end
	if d.basePart and (chave == "AssemblyLinearVelocity" or chave == "AssemblyAngularVelocity") then
		return true, roblox.Vector3.zero
	end
	if chave == "Position" and d.basePart then
		return true, (d.props.CFrame or roblox.CFrame.new()).Position
	end
	if d.classe == "Attachment" and (chave == "WorldPosition" or chave == "WorldCFrame") then
		local pai = d.pai and rawget(d.pai, INTERNO)
		local base = if pai and pai.basePart then (pai.props.CFrame or roblox.CFrame.new()) else roblox.CFrame.new()
		local mundo = base * (d.props.CFrame or roblox.CFrame.new())
		return true, if chave == "WorldPosition" then mundo.Position else mundo
	end
	local p = real(padroes, d.classe)
	if p then
		local ok, valor = pcall(function()
			return p[chave]
		end)
		if ok then
			if typeof(valor) == "Instance" then
				return true, nil
			end
			return true, valor
		end
		if string.find(tostring(valor), "missing default value", 1, true) then
			return true, nil
		end
	end
	return false
end

-- Propriedades que existem no Roblox mas o Lune não lê (o banco dele acha CurrentCamera só no Workspace).
local SEM_LEITURA = { ViewportFrame = { CurrentCamera = true } }

local function validar(d, chave: string, valor)
	local v = real(validadores, d.classe)
	if not v or (SEM_LEITURA[d.classe] and SEM_LEITURA[d.classe][chave]) then
		return
	end
	if valor == nil or ehFake(valor) then
		local ok, erro = pcall(function()
			return v[chave]
		end)
		if not ok and string.find(tostring(erro), "is not a valid member", 1, true) then
			error(string.format("%s não é propriedade de %s", chave, d.classe), 3)
		end
		return
	end
	local ok, erro = pcall(function()
		v[chave] = valor
	end)
	if not ok then
		local primeira = string.match(tostring(erro), "LuaError%(\n?([^\n]+)") or tostring(erro)
		error(string.format("%s.%s = %s (%s): %s", d.classe, chave, tostring(valor), typeof(valor), primeira), 3)
	end
end

local function sinal(self, nome: string)
	local d = rawget(self, INTERNO)
	local s = d.sinais[nome]
	if not s then
		s = Sinal.novo(nome)
		d.sinais[nome] = s
	end
	return s
end

local function definirPai(self, d, novo)
	if d.destruido and novo ~= nil then
		error("The Parent property of " .. d.nome .. " is locked, current parent: NULL, new parent " .. tostring(novo), 3)
	end
	if novo ~= nil and not ehFake(novo) then
		error("Parent precisa ser uma Instance (veio " .. typeof(novo) .. ")", 3)
	end
	if d.pai == novo then
		return
	end
	-- Jogador saindo de Players: PlayerRemoving antes de sair (como no Roblox).
	if d.classe == "Player" and d.pai and rawget(d.pai, INTERNO).classe == "Players" then
		local saindo = rawget(d.pai, INTERNO).sinais.PlayerRemoving
		if saindo then
			saindo:Fire(self)
		end
	end
	local function lista(inst)
		local todos = { inst }
		local function descer(x)
			for _, f in rawget(x, INTERNO).filhos do
				table.insert(todos, f)
				descer(f)
			end
		end
		descer(inst)
		return todos
	end
	local function avisarAncestrais(pai, nome)
		local a = pai
		while a do
			local sinalA = rawget(a, INTERNO).sinais[nome]
			if sinalA then
				for _, x in lista(self) do
					sinalA:Fire(x)
				end
			end
			a = rawget(a, INTERNO).pai
		end
	end
	local antigo = d.pai
	if antigo then
		avisarAncestrais(antigo, "DescendantRemoving")
		local irmaos = rawget(antigo, INTERNO).filhos
		local i = table.find(irmaos, self)
		if i then
			table.remove(irmaos, i)
		end
	end
	d.pai = novo
	if antigo then
		local removido = rawget(antigo, INTERNO).sinais.ChildRemoved
		if removido then
			removido:Fire(self)
		end
	end
	if novo then
		table.insert(rawget(novo, INTERNO).filhos, self)
		if d.classe == "Player" and rawget(novo, INTERNO).classe == "Players" then
			local entrou = rawget(novo, INTERNO).sinais.PlayerAdded
			if entrou then
				entrou:Fire(self)
			end
		end
		local filho = rawget(novo, INTERNO).sinais.ChildAdded
		if filho then
			filho:Fire(self)
		end
		avisarAncestrais(novo, "DescendantAdded")
	end
	local s = d.sinais["prop:Parent"]
	if s then
		s:Fire()
	end
	if d.sinais.AncestryChanged then
		d.sinais.AncestryChanged:Fire(self, novo)
	end
end

local ESPECIAIS = {} -- { { classe, metodos } }, procurados por IsA
local function especial(classe: string, metodos)
	table.insert(ESPECIAIS, { classe = classe, metodos = metodos })
end

local EVENTOS = {}
for _, nome in {
	"Activated", "MouseEnter", "MouseLeave", "MouseButton1Down", "MouseButton1Up", "MouseButton1Click", "Changed", "Event", "Triggered",
	"CharacterAdded", "CharacterRemoving", "PlayerAdded", "PlayerRemoving", "InputBegan", "InputEnded", "InputChanged", "RenderStepped",
	"Heartbeat", "Stepped", "PreSimulation", "PostSimulation", "PreRender", "OnClientEvent", "OnServerEvent", "ChildAdded", "ChildRemoved",
	"DescendantAdded", "DescendantRemoving", "Loaded", "Died", "AncestryChanged", "Destroying", "Ended", "Played", "FocusLost", "PromptTriggered",
	"PromptShown", "PromptHidden", "Touched", "TouchEnded", "StateChanged", "Running", "Seated", "MoveToFinished", "Equipped", "Unequipped",
} do
	EVENTOS[nome] = true
end

local METODOS = {}

Fake.__index = function(self, chave)
	local d = rawget(self, INTERNO)
	local m = METODOS[chave]
	if m then
		return m
	end
	for _, e in ESPECIAIS do
		local f = e.metodos[chave]
		if f and isA(d, e.classe) then
			return f
		end
	end
	if EVENTOS[chave] then
		return sinal(self, chave)
	end
	local ok, v = ler(d, chave)
	if ok then
		return v
	end
	for _, filho in d.filhos do
		if rawget(filho, INTERNO).nome == chave then
			return filho
		end
	end
	error(string.format("%s is not a valid member of %s \"%s\"", tostring(chave), d.classe, d.nome), 2)
end

Fake.__newindex = function(self, chave, valor)
	local d = rawget(self, INTERNO)
	if chave == "Parent" then
		definirPai(self, d, valor)
		return
	elseif chave == "Name" then
		d.nome = tostring(valor)
		local s = d.sinais["prop:Name"]
		if s then
			s:Fire()
		end
		return
	elseif chave == "ClassName" then
		error("ClassName é somente leitura", 2)
	end
	validar(d, chave, valor)
	if d.basePart and chave == "Position" then
		-- Em peças, Position é o centro do CFrame.
		local cf = d.props.CFrame or roblox.CFrame.new()
		chave, valor = "CFrame", cf - cf.Position + valor
	end
	local antigo = d.props[chave]
	if valor == nil then
		d.props[chave] = nil
		d.nulos[chave] = true
	else
		d.props[chave] = valor
		d.nulos[chave] = nil
	end
	if antigo ~= valor then
		local s = d.sinais["prop:" .. chave]
		if s then
			s:Fire()
		end
		local c = d.sinais.Changed
		if c then
			if isA(d, "ValueBase") then
				if chave == "Value" then
					c:Fire(valor)
				end
			else
				c:Fire(chave)
			end
		end
	end
end

Fake.__tostring = function(self)
	return rawget(self, INTERNO).nome
end

local function novo(classe: string, pai)
	local d = { classe = classe, nome = classe, props = {}, nulos = {}, filhos = {}, pai = nil, atributos = {}, sinais = {}, tags = {},
		destruido = false }
	local self = setmetatable({ [INTERNO] = d }, Fake)
	d.basePart = isA(d, "BasePart")
	for k, v in INICIAIS[classe] or {} do
		d.props[k] = v
	end
	if pai ~= nil then
		self.Parent = pai
	end
	return self
end
Mundo.novo = novo
function Mundo.interno(inst)
	return rawget(inst, INTERNO)
end

local function descendentes(self, lista)
	for _, f in rawget(self, INTERNO).filhos do
		table.insert(lista, f)
		descendentes(f, lista)
	end
	return lista
end

function METODOS:GetChildren()
	return table.clone(rawget(self, INTERNO).filhos)
end
function METODOS:GetDescendants()
	return descendentes(self, {})
end
function METODOS:FindFirstChild(nome: string, recursivo: boolean?)
	local lista = if recursivo then descendentes(self, {}) else rawget(self, INTERNO).filhos
	for _, f in lista do
		if rawget(f, INTERNO).nome == nome then
			return f
		end
	end
	return nil
end
function METODOS:WaitForChild(nome: string)
	local f = self:FindFirstChild(nome)
	if not f then
		error(string.format("WaitForChild(%q) em %s: não existe (no simulador nada chega depois)", nome, self:GetFullName()), 2)
	end
	return f
end
function METODOS:FindFirstChildOfClass(classe: string)
	for _, f in rawget(self, INTERNO).filhos do
		if rawget(f, INTERNO).classe == classe then
			return f
		end
	end
	return nil
end
function METODOS:FindFirstChildWhichIsA(classe: string, recursivo: boolean?)
	local lista = if recursivo then descendentes(self, {}) else rawget(self, INTERNO).filhos
	for _, f in lista do
		if isA(rawget(f, INTERNO), classe) then
			return f
		end
	end
	return nil
end
function METODOS:FindFirstAncestor(nome: string)
	local p = rawget(self, INTERNO).pai
	while p do
		if rawget(p, INTERNO).nome == nome then
			return p
		end
		p = rawget(p, INTERNO).pai
	end
	return nil
end
function METODOS:FindFirstAncestorWhichIsA(classe: string)
	local p = rawget(self, INTERNO).pai
	while p do
		if isA(rawget(p, INTERNO), classe) then
			return p
		end
		p = rawget(p, INTERNO).pai
	end
	return nil
end
METODOS.FindFirstAncestorOfClass = METODOS.FindFirstAncestorWhichIsA
function METODOS:IsA(classe: string)
	return isA(rawget(self, INTERNO), classe)
end
function METODOS:IsDescendantOf(outro)
	local p = rawget(self, INTERNO).pai
	while p do
		if p == outro then
			return true
		end
		p = rawget(p, INTERNO).pai
	end
	return false
end
function METODOS:IsAncestorOf(outro)
	return outro:IsDescendantOf(self)
end
function METODOS:GetFullName()
	local partes = {}
	local p = self
	while p do
		table.insert(partes, 1, rawget(p, INTERNO).nome)
		p = rawget(p, INTERNO).pai
	end
	return table.concat(partes, ".")
end
function METODOS:Destroy()
	local d = rawget(self, INTERNO)
	if d.sinais.Destroying then
		d.sinais.Destroying:Fire()
	end
	for _, f in table.clone(d.filhos) do
		f:Destroy()
	end
	definirPai(self, d, nil)
	d.destruido = true
	for _, s in d.sinais do
		s:DesligarTudo()
	end
end
function METODOS:ClearAllChildren()
	for _, f in table.clone(rawget(self, INTERNO).filhos) do
		f:Destroy()
	end
end
function METODOS:Clone()
	local d = rawget(self, INTERNO)
	local c = novo(d.classe)
	local dc = rawget(c, INTERNO)
	dc.nome = d.nome
	for k, v in d.props do
		dc.props[k] = v
	end
	for k in d.nulos do
		dc.nulos[k] = true
	end
	for k, v in d.atributos do
		dc.atributos[k] = v
	end
	dc.tags = table.clone(d.tags)
	dc.fonte, dc.codigo = d.fonte, d.codigo
	for _, f in d.filhos do
		local fc = f:Clone()
		definirPai(fc, rawget(fc, INTERNO), c)
	end
	return c
end
local TIPOS_ATRIBUTO = {
	boolean = true, number = true, string = true, UDim = true, UDim2 = true, BrickColor = true, Color3 = true, Vector2 = true, Vector3 = true,
	CFrame = true, NumberSequence = true, ColorSequence = true, NumberRange = true, Rect = true, Font = true, EnumItem = true,
}
function METODOS:GetAttribute(nome: string)
	return rawget(self, INTERNO).atributos[nome]
end
function METODOS:SetAttribute(nome: string, valor)
	if valor ~= nil and not TIPOS_ATRIBUTO[typeof(valor)] then
		error(string.format("SetAttribute(%q): tipo %s não pode ser atributo", nome, if ehFake(valor) then "Instance" else typeof(valor)), 2)
	end
	local d = rawget(self, INTERNO)
	local antigo = d.atributos[nome]
	d.atributos[nome] = valor
	if antigo ~= valor and d.sinais["attr:" .. nome] then
		d.sinais["attr:" .. nome]:Fire()
	end
end
function METODOS:GetAttributes()
	return table.clone(rawget(self, INTERNO).atributos)
end
function METODOS:GetAttributeChangedSignal(nome: string)
	return sinal(self, "attr:" .. nome)
end
function METODOS:GetPropertyChangedSignal(nome: string)
	local d = rawget(self, INTERNO)
	if nome ~= "Parent" and nome ~= "Name" then
		local ok = ler(d, nome)
		if not ok then
			error(string.format("%s não é propriedade de %s", nome, d.classe), 2)
		end
	end
	return sinal(self, "prop:" .. nome)
end
Mundo._aoMarcar = nil -- definido mais abaixo (CollectionService)
function METODOS:AddTag(tag: string)
	if not rawget(self, INTERNO).tags[tag] and Mundo._aoMarcar then
		rawget(self, INTERNO).tags[tag] = true
		Mundo._aoMarcar(self, tag)
		return
	end
	rawget(self, INTERNO).tags[tag] = true
end
function METODOS:RemoveTag(tag: string)
	rawget(self, INTERNO).tags[tag] = nil
end
function METODOS:HasTag(tag: string)
	return rawget(self, INTERNO).tags[tag] == true
end
function METODOS:GetTags()
	local lista = {}
	for t in rawget(self, INTERNO).tags do
		table.insert(lista, t)
	end
	return lista
end

-- Métodos por classe
especial("Sound", {
	Play = function(self)
		table.insert(Mundo.sons, { id = self.SoundId, nome = self.Name, tempo = relogio })
		rawget(self, INTERNO).props.IsPlaying = true
	end,
	Stop = function(self)
		rawget(self, INTERNO).props.IsPlaying = false
	end,
	Pause = function(self)
		rawget(self, INTERNO).props.IsPlaying = false
	end,
	Resume = function(self)
		rawget(self, INTERNO).props.IsPlaying = true
	end,
})
-- Humanoides andando (MoveTo): o simulador leva o modelo em linha reta, na velocidade do humanoide, a cada quadro.
local andando = {} -- [Humanoid] = destino
especial("Humanoid", {
	MoveTo = function(self, destino)
		andando[self] = destino
	end,
	EquipTool = function(self, tool)
		tool.Parent = self.Parent
	end,
	UnequipTools = function(self) end,
	ChangeState = function(self, estado)
		assert(typeof(estado) == "EnumItem", "ChangeState precisa de Enum.HumanoidStateType")
		rawget(self, INTERNO).estado = estado
	end,
	GetState = function(self)
		return rawget(self, INTERNO).estado or Enum.HumanoidStateType.Running
	end,
	TakeDamage = function(self, n)
		self.Health = math.max(0, self.Health - n)
	end,
})
-- Caminho de mentira: vai reto do começo ao fim (o simulador não tem malha de navegação).
especial("PathfindingService", {
	CreatePath = function()
		local caminho = { Status = Enum.PathStatus.NoPath, pontos = {} }
		function caminho.ComputeAsync(c, de, ate)
			c.pontos = { { Position = de, Action = Enum.PathWaypointAction.Walk }, { Position = ate, Action = Enum.PathWaypointAction.Walk } }
			c.Status = Enum.PathStatus.Success
		end
		function caminho.GetWaypoints(c)
			return c.pontos
		end
		return caminho
	end,
})
especial("RemoteEvent", {
	FireServer = function(self, ...)
		table.insert(Mundo.pedidos, { remoto = self.Name, args = table.pack(...), tempo = relogio })
	end,
	FireClient = function() end,
	FireAllClients = function() end,
})
especial("ParticleEmitter", {
	Emit = function(self, n)
		assert(type(n) == "number", "Emit precisa de um número")
		rawget(self, INTERNO).emitidas = (rawget(self, INTERNO).emitidas or 0) + n
	end,
	Clear = function() end,
})
especial("BindableEvent", {
	Fire = function(self, ...)
		self.Event:Fire(...)
	end,
})
especial("Model", {
	GetPivot = function(self)
		local primaria = self.PrimaryPart
		return if primaria then primaria.CFrame else roblox.CFrame.new()
	end,
	PivotTo = function(self, cf)
		local atual = self:GetPivot()
		for _, p in self:GetDescendants() do
			if p:IsA("BasePart") then
				p.CFrame = cf * atual:ToObjectSpace(p.CFrame)
			end
		end
	end,
})
-- Câmera de furo (pinhole): raio da tela para o mundo e do mundo para a tela, como no Roblox. "Viewport" conta a
-- tela inteira; "Screen" desconta a barra de cima (GuiService:GetGuiInset).
local INSET = 58
local function projecao(cam)
	local v = cam.ViewportSize
	local tanY = math.tan(math.rad(cam.FieldOfView) / 2)
	return v.X, v.Y, tanY, v.X / v.Y
end
local function raioViewport(cam, x, y)
	local w, h, tanY, aspecto = projecao(cam)
	local nx, ny = (x / w) * 2 - 1, 1 - (y / h) * 2
	local dir = cam.CFrame:VectorToWorldSpace(roblox.Vector3.new(nx * tanY * aspecto, ny * tanY, -1).Unit)
	return roblox.Ray.new(cam.CFrame.Position, dir)
end
local function pontoViewport(cam, pos)
	local w, h, tanY, aspecto = projecao(cam)
	local p = cam.CFrame:PointToObjectSpace(pos)
	local fundo = -p.Z
	if fundo <= 1e-6 then
		return roblox.Vector3.new(0, 0, fundo), false
	end
	local sx, sy = (p.X / fundo) / (tanY * aspecto), (p.Y / fundo) / tanY
	local x, y = (sx + 1) / 2 * w, (1 - sy) / 2 * h
	return roblox.Vector3.new(x, y, fundo), x >= 0 and x <= w and y >= 0 and y <= h
end
especial("Camera", {
	ViewportPointToRay = function(self, x, y)
		return raioViewport(self, x, y)
	end,
	ScreenPointToRay = function(self, x, y)
		return raioViewport(self, x, y + INSET)
	end,
	WorldToViewportPoint = function(self, pos)
		return pontoViewport(self, pos)
	end,
	WorldToScreenPoint = function(self, pos)
		local p, naTela = pontoViewport(self, pos)
		return roblox.Vector3.new(p.X, p.Y - INSET, p.Z), naTela
	end,
})
especial("GuiService", {
	GetGuiInset = function()
		return roblox.Vector2.new(0, INSET), roblox.Vector2.new(0, 0)
	end,
})
-- Entrada de mentira: o teste escolhe o tipo da última entrada e onde está o mouse (pixels do viewport).
especial("UserInputService", {
	GetMouseLocation = function(self)
		local d = rawget(self, INTERNO)
		if d.mouseTela then
			return d.mouseTela
		end
		local v = Mundo.camera.ViewportSize
		return roblox.Vector2.new(v.X / 2, v.Y / 2)
	end,
	GetLastInputType = function(self)
		return rawget(self, INTERNO).ultimaEntrada or Enum.UserInputType.MouseButton1
	end,
})
function Mundo.entrada(tipo, mouseTela)
	local uis = Mundo.servico("UserInputService")
	local d = rawget(uis, INTERNO)
	d.ultimaEntrada, d.mouseTela = tipo, mouseTela
end

especial("Player", {
	Kick = function(self, msg)
		rawget(self, INTERNO).expulso = msg or ""
	end,
	-- Mouse de mentira: o teste muda mouse.Hit para mirar.
	GetMouse = function(self)
		local d = rawget(self, INTERNO)
		d.mouse = d.mouse or { Hit = roblox.CFrame.new(), Origin = roblox.CFrame.new(), Target = nil }
		return d.mouse
	end,
})

-- =====================================================================================================
-- Tweens
-- =====================================================================================================
local tweens = {}
local C1 = 1.70158
local FACIL = {
	Linear = function(k)
		return k
	end,
	Quad = function(k)
		return k * k
	end,
	Cubic = function(k)
		return k ^ 3
	end,
	Quart = function(k)
		return k ^ 4
	end,
	Quint = function(k)
		return k ^ 5
	end,
	Sine = function(k)
		return 1 - math.cos(k * math.pi / 2)
	end,
	Exponential = function(k)
		return if k == 0 then 0 else 2 ^ (10 * k - 10)
	end,
	Circular = function(k)
		return 1 - math.sqrt(1 - k * k)
	end,
	Back = function(k)
		return (C1 + 1) * k ^ 3 - C1 * k * k
	end,
}
FACIL.Elastic, FACIL.Bounce = FACIL.Quad, FACIL.Quad
local function suavizar(k: number, estilo, direcao): number
	local f = FACIL[estilo.Name] or FACIL.Quad
	if direcao.Name == "In" then
		return f(k)
	elseif direcao.Name == "Out" then
		return 1 - f(1 - k)
	end
	return if k < 0.5 then f(2 * k) / 2 else 1 - f(2 - 2 * k) / 2
end
local function misturar(a, b, k: number)
	local t = typeof(b)
	if t == "number" then
		return a + (b - a) * k
	elseif t == "UDim" then
		return roblox.UDim.new(a.Scale + (b.Scale - a.Scale) * k, a.Offset + (b.Offset - a.Offset) * k)
	elseif t == "UDim2" or t == "Vector2" or t == "Vector3" or t == "Color3" or t == "CFrame" then
		return a:Lerp(b, k)
	end
	return if k >= 1 then b else a
end

local Tween = {}
Tween.__index = Tween
function Tween:Play()
	for outro in tweens do
		if outro ~= self and outro.obj == self.obj then
			for chave in self.metas do
				if outro.metas[chave] ~= nil then
					outro:Cancel()
					break
				end
			end
		end
	end
	self.inicio = relogio + (self.info.DelayTime or 0)
	self.de = {}
	for chave in self.metas do
		self.de[chave] = self.obj[chave]
	end
	self.PlaybackState = Enum.PlaybackState.Playing
	tweens[self] = true
end
function Tween:Cancel()
	if tweens[self] then
		tweens[self] = nil
		self.PlaybackState = Enum.PlaybackState.Cancelled
		self.Completed:Fire(Enum.PlaybackState.Cancelled)
	end
end
Tween.Pause = Tween.Cancel
local function atualizarTweens()
	for t in table.clone(tweens) do
		if tweens[t] and relogio >= t.inicio then
			local duracao = t.info.Time or 1
			local k = if duracao <= 0 then 1 else math.clamp((relogio - t.inicio) / duracao, 0, 1)
			local a = suavizar(k, t.info.EasingStyle, t.info.EasingDirection)
			local obj = t.obj
			if ehFake(obj) and rawget(obj, INTERNO).destruido then
				tweens[t] = nil
			else
				for chave, meta in t.metas do
					obj[chave] = if k >= 1 then meta else misturar(t.de[chave], meta, a)
				end
				if k >= 1 then
					tweens[t] = nil
					t.PlaybackState = Enum.PlaybackState.Completed
					t.Completed:Fire(Enum.PlaybackState.Completed)
				end
			end
		end
	end
end

local TweenInfo = {}
function TweenInfo.new(tempo, estilo, direcao, repeticoes, reverte, atraso)
	return { Time = tempo or 1, EasingStyle = estilo or Enum.EasingStyle.Quad, EasingDirection = direcao or Enum.EasingDirection.Out,
		RepeatCount = repeticoes or 0, Reverses = reverte or false, DelayTime = atraso or 0 }
end

local function criarTween(_, obj, info, metas)
	assert(ehFake(obj), "TweenService:Create precisa de uma Instance")
	assert(type(info) == "table" and info.Time, "TweenService:Create precisa de TweenInfo")
	for chave, valor in metas do
		local d = rawget(obj, INTERNO)
		local ok, atual = ler(d, chave)
		if not ok then
			error(string.format("Tween: %s não é propriedade de %s", chave, d.classe), 2)
		end
		if atual ~= nil and typeof(atual) ~= typeof(valor) then
			error(string.format("Tween: %s.%s é %s, veio %s", d.classe, chave, typeof(atual), typeof(valor)), 2)
		end
	end
	return setmetatable({ obj = obj, info = info, metas = metas, Completed = Sinal.novo("Completed"), PlaybackState = Enum.PlaybackState.Begin }, Tween)
end

-- =====================================================================================================
-- Serviços e o "game"
-- =====================================================================================================
local jogo = novo("DataModel")
rawget(jogo, INTERNO).nome = "Game"
local servicos = {}
local function servico(nome: string)
	local s = servicos[nome]
	if not s then
		s = novo(nome)
		rawget(s, INTERNO).nome = nome
		s.Parent = jogo
		servicos[nome] = s
	end
	return s
end
local metodosJogo = {
	IsLoaded = function()
		return Mundo.carregado ~= false
	end,
	GetService = function(_, nome)
		return servico(nome)
	end,
	FindService = function(_, nome)
		return servicos[nome]
	end,
}
especial("DataModel", metodosJogo)
especial("Players", {
	GetPlayers = function(self)
		local lista = {}
		for _, f in rawget(self, INTERNO).filhos do
			if rawget(f, INTERNO).classe == "Player" then
				table.insert(lista, f)
			end
		end
		return lista
	end,
	GetPlayerByUserId = function(self, id)
		for _, p in self:GetPlayers() do
			if p.UserId == id then
				return p
			end
		end
		return nil
	end,
	GetPlayerFromCharacter = function(self, modelo)
		for _, p in self:GetPlayers() do
			if modelo ~= nil and p.Character == modelo then
				return p
			end
		end
		return nil
	end,
})
especial("TweenService", { Create = criarTween })
local sinaisTag = {}
function Mundo._aoMarcar(inst, tag)
	if sinaisTag[tag] then
		sinaisTag[tag]:Fire(inst)
	end
end
especial("CollectionService", {
	GetTagged = function(_, tag)
		local lista = {}
		for _, d in jogo:GetDescendants() do
			if rawget(d, INTERNO).tags[tag] then
				table.insert(lista, d)
			end
		end
		return lista
	end,
	GetInstanceAddedSignal = function(_, tag)
		sinaisTag[tag] = sinaisTag[tag] or Sinal.novo("tag:" .. tag)
		return sinaisTag[tag]
	end,
	GetInstanceRemovedSignal = function(_, tag)
		return Sinal.novo("tagfora:" .. tag)
	end,
})
especial("RunService", {
	IsClient = function()
		return true
	end,
	IsServer = function()
		return false
	end,
	IsStudio = function()
		return false
	end,
})
especial("Workspace", {
	GetServerTimeNow = function()
		return Mundo.EPOCA + relogio
	end,
	BulkMoveTo = function(_, partes, quadros)
		for i, p in partes do
			p.CFrame = quadros[i]
		end
	end,
	-- Raio contra as peças do Workspace (CanQuery), com o filtro de RaycastParams. Peças são caixas orientadas;
	-- bolas são esferas. Como no Roblox, um raio que começa dentro de uma peça não acerta essa peça.
	Raycast = function(self, origem, direcao, params)
		local comprimento = direcao.Magnitude
		if comprimento < 1e-9 then
			return nil
		end
		local dir = direcao / comprimento
		local filtro = params and params.FilterDescendantsInstances or {}
		local incluir = params ~= nil and params.FilterType == Enum.RaycastFilterType.Include
		local function noFiltro(p)
			for _, x in filtro do
				if p == x or p:IsDescendantOf(x) then
					return true
				end
			end
			return false
		end
		local melhor, melhorT, melhorNormal = nil, math.huge, nil
		for _, p in self:GetDescendants() do
			if p:IsA("BasePart") and p.CanQuery ~= false then
				local marcado = noFiltro(p)
				if (incluir and marcado) or (not incluir and not marcado) then
					local cf, meia = p.CFrame, p.Size / 2
					local o = cf:PointToObjectSpace(origem)
					local v = cf:VectorToObjectSpace(dir)
					local t, normal = nil, nil
					if p:IsA("Part") and p.Shape == Enum.PartType.Ball then
						local r = math.min(meia.X, meia.Y, meia.Z)
						local b = o:Dot(v)
						local c = o:Dot(o) - r * r
						local disc = b * b - c
						if c > 0 and disc >= 0 then
							local t0 = -b - math.sqrt(disc)
							if t0 >= 0 then
								t = t0
								normal = (o + v * t0).Unit
							end
						end
					else
						local tmin, tmax, eixoMin, sinalMin = -math.huge, math.huge, nil, 0
						local ok = true
						for _, eixo in { "X", "Y", "Z" } do
							local oo, vv, ss = o[eixo], v[eixo], meia[eixo]
							if math.abs(vv) < 1e-12 then
								if oo < -ss or oo > ss then
									ok = false
								end
							else
								local t1, t2 = (-ss - oo) / vv, (ss - oo) / vv
								local s1 = -1
								if t1 > t2 then
									t1, t2 = t2, t1
									s1 = 1
								end
								if t1 > tmin then
									tmin, eixoMin, sinalMin = t1, eixo, s1
								end
								tmax = math.min(tmax, t2)
							end
						end
						if ok and eixoMin and tmin >= 0 and tmin <= tmax then
							t = tmin
							normal = roblox.Vector3.new(if eixoMin == "X" then sinalMin else 0, if eixoMin == "Y" then sinalMin else 0,
								if eixoMin == "Z" then sinalMin else 0)
						end
					end
					if t and t <= comprimento and t < melhorT then
						melhor, melhorT, melhorNormal = p, t, cf:VectorToWorldSpace(normal)
					end
				end
			end
		end
		if not melhor then
			return nil
		end
		return { Instance = melhor, Position = origem + dir * melhorT, Normal = melhorNormal, Distance = melhorT, Material = melhor.Material }
	end,
})
-- InsertService:LoadAsset chama Mundo.carregarAsset(id) (o teste decide o que volta); sem isso, falha como sem rede.
especial("InsertService", {
	LoadAsset = function(_, id)
		if Mundo.carregarAsset then
			return Mundo.carregarAsset(id)
		end
		error("HttpError: sem rede no simulador")
	end,
})
especial("StarterGui", {
	GetCoreGuiEnabled = function()
		return true
	end,
	SetCoreGuiEnabled = function() end,
	SetCore = function() end,
})

local workspace = servico("Workspace")
local camera = novo("Camera", workspace)
camera.FieldOfView = 70
rawget(camera, INTERNO).props.ViewportSize = roblox.Vector2.new(844, 390)
workspace.CurrentCamera = camera
Mundo.jogo, Mundo.workspace, Mundo.camera = jogo, workspace, camera
Mundo.servico = servico

function Mundo.tela(largura: number, altura: number)
	camera.ViewportSize = roblox.Vector2.new(largura, altura)
end

function Mundo.tempo(): number
	return relogio
end

-- Avança o relógio em quadros de 1/30 s: RenderStepped, Stepped, PreSimulation, tweens, Heartbeat e a agenda.
function Mundo.avancar(segundos: number)
	local fim = relogio + segundos
	local run = servico("RunService")
	while relogio < fim - 1e-9 do
		local dt = math.min(1 / 30, fim - relogio)
		relogio += dt
		run.RenderStepped:Fire(dt)
		run.Stepped:Fire(relogio, dt)
		run.PreSimulation:Fire(dt)
		atualizarTweens()
		run.Heartbeat:Fire(dt)
		for humanoide, destino in andando do
			local modelo = humanoide.Parent
			local raiz = modelo and (modelo:FindFirstChild("HumanoidRootPart") or modelo.PrimaryPart)
			if not raiz or humanoide.Health <= 0 then
				andando[humanoide] = nil
			else
				local plano = roblox.Vector3.new(destino.X - raiz.Position.X, 0, destino.Z - raiz.Position.Z)
				local passo = math.min(plano.Magnitude, (humanoide.WalkSpeed or 16) * dt)
				if plano.Magnitude < 0.3 then
					andando[humanoide] = nil
				else
					local novo = raiz.Position + plano.Unit * passo
					modelo:PivotTo(roblox.CFrame.lookAt(novo, novo + plano.Unit))
				end
			end
		end
		rodarAgenda()
	end
end

-- Toque num botão: como o Roblox dispara num clique de verdade.
function Mundo.clicar(botao)
	assert(ehFake(botao) and botao:IsA("GuiButton"), "clicar precisa de um GuiButton")
	botao.MouseEnter:Fire()
	botao.MouseButton1Down:Fire()
	botao.MouseButton1Up:Fire()
	botao.MouseButton1Click:Fire()
	botao.Activated:Fire()
	botao.MouseLeave:Fire()
end

-- =====================================================================================================
-- Scripts e módulos dos arquivos
-- =====================================================================================================
local Random = {}
function Random.new(_semente: number?)
	local gerador = {}
	function gerador:NextNumber(a: number?, b: number?)
		a, b = a or 0, b or 1
		return a + (b - a) * math.random()
	end
	function gerador:NextInteger(a: number, b: number)
		return math.random(a, b)
	end
	return gerador
end

local cache = {}
local base
local function ambiente(script)
	local env = table.clone(base)
	env.script = script
	return env
end
local function exigir(modulo)
	if not ehFake(modulo) then
		error("require: esperava um ModuleScript, veio " .. typeof(modulo), 2)
	end
	if cache[modulo] ~= nil then
		return cache[modulo].valor
	end
	local d = rawget(modulo, INTERNO)
	assert(d.codigo, "ModuleScript sem arquivo: " .. modulo:GetFullName())
	local fn = luau.load(d.codigo, { debugName = d.fonte, environment = ambiente(modulo) })
	local valor = fn()
	cache[modulo] = { valor = valor }
	return valor
end
base = {
	game = jogo, workspace = workspace, task = tarefas, require = exigir, TweenInfo = TweenInfo, Random = Random,
	Instance = {
		new = function(classe: string, pai)
			if real(padroes, classe) == false then
				error("Instance.new: classe desconhecida " .. tostring(classe), 2)
			end
			return novo(classe, pai)
		end,
	},
	typeof = function(x)
		return if ehFake(x) then "Instance" else typeof(x)
	end,
	warn = function(...)
		local partes = table.pack(...)
		for i = 1, partes.n do
			partes[i] = tostring(partes[i])
		end
		local texto = table.concat(partes, " ")
		table.insert(Mundo.avisos, texto)
		print("[sim] warn: " .. texto)
	end,
	print = print,
	tick = function()
		return Mundo.EPOCA + relogio
	end,
	os = {
		clock = function()
			return relogio
		end,
		time = function()
			return math.floor(Mundo.EPOCA + relogio)
		end,
		date = os.date,
		difftime = os.difftime,
	},
	Enum = Enum, Color3 = roblox.Color3, ColorSequence = roblox.ColorSequence, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
	NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, NumberRange = roblox.NumberRange,
	UDim = roblox.UDim, UDim2 = roblox.UDim2, Vector2 = roblox.Vector2, Vector3 = roblox.Vector3, CFrame = roblox.CFrame,
	Font = roblox.Font, Rect = roblox.Rect, BrickColor = roblox.BrickColor, PhysicalProperties = roblox.PhysicalProperties,
	newproxy = newproxy,
	RaycastParams = {
		new = function()
			return { FilterType = Enum.RaycastFilterType.Exclude, FilterDescendantsInstances = {}, IgnoreWater = false, CollisionGroup = "Default",
				RespectCanCollide = false }
		end,
	},
}

Mundo.exigir = exigir

-- Cria um ModuleScript ligado a um arquivo. O arquivo é lido já (fs.readFile do Lune pausa o fio, e os fios do
-- simulador não são do Lune).
function Mundo.modulo(pai, nome: string, arquivo: string)
	local m = novo("ModuleScript", pai)
	m.Name = nome
	local d = rawget(m, INTERNO)
	d.fonte, d.codigo = arquivo, fs.readFile(arquivo)
	return m
end
-- Cria e roda um LocalScript/Script ligado a um arquivo (dentro de um fio, como no Roblox).
function Mundo.rodar(classe: string, pai, nome: string, arquivo: string, filhos: { [string]: string }?)
	local s = novo(classe, pai)
	s.Name = nome
	local d = rawget(s, INTERNO)
	d.fonte, d.codigo = arquivo, fs.readFile(arquivo)
	for nomeFilho, arquivoFilho in filhos or {} do
		Mundo.modulo(s, nomeFilho, arquivoFilho)
	end
	local fn = luau.load(d.codigo, { debugName = arquivo, environment = ambiente(s) })
	tarefas.spawn(fn)
	return s
end

-- Procura por caminho "A/B/C" a partir de uma instância.
function Mundo.achar(raiz, caminho: string)
	local atual = raiz
	for parte in string.gmatch(caminho, "[^/]+") do
		atual = atual and atual:FindFirstChild(parte)
	end
	return atual
end

return Mundo
