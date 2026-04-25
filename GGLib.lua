local InvokerLib = {}
InvokerLib.__index = InvokerLib

-- Services
local TweenService   = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService     = game:GetService("RunService")
local Players        = game:GetService("Players")
local HttpService    = game:GetService("HttpService")

local Player = Players.LocalPlayer
local Mouse  = Player:GetMouse()

-- ─────────────────────────────────────────────
--  Mobile detection helper
-- ─────────────────────────────────────────────
local IsMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- ─────────────────────────────────────────────
--  Theme
-- ─────────────────────────────────────────────
local Theme = {
    Background   = Color3.fromRGB(15, 15, 20),
    Sidebar      = Color3.fromRGB(20, 20, 28),
    Panel        = Color3.fromRGB(25, 25, 35),
    Element      = Color3.fromRGB(35, 35, 45),
    ElementHover = Color3.fromRGB(45, 45, 58),
    Accent       = Color3.fromRGB(180, 60, 60),
    AccentDark   = Color3.fromRGB(140, 45, 45),
    Text         = Color3.fromRGB(220, 220, 220),
    TextDark     = Color3.fromRGB(140, 140, 140),
    Divider      = Color3.fromRGB(50, 50, 60),
    Success      = Color3.fromRGB(80, 180, 80),
    Warning      = Color3.fromRGB(200, 150, 50),
    Border       = Color3.fromRGB(60, 60, 75)
}

-- ─────────────────────────────────────────────
--  Utility helpers
-- ─────────────────────────────────────────────
local function Create(instanceType, properties)
    local instance = Instance.new(instanceType)
    for prop, value in pairs(properties) do
        if prop ~= "Parent" then
            instance[prop] = value
        end
    end
    if properties.Parent then
        instance.Parent = properties.Parent
    end
    return instance
end

local function Tween(object, properties, duration, style, direction)
    local tween = TweenService:Create(
        object,
        TweenInfo.new(duration or 0.2, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
        properties
    )
    tween:Play()
    return tween
end

local function AddCorner(parent, radius)
    return Create("UICorner", {
        CornerRadius = UDim.new(0, radius or 6),
        Parent = parent
    })
end

local function AddStroke(parent, color, thickness)
    return Create("UIStroke", {
        Color      = color or Theme.Border,
        Thickness  = thickness or 1,
        Parent     = parent
    })
end

local function AddPadding(parent, top, bottom, left, right)
    -- Accepts a single number (uniform) or per-side values
    if type(top) == "number" and not bottom then
        bottom, left, right = top, top, top
    end
    return Create("UIPadding", {
        PaddingTop    = UDim.new(0, top    or 0),
        PaddingBottom = UDim.new(0, bottom or 0),
        PaddingLeft   = UDim.new(0, left   or 0),
        PaddingRight  = UDim.new(0, right  or 0),
        Parent        = parent
    })
end

-- ─────────────────────────────────────────────
--  Logo image loader (supports rbxassetid AND https:// URLs)
-- ─────────────────────────────────────────────
local function ResolveImage(imageLabel, src)
    if not src or src == "" then
        imageLabel.Image = ""
        return
    end

    -- Already a Roblox asset ID string
    if string.sub(src, 1, 13) == "rbxassetid://" then
        imageLabel.Image = src
        return
    end

    -- Numeric asset ID
    if tonumber(src) then
        imageLabel.Image = "rbxassetid://" .. src
        return
    end

    -- HTTP(S) URL – use ContentProvider queue trick
    -- Roblox allows http URLs directly on ImageLabels when set via script
    -- in some execution environments; we try it and fall back silently.
    if string.sub(src, 1, 4) == "http" then
        pcall(function()
            imageLabel.Image = src
        end)
        return
    end

    -- Fallback: treat as asset string
    imageLabel.Image = src
end

-- ─────────────────────────────────────────────
--  Dragging (unified desktop + touch)
-- ─────────────────────────────────────────────
local function MakeDraggable(frame, handle)
    handle = handle or frame

    local dragging   = false
    local dragStart  = nil
    local startPos   = nil
    local dragInput  = nil

    local function onInputBegan(input)
        local validTypes = {
            [Enum.UserInputType.MouseButton1] = true,
            [Enum.UserInputType.Touch]        = true,
        }
        if validTypes[input.UserInputType] then
            dragging  = true
            dragStart = input.Position
            startPos  = frame.Position

            -- Use Changed instead of a separate InputEnded to avoid leak
            local conn
            conn = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    conn:Disconnect()
                end
            end)
        end
    end

    local function onInputChanged(input)
        local validTypes = {
            [Enum.UserInputType.MouseMovement] = true,
            [Enum.UserInputType.Touch]         = true,
        }
        if validTypes[input.UserInputType] then
            dragInput = input
        end
    end

    handle.InputBegan:Connect(onInputBegan)
    handle.InputChanged:Connect(onInputChanged)

    -- Global move listener – only process when dragging
    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
end

-- ─────────────────────────────────────────────
--  Ripple
-- ─────────────────────────────────────────────
local function CreateRipple(parent)
    parent.ClipsDescendants = true

    parent.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            local x = input.Position.X - parent.AbsolutePosition.X
            local y = input.Position.Y - parent.AbsolutePosition.Y

            local ripple = Create("Frame", {
                Name                  = "Ripple",
                AnchorPoint           = Vector2.new(0.5, 0.5),
                BackgroundColor3      = Color3.fromRGB(255, 255, 255),
                BackgroundTransparency = 0.75,
                Position              = UDim2.new(0, x, 0, y),
                Size                  = UDim2.new(0, 0, 0, 0),
                ZIndex                = parent.ZIndex + 5,
                Parent                = parent
            })
            AddCorner(ripple, 999)

            local size = math.max(parent.AbsoluteSize.X, parent.AbsoluteSize.Y) * 2.2
            Tween(ripple, {Size = UDim2.new(0, size, 0, size), BackgroundTransparency = 1}, 0.5)
            task.delay(0.5, function()
                ripple:Destroy()
            end)
        end
    end)
end

-- ─────────────────────────────────────────────
--  Mobile sidebar overlay toggle helper
-- ─────────────────────────────────────────────
local function CreateMobileMenuButton(parent, callback)
    local Btn = Create("TextButton", {
        Name             = "MobileMenuBtn",
        BackgroundColor3 = Theme.Element,
        Position         = UDim2.new(0, 8, 0.5, 0),
        AnchorPoint      = Vector2.new(0, 0.5),
        Size             = UDim2.new(0, 30, 0, 30),
        Text             = "☰",
        Font             = Enum.Font.GothamBold,
        TextColor3       = Theme.Text,
        TextSize         = 16,
        Parent           = parent
    })
    AddCorner(Btn, 6)
    CreateRipple(Btn)
    Btn.MouseButton1Click:Connect(callback)
    return Btn
end

-- ═══════════════════════════════════════════════════════════════
--  CreateWindow
-- ═══════════════════════════════════════════════════════════════
function InvokerLib:CreateWindow(config)
    config = config or {}

    local windowTitle = config.Title     or "InvokerLib"
    local toggleKey   = config.ToggleKey or Enum.KeyCode.RightShift

    -- Logo: accepts rbxassetid://, numeric id, or https:// URL
    local windowIcon  = config.Icon      or "rbxassetid://7733960981"

    -- Responsive sizing
    local defaultSize
    if IsMobile then
        -- Slightly larger window that fills more of the screen on mobile
        local vp = workspace.CurrentCamera.ViewportSize
        defaultSize = UDim2.new(0, math.min(vp.X - 20, 680), 0, math.min(vp.Y - 60, 480))
    else
        defaultSize = UDim2.new(0, 750, 0, 500)
    end
    local windowSize = config.Size or defaultSize

    local Window = {}
    Window.Tabs       = {}
    Window.CurrentTab = nil

    -- Destroy existing instance
    if game.CoreGui:FindFirstChild("InvokerLib") then
        game.CoreGui:FindFirstChild("InvokerLib"):Destroy()
    end

    -- ScreenGui
    local ScreenGui = Create("ScreenGui", {
        Name             = "InvokerLib",
        ResetOnSpawn     = false,
        ZIndexBehavior   = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset   = true,   -- FIX: prevents top-bar offset on mobile
        Parent           = game.CoreGui
    })

    -- Main Frame
    local MainFrame = Create("Frame", {
        Name            = "MainFrame",
        AnchorPoint     = Vector2.new(0.5, 0.5),
        BackgroundColor3 = Theme.Background,
        Position        = UDim2.new(0.5, 0, 0.5, 0),
        Size            = UDim2.new(0, 0, 0, 0),  -- starts at 0 for intro anim
        ClipsDescendants = false,
        Parent          = ScreenGui
    })
    AddCorner(MainFrame, 8)
    AddStroke(MainFrame, Theme.Border, 1)

    -- Drop shadow
    local Shadow = Create("ImageLabel", {
        Name               = "Shadow",
        AnchorPoint        = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
        Position           = UDim2.new(0.5, 0, 0.5, 0),
        Size               = UDim2.new(1, 50, 1, 50),
        Image              = "rbxassetid://7912134082",
        ImageColor3        = Color3.fromRGB(0, 0, 0),
        ImageTransparency  = 0.45,
        ScaleType          = Enum.ScaleType.Slice,
        SliceCenter        = Rect.new(20, 20, 280, 280),
        ZIndex             = -1,
        Parent             = MainFrame
    })

    -- ─── Sidebar ──────────────────────────────────────────────
    local SIDEBAR_W   = IsMobile and 160 or 180
    local sidebarOpen = true   -- used on mobile to slide sidebar in/out

    local Sidebar = Create("Frame", {
        Name            = "Sidebar",
        BackgroundColor3 = Theme.Sidebar,
        Size            = UDim2.new(0, SIDEBAR_W, 1, 0),
        ClipsDescendants = true,
        ZIndex          = 2,
        Parent          = MainFrame
    })
    AddCorner(Sidebar, 8)

    -- Cover right-side rounded corners of sidebar
    local SidebarFix = Create("Frame", {
        Name            = "SidebarFix",
        BackgroundColor3 = Theme.Sidebar,
        Position        = UDim2.new(1, -8, 0, 0),
        Size            = UDim2.new(0, 8, 1, 0),
        BorderSizePixel = 0,
        ZIndex          = 2,
        Parent          = Sidebar
    })

    -- Logo section (also the drag handle)
    local LogoSection = Create("Frame", {
        Name               = "LogoSection",
        BackgroundTransparency = 1,
        Active             = true,
        Size               = UDim2.new(1, 0, 0, 58),
        ZIndex             = 3,
        Parent             = Sidebar
    })

    -- Logo image – loaded via ResolveImage below
    local LogoIcon = Create("ImageLabel", {
        Name               = "LogoIcon",
        BackgroundTransparency = 1,
        Position           = UDim2.new(0, 12, 0.5, 0),
        AnchorPoint        = Vector2.new(0, 0.5),
        Size               = UDim2.new(0, 28, 0, 28),
        ScaleType          = Enum.ScaleType.Fit,
        ImageColor3        = Theme.Accent,
        ZIndex             = 3,
        Parent             = LogoSection
    })
    ResolveImage(LogoIcon, windowIcon)

    local LogoText = Create("TextLabel", {
        Name               = "LogoText",
        BackgroundTransparency = 1,
        Position           = UDim2.new(0, 48, 0.5, 0),
        AnchorPoint        = Vector2.new(0, 0.5),
        Size               = UDim2.new(1, -60, 0, 20),
        Font               = Enum.Font.GothamBold,
        Text               = windowTitle,
        TextColor3         = Theme.Text,
        TextSize           = IsMobile and 13 or 15,
        TextXAlignment     = Enum.TextXAlignment.Left,
        ZIndex             = 3,
        Parent             = LogoSection
    })

    -- Tab scroll container
    local TabContainer = Create("ScrollingFrame", {
        Name                  = "TabContainer",
        BackgroundTransparency = 1,
        Position              = UDim2.new(0, 0, 0, 68),
        Size                  = UDim2.new(1, 0, 1, -120),
        ScrollBarThickness    = 2,
        ScrollBarImageColor3  = Theme.Accent,
        CanvasSize            = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize   = Enum.AutomaticSize.Y,
        ZIndex                = 3,
        Parent                = Sidebar
    })
    AddPadding(TabContainer, 8)

    Create("UIListLayout", {
        SortOrder  = Enum.SortOrder.LayoutOrder,
        Padding    = UDim.new(0, 4),
        Parent     = TabContainer
    })

    Create("TextLabel", {
        Name               = "CategoryLabel",
        BackgroundTransparency = 1,
        Size               = UDim2.new(1, -16, 0, 22),
        Font               = Enum.Font.GothamMedium,
        Text               = "📋 Navigation",
        TextColor3         = Theme.TextDark,
        TextSize           = 10,
        TextXAlignment     = Enum.TextXAlignment.Left,
        ZIndex             = 3,
        Parent             = TabContainer
    })

    -- Search bar
    local SearchFrame = Create("Frame", {
        Name            = "SearchFrame",
        BackgroundColor3 = Theme.Element,
        Position        = UDim2.new(0, 8, 1, -44),
        Size            = UDim2.new(1, -16, 0, 34),
        ZIndex          = 3,
        Parent          = Sidebar
    })
    AddCorner(SearchFrame, 6)

    Create("TextLabel", {
        BackgroundTransparency = 1,
        Position  = UDim2.new(0, 8, 0.5, 0),
        AnchorPoint = Vector2.new(0, 0.5),
        Size      = UDim2.new(0, 18, 0, 18),
        Font      = Enum.Font.GothamMedium,
        Text      = "🔍",
        TextColor3 = Theme.TextDark,
        TextSize  = 11,
        ZIndex    = 4,
        Parent    = SearchFrame
    })

    local SearchBox = Create("TextBox", {
        Name               = "SearchBox",
        BackgroundTransparency = 1,
        Position           = UDim2.new(0, 30, 0, 0),
        Size               = UDim2.new(1, -38, 1, 0),
        Font               = Enum.Font.Gotham,
        PlaceholderText    = "Search tabs…",
        PlaceholderColor3  = Theme.TextDark,
        Text               = "",
        TextColor3         = Theme.Text,
        TextSize           = 12,
        TextXAlignment     = Enum.TextXAlignment.Left,
        ClearTextOnFocus   = false,
        ZIndex             = 4,
        Parent             = SearchFrame
    })

    -- Live tab search filter
    SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
        local query = string.lower(SearchBox.Text)
        for _, tab in ipairs(Window.Tabs) do
            tab.Button.Visible = query == "" or string.find(string.lower(tab.Button.Name), query, 1, true) ~= nil
        end
    end)

    -- ─── Content Area ─────────────────────────────────────────
    local CONTENT_X = SIDEBAR_W + 5

    local ContentArea = Create("Frame", {
        Name            = "ContentArea",
        BackgroundColor3 = Theme.Panel,
        Position        = UDim2.new(0, CONTENT_X, 0, 5),
        Size            = UDim2.new(1, -(CONTENT_X + 5), 1, -10),
        Parent          = MainFrame
    })
    AddCorner(ContentArea, 6)

    -- Header
    local Header = Create("Frame", {
        Name               = "Header",
        BackgroundTransparency = 1,
        Size               = UDim2.new(1, 0, 0, 50),
        Parent             = ContentArea
    })

    local Breadcrumb = Create("TextLabel", {
        Name               = "Breadcrumb",
        BackgroundTransparency = 1,
        Position           = UDim2.new(0, 15, 0.5, 0),
        AnchorPoint        = Vector2.new(0, 0.5),
        Size               = UDim2.new(0.45, 0, 0, 20),
        Font               = Enum.Font.Gotham,
        Text               = "Home",
        TextColor3         = Theme.TextDark,
        TextSize           = 11,
        TextXAlignment     = Enum.TextXAlignment.Left,
        RichText           = true,
        Parent             = Header
    })

    -- Close button
    local CloseButton = Create("TextButton", {
        Name            = "CloseButton",
        BackgroundColor3 = Theme.Accent,
        Position        = UDim2.new(1, -38, 0.5, 0),
        AnchorPoint     = Vector2.new(0, 0.5),
        Size            = UDim2.new(0, 26, 0, 26),
        Font            = Enum.Font.GothamBold,
        Text            = "×",
        TextColor3      = Theme.Text,
        TextSize        = 18,
        Parent          = Header
    })
    AddCorner(CloseButton, 6)
    CreateRipple(CloseButton)

    CloseButton.MouseButton1Click:Connect(function()
        Tween(MainFrame, {Size = UDim2.new(0, 0, 0, 0)}, 0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In)
        task.wait(0.33)
        ScreenGui:Destroy()
    end)

    -- Minimize button
    local MinButton = Create("TextButton", {
        Name            = "MinButton",
        BackgroundColor3 = Theme.Element,
        Position        = UDim2.new(1, -70, 0.5, 0),
        AnchorPoint     = Vector2.new(0, 0.5),
        Size            = UDim2.new(0, 26, 0, 26),
        Font            = Enum.Font.GothamBold,
        Text            = "−",
        TextColor3      = Theme.Text,
        TextSize        = 18,
        Parent          = Header
    })
    AddCorner(MinButton, 6)
    CreateRipple(MinButton)

    local minimized = false
    MinButton.MouseButton1Click:Connect(function()
        minimized = not minimized
        if minimized then
            Tween(MainFrame, {Size = UDim2.new(0, SIDEBAR_W, 0, 58)}, 0.35, Enum.EasingStyle.Quint)
        else
            Tween(MainFrame, {Size = windowSize}, 0.35, Enum.EasingStyle.Back)
        end
    end)

    -- Mobile menu toggle (hamburger) – only shown on touch devices
    if IsMobile then
        local mobileBtn = CreateMobileMenuButton(Header, function()
            sidebarOpen = not sidebarOpen
            if sidebarOpen then
                Tween(Sidebar, {Size = UDim2.new(0, SIDEBAR_W, 1, 0)}, 0.25, Enum.EasingStyle.Quint)
                Tween(ContentArea, {
                    Position = UDim2.new(0, CONTENT_X, 0, 5),
                    Size     = UDim2.new(1, -(CONTENT_X + 5), 1, -10)
                }, 0.25, Enum.EasingStyle.Quint)
            else
                Tween(Sidebar, {Size = UDim2.new(0, 0, 1, 0)}, 0.25, Enum.EasingStyle.Quint)
                Tween(ContentArea, {
                    Position = UDim2.new(0, 5, 0, 5),
                    Size     = UDim2.new(1, -10, 1, -10)
                }, 0.25, Enum.EasingStyle.Quint)
            end
        end)
    end

    -- Divider
    Create("Frame", {
        Name            = "Divider",
        BackgroundColor3 = Theme.Divider,
        Position        = UDim2.new(0, 10, 0, 50),
        Size            = UDim2.new(1, -20, 0, 1),
        BorderSizePixel = 0,
        Parent          = ContentArea
    })

    -- Pages container
    local PagesContainer = Create("Frame", {
        Name               = "PagesContainer",
        BackgroundTransparency = 1,
        Position           = UDim2.new(0, 0, 0, 55),
        Size               = UDim2.new(1, 0, 1, -55),
        ClipsDescendants   = true,
        Parent             = ContentArea
    })

    -- Draggable via logo section
    MakeDraggable(MainFrame, LogoSection)

    -- ── Intro animation ──────────────────────────────────────
    Tween(MainFrame, {Size = windowSize}, 0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

    -- ─────────────────────────────────────────────────────────
    --  Tab transition helper (slide + fade)
    -- ─────────────────────────────────────────────────────────
    local function AnimatePageIn(page)
        page.Position = UDim2.new(0.04, 0, 0, 0)
        page.BackgroundTransparency = 1
        page.Visible = true
        Tween(page, {Position = UDim2.new(0, 0, 0, 0)}, 0.22, Enum.EasingStyle.Quint)
    end

    -- ═══════════════════════════════════════════════════════════
    --  CreateTab
    -- ═══════════════════════════════════════════════════════════
    function Window:CreateTab(config)
        config = config or {}
        local tabName = config.Name or "Tab"
        local tabIcon = config.Icon or "⚙️"

        local Tab = {}
        Tab.SubTabs       = {}
        Tab.CurrentSubTab = nil

        -- Sidebar button
        local TabButton = Create("TextButton", {
            Name                  = tabName,
            BackgroundColor3      = Theme.Element,
            BackgroundTransparency = 1,
            Size                  = UDim2.new(1, -16, 0, 34),
            Font                  = Enum.Font.Gotham,
            Text                  = "",
            ZIndex                = 3,
            Parent                = TabContainer
        })
        AddCorner(TabButton, 6)

        local TabIcon = Create("TextLabel", {
            Name               = "Icon",
            BackgroundTransparency = 1,
            Position           = UDim2.new(0, 10, 0.5, 0),
            AnchorPoint        = Vector2.new(0, 0.5),
            Size               = UDim2.new(0, 20, 0, 20),
            Font               = Enum.Font.Gotham,
            Text               = tabIcon,
            TextColor3         = Theme.TextDark,
            TextSize           = 13,
            ZIndex             = 4,
            Parent             = TabButton
        })

        local TabLabel = Create("TextLabel", {
            Name               = "Label",
            BackgroundTransparency = 1,
            Position           = UDim2.new(0, 35, 0.5, 0),
            AnchorPoint        = Vector2.new(0, 0.5),
            Size               = UDim2.new(1, -47, 0, 20),
            Font               = Enum.Font.Gotham,
            Text               = tabName,
            TextColor3         = Theme.TextDark,
            TextSize           = 12,
            TextXAlignment     = Enum.TextXAlignment.Left,
            ZIndex             = 4,
            Parent             = TabButton
        })

        local TabIndicator = Create("Frame", {
            Name            = "Indicator",
            BackgroundColor3 = Theme.Accent,
            Position        = UDim2.new(0, 3, 0.5, 0),
            AnchorPoint     = Vector2.new(0, 0.5),
            Size            = UDim2.new(0, 3, 0, 0),
            ZIndex          = 4,
            Parent          = TabButton
        })
        AddCorner(TabIndicator, 2)

        -- Page
        local TabPage = Create("ScrollingFrame", {
            Name                 = tabName .. "Page",
            BackgroundTransparency = 1,
            Size                 = UDim2.new(1, 0, 1, 0),
            Visible              = false,
            ScrollBarThickness   = 3,
            ScrollBarImageColor3 = Theme.Accent,
            CanvasSize           = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize  = Enum.AutomaticSize.Y,
            Parent               = PagesContainer
        })
        AddPadding(TabPage, 12)

        Create("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding   = UDim.new(0, 8),
            Parent    = TabPage
        })

        -- Select / deselect
        local function SelectTab()
            for _, t in ipairs(Window.Tabs) do
                Tween(t.Button, {BackgroundTransparency = 1}, 0.15)
                Tween(t.Indicator, {Size = UDim2.new(0, 3, 0, 0)}, 0.15)
                t.Label.TextColor3 = Theme.TextDark
                t.Icon.TextColor3  = Theme.TextDark
                t.Page.Visible     = false
            end

            Tween(TabButton, {BackgroundTransparency = 0}, 0.15)
            Tween(TabIndicator, {Size = UDim2.new(0, 3, 0.6, 0)}, 0.2)
            TabLabel.TextColor3 = Theme.Text
            TabIcon.TextColor3  = Theme.Accent
            AnimatePageIn(TabPage)
            Window.CurrentTab = Tab

            Breadcrumb.Text = string.format('<font color="rgb(180,60,60)">%s</font>', tabName)

            -- On mobile, auto-close sidebar after picking a tab
            if IsMobile and sidebarOpen then
                sidebarOpen = false
                Tween(Sidebar, {Size = UDim2.new(0, 0, 1, 0)}, 0.22, Enum.EasingStyle.Quint)
                Tween(ContentArea, {
                    Position = UDim2.new(0, 5, 0, 5),
                    Size     = UDim2.new(1, -10, 1, -10)
                }, 0.22, Enum.EasingStyle.Quint)
            end
        end

        TabButton.MouseButton1Click:Connect(SelectTab)

        TabButton.MouseEnter:Connect(function()
            if Window.CurrentTab ~= Tab then
                Tween(TabButton, {BackgroundTransparency = 0.55}, 0.1)
            end
        end)
        TabButton.MouseLeave:Connect(function()
            if Window.CurrentTab ~= Tab then
                Tween(TabButton, {BackgroundTransparency = 1}, 0.1)
            end
        end)

        Tab.Button    = TabButton
        Tab.Label     = TabLabel
        Tab.Icon      = TabIcon
        Tab.Indicator = TabIndicator
        Tab.Page      = TabPage

        table.insert(Window.Tabs, Tab)

        if #Window.Tabs == 1 then
            SelectTab()
        end

        -- ═══════════════════════════════════════════════════════
        --  CreateSection
        -- ═══════════════════════════════════════════════════════
        function Tab:CreateSection(name)
            local Section = {}

            local SectionFrame = Create("Frame", {
                Name            = name or "Section",
                BackgroundColor3 = Theme.Element,
                Size            = UDim2.new(1, 0, 0, 0),
                AutomaticSize   = Enum.AutomaticSize.Y,
                Parent          = TabPage
            })
            AddCorner(SectionFrame, 8)
            AddStroke(SectionFrame, Theme.Border, 1)

            local SectionHeader = Create("Frame", {
                Name               = "Header",
                BackgroundTransparency = 1,
                Size               = UDim2.new(1, 0, 0, 34),
                Parent             = SectionFrame
            })

            Create("TextLabel", {
                Name               = "Title",
                BackgroundTransparency = 1,
                Position           = UDim2.new(0, 12, 0.5, 0),
                AnchorPoint        = Vector2.new(0, 0.5),
                Size               = UDim2.new(1, -24, 0, 20),
                Font               = Enum.Font.GothamBold,
                Text               = name or "Section",
                TextColor3         = Theme.Text,
                TextSize           = 12,
                TextXAlignment     = Enum.TextXAlignment.Left,
                Parent             = SectionHeader
            })

            local SectionContent = Create("Frame", {
                Name            = "Content",
                BackgroundTransparency = 1,
                Position        = UDim2.new(0, 0, 0, 34),
                Size            = UDim2.new(1, 0, 0, 0),
                AutomaticSize   = Enum.AutomaticSize.Y,
                Parent          = SectionFrame
            })
            AddPadding(SectionContent, 8)

            Create("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding   = UDim.new(0, 6),
                Parent    = SectionContent
            })

            Section.Frame   = SectionFrame
            Section.Content = SectionContent

            -- ─── Toggle ────────────────────────────────────────
            function Section:CreateToggle(config)
                config = config or {}
                local toggleName = config.Name     or "Toggle"
                local default    = config.Default  or false
                local callback   = config.Callback or function() end

                local Toggle = {}
                Toggle.Value = default

                local ToggleFrame = Create("Frame", {
                    Name            = toggleName,
                    BackgroundColor3 = Theme.ElementHover,
                    Size            = UDim2.new(1, 0, 0, 36),
                    Parent          = SectionContent
                })
                AddCorner(ToggleFrame, 6)

                Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position  = UDim2.new(0, 10, 0.5, 0),
                    AnchorPoint = Vector2.new(0, 0.5),
                    Size      = UDim2.new(1, -60, 0, 20),
                    Font      = Enum.Font.Gotham,
                    Text      = toggleName,
                    TextColor3 = Theme.Text,
                    TextSize  = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent    = ToggleFrame
                })

                local ToggleButton = Create("Frame", {
                    BackgroundColor3 = Theme.Background,
                    Position        = UDim2.new(1, -47, 0.5, 0),
                    AnchorPoint     = Vector2.new(0, 0.5),
                    Size            = UDim2.new(0, 38, 0, 20),
                    Parent          = ToggleFrame
                })
                AddCorner(ToggleButton, 10)
                AddStroke(ToggleButton, Theme.Border, 1)

                local ToggleCircle = Create("Frame", {
                    BackgroundColor3 = Theme.TextDark,
                    Position        = UDim2.new(0, 3, 0.5, 0),
                    AnchorPoint     = Vector2.new(0, 0.5),
                    Size            = UDim2.new(0, 14, 0, 14),
                    Parent          = ToggleButton
                })
                AddCorner(ToggleCircle, 7)

                local function UpdateToggle(silent)
                    if Toggle.Value then
                        Tween(ToggleCircle, {Position = UDim2.new(1, -17, 0.5, 0), BackgroundColor3 = Theme.Accent}, 0.2)
                        Tween(ToggleButton, {BackgroundColor3 = Theme.AccentDark}, 0.2)
                    else
                        Tween(ToggleCircle, {Position = UDim2.new(0, 3, 0.5, 0), BackgroundColor3 = Theme.TextDark}, 0.2)
                        Tween(ToggleButton, {BackgroundColor3 = Theme.Background}, 0.2)
                    end
                    if not silent then callback(Toggle.Value) end
                end

                -- Full-row click detector so the whole row is tappable on mobile
                local Click = Create("TextButton", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 1, 0),
                    Text = "",
                    Parent = ToggleFrame
                })
                Click.MouseButton1Click:Connect(function()
                    Toggle.Value = not Toggle.Value
                    UpdateToggle()
                end)

                if default then UpdateToggle(true) end

                function Toggle:Set(value)
                    Toggle.Value = value
                    UpdateToggle()
                end

                return Toggle
            end

            -- ─── Button ────────────────────────────────────────
            function Section:CreateButton(config)
                config = config or {}
                local buttonName = config.Name     or "Button"
                local callback   = config.Callback or function() end

                local ButtonFrame = Create("TextButton", {
                    Name            = buttonName,
                    BackgroundColor3 = Theme.Accent,
                    Size            = UDim2.new(1, 0, 0, 36),
                    Font            = Enum.Font.GothamMedium,
                    Text            = buttonName,
                    TextColor3      = Theme.Text,
                    TextSize        = 12,
                    Parent          = SectionContent
                })
                AddCorner(ButtonFrame, 6)
                CreateRipple(ButtonFrame)

                ButtonFrame.MouseEnter:Connect(function()
                    Tween(ButtonFrame, {BackgroundColor3 = Theme.AccentDark}, 0.15)
                end)
                ButtonFrame.MouseLeave:Connect(function()
                    Tween(ButtonFrame, {BackgroundColor3 = Theme.Accent}, 0.15)
                end)
                ButtonFrame.MouseButton1Click:Connect(callback)

                local Button = {}
                function Button:SetText(text)
                    ButtonFrame.Text = text
                end

                return Button
            end

            -- ─── Slider ────────────────────────────────────────
            function Section:CreateSlider(config)
                config = config or {}
                local sliderName = config.Name     or "Slider"
                local min        = config.Min      or 0
                local max        = config.Max      or 100
                local default    = math.clamp(config.Default or min, min, max)
                local suffix     = config.Suffix   or ""
                local callback   = config.Callback or function() end

                local Slider = {}
                Slider.Value = default

                local SliderFrame = Create("Frame", {
                    Name            = sliderName,
                    BackgroundColor3 = Theme.ElementHover,
                    Size            = UDim2.new(1, 0, 0, 52),
                    Parent          = SectionContent
                })
                AddCorner(SliderFrame, 6)

                Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position  = UDim2.new(0, 10, 0, 6),
                    Size      = UDim2.new(0.55, -10, 0, 18),
                    Font      = Enum.Font.Gotham,
                    Text      = sliderName,
                    TextColor3 = Theme.Text,
                    TextSize  = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent    = SliderFrame
                })

                local SliderValueLabel = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position  = UDim2.new(0.55, 0, 0, 6),
                    Size      = UDim2.new(0.45, -10, 0, 18),
                    Font      = Enum.Font.GothamBold,
                    Text      = tostring(default) .. suffix,
                    TextColor3 = Theme.Accent,
                    TextSize  = 12,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    Parent    = SliderFrame
                })

                local SliderBar = Create("Frame", {
                    BackgroundColor3 = Theme.Background,
                    Position        = UDim2.new(0, 10, 0, 32),
                    Size            = UDim2.new(1, -20, 0, 8),
                    Parent          = SliderFrame
                })
                AddCorner(SliderBar, 4)

                local SliderFill = Create("Frame", {
                    BackgroundColor3 = Theme.Accent,
                    Size            = UDim2.new((default - min) / (max - min), 0, 1, 0),
                    Parent          = SliderBar
                })
                AddCorner(SliderFill, 4)

                local SliderDot = Create("Frame", {
                    BackgroundColor3 = Theme.Text,
                    Position        = UDim2.new(1, 0, 0.5, 0),
                    AnchorPoint     = Vector2.new(0.5, 0.5),
                    Size            = UDim2.new(0, 14, 0, 14),
                    Parent          = SliderFill
                })
                AddCorner(SliderDot, 7)

                local sliderDragging = false

                local function UpdateSlider(inputPos)
                    local rel = math.clamp(
                        (inputPos.X - SliderBar.AbsolutePosition.X) / SliderBar.AbsoluteSize.X, 0, 1
                    )
                    -- FIX: round to integer only when step is 1, support floats if needed
                    Slider.Value = math.floor(min + (max - min) * rel + 0.5)
                    SliderValueLabel.Text = tostring(Slider.Value) .. suffix
                    Tween(SliderFill, {Size = UDim2.new(rel, 0, 1, 0)}, 0.05)
                    callback(Slider.Value)
                end

                -- Touch & mouse support
                SliderBar.InputBegan:Connect(function(input)
                    if input.UserInputType == Enum.UserInputType.MouseButton1
                    or input.UserInputType == Enum.UserInputType.Touch then
                        sliderDragging = true
                        UpdateSlider(input.Position)
                    end
                end)

                -- FIX: use a scoped connection instead of a global one so multiple sliders work independently
                local moveConn = UserInputService.InputChanged:Connect(function(input)
                    if sliderDragging then
                        if input.UserInputType == Enum.UserInputType.MouseMovement
                        or input.UserInputType == Enum.UserInputType.Touch then
                            UpdateSlider(input.Position)
                        end
                    end
                end)

                UserInputService.InputEnded:Connect(function(input)
                    if input.UserInputType == Enum.UserInputType.MouseButton1
                    or input.UserInputType == Enum.UserInputType.Touch then
                        sliderDragging = false
                    end
                end)

                function Slider:Set(value)
                    Slider.Value = math.clamp(value, min, max)
                    local rel = (Slider.Value - min) / (max - min)
                    SliderValueLabel.Text = tostring(Slider.Value) .. suffix
                    Tween(SliderFill, {Size = UDim2.new(rel, 0, 1, 0)}, 0.2)
                    callback(Slider.Value)
                end

                return Slider
            end

            -- ─── Dropdown ──────────────────────────────────────
            function Section:CreateDropdown(config)
                config = config or {}
                local dropdownName = config.Name     or "Dropdown"
                local options      = config.Options  or {"Option 1", "Option 2"}
                local default      = config.Default  or options[1]
                local callback     = config.Callback or function() end

                local Dropdown = {}
                Dropdown.Value = default
                Dropdown.Open  = false

                local DropdownFrame = Create("Frame", {
                    Name             = dropdownName,
                    BackgroundColor3 = Theme.ElementHover,
                    Size             = UDim2.new(1, 0, 0, 36),
                    ClipsDescendants = true,
                    Parent           = SectionContent
                })
                AddCorner(DropdownFrame, 6)

                Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position  = UDim2.new(0, 10, 0, 0),
                    Size      = UDim2.new(0.5, -10, 0, 36),
                    Font      = Enum.Font.Gotham,
                    Text      = dropdownName,
                    TextColor3 = Theme.Text,
                    TextSize  = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent    = DropdownFrame
                })

                local DropdownSelected = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position  = UDim2.new(0.5, 0, 0, 0),
                    Size      = UDim2.new(0.5, -28, 0, 36),
                    Font      = Enum.Font.GothamMedium,
                    Text      = default,
                    TextColor3 = Theme.Accent,
                    TextSize  = 12,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    Parent    = DropdownFrame
                })

                local DropdownArrow = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position  = UDim2.new(1, -22, 0, 0),
                    Size      = UDim2.new(0, 18, 0, 36),
                    Font      = Enum.Font.GothamBold,
                    Text      = "▼",
                    TextColor3 = Theme.TextDark,
                    TextSize  = 9,
                    Parent    = DropdownFrame
                })

                local OptionsFrame = Create("Frame", {
                    BackgroundTransparency = 1,
                    Position  = UDim2.new(0, 5, 0, 41),
                    Size      = UDim2.new(1, -10, 0, #options * 30),
                    Parent    = DropdownFrame
                })

                Create("UIListLayout", {
                    Padding = UDim.new(0, 2),
                    Parent  = OptionsFrame
                })

                for _, option in ipairs(options) do
                    local OptBtn = Create("TextButton", {
                        Name            = option,
                        BackgroundColor3 = Theme.Background,
                        Size            = UDim2.new(1, 0, 0, 28),
                        Font            = Enum.Font.Gotham,
                        Text            = option,
                        TextColor3      = Theme.Text,
                        TextSize        = 11,
                        Parent          = OptionsFrame
                    })
                    AddCorner(OptBtn, 4)

                    OptBtn.MouseEnter:Connect(function()
                        Tween(OptBtn, {BackgroundColor3 = Theme.Accent}, 0.1)
                    end)
                    OptBtn.MouseLeave:Connect(function()
                        Tween(OptBtn, {BackgroundColor3 = Theme.Background}, 0.1)
                    end)
                    OptBtn.MouseButton1Click:Connect(function()
                        Dropdown.Value = option
                        DropdownSelected.Text = option
                        Dropdown.Open = false
                        Tween(DropdownFrame, {Size = UDim2.new(1, 0, 0, 36)}, 0.2)
                        Tween(DropdownArrow, {Rotation = 0}, 0.2)
                        callback(option)
                    end)
                end

                -- FIX: click detector sits only over the header row, not the options
                local HeaderClick = Create("TextButton", {
                    BackgroundTransparency = 1,
                    Size   = UDim2.new(1, 0, 0, 36),
                    Text   = "",
                    ZIndex = 2,
                    Parent = DropdownFrame
                })
                HeaderClick.MouseButton1Click:Connect(function()
                    Dropdown.Open = not Dropdown.Open
                    local targetH = Dropdown.Open and (46 + #options * 30) or 36
                    Tween(DropdownFrame, {Size = UDim2.new(1, 0, 0, targetH)}, 0.2)
                    Tween(DropdownArrow, {Rotation = Dropdown.Open and 180 or 0}, 0.2)
                end)

                function Dropdown:Set(value)
                    if table.find(options, value) then
                        Dropdown.Value = value
                        DropdownSelected.Text = value
                        callback(value)
                    end
                end

                function Dropdown:Refresh(newOptions, newDefault)
                    -- Rebuild options list dynamically
                    for _, child in ipairs(OptionsFrame:GetChildren()) do
                        if child:IsA("TextButton") then child:Destroy() end
                    end
                    options = newOptions
                    for _, option in ipairs(options) do
                        local OptBtn = Create("TextButton", {
                            Name            = option,
                            BackgroundColor3 = Theme.Background,
                            Size            = UDim2.new(1, 0, 0, 28),
                            Font            = Enum.Font.Gotham,
                            Text            = option,
                            TextColor3      = Theme.Text,
                            TextSize        = 11,
                            Parent          = OptionsFrame
                        })
                        AddCorner(OptBtn, 4)
                        OptBtn.MouseEnter:Connect(function() Tween(OptBtn, {BackgroundColor3 = Theme.Accent}, 0.1) end)
                        OptBtn.MouseLeave:Connect(function() Tween(OptBtn, {BackgroundColor3 = Theme.Background}, 0.1) end)
                        OptBtn.MouseButton1Click:Connect(function()
                            Dropdown.Value = option
                            DropdownSelected.Text = option
                            Dropdown.Open = false
                            Tween(DropdownFrame, {Size = UDim2.new(1, 0, 0, 36)}, 0.2)
                            Tween(DropdownArrow, {Rotation = 0}, 0.2)
                            callback(option)
                        end)
                    end
                    OptionsFrame.Size = UDim2.new(1, -10, 0, #options * 30)
                    if newDefault then Dropdown:Set(newDefault) end
                end

                return Dropdown
            end

            -- ─── Keybind ───────────────────────────────────────
            function Section:CreateKeybind(config)
                config = config or {}
                local keybindName = config.Name     or "Keybind"
                local default     = config.Default  or Enum.KeyCode.E
                local callback    = config.Callback or function() end

                local Keybind = {}
                Keybind.Value     = default
                Keybind.Listening = false

                local KBFrame = Create("Frame", {
                    Name            = keybindName,
                    BackgroundColor3 = Theme.ElementHover,
                    Size            = UDim2.new(1, 0, 0, 36),
                    Parent          = SectionContent
                })
                AddCorner(KBFrame, 6)

                Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position  = UDim2.new(0, 10, 0.5, 0),
                    AnchorPoint = Vector2.new(0, 0.5),
                    Size      = UDim2.new(0.6, -10, 0, 20),
                    Font      = Enum.Font.Gotham,
                    Text      = keybindName,
                    TextColor3 = Theme.Text,
                    TextSize  = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent    = KBFrame
                })

                local KBButton = Create("TextButton", {
                    BackgroundColor3 = Theme.Background,
                    Position        = UDim2.new(1, -68, 0.5, 0),
                    AnchorPoint     = Vector2.new(0, 0.5),
                    Size            = UDim2.new(0, 60, 0, 24),
                    Font            = Enum.Font.GothamMedium,
                    Text            = default.Name,
                    TextColor3      = Theme.Accent,
                    TextSize        = 11,
                    Parent          = KBFrame
                })
                AddCorner(KBButton, 4)

                KBButton.MouseButton1Click:Connect(function()
                    Keybind.Listening = true
                    KBButton.Text = "…"
                    KBButton.TextColor3 = Theme.Warning
                end)

                -- FIX: guard so triggering while listening doesn't fire the callback
                UserInputService.InputBegan:Connect(function(input, gameProcessed)
                    if Keybind.Listening and input.UserInputType == Enum.UserInputType.Keyboard then
                        Keybind.Value = input.KeyCode
                        KBButton.Text = input.KeyCode.Name
                        KBButton.TextColor3 = Theme.Accent
                        Keybind.Listening = false
                    elseif not gameProcessed and not Keybind.Listening
                        and input.KeyCode == Keybind.Value then
                        callback()
                    end
                end)

                function Keybind:Set(key)
                    Keybind.Value = key
                    KBButton.Text = key.Name
                end

                return Keybind
            end

            -- ─── Textbox ───────────────────────────────────────
            function Section:CreateTextbox(config)
                config = config or {}
                local textboxName = config.Name        or "Textbox"
                local placeholder = config.Placeholder or "Enter text…"
                local callback    = config.Callback    or function() end

                local Textbox = {}
                Textbox.Value = ""

                local TBFrame = Create("Frame", {
                    Name            = textboxName,
                    BackgroundColor3 = Theme.ElementHover,
                    Size            = UDim2.new(1, 0, 0, 36),
                    Parent          = SectionContent
                })
                AddCorner(TBFrame, 6)

                Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position  = UDim2.new(0, 10, 0.5, 0),
                    AnchorPoint = Vector2.new(0, 0.5),
                    Size      = UDim2.new(0.38, -10, 0, 20),
                    Font      = Enum.Font.Gotham,
                    Text      = textboxName,
                    TextColor3 = Theme.Text,
                    TextSize  = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent    = TBFrame
                })

                local TBInput = Create("TextBox", {
                    BackgroundColor3 = Theme.Background,
                    Position        = UDim2.new(0.38, 6, 0.5, 0),
                    AnchorPoint     = Vector2.new(0, 0.5),
                    Size            = UDim2.new(0.62, -16, 0, 24),
                    Font            = Enum.Font.Gotham,
                    PlaceholderText  = placeholder,
                    PlaceholderColor3 = Theme.TextDark,
                    Text            = "",
                    TextColor3      = Theme.Text,
                    TextSize        = 11,
                    ClearTextOnFocus = false,
                    Parent          = TBFrame
                })
                AddCorner(TBInput, 4)
                AddPadding(TBInput, 0, 0, 6, 6)

                TBInput.FocusLost:Connect(function(enterPressed)
                    Textbox.Value = TBInput.Text
                    callback(TBInput.Text, enterPressed)
                end)

                function Textbox:Set(value)
                    Textbox.Value = value
                    TBInput.Text  = value
                end

                return Textbox
            end

            -- ─── Label ─────────────────────────────────────────
            function Section:CreateLabel(text)
                local LabelFrame = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size      = UDim2.new(1, 0, 0, 22),
                    Font      = Enum.Font.Gotham,
                    Text      = text or "Label",
                    TextColor3 = Theme.TextDark,
                    TextSize  = 11,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    RichText  = true,
                    Parent    = SectionContent
                })
                local Label = {}
                function Label:Set(newText)
                    LabelFrame.Text = newText
                end
                return Label
            end

            -- ─── Paragraph ────────────────────────────────────
            function Section:CreateParagraph(config)
                config = config or {}
                local title   = config.Title   or "Title"
                local content = config.Content or "Content"

                local PFrm = Create("Frame", {
                    BackgroundColor3 = Theme.Background,
                    Size            = UDim2.new(1, 0, 0, 0),
                    AutomaticSize   = Enum.AutomaticSize.Y,
                    Parent          = SectionContent
                })
                AddCorner(PFrm, 6)
                AddPadding(PFrm, 10)

                Create("UIListLayout", {
                    Padding = UDim.new(0, 5),
                    Parent  = PFrm
                })

                local PTitle = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size      = UDim2.new(1, 0, 0, 18),
                    Font      = Enum.Font.GothamBold,
                    Text      = title,
                    TextColor3 = Theme.Accent,
                    TextSize  = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent    = PFrm
                })

                local PContent = Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size          = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Font          = Enum.Font.Gotham,
                    Text          = content,
                    TextColor3    = Theme.Text,
                    TextSize      = 11,
                    TextWrapped   = true,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent        = PFrm
                })

                local Paragraph = {}
                function Paragraph:Set(cfg)
                    PTitle.Text   = cfg.Title   or PTitle.Text
                    PContent.Text = cfg.Content or PContent.Text
                end
                return Paragraph
            end

            -- ─── Image Element (new) ──────────────────────────
            -- Accepts rbxassetid://, numeric id, or https:// URL
            function Section:CreateImage(config)
                config = config or {}
                local src    = config.Source or ""
                local height = config.Height or 80
                local label  = config.Label  or ""

                local ImgFrm = Create("Frame", {
                    BackgroundColor3 = Theme.Background,
                    Size            = UDim2.new(1, 0, 0, height + (label ~= "" and 22 or 0)),
                    Parent          = SectionContent
                })
                AddCorner(ImgFrm, 6)

                local Img = Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    Position  = UDim2.new(0, 0, 0, 0),
                    Size      = UDim2.new(1, 0, 0, height),
                    ScaleType = Enum.ScaleType.Fit,
                    Parent    = ImgFrm
                })
                ResolveImage(Img, src)

                if label ~= "" then
                    Create("TextLabel", {
                        BackgroundTransparency = 1,
                        Position  = UDim2.new(0, 8, 0, height),
                        Size      = UDim2.new(1, -16, 0, 22),
                        Font      = Enum.Font.Gotham,
                        Text      = label,
                        TextColor3 = Theme.TextDark,
                        TextSize  = 10,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        Parent    = ImgFrm
                    })
                end

                local ImageEl = {}
                function ImageEl:SetSource(newSrc)
                    ResolveImage(Img, newSrc)
                end
                return ImageEl
            end

            return Section
        end -- CreateSection

        return Tab
    end -- CreateTab

    -- ═══════════════════════════════════════════════════════════
    --  Notification system
    -- ═══════════════════════════════════════════════════════════
    function Window:Notify(config)
        config = config or {}
        local title      = config.Title    or "Notification"
        local content    = config.Content  or ""
        local duration   = config.Duration or 3
        local notifType  = config.Type     or "Info"

        local typeColors = {
            Info    = Theme.Accent,
            Success = Theme.Success,
            Warning = Theme.Warning,
            Error   = Color3.fromRGB(200, 60, 60)
        }
        local col = typeColors[notifType] or Theme.Accent

        -- Container (created once)
        local NotifContainer = ScreenGui:FindFirstChild("NotifContainer")
        if not NotifContainer then
            NotifContainer = Create("Frame", {
                Name               = "NotifContainer",
                BackgroundTransparency = 1,
                Position           = UDim2.new(1, -10, 0, 10),
                AnchorPoint        = Vector2.new(1, 0),
                Size               = UDim2.new(0, 280, 1, -20),
                Parent             = ScreenGui
            })
            Create("UIListLayout", {
                Padding             = UDim.new(0, 8),
                HorizontalAlignment = Enum.HorizontalAlignment.Right,
                VerticalAlignment   = Enum.VerticalAlignment.Top,
                Parent              = NotifContainer
            })
        end

        local NF = Create("Frame", {
            BackgroundColor3 = Theme.Panel,
            Size            = UDim2.new(1, 0, 0, 70),
            -- FIX: start off-screen to the right for slide-in
            Position        = UDim2.new(1.2, 0, 0, 0),
            Parent          = NotifContainer
        })
        AddCorner(NF, 8)
        AddStroke(NF, col, 1)

        Create("Frame", {
            BackgroundColor3 = col,
            Size            = UDim2.new(0, 4, 1, -12),
            Position        = UDim2.new(0, 5, 0.5, 0),
            AnchorPoint     = Vector2.new(0, 0.5),
            Parent          = NF
        })
        AddCorner(NF:FindFirstChildWhichIsA("Frame"), 2)

        Create("TextLabel", {
            BackgroundTransparency = 1,
            Position  = UDim2.new(0, 18, 0, 9),
            Size      = UDim2.new(1, -25, 0, 18),
            Font      = Enum.Font.GothamBold,
            Text      = title,
            TextColor3 = col,
            TextSize  = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent    = NF
        })

        Create("TextLabel", {
            BackgroundTransparency = 1,
            Position  = UDim2.new(0, 18, 0, 30),
            Size      = UDim2.new(1, -25, 0, 32),
            Font      = Enum.Font.Gotham,
            Text      = content,
            TextColor3 = Theme.Text,
            TextSize  = 11,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
            Parent    = NF
        })

        -- Slide in
        Tween(NF, {Position = UDim2.new(0, 0, 0, 0)}, 0.3, Enum.EasingStyle.Back)

        -- Progress bar
        local PBar = Create("Frame", {
            BackgroundColor3 = col,
            BackgroundTransparency = 0.5,
            Position        = UDim2.new(0, 0, 1, -3),
            Size            = UDim2.new(1, 0, 0, 3),
            BorderSizePixel = 0,
            Parent          = NF
        })
        Tween(PBar, {Size = UDim2.new(0, 0, 0, 3)}, duration, Enum.EasingStyle.Linear)

        task.delay(duration, function()
            Tween(NF, {Position = UDim2.new(1.2, 0, 0, 0)}, 0.25)
            task.wait(0.28)
            NF:Destroy()
        end)
    end

    -- ─── Window-level keybind (desktop only) ─────────────────
    if not IsMobile then
        UserInputService.InputBegan:Connect(function(input, processed)
            if not processed and input.KeyCode == toggleKey then
                local visible = not MainFrame.Visible
                MainFrame.Visible = visible
                if visible then
                    Tween(MainFrame, {Size = windowSize}, 0.3, Enum.EasingStyle.Back)
                end
            end
        end)
    end

    -- ─── Logo hot-swap (public API) ──────────────────────────
    function Window:SetIcon(src)
        ResolveImage(LogoIcon, src)
    end

    return Window
end

-- ─────────────────────────────────────────────
--  Theme customisation (public API)
-- ─────────────────────────────────────────────
function InvokerLib:SetTheme(customTheme)
    for key, value in pairs(customTheme) do
        if Theme[key] ~= nil then
            Theme[key] = value
        end
    end
end

return InvokerLib
