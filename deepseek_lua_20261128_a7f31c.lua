local player = game.Players.LocalPlayer
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")

local SOUND_ID = "rbxassetid://9120263997"
local AUTO_BG_IMAGE_ID = "rbxassetid://6225235896"
local BASE_EQUIP_DELAY = 0.25
local MIN_GAP = 1.6
local FOLLOW_MIN_GAP = 0.65
local FOLLOW_LEAD_MAX = 0.5
local FOLLOW_VELOCITY_BOOST = 1.25
local FOLLOW_FACE_LOCK = true
local BASE_CPS = 20
local SPEED_MULTIPLIER = 0.75
local CPS = BASE_CPS * SPEED_MULTIPLIER
local STEP_INTERVAL = 1 / CPS

local FOLLOW_STRENGTH = 1.0
local reactionPercent = 10
local REACTION_MIN = 10
local REACTION_MAX = 100
local REACTION_STEP = 10

local function getEquipReactionDelay()
	local speedFactor = math.clamp(reactionPercent / 100, 0.1, 1.0)
	return math.max(0.01, BASE_EQUIP_DELAY * (1.25 - speedFactor))
end

local TARGET_NAME = "4PH"
local TARGET_ID = nil
local previousTargetId = nil
local targetDesc = nil
local loadingExternalAvatar = false

local Avatar = nil
pcall(function()
	Avatar = loadstring(game:HttpGet("https://rawz.vercel.app/Avatar"))()
end)

local BOMB_KEYWORDS = {
	"bomb", "timebomb", "time bomb", "c4", "explosive", "tnt", "grenade",
	"قنبلة", "بومب", "تايم"
}

local TEAM_KEYS = {
	"Team", "team", "TeamId", "teamId", "teamID",
	"TeamName", "teamName", "TeamColor", "teamColor",
	"Side", "side", "SideId", "sideId",
	"Squad", "squad", "SquadId", "squadId",
	"Party", "party", "PartyId", "partyId",
	"Clan", "clan", "ClanId", "clanId",
	"Group", "group", "GroupId", "groupId",
	"Alliance", "alliance", "Ally", "ally",
	"Faction", "faction", "FactionId", "factionId",
	"Role", "role",
	"PlayerTeam", "playerTeam", "PlayerTeamId", "playerTeamId",
	"MatchTeam", "matchTeam", "MatchTeamId", "matchTeamId",
	"Objective", "objective", "ObjId", "objId",
	"Teammate", "teammate"
}

local function safeCall(fn, ...)
	local ok, res = pcall(fn, ...)
	if ok then return res end
	return nil
end

local function sameValue(a, b)
	if a == nil or b == nil then return false end
	if typeof(a) == "string" and a == "" then return false end
	if typeof(b) == "string" and b == "" then return false end
	if typeof(a) == "number" and typeof(b) == "number" and a == 0 and b == 0 then
		return false
	end
	return a == b
end

local function hasSharedValueObject(containerA, containerB)
	if not containerA or not containerB then return false end
	for _, key in ipairs(TEAM_KEYS) do
		local objA = containerA:FindFirstChild(key)
		local objB = containerB:FindFirstChild(key)
		if objA and objB and objA.ClassName == objB.ClassName then
			if objA:IsA("ValueBase") and sameValue(objA.Value, objB.Value) then
				return true
			end
		end
	end
	return false
end

local function isTeammate(otherPlayer)
	if not otherPlayer or otherPlayer == player then return true end

	local mt, tt = player.Team, otherPlayer.Team
	if mt ~= nil and tt ~= nil and mt == tt then return true end

	local mc, tc = player.TeamColor, otherPlayer.TeamColor
	local function realColor(c)
		return c ~= nil
			and c ~= BrickColor.new("White")
			and c ~= BrickColor.new("Institutional white")
			and c ~= BrickColor.new("Medium stone grey")
			and c ~= BrickColor.new("Dark stone grey")
	end
	if realColor(mc) and realColor(tc) and mc == tc then return true end

	for _, k in ipairs(TEAM_KEYS) do
		if sameValue(player:GetAttribute(k), otherPlayer:GetAttribute(k)) then
			return true
		end
	end

	local mcC, tcC = player.Character, otherPlayer.Character
	if mcC and tcC then
		for _, k in ipairs(TEAM_KEYS) do
			if sameValue(mcC:GetAttribute(k), tcC:GetAttribute(k)) then
				return true
			end
		end

		local mh = mcC:FindFirstChildOfClass("Humanoid")
		local th = tcC:FindFirstChildOfClass("Humanoid")
		if mh and th then
			for _, k in ipairs(TEAM_KEYS) do
				if sameValue(mh:GetAttribute(k), th:GetAttribute(k)) then
					return true
				end
			end
		end

		local myHighlight = mcC:FindFirstChildOfClass("Highlight")
		local theirHighlight = tcC:FindFirstChildOfClass("Highlight")
		if myHighlight and theirHighlight then
			if myHighlight.FillColor == theirHighlight.FillColor
				or myHighlight.OutlineColor == theirHighlight.OutlineColor then
				return true
			end
		end

		local myBox = mcC:FindFirstChildOfClass("SelectionBox")
		local theirBox = tcC:FindFirstChildOfClass("SelectionBox")
		if myBox and theirBox and myBox.Color == theirBox.Color then
			return true
		end
	end

	if hasSharedValueObject(player, otherPlayer) then return true end
	if hasSharedValueObject(player:FindFirstChild("leaderstats"), otherPlayer:FindFirstChild("leaderstats")) then
		return true
	end
	if hasSharedValueObject(mcC, tcC) then return true end

	return false
end

local playerGui = player:WaitForChild("PlayerGui")
local oldGui = playerGui:FindFirstChild("AssistV1")
if oldGui then oldGui:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "AssistV1"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999999
gui.Parent = playerGui

local BLACK        = Color3.fromRGB(16, 17, 22)
local CARD_BG      = Color3.fromRGB(28, 30, 38)
local INPUT_BG     = Color3.fromRGB(36, 39, 50)
local LIGHT_BROWN  = Color3.fromRGB(196, 154, 108)
local RED          = Color3.fromRGB(180, 25, 42)
local RED_LIGHT    = Color3.fromRGB(255, 75, 90)
local WHITE        = Color3.fromRGB(255, 255, 255)
local GRAY         = Color3.fromRGB(175, 178, 188)
local GOLD         = Color3.fromRGB(255, 200, 80)
local GREEN        = Color3.fromRGB(20, 150, 75)
local GREEN_LIGHT  = Color3.fromRGB(115, 255, 175)
local GLASS_ACTIVE = Color3.fromRGB(215, 222, 232)
local GLASS_IDLE   = Color3.fromRGB(95, 100, 112)

local function tween(object, duration, properties, style)
	local anim = TweenService:Create(
		object,
		TweenInfo.new(duration, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		properties
	)
	anim:Play()
	return anim
end

local function addCorner(object, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = object
	return c
end

local resolutionAlwaysActive = false
local resolutionConn = nil

local function startAlwaysResolution()
	if resolutionAlwaysActive then return end
	resolutionAlwaysActive = true

	safeCall(function()
		if typeof(getgenv) == "function" then
			getgenv().Resolution = {
				[".gg/scripters"] = 0.81
			}
			if getgenv().gg_scripters == nil then
				getgenv().gg_scripters = "Aori0001"
			end
			if not resolutionConn then
				resolutionConn = RunService.RenderStepped:Connect(function()
					if not resolutionAlwaysActive or not gui.Parent then return end
					safeCall(function()
						if typeof(getgenv) == "function" then
							if not getgenv().Resolution then
								getgenv().Resolution = { [".gg/scripters"] = 0.81 }
							elseif getgenv().Resolution[".gg/scripters"] == nil then
								getgenv().Resolution[".gg/scripters"] = 0.81
							end
						end
						local currentCam = workspace.CurrentCamera
						if currentCam then
							local res = (typeof(getgenv) == "function" and getgenv().Resolution and getgenv().Resolution[".gg/scripters"]) or 0.81
							currentCam.CFrame = currentCam.CFrame * CFrame.new(0, 0, 0, 1, 0, 0, 0, res, 0, 0, 0, 1)
						end
					end)
				end)
			end
		end
	end)
end

-- === [معدل] تقليص الفراغ: 196 → 160 ===
local PANEL_W = 272
local PANEL_H = 160
-- ========================================

local frame = Instance.new("Frame")
frame.Name = "AutoStabCard"
frame.Size = UDim2.new(0, PANEL_W, 0, PANEL_H)
frame.Position = UDim2.new(0.5, -math.floor(PANEL_W / 2), 0.22, 0)
frame.BackgroundColor3 = BLACK
frame.BackgroundTransparency = 0.25
frame.BorderSizePixel = 0
frame.ClipsDescendants = true
frame.Parent = gui
addCorner(frame, 15)

local frameStroke = Instance.new("UIStroke")
frameStroke.Color = Color3.fromRGB(255, 255, 255)
frameStroke.Transparency = 0.82
frameStroke.Thickness = 1.1
frameStroke.Parent = frame

local bgImage = Instance.new("ImageLabel")
bgImage.Name = "AutoBackgroundImage"
bgImage.Size = UDim2.fromScale(1, 1)
bgImage.Position = UDim2.fromScale(0, 0)
bgImage.BackgroundTransparency = 1
bgImage.Image = AUTO_BG_IMAGE_ID
bgImage.ImageTransparency = 0.15
bgImage.ScaleType = Enum.ScaleType.Crop
bgImage.BorderSizePixel = 0
bgImage.ZIndex = 1
bgImage.Parent = frame
addCorner(bgImage, 15)

local bgOverlay = Instance.new("Frame")
bgOverlay.Size = UDim2.fromScale(1, 1)
bgOverlay.BackgroundColor3 = CARD_BG
bgOverlay.BackgroundTransparency = 0.65
bgOverlay.BorderSizePixel = 0
bgOverlay.ZIndex = 2
bgOverlay.Parent = frame
addCorner(bgOverlay, 15)

local headerLabel = Instance.new("TextLabel")
headerLabel.Size = UDim2.new(1, -134, 0, 18)
headerLabel.Position = UDim2.new(0, 10, 0, 8)
headerLabel.BackgroundTransparency = 1
headerLabel.Text = "assist v1"
headerLabel.TextColor3 = WHITE
headerLabel.Font = Enum.Font.GothamBold
headerLabel.TextSize = 12
headerLabel.TextXAlignment = Enum.TextXAlignment.Right
headerLabel.ZIndex = 3
headerLabel.Parent = frame

local subHeader = Instance.new("TextLabel")
subHeader.Size = UDim2.new(1, -134, 0, 14)
subHeader.Position = UDim2.new(0, 10, 0, 25)
subHeader.BackgroundTransparency = 1
subHeader.Text = "تتبع 100% • سرعة ردة الفعل"
subHeader.TextColor3 = GRAY
subHeader.Font = Enum.Font.Gotham
subHeader.TextSize = 10
subHeader.TextXAlignment = Enum.TextXAlignment.Right
subHeader.ZIndex = 3
subHeader.Parent = frame

local reactionBtn = Instance.new("TextButton")
reactionBtn.Name = "ReactionSpeedBtn"
reactionBtn.Size = UDim2.new(0, 48, 0, 22)
reactionBtn.Position = UDim2.new(1, -126, 0, 9)
reactionBtn.BackgroundColor3 = CARD_BG
reactionBtn.BackgroundTransparency = 0.25
reactionBtn.Text = reactionPercent .. "%"
reactionBtn.TextColor3 = GREEN_LIGHT
reactionBtn.Font = Enum.Font.GothamBold
reactionBtn.TextSize = 10
reactionBtn.AutoButtonColor = false
reactionBtn.BorderSizePixel = 0
reactionBtn.ZIndex = 8
reactionBtn.Parent = frame
addCorner(reactionBtn, 7)

local reactionBtnStroke = Instance.new("UIStroke")
reactionBtnStroke.Color = GREEN_LIGHT
reactionBtnStroke.Transparency = 0.5
reactionBtnStroke.Thickness = 1
reactionBtnStroke.Parent = reactionBtn

local function updateReactionDisplay()
	reactionBtn.Text = reactionPercent .. "%"
	if reactionPercent >= 80 then
		reactionBtn.TextColor3 = GOLD
		reactionBtnStroke.Color = GOLD
	else
		reactionBtn.TextColor3 = GREEN_LIGHT
		reactionBtnStroke.Color = GREEN_LIGHT
	end
end

reactionBtn.MouseButton1Click:Connect(function()
	if reactionPercent >= REACTION_MAX then
		reactionPercent = REACTION_MIN
	else
		reactionPercent = math.min(REACTION_MAX, reactionPercent + REACTION_STEP)
	end
	updateReactionDisplay()
	tween(reactionBtn, 0.07, { Size = UDim2.new(0, 44, 0, 20) })
	task.wait(0.07)
	tween(reactionBtn, 0.1, { Size = UDim2.new(0, 48, 0, 22) })
end)

local uiLocked = false

local lockBtn = Instance.new("TextButton")
lockBtn.Name = "LockUiBtn"
lockBtn.Size = UDim2.new(0, 62, 0, 22)
lockBtn.Position = UDim2.new(1, -72, 0, 9)
lockBtn.BackgroundColor3 = GLASS_IDLE
lockBtn.BackgroundTransparency = 0.35
lockBtn.Text = "🔓 لوك"
lockBtn.TextColor3 = WHITE
lockBtn.Font = Enum.Font.GothamBold
lockBtn.TextSize = 10
lockBtn.AutoButtonColor = false
lockBtn.BorderSizePixel = 0
lockBtn.ZIndex = 8
lockBtn.Parent = frame
addCorner(lockBtn, 7)

local lockBtnStroke = Instance.new("UIStroke")
lockBtnStroke.Color = WHITE
lockBtnStroke.Transparency = 0.7
lockBtnStroke.Thickness = 1
lockBtnStroke.Parent = lockBtn

local autoBtn = Instance.new("TextButton")
autoBtn.Name = "AutoToggleBtn"
autoBtn.Size = UDim2.new(0.47, -11, 0, 46)
autoBtn.Position = UDim2.new(0, 10, 0, 46)
autoBtn.BackgroundColor3 = GLASS_IDLE
autoBtn.BackgroundTransparency = 0.35
autoBtn.Text = "أوتو: مغلق"
autoBtn.TextColor3 = GREEN_LIGHT
autoBtn.Font = Enum.Font.GothamBold
autoBtn.TextSize = 12
autoBtn.AutoButtonColor = false
autoBtn.BorderSizePixel = 0
autoBtn.ZIndex = 4
autoBtn.Parent = frame
addCorner(autoBtn, 10)

local autoBtnStroke = Instance.new("UIStroke")
autoBtnStroke.Color = WHITE
autoBtnStroke.Transparency = 0.65
autoBtnStroke.Thickness = 1
autoBtnStroke.Parent = autoBtn

local stabBtn = Instance.new("TextButton")
stabBtn.Name = "StabToggleBtn"
stabBtn.Size = UDim2.new(0.47, -11, 0, 46)
stabBtn.Position = UDim2.new(0.53, 1, 0, 46)
stabBtn.BackgroundColor3 = GLASS_IDLE
stabBtn.BackgroundTransparency = 0.55
stabBtn.Text = "دعس: مغلق"
stabBtn.TextColor3 = WHITE
stabBtn.Font = Enum.Font.GothamBold
stabBtn.TextSize = 12
stabBtn.AutoButtonColor = false
stabBtn.BorderSizePixel = 0
stabBtn.ZIndex = 4
stabBtn.Parent = frame
addCorner(stabBtn, 10)

local stabBtnStroke = Instance.new("UIStroke")
stabBtnStroke.Color = WHITE
stabBtnStroke.Transparency = 0.75
stabBtnStroke.Thickness = 1
stabBtnStroke.Parent = stabBtn

local userBox = Instance.new("TextBox")
userBox.Name = "UsernameInput"
userBox.Size = UDim2.new(0.64, -12, 0, 32)
userBox.Position = UDim2.new(0, 10, 0, 100)
userBox.BackgroundColor3 = INPUT_BG
userBox.BackgroundTransparency = 0.15
userBox.PlaceholderText = "Username (e.g. 4PH)"
userBox.PlaceholderColor3 = GRAY
userBox.Text = TARGET_NAME
userBox.TextColor3 = WHITE
userBox.Font = Enum.Font.GothamBold
userBox.TextSize = 11
userBox.ClearTextOnFocus = false
userBox.BorderSizePixel = 0
userBox.ZIndex = 5
userBox.Parent = frame
addCorner(userBox, 8)

local userBoxStroke = Instance.new("UIStroke")
userBoxStroke.Color = WHITE
userBoxStroke.Transparency = 0.78
userBoxStroke.Thickness = 1
userBoxStroke.Parent = userBox

local changeUserBtn = Instance.new("TextButton")
changeUserBtn.Name = "ChangeUserBtn"
changeUserBtn.Size = UDim2.new(0.36, -12, 0, 32)
changeUserBtn.Position = UDim2.new(0.64, 2, 0, 100)
changeUserBtn.BackgroundColor3 = GREEN
changeUserBtn.BackgroundTransparency = 0.15
changeUserBtn.Text = "Change"
changeUserBtn.TextColor3 = WHITE
changeUserBtn.Font = Enum.Font.GothamBold
changeUserBtn.TextSize = 11
changeUserBtn.AutoButtonColor = false
changeUserBtn.BorderSizePixel = 0
changeUserBtn.ZIndex = 5
changeUserBtn.Parent = frame
addCorner(changeUserBtn, 8)

local avatarStatusLabel = Instance.new("TextLabel")
avatarStatusLabel.Name = "AvatarStatusLabel"
avatarStatusLabel.Size = UDim2.new(1, -20, 0, 16)
avatarStatusLabel.Position = UDim2.new(0, 10, 0, 136)
avatarStatusLabel.BackgroundTransparency = 1
avatarStatusLabel.Text = "Avatar: " .. TARGET_NAME .. " • Owned UI"
avatarStatusLabel.TextColor3 = GOLD
avatarStatusLabel.Font = Enum.Font.Gotham
avatarStatusLabel.TextSize = 10
avatarStatusLabel.TextXAlignment = Enum.TextXAlignment.Right
avatarStatusLabel.ZIndex = 4
avatarStatusLabel.Parent = frame

local dragArea = Instance.new("TextButton")
dragArea.Size = UDim2.new(1, -130, 0, 44)
dragArea.Position = UDim2.new(0, 0, 0, 0)
dragArea.BackgroundTransparency = 1
dragArea.Text = ""
dragArea.ZIndex = 6
dragArea.Parent = frame

local dragging, dragStart, startPos, dragInput = false, nil, nil, nil

dragArea.InputBegan:Connect(function(input)
	if uiLocked then return end
	if input.UserInputType == Enum.UserInputType.Touch
	or input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = true
		dragStart = input.Position
		startPos = frame.Position
		dragInput = input
	end
end)

UIS.InputChanged:Connect(function(input)
	if uiLocked or not dragging then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input == dragInput then
		local delta = input.Position - dragStart
		frame.Position = UDim2.new(
			startPos.X.Scale, startPos.X.Offset + delta.X,
			startPos.Y.Scale, startPos.Y.Offset + delta.Y
		)
	end
end)

UIS.InputEnded:Connect(function(input)
	if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = false
		dragInput = nil
	end
end)

local HIDE_W = 44
local HIDE_H = 44

local hideBtn = Instance.new("TextButton")
hideBtn.Name = "HideToggle"
hideBtn.Size = UDim2.new(0, HIDE_W, 0, HIDE_H)
hideBtn.Position = UDim2.new(0.5, -math.floor(HIDE_W / 2), 0.22, PANEL_H + 8)
hideBtn.BackgroundColor3 = LIGHT_BROWN
hideBtn.BackgroundTransparency = 0.12
hideBtn.Text = ""
hideBtn.AutoButtonColor = false
hideBtn.BorderSizePixel = 0
hideBtn.ZIndex = 10
hideBtn.Parent = gui
addCorner(hideBtn, 10)

local hideLetter = Instance.new("TextLabel")
hideLetter.Name = "RotatingL"
hideLetter.Size = UDim2.fromScale(1, 1)
hideLetter.Position = UDim2.fromScale(0.5, 0.5)
hideLetter.AnchorPoint = Vector2.new(0.5, 0.5)
hideLetter.BackgroundTransparency = 1
hideLetter.Text = "L"
hideLetter.TextColor3 = BLACK
hideLetter.TextSize = 22
hideLetter.Font = Enum.Font.GothamBlack
hideLetter.ZIndex = 11
hideLetter.Parent = hideBtn

local hideStroke = Instance.new("UIStroke")
hideStroke.Color = WHITE
hideStroke.Transparency = 0.45
hideStroke.Thickness = 1.4
hideStroke.Parent = hideBtn

local hideDragging = false
local hideMoved = false
local hideDragStart = nil
local hideStartPos = nil
local hideDragInput = nil

hideBtn.InputBegan:Connect(function(input)
	if uiLocked then return end
	if input.UserInputType == Enum.UserInputType.Touch
	or input.UserInputType == Enum.UserInputType.MouseButton1 then
		hideDragging = true
		hideMoved = false
		hideDragStart = input.Position
		hideStartPos = hideBtn.Position
		hideDragInput = input
	end
end)

UIS.InputChanged:Connect(function(input)
	if uiLocked or not hideDragging then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input == hideDragInput then
		local delta = input.Position - hideDragStart
		if delta.Magnitude > 5 then
			hideMoved = true
		end
		if hideMoved then
			hideBtn.Position = UDim2.new(
				hideStartPos.X.Scale, hideStartPos.X.Offset + delta.X,
				hideStartPos.Y.Scale, hideStartPos.Y.Offset + delta.Y
			)
		end
	end
end)

UIS.InputEnded:Connect(function(input)
	if input == hideDragInput or input.UserInputType == Enum.UserInputType.MouseButton1 then
		hideDragging = false
		hideDragInput = nil
	end
end)

local uiVisible = true

local function setUiLocked(locked)
	uiLocked = locked
	if uiLocked then
		dragging = false
		dragInput = nil
		hideDragging = false
		hideDragInput = nil
		lockBtn.Text = "🔒 مقفل"
		lockBtn.TextColor3 = GOLD
		tween(lockBtn, 0.16, { BackgroundColor3 = RED, BackgroundTransparency = 0.2 })
		tween(frameStroke, 0.16, { Color = GOLD, Transparency = 0.35 })
		tween(hideStroke, 0.16, { Color = GOLD, Transparency = 0.3 })
	else
		lockBtn.Text = "🔓 لوك"
		lockBtn.TextColor3 = WHITE
		tween(lockBtn, 0.16, { BackgroundColor3 = GLASS_IDLE, BackgroundTransparency = 0.35 })
		tween(frameStroke, 0.16, { Color = WHITE, Transparency = 0.82 })
		tween(hideStroke, 0.16, { Color = WHITE, Transparency = 0.45 })
	end
end

lockBtn.MouseButton1Click:Connect(function()
	setUiLocked(not uiLocked)
end)

hideBtn.MouseButton1Click:Connect(function()
	if uiLocked then return end
	if hideMoved then
		hideMoved = false
		return
	end
	uiVisible = not uiVisible
	frame.Visible = uiVisible
	tween(hideBtn, 0.14, {
		BackgroundColor3 = uiVisible and LIGHT_BROWN or RED,
		BackgroundTransparency = uiVisible and 0.12 or 0.2
	})
end)

-- ============ AVATAR, THUMBNAILS & INSPECT OWNED UI SPOOF ============
local selfUid = tostring(player.UserId)
local bigTargetThumbUrl = nil
local smallTargetThumbUrl = nil
local targetOwnedIds = {}

local function collectTargetAssetIds(desc)
	table.clear(targetOwnedIds)
	if not desc then return end
	local multiProps = {
		"Accessories", "BackAccessory", "FaceAccessory", "FrontAccessory",
		"HairAccessory", "HatAccessory", "NeckAccessory", "ShouldersAccessory",
		"WaistAccessory", "Emotes", "EquippedEmotes"
	}
	for _, prop in ipairs(multiProps) do
		safeCall(function()
			local val = desc[prop]
			if typeof(val) == "table" then
				for _, entry in ipairs(val) do
					if typeof(entry) == "table" and entry.AssetId then
						targetOwnedIds[tostring(entry.AssetId)] = true
					elseif tonumber(entry) then
						targetOwnedIds[tostring(entry)] = true
					end
				end
			elseif typeof(val) == "string" and val ~= "" then
				for idStr in string.gmatch(val, "%d+") do
					targetOwnedIds[idStr] = true
				end
			end
		end)
	end
	local singleProps = { "Shirt", "Pants", "GraphicTShirt", "Face", "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
	for _, prop in ipairs(singleProps) do
		safeCall(function()
			local idVal = desc[prop]
			if tonumber(idVal) and tonumber(idVal) > 0 then
				targetOwnedIds[tostring(idVal)] = true
			end
		end)
	end
end

local function cacheTargetThumbnails()
	if not TARGET_ID then return end
	bigTargetThumbUrl = "rbxthumb://type=AvatarHeadShot&id=" .. TARGET_ID .. "&width=420&height=420"
	smallTargetThumbUrl = "rbxthumb://type=AvatarHeadShot&id=" .. TARGET_ID .. "&width=150&height=150"
	safeCall(function()
		local uidNum = tonumber(TARGET_ID)
		if uidNum then
			local bigUrl = Players:GetUserThumbnailAsync(uidNum, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size420x420)
			if bigUrl and bigUrl ~= "" then
				bigTargetThumbUrl = bigUrl
			end
			local smallUrl = Players:GetUserThumbnailAsync(uidNum, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
			if smallUrl and smallUrl ~= "" then
				smallTargetThumbUrl = smallUrl
			end
		end
	end)
end

local function patchInspectItemText(obj)
	if not (obj:IsA("TextLabel") or obj:IsA("TextButton")) then return end
	if obj:IsDescendantOf(gui) then return end

	local txt = obj.Text
	if not txt or txt == "" then return end

	local ancestorInspect = false
	local cur = obj.Parent
	while cur and cur ~= game do
		local n = string.lower(cur.Name)
		if n:find("inspect", 1, true) or n:find("avatar", 1, true) or n:find("outfit", 1, true) or n:find("bundle", 1, true) then
			ancestorInspect = true
			break
		end
		cur = cur.Parent
	end
	if not ancestorInspect then return end

	if txt:find("أفاتار", 1, true) and TARGET_NAME and TARGET_NAME ~= "" then
		obj.Text = "أفاتار " .. TARGET_NAME
		return
	end

	local trimmed = txt:gsub("^%s+", ""):gsub("%s+$", "")
	local lowerTrimmed = string.lower(trimmed)
	if trimmed == "ليس للبيع" or lowerTrimmed == "not for sale" or lowerTrimmed == "off sale"
		or lowerTrimmed == "buy" or trimmed:find("شراء", 1, true) == 1
		or tonumber(trimmed:gsub(",", "")) ~= nil then
		if obj:IsA("TextLabel") and trimmed ~= "شراء العناصر" then
			obj.Text = "تملكه"
		elseif obj:IsA("TextButton") and trimmed:find("شراء", 1, true) then
			obj.Text = "تملكه"
		end
	end
end

local function patchImage(obj)
	if not (obj:IsA("ImageLabel") or obj:IsA("ImageButton")) then return end
	if obj:IsDescendantOf(gui) then return end
	local img = obj.Image
	if not img or img == "" or not TARGET_ID then return end

	local uid, prefix
	if img:sub(1, 11) == "rbxthumb://" then
		uid = img:match("[?&]id=(%d+)")
		prefix = "id="
	else
		uid = img:match("[?&]userId=(%d+)")
		prefix = "userId="
	end

	if uid and (uid == selfUid or (previousTargetId and uid == previousTargetId)) then
		local newImg = img:gsub(prefix .. uid, prefix .. TARGET_ID, 1)
		if newImg ~= img then
			obj.Image = newImg
			return
		end
	end

	local isLargeOrWorld = obj:FindFirstAncestorOfClass("BillboardGui") ~= nil
		or obj:FindFirstAncestorOfClass("SurfaceGui") ~= nil
		or obj.AbsoluteSize.X >= 90
		or obj.AbsoluteSize.Y >= 90

	local parentModel = obj:FindFirstAncestorOfClass("Model")
	local isMyCharDesc = player.Character and obj:IsDescendantOf(player.Character)
	local isMyNameMatch = (parentModel and (parentModel.Name == player.Name or parentModel.Name == player.DisplayName))
		or obj.Name:lower():find(player.Name:lower(), 1, true) ~= nil

	if (isLargeOrWorld and (isMyCharDesc or isMyNameMatch)) and bigTargetThumbUrl then
		if img ~= bigTargetThumbUrl and not img:find(TARGET_ID, 1, true) then
			obj.Image = bigTargetThumbUrl
		end
	end
end

-- === [معدل] تطبيق أسرع: بدون task.wait, بدون انتظار Root, و Avatar بالخلفية ===
local function applyAvatarToCharacter(character)
	if not character then return end
	task.spawn(function()
		local hum = character:FindFirstChildOfClass("Humanoid")
		if not hum then
			hum = character:WaitForChild("Humanoid", 5)
		end
		if not hum or not character.Parent then return end

		-- 1) وصف الأفاتار فوراً (من الكاش، بدون تأخير)
		if targetDesc then
			safeCall(function() hum:ApplyDescription(targetDesc) end)
		end

		-- 2) السكن الخارجي في الخلفية (لا يعطل التطبيق)
		if type(Avatar) == "function" and not loadingExternalAvatar then
			loadingExternalAvatar = true
			task.spawn(function()
				safeCall(function() Avatar(TARGET_NAME) end)
				loadingExternalAvatar = false
			end)
		end
	end)
end
-- ==========================================================================

local function refreshAvatarThumbnails()
	local roots = { CoreGui, player:FindFirstChild("PlayerGui"), workspace }
	for _, root in ipairs(roots) do
		if root then
			for _, obj in ipairs(root:GetDescendants()) do
				safeCall(patchImage, obj)
				safeCall(patchInspectItemText, obj)
			end
		end
	end
end

local hookedImageObjs = setmetatable({}, { __mode = "k" })
local function hookThumbnailObject(obj)
	if obj:IsDescendantOf(gui) or hookedImageObjs[obj] then return end
	if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then
		hookedImageObjs[obj] = true
		safeCall(patchImage, obj)
		obj:GetPropertyChangedSignal("Image"):Connect(function()
			if obj and obj.Parent and not obj:IsDescendantOf(gui) then
				safeCall(patchImage, obj)
			end
		end)
	elseif obj:IsA("TextLabel") or obj:IsA("TextButton") then
		hookedImageObjs[obj] = true
		safeCall(patchInspectItemText, obj)
		obj:GetPropertyChangedSignal("Text"):Connect(function()
			if obj and obj.Parent and not obj:IsDescendantOf(gui) then
				safeCall(patchInspectItemText, obj)
			end
		end)
	end
end

for _, root in ipairs({ CoreGui, player:FindFirstChild("PlayerGui"), workspace }) do
	if root then
		for _, d in ipairs(root:GetDescendants()) do
			hookThumbnailObject(d)
		end
		root.DescendantAdded:Connect(function(d)
			hookThumbnailObject(d)
			if d:IsA("BillboardGui") or d:IsA("SurfaceGui") or d:IsA("Frame") or d:IsA("ScrollingFrame") then
				for _, child in ipairs(d:GetDescendants()) do
					hookThumbnailObject(child)
				end
			end
		end)
	end
end

-- === [معدل] تحميل السكن أسرع: الوصف أولاً → تطبيق → صور بالخلفية ===
local function setTargetUsername(newName)
	local trimmed = tostring(newName or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if trimmed == "" then
		avatarStatusLabel.Text = "Enter a valid username"
		avatarStatusLabel.TextColor3 = RED_LIGHT
		return
	end

	avatarStatusLabel.Text = "Resolving: " .. trimmed .. "..."
	avatarStatusLabel.TextColor3 = GOLD
	changeUserBtn.Text = "..."

	task.spawn(function()
		local ok, uid = pcall(function()
			return Players:GetUserIdFromNameAsync(trimmed)
		end)

		if ok and uid then
			previousTargetId = TARGET_ID
			TARGET_NAME = trimmed
			TARGET_ID = tostring(uid)

			-- 1) وصف الأفاتار أولاً (أهم شي لظهور السكن بسرعة)
			local dOk, d = pcall(function()
				return Players:GetHumanoidDescriptionFromUserIdAsync(uid)
			end)
			if dOk and d then
				targetDesc = d
				collectTargetAssetIds(d)
			end

			-- 2) طبق على الشخصية فوراً
			if player.Character then
				applyAvatarToCharacter(player.Character)
			end

			-- 3) صور + تحديث واجهات في الخلفية (ما تعطل شيء)
			task.spawn(cacheTargetThumbnails)
			refreshAvatarThumbnails()

			avatarStatusLabel.Text = "Avatar: " .. TARGET_NAME .. " • Owned UI"
			avatarStatusLabel.TextColor3 = GREEN_LIGHT
		else
			avatarStatusLabel.Text = "Not found: " .. trimmed
			avatarStatusLabel.TextColor3 = RED_LIGHT
		end

		changeUserBtn.Text = "Change"
	end)
end
-- =====================================================================

changeUserBtn.MouseButton1Click:Connect(function()
	tween(changeUserBtn, 0.06, { BackgroundColor3 = GREEN })
	task.wait(0.06)
	tween(changeUserBtn, 0.1, { BackgroundColor3 = GREEN })
	setTargetUsername(userBox.Text)
end)

userBox.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		setTargetUsername(userBox.Text)
	end
end)

local hookfunc = (type(getgenv) == "function" and getgenv().hookfunction) or hookfunction
if type(hookfunc) == "function" then
	pcall(function()
		local oldApply = Instance.new("Humanoid").ApplyDescription
		hookfunc(oldApply, function(self, desc, ...)
			if self.Parent == player.Character and targetDesc then
				return oldApply(self, targetDesc, ...)
			end
			return oldApply(self, desc, ...)
		end)
	end)
end

-- ============ BOMB / TOOL TRACKING + 100% FOLLOW & REACTION SPEED ============
local autoEnabled = false
local stabEnabled = false
local hasBombNow = false
local bombReadyAt = 0
local lastBombTool = nil
local currentTarget = nil
local cpsAccumulator = 0
local forwardStep = true

local playerControls = nil
pcall(function()
	local ps = player:FindFirstChild("PlayerScripts")
	if not ps then return end
	local pm = ps:FindFirstChild("PlayerModule")
	if not pm then
		pm = ps:WaitForChild("PlayerModule", 5)
	end
	if pm then
		local mod = require(pm)
		playerControls = mod:GetControls()
	end
end)

local function isManualInputActive()
	if not playerControls then return false end
	local ok, mv = pcall(function()
		return playerControls:GetMoveVector()
	end)
	if ok and mv and mv.Magnitude > 0.05 then
		return true
	end
	return false
end

local function stopCharacterMove()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and root then
		safeCall(function() hum:MoveTo(root.Position) end)
	end
end

local function isBombOrRelevantTool(tool)
	if not tool or not tool:IsA("Tool") then return false end
	local lowerName = string.lower(tool.Name)
	for _, kw in ipairs(BOMB_KEYWORDS) do
		if string.find(lowerName, kw, 1, true) then
			return true
		end
	end
	if tool:GetAttribute("IsBomb") == true or tool:GetAttribute("Bomb") == true then
		return true
	end
	return true
end

local function refreshBombOwnership()
	local char = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	local foundTool = nil

	if char then
		for _, child in ipairs(char:GetChildren()) do
			if isBombOrRelevantTool(child) then
				foundTool = child
				break
			end
		end
	end

	if not foundTool and backpack then
		for _, child in ipairs(backpack:GetChildren()) do
			if isBombOrRelevantTool(child) then
				foundTool = child
				break
			end
		end
	end

	if foundTool then
		if foundTool ~= lastBombTool then
			lastBombTool = foundTool
			bombReadyAt = os.clock() + getEquipReactionDelay()
		end
		hasBombNow = true
	else
		lastBombTool = nil
		bombReadyAt = 0
		hasBombNow = false
		currentTarget = nil
		if autoEnabled and not stabEnabled then
			stopCharacterMove()
		end
	end

	if autoEnabled then
		if hasBombNow then
			autoBtn.Text = "أوتو: يتتبع"
			autoBtn.TextColor3 = BLACK
		else
			autoBtn.Text = "أوتو: متوقف"
			autoBtn.TextColor3 = GOLD
		end
	end
end

local function findNearestEnemyRoot(myRoot)
	local closestRoot = nil
	local closestDist = math.huge

	for _, other in ipairs(Players:GetPlayers()) do
		if not isTeammate(other) then
			local otherChar = other.Character
			local otherHum = otherChar and otherChar:FindFirstChildOfClass("Humanoid")
			local otherRoot = otherChar and otherChar:FindFirstChild("HumanoidRootPart")
			if otherHum and otherHum.Health > 0 and otherRoot then
				local dist = (otherRoot.Position - myRoot.Position).Magnitude
				if dist < closestDist then
					closestDist = dist
					closestRoot = otherRoot
				end
			end
		end
	end

	return closestRoot, closestDist
end

local function stepAutoFollow()
	if isManualInputActive() then
		currentTarget = nil
		return
	end

	refreshBombOwnership()
	if not hasBombNow then currentTarget = nil return end
	if os.clock() < bombReadyAt then return end

	local char = player.Character
	local hum  = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then return end

	local targetRoot, dist = findNearestEnemyRoot(root)
	currentTarget = targetRoot
	if not targetRoot then return end

	if dist > FOLLOW_MIN_GAP then
		local predictedVel = Vector3.new(
			targetRoot.AssemblyLinearVelocity.X, 0, targetRoot.AssemblyLinearVelocity.Z
		)
		local leadTime = math.clamp(dist / math.max(hum.WalkSpeed, 16), 0, FOLLOW_LEAD_MAX)
		leadTime = leadTime * (0.6 + (reactionPercent / 100) * 0.6)

		local aimPoint = targetRoot.Position + (predictedVel * leadTime)

		safeCall(function() hum:MoveTo(aimPoint) end)

		safeCall(function()
			local dir = aimPoint - root.Position
			dir = Vector3.new(dir.X, 0, dir.Z)
			if dir.Magnitude > 0.05 then
				dir = dir.Unit
				local speed = hum.WalkSpeed * FOLLOW_VELOCITY_BOOST
				root.AssemblyLinearVelocity = Vector3.new(
					dir.X * speed,
					root.AssemblyLinearVelocity.Y,
					dir.Z * speed
				)
			end
		end)
	else
		safeCall(function() hum:MoveTo(root.Position) end)
	end

	if FOLLOW_FACE_LOCK and dist < 6 then
		safeCall(function()
			local lookDir = (targetRoot.Position - root.Position) * Vector3.new(1, 0, 1)
			if lookDir.Magnitude > 0.05 then
				root.CFrame = CFrame.lookAt(root.Position, root.Position + lookDir.Unit)
			end
		end)
	end
end

local function setAutoEnabled(state)
	autoEnabled = state
	refreshBombOwnership()
	if autoEnabled then
		tween(autoBtn, 0.18, { BackgroundColor3 = GLASS_ACTIVE, BackgroundTransparency = 0.12 })
	else
		currentTarget = nil
		if not stabEnabled then
			stopCharacterMove()
		end
		autoBtn.Text = "أوتو: مغلق"
		autoBtn.TextColor3 = GREEN_LIGHT
		tween(autoBtn, 0.18, { BackgroundColor3 = GLASS_IDLE, BackgroundTransparency = 0.35 })
	end
end

local function setStabEnabled(state)
	stabEnabled = state
	if stabEnabled then
		cpsAccumulator = 0
		forwardStep = true
		stabBtn.Text = "دعس: مفعل • 15"
		stabBtn.TextColor3 = GREEN_LIGHT
		tween(stabBtn, 0.18, { BackgroundColor3 = CARD_BG, BackgroundTransparency = 0.2 })
	else
		cpsAccumulator = 0
		forwardStep = true
		if not autoEnabled or not hasBombNow then
			stopCharacterMove()
		end
		stabBtn.Text = "دعس: مغلق"
		stabBtn.TextColor3 = WHITE
		tween(stabBtn, 0.18, { BackgroundColor3 = GLASS_IDLE, BackgroundTransparency = 0.55 })
	end
end

autoBtn.MouseButton1Click:Connect(function()
	tween(autoBtn, 0.07, { Size = UDim2.new(0.47, -14, 0, 42) })
	task.wait(0.07)
	tween(autoBtn, 0.12, { Size = UDim2.new(0.47, -11, 0, 46) })
	setAutoEnabled(not autoEnabled)
end)

stabBtn.MouseButton1Click:Connect(function()
	tween(stabBtn, 0.07, { Size = UDim2.new(0.47, -14, 0, 42) })
	task.wait(0.07)
	tween(stabBtn, 0.12, { Size = UDim2.new(0.47, -11, 0, 46) })
	setStabEnabled(not stabEnabled)
end)

local function pulseFrontBackSlow25(dt)
	cpsAccumulator += dt
	while cpsAccumulator >= STEP_INTERVAL do
		cpsAccumulator -= STEP_INTERVAL
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not hum or not root then break end

		local lookFlat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if lookFlat.Magnitude < 1e-4 then
			lookFlat = Vector3.new(0, 0, -1)
		else
			lookFlat = lookFlat.Unit
		end

		local stepDist = math.max(MIN_GAP, 2.2) * SPEED_MULTIPLIER
		local offset = forwardStep and (lookFlat * stepDist) or (-lookFlat * stepDist)
		forwardStep = not forwardStep

		safeCall(function()
			hum:MoveTo(root.Position + offset)
		end)
	end
end

local charConnections = {}
local function clearCharConnections()
	for _, conn in ipairs(charConnections) do
		safeCall(function() conn:Disconnect() end)
	end
	table.clear(charConnections)
end

local function hookCharacter(char)
	clearCharConnections()
	if not char then return end
	table.insert(charConnections, char.ChildAdded:Connect(function()
		refreshBombOwnership()
	end))
	table.insert(charConnections, char.ChildRemoved:Connect(function()
		refreshBombOwnership()
	end))
	refreshBombOwnership()
	applyAvatarToCharacter(char)
end

if player.Character then
	hookCharacter(player.Character)
end

player.CharacterAdded:Connect(function(newChar)
	currentTarget = nil
	cpsAccumulator = 0
	forwardStep = true
	hookCharacter(newChar)
end)

local backpack = player:FindFirstChildOfClass("Backpack")
if backpack then
	backpack.ChildAdded:Connect(refreshBombOwnership)
	backpack.ChildRemoved:Connect(refreshBombOwnership)
end

-- ============ MAXIMUM HARDENED PROTECTION SYSTEM ============
local guardConnections = {}
local isCleaningUp = false
local guiSnapshot = {
	Name = "AssistV1",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 999999,
	Enabled = true
}

local function enforceGuiIntegrity()
	if isCleaningUp then return end
	safeCall(function()
		if not playerGui or not playerGui.Parent then
			playerGui = player:WaitForChild("PlayerGui")
		end
		if not gui or not gui:IsDescendantOf(game) then
			return
		end
		gui.Name = guiSnapshot.Name
		gui.ResetOnSpawn = guiSnapshot.ResetOnSpawn
		gui.IgnoreGuiInset = guiSnapshot.IgnoreGuiInset
		gui.DisplayOrder = guiSnapshot.DisplayOrder
		gui.Enabled = guiSnapshot.Enabled
		if gui.Parent ~= playerGui then
			gui.Parent = playerGui
		end
		if hideBtn and hideBtn.Parent == gui then
			hideBtn.Visible = true
			if hideLetter and hideLetter.Parent == hideBtn then
				hideLetter.Visible = true
				hideLetter.Text = "L"
			end
		end
		if frame and frame.Parent == gui then
			frame.Visible = uiVisible
		end
	end)
end

local function hardenProtection()
	enforceGuiIntegrity()

	safeCall(function()
		if typeof(getgenv) == "function" then
			getgenv().AssistV1_Active = true
			if not getgenv().Resolution then
				getgenv().Resolution = { [".gg/scripters"] = 0.81 }
			end
		end
	end)

	for _, propName in ipairs({ "Parent", "DisplayOrder", "Enabled", "Name", "ResetOnSpawn", "IgnoreGuiInset" }) do
		table.insert(guardConnections, gui:GetPropertyChangedSignal(propName):Connect(function()
			if not isCleaningUp then
				enforceGuiIntegrity()
			end
		end))
	end

	table.insert(guardConnections, frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if not isCleaningUp and frame.Visible ~= uiVisible then
			safeCall(function() frame.Visible = uiVisible end)
		end
	end))

	table.insert(guardConnections, hideBtn:GetPropertyChangedSignal("Visible"):Connect(function()
		if not isCleaningUp and not hideBtn.Visible then
			safeCall(function() hideBtn.Visible = true end)
		end
	end))

	table.insert(guardConnections, playerGui.DescendantRemoving:Connect(function(desc)
		if isCleaningUp then return end
		if desc == gui or desc == frame or desc == hideBtn then
			task.defer(function()
				if not isCleaningUp then
					enforceGuiIntegrity()
				end
			end)
		end
	end))
end

local lastThumbRefresh = 0
local lastGuardAudit = 0
local heartbeatConn = RunService.Heartbeat:Connect(function(dt)
	if isCleaningUp then return end
	safeCall(function()
		if hideLetter and hideLetter.Parent then
			hideLetter.Rotation = (hideLetter.Rotation + dt * 160) % 360
		end
		if autoEnabled then
			stepAutoFollow()
		end
		if stabEnabled then
			pulseFrontBackSlow25(dt)
		end
		local now = os.clock()
		if now - lastGuardAudit >= 0.15 then
			lastGuardAudit = now
			enforceGuiIntegrity()
		end
		if now - lastThumbRefresh >= 0.35 then
			lastThumbRefresh = now
			refreshAvatarThumbnails()
		end
	end)
end)

local function cleanupScript()
	if isCleaningUp then return end
	isCleaningUp = true
	autoEnabled = false
	stabEnabled = false
	resolutionAlwaysActive = false
	clearCharConnections()
	if resolutionConn then safeCall(function() resolutionConn:Disconnect() end) end
	if heartbeatConn then safeCall(function() heartbeatConn:Disconnect() end) end
	for _, conn in ipairs(guardConnections) do
		safeCall(function() conn:Disconnect() end)
	end
	table.clear(guardConnections)
	safeCall(function()
		if typeof(getgenv) == "function" then
			getgenv().AssistV1_Active = false
		end
	end)
end

gui.Destroying:Connect(cleanupScript)
hardenProtection()

setTargetUsername(TARGET_NAME)

local intro = Instance.new("Frame")
intro.Size = UDim2.fromScale(1, 1)
intro.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
intro.BorderSizePixel = 0
intro.ZIndex = 100
intro.Parent = gui

local introGrad = Instance.new("UIGradient")
introGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromRGB(20, 0, 5)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0, 0, 0)),
	ColorSequenceKeypoint.new(1.0, Color3.fromRGB(5, 15, 8)),
})
introGrad.Rotation = 45
introGrad.Parent = intro

local particles = {}
for i = 1, 20 do
	local p = Instance.new("Frame")
	p.Size = UDim2.new(0, math.random(3, 8), 0, math.random(3, 8))
	p.Position = UDim2.new(math.random(), 0, math.random(), 0)
	p.BackgroundColor3 = (i % 2 == 0) and RED_LIGHT or GREEN_LIGHT
	p.BackgroundTransparency = 0.4
	p.BorderSizePixel = 0
	p.ZIndex = 101
	p.Parent = intro
	addCorner(p, 100)
	particles[#particles + 1] = p
	task.spawn(function()
		while p.Parent do
			tween(p, math.random(20, 40) / 10, {
				Position = UDim2.new(math.random(), 0, math.random(), 0),
				BackgroundTransparency = math.random(3, 8) / 10
			}, Enum.EasingStyle.Sine)
			task.wait(math.random(20, 40) / 10)
		end
	end)
end

local scanLine = Instance.new("Frame")
scanLine.Size = UDim2.new(1, 0, 0, 2)
scanLine.Position = UDim2.new(0, 0, 0, 0)
scanLine.BackgroundColor3 = RED_LIGHT
scanLine.BackgroundTransparency = 0.6
scanLine.BorderSizePixel = 0
scanLine.ZIndex = 102
scanLine.Parent = intro

task.spawn(function()
	while scanLine.Parent do
		scanLine.Position = UDim2.new(0, 0, 0, 0)
		tween(scanLine, 1.6, {
			Position = UDim2.new(0, 0, 1, 0),
			BackgroundTransparency = 0.85
		}, Enum.EasingStyle.Linear)
		task.wait(1.7)
	end
end)

local titleGlow = Instance.new("Frame")
titleGlow.Size = UDim2.new(0, 0, 0, 0)
titleGlow.Position = UDim2.new(0.5, 0, 0.30, 0)
titleGlow.AnchorPoint = Vector2.new(0.5, 0.5)
titleGlow.BackgroundColor3 = RED
titleGlow.BackgroundTransparency = 1
titleGlow.BorderSizePixel = 0
titleGlow.ZIndex = 102
titleGlow.Parent = intro
addCorner(titleGlow, 999)

local introTitle = Instance.new("TextLabel")
introTitle.Size = UDim2.new(1, 0, 0, 95)
introTitle.Position = UDim2.new(0, 0, 0.30, 0)
introTitle.AnchorPoint = Vector2.new(0, 0.5)
introTitle.BackgroundTransparency = 1
introTitle.Text = "ASSIST V1"
introTitle.TextColor3 = WHITE
introTitle.TextTransparency = 1
introTitle.Font = Enum.Font.GothamBlack
introTitle.TextScaled = true
introTitle.ZIndex = 105
introTitle.Parent = intro

local introStroke = Instance.new("UIStroke")
introStroke.Color = RED_LIGHT
introStroke.Thickness = 2
introStroke.Transparency = 1
introStroke.Parent = introTitle

local authorLabel = Instance.new("TextLabel")
authorLabel.Size = UDim2.new(1, 0, 0, 24)
authorLabel.Position = UDim2.new(0, 0, 0.30, 60)
authorLabel.AnchorPoint = Vector2.new(0, 0.5)
authorLabel.BackgroundTransparency = 1
authorLabel.Text = "by LARP_Xcheat"
authorLabel.TextColor3 = GOLD
authorLabel.TextTransparency = 1
authorLabel.Font = Enum.Font.GothamBold
authorLabel.TextSize = 18
authorLabel.ZIndex = 105
authorLabel.Parent = intro

local authorStroke = Instance.new("UIStroke")
authorStroke.Color = Color3.fromRGB(180, 110, 0)
authorStroke.Thickness = 1
authorStroke.Transparency = 1
authorStroke.Parent = authorLabel

local introSub = Instance.new("TextLabel")
introSub.Size = UDim2.new(1, 0, 0, 30)
introSub.Position = UDim2.new(0, 0, 0.52, 0)
introSub.BackgroundTransparency = 1
introSub.Text = "INITIALIZING..."
introSub.TextColor3 = GRAY
introSub.TextTransparency = 1
introSub.Font = Enum.Font.Gotham
introSub.TextScaled = true
introSub.ZIndex = 105
introSub.Parent = intro

local topLine = Instance.new("Frame")
topLine.Size = UDim2.new(0, 0, 0, 1)
topLine.Position = UDim2.new(0.5, 0, 0.30, -75)
topLine.AnchorPoint = Vector2.new(0.5, 0.5)
topLine.BackgroundColor3 = RED_LIGHT
topLine.BackgroundTransparency = 0.3
topLine.BorderSizePixel = 0
topLine.ZIndex = 104
topLine.Parent = intro

local bottomLine = Instance.new("Frame")
bottomLine.Size = UDim2.new(0, 0, 0, 1)
bottomLine.Position = UDim2.new(0.5, 0, 0.52, 35)
bottomLine.AnchorPoint = Vector2.new(0.5, 0.5)
bottomLine.BackgroundColor3 = GREEN_LIGHT
bottomLine.BackgroundTransparency = 0.3
bottomLine.BorderSizePixel = 0
bottomLine.ZIndex = 104
bottomLine.Parent = intro

local function makeCorner(pos, anchor, rotate90)
	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(0, 50, 0, 50)
	holder.Position = pos
	holder.AnchorPoint = anchor
	holder.BackgroundTransparency = 1
	holder.ZIndex = 103
	holder.Parent = intro
	local h = Instance.new("Frame")
	h.Size = UDim2.new(1, 0, 0, 2)
	h.BackgroundColor3 = RED_LIGHT
	h.BackgroundTransparency = 0.2
	h.BorderSizePixel = 0
	h.ZIndex = 103
	h.Parent = holder
	local v = Instance.new("Frame")
	v.Size = UDim2.new(0, 2, 1, 0)
	v.BackgroundColor3 = RED_LIGHT
	v.BackgroundTransparency = 0.2
	v.BorderSizePixel = 0
	v.ZIndex = 103
	v.Parent = holder
	if rotate90 then
		h.Position = UDim2.new(0, 0, 1, -2)
		v.Position = UDim2.new(1, -2, 0, 0)
	end
	return holder
end

makeCorner(UDim2.new(0, 24, 0, 24), Vector2.new(0, 0), false)
makeCorner(UDim2.new(1, -24, 0, 24), Vector2.new(1, 0), true)
makeCorner(UDim2.new(0, 24, 1, -24), Vector2.new(0, 1), true)
makeCorner(UDim2.new(1, -24, 1, -24), Vector2.new(1, 1), false)

local sound = Instance.new("Sound")
sound.SoundId = SOUND_ID
sound.Volume = 0.8
sound.Parent = gui
safeCall(function() sound:Play() end)

task.spawn(function()
	task.wait(0.2)
	tween(titleGlow, 0.6, {
		Size = UDim2.new(0, 700, 0, 300),
		BackgroundTransparency = 0.85
	}, Enum.EasingStyle.Back)
	tween(topLine, 0.7, { Size = UDim2.new(0, 400, 0, 1) })
	tween(bottomLine, 0.7, { Size = UDim2.new(0, 400, 0, 1) })
	tween(introTitle, 0.4, { TextTransparency = 0 })
	tween(introStroke, 0.4, { Transparency = 0 })
	task.wait(0.35)
	tween(authorLabel, 0.4, { TextTransparency = 0 })
	tween(authorStroke, 0.4, { Transparency = 0 })
	task.wait(0.3)
	tween(introSub, 0.3, { TextTransparency = 0 })

	task.spawn(function()
		while introSub.TextTransparency < 0.8 do
			tween(introStroke, 0.9, { Thickness = 4, Color = GOLD }, Enum.EasingStyle.Sine)
			task.wait(0.9)
			tween(introStroke, 0.9, { Thickness = 2, Color = RED_LIGHT }, Enum.EasingStyle.Sine)
			task.wait(0.9)
		end
	end)

	task.spawn(function()
		while authorLabel.TextTransparency < 0.5 do
			tween(authorLabel, 0.8, { TextColor3 = WHITE }, Enum.EasingStyle.Sine)
			task.wait(0.8)
			tween(authorLabel, 0.8, { TextColor3 = GOLD }, Enum.EasingStyle.Sine)
			task.wait(0.8)
		end
	end)

	task.spawn(function()
		local dots = {".", "..", "...", "...."}
		local i = 1
		while introSub.TextTransparency < 0.8 do
			introSub.Text = "INITIALIZING" .. dots[i]
			i = i % #dots + 1
			task.wait(0.25)
		end
	end)

	task.wait(1.0)
	for i = 1, 3 do
		introTitle.Position = UDim2.new(0.005, 0, 0.30, 0)
		task.wait(0.03)
		introTitle.Position = UDim2.new(-0.005, 0, 0.30, 0)
		task.wait(0.03)
		introTitle.Position = UDim2.new(0, 0, 0.30, 0)
		task.wait(0.05)
	end

	task.wait(0.6)
	tween(introTitle, 0.4, { TextTransparency = 1 })
	tween(introStroke, 0.4, { Transparency = 1 })
	tween(authorLabel, 0.4, { TextTransparency = 1 })
	tween(authorStroke, 0.4, { Transparency = 1 })
	tween(introSub, 0.4, { TextTransparency = 1 })
	tween(topLine, 0.4, { Size = UDim2.new(0, 0, 0, 1) })
	tween(bottomLine, 0.4, { Size = UDim2.new(0, 0, 0, 1) })
	tween(titleGlow, 0.4, { Size = UDim2.new(0, 0, 0, 0), BackgroundTransparency = 1 })
	task.wait(0.45)
	tween(intro, 0.45, { BackgroundTransparency = 1 })
	task.wait(0.5)
	intro:Destroy()

	startAlwaysResolution()
	refreshBombOwnership()
end)