--// UI สไตล์ Linoria ภาษาไทย (ทำตามรูป)
--// ฟังก์ชันที่ใช้งานได้: Crosshair, Color Correction, Bloom, Gun/Hand Chams, Visualize LocalPlayer
--// (ทั้งหมดเป็นเอฟเฟกต์บนจอของตัวเองเท่านั้น)

local repo = "https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/"

--// แก้ปัญหา "กดอะไรไม่ได้" บนมือถือ:
--// Linoria ดั้งเดิมรับแค่ MouseButton1 แต่การแตะจอเป็น Touch จึงกดไม่ติด
--// เลยแพตช์ซอร์สให้นับ Touch เป็นการคลิกด้วย (ก่อน loadstring)
local UIS = game:GetService("UserInputService")
local env = (getgenv and getgenv()) or _G
env.__DragonTouchDown = false
UIS.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch then env.__DragonTouchDown = true end
end)
UIS.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch then env.__DragonTouchDown = false end
end)

local function loadLinoria()
    local src = game:HttpGet(repo .. "Library.lua")
    local patched = src
    -- X.UserInputType == MouseButton1  ->  (… หรือ Touch)
    patched = patched:gsub("([%w_%.]+)%.UserInputType == Enum%.UserInputType%.MouseButton1", function(v)
        return "(" .. v .. ".UserInputType == Enum.UserInputType.MouseButton1 or "
            .. v .. ".UserInputType == Enum.UserInputType.Touch)"
    end)
    -- สไลเดอร์/ลากที่ใช้ IsMouseButtonPressed
    patched = patched:gsub("([%w_]+):IsMouseButtonPressed%(Enum%.UserInputType%.MouseButton1%)", function(v)
        return "(" .. v .. ":IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or getgenv().__DragonTouchDown)"
    end)
    local fn = loadstring(patched)
    if not fn then fn = loadstring(src) end   -- ถ้าแพตช์พัง ใช้ของเดิม
    return fn()
end

local Library = loadLinoria()

local Toggles = getgenv().Toggles or Library.Toggles
local Options = getgenv().Options or Library.Options

local Players          = game:GetService("Players")
local Lighting         = game:GetService("Lighting")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Camera      = workspace.CurrentCamera

-- ฟอนต์ที่แสดงภาษาไทยได้
Library.Font = Enum.Font.SourceSans

--------------------------------------------------
-- หน้าต่างหลัก
--------------------------------------------------
-- ปิดระบบลากของ Linoria ชั่วคราวตอนสร้างหน้าต่าง
-- (ไม่งั้นจะมี 2 ระบบลากแย่งกันตั้งตำแหน่ง -> UI เด้งไปมา)
local _origMakeDraggable = Library.MakeDraggable
Library.MakeDraggable = function() end

local Window = Library:CreateWindow({
    Title = "DRAGON HUB",
    Center = true,
    AutoShow = false,   -- ไม่โชว์ UI ตอนรัน ต้องเรียกเอง (แตะ 3 นิ้ว 2 ครั้ง)
    TabPadding = 8,
    MenuFadeTime = 0,   -- เปิด/ปิดเมนูทันที ไม่มีเฟด
})

Library.MakeDraggable = _origMakeDraggable

--------------------------------------------------
-- ขยายขนาด UI (ปรับตัวเลขได้ที่ UI_SCALE: 1 = ขนาดเดิม, 1.25 = ใหญ่ขึ้น)
--------------------------------------------------
local UI_SCALE = 1.25
local uiScale = 1
local scaleObj
do
    local holder = Window.Holder
    if holder then
        local vpY = workspace.CurrentCamera.ViewportSize.Y
        -- กันไม่ให้สูงเกินจอ (หน้าต่างเดิมสูงประมาณ 600)
        uiScale = math.clamp(math.min(UI_SCALE, (vpY - 40) / 600), 0.6, 2)
        local s = Instance.new("UIScale")
        s.Name = "DRAGON_Scale"
        s.Scale = uiScale
        s.Parent = holder
        scaleObj = s
        -- ให้ขยาย/ย่อจากกึ่งกลางจอ (ไม่งั้นหน้าต่างจะเลื่อนไปมุมขวาล่าง)
        holder.AnchorPoint = Vector2.new(0.5, 0.5)
        holder.Position = UDim2.fromScale(0.5, 0.5)
    end
end

--------------------------------------------------
-- ลากย้ายหน้าต่าง (เมาส์ + นิ้ว) : ลากที่แถบชื่อด้านบน
--------------------------------------------------
do
    local holder = Window.Holder
    if not holder then return end
    local TITLE_H = 30
    local dragging, startInput, startPos, startMouse

    local function isPress(i)
        return i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch
    end

    -- กันหน้าต่างหลุดขอบจอ
    local function clampPos(x, y)
        local par = holder.Parent
        local vp = (par and par:IsA("GuiBase2d")) and par.AbsoluteSize or workspace.CurrentCamera.ViewportSize
        local sz = holder.AbsoluteSize
        local ax, ay = holder.AnchorPoint.X, holder.AnchorPoint.Y
        x = math.clamp(x, sz.X * ax, math.max(sz.X * ax, vp.X - sz.X * (1 - ax)))
        y = math.clamp(y, sz.Y * ay, math.max(sz.Y * ay, vp.Y - sz.Y * (1 - ay)))
        return x, y
    end

    holder.InputBegan:Connect(function(i)
        if not isPress(i) or dragging then return end
        if Toggles.LockUI and Toggles.LockUI.Value then return end
        local rel = i.Position.Y - holder.AbsolutePosition.Y
        if rel > TITLE_H * uiScale then return end
        dragging, startInput = true, i
        -- เก็บตำแหน่งเป็นพิกเซลล้วน (ไม่ผสม Scale) จะได้ไม่กระโดดตอนเริ่มลาก
        local par = holder.Parent
        local origin = (par and par:IsA("GuiBase2d")) and par.AbsolutePosition or Vector2.zero
        local abs = holder.AbsolutePosition - origin + holder.AbsoluteSize * holder.AnchorPoint
        startPos = Vector2.new(abs.X, abs.Y)
        startMouse = Vector2.new(i.Position.X, i.Position.Y)
    end)

    UserInputService.InputChanged:Connect(function(i)
        if not dragging then return end
        if Toggles.LockUI and Toggles.LockUI.Value then dragging = false return end
        -- รับเฉพาะนิ้ว/เมาส์ตัวเดียวกับที่เริ่มลาก (กันนิ้วอื่นหรือเมาส์จำลองมาแทรก)
        if startInput.UserInputType == Enum.UserInputType.Touch then
            if i ~= startInput then return end
        elseif i.UserInputType ~= Enum.UserInputType.MouseMovement then
            return
        end
        local d = Vector2.new(i.Position.X, i.Position.Y) - startMouse
        local x, y = clampPos(startPos.X + d.X, startPos.Y + d.Y)
        holder.Position = UDim2.fromOffset(x, y)
    end)

    UserInputService.InputEnded:Connect(function(i)
        if not dragging then return end
        if i == startInput or i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)
end

local Tabs = {
    Legit    = Window:AddTab("หน้าหลัก"),
    ESP      = Window:AddTab("ESP"),
    Visuals  = Window:AddTab("ภาพ"),
    Rage     = Window:AddTab("ความโกรธ"),
    Misc     = Window:AddTab("เบ็ดเตล็ด"),
    Settings = Window:AddTab("การตั้งค่า"),
}

--------------------------------------------------
-- แท็บ ESP : มองบทบาทผู้เล่น (มองทะลุกำแพง)
--  - บทบาทอ่านจาก Attribute "TeamID" ของผู้เล่น (Killer / Survivor) และ "Downed" ของคนล้ม
--  - ผู้รอดชีวิต = น้ำเงิน / นักฆ่า = แดง / คนที่โดนฟันล้ม = เหลือง
--  - ไฮไลท์เฉพาะฝั่งเครื่องเรา ไม่ส่งผลกับผู้เล่นอื่น  ปิดสวิตช์แล้วลบไฮไลท์ทั้งหมด
--------------------------------------------------
local ESPMainBox = Tabs.ESP:AddLeftGroupbox("ESP")
ESPMainBox:AddToggle("RoleESP", {
    Text = "มองบทบาทผู้เล่น",
    Default = false,
    Tooltip = "มองผู้เล่นทะลุกำแพง: ผู้รอดชีวิต=น้ำเงิน นักฆ่า=แดง คนที่โดนฟันล้ม=เหลือง",
})

--------------------------------------------------
-- ซ้ายบน : [อีเอสพีศัตรู | การตั้งค่าอีเอสพี]  (หน้าตา UI เท่านั้น)
--------------------------------------------------
local EspBox      = Tabs.Visuals:AddLeftTabbox()
local EnemyESP    = EspBox:AddTab("อีเอสพีศัตรู")
local ESPSettings = EspBox:AddTab("การตั้งค่าอีเอสพี")

EnemyESP:AddToggle("Nametags", { Text = "ป้ายชื่อ", Default = false })
    :AddColorPicker("NametagsColor", { Default = Color3.fromRGB(255, 255, 255), Title = "ป้ายชื่อ" })

EnemyESP:AddToggle("DisplayDistance", { Text = "แสดงระยะทาง", Default = false })

EnemyESP:AddToggle("Boxes", { Text = "กล่อง", Default = false })
    :AddColorPicker("BoxesColor", { Default = Color3.fromRGB(255, 255, 255), Title = "กล่อง" })
    :AddColorPicker("BoxesOutline", { Default = Color3.fromRGB(255, 255, 255), Title = "ขอบกล่อง" })

EnemyESP:AddToggle("Healthbars", { Text = "แถบสุขภาพ", Default = false })
    :AddColorPicker("HealthbarsColor", { Default = Color3.fromRGB(140, 170, 255), Title = "แถบสุขภาพ" })

EnemyESP:AddToggle("OffscreenArrows", { Text = "ลูกศรนอกจอ", Default = false })
    :AddColorPicker("OffscreenArrowsColor", { Default = Color3.fromRGB(255, 0, 255), Title = "ลูกศรนอกจอ" })

--------------------------------------------------
-- ซ้ายล่าง : [ท้องถิ่น | ศัตรู]
--------------------------------------------------
local ChamsBox = Tabs.Visuals:AddLeftTabbox()
local LocalTab = ChamsBox:AddTab("ท้องถิ่น")
local EnemyTab = ChamsBox:AddTab("ศัตรู")

LocalTab:AddToggle("GunChams", { Text = "กัน ชัมส์", Default = false })
    :AddColorPicker("GunChamsColor", { Default = Color3.fromRGB(110, 40, 255), Title = "กัน ชัมส์" })
LocalTab:AddSlider("GunChamsTransparency", {
    Text = "ความโปร่งใสของ Gun Chams", Default = 33, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

LocalTab:AddToggle("HandChams", { Text = "จามมือ", Default = false })
    :AddColorPicker("HandChamsColor", { Default = Color3.fromRGB(80, 30, 255), Title = "จามมือ" })
LocalTab:AddSlider("HandChamsTransparency", {
    Text = "ความโปร่งใสของ Hand Chams", Default = 33, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

LocalTab:AddToggle("VisualizeLocalPlayer", { Text = "เห็นภาพ LocalPlayer", Default = false })
    :AddColorPicker("VisualizeLocalPlayerColor", { Default = Color3.fromRGB(80, 30, 255), Title = "LocalPlayer" })
LocalTab:AddSlider("LocalPlayerTransparency", {
    Text = "ความโปร่งใสของ LocalPlayer", Default = 78, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

LocalTab:AddToggle("UseCustomCharacterModel", { Text = "ใช้โมเดลตัวละครแบบกำหนดเอง", Default = false })
LocalTab:AddDropdown("SelectedCharacterModel", {
    Text = "โมเดลตัวละครที่เลือก",
    Values = { "เสื้อคลุม (กำหนดเอง)" },
    Default = 1,
    Multi = false,
})
LocalTab:AddSlider("CharacterModelTransparency", {
    Text = "ความโปร่งใสของโมเดลตัวละคร", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

--------------------------------------------------
-- ขวาบน : ครอสแฮร์
--------------------------------------------------
local Crosshair = Tabs.Visuals:AddRightGroupbox("ครอสแฮร์")

Crosshair:AddToggle("EnableCrosshair", { Text = "เปิดใช้งาน Crosshair", Default = false })
    :AddColorPicker("CrosshairColor", { Default = Color3.fromRGB(140, 0, 255), Title = "Crosshair" })
Crosshair:AddToggle("AttachToMouse", { Text = "แนบไปกับเมาส์", Default = false })
Crosshair:AddToggle("ShowCrosshairDot", { Text = "แสดงจุดเล็ง", Default = false })
Crosshair:AddSlider("CrosshairSize", {
    Text = "ขนาดเป้าเล็ง", Default = 7, Min = 0, Max = 100, Rounding = 0, Suffix = "px",
})
Crosshair:AddSlider("CrosshairSpacing", {
    Text = "ระยะห่างของ Crosshair", Default = 2, Min = 0, Max = 20, Rounding = 0, Suffix = "px",
})

--------------------------------------------------
-- ขวาล่าง : [เรนเดอร์ | โลก]
--------------------------------------------------
local WorldBox  = Tabs.Visuals:AddRightTabbox()
local RenderTab = WorldBox:AddTab("เรนเดอร์")
local WorldTab  = WorldBox:AddTab("โลก")

RenderTab:AddToggle("ColorCorrection", { Text = "การแก้ไขสี", Default = false })
    :AddColorPicker("ColorCorrectionColor", { Default = Color3.fromRGB(170, 150, 220), Title = "การแก้ไขสี" })
RenderTab:AddSlider("Brightness", {
    Text = "ความสว่าง", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})
RenderTab:AddSlider("Contrast", {
    Text = "ตัดกัน", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})
RenderTab:AddSlider("Saturation", {
    Text = "ความอิ่มตัว", Default = 65, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

RenderTab:AddToggle("Bloom", { Text = "บลูม", Default = false })
RenderTab:AddSlider("BloomIntensity", { Text = "ความเข้ม", Default = 12, Min = 0, Max = 40, Rounding = 0 })
RenderTab:AddSlider("BloomSize",      { Text = "ขนาด",     Default = 24, Min = 0, Max = 56, Rounding = 0 })
RenderTab:AddSlider("BloomThreshold", { Text = "เกณฑ์",    Default = 8,  Min = 0, Max = 40, Rounding = 0 })

--------------------------------------------------
-- แท็บ การตั้งค่า : ล็อก UI + ปรับขนาด UI
--------------------------------------------------
local UIGroup = Tabs.Settings:AddLeftGroupbox("ตั้งค่า UI")

-- แผ่นโปร่งใสคลุมแถบชื่อ เพื่อกันการลากย้ายของ Linoria ตอนล็อก
local lockOverlay = Instance.new("TextButton")
lockOverlay.Name = "DRAGON_LockOverlay"
lockOverlay.Size = UDim2.new(1, 0, 0, 26)
lockOverlay.BackgroundTransparency = 1
lockOverlay.Text = ""
lockOverlay.AutoButtonColor = false
lockOverlay.Active = true
lockOverlay.ZIndex = 1000
lockOverlay.Visible = false
if Window.Holder then lockOverlay.Parent = Window.Holder end

UIGroup:AddToggle("LockUI", { Text = "ล็อก UI (กันเผลอลากย้าย)", Default = false })
Toggles.LockUI:OnChanged(function()
    lockOverlay.Visible = Toggles.LockUI.Value
end)

UIGroup:AddSlider("UISize", {
    Text = "ขนาด UI", Default = uiScale, Min = 0.5, Max = 2, Rounding = 2, Suffix = "x",
})
Options.UISize:OnChanged(function()
    uiScale = Options.UISize.Value
    if scaleObj then scaleObj.Scale = uiScale end
end)

UIGroup:AddButton({
    Text = "รีเซ็ตขนาด / ตำแหน่ง",
    Func = function()
        Options.UISize:SetValue(1.25)
        if Window.Holder then Window.Holder.Position = UDim2.fromScale(0.5, 0.5) end
    end,
})

--==================================================
-- ฟังก์ชันการทำงาน
--==================================================
local connections, cleanups = {}, {}
local function connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(connections, c)
    return c
end

--------------------------------------------------
-- Crosshair (ใช้ Drawing API)
--------------------------------------------------
local lines = {}
for i = 1, 4 do
    local l = Drawing.new("Line")
    l.Thickness = 1.5
    l.Visible = false
    lines[i] = l
end
local dot = Drawing.new("Circle")
dot.Radius = 2
dot.Filled = true
dot.NumSides = 16
dot.Visible = false

connect(RunService.RenderStepped, function()
    if not Toggles.EnableCrosshair.Value then
        for _, l in ipairs(lines) do l.Visible = false end
        dot.Visible = false
        return
    end

    local center = Toggles.AttachToMouse.Value
        and UserInputService:GetMouseLocation()
        or (Camera.ViewportSize / 2)

    local size  = Options.CrosshairSize.Value
    local gap   = Options.CrosshairSpacing.Value
    local color = Options.CrosshairColor.Value

    local dirs = { Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(-1, 0), Vector2.new(1, 0) }
    for i, d in ipairs(dirs) do
        local l = lines[i]
        l.From = center + d * gap
        l.To   = center + d * (gap + size)
        l.Color = color
        l.Visible = size > 0
    end

    dot.Position = center
    dot.Color = color
    dot.Visible = Toggles.ShowCrosshairDot.Value
end)

table.insert(cleanups, function()
    for _, l in ipairs(lines) do l:Remove() end
    dot:Remove()
end)

--------------------------------------------------
-- Color Correction + Bloom (Lighting)
--------------------------------------------------
local cc = Instance.new("ColorCorrectionEffect")
cc.Name = "UI_ColorCorrection"
cc.Parent = Lighting

local bloom = Instance.new("BloomEffect")
bloom.Name = "UI_Bloom"
bloom.Parent = Lighting

local function updateRender()
    cc.Enabled = Toggles.ColorCorrection.Value
    cc.Brightness = Options.Brightness.Value / 100
    cc.Contrast   = Options.Contrast.Value / 100
    cc.Saturation = Options.Saturation.Value / 100
    cc.TintColor  = Options.ColorCorrectionColor.Value

    bloom.Enabled   = Toggles.Bloom.Value
    bloom.Intensity = Options.BloomIntensity.Value / 10
    bloom.Size      = Options.BloomSize.Value
    bloom.Threshold = Options.BloomThreshold.Value / 10
end

for _, id in ipairs({ "ColorCorrection", "Bloom" }) do
    Toggles[id]:OnChanged(updateRender)
end
for _, id in ipairs({ "Brightness", "Contrast", "Saturation", "ColorCorrectionColor",
                      "BloomIntensity", "BloomSize", "BloomThreshold" }) do
    Options[id]:OnChanged(updateRender)
end
updateRender()

table.insert(cleanups, function()
    cc:Destroy()
    bloom:Destroy()
end)

--------------------------------------------------
-- Gun Chams / Hand Chams (viewmodel ของตัวเองบน Camera)
--------------------------------------------------
local original = setmetatable({}, { __mode = "k" })

local function isHandPart(part)
    local m = part:FindFirstAncestorWhichIsA("Model")
    while m do
        if m.Name:lower():find("arm") or m.Name:lower():find("hand") then return true end
        m = m:FindFirstAncestorWhichIsA("Model")
    end
    return false
end

local function paint(part, enabled, color, transparency)
    if enabled then
        if not original[part] then
            original[part] = { part.Material, part.Color, part.Transparency }
        end
        part.Material = Enum.Material.ForceField
        part.Color = color
        part.Transparency = transparency
    elseif original[part] then
        local o = original[part]
        part.Material, part.Color, part.Transparency = o[1], o[2], o[3]
        original[part] = nil
    end
end

connect(RunService.RenderStepped, function()
    for _, obj in ipairs(Camera:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Name ~= "HumanoidRootPart" then
            if isHandPart(obj) then
                paint(obj, Toggles.HandChams.Value,
                    Options.HandChamsColor.Value, Options.HandChamsTransparency.Value / 100)
            else
                paint(obj, Toggles.GunChams.Value,
                    Options.GunChamsColor.Value, Options.GunChamsTransparency.Value / 100)
            end
        end
    end
end)

table.insert(cleanups, function()
    for part, o in pairs(original) do
        if part and part.Parent then
            part.Material, part.Color, part.Transparency = o[1], o[2], o[3]
        end
    end
end)

--------------------------------------------------
-- Visualize LocalPlayer (Highlight บนตัวละครตัวเอง)
--------------------------------------------------
local hl = Instance.new("Highlight")
hl.Name = "UI_LocalHighlight"
hl.DepthMode = Enum.HighlightDepthMode.Occluded
hl.OutlineTransparency = 1

connect(RunService.RenderStepped, function()
    local char = LocalPlayer.Character
    if Toggles.VisualizeLocalPlayer.Value and char then
        hl.Adornee = char
        hl.Parent = char
        hl.FillColor = Options.VisualizeLocalPlayerColor.Value
        hl.FillTransparency = Options.LocalPlayerTransparency.Value / 100
        hl.Enabled = true
    else
        hl.Enabled = false
    end
end)
table.insert(cleanups, function() hl:Destroy() end)

--------------------------------------------------
-- หน้าหลัก : วิ่งเร็ว (พิมพ์ความเร็ว 1-1000)
--------------------------------------------------
do
    local SpeedBox = Tabs.Legit:AddLeftGroupbox("วิ่งเร็ว")
    SpeedBox:AddToggle("SpeedOn", {
        Text = "วิ่งเร็ว",
        Default = false,
        Tooltip = "ติ๊กเพื่อเปิดวิ่งเร็ว ความเร็วปกติของเกมประมาณ 16 (ความเร็วสูงมากอาจโดนเซิร์ฟเวอร์ดึงกลับ ลองลดลงถ้าตัวกระตุก)",
    })
    -- Finished = false: ค่าที่พิมพ์มีผลทันทีที่พิมพ์ ไม่ต้องกด Enter/ตกลง
    -- (เดิม Finished = true ถ้าพิมพ์แล้วปิดคีย์บอร์ดด้วยการแตะที่อื่น ค่าจะไม่ถูกบันทึก
    --  ช่องโชว์ 22 แต่ความเร็วจริงยังเป็นค่าเริ่มต้น 50 จึงรู้สึกว่า 22 เร็วเกินไป)
    SpeedBox:AddInput("SpeedValue", {
        Default = "50",
        Numeric = true,
        Finished = false,
        Text = "ความเร็ว (1-1000)",
        Placeholder = "พิมพ์ความเร็ว 1-1000 (มีผลทันที)",
    })

    local function getSpeed()
        local n = tonumber(Options.SpeedValue.Value) or 16
        return math.clamp(n, 1, 1000)
    end

    local origSpeed = setmetatable({}, { __mode = "k" })
    local function humanoid()
        local c = LocalPlayer.Character
        return c and c:FindFirstChildOfClass("Humanoid")
    end

    -- ทำไมเดิมตั้ง 1000 แล้วยังช้า: เกมมักตั้ง WalkSpeed ทับกลับเป็นค่าปกติทุกเฟรม (ก่อนฟิสิกส์คำนวณ)
    -- เราตั้งค่าหลังฟิสิกส์ (Heartbeat) จึงแพ้ทุกเฟรม  วิธีใหม่ไม่พึ่ง WalkSpeed อย่างเดียว:
    -- ตั้ง WalkSpeed ไว้ตามเดิม และ "ใส่ความเร็วให้ตัวละครตรง ๆ" ตามทิศที่เรากดเดิน (MoveDirection)
    -- จึงได้ความเร็วตามที่พิมพ์จริง ไม่ว่าเกมจะตั้ง WalkSpeed ทับหรือไม่
    --  - ปล่อยจอยแล้วหยุดทันที ไม่ไถลต่อ
    --  - แกนแนวตั้ง (กระโดด/ตก) ไม่แตะ จึงกระโดดและตกตามปกติ
    local boosting = false
    connect(RunService.Heartbeat, function()
        local h = humanoid()
        if not h then return end
        if Toggles.SpeedOn.Value then
            if origSpeed[h] == nil then origSpeed[h] = h.WalkSpeed end
            local sp = getSpeed()
            if h.WalkSpeed ~= sp then h.WalkSpeed = sp end

            local root = h.RootPart
            if root and h.Health > 0 and not h.Sit then
                local dir = h.MoveDirection
                local v = root.AssemblyLinearVelocity
                if dir.Magnitude > 0.05 then
                    local d = dir * sp   -- จอยดันไม่สุด = ช้าลงตามสัดส่วน
                    root.AssemblyLinearVelocity = Vector3.new(d.X, v.Y, d.Z)
                    boosting = true
                elseif boosting then
                    root.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
                    boosting = false
                end
            end
        elseif origSpeed[h] ~= nil then
            h.WalkSpeed = origSpeed[h]
            origSpeed[h] = nil
            boosting = false
        end
    end)

    table.insert(cleanups, function()
        local h = humanoid()
        if h and origSpeed[h] ~= nil then h.WalkSpeed = origSpeed[h] end
    end)
end

--------------------------------------------------
-- หน้าหลัก : กระโดด2ครั้ง (เหมือนซื้อเกมพาส Double Jump ของเกมจริง)
--  ระบบกระโดด 2 ครั้งของเกมอยู่ฝั่งเครื่องเรา (ClientMovement) และจะทำงานเมื่อ
--  LocalPlayer.Settings มี Attribute "double_jump" เป็นจริง (ค่าที่เซิร์ฟเวอร์ตั้งให้คนที่ซื้อเกมพาส)
--  จึงเปิดค่านี้ให้เรา แล้วให้ "โค้ดของเกมเอง" ทำงานต่อ = ได้ของจริงทั้งชุด:
--    - กระโดดครั้งที่ 2 สูงตามค่าของเกม (DOUBLE_JUMP_HEIGHT)
--    - เล่นท่าตีลังกา (front_flip) ตอนกระโดดครั้งที่ 2
--    - ลงพื้นแล้วนับใหม่  ตอนเป็นนักฆ่าเกมจะไม่ให้กระโดด 2 ครั้ง (กฎเดียวกับของจริง)
--  หลังเปิดสวิตช์ ต้องลงพื้นหนึ่งครั้งก่อน ถึงจะกระโดดได้ 2 ครั้ง (เกมรีเซ็ตจำนวนครั้งตอนลงพื้น)
--  ปิดสวิตช์ = คืนค่าเดิมของเกม
--------------------------------------------------
do
    local JumpBox = Tabs.Legit:AddLeftGroupbox("กระโดด2ครั้ง")
    JumpBox:AddToggle("DoubleJumpGame", {
        Text = "กระโดด2ครั้ง",
        Default = false,
        Tooltip = "กระโดดซ้ำกลางอากาศ + ตีลังกา เหมือนซื้อเกมพาสของเกม (เปิดแล้วต้องลงพื้นก่อน 1 ครั้ง)",
    })

    local conn
    local captured = false
    local original

    local function getSettings()
        return LocalPlayer:FindFirstChild("Settings")
    end

    local function apply()
        local st = getSettings()
        if st and st:GetAttribute("double_jump") ~= true then
            st:SetAttribute("double_jump", true)
        end
    end

    local function release()
        if conn then conn:Disconnect() conn = nil end
        local st = getSettings()
        if st and captured then
            st:SetAttribute("double_jump", original)   -- คืนค่าเดิมที่เซิร์ฟเวอร์ตั้งไว้
        end
        captured = false
    end

    Toggles.DoubleJumpGame:OnChanged(function()
        if Toggles.DoubleJumpGame.Value then
            local st = getSettings()
            if not st then
                pcall(function() Library:Notify("ไม่พบ Settings ของผู้เล่น ใช้ไม่ได้ในเกมนี้", 4) end)
                return
            end
            if not captured then
                original = st:GetAttribute("double_jump")
                captured = true
            end
            apply()
            if conn then conn:Disconnect() end
            -- เซิร์ฟเวอร์ตั้งค่ากลับ (เช่น ซิงก์ข้อมูลเกมพาส) -> ตั้งใหม่ให้เป็นจริงเสมอตอนเปิดอยู่
            conn = st:GetAttributeChangedSignal("double_jump"):Connect(function()
                if Toggles.DoubleJumpGame.Value and st:GetAttribute("double_jump") ~= true then
                    task.defer(apply)
                end
            end)
        else
            release()
        end
    end)

    table.insert(cleanups, release)
end

--------------------------------------------------
-- หน้าหลัก : เดินทะลุ
--  - ปิดการชน (CanCollide) ของทุกชิ้นส่วนตัวละครทุกเฟรมฟิสิกส์ (Stepped)
--    เพราะเกม/Humanoid ชอบเปิดการชนคืนเอง
--  - จำค่าเดิมของแต่ละชิ้นไว้ ปิดสวิตช์แล้วคืนให้เหมือนเดิม
--    (ไม่ใช่เปิดชนทุกชิ้นมั่ว ๆ)
--  - ยังยืนบนพื้นได้ปกติ ไม่ตกแมพ (Humanoid ตรวจพื้นด้วยการยิงเรย์
--    ไม่ได้ใช้การชนของตัวละคร)
--------------------------------------------------
do
    local WalkBox = Tabs.Legit:AddLeftGroupbox("เดินทะลุ")
    WalkBox:AddToggle("WalkThrough", {
        Text = "เดินทะลุ",
        Default = false,
        Tooltip = "เดินทะลุกำแพงและสิ่งของได้ ปิดแล้วกลับมาชนตามปกติ",
    })

    local saved = {}      -- [BasePart] = ค่า CanCollide เดิม
    local active = false

    local function restore()
        for part, was in pairs(saved) do
            if part and part.Parent then part.CanCollide = was end
            saved[part] = nil
        end
        active = false
    end

    connect(RunService.Stepped, function()
        local char = LocalPlayer.Character
        if Toggles.WalkThrough.Value and char then
            active = true
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    if saved[part] == nil then saved[part] = part.CanCollide end
                    if part.CanCollide then part.CanCollide = false end
                end
            end
        elseif active then
            restore()
        end
    end)

    table.insert(cleanups, restore)
end

--------------------------------------------------
-- หน้าหลัก : กระโดดไม่จำกัด
--  - กดปุ่มกระโดดกี่ครั้งก็ได้ แม้อยู่กลางอากาศ (ไม่ต้องลงพื้น)
--  - ใช้ JumpRequest (ปุ่มกระโดดบนจอ/Space) แล้วดันตัวขึ้นด้วยความสูงกระโดดปกติของตัวละคร
--  - ไม่แตะระบบกระโดดของเกม จึงใช้ร่วมกับ กระโดด2ครั้ง ได้
--------------------------------------------------
do
    local InfJumpBox = Tabs.Legit:AddLeftGroupbox("กระโดดไม่จำกัด")
    InfJumpBox:AddToggle("InfiniteJump", {
        Text = "กระโดดไม่จำกัด",
        Default = false,
        Tooltip = "กดปุ่มกระโดดซ้ำกลางอากาศได้เรื่อยๆ ไม่ต้องลงพื้น",
    })

    connect(UserInputService.JumpRequest, function()
        if not Toggles.InfiniteJump.Value then return end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not (hum and root) or hum.Health <= 0 or hum.Sit then return end

        pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)

        -- ดันขึ้นตรงๆ ด้วยความเร็วเท่ากระโดดปกติ (เผื่อเกมไม่ยอมให้กระโดดกลางอากาศ)
        local up
        if hum.UseJumpPower then
            up = hum.JumpPower
        else
            up = math.sqrt(2 * workspace.Gravity * hum.JumpHeight)
        end
        local v = root.AssemblyLinearVelocity
        if v.Y < up then
            root.AssemblyLinearVelocity = Vector3.new(v.X, up, v.Z)
        end
    end)
end

--------------------------------------------------
-- หน้าหลัก (คอลัมน์ขวา) : บิน
--  - ทิศบิน = ทิศที่กล้องหัน x ทิศที่ดันจอยเดิน (ดันหน้า = บินไปทางที่กล้องมอง รวมก้ม/เงย, ดันข้าง = เลื่อนข้าง)
--  - กดปุ่มกระโดดค้าง (หรือ Space) = พุ่งขึ้น / Ctrl ซ้าย = ลง / ปล่อยจอยแล้วลอยนิ่ง
--  - เลื่อนตัวด้วย CFrame ทุกเฟรม ตั้งความเร็วฟิสิกส์เป็น 0 ไม่ให้แรงโน้มถ่วงดึง
--  - เปิด PlatformStand ระหว่างบิน ปิดสวิตช์แล้วคืนให้เอง
--------------------------------------------------
do
    local FlyBox = Tabs.Legit:AddRightGroupbox("บิน")
    FlyBox:AddToggle("FlyMode", {
        Text = "บิน",
        Default = false,
        Tooltip = "บินไปตามทิศที่กล้องหันและจอยเดิน (ดันจอยไปข้างหน้าแล้วเงยกล้องขึ้น = บินขึ้น) กดปุ่มกระโดดค้างเพื่อพุ่งขึ้น",
    })
    -- ช่องพิมพ์ตัวเลขเอง (ไม่ใช้แถบเลื่อน) ช่วง 1-1000 มีผลทันทีที่พิมพ์
    FlyBox:AddInput("FlySpeedValue", {
        Default = "60",
        Numeric = true,
        Finished = false,
        Text = "ความเร็วบิน (พิมพ์ 1-1000)",
        Placeholder = "พิมพ์ตัวเลข 1-1000",
        Tooltip = "หน่วยเป็น studs ต่อวินาที เกิน 1000 จะถูกจำกัดที่ 1000 ถ้าบินเร็วแล้วโดนดึงกลับให้ลดลง",
    })

    local lastValid = 60
    local flyingHum

    local function flySpeedValue()
        local n = tonumber(Options.FlySpeedValue and Options.FlySpeedValue.Value)
        if n then lastValid = math.clamp(n, 1, 1000) end
        return lastValid
    end

    local function stopFlying()
        if flyingHum and flyingHum.Parent then
            flyingHum.PlatformStand = false
        end
        flyingHum = nil
    end

    connect(RunService.Heartbeat, function(dt)
        dt = math.min(dt, 0.1)

        local char = LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum  = char and char:FindFirstChildOfClass("Humanoid")

        local active = Toggles.FlyMode.Value
            and root and hum and hum.Health > 0
            and not LocalPlayer:GetAttribute("Downed")
            and not LocalPlayer:GetAttribute("IsTrapped")
            and not LocalPlayer:GetAttribute("HeldByPlayer")

        if not active then
            if flyingHum then stopFlying() end
            return
        end

        if flyingHum ~= hum then
            if flyingHum then stopFlying() end     -- ตัวละครใหม่ (รีสปอน)
            flyingHum = hum
        end
        hum.PlatformStand = true

        local cam = workspace.CurrentCamera
        local look = cam.CFrame.LookVector
        local right = cam.CFrame.RightVector
        local dir = Vector3.zero

        local md = hum.MoveDirection
        if md.Magnitude > 0.05 then
            local flatLook = Vector3.new(look.X, 0, look.Z)
            local flatRight = Vector3.new(right.X, 0, right.Z)
            if flatLook.Magnitude > 0.01 and flatRight.Magnitude > 0.01 then
                local fwd  = md:Dot(flatLook.Unit)
                local side = md:Dot(flatRight.Unit)
                dir = look * fwd + right * side
            end
        end

        if hum.Jump or UserInputService:IsKeyDown(Enum.KeyCode.Space) then
            dir += Vector3.new(0, 1, 0)
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
            dir -= Vector3.new(0, 1, 0)
        end

        if dir.Magnitude > 1 then dir = dir.Unit end

        local keepRot = root.CFrame - root.CFrame.Position
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        if dir.Magnitude > 0.01 then
            root.CFrame = CFrame.new(root.Position + dir * flySpeedValue() * dt) * keepRot
        end
    end)

    table.insert(cleanups, stopFlying)
end

--------------------------------------------------
-- มองบทบาทผู้เล่น (ฟังก์ชันของแท็บ ESP)
--------------------------------------------------
do
    local COLOR_SURVIVOR = Color3.fromRGB(0, 110, 255)
    local COLOR_KILLER   = Color3.fromRGB(255, 40, 40)
    local COLOR_DOWNED   = Color3.fromRGB(255, 220, 0)

    local folder
    local highlights = {}   -- [Player] = Highlight
    local acc = 0

    local function getFolder()
        if folder and folder.Parent then return folder end
        local f = Instance.new("Folder")
        f.Name = "DragonRoleESP"
        local ok = pcall(function()
            f.Parent = (gethui and gethui()) or game:GetService("CoreGui")
        end)
        if not ok or not f.Parent then
            f.Parent = LocalPlayer:WaitForChild("PlayerGui")
        end
        folder = f
        return f
    end

    local function dropOne(p)
        local h = highlights[p]
        highlights[p] = nil
        if h then pcall(function() h:Destroy() end) end
    end

    local function clearAll()
        for p in pairs(highlights) do dropOne(p) end
        if folder then
            pcall(function() folder:Destroy() end)
            folder = nil
        end
    end

    local function roleColor(p)
        local team = p:GetAttribute("TeamID") or (p.Team and p.Team.Name)
        if team == "Killer" then return COLOR_KILLER end
        if team == "Survivor" then
            if p:GetAttribute("Downed") then return COLOR_DOWNED end
            return COLOR_SURVIVOR
        end
        return nil   -- ล็อบบี้/ผู้ชม/อื่นๆ ไม่ไฮไลท์
    end

    connect(RunService.Heartbeat, function(dt)
        acc += dt
        if acc < 0.2 then return end
        acc = 0

        if not Toggles.RoleESP.Value then
            if next(highlights) or folder then clearAll() end
            return
        end

        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer then
                local char = p.Character
                local color = char and char.Parent and roleColor(p)
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if color and hum and hum.Health > 0 then
                    local h = highlights[p]
                    if not h or not h.Parent then
                        h = Instance.new("Highlight")
                        h.Name = "RoleESP"
                        h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                        h.FillTransparency = 0.5
                        h.OutlineTransparency = 0
                        h.Parent = getFolder()
                        highlights[p] = h
                    end
                    if h.Adornee ~= char then h.Adornee = char end
                    if h.FillColor ~= color then
                        h.FillColor = color
                        h.OutlineColor = color
                    end
                else
                    dropOne(p)
                end
            end
        end
        -- ผู้เล่นที่ออกจากเกมไปแล้ว
        for p in pairs(highlights) do
            if not p.Parent then dropOne(p) end
        end
    end)

    table.insert(cleanups, clearAll)
end

--------------------------------------------------
-- แตะ 3 นิ้ว 2 ครั้ง เพื่อเปิด/ปิดเมนู (มือถือ)
--   ต้องวาง 3 นิ้ว "พร้อมกัน" แล้วยกออกเร็ว ๆ ถึงจะนับ 1 ครั้ง
--   (กด 2 นิ้วค้างแล้วค่อยแตะนิ้วที่ 3 จะไม่นับ)
--------------------------------------------------
local REQUIRED_FINGERS = 3
local REQUIRED_TAPS    = 2
local SIMUL_WINDOW     = 0.2   -- 3 นิ้วต้องลงจอห่างกันไม่เกินกี่วินาที
local MAX_HOLD         = 0.5   -- แตะค้างได้นานสุดกี่วินาที (นานกว่านี้ไม่นับ)
local TAP_GAP          = 1.0   -- แตะครั้งที่ 2 ต้องตามมาภายในกี่วินาที

local touches = {}
local session = nil           -- ข้อมูลของการแตะรอบปัจจุบัน (ตั้งแต่นิ้วแรกลง ถึงนิ้วสุดท้ายยก)
local tapCount, lastTap = 0, 0

local function count()
    local n = 0
    for input in pairs(touches) do
        if input.UserInputState == Enum.UserInputState.End
            or input.UserInputState == Enum.UserInputState.Cancel then
            touches[input] = nil
        else
            n += 1
        end
    end
    return n
end

connect(UserInputService.InputBegan, function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch then return end
    local now = os.clock()

    -- นิ้วแรกที่ลงจอ = เริ่มรอบใหม่
    if count() == 0 or not session then
        session = { start = now, maxFingers = 0, valid = true }
    end
    touches[input] = true

    -- นิ้วที่ลงช้ากว่าช่วงเวลาที่กำหนด = ไม่ใช่การแตะพร้อมกัน -> รอบนี้ไม่นับ
    if now - session.start > SIMUL_WINDOW then
        session.valid = false
    end
    session.maxFingers = math.max(session.maxFingers, count())

    -- แตะครั้งที่ 2: สั่งเปิด/ปิดเมนูทันทีที่นิ้วที่ 3 แตะลงจอ (ไม่รอยกนิ้ว) ให้รู้สึกรวดเร็ว
    if tapCount == 1 and session.valid and session.maxFingers == REQUIRED_FINGERS
        and not session.fired and now - lastTap <= TAP_GAP then
        session.fired = true
        tapCount = 0
        Library:Toggle()
    end
end)

connect(UserInputService.InputEnded, function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch then return end
    touches[input] = nil
    if count() > 0 or not session then return end   -- รอให้ยกนิ้วออกครบทุกนิ้วก่อน

    local s = session
    session = nil
    local now = os.clock()

    if s.fired then return end   -- แตะครั้งที่ 2 ถูกใช้เปิด/ปิดเมนูไปแล้วตอนนิ้วลงจอ

    local ok = s.valid
        and s.maxFingers == REQUIRED_FINGERS          -- ต้อง 3 นิ้วพอดี
        and (now - s.start) <= MAX_HOLD               -- ต้องแตะแล้วยกเร็ว ๆ

    if not ok then
        tapCount = 0
        return
    end

    if now - lastTap > TAP_GAP then tapCount = 0 end
    lastTap = now
    tapCount += 1

    if tapCount >= REQUIRED_TAPS then
        tapCount = 0
        Library:Toggle()
    end
end)

--------------------------------------------------
-- เก็บกวาดตอนปิดสคริปต์
--------------------------------------------------
Library:OnUnload(function()
    for _, c in ipairs(connections) do c:Disconnect() end
    for _, f in ipairs(cleanups) do pcall(f) end
end)
