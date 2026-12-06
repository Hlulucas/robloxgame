-- MaBaseClient: outlines YOUR base (only you see it, through walls) so you always know where it is.
-- The outline only shows when it helps: away from your base, with no menu open and outside the machine show.
-- (Inside the base it drew black lines across the tower, and it stayed on top of the blurred menus.)
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local bases = workspace:WaitForChild("MicrowaveIsland"):WaitForChild("05_Bases")
local NEAR_MARGIN = 12 -- studs around the base where the outline is hidden
local outline, center, radius

local function refresh()
	if outline then outline:Destroy(); outline = nil end
	center, radius = nil, nil
	local id = player:GetAttribute("Base")
	if not id then return end
	for _, base in bases:GetChildren() do
		if base:GetAttribute("PlotId") == id then
			local cf, size = base:GetBoundingBox()
			center, radius = cf.Position, math.max(size.X, size.Z) / 2 + NEAR_MARGIN
			outline = Instance.new("Highlight")
			outline.Name = "ContourMaBase"
			outline.FillTransparency = 1
			outline.OutlineColor = Color3.new(0, 0, 0)
			outline.OutlineTransparency = 0
			outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			outline.Adornee = base
			outline.Enabled = false -- the loop below decides
			outline.Parent = base -- created on this client only: nobody else sees it
			return
		end
	end
end

local function menuOpen()
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			local f = g:FindFirstChild("Fenetre")
			if f and f:IsA("GuiObject") and f.Visible then return true end
		end
	end
	return false
end

-- the machine show (MachineClient.Cinematique) and the events disable every ScreenGui, the money HUD included
local function hudHidden()
	local hud = pg:FindFirstChild("HudArgent")
	return hud ~= nil and hud:IsA("ScreenGui") and not hud.Enabled
end

player:GetAttributeChangedSignal("Base"):Connect(refresh)
refresh()

while true do
	task.wait(0.25)
	if outline and outline.Parent and center then
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local far = not hrp or Vector2.new(hrp.Position.X - center.X, hrp.Position.Z - center.Z).Magnitude > radius
		outline.Enabled = far and not menuOpen() and not hudHidden()
	end
end
