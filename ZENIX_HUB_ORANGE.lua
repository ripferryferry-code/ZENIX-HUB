-- ============================================================
-- MULTIFARM
-- ============================================================

if not filtergc then
    filtergc = function(ftype, filters, returnSingle)
        local results = {}
        for _, obj in pairs(getgc(true)) do
            if type(obj) == "function" then
                local ok, info = pcall(debug.getinfo, obj)
                if ok and info then
                    local match = true
                    if filters.StartLine and info.linedefined ~= filters.StartLine then match = false end
                    if filters.Source and info.source ~= filters.Source then match = false end
                    if match then
                        if returnSingle then return obj end
                        table.insert(results, obj)
                    end
                end
            end
        end
        if returnSingle then return nil end
        return results
    end
end
if not getnilinstances then getnilinstances = function() return {} end end
if not bit32 then bit32 = {} end
if not bit32.bxor then
    bit32.bxor = function(a, b)
        local result, bit = 0, 1
        while a > 0 or b > 0 do
            if (a % 2) ~= (b % 2) then result = result + bit end
            a, b, bit = math.floor(a / 2), math.floor(b / 2), bit * 2
        end
        return result
    end
end

pcall(function()
    local gv = getgenv()
    local function tryFind(name, ln)
        local fn = filtergc("function", { StartLine = ln }, true)
        if type(fn) ~= "function" then fn = (type(fn) == "table" and #fn > 0 and fn[1]) or nil end
        if not fn then
            local all = filtergc("function", { StartLine = ln })
            if type(all) == "table" and #all > 0 then fn = all[1] end
        end
        if fn then gv[name] = fn end
        return fn
    end
    gv.Hyphon_2102 = tryFind("Hyphon_2102", 2102)
    gv.Hyphon_2247 = tryFind("Hyphon_2247", 2247)
    gv.Hyphon_2846 = tryFind("Hyphon_2846", 2846)
    gv.Hyphon_fake_dec = tryFind("Hyphon_fake_dec", 1097)
    if gv.Hyphon_2102 then
        gv.Hyphon_Encode = debug.getupvalue(gv.Hyphon_2102, 1)
        gv.Hyphon_Decode = debug.getupvalue(gv.Hyphon_2102, 21)
    end
    gv.Hyphon_Script = nil
    pcall(function()
        for _, o in pairs(getnilinstances()) do
            if o:IsA("Script") and o.Name:len() == 32 then gv.Hyphon_Script = o break end
        end
    end)
    if gv.Hyphon_2102 and gv.Hyphon_2247 and gv.Hyphon_2846 and gv.Hyphon_fake_dec then
        pcall(function()
            local HC = cloneref(game:GetService("MemoryStoreService")):FindFirstChild("Hyphon_Check")
            local RF = debug.getupvalue(gv.Hyphon_2247, 6)
            if HC then local o = hookfunction(HC.FireServer, function(s, ...) return o(s, ...) end) end
            if RF then
                local o = hookfunction(RF.InvokeServer, function(s, ...)
                    local a = table.pack(...)
                    if type(a[1]) == "table" and a[1][1] then
                        gv.T1 = a[1][1]; gv.T2 = a[1][2]; gv.T3 = a[1][6]; gv.T4 = a[1][11]
                    end
                    return o(s, ...)
                end)
            end
        end)
        if bit32 and bit32.bxor and gv.Hyphon_Script and checkcaller and getcallingscript then
            pcall(function()
                local o = hookfunction(bit32.bxor, function(a, b)
                    if not checkcaller() and getcallingscript() == gv.Hyphon_Script then return task.wait(9e9) end
                    return o(a, b)
                end)
            end)
        end
    end
    pcall(function()
        for _, Object in pairs(getgc(true)) do
            if typeof(Object) == "table" and typeof(rawget(Object, "Person")) == "table" then
                if rawget(Object.Person, "MaxDistance") then Object.Person.MaxDistance = 9e9 end
            end
        end
    end)
end)
getgenv().HyphonReady = true
getgenv().Emulator_Set = true

pcall(function()
    local player = game:GetService("Players").LocalPlayer
    if player then player.Kick = function() end end
    game:GetService("Players").Kick = function() end
end)

-- ============================================================
-- SERVICES & STATE
-- ============================================================
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

getgenv().STOP_ALL = false
getgenv().RUNNING = false
getgenv().CYCLE_COUNT = 0

local RemoteEvent = ReplicatedStorage:WaitForChild("RemoteEvents"):WaitForChild("ReliableRemoteEvent")
local originalGravity = Workspace.Gravity

-- ============================================================
-- UI MULTIFARM + STATUS PANEL
-- ============================================================
local UI = {}

local Configuration = {
    Statistics = {
        ["Runtime"]           = 0,
        ["Cash Made"]         = 0,
        ["Chips Fed"]         = 0,
        ["Cards Swiped"]      = 0,
        ["Marshmallows Sold"] = 0,
    },
}

local function GetCommaValue(n)
    local s = tostring(math.floor(n))
    while true do
        local result, count = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
        s = result
        if count == 0 then break end
    end
    return s
end

local function FormatRuntime(seconds)
    return string.format("%02d:%02d:%02d",
        math.floor(seconds / 3600),
        math.floor((seconds % 3600) / 60),
        seconds % 60
    )
end

-- ============================================================
-- MONEY TRACKER (AUTO-DETECT)
-- Scan semua TextLabel & TextButton di PlayerGui yang punya "$"
-- ============================================================
local _moneyCache = {
    label = nil,
    value = 0,
    listener = nil,
    lastScan = 0,
}

local function ParseMoneyText(text)
    if not text then return nil end
    text = tostring(text)
    if not text:find("%$") then return nil end
    local cleaned = text:upper():gsub("[^%d%.KMB]", "")
    if cleaned == "" then return nil end
    local num = tonumber(cleaned:match("^[%d%.]+")) or 0
    local suffix = cleaned:match("[KMB]")
    if suffix == "K" then return math.floor(num * 1e3)
    elseif suffix == "M" then return math.floor(num * 1e6)
    elseif suffix == "B" then return math.floor(num * 1e9)
    end
    return math.floor(num)
end

local function ScanForMoneyLabel()
    local best = nil
    local bestVal = 0
    for _, d in ipairs(PlayerGui:GetDescendants()) do
        if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Visible then
            local val = ParseMoneyText(d.Text)
            if val and val > bestVal then
                bestVal = val
                best = d
            end
        end
    end
    return best, bestVal
end

local function AttachMoneyListener()
    local lbl, val = ScanForMoneyLabel()
    if not lbl then return end

    if _moneyCache.listener then
        _moneyCache.listener:Disconnect()
        _moneyCache.listener = nil
    end

    _moneyCache.label = lbl
    _moneyCache.value = val

    print(string.format("💰 [MoneyTracker] Terdeteksi: %s = %s",
        lbl:GetFullName(), lbl.Text))

    _moneyCache.listener = lbl:GetPropertyChangedSignal("Text"):Connect(function()
        local newVal = ParseMoneyText(lbl.Text)
        if not newVal then return end
        local oldVal = _moneyCache.value
        if newVal > oldVal then
            local diff = newVal - oldVal
            Configuration.Statistics["Cash Made"] = Configuration.Statistics["Cash Made"] + diff
            print(string.format("💰 +$%s | Total: $%s",
                GetCommaValue(diff),
                GetCommaValue(Configuration.Statistics["Cash Made"])))
        end
        _moneyCache.value = newVal
    end)
end

local function GetCurrentCashAmount()
    if not _moneyCache.label or not _moneyCache.label.Parent then
        -- Re-scan kalau label hilang / belum ketemu
        if os.clock() - _moneyCache.lastScan > 3 then
            _moneyCache.lastScan = os.clock()
            AttachMoneyListener()
        end
        return _moneyCache.value or 0
    end
    return ParseMoneyText(_moneyCache.label.Text) or _moneyCache.value or 0
end

local function GetCurrentCash()
    local n = GetCurrentCashAmount()
    if n > 0 then return "$" .. GetCommaValue(n) end
    return "N/A"
end

-- ============================================================
-- MAIN UI
-- ============================================================
local function CreateMainUI()
    if PlayerGui:FindFirstChild("MultifarmMainUI") then
        PlayerGui.MultifarmMainUI:Destroy()
    end

    local ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name = "MultifarmMainUI"
    ScreenGui.ResetOnSpawn = false
    ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    ScreenGui.Parent = PlayerGui

    local MainFrame = Instance.new("Frame")
    MainFrame.Name = "MainFrame"
    MainFrame.Size = UDim2.new(0, 280, 0, 160)
    MainFrame.Position = UDim2.new(0, 20, 0.5, -80)
    MainFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
    MainFrame.BorderSizePixel = 0
    MainFrame.Active = true
    MainFrame.Draggable = true
    MainFrame.Parent = ScreenGui

    local MainCorner = Instance.new("UICorner")
    MainCorner.CornerRadius = UDim.new(0, 10)
    MainCorner.Parent = MainFrame

    local MainStroke = Instance.new("UIStroke")
    MainStroke.Color = Color3.fromRGB(80, 80, 100)
    MainStroke.Thickness = 1.5
    MainStroke.Parent = MainFrame

    local TitleBar = Instance.new("Frame")
    TitleBar.Name = "TitleBar"
    TitleBar.Size = UDim2.new(1, 0, 0, 32)
    TitleBar.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    TitleBar.BorderSizePixel = 0
    TitleBar.Parent = MainFrame

    local TitleCorner = Instance.new("UICorner")
    TitleCorner.CornerRadius = UDim.new(0, 10)
    TitleCorner.Parent = TitleBar

    local TitleFix = Instance.new("Frame")
    TitleFix.Size = UDim2.new(1, 0, 0, 12)
    TitleFix.Position = UDim2.new(0, 0, 1, -12)
    TitleFix.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    TitleFix.BorderSizePixel = 0
    TitleFix.Parent = TitleBar

    local Title = Instance.new("TextLabel")
    Title.Name = "Title"
    Title.Size = UDim2.new(1, -40, 1, 0)
    Title.Position = UDim2.new(0, 12, 0, 0)
    Title.BackgroundTransparency = 1
    Title.Text = "MULTIFARM"
    Title.TextColor3 = Color3.fromRGB(220, 220, 255)
    Title.TextSize = 14
    Title.Font = Enum.Font.GothamBold
    Title.TextXAlignment = Enum.TextXAlignment.Left
    Title.Parent = TitleBar

    local MinBtn = Instance.new("TextButton")
    MinBtn.Name = "Minimize"
    MinBtn.Size = UDim2.new(0, 28, 0, 28)
    MinBtn.Position = UDim2.new(1, -32, 0, 2)
    MinBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
    MinBtn.Text = "−"
    MinBtn.TextColor3 = Color3.fromRGB(200, 200, 220)
    MinBtn.TextSize = 18
    MinBtn.Font = Enum.Font.GothamBold
    MinBtn.Parent = TitleBar

    local MinCorner = Instance.new("UICorner")
    MinCorner.CornerRadius = UDim.new(0, 6)
    MinCorner.Parent = MinBtn

    local StatusLabel = Instance.new("TextLabel")
    StatusLabel.Name = "Status"
    StatusLabel.Size = UDim2.new(1, -20, 0, 40)
    StatusLabel.Position = UDim2.new(0, 10, 0, 40)
    StatusLabel.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
    StatusLabel.Text = "Siap. Tekan START"
    StatusLabel.TextColor3 = Color3.fromRGB(180, 220, 180)
    StatusLabel.TextSize = 12
    StatusLabel.Font = Enum.Font.Gotham
    StatusLabel.TextWrapped = true
    StatusLabel.TextXAlignment = Enum.TextXAlignment.Left
    StatusLabel.TextYAlignment = Enum.TextYAlignment.Top
    StatusLabel.Parent = MainFrame

    local StatusCorner = Instance.new("UICorner")
    StatusCorner.CornerRadius = UDim.new(0, 6)
    StatusCorner.Parent = StatusLabel

    local StatusPad = Instance.new("UIPadding")
    StatusPad.PaddingLeft = UDim.new(0, 8)
    StatusPad.PaddingTop = UDim.new(0, 6)
    StatusPad.PaddingRight = UDim.new(0, 8)
    StatusPad.Parent = StatusLabel

    local StartBtn = Instance.new("TextButton")
    StartBtn.Name = "StartBtn"
    StartBtn.Size = UDim2.new(0.45, 0, 0, 36)
    StartBtn.Position = UDim2.new(0.05, 0, 1, -50)
    StartBtn.BackgroundColor3 = Color3.fromRGB(40, 140, 70)
    StartBtn.Text = "START"
    StartBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    StartBtn.TextSize = 14
    StartBtn.Font = Enum.Font.GothamBold
    StartBtn.Parent = MainFrame

    local StartCorner = Instance.new("UICorner")
    StartCorner.CornerRadius = UDim.new(0, 8)
    StartCorner.Parent = StartBtn

    local StopBtn = Instance.new("TextButton")
    StopBtn.Name = "StopBtn"
    StopBtn.Size = UDim2.new(0.45, 0, 0, 36)
    StopBtn.Position = UDim2.new(0.5, 0, 1, -50)
    StopBtn.BackgroundColor3 = Color3.fromRGB(160, 50, 50)
    StopBtn.Text = "STOP"
    StopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    StopBtn.TextSize = 14
    StopBtn.Font = Enum.Font.GothamBold
    StopBtn.Parent = MainFrame

    local StopCorner = Instance.new("UICorner")
    StopCorner.CornerRadius = UDim.new(0, 8)
    StopCorner.Parent = StopBtn

    local isMinimized = false
    MinBtn.MouseButton1Click:Connect(function()
        isMinimized = not isMinimized
        if isMinimized then
            MainFrame.Size = UDim2.new(0, 280, 0, 32)
            StatusLabel.Visible = false
            StartBtn.Visible = false
            StopBtn.Visible = false
            MinBtn.Text = "+"
        else
            MainFrame.Size = UDim2.new(0, 280, 0, 160)
            StatusLabel.Visible = true
            StartBtn.Visible = true
            StopBtn.Visible = true
            MinBtn.Text = "−"
        end
    end)

    local function addHover(btn, normal, hover)
        btn.MouseEnter:Connect(function()
            TweenService:Create(btn, TweenInfo.new(0.15), {BackgroundColor3 = hover}):Play()
        end)
        btn.MouseLeave:Connect(function()
            TweenService:Create(btn, TweenInfo.new(0.15), {BackgroundColor3 = normal}):Play()
        end)
    end
    addHover(StartBtn, Color3.fromRGB(40, 140, 70), Color3.fromRGB(50, 170, 85))
    addHover(StopBtn, Color3.fromRGB(160, 50, 50), Color3.fromRGB(190, 60, 60))
    addHover(MinBtn, Color3.fromRGB(50, 50, 65), Color3.fromRGB(70, 70, 90))

    UI.ScreenGui = ScreenGui
    UI.MainFrame = MainFrame
    UI.StatusLabel = StatusLabel
    UI.StartBtn = StartBtn
    UI.StopBtn = StopBtn
end

-- ============================================================
-- STATUS PANEL
-- ============================================================
local function CreateStatusPanel()
    if PlayerGui:FindFirstChild("MultifarmStatusPanel") then
        PlayerGui.MultifarmStatusPanel:Destroy()
    end

    local ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name = "MultifarmStatusPanel"
    ScreenGui.ResetOnSpawn = false
    ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    ScreenGui.Parent = PlayerGui

    local Panel = Instance.new("Frame")
    Panel.Name = "Panel"
    Panel.Size = UDim2.new(0, 260, 0, 250)
    Panel.Position = UDim2.new(1, -280, 0.5, -125)
    Panel.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
    Panel.BorderSizePixel = 0
    Panel.Active = true
    Panel.Draggable = true
    Panel.Parent = ScreenGui

    local PanelCorner = Instance.new("UICorner")
    PanelCorner.CornerRadius = UDim.new(0, 10)
    PanelCorner.Parent = Panel

    local PanelStroke = Instance.new("UIStroke")
    PanelStroke.Color = Color3.fromRGB(70, 70, 90)
    PanelStroke.Thickness = 1.5
    PanelStroke.Parent = Panel

    local TitleBar = Instance.new("Frame")
    TitleBar.Size = UDim2.new(1, 0, 0, 30)
    TitleBar.BackgroundColor3 = Color3.fromRGB(32, 32, 42)
    TitleBar.BorderSizePixel = 0
    TitleBar.Parent = Panel

    local TitleCorner = Instance.new("UICorner")
    TitleCorner.CornerRadius = UDim.new(0, 10)
    TitleCorner.Parent = TitleBar

    local TitleFix = Instance.new("Frame")
    TitleFix.Size = UDim2.new(1, 0, 0, 10)
    TitleFix.Position = UDim2.new(0, 0, 1, -10)
    TitleFix.BackgroundColor3 = Color3.fromRGB(32, 32, 42)
    TitleFix.BorderSizePixel = 0
    TitleFix.Parent = TitleBar

    local Title = Instance.new("TextLabel")
    Title.Size = UDim2.new(1, -10, 1, 0)
    Title.Position = UDim2.new(0, 10, 0, 0)
    Title.BackgroundTransparency = 1
    Title.Text = "📊 STATUS"
    Title.TextColor3 = Color3.fromRGB(200, 200, 255)
    Title.TextSize = 13
    Title.Font = Enum.Font.GothamBold
    Title.TextXAlignment = Enum.TextXAlignment.Left
    Title.Parent = TitleBar

    local StatsFrame = Instance.new("Frame")
    StatsFrame.Name = "Stats"
    StatsFrame.Size = UDim2.new(1, -16, 1, -46)
    StatsFrame.Position = UDim2.new(0, 8, 0, 38)
    StatsFrame.BackgroundTransparency = 1
    StatsFrame.Parent = Panel

    local ListLayout = Instance.new("UIListLayout")
    ListLayout.Padding = UDim.new(0, 5)
    ListLayout.SortOrder = Enum.SortOrder.LayoutOrder
    ListLayout.Parent = StatsFrame

    local function CreateStatRow(name, order)
        local Row = Instance.new("Frame")
        Row.Name = name
        Row.Size = UDim2.new(1, 0, 0, 24)
        Row.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
        Row.BorderSizePixel = 0
        Row.LayoutOrder = order
        Row.Parent = StatsFrame

        local RowCorner = Instance.new("UICorner")
        RowCorner.CornerRadius = UDim.new(0, 5)
        RowCorner.Parent = Row

        local NameLabel = Instance.new("TextLabel")
        NameLabel.Size = UDim2.new(0.55, 0, 1, 0)
        NameLabel.Position = UDim2.new(0, 8, 0, 0)
        NameLabel.BackgroundTransparency = 1
        NameLabel.Text = name
        NameLabel.TextColor3 = Color3.fromRGB(160, 160, 180)
        NameLabel.TextSize = 11
        NameLabel.Font = Enum.Font.Gotham
        NameLabel.TextXAlignment = Enum.TextXAlignment.Left
        NameLabel.Parent = Row

        local ValueLabel = Instance.new("TextLabel")
        ValueLabel.Name = "Value"
        ValueLabel.Size = UDim2.new(0.42, 0, 1, 0)
        ValueLabel.Position = UDim2.new(0.55, 0, 0, 0)
        ValueLabel.BackgroundTransparency = 1
        ValueLabel.Text = "0"
        ValueLabel.TextColor3 = Color3.fromRGB(220, 240, 220)
        ValueLabel.TextSize = 11
        ValueLabel.Font = Enum.Font.GothamBold
        ValueLabel.TextXAlignment = Enum.TextXAlignment.Right
        ValueLabel.Parent = Row

        return ValueLabel
    end

    local StatLabels = {
        Runtime               = CreateStatRow("Runtime", 1),
        ["Cash Made"]         = CreateStatRow("Cash Made", 2),
        ["Chips Fed"]         = CreateStatRow("Chips Fed", 3),
        ["Cards Swiped"]      = CreateStatRow("Cards Swiped", 4),
        ["Marshmallows Sold"] = CreateStatRow("Marshmallows Sold", 5),
        CurrentCash           = CreateStatRow("Current Cash", 6),
        Inventory             = CreateStatRow("Inventory", 7),
    }

    local startTime = os.clock()

    RunService.Heartbeat:Connect(function()
        if not Panel.Parent then return end
        Configuration.Statistics["Runtime"] = math.floor(os.clock() - startTime)

        StatLabels.Runtime.Text = FormatRuntime(Configuration.Statistics["Runtime"])
        StatLabels["Cash Made"].Text = "$" .. GetCommaValue(Configuration.Statistics["Cash Made"])
        StatLabels["Chips Fed"].Text = tostring(Configuration.Statistics["Chips Fed"])
        StatLabels["Cards Swiped"].Text = tostring(Configuration.Statistics["Cards Swiped"])
        StatLabels["Marshmallows Sold"].Text = tostring(Configuration.Statistics["Marshmallows Sold"])
        StatLabels.CurrentCash.Text = GetCurrentCash()

        if ScavengeInventory then
            local P, F, W, G, S = ScavengeInventory()
            StatLabels.Inventory.Text = string.format("🥔%d 🌾%d 💧%d 🍮%d 🍬%d", P, F, W, G, S)
        end
    end)

    UI.StatusPanel = ScreenGui
    UI.StatLabels = StatLabels
    UI.Configuration = Configuration
end

function UI.setStatus(text)
    if UI.StatusLabel then
        UI.StatusLabel.Text = tostring(text)
    end
end

function UI.AddStat(statName, amount)
    amount = amount or 1
    if Configuration.Statistics[statName] ~= nil then
        Configuration.Statistics[statName] = Configuration.Statistics[statName] + amount
    end
end

function UI.ResetStats()
    for k in pairs(Configuration.Statistics) do
        Configuration.Statistics[k] = 0
    end
end

CreateMainUI()
CreateStatusPanel()

-- Mulai auto-detect uang
task.spawn(function()
    task.wait(3)  -- tunggu GUI game ke-load dulu
    AttachMoneyListener()
    -- Re-scan berkala kalau-kalau label berubah / GUI di-recreate
    while task.wait(10) do
        if not _moneyCache.label or not _moneyCache.label.Parent then
            AttachMoneyListener()
        end
    end
end)

-- ============================================================
-- GHOST MODE (NOCLIP)
-- ============================================================
local ghostParts = {}
local ghostConn = nil

local function startGhostMode()
    if ghostConn then return end
    ghostConn = RunService.Heartbeat:Connect(function()
        local char = LocalPlayer.Character
        if not char or not char:FindFirstChild("HumanoidRootPart") then return end
        local hum = char:FindFirstChild("Humanoid")
        if hum and hum.Sit then return end
        local hrp = char.HumanoidRootPart

        local function processPart(part)
            if not part or not part:IsA("BasePart") or part:IsA("Terrain") then return end
            if part:IsDescendantOf(char) then return end
            if part:IsA("Seat") or part:IsA("VehicleSeat") or part.Name:lower():find("seat") then return end
            local model = part:FindFirstAncestorOfClass("Model")
            if model and (model:FindFirstChildOfClass("VehicleSeat", true) or model:FindFirstChildOfClass("Seat", true)) then
                return
            end
            if not ghostParts[part] then
                ghostParts[part] = { CanCollide = part.CanCollide, CanTouch = part.CanTouch }
            end
            part.CanCollide = false
            part.CanTouch = false
        end

        for _, part in ipairs(hrp:GetTouchingParts()) do
            processPart(part)
        end

        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {char}
        local dirs = {
            Vector3.new(0, -4, 0),
            hrp.CFrame.LookVector * 3.5,
            -hrp.CFrame.LookVector * 3.5,
            hrp.CFrame.RightVector * 3.5,
            -hrp.CFrame.RightVector * 3.5
        }
        for _, dir in ipairs(dirs) do
            local res = workspace:Raycast(hrp.Position, dir, params)
            if res and res.Instance then processPart(res.Instance) end
        end
    end)
end

local function stopGhostMode()
    if ghostConn then
        ghostConn:Disconnect()
        ghostConn = nil
    end
    for part, state in pairs(ghostParts) do
        if part and part.Parent then
            part.CanCollide = state.CanCollide
            part.CanTouch = state.CanTouch
        end
    end
    ghostParts = {}
end

-- ============================================================
-- LOCK POSITION
-- ============================================================
local lockConn = nil

local function startLockMode(targetPos)
    if lockConn then return end
    local char = LocalPlayer.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local humanoid = char:FindFirstChild("Humanoid")
    if not hrp or not humanoid then return end

    startGhostMode()
    Workspace.Gravity = 0
    humanoid.PlatformStand = true

    local oldBv = hrp:FindFirstChild("FarmLock")
    if oldBv then oldBv:Destroy() end

    local bv = Instance.new("BodyVelocity")
    bv.Name = "FarmLock"
    bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
    bv.Velocity = Vector3.new(0, 0, 0)
    bv.Parent = hrp

    hrp.CFrame = CFrame.new(targetPos)
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.Anchored = true

    lockConn = RunService.Heartbeat:Connect(function()
        local hrp2 = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if hrp2 then
            local dist = (hrp2.Position - targetPos).Magnitude
            if dist > 2 then
                hrp2.CFrame = CFrame.new(targetPos)
                hrp2.AssemblyLinearVelocity = Vector3.zero
            end
        end
    end)
end

local function stopLockMode()
    if lockConn then
        lockConn:Disconnect()
        lockConn = nil
    end
    Workspace.Gravity = originalGravity
    local char = LocalPlayer.Character
    if char then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        local humanoid = char:FindFirstChild("Humanoid")
        if hrp then
            local bv = hrp:FindFirstChild("FarmLock")
            if bv then bv:Destroy() end
            hrp.Anchored = false
        end
        if humanoid then
            humanoid.PlatformStand = false
        end
    end
    stopGhostMode()
end

-- ============================================================
-- HELPERS
-- ============================================================
local function GetLiveCharacter(timeout)
    local deadline = os.clock() + (timeout or 0)
    repeat
        local Character = LocalPlayer.Character
        local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
        local RootPart = Character and Character:FindFirstChild("HumanoidRootPart")
        if Character and Character.Parent and Humanoid and Humanoid.Health > 0 and RootPart and RootPart.Parent then
            return Character, Humanoid, RootPart
        end
        if not timeout or timeout <= 0 then break end
        task.wait(0.05)
    until os.clock() >= deadline
    return nil, nil, nil
end

local function fixCamera()
    local cam = workspace.CurrentCamera
    local char = LocalPlayer.Character
    if not cam or not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if hum and hrp then
        cam.CameraSubject = hum
        cam.CameraType = Enum.CameraType.Custom
        hrp.Anchored = false
    end
end

local function cleanCharacterState()
    pcall(function()
        local char = LocalPlayer.Character
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if hum then
            hum.PlatformStand = false
            hum:UnequipTools()
        end
        if hrp then
            hrp.Anchored = false
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
        end
        fixCamera()
    end)
end

local function equipToolByName(keyword)
    keyword = tostring(keyword):lower()
    local found
    local char = LocalPlayer.Character
    if char then
        for _, ch in ipairs(char:GetChildren()) do
            if ch:IsA("Tool") and tostring(ch.Name):lower():find(keyword, 1, true) then
                found = ch
                break
            end
        end
    end
    if not found then
        for _, bp in ipairs(LocalPlayer.Backpack:GetChildren()) do
            if bp:IsA("Tool") and tostring(bp.Name):lower():find(keyword, 1, true) then
                found = bp
                break
            end
        end
    end
    if found then
        local h = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if h then h:EquipTool(found) end
        task.wait(0.3)
        return true
    end
    return false
end

local function unequipTools()
    local h = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if h then h:UnequipTools() end
end

local function countToolByName(keyword)
    keyword = tostring(keyword):lower()
    local count = 0
    for _, bp in ipairs(LocalPlayer.Backpack:GetChildren()) do
        if bp:IsA("Tool") and tostring(bp.Name):lower():find(keyword, 1, true) then
            count = count + 1
        end
    end
    local char = LocalPlayer.Character
    if char then
        for _, ch in ipairs(char:GetChildren()) do
            if ch:IsA("Tool") and tostring(ch.Name):lower():find(keyword, 1, true) then
                count = count + 1
            end
        end
    end
    return count
end

-- ============================================================
-- SCAVENGE INVENTORY
-- ============================================================
local function ScavengeInventory()
    local Backpack = LocalPlayer:WaitForChild("Backpack")
    local char = LocalPlayer.Character

    local Potato, Flour, Water, Gelatin, SugarBlockBag = 0, 0, 0, 0, 0

    local function process(container)
        if not container then return end
        for _, Object in next, container:GetChildren() do
            if not Object:IsA("Tool") then continue end
            local n = Object.Name
            if     n == "Potato"          then Potato       += 1
            elseif n == "Flour"           then Flour        += 1
            elseif n == "Water"           then Water        += 1
            elseif n == "Gelatin"         then Gelatin      += 1
            elseif n == "Sugar Block Bag" then SugarBlockBag += 1
            end
        end
    end

    process(Backpack)
    process(char)

    return Potato, Flour, Water, Gelatin, SugarBlockBag
end

local function GetInventoryTable()
    local P, F, W, G, S = ScavengeInventory()
    return {
        Potato        = P,
        Flour         = F,
        Water         = W,
        Gelatin       = G,
        SugarBlockBag = S,
    }
end

local function InventoryString()
    local P, F, W, G, S = ScavengeInventory()
    return string.format("🥔%d 🌾%d 💧%d 🍮%d 🍬%d", P, F, W, G, S)
end

local function waitForToolConsumed(keyword, timeout)
    timeout = timeout or 8
    local before = countToolByName(keyword)
    local deadline = os.clock() + timeout
    while os.clock() < deadline do
        if getgenv().STOP_ALL then return false end
        if countToolByName(keyword) < before then return true end
        task.wait(0.2)
    end
    return false
end

-- ============================================================
-- TELEPORT
-- ============================================================
local function instantRespawnTP(targetPos)
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end
    local result = { done = false, newChar = nil }
    local conn
    conn = LocalPlayer.CharacterAdded:Connect(function(newChar)
        result.done = true
        result.newChar = newChar
        if conn then conn:Disconnect() end
    end)
    hrp.CFrame = CFrame.new(999999, 999999, 999999)
    task.wait(0.75)
    local deadline = os.clock() + 4
    while not result.done and os.clock() < deadline do task.wait(0.1) end
    if conn then conn:Disconnect() end
    local newHrp
    local newChar = result.newChar
    if newChar then newHrp = newChar:WaitForChild("HumanoidRootPart", 5) end
    if not newHrp then
        local _, _, cur = GetLiveCharacter(3)
        newHrp = cur or hrp
        if not newHrp then return false end
    end
    task.wait(0.35)
    local targetCF = CFrame.new(targetPos)
    for _ = 1, 5 do
        if getgenv().STOP_ALL then return false end
        newHrp.CFrame = targetCF
        task.wait(0.1)
    end
    fixCamera()
    return true
end

local function discreteStepTP(endP)
    local stepDistance = 2
    local char = LocalPlayer.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return false end
    local hrp = char.HumanoidRootPart
    while not getgenv().STOP_ALL do
        local dist = (endP - hrp.Position).Magnitude
        if dist <= stepDistance then
            hrp.CFrame = CFrame.new(endP)
            hrp.AssemblyLinearVelocity = Vector3.zero
            return true
        else
            hrp.CFrame = CFrame.new(hrp.Position + ((endP - hrp.Position).Unit * stepDistance))
            hrp.AssemblyLinearVelocity = Vector3.zero
        end
        task.wait(0.08)
    end
    return false
end

local function blinkTeleport(targetPos, isUnderground)
    local char = LocalPlayer.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return false end
    startGhostMode()
    local hrp = char.HumanoidRootPart
    local humanoid = char:FindFirstChild("Humanoid")
    if humanoid then humanoid.PlatformStand = true end
    Workspace.Gravity = 0

    if isUnderground then
        local underY = -4
        discreteStepTP(Vector3.new(hrp.Position.X, underY, hrp.Position.Z))
        discreteStepTP(Vector3.new(targetPos.X, underY, targetPos.Z))
        discreteStepTP(targetPos)
    else
        discreteStepTP(targetPos)
    end

    Workspace.Gravity = originalGravity
    if humanoid then humanoid.PlatformStand = false end
    stopGhostMode()
    fixCamera()
    return true
end

-- ============================================================
-- FIRE PROMPT
-- ============================================================
local MAX_PROMPT_DIST = 20

local function getCharacterPosition()
    local _, _, hrp = GetLiveCharacter(1)
    return hrp and hrp.Position or nil
end

local function isCloseEnough(objPos, charPos)
    if not charPos or not objPos then return false end
    return (objPos - charPos).Magnitude <= MAX_PROMPT_DIST
end

local function firePromptOnce(prompt)
    if not prompt or not prompt.Parent then return false end
    pcall(function()
        local od = prompt.MaxActivationDistance
        local ol = prompt.RequiresLineOfSight
        local oh = prompt.HoldDuration
        prompt.MaxActivationDistance = 9999
        prompt.RequiresLineOfSight = false
        prompt.HoldDuration = 0
        fireproximityprompt(prompt)
        task.wait(0.04)
        prompt.MaxActivationDistance = od
        prompt.RequiresLineOfSight = ol
        prompt.HoldDuration = oh
    end)
    return true
end

local function fireAllNear(pos, radius)
    radius = radius or 18
    local charPos = getCharacterPosition()
    if not charPos then return false end
    local fired = false
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") then
            local distToPos = (obj.Position - pos).Magnitude
            local distToChar = (obj.Position - charPos).Magnitude
            if distToPos <= radius and distToChar <= MAX_PROMPT_DIST then
                for _, prompt in ipairs(obj:GetDescendants()) do
                    if prompt:IsA("ProximityPrompt") then
                        pcall(function()
                            prompt.HoldDuration = 0
                            prompt.RequiresLineOfSight = false
                            prompt.MaxActivationDistance = 25
                        end)
                        for _ = 1, 4 do
                            pcall(function() fireproximityprompt(prompt) end)
                            task.wait()
                        end
                        fired = true
                    end
                end
            end
        end
    end
    return fired
end

local function fireAllNearOnce(pos, radius)
    radius = radius or 18
    local charPos = getCharacterPosition()
    if not charPos then return false end
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") then
            local distToPos = (obj.Position - pos).Magnitude
            local distToChar = (obj.Position - charPos).Magnitude
            if distToPos <= radius and distToChar <= MAX_PROMPT_DIST then
                local prompt = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
                if prompt then
                    firePromptOnce(prompt)
                    return true
                end
            end
        end
    end
    return false
end

-- ============================================================
-- POSITIONS & APARTMENT DATA
-- ============================================================
local LAMONT_POS = Vector3.new(510.817, 4.581, 601.048)
local DELI_POS = Vector3.new(-766.48, 3.83, -197.66)
local LAB_CLIPBOARD = Vector3.new(-479.22, 5.34, -433.09)
local LAB_CUTTER = Vector3.new(-459.33, 4.20, -452.60)
local LAB_BAG = Vector3.new(-459.72, 3.63, -473.52)
local LAB_UNION = Vector3.new(-489.10, 3.88, -519.40)
local LAB_POT = Vector3.new(-520.364, 4.671, -491.708)
local FAKEID_POS = Vector3.new(215, 6, -332)
local BANK_POS = Vector3.new(-48, 4, -315)
local CARD_PROCESS_POS = Vector3.new(-39.07, 3.73, -328.65)
local POORGUY_POS = Vector3.new(-39, 3, -24)

local ApartmentData = {
    { ID = 1, BuyPos = Vector3.new(1108.82, 10.11, 453.35), DoorPos = Vector3.new(1115.17, 10.11, 456.57), KitchenPos = Vector3.new(1142.81, 4.11, 449.94) },
    { ID = 2, BuyPos = Vector3.new(1108.79, 10.11, 424.20), DoorPos = Vector3.new(1114.19, 10.11, 428.26), KitchenPos = Vector3.new(1142.80, 4.14, 423.56) },
    { ID = 3, BuyPos = Vector3.new(1018.19, 10.11, 246.44), DoorPos = Vector3.new(1012.79, 10.11, 242.32), KitchenPos = Vector3.new(984.11, 4.11, 247.28) },
    { ID = 4, BuyPos = Vector3.new(1018.12, 10.11, 218.03), DoorPos = Vector3.new(1012.66, 10.08, 213.73), KitchenPos = Vector3.new(984.15, 4.11, 218.77) },
    { ID = 5, BuyPos = Vector3.new(927.72, 10.11, 72.27), DoorPos = Vector3.new(931.79, 10.11, 67.12), KitchenPos = Vector3.new(926.84, 4.11, 38.49) },
    { ID = 6, BuyPos = Vector3.new(899.17, 10.11, 72.51), DoorPos = Vector3.new(902.99, 10.11, 67.16), KitchenPos = Vector3.new(898.65, 4.11, 38.53) },
}

local HOMELESS_NAMES = { "One", "Two", "Three", "Seven", "Eight" }
local HOMELESS_COORDS = {
    ["One"]   = Vector3.new(64.35, 4.24, 65.81),
    ["Seven"] = Vector3.new(26.35, 4.24, 220.94),
    ["Two"]   = Vector3.new(-274.65, 4.36, -214.56),
    ["Eight"] = Vector3.new(53.73, 4.11, -428.94),
    ["Three"] = Vector3.new(153.73, 4.11, -207.94),
}

-- ============================================================
-- FIND AVAILABLE HOMELESS
-- ============================================================
local function FindAvailableHomeless()
    local Available = {}
    local homelessFolder = Workspace:FindFirstChild("Folders") and Workspace.Folders:FindFirstChild("HomelessPeople")
    if not homelessFolder then return Available end
    for _, Object in next, homelessFolder:GetChildren() do
        if Object:IsA("Model") then
            local Leg = Object:FindFirstChild("RightLowerLeg")
            if Leg and Leg:IsA("BasePart") and math.floor(Leg.Rotation.X) == 90 then
                table.insert(Available, Object)
            end
        end
    end
    return Available
end

-- ============================================================
-- FIND AVAILABLE ATM
-- ============================================================
local function FindAvailableATMs()
    local map = Workspace:FindFirstChild("Map")
    if not map then return {} end
    local atms = map:FindFirstChild("ATMS")
    if not atms then return {} end
    local result = {}
    for _, ATM in next, atms:GetChildren() do
        local screen = ATM:FindFirstChild("ATMScreen")
        if screen and screen:IsA("BasePart") and screen.Transparency == 0 then
            table.insert(result, ATM)
        end
    end
    return result
end

local function FindNearestAvailableATM()
    local atms = FindAvailableATMs()
    if #atms == 0 then return nil end
    local charPos = getCharacterPosition()
    if not charPos then return atms[1] end
    local nearestATM = nil
    local nearestDist = math.huge
    for _, ATM in ipairs(atms) do
        local pos = ATM:GetPivot().Position
        local screen = ATM:FindFirstChild("ATMScreen")
        if screen and screen:IsA("BasePart") then
            pos = screen.Position
        end
        local dist = (pos - charPos).Magnitude
        if dist < nearestDist then
            nearestDist = dist
            nearestATM = ATM
        end
    end
    return nearestATM
end

-- ============================================================
-- BUY
-- ============================================================
local function BuyWater() pcall(function() RemoteEvent:FireServer(buffer.fromstring("\024\019\003")) end) end
local function BuySugar() pcall(function() RemoteEvent:FireServer(buffer.fromstring("\024\019\002")) end) end
local function BuyGelatin() pcall(function() RemoteEvent:FireServer(buffer.fromstring("\024\019\001")) end) end
local function buyFlour() pcall(function() RemoteEvent:FireServer(buffer.fromstring("\024\021\001")) end) end
local function buyPotato() pcall(function() RemoteEvent:FireServer(buffer.fromstring("\024\021\002")) end) end

-- ============================================================
-- APARTMENT + LOCK DOOR
-- ============================================================
local function matchPromptText(actionText, keyword)
    if not keyword then return true end
    local text = string.lower(actionText or "")
    keyword = string.lower(keyword)
    if keyword == "lock" and string.find(text, "unlock") then return false end
    return string.find(text, keyword) ~= nil
end

local function firePromptAt(pos, maxDist, keyword)
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("ProximityPrompt") and obj.Enabled then
            local pPos = obj.Parent and (obj.Parent:IsA("BasePart") and obj.Parent.Position or (obj.Parent:IsA("Attachment") and obj.Parent.WorldPosition))
            if pPos and (pos - pPos).Magnitude <= maxDist then
                if matchPromptText(obj.ActionText, keyword) then
                    obj.RequiresLineOfSight = false
                    obj.HoldDuration = 0
                    if fireproximityprompt then
                        fireproximityprompt(obj, 0)
                    else
                        obj:InputHoldBegin()
                        task.wait(0.05)
                        obj:InputHoldEnd()
                    end
                    return true
                end
            end
        end
    end
    return false
end

local function checkPromptExistsAt(pos, maxDist, keyword)
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("ProximityPrompt") and obj.Enabled then
            local pPos = obj.Parent and (obj.Parent:IsA("BasePart") and obj.Parent.Position or (obj.Parent:IsA("Attachment") and obj.Parent.WorldPosition))
            if pPos and (pos - pPos).Magnitude <= maxDist then
                if matchPromptText(obj.ActionText, keyword) then
                    return true
                end
            end
        end
    end
    return false
end

local function secureDoor(doorPos)
    local maxAttempts = 10
    for i = 1, maxAttempts do
        if getgenv().STOP_ALL then return false end
        if checkPromptExistsAt(doorPos, 8, "unlock") then
            return true
        end
        if checkPromptExistsAt(doorPos, 8, "lock") then
            firePromptAt(doorPos, 8, "lock")
            task.wait(0.5)
            if checkPromptExistsAt(doorPos, 8, "unlock") then
                return true
            else
                firePromptAt(doorPos, 8, "open")
                task.wait(0.7)
            end
        else
            firePromptAt(doorPos, 8, "open")
            task.wait(0.5)
        end
    end
    return false
end

_G.NoApartmentFull = false
_G.OwnedKitchenPos = nil
_G.OwnedDoorPos = nil

-- ============================================================
-- SETUP APARTMENT
-- ============================================================
local function SetupApartment()
    local ownedData = nil
    for _, data in ipairs(ApartmentData) do
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("TextLabel") then
                local txt = string.upper(obj.Text or "")
                if txt == string.upper(LocalPlayer.Name) then
                    local gui = obj:FindFirstAncestorOfClass("SurfaceGui") or obj:FindFirstAncestorOfClass("BillboardGui")
                    local uiPart = gui and (gui.Adornee or gui.Parent)
                    if uiPart and uiPart:IsA("BasePart") and (uiPart.Position - data.BuyPos).Magnitude <= 8 then
                        ownedData = data
                        break
                    end
                end
            end
        end
        if ownedData then break end
    end

    if ownedData then
        _G.OwnedKitchenPos = ownedData.KitchenPos
        _G.OwnedDoorPos = ownedData.DoorPos
        _G.NoApartmentFull = false
        UI.setStatus("Sudah punya apartemen")
        instantRespawnTP(ownedData.DoorPos)
        task.wait(0.5)
        secureDoor(ownedData.DoorPos)
        return true
    end

    local targetData = nil
    for _, data in ipairs(ApartmentData) do
        if getgenv().STOP_ALL then return false end
        local isVacant = false
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("TextLabel") and string.find(string.upper(obj.Text or ""), "VACANT") then
                local gui = obj:FindFirstAncestorOfClass("SurfaceGui") or obj:FindFirstAncestorOfClass("BillboardGui")
                local uiPart = gui and (gui.Adornee or gui.Parent)
                if uiPart and uiPart:IsA("BasePart") and (uiPart.Position - data.BuyPos).Magnitude <= 5 then
                    isVacant = true
                    break
                end
            end
        end
        if isVacant then
            targetData = data
            break
        end
    end

    if targetData then
        _G.NoApartmentFull = false
        UI.setStatus("Claim APT " .. targetData.ID)
        instantRespawnTP(targetData.BuyPos)
        task.wait(0.8)
        firePromptAt(targetData.BuyPos, 6, "purchase")
        task.wait(1.2)

        _G.OwnedKitchenPos = targetData.KitchenPos
        _G.OwnedDoorPos = targetData.DoorPos

        blinkTeleport(targetData.DoorPos, false)
        task.wait(0.7)
        secureDoor(targetData.DoorPos)
        UI.setStatus("Berhasil claim + lock APT " .. targetData.ID)
        return true
    else
        _G.NoApartmentFull = true
        UI.setStatus("Tidak ada apartemen kosong")
        return false
    end
end

local function findLamont()
    if workspace.Folders and workspace.Folders.NPCs then
        for _, v in pairs(workspace.Folders.NPCs:GetChildren()) do
            if v.Name == "Lamont Bell" then return v end
        end
    end
    for _, v in pairs(workspace:GetDescendants()) do
        if v.Name == "Lamont Bell" and v:IsA("Model") then return v end
    end
    return nil
end

local function af_FirePrompt(prompt)
    if not prompt or not prompt.Parent then return end
    pcall(function()
        local od = prompt.MaxActivationDistance
        local ol = prompt.RequiresLineOfSight
        local oh = prompt.HoldDuration
        prompt.MaxActivationDistance = 9999
        prompt.RequiresLineOfSight = false
        prompt.HoldDuration = 0
        task.wait(0.03)
        fireproximityprompt(prompt)
        task.wait(0.06)
        prompt.MaxActivationDistance = od
        prompt.RequiresLineOfSight = ol
        prompt.HoldDuration = oh
    end)
end

local function af_FindPromptByName(keyword, maxDist)
    local charPos = getCharacterPosition()
    if not charPos then return nil end
    keyword = tostring(keyword):lower()
    maxDist = maxDist or 25
    local best, bestDist = nil, maxDist
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("ProximityPrompt") and obj.Enabled then
            local parent = obj.Parent
            local pPos
            if parent then
                if parent:IsA("BasePart") then pPos = parent.Position
                elseif parent:IsA("Attachment") then pPos = parent.WorldPosition
                elseif parent:IsA("Model") then pPos = parent:GetPivot().Position
                end
                if not pPos and parent.Parent then
                    if parent.Parent:IsA("BasePart") then pPos = parent.Parent.Position
                    elseif parent.Parent:IsA("Model") then pPos = parent.Parent:GetPivot().Position
                    end
                end
            end
            if pPos then
                local nameChain = ""
                local p = parent
                local depth = 0
                while p and p ~= Workspace and depth < 6 do
                    nameChain = nameChain .. " " .. tostring(p.Name):lower()
                    p = p.Parent
                    depth = depth + 1
                end
                local d = (pPos - charPos).Magnitude
                if d <= bestDist and nameChain:find(keyword, 1, true) then
                    bestDist = d
                    best = obj
                end
            end
        end
    end
    return best
end

local function af_FirePromptByName(keyword, maxDist)
    local prompt = af_FindPromptByName(keyword, maxDist)
    if prompt then
        af_FirePrompt(prompt)
        return true
    end
    return false
end

local function af_Equip(toolName)
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    local tool = (LocalPlayer.Backpack and LocalPlayer.Backpack:FindFirstChild(toolName)) or (LocalPlayer.Character and LocalPlayer.Character:FindFirstChild(toolName))
    if tool then pcall(function() hum:EquipTool(tool) end) end
end

local function af_Unequip()
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if hum then pcall(function() hum:UnequipTools() end) end
end

local function waitForTimer(pot, maxWait, checkInterval)
    checkInterval = checkInterval or 0.3
    local elapsed = 0
    while elapsed < maxWait do
        if getgenv().STOP_ALL then return false end
        local timer = pot:FindFirstChild("Timer")
        if not timer then
            for _, child in pairs(pot:GetChildren()) do
                if child:IsA("TextLabel") and child.Name == "Timer" then
                    timer = child
                    break
                end
            end
        end
        if timer and timer:IsA("TextLabel") and (timer.Text or "") == "0" then return true end
        task.wait(checkInterval)
        elapsed = elapsed + checkInterval
    end
    return true
end

-- ============================================================
-- POT CACHE
-- ============================================================
local PotCache = {}
local PotCacheKitchen = nil
local PotCacheTime = 0

local function IsPotInUse(pot)
    if not pot or not pot.Parent then return true end

    local timer = pot:FindFirstChild("Timer")
    if not timer then
        for _, child in pairs(pot:GetDescendants()) do
            if child:IsA("TextLabel") and child.Name == "Timer" then
                timer = child
                break
            end
        end
    end

    if timer and timer:IsA("TextLabel") then
        local txt = (timer.Text or ""):gsub("%s", "")
        if txt == "0" or txt == "" then
            return false
        end
        return true
    end

    for _, attrName in ipairs({ "Cooking", "InUse", "Occupied", "IsCooking", "IsUsed" }) do
        local ok, val = pcall(function() return pot:GetAttribute(attrName) end)
        if ok and val ~= nil then
            if val == true then return true end
            if val == false then return false end
        end
    end

    return false
end

local function ScanPotsNear(kitchenPos, radius)
    radius = radius or 15
    local list = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        local isPot = false
        if obj.Name == "Cooking Pot" then
            isPot = true
        elseif (obj:IsA("BasePart") or obj:IsA("Model")) and obj.Name:lower():find("pot", 1, true) then
            isPot = true
        end

        if isPot then
            local pos = obj:IsA("BasePart") and obj.Position
                     or (obj:IsA("Model") and obj:GetPivot().Position)
            if pos then
                local d = (pos - kitchenPos).Magnitude
                if d <= radius then
                    local prompt = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
                    if not prompt then
                        local att = obj:FindFirstChild("Attachment")
                        if att then prompt = att:FindFirstChildOfClass("ProximityPrompt") end
                    end
                    table.insert(list, {
                        obj = obj,
                        pos = pos,
                        dist = d,
                        prompt = prompt,
                        inUse = IsPotInUse(obj)
                    })
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.dist < b.dist end)
    return list
end

local function RefreshPotCache(kitchenPos, radius)
    PotCache = ScanPotsNear(kitchenPos, radius)
    PotCacheKitchen = kitchenPos
    PotCacheTime = os.clock()
    return PotCache
end

local function GetAvailablePot(kitchenPos, radius)
    radius = radius or 15

    if not PotCacheKitchen
        or PotCacheKitchen ~= kitchenPos
        or #PotCache == 0
        or (os.clock() - PotCacheTime) > 5
    then
        RefreshPotCache(kitchenPos, radius)
    end

    local function pickFree()
        for _, entry in ipairs(PotCache) do
            local pot = entry.obj
            if pot and pot.Parent and not IsPotInUse(pot) then
                local prompt = entry.prompt
                if not prompt or not prompt.Parent then
                    prompt = pot:FindFirstChildWhichIsA("ProximityPrompt", true)
                    if not prompt then
                        local att = pot:FindFirstChild("Attachment")
                        if att then prompt = att:FindFirstChildOfClass("ProximityPrompt") end
                    end
                    entry.prompt = prompt
                end
                if prompt and prompt.Parent then
                    entry.inUse = false
                    return pot, prompt
                end
            end
        end
        return nil, nil
    end

    local pot, prompt = pickFree()
    if pot then return pot, prompt end

    RefreshPotCache(kitchenPos, radius)
    pot, prompt = pickFree()
    if pot then return pot, prompt end

    if #PotCache > 0 and PotCache[1].obj and PotCache[1].obj.Parent then
        return PotCache[1].obj, PotCache[1].prompt
    end
    return nil, nil
end

local function MarkPotUsed(pot)
    if not pot then return end
    for _, entry in ipairs(PotCache) do
        if entry.obj == pot then entry.inUse = true end
    end
end

local function MarkPotFree(pot)
    if not pot then return end
    for _, entry in ipairs(PotCache) do
        if entry.obj == pot then entry.inUse = false end
    end
end

local function GetPotAndPrompt(kitchenPos)
    return GetAvailablePot(kitchenPos, 15)
end

-- ============================================================
-- STEPS
-- ============================================================

local function Step1_ClaimAndWater()
    if not _G.OwnedKitchenPos then
        UI.setStatus("1. Claim Apart")
        if not SetupApartment() then return false end
        task.wait(0.3)
    else
        UI.setStatus("1. Apart sudah ada")
    end

    UI.setStatus("1. Beli Water")
    instantRespawnTP(LAMONT_POS)
    task.wait(0.7)

    local P, F, W, G, S = ScavengeInventory()
    if W >= 1 then
        UI.setStatus("1. Water sudah ada")
    else
        while countToolByName("Water") < 1 do
            if getgenv().STOP_ALL then return false end
            BuyWater()
            task.wait(0.3)
        end
        UI.setStatus("1. Water didapat")
    end

    if not _G.OwnedKitchenPos then
        UI.setStatus("Kitchen tidak ditemukan")
        return true
    end

    UI.setStatus("1. Masak Water di Apart")
    blinkTeleport(_G.OwnedKitchenPos, true)
    task.wait(0.5)
    fixCamera()

    local Pot, PotPrompt = GetPotAndPrompt(_G.OwnedKitchenPos)
    if Pot and PotPrompt then
        startGhostMode()
        local underPos = Pot.CFrame - Vector3.new(0, 6, 0)
        startLockMode(underPos.Position)
        task.wait(0.2)

        af_Equip("Water")
        task.wait(0.4)
        af_FirePrompt(PotPrompt)
        task.wait(0.25)
        af_Unequip()

        MarkPotUsed(Pot)

        stopLockMode()
        UI.setStatus("1. Water mulai dimasak")
    else
        UI.setStatus("1. Pot tidak ditemukan")
    end

    return true
end

local function Step2_LabKentang()
    UI.setStatus("2. Ke Deli Grocery")
    task.wait(2)

    instantRespawnTP(DELI_POS)
    task.wait(0.8)

    UI.setStatus("2. Beli Potato + Flour")
    buyFlour()
    task.wait(0.3)
    buyPotato()
    task.wait(0.6)
    if getgenv().STOP_ALL then return false end

    startGhostMode()

    UI.setStatus("2. Ke Lab - Clipboard")
    blinkTeleport(LAB_CLIPBOARD + Vector3.new(0, 0, 2), true)
    task.wait(0.3)
    af_FirePromptByName("clipboard", 20)
    task.wait(0.5)
    if getgenv().STOP_ALL then return false end

    UI.setStatus("2. Lab - Potato Cutter")
    equipToolByName("potato")
    blinkTeleport(LAB_CUTTER + Vector3.new(0, 0, 2), false)
    task.wait(0.4)
    if not af_FirePromptByName("potato cutter", 25) then
        if not af_FirePromptByName("campart", 25) then
            af_FirePromptByName("cutter", 25)
        end
    end
    task.wait(0.5)
    fixCamera()
    if getgenv().STOP_ALL then return false end

    task.wait(1)

    UI.setStatus("2. Lab - Plastic Bag")
    blinkTeleport(LAB_BAG + Vector3.new(0, 0, 2), false)
    task.wait(0.3)
    af_FirePromptByName("plastic bag", 20)
    task.wait(0.5)
    if getgenv().STOP_ALL then return false end

    UI.setStatus("2. Lab - Union / Flour")
    equipToolByName("flour")
    blinkTeleport(LAB_UNION + Vector3.new(0, 0, 2), false)
    task.wait(0.4)
    if not af_FirePromptByName("bowls", 25) then
        af_FirePromptByName("union", 25)
    end
    waitForToolConsumed("flour", 2)
    unequipTools()
    task.wait(2.5)
    fixCamera()
    if getgenv().STOP_ALL then return false end

    UI.setStatus("2. Lab - Masak Pot")
    blinkTeleport(LAB_POT + Vector3.new(0, 0, 2), false)
    task.wait(0.7)
    equipToolByName("potato")
    af_FirePromptByName("pot", 25)
    task.wait(0.5)
    af_FirePromptByName("pot", 25)
    task.wait(0.5)
    unequipTools()
    fixCamera()

    stopGhostMode()

    UI.setStatus("2. Lab selesai")
    return true
end

local function Step3_FakeIDAndBank()
    UI.setStatus("3. Ke Fake ID")

    task.wait(2)

    instantRespawnTP(FAKEID_POS)
    task.wait(0.65)

    local deadline = os.clock() + 11
    while os.clock() < deadline do
        if getgenv().STOP_ALL then return false end
        local folders = Workspace:FindFirstChild("Folders")
        local npcs = folders and folders:FindFirstChild("NPCs")
        local seller = npcs and npcs:FindFirstChild("FakeIDSeller")
        if seller then
            local prompt = seller:FindFirstChildWhichIsA("ProximityPrompt", true)
            if prompt then firePromptOnce(prompt) else fireAllNearOnce(FAKEID_POS, 18) end
        else
            fireAllNearOnce(FAKEID_POS, 18)
        end
        if LocalPlayer.Backpack:FindFirstChild("Fake ID") or (LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Fake ID")) then
            UI.setStatus("3. Fake ID didapat")
            task.wait(0.35)
            break
        end
        task.wait(0.35)
    end

    UI.setStatus("3. Ke Bank")
    blinkTeleport(BANK_POS + Vector3.new(0, 0, 2), true)
    task.wait(0.35)
    fixCamera()

    equipToolByName("fake id")
    task.wait(0.4)
    local folders = Workspace:FindFirstChild("Folders")
    local npcs = folders and folders:FindFirstChild("NPCs")
    local teller = npcs and npcs:FindFirstChild("Bank Teller")
    if teller then
        local prompt = teller:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt then firePromptOnce(prompt) else fireAllNearOnce(BANK_POS, 18) end
    else
        fireAllNearOnce(BANK_POS, 18)
    end
    local _, hum = GetLiveCharacter(2)
    if hum then
        local old = hum.Health
        hum.Health = 70
        task.wait(0.08)
        hum.Health = old
    end
    unequipTools()
    task.wait(0.3)
    UI.setStatus("3. Apply Card selesai")
    return true
end

local function Step4_MS_Finish()
    UI.setStatus("4. Beli Sugar + Gelatin")
    instantRespawnTP(LAMONT_POS)
    task.wait(0.65)

    local P, F, W, G, S = ScavengeInventory()

    if S >= 1 then
        UI.setStatus("4. Sugar sudah ada")
    else
        while countToolByName("Sugar Block Bag") < 1 do
            if getgenv().STOP_ALL then return false end
            BuySugar()
            task.wait(0.28)
        end
    end

    if G >= 1 then
        UI.setStatus("4. Gelatin sudah ada")
    else
        while countToolByName("Gelatin") < 1 do
            if getgenv().STOP_ALL then return false end
            BuyGelatin()
            task.wait(0.28)
        end
    end
    task.wait(0.3)

    if not _G.OwnedKitchenPos then
        UI.setStatus("Kitchen tidak ditemukan")
        return false
    end

    UI.setStatus("4. Ke Apart - Masak")
    blinkTeleport(_G.OwnedKitchenPos, true)
    task.wait(0.45)
    fixCamera()

    local Pot, PotPrompt = GetPotAndPrompt(_G.OwnedKitchenPos)
    if not Pot or not PotPrompt then
        UI.setStatus("4. Pot tidak ditemukan")
        return false
    end

    startGhostMode()
    local underPos = Pot.CFrame - Vector3.new(0, 6, 0)
    startLockMode(underPos.Position)
    task.wait(0.2)

    UI.setStatus("4. Masak Sugar")
    af_Equip("Sugar Block Bag")
    task.wait(0.45)
    af_FirePrompt(PotPrompt)
    task.wait(1.3)
    af_Unequip()
    task.wait(0.25)

    MarkPotUsed(Pot)

    UI.setStatus("4. Masak Gelatin")
    af_Equip("Gelatin")
    task.wait(0.45)
    af_FirePrompt(PotPrompt)
    task.wait(1.3)
    waitForTimer(Pot, 47, 0.3)

    UI.setStatus("4. Ambil Marshmallow")
    af_Equip("Empty Bag")
    task.wait(0.4)
    af_FirePrompt(PotPrompt)
    task.wait(0.6)
    af_Unequip()

    MarkPotFree(Pot)

    stopLockMode()

    UI.setStatus("4. Jual ke Lamont")
    blinkTeleport(LAMONT_POS, true)
    task.wait(0.35)

    local lamont = findLamont()
    if not lamont then
        UI.setStatus("4. Lamont tidak ditemukan")
        return false
    end
    local upper = lamont:FindFirstChild("UpperTorso")
    if not upper then return false end
    local prompt = upper:FindFirstChildWhichIsA("ProximityPrompt")
    if not prompt then
        for _, att in pairs(upper:GetChildren()) do
            if att:IsA("Attachment") then
                local p = att:FindFirstChildWhichIsA("ProximityPrompt")
                if p then prompt = p break end
            end
        end
    end
    if not prompt then return false end
    prompt.MaxActivationDistance = 9e9
    prompt.HoldDuration = 0
    prompt.RequiresLineOfSight = false

    local function sellFrom(parent)
        if not parent then return end
        for _, v in pairs(parent:GetChildren()) do
            if v:IsA("Tool") and string.find(v.Name, "Marshmallow") then
                local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
                if hum then hum:EquipTool(v) end
                task.wait(0.1)
                af_FirePrompt(prompt)
                task.wait(0.15)
                if hum then hum:UnequipTools() end
                task.wait(0.05)
                UI.AddStat("Marshmallows Sold", 1)
            end
        end
    end
    sellFrom(LocalPlayer.Backpack)
    task.wait(0.1)
    sellFrom(LocalPlayer.Character)

    cleanCharacterState()
    UI.setStatus("4. Selesai jual")
    return true
end

local function Step5_GetCardAndSwipe()
    UI.setStatus("5. Ambil Card")
    task.wait(1)
    instantRespawnTP(CARD_PROCESS_POS)
    task.wait(0.6)

    fireAllNearOnce(CARD_PROCESS_POS, 16)
    task.wait(0.5)

    UI.setStatus("5. Cari ATM")
    local atm = FindNearestAvailableATM()
    if not atm then
        UI.setStatus("5. ATM tidak tersedia")
        return false
    end

    local pos = atm:GetPivot().Position
    local screenPart = atm:FindFirstChild("ATMScreen")
    if screenPart and screenPart:IsA("BasePart") then
        pos = screenPart.Position
    end

    UI.setStatus("5. Ke ATM")
    blinkTeleport(pos + Vector3.new(0, 0, 2), true)
    task.wait(0.35)
    fixCamera()

    local oldATM = PlayerGui:FindFirstChild("ATM")
    if oldATM then oldATM:Destroy() end
    fireAllNearOnce(pos, 11)
    task.wait(0.6)

    if PlayerGui:FindFirstChild("ATM") then
        equipToolByName("card")
        task.wait(0.25)
        local atmGui = PlayerGui:FindFirstChild("ATM")
        if atmGui then
            local swipe = atmGui:FindFirstChild("Frame") and atmGui.Frame:FindFirstChild("Swipe")
            if swipe then
                pcall(function() replicatesignal(swipe.MouseButton1Click) end)
                UI.setStatus("5. Swipe berhasil")
                UI.AddStat("Cards Swiped", 1)
                task.wait(0.35)
            end
        end
        unequipTools()
        if not LocalPlayer.Backpack:FindFirstChild("Card") and not (LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Card")) then
            return true
        end
    else
        UI.setStatus("5. ATM gagal terbuka")
    end

    UI.setStatus("5. ATM selesai")
    return true
end

local function Step6_HotChipsAndHomeless()
    UI.setStatus("6. Ambil Chips")
    
    task.wait(1)

    instantRespawnTP(LAB_POT)
    task.wait(0.6)

    af_FirePromptByName("pot", 25)
    fixCamera()
    if getgenv().STOP_ALL then return false end

    UI.setStatus("6. Ke Poor Guy")
    equipToolByName("chip")
    blinkTeleport(POORGUY_POS + Vector3.new(0, 0, 2), true)
    task.wait(0.3)
    if not af_FirePromptByName("poor guy", 20) then
        af_FirePromptByName("poor", 20)
    end
    unequipTools()
    task.wait(0.4)
    fixCamera()

    UI.setStatus("6. Cari Homeless")
    local homelessList = FindAvailableHomeless()
    local npc, npcName = nil, nil
    if #homelessList > 0 then
        npc = homelessList[1]
        npcName = npc.Name
    end

    if not npc then
        UI.setStatus("6. Cari Homeless alternatif")
        local function findHomelessFolder()
            local function isHomeless(n)
                return tostring(n):lower():find("homeless", 1, true) ~= nil
            end
            local folders = Workspace:FindFirstChild("Folders")
            if folders then
                local npcs = folders:FindFirstChild("NPCs")
                if npcs then
                    for _, obj in ipairs(npcs:GetChildren()) do
                        if isHomeless(obj.Name) then return obj end
                    end
                end
            end
            local function scanHolder(holder)
                for _, obj in ipairs(holder:GetDescendants()) do
                    if isHomeless(obj.Name) then return obj end
                end
                return nil
            end
            local found = scanHolder(Workspace) or scanHolder(ReplicatedStorage)
            return found
        end

        local function sittingStatus(npc)
            local ok, anim = pcall(function() return npc:GetAttribute("AnimationState") end)
            if ok and anim then
                local s = tostring(anim):lower()
                if s:find("sit", 1, true) then return "sitting" end
                if s:find("stand", 1, true) then return "standing" end
            end
            local foundAnim = nil
            pcall(function()
                for _, d in ipairs(npc:GetDescendants()) do
                    local v = d:GetAttribute("AnimationState")
                    if v then foundAnim = v break end
                end
            end)
            if foundAnim then
                local s = tostring(foundAnim):lower()
                if s:find("sit", 1, true) then return "sitting" end
                if s:find("stand", 1, true) then return "standing" end
            end
            local hum = npc:FindFirstChildOfClass("Humanoid")
            if hum then
                local ok2, isSit = pcall(function() return hum.Sit end)
                if ok2 and isSit then return "sitting" end
            end
            return "unknown"
        end

        local function findHomeless()
            local folder = findHomelessFolder()
            if not folder then return nil, nil end
            local ready = {}
            for _, name in ipairs(HOMELESS_NAMES) do
                local npcObj = folder:FindFirstChild(name, true)
                if npcObj then
                    local st = sittingStatus(npcObj)
                    if st == "sitting" or st == "unknown" then
                        table.insert(ready, {
                            npc = npcObj,
                            name = name,
                            priority = (st == "sitting") and 1 or 2
                        })
                    end
                end
            end
            if #ready == 0 then return nil, nil end
            table.sort(ready, function(a, b) return a.priority < b.priority end)
            return ready[1].npc, ready[1].name
        end
        npc, npcName = findHomeless()
    end

    local function sellToHomeless(npc, npcName, targetPos)
        UI.setStatus("6. Jual ke " .. npcName)
        equipToolByName("chip")
        task.wait(0.35)

        blinkTeleport(targetPos + Vector3.new(0, 0, 2), true)
        task.wait(0.35)
        fixCamera()

        local success = af_FirePromptByName(npcName, 25)
        if not success then
            success = af_FirePromptByName("homeless", 25)
        end

        if not success and npc then
            for _, ch in ipairs(npc:GetDescendants()) do
                if ch:IsA("ProximityPrompt") and ch.Enabled then
                    af_FirePrompt(ch)
                    success = true
                    break
                end
            end
        end

        unequipTools()
        if success then
            UI.AddStat("Chips Fed", 1)
        end
        return success
    end

    if npc and npcName then
        local target = HOMELESS_COORDS[npcName] or npc:GetPivot().Position
        local sold = sellToHomeless(npc, npcName, target)

        if sold then
            UI.setStatus("6. Berhasil jual ke " .. npcName)
        else
            UI.setStatus("6. Gagal, coba ulang")
            task.wait(0.8)
            sold = sellToHomeless(npc, npcName, target)
            if sold then
                UI.setStatus("6. Berhasil jual ke " .. npcName)
            else
                UI.setStatus("6. Gagal jual")
            end
        end
    else
        UI.setStatus("6. Homeless tidak tersedia")
    end

    return true
end

-- ============================================================
-- RUN CYCLE
-- ============================================================
local function runCycle()
    UI.setStatus("--- Siklus " .. (getgenv().CYCLE_COUNT + 1) .. " ---")

    local P, F, W, G, S = ScavengeInventory()
    print(string.format("[Cycle %d] Inv: Potato=%d Flour=%d Water=%d Gelatin=%d SugarBag=%d",
        getgenv().CYCLE_COUNT + 1, P, F, W, G, S))

    if not Step1_ClaimAndWater() or getgenv().STOP_ALL then return false end
    if not Step2_LabKentang() or getgenv().STOP_ALL then return false end
    if not Step3_FakeIDAndBank() or getgenv().STOP_ALL then return false end
    if not Step4_MS_Finish() or getgenv().STOP_ALL then return false end
    if not Step5_GetCardAndSwipe() or getgenv().STOP_ALL then return false end
    if not Step6_HotChipsAndHomeless() or getgenv().STOP_ALL then return false end

    getgenv().CYCLE_COUNT = getgenv().CYCLE_COUNT + 1
    UI.setStatus("✅ Siklus " .. getgenv().CYCLE_COUNT .. " selesai")
    task.wait(1.2)
    return true
end

-- ============================================================
-- BUTTONS
-- ============================================================
UI.StartBtn.MouseButton1Click:Connect(function()
    if getgenv().RUNNING then
        UI.setStatus("Sedang berjalan")
        return
    end
    getgenv().STOP_ALL = false
    getgenv().RUNNING = true
    getgenv().CYCLE_COUNT = 0
    UI.setStatus("Memulai...")
    task.spawn(function()
        while not getgenv().STOP_ALL do
            local ok, err = pcall(runCycle)
            if not ok then
                UI.setStatus("Error: " .. tostring(err))
                task.wait(2)
            end
            if getgenv().STOP_ALL then break end
        end
        getgenv().RUNNING = false
        UI.setStatus(getgenv().STOP_ALL and "Dihentikan" or "Selesai")
        stopLockMode()
    end)
end)

UI.StopBtn.MouseButton1Click:Connect(function()
    getgenv().STOP_ALL = true
    UI.setStatus("Menghentikan...")
    stopLockMode()
end)

UI.setStatus("Siap. Tekan START")
print("✅ MULTIFARM + AUTO MS (South Bronx) + Auto Money Tracker loaded")

-- ============================================================
-- DevCameraOcclusionMode
-- ============================================================
pcall(function()
    LocalPlayer.DevCameraOcclusionMode = Enum.DevCameraOcclusionMode.Invisicam
end)


-- ==========================================
-- UBAH NAMA ASLI MENJADI ZENIX HUB RGB
-- ==========================================
task.spawn(function()
    local RunService = game:GetService("RunService")
    
    -- Fungsi untuk animasi warna RGB pada teks
    local function applyRGB(textLabel)
        if textLabel:GetAttribute("IsZENIX HUBRGB") then return end
        textLabel:SetAttribute("IsZENIX HUBRGB", true)
        
        RunService.RenderStepped:Connect(function()
            if textLabel and textLabel.Parent then
                -- Warna branding ZENIX HUB: oren tetap (bukan RGB pelangi)
                textLabel.TextColor3 = Color3.fromRGB(255, 165, 0)
            end
        end)
    end

    -- Fungsi untuk mencari dan mengubah teks nama
    local function processNametags()
        local char = LocalPlayer.Character
        if not char then return end
        local head = char:FindFirstChild("Head")
        if not head then return end

        -- Pindai semua TextLabel di sekitar kepala
        for _, obj in ipairs(head:GetDescendants()) do
            if obj:IsA("TextLabel") then
                -- Jika teksnya sama dengan Username atau DisplayName Roblox kamu
                if obj.Text == LocalPlayer.Name or obj.Text == LocalPlayer.DisplayName then
                    obj.Text = "ZENIX HUB" -- Ubah teksnya
                    applyRGB(obj) -- Berikan efek RGB
                end
            end
        end
    end

    -- Jalankan pengecekan berulang (jaga-jaga jika game me-reset teks)
    task.spawn(function()
        while task.wait(0.5) do
            pcall(processNametags)
        end
    end)

    -- Hapus tag buatan script sebelumnya jika masih ada (biar tidak dobel)
    if LocalPlayer.Character then
        local head = LocalPlayer.Character:FindFirstChild("Head")
        if head then
            local oldTag = head:FindFirstChild("MyCustomRGBTag")
            if oldTag then oldTag:Destroy() end
        end
    end
end)

-- ==========================================
-- UBAH NAMA ASLI MENJADI ZENIX HUB RGB
-- ==========================================
task.spawn(function()
    local RunService = game:GetService("RunService")
    
    -- Fungsi untuk animasi warna RGB pada teks
    local function applyRGB(textLabel)
        if textLabel:GetAttribute("IsZENIX HUBRGB") then return end
        textLabel:SetAttribute("IsZENIX HUBRGB", true)
        
        RunService.RenderStepped:Connect(function()
            if textLabel and textLabel.Parent then
                -- Warna branding ZENIX HUB: oren tetap (bukan RGB pelangi)
                textLabel.TextColor3 = Color3.fromRGB(255, 165, 0)
            end
        end)
    end

    -- Fungsi untuk mencari dan mengubah teks nama
    local function processNametags()
        local char = LocalPlayer.Character
        if not char then return end
        local head = char:FindFirstChild("Head")
        if not head then return end

        -- Pindai semua TextLabel di sekitar kepala
        for _, obj in ipairs(head:GetDescendants()) do
            if obj:IsA("TextLabel") then
                -- Jika teksnya sama dengan Username atau DisplayName Roblox kamu
                if obj.Text == LocalPlayer.Name or obj.Text == LocalPlayer.DisplayName then
                    obj.Text = "ZENIX HUB" -- Ubah teksnya
                    applyRGB(obj) -- Berikan efek RGB
                end
            end
        end
    end

    -- Jalankan pengecekan berulang (jaga-jaga jika game me-reset teks)
    task.spawn(function()
        while task.wait(0.5) do
            pcall(processNametags)
        end
    end)

    -- Hapus tag buatan script sebelumnya jika masih ada (biar tidak dobel)
    if LocalPlayer.Character then
        local head = LocalPlayer.Character:FindFirstChild("Head")
        if head then
            local oldTag = head:FindFirstChild("MyCustomRGBTag")
            if oldTag then oldTag:Destroy() end
        end
    end
end)