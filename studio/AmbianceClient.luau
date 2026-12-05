-- AmbianceClient: the living lobby. Client only, nothing here touches gameplay.
--  * MicrowaveIsland.13_Flottants: every model floats (Amp, Vit), spins (Tour, rad/s) and can fly around the island (Orbite, rad/s)
--  * rare items orbit around the giant microwave above the fountain; it flies up during a Mythique show (the giant head needs the place)
--  * light particles (tag "VfxAmbiance") only run near the camera
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")

local island = workspace:WaitForChild("MicrowaveIsland")
local flottants = island:WaitForChild("13_Flottants")
local centre = island:WaitForChild("06_Centre")
local Objets = RS:WaitForChild("Shared"):WaitForChild("Objets")

local VFX_DIST = 130 -- studs: particles further than this are off
local RARES = { "6-5", "1-5", "6-4", "2-5", "5-5", "4-5", "3-5", "6-3" } -- shown around the giant microwave
local RAYON, TAILLE = 21, 5.2

local list = {} -- { parts, offsets, base, amp, vit, tour, orbite, phase, lift }
local function add(m, base, opt)
	local e = { parts = {}, off = {}, base = base or m:GetPivot(), phase = math.random() * 6.28 }
	for k, v in opt do e[k] = v end
	local inv = m:GetPivot():Inverse()
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then table.insert(e.parts, p); table.insert(e.off, inv * p.CFrame) end
	end
	table.insert(list, e)
	return e
end

local geant
local function watch(m)
	if not m:IsA("Model") then return end
	task.wait(0.2) -- every part of the model is there (streaming)
	local e = add(m, nil, { amp = m:GetAttribute("Amp") or 1, vit = m:GetAttribute("Vit") or 0.5, tour = m:GetAttribute("Tour") or 0, orbite = m:GetAttribute("Orbite") or 0 })
	if m.Name == "MicroGeant" then geant = e; e.lift = true; e.phase = 0 end
end
for _, m in flottants:GetChildren() do task.spawn(watch, m) end
flottants.ChildAdded:Connect(watch)

-- the rare items around the microwave: the dream of every new player
task.spawn(function()
	while not geant do task.wait(0.2) end
	local f = Instance.new("Folder"); f.Name = "VitrineDuCiel"; f.Parent = workspace
	for i, key in RARES do
		local tpl = Objets:FindFirstChild(key)
		if tpl then
			local m = tpl:Clone()
			for _, d in m:GetDescendants() do
				if d:IsA("Light") then d:Destroy()
				elseif d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.CastShadow = false end
			end
			local _, s = m:GetBoundingBox()
			m:ScaleTo(m:GetScale() * TAILLE / math.max(s.X, s.Y, s.Z))
			m.Parent = f
			add(m, geant.base * CFrame.new(0, 9, 0), { amp = 0.9, vit = 1.1, tour = 1, orbite = 0, lift = true, ring = i / #RARES * 2 * math.pi, phase = i })
		end
	end
end)

-- one BulkMoveTo for everything
local up, far = 0, 0
local parts, cfs = {}, {}
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	local show = centre:FindFirstChild("EvenementMythique") ~= nil
	up += ((show and 1 or 0) - up) * math.min(1, dt * 1.6)
	far += 1
	table.clear(parts); table.clear(cfs)
	local cam = workspace.CurrentCamera.CFrame.Position
	local n = 0
	for i, e in list do
		-- far models move every third frame: nobody can tell, and it is much lighter
		if e.lift or (far + i) % 3 == 0 or (e.base.Position - cam).Magnitude < 140 then
			local cf = e.base
			if e.orbite ~= 0 then cf = CFrame.Angles(0, t * e.orbite, 0) * cf end
			local y = math.sin(t * e.vit + e.phase) * e.amp + (e.lift and up * 85 or 0)
			if e.ring then
				local a = e.ring + t * 0.25
				cf = CFrame.new(cf.Position + Vector3.new(math.cos(a) * RAYON, y, math.sin(a) * RAYON)) * CFrame.Angles(0, t * e.tour + e.phase, 0)
			else
				cf = CFrame.new(0, y, 0) * cf * CFrame.Angles(0, t * e.tour, 0)
			end
			for k, p in e.parts do n += 1; parts[n] = p; cfs[n] = cf * e.off[k] end
		end
	end
	if n > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
end)

-- particles only near the camera
task.spawn(function()
	while true do
		local cam = workspace.CurrentCamera.CFrame.Position
		for _, e in CollectionService:GetTagged("VfxAmbiance") do
			local p = e:FindFirstAncestorWhichIsA("BasePart")
			if p then e.Enabled = (p.Position - cam).Magnitude < (e:GetAttribute("Dist") or VFX_DIST) end
		end
		task.wait(0.6)
	end
end)
