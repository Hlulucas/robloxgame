-- ClassementsClient: the in-world leaderboards hold 100 rows in a scrolling list. Each one scrolls slowly by itself
-- (pause at the top and at the bottom) while you are near it; touching it (wheel / drag) pauses the auto-scroll.
-- It only scrolls through the FILLED rows: an almost empty board stays on its top rows instead of showing "—".
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local SPEED = 14       -- pixels per second
local PAUSE = 3        -- seconds at the top / bottom
local NEAR = 140       -- studs

local boards = {}

-- lowest scroll position that still shows the last filled row (0 = everything fits, no scrolling)
local function filledMax(b, max)
	for i = 100, 1, -1 do
		local row = b.list:FindFirstChild("Ligne" .. i)
		local nom = row and row:FindFirstChild("Nom", true)
		if nom and nom:IsA("TextLabel") and nom.Text ~= "" and nom.Text ~= "—" then
			local bottom = row.AbsolutePosition.Y + row.AbsoluteSize.Y - b.list.AbsolutePosition.Y + b.list.CanvasPosition.Y
			return math.clamp(bottom + 8 - b.list.AbsoluteWindowSize.Y, 0, max)
		end
	end
	return 0
end

local folder = workspace:WaitForChild("MicrowaveIsland"):WaitForChild("06_Centre"):WaitForChild("Classements")
for _, model in folder:GetChildren() do
	local part = model:WaitForChild("Tableau", 10)
	local list = part and part:FindFirstChild("Lignes", true)
	if list and list:IsA("ScrollingFrame") then
		local b = { list = list, part = part, y = 0, wait = PAUSE, dir = 1, manual = 0 }
		list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			if math.abs(list.CanvasPosition.Y - b.y) > 2 then b.manual = 6; b.y = list.CanvasPosition.Y end -- the player scrolled
		end)
		table.insert(boards, b)
	end
end

RunService.Heartbeat:Connect(function(dt)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	for _, b in boards do
		if hrp and (hrp.Position - b.part.Position).Magnitude < NEAR then
			if not b.maxAt or os.clock() - b.maxAt > 1 then -- the rows change rarely: measure once a second
				b.maxAt = os.clock()
				b.max = filledMax(b, math.max(0, b.list.AbsoluteCanvasSize.Y - b.list.AbsoluteWindowSize.Y))
			end
			local max = b.max
			if b.manual > 0 then
				b.manual -= dt
			elseif b.wait > 0 then
				b.wait -= dt
			else
				b.y += SPEED * dt * (b.dir == 1 and 1 or -10) -- slow down, quick back to the top
				if max <= 0 then b.y = 0; b.dir = 1
				elseif b.y >= max then b.y = max; b.dir = -1; b.wait = PAUSE
				elseif b.y <= 0 then b.y = 0; b.dir = 1; b.wait = PAUSE end
				b.list.CanvasPosition = Vector2.new(0, b.y)
			end
		end
	end
end)
