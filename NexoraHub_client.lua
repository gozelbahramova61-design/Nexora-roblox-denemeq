--!nonstrict
--[[
	NEXORA HUB - Made in Nexora
	PC + Telefon destekli test/geliştirme menüsü
	Konum: StarterPlayer > StarterPlayerScripts > NexoraHub (LocalScript)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Stats = game:GetService("Stats")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- telefon / tablet algılama
local isTouch = UIS.TouchEnabled and not UIS.MouseEnabled
local ROW_H = isTouch and 58 or 50
local BTN_H = isTouch and 36 or 28
local OPT_H = isTouch and 36 or 26
local camera = workspace.CurrentCamera
local SIDE_W = (isTouch and camera and camera.ViewportSize.X < 520) and 104 or 132

---------------------------------------------------------------- CONFIG
print("[Nexora] script başladı")

local Defaults = {
	-- hareket
	speedOn = false, speed = 32,
	jumpOn = false, jumpPower = 75,
	infJump = false,
	fly = false, flySpeed = 60, flyVertical = 50, flyMode = "Kamera yönü", flyCeiling = 0,
	noclip = false,
	clickTp = false,
	-- görsel
	espPlayers = false, espNpcs = false, espObjects = false,
	objectFilter = "egg", hideInBase = true,
	highlight = true, box = true, boxStyle = "Köşeli", showName = true, showDistance = true,
	showHealth = true, skeleton = false, teamColor = true, visCheck = false,
	maxDistance = 1000,
	playerColor = "Mavi", npcColor = "Turuncu", objectColor = "Sarı",
	-- ortam
	fullbright = false, noFog = false, timeOn = false, clock = 14,
	gravityOn = false, gravity = 196, fovOn = false, fov = 70,
	-- ayarlar
	theme = "Gece Mavisi", scale = 100, notifications = true, animations = true,
	profile = "Dengeli", overlay = true, debug = false,
	quickButtons = true, menuKey = "RightShift", flyKey = "F", noclipKey = "N", speedKey = "None", espKey = "None",
	upKey = "Space", downKey = "LeftControl",
}

local Profiles = {
	["Düşük"] = { rate = 1/20, highlights = 10 },
	["Dengeli"] = { rate = 1/40, highlights = 20 },
	["Yüksek"] = { rate = 0, highlights = 31 },
}
local Colors = {
	["Mavi"] = Color3.fromRGB(70,150,255), ["Mor"] = Color3.fromRGB(170,100,255),
	["Yeşil"] = Color3.fromRGB(70,220,130), ["Sarı"] = Color3.fromRGB(255,215,70),
	["Turuncu"] = Color3.fromRGB(255,145,60), ["Kırmızı"] = Color3.fromRGB(255,75,90),
	["Beyaz"] = Color3.fromRGB(240,240,240),
}
local ColorNames = { "Mavi","Mor","Yeşil","Sarı","Turuncu","Kırmızı","Beyaz" }
local Themes = {
	["Gece Mavisi"] = { bg=Color3.fromRGB(12,14,24), panel=Color3.fromRGB(20,23,38), row=Color3.fromRGB(28,32,52), text=Color3.fromRGB(235,238,255), sub=Color3.fromRGB(140,148,185), accent=Color3.fromRGB(95,120,255), accent2=Color3.fromRGB(170,90,255) },
	["Karbon"] = { bg=Color3.fromRGB(14,14,15), panel=Color3.fromRGB(23,23,25), row=Color3.fromRGB(33,33,36), text=Color3.fromRGB(240,240,240), sub=Color3.fromRGB(150,150,155), accent=Color3.fromRGB(0,190,160), accent2=Color3.fromRGB(0,130,220) },
	["Kızıl"] = { bg=Color3.fromRGB(20,11,14), panel=Color3.fromRGB(32,18,23), row=Color3.fromRGB(45,26,33), text=Color3.fromRGB(255,236,238), sub=Color3.fromRGB(185,140,148), accent=Color3.fromRGB(235,70,95), accent2=Color3.fromRGB(255,140,70) },
}

---------------------------------------------------------------- UTILITY / BAĞLANTI YÖNETİMİ
local Bag = {}
Bag.__index = Bag
function Bag.new() return setmetatable({ items = {} }, Bag) end
function Bag:add(item) table.insert(self.items, item) return item end
function Bag:clean()
	local items = self.items
	self.items = {}
	for i = #items, 1, -1 do
		local it = items[i]
		local kind = typeof(it)
		if kind == "RBXScriptConnection" then it:Disconnect()
		elseif kind == "Instance" then it:Destroy()
		elseif kind == "function" then pcall(it) end
	end
end
local root_bag = Bag.new()

local function new(class, props, parent)
	local inst = Instance.new(class)
	for k, v in pairs(props or {}) do inst[k] = v end
	inst.Parent = parent
	return inst
end

---------------------------------------------------------------- AYAR DEPOSU (tek doğruluk kaynağı)
local Store = { values = table.clone(Defaults), listeners = {} }
local Ranges = {} -- slider aralıkları, doğrulama için
local Options = {} -- dropdown seçenekleri

function Store.get(k) return Store.values[k] end
function Store.on(k, fn)
	Store.listeners[k] = Store.listeners[k] or {}
	table.insert(Store.listeners[k], fn)
end
function Store.set(k, v)
	local def = Defaults[k]
	if def == nil or typeof(v) ~= typeof(def) then return false end
	if Ranges[k] then
		if v ~= v then return false end
		v = math.clamp(v, Ranges[k][1], Ranges[k][2])
	end
	if Options[k] and not table.find(Options[k], v) then return false end
	if k:sub(-3) == "Key" and v ~= "None" then
		if not pcall(function() return Enum.KeyCode[v] end) then return false end
	end
	if Store.values[k] == v then return true end
	Store.values[k] = v
	for _, fn in ipairs(Store.listeners[k] or {}) do
		local ok, err = pcall(fn, v)
		if not ok then warn("[Nexora] " .. k .. ": " .. tostring(err)) end
	end
	return true
end

---------------------------------------------------------------- MERKEZİ DÖNGÜ
local Loop = { phases = {} }
for name, signal in pairs({ Render = RunService.RenderStepped, Step = RunService.Stepped, Beat = RunService.Heartbeat }) do
	Loop.phases[name] = { signal = signal, tasks = {}, conn = nil }
end
function Loop.set(phaseName, id, fn, interval)
	local phase = Loop.phases[phaseName]
	phase.tasks[id] = fn and { fn = fn, interval = interval or 0, acc = 0 } or nil
	if next(phase.tasks) and not phase.conn then
		phase.conn = phase.signal:Connect(function(a, b)
			local dt = phaseName == "Step" and b or a
			local list = {}
			for key, t in pairs(phase.tasks) do list[key] = t end
			for key, t in pairs(list) do
				t.acc += dt
				if t.acc >= t.interval then
					local step = t.acc
					t.acc = 0
					local ok, err = pcall(t.fn, step)
					if not ok then warn("[Nexora] görev " .. key .. ": " .. tostring(err)) end
				end
			end
		end)
	elseif not next(phase.tasks) and phase.conn then
		phase.conn:Disconnect()
		phase.conn = nil
	end
end
root_bag:add(function()
	for _, p in pairs(Loop.phases) do
		table.clear(p.tasks)
		if p.conn then p.conn:Disconnect() p.conn = nil end
	end
end)

---------------------------------------------------------------- UI TEMEL
local old = playerGui:FindFirstChild("NexoraUI")
if old then old:Destroy() end
local gui = root_bag:add(new("ScreenGui", { Name = "NexoraUI", ResetOnSpawn = false, DisplayOrder = 100, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui))
local espGui = root_bag:add(new("ScreenGui", { Name = "NexoraESP", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50 }, playerGui))

local themed = {}
local refreshers = {}
local function T() return Themes[Store.get("theme")] end
local function paint(inst, prop, key)
	table.insert(themed, { inst, prop, key })
	inst[prop] = T()[key]
	return inst
end
local function corner(inst, r) new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, inst) end
local function tween(inst, props, t)
	if Store.get("animations") then
		TweenService:Create(inst, TweenInfo.new(t or 0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props):Play()
	else
		for k, v in pairs(props) do inst[k] = v end
	end
end
local function label(parent, text, size, colorKey, props)
	local l = new("TextLabel", { BackgroundTransparency = 1, Text = text, TextSize = size, Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, parent)
	for k, v in pairs(props or {}) do l[k] = v end
	return paint(l, "TextColor3", colorKey)
end
local function button(parent, text, props)
	local b = new("TextButton", { AutoButtonColor = false, Text = text, TextSize = 13, Font = Enum.Font.GothamBold, BorderSizePixel = 0 }, parent)
	for k, v in pairs(props or {}) do b[k] = v end
	paint(b, "BackgroundColor3", "panel")
	paint(b, "TextColor3", "text")
	corner(b)
	local s = new("UIScale", {}, b)
	b.MouseEnter:Connect(function() tween(s, { Scale = 1.04 }) end)
	b.MouseLeave:Connect(function() tween(s, { Scale = 1 }) end)
	b.MouseButton1Down:Connect(function() tween(s, { Scale = 0.95 }, 0.08) end)
	b.MouseButton1Up:Connect(function() tween(s, { Scale = 1 }) end)
	return b
end

---------------------------------------------------------------- BİLDİRİMLER
local toastHolder = new("Frame", { BackgroundTransparency = 1, AnchorPoint = isTouch and Vector2.new(0.5,0) or Vector2.new(1,1), Position = isTouch and UDim2.new(0.5,0,0,70) or UDim2.new(1,-12,1,-12), Size = UDim2.fromOffset(260, 300), ZIndex = 20 }, gui)
new("UIListLayout", { VerticalAlignment = isTouch and Enum.VerticalAlignment.Top or Enum.VerticalAlignment.Bottom, Padding = UDim.new(0,6) }, toastHolder)
local toastCount = 0
local function notify(text, isError)
	if not isError and not Store.get("notifications") then return end
	toastCount += 1
	local f = new("Frame", { Size = UDim2.new(1,0,0,44), LayoutOrder = toastCount, BorderSizePixel = 0 }, toastHolder)
	f.BackgroundColor3 = T().panel
	corner(f)
	new("UIStroke", { Color = isError and Colors["Kırmızı"] or T().accent, Thickness = 1.5 }, f)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1,-16,1,0), Position = UDim2.fromOffset(8,0), Text = text, TextWrapped = true, TextSize = 13, Font = Enum.Font.GothamMedium, TextColor3 = T().text }, f)
	task.delay(isError and 5 or 2.5, function() f:Destroy() end)
	local all = {}
	for _, c in ipairs(toastHolder:GetChildren()) do if c:IsA("Frame") then table.insert(all, c) end end
	if #all > 5 then
		table.sort(all, function(a,b) return a.LayoutOrder < b.LayoutOrder end)
		all[1]:Destroy()
	end
end

---------------------------------------------------------------- KARAKTER YÖNETİMİ
local Char = { model = nil, hum = nil, root = nil, bag = Bag.new(), onBind = {}, onUnbind = {}, token = 0 }
local function unbindCharacter()
	Char.token += 1
	for _, fn in ipairs(Char.onUnbind) do pcall(fn) end
	Char.bag:clean()
	Char.model, Char.hum, Char.root = nil, nil, nil
end
local function bindCharacter(model)
	unbindCharacter()
	local token = Char.token
	local hum = model:WaitForChild("Humanoid", 10)
	local hrp = model:WaitForChild("HumanoidRootPart", 10)
	if token ~= Char.token then return end
	if not (hum and hrp) then notify("Humanoid/RootPart bulunamadı", true) return end
	Char.model, Char.hum, Char.root = model, hum, hrp
	Char.bag:add(hum.Died:Connect(unbindCharacter))
	for _, fn in ipairs(Char.onBind) do
		local ok, err = pcall(fn)
		if not ok then warn("[Nexora] bind: " .. tostring(err)) end
	end
end

---------------------------------------------------------------- HAREKET
local Move = { orig = {}, flyBag = Bag.new(), noclipBag = Bag.new(), collide = {} }
local controls
task.spawn(function()
	pcall(function()
		controls = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)):GetControls()
	end)
end)

-- Humanoid özelliğini zorlayan genel yapı: seçilen değer aynen korunur
local function makeOverride(prop, onKey, valueKey, extra)
	local conn
	local function apply()
		local hum = Char.hum
		if not hum then return end
		if Store.get(onKey) then
			if Move.orig[prop] == nil then
				Move.orig[prop] = hum[prop]
				if extra then Move.orig.useJumpPower = hum.UseJumpPower end
			end
			if extra then hum.UseJumpPower = true end
			hum[prop] = Store.get(valueKey)
			if not conn then
				conn = hum:GetPropertyChangedSignal(prop):Connect(function()
					if Store.get(onKey) and hum[prop] ~= Store.get(valueKey) then hum[prop] = Store.get(valueKey) end
				end)
			end
		else
			if conn then conn:Disconnect() conn = nil end
			if Move.orig[prop] ~= nil then
				hum[prop] = Move.orig[prop]
				if extra then hum.UseJumpPower = Move.orig.useJumpPower end
				Move.orig[prop] = nil
			end
		end
	end
	Store.on(onKey, apply)
	Store.on(valueKey, apply)
	table.insert(Char.onBind, apply)
	table.insert(Char.onUnbind, function()
		if conn then conn:Disconnect() conn = nil end
		Move.orig[prop] = nil
	end)
	root_bag:add(function() Store.values[onKey] = false apply() end)
end
makeOverride("WalkSpeed", "speedOn", "speed")
makeOverride("JumpPower", "jumpOn", "jumpPower", true)

root_bag:add(UIS.JumpRequest:Connect(function()
	if Store.get("infJump") and not Store.get("fly") and Char.hum and Char.hum.Health > 0 then
		Char.hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end))

local function keyDown(name)
	return name ~= "None" and not UIS:GetFocusedTextBox() and UIS:IsKeyDown(Enum.KeyCode[name])
end
local mobileVertical = 0

local function stopFly()
	Loop.set("Render", "fly", nil)
	Move.flyBag:clean()
	if Char.hum then Char.hum.PlatformStand = false end
end
local function startFly()
	stopFly()
	local hum, hrp = Char.hum, Char.root
	if not (hum and hrp) then return end
	local att = Move.flyBag:add(new("Attachment", { Name = "DevFlyAtt" }, hrp))
	local vel = Move.flyBag:add(new("LinearVelocity", { Attachment0 = att, RelativeTo = Enum.ActuatorRelativeTo.World, MaxForce = 1e7, VectorVelocity = Vector3.zero }, hrp))
	local ori = Move.flyBag:add(new("AlignOrientation", { Attachment0 = att, Mode = Enum.OrientationAlignmentMode.OneAttachment, MaxTorque = 1e7, Responsiveness = 40, CFrame = hrp.CFrame.Rotation }, hrp))
	local baseY = hrp.Position.Y
	hum.PlatformStand = true
	Loop.set("Render", "fly", function()
		local cam = workspace.CurrentCamera
		if not (cam and hrp.Parent) then return end
		local input = Vector3.zero
		if controls then
			input = controls:GetMoveVector()
		elseif not UIS:GetFocusedTextBox() then
			local function k(c) return UIS:IsKeyDown(c) and 1 or 0 end
			input = Vector3.new(k(Enum.KeyCode.D) - k(Enum.KeyCode.A), 0, k(Enum.KeyCode.S) - k(Enum.KeyCode.W))
		end
		local look = cam.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		flat = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0,0,-1)
		local forward = Store.get("flyMode") == "Kamera yönü" and look or flat
		local dir = cam.CFrame.RightVector * input.X - forward * input.Z
		if dir.Magnitude > 1 then dir = dir.Unit end
		local v = dir * Store.get("flySpeed")
		local up = (keyDown(Store.get("upKey")) and 1 or 0) - (keyDown(Store.get("downKey")) and 1 or 0) + mobileVertical
		v += Vector3.new(0, math.clamp(up, -1, 1) * Store.get("flyVertical"), 0)
		local ceiling = Store.get("flyCeiling")
		if ceiling > 0 and hrp.Position.Y >= baseY + ceiling and v.Y > 0 then
			v = Vector3.new(v.X, 0, v.Z)
		end
		vel.VectorVelocity = v
		ori.CFrame = CFrame.lookAt(Vector3.zero, flat)
	end)
end
Store.on("fly", function(on) if on then startFly() else stopFly() end end)
table.insert(Char.onBind, function() if Store.get("fly") then startFly() end end)
table.insert(Char.onUnbind, stopFly)
root_bag:add(stopFly)

local function restoreCollision()
	for part in pairs(Move.collide) do
		if part.Parent then part.CanCollide = true end
	end
	table.clear(Move.collide)
end
local function applyNoclip()
	Move.noclipBag:clean()
	if not Store.get("noclip") or not Char.model then
		Loop.set("Step", "noclip", nil)
		restoreCollision()
		return
	end
	local parts = {}
	local function track(d) if d:IsA("BasePart") then parts[d] = true end end
	for _, d in ipairs(Char.model:GetDescendants()) do track(d) end
	Move.noclipBag:add(Char.model.DescendantAdded:Connect(track))
	Loop.set("Step", "noclip", function()
		for part in pairs(parts) do
			if not part.Parent then parts[part] = nil
			elseif part.CanCollide then
				Move.collide[part] = true
				part.CanCollide = false
			end
		end
	end)
end
Store.on("noclip", applyNoclip)
table.insert(Char.onBind, applyNoclip)
table.insert(Char.onUnbind, function() Loop.set("Step", "noclip", nil) Move.noclipBag:clean() table.clear(Move.collide) end)
root_bag:add(function() Loop.set("Step", "noclip", nil) restoreCollision() end)

---------------------------------------------------------------- GÖRSEL / ESP
local ESP = { entries = {}, sources = Bag.new(), running = false }
local espFolder
local BONES = {
	{"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
	{"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
	{"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
	{"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
	{"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
	{"Head","Torso"},{"Torso","Left Arm"},{"Torso","Right Arm"},{"Torso","Left Leg"},{"Torso","Right Leg"},
}

local function lineFrame(parent)
	return new("Frame", { BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5,0.5), Visible = false }, parent)
end
local function createEntry(inst, kind, plr)
	if ESP.entries[inst] then return end
	local holder = new("Folder", {}, espGui)
	local e = { inst = inst, kind = kind, plr = plr, holder = holder, corners = {}, bones = {}, visible = true, nextRay = 0 }
	e.box = new("Frame", { BackgroundTransparency = 1, Visible = false }, holder)
	e.stroke = new("UIStroke", { Thickness = 1.5 }, e.box)
	for i = 1, 8 do e.corners[i] = new("Frame", { BorderSizePixel = 0, Visible = false }, holder) end
	e.text = new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5,1), Size = UDim2.fromOffset(220,30), TextSize = 13, Font = Enum.Font.GothamBold, TextStrokeTransparency = 0.3, TextYAlignment = Enum.TextYAlignment.Bottom, Visible = false }, holder)
	e.hpBack = new("Frame", { BorderSizePixel = 0, BackgroundColor3 = Color3.new(0,0,0), Visible = false }, holder)
	e.hp = new("Frame", { BorderSizePixel = 0, AnchorPoint = Vector2.new(0,1), Position = UDim2.fromScale(0,1) }, e.hpBack)
	ESP.entries[inst] = e
end
local function removeEntry(inst)
	local e = ESP.entries[inst]
	if not e then return end
	ESP.entries[inst] = nil
	e.holder:Destroy()
	if e.hl then e.hl:Destroy() end
end
local function hideEntry(e)
	e.box.Visible = false
	e.text.Visible = false
	e.hpBack.Visible = false
	for _, f in ipairs(e.corners) do f.Visible = false end
	for _, f in ipairs(e.bones) do f.Visible = false end
	if e.hl then e.hl.Enabled = false end
end

local function inBase(inst)
	local p = inst.Parent
	while p and p ~= workspace do
		if p.Name:lower():find("base", 1, true) then return true end
		p = p.Parent
	end
	return false
end
local function classify(d)
	if not d:IsDescendantOf(workspace) then return end
	if d:IsA("Humanoid") then
		local m = d.Parent
		if Store.get("espNpcs") and m and m:IsA("Model") and not Players:GetPlayerFromCharacter(m) then
			createEntry(m, "NPC")
		end
	elseif Store.get("espObjects") and (d:IsA("Model") or d:IsA("BasePart")) then
		local filter = Store.get("objectFilter"):lower()
		local match = CollectionService:HasTag(d, "DebugObject") or (filter ~= "" and d.Name:lower():find(filter, 1, true) ~= nil)
		if not match or d:FindFirstChildOfClass("Humanoid") then return end
		if Store.get("hideInBase") and inBase(d) then return end
		local model = d:FindFirstAncestorOfClass("Model")
		if model and ESP.entries[model] then return end -- modelin parçaları ayrıca işaretlenmez
		createEntry(d, "Object")
	end
end

local function project(cam, inst)
	local cf, size
	if inst:IsA("Model") then cf, size = inst:GetBoundingBox() else cf, size = inst.CFrame, inst.Size end
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	for x = -1, 1, 2 do for y = -1, 1, 2 do for z = -1, 1, 2 do
		local p = cam:WorldToViewportPoint(cf * Vector3.new(size.X*x/2, size.Y*y/2, size.Z*z/2))
		if p.Z <= 0 then return nil, cf.Position end
		minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
		minY, maxY = math.min(minY, p.Y), math.max(maxY, p.Y)
	end end end
	local vp = cam.ViewportSize
	if maxX < 0 or maxY < 0 or minX > vp.X or minY > vp.Y then return nil, cf.Position end
	return { minX, minY, maxX - minX, maxY - minY }, cf.Position
end

local function colorFor(e)
	if e.kind == "Player" then
		if Store.get("teamColor") and e.plr.Team then return e.plr.TeamColor.Color end
		return Colors[Store.get("playerColor")]
	end
	return Colors[Store.get(e.kind == "NPC" and "npcColor" or "objectColor")]
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function drawSkeleton(e, cam, color)
	local used = 0
	if Store.get("skeleton") and e.kind ~= "Object" then
		for _, pair in ipairs(BONES) do
			local a, b = e.inst:FindFirstChild(pair[1]), e.inst:FindFirstChild(pair[2])
			if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
				local pa, pb = cam:WorldToViewportPoint(a.Position), cam:WorldToViewportPoint(b.Position)
				if pa.Z > 0 and pb.Z > 0 then
					used += 1
					local line = e.bones[used] or lineFrame(e.holder)
					e.bones[used] = line
					local d = Vector2.new(pb.X - pa.X, pb.Y - pa.Y)
					line.Position = UDim2.fromOffset((pa.X+pb.X)/2, (pa.Y+pb.Y)/2)
					line.Size = UDim2.fromOffset(d.Magnitude, 1.5)
					line.Rotation = math.deg(math.atan2(d.Y, d.X))
					line.BackgroundColor3 = color
					line.Visible = true
				end
			end
		end
	end
	for i = used + 1, #e.bones do e.bones[i].Visible = false end
end

local function renderESP()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local origin = Char.root and Char.root.Position or cam.CFrame.Position
	for inst, e in pairs(ESP.entries) do
		if not inst.Parent then removeEntry(inst) continue end
		local hum = e.kind ~= "Object" and inst:FindFirstChildOfClass("Humanoid")
		local rect, pos = project(cam, inst)
		local dist = (pos - origin).Magnitude
		e.dist = dist
		if dist > Store.get("maxDistance") or (hum and hum.Health <= 0) then hideEntry(e) continue end
		local color = colorFor(e)
		if Store.get("visCheck") then
			if os.clock() >= e.nextRay then
				e.nextRay = os.clock() + 0.2
				rayParams.FilterDescendantsInstances = { Char.model, inst }
				e.visible = workspace:Raycast(cam.CFrame.Position, pos - cam.CFrame.Position, rayParams) == nil
			end
			if not e.visible then color = color:Lerp(Color3.new(0.25,0.25,0.25), 0.6) end
		end
		if e.hl then
			e.hl.Enabled = Store.get("highlight")
			e.hl.FillColor, e.hl.OutlineColor = color, color
		end
		if not rect then
			e.box.Visible, e.text.Visible, e.hpBack.Visible = false, false, false
			for _, f in ipairs(e.corners) do f.Visible = false end
			for _, f in ipairs(e.bones) do f.Visible = false end
			continue
		end
		local x, y, w, h = table.unpack(rect)
		local full = Store.get("box") and Store.get("boxStyle") == "Tam"
		local cornered = Store.get("box") and Store.get("boxStyle") == "Köşeli"
		e.box.Visible = full
		if full then
			e.box.Position, e.box.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
			e.stroke.Color = color
		end
		local lx, ly = math.max(4, w*0.25), math.max(4, h*0.2)
		local rects = {
			{x,y,lx,2},{x,y,2,ly},{x+w-lx,y,lx,2},{x+w-2,y,2,ly},
			{x,y+h-2,lx,2},{x,y+h-ly,2,ly},{x+w-lx,y+h-2,lx,2},{x+w-2,y+h-ly,2,ly},
		}
		for i, f in ipairs(e.corners) do
			f.Visible = cornered
			if cornered then
				local r = rects[i]
				f.Position, f.Size, f.BackgroundColor3 = UDim2.fromOffset(r[1], r[2]), UDim2.fromOffset(r[3], r[4]), color
			end
		end
		local lines = {}
		if Store.get("showName") then table.insert(lines, e.plr and e.plr.DisplayName or inst.Name) end
		local info = {}
		if Store.get("showDistance") then table.insert(info, math.floor(dist) .. " stud") end
		if Store.get("showHealth") and hum then table.insert(info, math.floor(hum.Health) .. " HP") end
		if #info > 0 then table.insert(lines, table.concat(info, " | ")) end
		e.text.Visible = #lines > 0
		e.text.Text = table.concat(lines, "\n")
		e.text.TextColor3 = color
		e.text.Position = UDim2.fromOffset(x + w/2, y - 2)
		local hpOn = Store.get("showHealth") and hum and hum.MaxHealth > 0
		e.hpBack.Visible = hpOn and true or false
		if hpOn then
			local ratio = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
			e.hpBack.Position, e.hpBack.Size = UDim2.fromOffset(x - 6, y), UDim2.fromOffset(3, h)
			e.hp.Size = UDim2.fromScale(1, ratio)
			e.hp.BackgroundColor3 = Color3.fromRGB(255,60,60):Lerp(Color3.fromRGB(70,230,110), ratio)
		end
		drawSkeleton(e, cam, color)
	end
end

-- oyuncuları eşitle ve en yakın hedeflere Highlight dağıt
local function slowESP()
	if Store.get("espPlayers") then
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player and p.Character and p.Character:IsDescendantOf(workspace) then
				createEntry(p.Character, "Player", p)
			end
		end
	end
	local list = {}
	for inst, e in pairs(ESP.entries) do
		local wrongKind = e.kind == "NPC" and Players:GetPlayerFromCharacter(inst) ~= nil
		if wrongKind or (e.plr and e.plr.Character ~= inst) then removeEntry(inst) else table.insert(list, e) end
	end
	table.sort(list, function(a, b) return (a.dist or 1e9) < (b.dist or 1e9) end)
	local limit = Profiles[Store.get("profile")].highlights
	for i, e in ipairs(list) do
		if i <= limit and Store.get("highlight") then
			if not e.hl or not e.hl.Parent then
				e.hl = new("Highlight", { Adornee = e.inst, FillTransparency = 0.75, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, Enabled = false }, espFolder)
			end
		elseif e.hl then
			e.hl:Destroy()
			e.hl = nil
		end
	end
end

local function stopESP()
	ESP.sources:clean()
	Loop.set("Render", "esp", nil)
	Loop.set("Beat", "espSlow", nil)
	for inst in pairs(ESP.entries) do removeEntry(inst) end
	if espFolder then espFolder:Destroy() espFolder = nil end
end
local function rebuildESP()
	stopESP()
	if not (Store.get("espPlayers") or Store.get("espNpcs") or Store.get("espObjects")) then return end
	espFolder = new("Folder", { Name = "NexoraHighlights" }, workspace.CurrentCamera)
	if Store.get("espNpcs") or Store.get("espObjects") then
		for _, d in ipairs(workspace:GetDescendants()) do classify(d) end -- yalnızca ayar değişince
		ESP.sources:add(workspace.DescendantAdded:Connect(function(d) task.defer(classify, d) end))
		ESP.sources:add(workspace.DescendantRemoving:Connect(removeEntry))
	end
	slowESP()
	Loop.set("Render", "esp", renderESP, Profiles[Store.get("profile")].rate)
	Loop.set("Beat", "espSlow", slowESP, 0.5)
end
for _, k in ipairs({ "espPlayers","espNpcs","espObjects","objectFilter","hideInBase","profile" }) do Store.on(k, rebuildESP) end
root_bag:add(stopESP)

---------------------------------------------------------------- ORTAM (yalnızca istemci)
local Env = { saved = {} }
local function override(id, inst, prop, on, value)
	local s = Env.saved[id]
	if on then
		if not s then Env.saved[id] = { inst = inst, prop = prop, value = inst[prop] } end
		inst[prop] = value
	elseif s then
		if s.inst.Parent or s.inst == workspace then s.inst[s.prop] = s.value end
		Env.saved[id] = nil
	end
end
local function applyEnv()
	local bright, fog, timeOn = Store.get("fullbright"), Store.get("noFog"), Store.get("timeOn")
	override("amb", Lighting, "Ambient", bright, Color3.new(0.7,0.7,0.7))
	override("out", Lighting, "OutdoorAmbient", bright, Color3.new(0.7,0.7,0.7))
	override("bri", Lighting, "Brightness", bright, 2)
	override("shd", Lighting, "GlobalShadows", bright, false)
	override("fog", Lighting, "FogEnd", fog, 1e6)
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then override("atm", atm, "Density", fog, 0) end
	override("clk", Lighting, "ClockTime", timeOn, Store.get("clock"))
	override("grv", workspace, "Gravity", Store.get("gravityOn"), Store.get("gravity"))
	local cam = workspace.CurrentCamera
	if cam then override("fov", cam, "FieldOfView", Store.get("fovOn"), Store.get("fov")) end
end
for _, k in ipairs({ "fullbright","noFog","timeOn","clock","gravityOn","gravity","fovOn","fov" }) do Store.on(k, applyEnv) end
root_bag:add(function()
	for _, k in ipairs({ "fullbright","noFog","timeOn","gravityOn","fovOn" }) do Store.values[k] = false end
	applyEnv()
end)

---------------------------------------------------------------- MENÜ PENCERESİ
local CATEGORIES = {
	{"Home","⌂"},{"Movement","◆"},{"Visuals","◉"},{"ESP / Debug","◉"},{"Player","☻"},
	{"Environment","☀"},{"Advanced","⚙"},{"Settings","●"},{"Performance","◆"},{"Information","●"},
}
local window = paint(new("Frame", { AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromScale(0.5,0.5), Size = UDim2.fromOffset(620,400), BorderSizePixel = 0, ClipsDescendants = true, Active = true }, gui), "BackgroundColor3", "bg")
corner(window, 14)
local winStroke = new("UIStroke", { Thickness = 2.5, Color = Color3.new(1,1,1) }, window)
local gradient = new("UIGradient", { Rotation = 45 }, winStroke)
table.insert(refreshers, function() gradient.Color = ColorSequence.new(T().accent, T().accent2) end)
local winScale = new("UIScale", {}, window)

local top = paint(new("Frame", { Size = UDim2.new(1,0,0,44), BorderSizePixel = 0, Active = true, BackgroundTransparency = 1 }, window), "BackgroundColor3", "panel")
paint(new("Frame", { Position = UDim2.new(0,14,1,-1), Size = UDim2.new(1,-28,0,1), BorderSizePixel = 0, BackgroundTransparency = 0.6 }, top), "BackgroundColor3", "accent")
label(top, "◆ NEXORA HUB", SIDE_W < 132 and 13 or 15, "text", { Position = UDim2.fromOffset(12,6), Size = UDim2.fromOffset(SIDE_W + 8,18), Font = Enum.Font.GothamBlack })
label(top, "Made in Nexora", 10, "accent", { Position = UDim2.fromOffset(12,25), Size = UDim2.fromOffset(SIDE_W + 8,13) })
local search = new("TextBox", { Position = UDim2.fromOffset(SIDE_W + 22,8), Size = UDim2.new(1,-(SIDE_W + 72),0,28), PlaceholderText = "Özellik ara...", Text = "", ClearTextOnFocus = false, TextSize = 13, Font = Enum.Font.Gotham, BorderSizePixel = 0 }, top)
paint(search, "BackgroundColor3", "row")
paint(search, "TextColor3", "text")
paint(search, "PlaceholderColor3", "sub")
corner(search)
local closeBtn = button(top, "X", { Position = UDim2.new(1,-42,0,5), Size = UDim2.fromOffset(34,34) })

local side = paint(new("ScrollingFrame", { Position = UDim2.fromOffset(0,46), Size = UDim2.new(0,SIDE_W,1,-54), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, window), "BackgroundColor3", "panel")
new("UIListLayout", { Padding = UDim.new(0,4), HorizontalAlignment = Enum.HorizontalAlignment.Center }, side)
local content = new("ScrollingFrame", { Position = UDim2.fromOffset(SIDE_W + 8,50), Size = UDim2.new(1,-(SIDE_W + 16),1,-58), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, window)
new("UIListLayout", { Padding = UDim.new(0,6), SortOrder = Enum.SortOrder.LayoutOrder }, content)

local rows, tabs, current = {}, {}, "Home"
local function filterRows()
	local q = search.Text:lower()
	for _, r in ipairs(rows) do
		if q == "" then r.frame.Visible = r.cat == current
		else r.frame.Visible = r.text:find(q, 1, true) ~= nil end
	end
	for name, b in pairs(tabs) do
		b.BackgroundColor3 = (name == current and q == "") and T().accent or T().row
	end
end
local function select(name)
	current = name
	search.Text = ""
	filterRows()
	content.CanvasPosition = Vector2.zero
	content.Position = UDim2.fromOffset(SIDE_W + 28,50)
	tween(content, { Position = UDim2.fromOffset(SIDE_W + 8,50) }, 0.25)
end
for _, c in ipairs(CATEGORIES) do
	local b = button(side, c[2] .. "  " .. c[1], { Size = UDim2.new(1,-10,0,isTouch and 40 or 32), TextSize = SIDE_W < 132 and 10 or 12 })
	tabs[c[1]] = b
	b.Activated:Connect(function() select(c[1]) end)
end
search:GetPropertyChangedSignal("Text"):Connect(filterRows)
table.insert(refreshers, filterRows)

local order = 0
local function row(cat, title, desc, height)
	order += 1
	local f = paint(new("Frame", { Size = UDim2.new(1,-8,0,(height or 50) + (ROW_H - 50)), LayoutOrder = order, BorderSizePixel = 0 }, content), "BackgroundColor3", "row")
	corner(f)
	local t = label(f, title, 13, "text", { Position = UDim2.fromOffset(10,5), Size = UDim2.new(0.56,-10,0,18) })
	local d = label(f, desc or "", 11, "sub", { Position = UDim2.fromOffset(10,24), Size = UDim2.new(0.56,-10,0,(height or 50)-28), Font = Enum.Font.Gotham, TextYAlignment = Enum.TextYAlignment.Top })
	table.insert(rows, { frame = f, cat = cat, text = (title .. " " .. (desc or "") .. " " .. cat):lower() })
	return f, t, d
end

---------------------------------------------------------------- KONTROLLER
local function sync(key, fn)
	Store.on(key, fn)
	table.insert(refreshers, function() fn(Store.get(key)) end)
end
local RIGHT = Vector2.new(1,0.5)

local function toggle(cat, key, title, desc)
	local f = row(cat, title, desc)
	local b = button(f, "", { AnchorPoint = RIGHT, Position = UDim2.new(1,-10,0.5,0), Size = UDim2.fromOffset(isTouch and 66 or 52, isTouch and 36 or 26) })
	sync(key, function(v)
		b.Text = v and "AÇIK" or "KAPALI"
		b.BackgroundColor3 = v and T().accent or T().panel
	end)
	b.Activated:Connect(function()
		Store.set(key, not Store.get(key))
		notify(title .. (Store.get(key) and " açıldı" or " kapatıldı"))
	end)
end

local activeSlider
local function slider(cat, key, title, desc, min, max, step)
	Ranges[key] = { min, max }
	local f = row(cat, title, desc, 56)
	local box = new("TextBox", { AnchorPoint = Vector2.new(1,0), Position = UDim2.new(1,-10,0,5), Size = UDim2.fromOffset(60,isTouch and 26 or 20), TextSize = 12, Font = Enum.Font.GothamBold, ClearTextOnFocus = false, BorderSizePixel = 0 }, f)
	paint(box, "BackgroundColor3", "panel")
	paint(box, "TextColor3", "text")
	corner(box, 5)
	local hit = new("TextButton", { Text = "", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1,1), Position = UDim2.new(1,-12,1,-2), Size = UDim2.new(0.4,0,0,isTouch and 30 or 26) }, f)
	local bar = paint(new("Frame", { AnchorPoint = Vector2.new(0,0.5), Position = UDim2.fromScale(0,0.5), Size = UDim2.new(1,0,0,6), BorderSizePixel = 0 }, hit), "BackgroundColor3", "panel")
	corner(bar, 3)
	local fill = paint(new("Frame", { BorderSizePixel = 0 }, bar), "BackgroundColor3", "accent")
	corner(fill, 3)
	sync(key, function(v)
		box.Text = tostring(v)
		fill.Size = UDim2.fromScale((v - min) / (max - min), 1)
	end)
	local function fromX(x)
		local a = math.clamp((x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
		Store.set(key, math.clamp(min + math.floor((max - min) * a / step + 0.5) * step, min, max))
	end
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			activeSlider = { fn = fromX, input = input }
			content.ScrollingEnabled = false
			fromX(input.Position.X)
		end
	end)
	box.FocusLost:Connect(function()
		local n = tonumber(box.Text)
		if n then Store.set(key, n) else notify("Geçersiz sayı", true) end
		box.Text = tostring(Store.get(key))
	end)
end

local function dropdown(cat, key, title, desc, options)
	Options[key] = options
	local f = row(cat, title, desc)
	local b = button(f, "", { AnchorPoint = Vector2.new(1,0), Position = UDim2.new(1,-10,0,11), Size = UDim2.new(0.38,0,0,BTN_H) })
	local list = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1,0), Position = UDim2.new(1,-10,0,ROW_H - 4), Size = UDim2.new(0.38,0,0,#options*(OPT_H+2)), Visible = false }, f)
	new("UIListLayout", { Padding = UDim.new(0,2) }, list)
	local function open(v)
		list.Visible = v
		f.Size = UDim2.new(1,-8,0, v and ROW_H + #options*(OPT_H+2) or ROW_H)
	end
	for _, opt in ipairs(options) do
		local o = button(list, opt, { Size = UDim2.new(1,0,0,OPT_H) })
		o.Activated:Connect(function() Store.set(key, opt) open(false) end)
	end
	b.Activated:Connect(function() open(not list.Visible) end)
	sync(key, function(v) b.Text = v .. "  (seç)" end)
end

local capturing
local function keybind(cat, key, title)
	if isTouch then return end -- telefonda klavye yok, ekran butonları var
	local f = row(cat, title, "Tıkla ve tuşa bas. Backspace: kaldır")
	local b = button(f, "", { AnchorPoint = RIGHT, Position = UDim2.new(1,-10,0.5,0), Size = UDim2.fromOffset(110,28) })
	sync(key, function(v) b.Text = v end)
	b.Activated:Connect(function()
		if capturing then capturing.button.Text = Store.get(capturing.key) end
		capturing = { key = key, button = b }
		b.Text = "..."
	end)
end

local function textInput(cat, key, title, desc)
	local f = row(cat, title, desc)
	local box = new("TextBox", { AnchorPoint = RIGHT, Position = UDim2.new(1,-10,0.5,0), Size = UDim2.new(0.38,0,0,BTN_H), ClearTextOnFocus = false, TextSize = 13, Font = Enum.Font.Gotham, BorderSizePixel = 0 }, f)
	paint(box, "BackgroundColor3", "panel")
	paint(box, "TextColor3", "text")
	corner(box)
	sync(key, function(v) box.Text = v end)
	box.FocusLost:Connect(function() Store.set(key, box.Text) end)
end

local function action(cat, title, desc, text, fn)
	local f = row(cat, title, desc)
	local b = button(f, text, { AnchorPoint = RIGHT, Position = UDim2.new(1,-10,0.5,0), Size = UDim2.fromOffset(100,BTN_H) })
	b.Activated:Connect(function()
		local ok, err = pcall(fn)
		if not ok then notify("Hata: " .. tostring(err), true) end
	end)
end

local function info(cat, title, height)
	local _, _, d = row(cat, title, "", height)
	d.Size = UDim2.new(1,-20,0,height - 28)
	return d, rows[#rows]
end

---------------------------------------------------------------- KATEGORİ İÇERİKLERİ
local statusText = info("Home", "Sistem durumu", 74)
local activeText = info("Home", "Çalışan özellikler", 90)

local function resetKeys(list)
	for _, k in ipairs(list) do Store.set(k, Defaults[k]) end
end
local function resetAll()
	local keys = {}
	for k in pairs(Defaults) do table.insert(keys, k) end
	resetKeys(keys)
	notify("Tüm ayarlar varsayılana döndü")
end
local MOVE_KEYS = { "speedOn","speed","jumpOn","jumpPower","infJump","fly","flySpeed","flyVertical","flyMode","flyCeiling","noclip","clickTp" }

action("Home", "Hepsini kapat", "Tüm açık özellikleri durdurur", "Kapat", function()
	for _, k in ipairs({ "speedOn","jumpOn","infJump","fly","noclip","clickTp","espPlayers","espNpcs","espObjects","fullbright","noFog","timeOn","gravityOn","fovOn" }) do
		Store.set(k, false)
	end
	notify("Tüm özellikler kapatıldı")
end)

toggle("Movement", "speedOn", "WalkSpeed", "Seçilen hız sürekli korunur")
slider("Movement", "speed", "Hız", "stud/sn", 0, 500, 1)
toggle("Movement", "jumpOn", "Jump Power", "Zıplama gücünü sabitler")
slider("Movement", "jumpPower", "Zıplama gücü", "", 0, 500, 1)
toggle("Movement", "infJump", "Infinite Jump", "Havadayken tekrar zıpla (uçuşta pasif)")
toggle("Movement", "fly", "Fly", "WASD / joystick, yukarı-aşağı tuşları")
slider("Movement", "flySpeed", "Uçuş hızı", "Yatay hız", 5, 500, 5)
slider("Movement", "flyVertical", "Dikey hız", "Yükselme ve alçalma", 5, 300, 5)
slider("Movement", "flyCeiling", "Yükseklik sınırı", "Uçuş başlangıcına göre; 0 = sınırsız", 0, 1000, 10)
dropdown("Movement", "flyMode", "Uçuş modu", "Kamera yönü veya yatay düzlem", { "Kamera yönü","Yatay" })
toggle("Movement", "noclip", "Noclip", "Karakter çarpışmasını kapatır (test)")
action("Movement", "Hareketi sıfırla", "Hareket ayarlarını varsayılana döndürür", "Sıfırla", function() resetKeys(MOVE_KEYS) notify("Hareket sıfırlandı") end)

toggle("Visuals", "highlight", "Highlight", "En yakın hedefler (profil sınırı kadar)")
toggle("Visuals", "box", "Box ESP", "2D kutu")
dropdown("Visuals", "boxStyle", "Kutu stili", "", { "Köşeli","Tam" })
toggle("Visuals", "showName", "İsim", "")
toggle("Visuals", "showDistance", "Mesafe", "")
toggle("Visuals", "showHealth", "Can", "Metin ve can çubuğu")
toggle("Visuals", "skeleton", "Skeleton", "R6 (parça merkezleri) ve R15")
toggle("Visuals", "teamColor", "Takım rengi", "Takımlı oyuncularda takım rengi")
toggle("Visuals", "visCheck", "Görünürlük kontrolü", "Engel arkasındakiler soluk çizilir")
dropdown("Visuals", "playerColor", "Oyuncu rengi", "", ColorNames)
dropdown("Visuals", "npcColor", "NPC rengi", "", ColorNames)
dropdown("Visuals", "objectColor", "Nesne rengi", "", ColorNames)

toggle("ESP / Debug", "espPlayers", "Player ESP", "Diğer oyuncular")
toggle("ESP / Debug", "espNpcs", "NPC ESP", "Oyuncu olmayan Humanoid modelleri")
toggle("ESP / Debug", "espObjects", "Egg / Nesne ESP", "İsim filtresi veya DebugObject etiketi")
textInput("ESP / Debug", "objectFilter", "İsim filtresi", "Boşsa yalnızca etiketliler")
toggle("ESP / Debug", "hideInBase", "Base filtresi", "Adında 'base' geçen klasör/model içini gizle")
slider("ESP / Debug", "maxDistance", "Azami mesafe", "stud", 50, 5000, 50)
action("ESP / Debug", "Yeniden tara", "Hedef listesini baştan kurar", "Tara", function() rebuildESP() notify("Tarama tamamlandı") end)

local charText = info("Player", "Karakter", 74)
local savedCF
action("Player", "Konumu kaydet", "Test noktası oluşturur", "Kaydet", function()
	if not Char.root then notify("Karakter yok", true) return end
	savedCF = Char.root.CFrame
	notify("Konum kaydedildi")
end)
action("Player", "Kayıtlı konuma dön", "Sunucu doğrulaması geri alabilir", "Işınlan", function()
	if not (savedCF and Char.model) then notify("Kayıt veya karakter yok", true) return end
	Char.model:PivotTo(savedCF)
end)
toggle("Player", "clickTp", "Tıkla ışınlan", isTouch and "Dünyada bir yere dokun" or "Ctrl + sol tık")
action("Player", "Yeniden doğ", "Canı sıfırlar", "Reset", function()
	if Char.hum then Char.hum.Health = 0 end
end)

toggle("Environment", "fullbright", "Fullbright", "Yalnızca senin ekranında")
toggle("Environment", "noFog", "Sisi kaldır", "Fog ve Atmosphere yoğunluğu")
toggle("Environment", "timeOn", "Saati sabitle", "")
slider("Environment", "clock", "Saat", "0-24", 0, 24, 0.5)
toggle("Environment", "gravityOn", "Yerçekimi", "İstemci fiziği")
slider("Environment", "gravity", "Yerçekimi değeri", "Varsayılan ~196", 0, 500, 1)
toggle("Environment", "fovOn", "Kamera FOV", "Başka kamera scripti varsa çakışabilir")
slider("Environment", "fov", "FOV", "", 40, 120, 1)

toggle("Advanced", "debug", "Debug modu", "Durum panelinde ayrıntı gösterir")
keybind("Advanced", "flyKey", "Fly tuşu")
keybind("Advanced", "noclipKey", "Noclip tuşu")
keybind("Advanced", "speedKey", "WalkSpeed tuşu")
keybind("Advanced", "espKey", "Player ESP tuşu")
keybind("Advanced", "upKey", "Uçuş: yukarı")
keybind("Advanced", "downKey", "Uçuş: aşağı")
local unload
local unloadArmed = 0
action("Advanced", "Menüyü kaldır", "Her şeyi geri alır. İki kez bas", "Kaldır", function()
	if os.clock() - unloadArmed < 3 then unload() else unloadArmed = os.clock() notify("Onay için tekrar bas") end
end)

keybind("Settings", "menuKey", "Menü tuşu")
toggle("Settings", "quickButtons", "Hızlı butonlar", "Telefonda üstteki FLY / NOCLIP / HIZ / ESP")
dropdown("Settings", "theme", "Tema", "", { "Gece Mavisi","Karbon","Kızıl" })
slider("Settings", "scale", "Arayüz ölçeği", "%", 60, 140, 5)
toggle("Settings", "notifications", "Bildirimler", "Hata bildirimleri her zaman görünür")
toggle("Settings", "animations", "Animasyonlar", "")
local cfgRow = row("Settings", "Config (JSON)", "Dışa aktar, kopyala; yapıştırıp içe aktar", 86)
local cfgBox = new("TextBox", { Position = UDim2.new(0,10,0,48), Size = UDim2.new(1,-20,0,30), Text = "", PlaceholderText = "{ ... }", ClearTextOnFocus = false, ClipsDescendants = true, TextSize = 11, Font = Enum.Font.Code, BorderSizePixel = 0 }, cfgRow)
paint(cfgBox, "BackgroundColor3", "panel")
paint(cfgBox, "TextColor3", "text")
action("Settings", "Dışa aktar", "Ayarları yukarıdaki kutuya yazar", "Aktar", function()
	cfgBox.Text = HttpService:JSONEncode(Store.values)
	cfgBox:CaptureFocus()
end)
action("Settings", "İçe aktar", "Geçersiz değerler atlanır", "Yükle", function()
	local ok, data = pcall(HttpService.JSONDecode, HttpService, cfgBox.Text)
	if not ok or type(data) ~= "table" then notify("Geçersiz JSON", true) return end
	local skipped = 0
	for k, v in pairs(data) do
		if not Store.set(k, v) then skipped += 1 end
	end
	notify("Config yüklendi, atlanan: " .. skipped)
end)
action("Settings", "Reset Settings", "Her şeyi varsayılana döndürür", "Sıfırla", resetAll)

dropdown("Performance", "profile", "Profil", "ESP yenileme hızı ve Highlight sınırı", { "Düşük","Dengeli","Yüksek" })
toggle("Performance", "overlay", "FPS / Ping göstergesi", "Sol üstte küçük panel")
local perfText = info("Performance", "Canlı ölçümler", 74)

local helpText = info("Information", "Kontroller", 120)
helpText.Text = isTouch and "Menü: X ile kapat, N butonu ile aç\nÜstteki butonlar: Fly, Noclip, Hız, ESP\nUçuş: joystick + YUKARI / AŞAĞI\nIşınlanma: özelliği aç, yere dokun" or "Menü: ayarlanan tuş veya N butonu\nPencere: üst çubuktan sürükle, sağ alt köşeden boyutlandır\nSlider: sürükle veya değeri yaz\nIşınlanma: Ctrl + tık"
local limitText = info("Information", "Sınırlar", 130)
limitText.Text = "Her şey istemcide çalışır. Sunucu hareketi reddedebilir. Ortam değişiklikleri diğer oyunculara görünmez. Config, DataStore kodu olmadan kalıcı değildir. StreamingEnabled açıkken uzaktaki nesneler istemcide bulunmaz."

---------------------------------------------------------------- PENCERE DAVRANIŞI
local function fitScale()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280,720)
	if isTouch then
		-- telefonda pencereyi küçültmek yerine ekrana göre boyutlandır (butonlar basılabilir kalsın)
		window.Size = UDim2.fromOffset(math.clamp(vp.X - 20, 300, 620), math.clamp(vp.Y - 70, 220, 400))
	end
	local fit = math.min(1, (vp.X - 16) / window.Size.X.Offset, (vp.Y - 70) / window.Size.Y.Offset)
	return math.max(0.4, fit * Store.get("scale") / 100)
end
local opened, animId = true, 0
local onOpenChanged = {}
local function setOpen(v)
	opened = v
	for _, fn in ipairs(onOpenChanged) do fn() end
	animId += 1
	local id = animId
	if v then
		window.Visible = true
		winScale.Scale = fitScale() * 0.85
		tween(winScale, { Scale = fitScale() }, 0.3)
	else
		tween(winScale, { Scale = fitScale() * 0.85 }, 0.15)
		task.delay(Store.get("animations") and 0.15 or 0, function()
			if id == animId then window.Visible = false end
		end)
	end
end
closeBtn.Activated:Connect(function() setOpen(false) end)
Store.on("scale", function() winScale.Scale = fitScale() end)
local camBag = root_bag:add(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	watchViewport()
	winScale.Scale = fitScale()
	applyEnv()
	rebuildESP()
end))

local openBtn = button(gui, "N", { Position = UDim2.new(0,10,0.3,0), Size = UDim2.fromOffset(48,48), TextSize = 22, Font = Enum.Font.GothamBlack, ZIndex = 10 })
paint(new("UIStroke", { Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, openBtn), "Color", "accent")
openBtn.Activated:Connect(function() setOpen(not opened) end)
if isTouch then
	openBtn.Visible = false -- menü açıkken içeriğin üstünü kapatmasın
	table.insert(onOpenChanged, function() openBtn.Visible = not opened end)
end

-- ekran döndürülünce pencereyi yeniden sığdır
local vpConn
local function watchViewport()
	if vpConn then vpConn:Disconnect() end
	local cam = workspace.CurrentCamera
	if not cam then return end
	vpConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		window.Position = UDim2.fromScale(0.5,0.5)
		winScale.Scale = fitScale()
	end)
end
watchViewport()
root_bag:add(function() if vpConn then vpConn:Disconnect() end end)

local function flyButton(text, offset, dir)
	local b = button(gui, text, { AnchorPoint = Vector2.new(1,0.5), Position = UDim2.new(1,-16,0.42,offset), Size = UDim2.fromOffset(60,60), Visible = false, TextSize = 12, BackgroundTransparency = 0.2 })
	b.InputBegan:Connect(function(i)
		if i.UserInputType ~= Enum.UserInputType.Touch and i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		mobileVertical = dir
		-- parmak butonun dışına kaysa bile bırakınca dursun
		local c
		c = i.Changed:Connect(function()
			if i.UserInputState == Enum.UserInputState.End or i.UserInputState == Enum.UserInputState.Cancel then
				mobileVertical = 0
				c:Disconnect()
			end
		end)
	end)
	Store.on("fly", function(on) b.Visible = on and UIS.TouchEnabled mobileVertical = 0 end)
end
flyButton("YUKARI", -34, 1)
flyButton("AŞAĞI", 34, -1)

-- telefon için hızlı butonlar (klavye tuşlarının yerine)
if isTouch then
	local bar = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5,0), Position = UDim2.new(0.5,0,0,4), Size = UDim2.fromOffset(280,38), Visible = false }, gui)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0,6), HorizontalAlignment = Enum.HorizontalAlignment.Center }, bar)
	local function refreshBar() bar.Visible = not opened and Store.get("quickButtons") end
	table.insert(onOpenChanged, refreshBar)
	Store.on("quickButtons", refreshBar)
	for _, q in ipairs({ {"FLY","fly"}, {"NOCLIP","noclip"}, {"HIZ","speedOn"}, {"ESP","espPlayers"} }) do
		local b = button(bar, q[1], { Size = UDim2.fromOffset(64,38), TextSize = 12 })
		sync(q[2], function(v) b.BackgroundColor3 = v and T().accent or T().panel end)
		b.Activated:Connect(function() Store.set(q[2], not Store.get(q[2])) end)
	end
end

local grip = button(window, "◢", { AnchorPoint = Vector2.new(1,1), Position = UDim2.fromScale(1,1), Size = UDim2.fromOffset(22,22), TextSize = 11, ZIndex = 5 })
grip.Visible = not isTouch
local drag
local function startDrag(mode, input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		drag = { mode = mode, input = input, start = input.Position, pos = window.Position, size = window.Size }
	end
end
top.InputBegan:Connect(function(i) if not isTouch then startDrag("move", i) end end)
grip.InputBegan:Connect(function(i) startDrag("size", i) end)

local function samePointer(active, input)
	if active.UserInputType == Enum.UserInputType.Touch then return input == active end
	return input.UserInputType == Enum.UserInputType.MouseMovement
end
root_bag:add(UIS.InputChanged:Connect(function(input)
	if activeSlider and samePointer(activeSlider.input, input) then activeSlider.fn(input.Position.X) end
	if drag and samePointer(drag.input, input) then
		local d = input.Position - drag.start
		if drag.mode == "move" then
			local p = drag.pos
			window.Position = UDim2.new(p.X.Scale, p.X.Offset + d.X, p.Y.Scale, p.Y.Offset + d.Y)
		else
			local s = winScale.Scale
			local w = math.clamp(drag.size.X.Offset + d.X / s, 460, 900)
			local h = math.clamp(drag.size.Y.Offset + d.Y / s, 280, 640)
			local p = drag.pos
			window.Size = UDim2.fromOffset(w, h)
			-- merkez çapalı pencerede sol üst köşe sabit kalsın
			window.Position = UDim2.new(p.X.Scale, p.X.Offset + (w - drag.size.X.Offset)*s/2, p.Y.Scale, p.Y.Offset + (h - drag.size.Y.Offset)*s/2)
		end
	end
end))
root_bag:add(UIS.InputEnded:Connect(function(input)
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
		if activeSlider and activeSlider.input == input or t == Enum.UserInputType.MouseButton1 then
			activeSlider = nil
			content.ScrollingEnabled = true
		end
		if drag and (drag.input == input or t == Enum.UserInputType.MouseButton1) then drag = nil end
	end
end))

---------------------------------------------------------------- GİRDİ YÖNETİMİ
local NAMES = { speedOn="WalkSpeed", jumpOn="JumpPower", infJump="Infinite Jump", fly="Fly", noclip="Noclip", clickTp="Tıkla ışınlan",
	espPlayers="Player ESP", espNpcs="NPC ESP", espObjects="Nesne ESP", fullbright="Fullbright", noFog="Sis kapalı", timeOn="Sabit saat", gravityOn="Yerçekimi", fovOn="FOV" }
local binds = { flyKey = "fly", noclipKey = "noclip", speedKey = "speedOn", espKey = "espPlayers" }
root_bag:add(UIS.InputBegan:Connect(function(input, processed)
	if capturing then
		if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		local name = input.KeyCode.Name
		if name == "Backspace" then
			name = capturing.key == "menuKey" and Defaults.menuKey or "None"
		end
		Store.set(capturing.key, name)
		capturing.button.Text = Store.get(capturing.key)
		capturing = nil
		return
	end
	if UIS:GetFocusedTextBox() then return end
	if input.KeyCode.Name == Store.get("menuKey") then setOpen(not opened) return end
	if processed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if Store.get("clickTp") and UIS:IsKeyDown(Enum.KeyCode.LeftControl) and Char.model then
			local cam = workspace.CurrentCamera
			local m = UIS:GetMouseLocation()
			local ray = cam:ViewportPointToRay(m.X, m.Y)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { Char.model }
			local hit = workspace:Raycast(ray.Origin, ray.Direction * 2000, params)
			if hit then Char.model:PivotTo(CFrame.new(hit.Position + Vector3.new(0,4,0))) end
		end
		return
	end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	for bindKey, feature in pairs(binds) do
		if Store.get(bindKey) ~= "None" and input.KeyCode.Name == Store.get(bindKey) then
			Store.set(feature, not Store.get(feature))
			notify(NAMES[feature] .. ": " .. (Store.get(feature) and "açık" or "kapalı"))
		end
	end
end))

local function teleportTo(screenPos)
	local cam = workspace.CurrentCamera
	if not (cam and Char.model) then return end
	local ray = cam:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { Char.model }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 2000, params)
	if hit then Char.model:PivotTo(CFrame.new(hit.Position + Vector3.new(0,4,0))) end
end
root_bag:add(UIS.TouchTapInWorld:Connect(function(pos, processed)
	if not processed and Store.get("clickTp") then teleportTo(pos) end
end))

---------------------------------------------------------------- TEMA + PERFORMANS
local function applyTheme()
	for i = #themed, 1, -1 do
		local t = themed[i]
		if t[1].Parent then t[1][t[2]] = T()[t[3]] else table.remove(themed, i) end
	end
	for _, fn in ipairs(refreshers) do fn() end
end
Store.on("theme", applyTheme)

local overlay = label(gui, "", 12, "text", { Position = UDim2.fromOffset(10,isTouch and 46 or 6), Size = UDim2.fromOffset(220,18), TextStrokeTransparency = 0.4 })
Store.on("overlay", function(v) overlay.Visible = v end)

local frames, elapsed = 0, 0
Loop.set("Render", "fpsCount", function(dt)
	frames += 1
	elapsed += dt
end)
Loop.set("Beat", "status", function()
	local fps = elapsed > 0 and math.floor(frames / elapsed + 0.5) or 0
	frames, elapsed = 0, 0
	local ping = math.floor(player:GetNetworkPing() * 1000 + 0.5)
	if overlay.Visible then overlay.Text = ("FPS %d  |  Ping %d ms"):format(fps, ping) end
	if not window.Visible then return end
	local count = 0
	for _ in pairs(ESP.entries) do count += 1 end
	local active = {}
	for k, n in pairs(NAMES) do if Store.get(k) then table.insert(active, n) end end
	table.sort(active)
	activeText.Text = #active > 0 and table.concat(active, ", ") or "Hiçbiri"
	statusText.Text = ("Karakter: %s\nProfil: %s | Hedef: %d"):format(Char.hum and "hazır" or "bekleniyor", Store.get("profile"), count)
	if Store.get("debug") then
		local conns = 0
		for _, p in pairs(Loop.phases) do for _ in pairs(p.tasks) do conns += 1 end end
		statusText.Text ..= " | Görev: " .. conns
	end
	charText.Text = Char.hum and ("Can: %d/%d\nWalkSpeed: %s | Konum: %s"):format(math.floor(Char.hum.Health), math.floor(Char.hum.MaxHealth), tostring(Char.hum.WalkSpeed), tostring(Char.root.Position:Floor())) or "Karakter bekleniyor"
	perfText.Text = ("FPS: %d | Ping: %d ms\nBellek: %d MB | ESP hedefi: %d"):format(fps, ping, Stats:GetTotalMemoryUsageMb(), count)
end, 0.5)

---------------------------------------------------------------- BAŞLATMA / KALDIRMA
function unload()
	-- önce özellikleri kapat ki orijinal değerler geri yüklensin
	for k, def in pairs(Defaults) do
		if def == false or type(def) == "boolean" then
			if k ~= "animations" and k ~= "notifications" then Store.set(k, false) end
		end
	end
	root_bag:clean()
	Move.noclipBag:clean()
	Char.bag:clean()
end
root_bag:add(player.CharacterAdded:Connect(bindCharacter))
root_bag:add(player.CharacterRemoving:Connect(unbindCharacter))
root_bag:add(gui.AncestryChanged:Connect(function(_, parent)
	if not parent then task.defer(unload) end
end))

applyTheme()
filterRows()
winScale.Scale = fitScale()
if player.Character then task.spawn(bindCharacter, player.Character) end
notify(isTouch and "Nexora Hub hazır" or ("Nexora Hub hazır. Menü: " .. Store.get("menuKey")))
