-- MythiqueService: the server-wide show of a Mythique machine pull.
-- C.MACHINE.MythicDelay seconds after the pull (when the reveal on the puller's screen says "regarde au centre"),
-- the player's avatar appears GIANT on a glowing disc above the fountain at the centre of the map, facing the
-- player's base, with the item floating above its head; it cheers, then dances (Roblox default R15 emotes).
-- Every visual effect is client-side (MachineClient > Mythique) and reads the event model + its attributes.
-- One giant at a time: further Mythiques queue up (MAX_QUEUE), the rest only get the banner on clients.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local C = require(RS.Shared.TowerConfig)
local PlotService = require(script.Parent.PlotService)
local Remotes = RS.Shared.Remotes
local Objets = RS.Shared:WaitForChild("Objets")

local MythiqueService = {}

local SCALE = 7.5 -- a ~5.5-stud avatar becomes ~41 studs tall
local ITEM_SIZE = 10 -- studs, biggest side of the item above the giant's head
local MAX_QUEUE = 3
local LIFT = 7 -- studs between the top of the fountain and the disc
local ANIM_CHEER = "rbxassetid://507770677" -- R15 default /e cheer
local ANIM_DANCE = "rbxassetid://507771019" -- R15 default /e dance

local centre = workspace:WaitForChild("MicrowaveIsland"):WaitForChild("06_Centre")
local queue, running = {}, false

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do p[k] = v end
	return p
end

-- the avatar as a model: from the user id (works even if the player already left), else a copy of the character
local function avatarOf(userId, player)
	local ok, model = pcall(function() return Players:CreateHumanoidModelFromUserId(userId) end)
	if ok and model then return model end
	local char = player and player.Character
	if char then
		char.Archivable = true
		local c = char:Clone()
		return c
	end
	return nil
end

local function prepareGiant(model)
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ForceField") or d:IsA("Sound") or d:IsA("Tool") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true; d.Anchored = false
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not hum or not root then return nil end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	pcall(function() hum.EvaluateStateMachine = false end) -- a statue: no physics states
	root.Anchored = true
	model.PrimaryPart = root
	model.Name = "AvatarGeant"
	return hum, root
end

local function itemModel(key)
	local tpl = Objets:FindFirstChild(key)
	if not tpl then return nil end
	local m = tpl:Clone()
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false end
	end
	local _, s = m:GetBoundingBox()
	m:ScaleTo(m:GetScale() * (ITEM_SIZE / math.max(s.X, s.Y, s.Z)))
	m.Name = "Objet"
	return m
end

local function run(entry)
	local waitFor = entry.t0 + C.MACHINE.MythicDelay - os.clock()
	if waitFor > 0 then task.wait(waitFor) end
	local t = os.clock()
	while not entry.ready and os.clock() - t < 4 do task.wait(0.1) end -- the avatar fetch can be slow
	local fountain = centre:FindFirstChild("Fontaine")
	local fcf, fsz
	if fountain then fcf, fsz = fountain:GetBoundingBox() end
	local base = fcf and Vector3.new(fcf.X, fcf.Y + fsz.Y / 2 + LIFT, fcf.Z) or Vector3.new(0, 38, 0)
	-- face the puller's base (or the spawn side if it is gone)
	local look = Vector3.new(0, 0, 1)
	local plot = entry.player and entry.player.Parent and PlotService.Get(entry.player)
	local anchor = plot and plot:FindFirstChild("TowerAnchor")
	if anchor then
		local d = (anchor.Position - base) * Vector3.new(1, 0, 1)
		if d.Magnitude > 1 then look = d.Unit end
	end
	local facing = CFrame.lookAt(base, base + look)

	local ev = Instance.new("Model")
	ev.Name = "EvenementMythique"
	ev.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- every client gets it, wherever they stand
	-- glowing disc the giant stands on (clients add beams, rings and particles around it)
	local disc = part({ Name = "Disque", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 26, 26),
		CFrame = CFrame.new(base) * CFrame.Angles(0, 0, math.rad(90)), Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 70, 160), Transparency = 0.1 })
	disc.Parent = ev
	local rim = part({ Name = "Bord", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 31, 31),
		CFrame = CFrame.new(base - Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90)), Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 235, 250), Transparency = 0.35 })
	rim.Parent = ev
	local ancre = part({ Name = "Ancre", Size = Vector3.new(1, 1, 1), CFrame = facing + Vector3.new(0, 0.6, 0), Transparency = 1 })
	ancre.Parent = ev

	local top = base + Vector3.new(0, 44, 0)
	local giant = entry.avatar
	if giant then
		local hum = prepareGiant(giant)
		if hum then
			-- the joints only settle inside the workspace: measure it for two frames under the island
			-- (above FallenPartsDestroyHeight, which would delete the unanchored limbs)
			giant:ScaleTo(SCALE)
			giant:PivotTo(facing.Rotation + Vector3.new(base.X, math.max(workspace.FallenPartsDestroyHeight + 120, -200), base.Z))
			giant.Parent = workspace
			RunService.Heartbeat:Wait()
			RunService.Heartbeat:Wait()
			local cf, size = giant:GetBoundingBox()
			local rootToFeet = giant:GetPivot().Y - (cf.Y - size.Y / 2)
			giant:PivotTo(facing.Rotation + Vector3.new(base.X, base.Y + 0.6 + rootToFeet, base.Z))
			top = Vector3.new(base.X, base.Y + 0.6 + size.Y, base.Z)
			giant.Parent = ev
		else
			giant:Destroy()
			giant = nil
		end
	end
	local tete = part({ Name = "Tete", Size = Vector3.new(1, 1, 1), CFrame = facing.Rotation + top, Transparency = 1 })
	tete.Parent = ev
	local item = itemModel(entry.key)
	if item then
		item:PivotTo(CFrame.new(top + Vector3.new(0, ITEM_SIZE * 0.5 + 4, 0)))
		item.Parent = ev
	end

	local it = C.ItemByKey[entry.key]
	ev:SetAttribute("Joueur", entry.name)
	ev:SetAttribute("UserId", entry.userId)
	ev:SetAttribute("Objet", entry.key)
	ev:SetAttribute("NomObjet", it and it.Name or entry.key)
	ev:SetAttribute("Hauteur", top.Y - base.Y)
	ev:SetAttribute("Debut", workspace:GetServerTimeNow())
	ev:SetAttribute("Duree", C.MACHINE.MythicDuration)
	ev.Parent = centre
	task.wait(0.5) -- let the model stream to the clients before telling them (they also wait for it)

	if giant then
		local hum = giant:FindFirstChildOfClass("Humanoid")
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = hum
		local function load(id, looped)
			local a = Instance.new("Animation")
			a.AnimationId = id
			local ok, track = pcall(animator.LoadAnimation, animator, a)
			if ok and track then track.Looped = looped end
			return ok and track or nil
		end
		local cheer, dance = load(ANIM_CHEER, false), load(ANIM_DANCE, true)
		task.delay(0.9, function() -- after the lightning strike
			if not ev.Parent then return end
			if cheer then
				cheer:Play(0.2)
				task.delay(math.max(cheer.Length, 1.6), function()
					if ev.Parent and dance then cheer:Stop(0.4); dance:Play(0.4) end
				end)
			elseif dance then
				dance:Play(0.4)
			end
		end)
	end

	Remotes.Mythique:FireAllClients(ev, {
		Name = entry.name, UserId = entry.userId, Key = entry.key, Duration = C.MACHINE.MythicDuration,
	})
	task.wait(C.MACHINE.MythicDuration)
	ev:Destroy()
	task.wait(0.8)
end

-- called by MachineService right after the pull
function MythiqueService.Trigger(player, key)
	if #queue >= MAX_QUEUE then
		-- too many at once: clients still get the banner, without the giant
		Remotes.Mythique:FireAllClients(nil, { Name = player.DisplayName, UserId = player.UserId, Key = key, Duration = 0 })
		return
	end
	local entry = { player = player, key = key, t0 = os.clock(), userId = player.UserId, name = player.DisplayName }
	task.spawn(function() -- preloaded during the reveal
		entry.avatar = avatarOf(player.UserId, player)
		entry.ready = true
	end)
	table.insert(queue, entry)
	if running then return end
	running = true
	task.spawn(function()
		while #queue > 0 do
			local e = table.remove(queue, 1)
			local ok, err = pcall(run, e)
			if not ok then warn("[Mythique] " .. tostring(err)) end
		end
		running = false
	end)
end

return MythiqueService
