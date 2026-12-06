-- MicroOndesAnim: the moving pieces of the stud microwaves (ServerStorage.MachinesStud, installer.luau), on every client.
--  * models tagged "AnimMO": every part turns about the up axis of the model's part "Axe" (attribute Spin, degrees/s),
--    floats (Bob, studs at scale 1, period Periode), rocks about the front axis (Roulis, degrees) and cycles its colour (Teinte, turns/s)
--  * beams tagged "EclairMO": Tesla arcs that crackle (random bend, flicker)
-- The parts are anchored and only moved here (the server never sees it). Positions are rebuilt every frame from the
-- Axe, which only the server moves, so a microwave that is moved, rebuilt or scaled stays right.
local CS = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local DIST = 170 -- studs: farther microwaves stay still
local AXE = 0.2  -- size of the Axe at scale 1

local items = {} -- [model] = record

local function capture(m)
	local axe = m:FindFirstChild("Axe")
	if not axe or not m:IsDescendantOf(workspace) then items[m] = nil; return end
	local rec = { model = m, axe = axe, size = axe.Size.X, parts = {}, offsets = {}, cfs = {}, hsv = {}, phase = math.random() * 10 }
	rec.spin = math.rad(m:GetAttribute("Spin") or 0)
	rec.bob = m:GetAttribute("Bob") or 0
	rec.period = math.max(m:GetAttribute("Periode") or 1.6, 0.1)
	rec.hue = m:GetAttribute("Teinte") or 0
	rec.rock = math.rad(m:GetAttribute("Roulis") or 0)
	local base = axe.CFrame
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p ~= axe then
			table.insert(rec.parts, p)
			table.insert(rec.offsets, base:ToObjectSpace(p.CFrame))
			if rec.hue ~= 0 then
				local h, s, v = p.Color:ToHSV()
				rec.hsv[#rec.parts] = { h, s, v }
			end
		end
	end
	items[m] = rec
end

local function added(m)
	if not m:IsA("Model") then return end
	task.defer(capture, m) -- one frame later: the whole model has arrived
end
CS:GetInstanceAddedSignal("AnimMO"):Connect(added)
CS:GetInstanceRemovedSignal("AnimMO"):Connect(function(m) items[m] = nil end)
for _, m in CS:GetTagged("AnimMO") do added(m) end

-- Tesla arcs
local arcs = {}
CS:GetInstanceAddedSignal("EclairMO"):Connect(function(b) arcs[b] = true end)
CS:GetInstanceRemovedSignal("EclairMO"):Connect(function(b) arcs[b] = nil end)
for _, b in CS:GetTagged("EclairMO") do arcs[b] = true end
local nextArc = 0
local ON, OFF = NumberSequence.new(0), NumberSequence.new(1)

local camera = workspace.CurrentCamera
RunService.Heartbeat:Connect(function()
	local t = os.clock()
	local eye = camera.CFrame.Position
	local parts, cfs = {}, {}
	for m, rec in items do
		local axe = rec.axe
		if not axe.Parent or not m.Parent then
			items[m] = nil
		elseif (axe.Position - eye).Magnitude < DIST then
			if math.abs(axe.Size.X - rec.size) > 1e-3 then -- rescaled by the server: take the new rest pose
				capture(m)
				rec = items[m]
			end
			if rec then
				local k = axe.Size.X / AXE
				local w = (t + rec.phase) * 2 * math.pi / rec.period
				local frame = axe.CFrame * CFrame.new(0, rec.bob * k * math.sin(w), 0) * CFrame.Angles(0, rec.spin * t, 0)
				if rec.rock ~= 0 then frame *= CFrame.Angles(0, 0, rec.rock * math.sin(w)) end
				for i, p in rec.parts do
					table.insert(parts, p)
					table.insert(cfs, frame * rec.offsets[i])
					local c = rec.hsv[i]
					if c then p.Color = Color3.fromHSV((c[1] + t * rec.hue) % 1, c[2], c[3]) end
				end
			end
		end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
	if t >= nextArc then -- crackle ~14 times a second
		nextArc = t + 0.07
		for b in arcs do
			if not b.Parent then
				arcs[b] = nil
			else
				local a0 = b.Attachment0
				if a0 and (a0.WorldPosition - eye).Magnitude < DIST then
					local len = b.Attachment1 and (b.Attachment1.WorldPosition - a0.WorldPosition).Magnitude or 1
					b.CurveSize0 = (math.random() - 0.5) * len * 0.8
					b.CurveSize1 = (math.random() - 0.5) * len * 0.8
					b.Transparency = math.random() < 0.18 and OFF or ON
					b.TextureLength = 0.5 + math.random() * 1.5
				end
			end
		end
	end
end)
