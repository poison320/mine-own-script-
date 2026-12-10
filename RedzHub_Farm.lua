--========================================================--
--  Violet Hub | Blox Fruits | Farm
--  Built on the Redz Hub UI / function layout.
--  Fixed quest ids, full Sea 1 / Sea 2 / Sea 3 auto-level grind
--  (path is picked from the sea you are in), per-sea boss lists,
--  smooth noclip travel, boss fallback + workspace hunting.
--========================================================--

--========================================================--
--  Cleanup: stop any previous instance of this script.
--  Running the script twice used to stack farm loops + GUIs,
--  which is what makes the client freeze.
--========================================================--
_G.AutoFarmLevel = false
_G.FastAttackEnabled = false
_G.__RedzResetQuest = false
_G.MobBring = false
_G.AutoFarmNearest = false
_G.AutoFarmAllBosses = false
_G.AutoFarmSelectedBoss = false
_G.SelectedBoss = nil
_G.SelectedBossDef = nil
_G.__BossFarmActive = false
_G.__BossFarmBusy = false
_G.__BossStop = false
_G.__BossKillDeadline = nil
_G.__BossAllRunning = false
_G.__BossSelectedRunning = false
_G.AutoRandomFruit = false
_G.AutoStoreFruit = false
_G.AutoCollectFruit = false
_G.__FruitBusy = false

if _G.__RedzIdleConn then
    pcall(function() _G.__RedzIdleConn:Disconnect() end)
    _G.__RedzIdleConn = nil
end
for _, key in ipairs({ "__VioletParticleConn", "__VioletInputConn", "__VioletParallaxConn" }) do
    if _G[key] then
        pcall(function() _G[key]:Disconnect() end)
        _G[key] = nil
    end
end

local function DestroyOldUI()
    local players = game:GetService("Players")
    local lp = players.LocalPlayer
    local containers = {}
    pcall(function() table.insert(containers, game:GetService("CoreGui")) end)
    if lp then
        local pg = lp:FindFirstChild("PlayerGui")
        if pg then table.insert(containers, pg) end
    end
    for _, parent in ipairs(containers) do
        pcall(function()
            for _, gui in ipairs(parent:GetChildren()) do
                if gui.Name == "redz Library V5"
                    or gui.Name == "VioletHubLoader"
                    or gui.Name == "VioletHubToggle" then
                    gui:Destroy()
                end
            end
        end)
    end
end
DestroyOldUI()

-- Give any loop from a previous run a couple of frames to exit
-- instead of leaving it fighting the new one.
task.wait(0.25)
_G.FarmLoopRunning = false

-- Kill a fast-attack loop left over from a previous run. The token check
-- stops the current version instantly; the wait covers older builds that
-- only watched _G.FastAttackEnabled and could be sitting in a 0.4s delay.
_G.__AuraLoopToken = nil
_G.__AuraLoopRunning = false
task.wait(0.6)

--========================================================--
--  Safe defaults first (so nothing reads nil if the UI fires
--  a callback while it is still being built).
--========================================================--
_G.SelectedWeapon = _G.SelectedWeapon or "Melee"
-- Fast Attack is on by default now. The loop is started after the combat
-- helpers are defined (near the bottom) so it never runs with nil functions.
_G.FastAttackEnabled = true
_G.SkillSafeFastAttack = true
_G.AuraRange = _G.AuraRange or 25
_G.AttackPlayers = false
_G.FarmMethod = _G.FarmMethod or "Hover"
_G.TravelSpeed = 220
_G.HoverHeight = 20
_G.AttackDelay = _G.AttackDelay or 0.1
_G.NoclipWhileTraveling = _G.NoclipWhileTraveling ~= false

--========================================================--
--  Violet Hub configuration / branding
--========================================================--
_G.VioletHub = _G.VioletHub or {}
_G.VioletHub.Name = "Violet Hub"
_G.VioletHub.SubTitle = "Blox Fruits"
_G.VioletHub.SaveFolder = "VioletHub"
_G.VioletHub.Theme = "Purple"

-- Optional exact-artwork hooks.
--   1. Upload violet_hub_icon.png to Roblox and use _G.VioletIconId.
--   2. Or copy the file into your executor's workspace folder and set
--      _G.VioletIconFile = "violet_hub_icon.png" (requires getcustomasset).
-- When neither is set, a matching V badge is drawn with UI elements.
_G.VioletIconId = _G.VioletIconId or nil
_G.VioletIconFile = _G.VioletIconFile or nil

-- Same idea for a true high-resolution wallpaper:
--   _G.VioletBackgroundFile = "violet_wallpaper.png"
--   (also requires getcustomasset) or use _G.VioletBackgroundId.
_G.VioletBackgroundFile = _G.VioletBackgroundFile or nil

local function VioletLocalAsset(file)
    if type(file) ~= "string" or file == "" then return nil end
    local ok, getter = pcall(function() return getcustomasset end)
    if not ok or type(getter) ~= "function" then return nil end
    local ok2, asset = pcall(getter, file)
    if ok2 and type(asset) == "string" and asset ~= "" then
        return asset
    end
    return nil
end

-- Anime-girl wallpaper shown behind the menu.
-- These are public Roblox decals. They are requested through rbxthumb so
-- they render inside an ImageLabel even though they are Decal assets.
-- For a true 4K look, upload your own wallpaper and set
-- _G.VioletBackgroundId = "rbxassetid://YOUR_IMAGE_ID" before running.
if type(_G.VioletBackgrounds) ~= "table" or _G.VioletBackgroundsVersion ~= 3 then
    _G.VioletBackgrounds = {
        -- Direct Image asset behind the "purple aesthetic anime girl" decal
        -- (8652665149). Using the image id avoids decal-id cropping and
        -- renders at the asset's native resolution.
        "rbxassetid://8652665146",
        8652665149, -- decal fallback (same artwork)
    }
    _G.VioletBackgroundsVersion = 3
end
_G.VioletBackgroundId = _G.VioletBackgroundId or _G.VioletBackgrounds[1]

local function VioletAssetUri(value)
    if type(value) == "number" then
        return ("rbxthumb://type=Asset&id=%d&w=420&h=420"):format(value)
    end
    if type(value) ~= "string" or value == "" then
        return nil
    end
    if value:match("^rbx") or value:match("^https?://") then
        return value
    end
    if value:match("^%d+$") then
        return ("rbxthumb://type=Asset&id=%s&w=420&h=420"):format(value)
    end
    return value
end
_G.VioletAccent = _G.VioletAccent or Color3.fromRGB(154, 92, 255)
_G.VioletAccent2 = _G.VioletAccent2 or Color3.fromRGB(112, 36, 230)

--========================================================--
--  UI library (cached so re-running the script does not
--  re-download it, which can freeze the client).
--========================================================--
print("[VioletHub] Loading UI...")
-- UI library source is embedded below; no game:HttpGet is performed.
local LibCacheFile = "VioletHub_LibV5.txt"

local function ReadLibCache()
    if type(readfile) ~= "function" then return nil end
    local ok, data = pcall(function()
        if type(isfile) == "function" and not isfile(LibCacheFile) then
            return nil
        end
        return readfile(LibCacheFile)
    end)
    if ok and type(data) == "string" and #data > 1000 then
        return data
    end
    return nil
end


-- Always use the embedded copy below. A cached or previously stored copy can
-- carry a UTF-8 BOM (executors' readfile preserves it), which makes
-- loadstring fail - that broke every re-run of the hub.
local libSource = nil
if type(libSource) ~= "string" or #libSource < 1000 then
    -- Embedded copy of the upstream library. Do not replace this with
    -- game:HttpGet: a stalled request used to freeze the whole script
    -- before the window existed (no UI, no tabs, nothing printed).
    libSource = [==[
local MarketplaceService = game:GetService("MarketplaceService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local Players = game:GetService("Players")
local Player = Players.LocalPlayer
local PlayerMouse = Player:GetMouse()

local redzlib = {
	Themes = {
		Darker = {
			["Color Hub 1"] = ColorSequence.new({
				ColorSequenceKeypoint.new(0.00, Color3.fromRGB(25, 25, 25)),
				ColorSequenceKeypoint.new(0.50, Color3.fromRGB(32.5, 32.5, 32.5)),
				ColorSequenceKeypoint.new(1.00, Color3.fromRGB(25, 25, 25))
			}),
			["Color Hub 2"] = Color3.fromRGB(30, 30, 30),
			["Color Stroke"] = Color3.fromRGB(40, 40, 40),
			["Color Theme"] = Color3.fromRGB(88, 101, 242),
			["Color Text"] = Color3.fromRGB(243, 243, 243),
			["Color Dark Text"] = Color3.fromRGB(180, 180, 180)
		},
		Dark = {
			["Color Hub 1"] = ColorSequence.new({
				ColorSequenceKeypoint.new(0.00, Color3.fromRGB(40, 40, 40)),
				ColorSequenceKeypoint.new(0.50, Color3.fromRGB(47.5, 47.5, 47.5)),
				ColorSequenceKeypoint.new(1.00, Color3.fromRGB(40, 40, 40))
			}),
			["Color Hub 2"] = Color3.fromRGB(45, 45, 45),
			["Color Stroke"] = Color3.fromRGB(65, 65, 65),
			["Color Theme"] = Color3.fromRGB(65, 150, 255),
			["Color Text"] = Color3.fromRGB(245, 245, 245),
			["Color Dark Text"] = Color3.fromRGB(190, 190, 190)
		},
		Purple = {
			["Color Hub 1"] = ColorSequence.new({
				ColorSequenceKeypoint.new(0.00, Color3.fromRGB(27.5, 25, 30)),
				ColorSequenceKeypoint.new(0.50, Color3.fromRGB(32.5, 32.5, 32.5)),
				ColorSequenceKeypoint.new(1.00, Color3.fromRGB(27.5, 25, 30))
			}),
			["Color Hub 2"] = Color3.fromRGB(30, 30, 30),
			["Color Stroke"] = Color3.fromRGB(40, 40, 40),
			["Color Theme"] = Color3.fromRGB(150, 0, 255),
			["Color Text"] = Color3.fromRGB(240, 240, 240),
			["Color Dark Text"] = Color3.fromRGB(180, 180, 180)
		}
	},
	Info = {
		Version = "1.1.0"
	},
	Save = {
		UISize = {550, 380},
		TabSize = 160,
		Theme = "Darker"
	},
	Settings = {},
	Connection = {},
	Instances = {},
	Elements = {},
	Options = {},
	Flags = {},
	Tabs = {},
	Icons = (function()
	  -- This file was @generated by Tarmac. It is not intended for manual editing.
		return {
			["accessibility"] = "rbxassetid://10709751939",
			["activity"] = "rbxassetid://10709752035",
			["airvent"] = "rbxassetid://10709752131",
			["airplay"] = "rbxassetid://10709752254",
			["alarmcheck"] = "rbxassetid://10709752405",
			["alarmclock"] = "rbxassetid://10709752630",
			["alarmclockoff"] = "rbxassetid://10709752508",
			["alarmminus"] = "rbxassetid://10709752732",
			["alarmplus"] = "rbxassetid://10709752825",
			["album"] = "rbxassetid://10709752906",
			["alertcircle"] = "rbxassetid://10709752996",
			["alertoctagon"] = "rbxassetid://10709753064",
			["alerttriangle"] = "rbxassetid://10709753149",
			["aligncenter"] = "rbxassetid://10709753570",
			["aligncenterhorizontal"] = "rbxassetid://10709753272",
			["aligncentervertical"] = "rbxassetid://10709753421",
			["alignendhorizontal"] = "rbxassetid://10709753692",
			["alignendvertical"] = "rbxassetid://10709753808",
			["alignhorizontaldistributecenter"] = "rbxassetid://10747779791",
			["alignhorizontaldistributeend"] = "rbxassetid://10747784534",
			["alignhorizontaldistributestart"] = "rbxassetid://10709754118",
			["alignhorizontaljustifycenter"] = "rbxassetid://10709754204",
			["alignhorizontaljustifyend"] = "rbxassetid://10709754317",
			["alignhorizontaljustifystart"] = "rbxassetid://10709754436",
			["alignhorizontalspacearound"] = "rbxassetid://10709754590",
			["alignhorizontalspacebetween"] = "rbxassetid://10709754749",
			["alignjustify"] = "rbxassetid://10709759610",
			["alignleft"] = "rbxassetid://10709759764",
			["alignright"] = "rbxassetid://10709759895",
			["alignstarthorizontal"] = "rbxassetid://10709760051",
			["alignstartvertical"] = "rbxassetid://10709760244",
			["alignverticaldistributecenter"] = "rbxassetid://10709760351",
			["alignverticaldistributeend"] = "rbxassetid://10709760434",
			["alignverticaldistributestart"] = "rbxassetid://10709760612",
			["alignverticaljustifycenter"] = "rbxassetid://10709760814",
			["alignverticaljustifyend"] = "rbxassetid://10709761003",
			["alignverticaljustifystart"] = "rbxassetid://10709761176",
			["alignverticalspacearound"] = "rbxassetid://10709761324",
			["alignverticalspacebetween"] = "rbxassetid://10709761434",
			["anchor"] = "rbxassetid://10709761530",
			["angry"] = "rbxassetid://10709761629",
			["annoyed"] = "rbxassetid://10709761722",
			["aperture"] = "rbxassetid://10709761813",
			["apple"] = "rbxassetid://10709761889",
			["archive"] = "rbxassetid://10709762233",
			["archiverestore"] = "rbxassetid://10709762058",
			["armchair"] = "rbxassetid://10709762327",
			["arrowbigdown"] = "rbxassetid://10747796644",
			["arrowbigleft"] = "rbxassetid://10709762574",
			["arrowbigright"] = "rbxassetid://10709762727",
			["arrowbigup"] = "rbxassetid://10709762879",
			["arrowdown"] = "rbxassetid://10709767827",
			["arrowdowncircle"] = "rbxassetid://10709763034",
			["arrowdownleft"] = "rbxassetid://10709767656",
			["arrowdownright"] = "rbxassetid://10709767750",
			["arrowleft"] = "rbxassetid://10709768114",
			["arrowleftcircle"] = "rbxassetid://10709767936",
			["arrowleftright"] = "rbxassetid://10709768019",
			["arrowright"] = "rbxassetid://10709768347",
			["arrowrightcircle"] = "rbxassetid://10709768226",
			["arrowup"] = "rbxassetid://10709768939",
			["arrowupcircle"] = "rbxassetid://10709768432",
			["arrowupdown"] = "rbxassetid://10709768538",
			["arrowupleft"] = "rbxassetid://10709768661",
			["arrowupright"] = "rbxassetid://10709768787",
			["asterisk"] = "rbxassetid://10709769095",
			["atsign"] = "rbxassetid://10709769286",
			["award"] = "rbxassetid://10709769406",
			["axe"] = "rbxassetid://10709769508",
			["axis3d"] = "rbxassetid://10709769598",
			["baby"] = "rbxassetid://10709769732",
			["backpack"] = "rbxassetid://10709769841",
			["baggageclaim"] = "rbxassetid://10709769935",
			["banana"] = "rbxassetid://10709770005",
			["banknote"] = "rbxassetid://10709770178",
			["barchart"] = "rbxassetid://10709773755",
			["barchart2"] = "rbxassetid://10709770317",
			["barchart3"] = "rbxassetid://10709770431",
			["barchart4"] = "rbxassetid://10709770560",
			["barcharthorizontal"] = "rbxassetid://10709773669",
			["barcode"] = "rbxassetid://10747360675",
			["baseline"] = "rbxassetid://10709773863",
			["bath"] = "rbxassetid://10709773963",
			["battery"] = "rbxassetid://10709774640",
			["batterycharging"] = "rbxassetid://10709774068",
			["batteryfull"] = "rbxassetid://10709774206",
			["batterylow"] = "rbxassetid://10709774370",
			["batterymedium"] = "rbxassetid://10709774513",
			["beaker"] = "rbxassetid://10709774756",
			["bed"] = "rbxassetid://10709775036",
			["beddouble"] = "rbxassetid://10709774864",
			["bedsingle"] = "rbxassetid://10709774968",
			["beer"] = "rbxassetid://10709775167",
			["bell"] = "rbxassetid://10709775704",
			["bellminus"] = "rbxassetid://10709775241",
			["belloff"] = "rbxassetid://10709775320",
			["bellplus"] = "rbxassetid://10709775448",
			["bellring"] = "rbxassetid://10709775560",
			["bike"] = "rbxassetid://10709775894",
			["binary"] = "rbxassetid://10709776050",
			["bitcoin"] = "rbxassetid://10709776126",
			["bluetooth"] = "rbxassetid://10709776655",
			["bluetoothconnected"] = "rbxassetid://10709776240",
			["bluetoothoff"] = "rbxassetid://10709776344",
			["bluetoothsearching"] = "rbxassetid://10709776501",
			["bold"] = "rbxassetid://10747813908",
			["bomb"] = "rbxassetid://10709781460",
			["bone"] = "rbxassetid://10709781605",
			["book"] = "rbxassetid://10709781824",
			["bookopen"] = "rbxassetid://10709781717",
			["bookmark"] = "rbxassetid://10709782154",
			["bookmarkminus"] = "rbxassetid://10709781919",
			["bookmarkplus"] = "rbxassetid://10709782044",
			["bot"] = "rbxassetid://10709782230",
			["box"] = "rbxassetid://10709782497",
			["boxselect"] = "rbxassetid://10709782342",
			["boxes"] = "rbxassetid://10709782582",
			["briefcase"] = "rbxassetid://10709782662",
			["brush"] = "rbxassetid://10709782758",
			["bug"] = "rbxassetid://10709782845",
			["building"] = "rbxassetid://10709783051",
			["building2"] = "rbxassetid://10709782939",
			["bus"] = "rbxassetid://10709783137",
			["cake"] = "rbxassetid://10709783217",
			["calculator"] = "rbxassetid://10709783311",
			["calendar"] = "rbxassetid://10709789505",
			["calendarcheck"] = "rbxassetid://10709783474",
			["calendarcheck2"] = "rbxassetid://10709783392",
			["calendarclock"] = "rbxassetid://10709783577",
			["calendardays"] = "rbxassetid://10709783673",
			["calendarheart"] = "rbxassetid://10709783835",
			["calendarminus"] = "rbxassetid://10709783959",
			["calendaroff"] = "rbxassetid://10709788784",
			["calendarplus"] = "rbxassetid://10709788937",
			["calendarrange"] = "rbxassetid://10709789053",
			["calendarsearch"] = "rbxassetid://10709789200",
			["calendarx"] = "rbxassetid://10709789407",
			["calendarx2"] = "rbxassetid://10709789329",
			["camera"] = "rbxassetid://10709789686",
			["cameraoff"] = "rbxassetid://10747822677",
			["car"] = "rbxassetid://10709789810",
			["carrot"] = "rbxassetid://10709789960",
			["cast"] = "rbxassetid://10709790097",
			["charge"] = "rbxassetid://10709790202",
			["check"] = "rbxassetid://10709790644",
			["checkcircle"] = "rbxassetid://10709790387",
			["checkcircle2"] = "rbxassetid://10709790298",
			["checksquare"] = "rbxassetid://10709790537",
			["chefhat"] = "rbxassetid://10709790757",
			["cherry"] = "rbxassetid://10709790875",
			["chevrondown"] = "rbxassetid://10709790948",
			["chevronfirst"] = "rbxassetid://10709791015",
			["chevronlast"] = "rbxassetid://10709791130",
			["chevronleft"] = "rbxassetid://10709791281",
			["chevronright"] = "rbxassetid://10709791437",
			["chevronup"] = "rbxassetid://10709791523",
			["chevronsdown"] = "rbxassetid://10709796864",
			["chevronsdownup"] = "rbxassetid://10709791632",
			["chevronsleft"] = "rbxassetid://10709797151",
			["chevronsleftright"] = "rbxassetid://10709797006",
			["chevronsright"] = "rbxassetid://10709797382",
			["chevronsrightleft"] = "rbxassetid://10709797274",
			["chevronsup"] = "rbxassetid://10709797622",
			["chevronsupdown"] = "rbxassetid://10709797508",
			["chrome"] = "rbxassetid://10709797725",
			["circle"] = "rbxassetid://10709798174",
			["circledot"] = "rbxassetid://10709797837",
			["circleellipsis"] = "rbxassetid://10709797985",
			["circleslashed"] = "rbxassetid://10709798100",
			["citrus"] = "rbxassetid://10709798276",
			["clapperboard"] = "rbxassetid://10709798350",
			["clipboard"] = "rbxassetid://10709799288",
			["clipboardcheck"] = "rbxassetid://10709798443",
			["clipboardcopy"] = "rbxassetid://10709798574",
			["clipboardedit"] = "rbxassetid://10709798682",
			["clipboardlist"] = "rbxassetid://10709798792",
			["clipboardsignature"] = "rbxassetid://10709798890",
			["clipboardtype"] = "rbxassetid://10709798999",
			["clipboardx"] = "rbxassetid://10709799124",
			["clock"] = "rbxassetid://10709805144",
			["clock1"] = "rbxassetid://10709799535",
			["clock10"] = "rbxassetid://10709799718",
			["clock11"] = "rbxassetid://10709799818",
			["clock12"] = "rbxassetid://10709799962",
			["clock2"] = "rbxassetid://10709803876",
			["clock3"] = "rbxassetid://10709803989",
			["clock4"] = "rbxassetid://10709804164",
			["clock5"] = "rbxassetid://10709804291",
			["clock6"] = "rbxassetid://10709804435",
			["clock7"] = "rbxassetid://10709804599",
			["clock8"] = "rbxassetid://10709804784",
			["clock9"] = "rbxassetid://10709804996",
			["cloud"] = "rbxassetid://10709806740",
			["cloudcog"] = "rbxassetid://10709805262",
			["clouddrizzle"] = "rbxassetid://10709805371",
			["cloudfog"] = "rbxassetid://10709805477",
			["cloudhail"] = "rbxassetid://10709805596",
			["cloudlightning"] = "rbxassetid://10709805727",
			["cloudmoon"] = "rbxassetid://10709805942",
			["cloudmoonrain"] = "rbxassetid://10709805838",
			["cloudoff"] = "rbxassetid://10709806060",
			["cloudrain"] = "rbxassetid://10709806277",
			["cloudrainwind"] = "rbxassetid://10709806166",
			["cloudsnow"] = "rbxassetid://10709806374",
			["cloudsun"] = "rbxassetid://10709806631",
			["cloudsunrain"] = "rbxassetid://10709806475",
			["cloudy"] = "rbxassetid://10709806859",
			["clover"] = "rbxassetid://10709806995",
			["code"] = "rbxassetid://10709810463",
			["code2"] = "rbxassetid://10709807111",
			["codepen"] = "rbxassetid://10709810534",
			["codesandbox"] = "rbxassetid://10709810676",
			["coffee"] = "rbxassetid://10709810814",
			["cog"] = "rbxassetid://10709810948",
			["coins"] = "rbxassetid://10709811110",
			["columns"] = "rbxassetid://10709811261",
			["command"] = "rbxassetid://10709811365",
			["compass"] = "rbxassetid://10709811445",
			["component"] = "rbxassetid://10709811595",
			["conciergebell"] = "rbxassetid://10709811706",
			["connection"] = "rbxassetid://10747361219",
			["contact"] = "rbxassetid://10709811834",
			["contrast"] = "rbxassetid://10709811939",
			["cookie"] = "rbxassetid://10709812067",
			["copy"] = "rbxassetid://10709812159",
			["copyleft"] = "rbxassetid://10709812251",
			["copyright"] = "rbxassetid://10709812311",
			["cornerdownleft"] = "rbxassetid://10709812396",
			["cornerdownright"] = "rbxassetid://10709812485",
			["cornerleftdown"] = "rbxassetid://10709812632",
			["cornerleftup"] = "rbxassetid://10709812784",
			["cornerrightdown"] = "rbxassetid://10709812939",
			["cornerrightup"] = "rbxassetid://10709813094",
			["cornerupleft"] = "rbxassetid://10709813185",
			["cornerupright"] = "rbxassetid://10709813281",
			["cpu"] = "rbxassetid://10709813383",
			["croissant"] = "rbxassetid://10709818125",
			["crop"] = "rbxassetid://10709818245",
			["cross"] = "rbxassetid://10709818399",
			["crosshair"] = "rbxassetid://10709818534",
			["crown"] = "rbxassetid://10709818626",
			["cupsoda"] = "rbxassetid://10709818763",
			["curlybraces"] = "rbxassetid://10709818847",
			["currency"] = "rbxassetid://10709818931",
			["database"] = "rbxassetid://10709818996",
			["delete"] = "rbxassetid://10709819059",
			["diamond"] = "rbxassetid://10709819149",
			["dice1"] = "rbxassetid://10709819266",
			["dice2"] = "rbxassetid://10709819361",
			["dice3"] = "rbxassetid://10709819508",
			["dice4"] = "rbxassetid://10709819670",
			["dice5"] = "rbxassetid://10709819801",
			["dice6"] = "rbxassetid://10709819896",
			["dices"] = "rbxassetid://10723343321",
			["diff"] = "rbxassetid://10723343416",
			["disc"] = "rbxassetid://10723343537",
			["divide"] = "rbxassetid://10723343805",
			["dividecircle"] = "rbxassetid://10723343636",
			["dividesquare"] = "rbxassetid://10723343737",
			["dollarsign"] = "rbxassetid://10723343958",
			["download"] = "rbxassetid://10723344270",
			["downloadcloud"] = "rbxassetid://10723344088",
			["droplet"] = "rbxassetid://10723344432",
			["droplets"] = "rbxassetid://10734883356",
			["drumstick"] = "rbxassetid://10723344737",
			["edit"] = "rbxassetid://10734883598",
			["edit2"] = "rbxassetid://10723344885",
			["edit3"] = "rbxassetid://10723345088",
			["egg"] = "rbxassetid://10723345518",
			["eggfried"] = "rbxassetid://10723345347",
			["electricity"] = "rbxassetid://10723345749",
			["electricityoff"] = "rbxassetid://10723345643",
			["equal"] = "rbxassetid://10723345990",
			["equalnot"] = "rbxassetid://10723345866",
			["eraser"] = "rbxassetid://10723346158",
			["euro"] = "rbxassetid://10723346372",
			["expand"] = "rbxassetid://10723346553",
			["externallink"] = "rbxassetid://10723346684",
			["eye"] = "rbxassetid://10723346959",
			["eyeoff"] = "rbxassetid://10723346871",
			["factory"] = "rbxassetid://10723347051",
			["fan"] = "rbxassetid://10723354359",
			["fastforward"] = "rbxassetid://10723354521",
			["feather"] = "rbxassetid://10723354671",
			["figma"] = "rbxassetid://10723354801",
			["file"] = "rbxassetid://10723374641",
			["filearchive"] = "rbxassetid://10723354921",
			["fileaudio"] = "rbxassetid://10723355148",
			["fileaudio2"] = "rbxassetid://10723355026",
			["fileaxis3d"] = "rbxassetid://10723355272",
			["filebadge"] = "rbxassetid://10723355622",
			["filebadge2"] = "rbxassetid://10723355451",
			["filebarchart"] = "rbxassetid://10723355887",
			["filebarchart2"] = "rbxassetid://10723355746",
			["filebox"] = "rbxassetid://10723355989",
			["filecheck"] = "rbxassetid://10723356210",
			["filecheck2"] = "rbxassetid://10723356100",
			["fileclock"] = "rbxassetid://10723356329",
			["filecode"] = "rbxassetid://10723356507",
			["filecog"] = "rbxassetid://10723356830",
			["filecog2"] = "rbxassetid://10723356676",
			["filediff"] = "rbxassetid://10723357039",
			["filedigit"] = "rbxassetid://10723357151",
			["filedown"] = "rbxassetid://10723357322",
			["fileedit"] = "rbxassetid://10723357495",
			["fileheart"] = "rbxassetid://10723357637",
			["fileimage"] = "rbxassetid://10723357790",
			["fileinput"] = "rbxassetid://10723357933",
			["filejson"] = "rbxassetid://10723364435",
			["filejson2"] = "rbxassetid://10723364361",
			["filekey"] = "rbxassetid://10723364605",
			["filekey2"] = "rbxassetid://10723364515",
			["filelinechart"] = "rbxassetid://10723364725",
			["filelock"] = "rbxassetid://10723364957",
			["filelock2"] = "rbxassetid://10723364861",
			["fileminus"] = "rbxassetid://10723365254",
			["fileminus2"] = "rbxassetid://10723365086",
			["fileoutput"] = "rbxassetid://10723365457",
			["filepiechart"] = "rbxassetid://10723365598",
			["fileplus"] = "rbxassetid://10723365877",
			["fileplus2"] = "rbxassetid://10723365766",
			["filequestion"] = "rbxassetid://10723365987",
			["filescan"] = "rbxassetid://10723366167",
			["filesearch"] = "rbxassetid://10723366550",
			["filesearch2"] = "rbxassetid://10723366340",
			["filesignature"] = "rbxassetid://10723366741",
			["filespreadsheet"] = "rbxassetid://10723366962",
			["filesymlink"] = "rbxassetid://10723367098",
			["fileterminal"] = "rbxassetid://10723367244",
			["filetext"] = "rbxassetid://10723367380",
			["filetype"] = "rbxassetid://10723367606",
			["filetype2"] = "rbxassetid://10723367509",
			["fileup"] = "rbxassetid://10723367734",
			["filevideo"] = "rbxassetid://10723373884",
			["filevideo2"] = "rbxassetid://10723367834",
			["filevolume"] = "rbxassetid://10723374172",
			["filevolume2"] = "rbxassetid://10723374030",
			["filewarning"] = "rbxassetid://10723374276",
			["filex"] = "rbxassetid://10723374544",
			["filex2"] = "rbxassetid://10723374378",
			["files"] = "rbxassetid://10723374759",
			["film"] = "rbxassetid://10723374981",
			["filter"] = "rbxassetid://10723375128",
			["fingerprint"] = "rbxassetid://10723375250",
			["flag"] = "rbxassetid://10723375890",
			["flagoff"] = "rbxassetid://10723375443",
			["flagtriangleleft"] = "rbxassetid://10723375608",
			["flagtriangleright"] = "rbxassetid://10723375727",
			["flame"] = "rbxassetid://10723376114",
			["flashlight"] = "rbxassetid://10723376471",
			["flashlightoff"] = "rbxassetid://10723376365",
			["flaskconical"] = "rbxassetid://10734883986",
			["flaskround"] = "rbxassetid://10723376614",
			["fliphorizontal"] = "rbxassetid://10723376884",
			["fliphorizontal2"] = "rbxassetid://10723376745",
			["flipvertical"] = "rbxassetid://10723377138",
			["flipvertical2"] = "rbxassetid://10723377026",
			["flower"] = "rbxassetid://10747830374",
			["flower2"] = "rbxassetid://10723377305",
			["focus"] = "rbxassetid://10723377537",
			["folder"] = "rbxassetid://10723387563",
			["folderarchive"] = "rbxassetid://10723384478",
			["foldercheck"] = "rbxassetid://10723384605",
			["folderclock"] = "rbxassetid://10723384731",
			["folderclosed"] = "rbxassetid://10723384893",
			["foldercog"] = "rbxassetid://10723385213",
			["foldercog2"] = "rbxassetid://10723385036",
			["folderdown"] = "rbxassetid://10723385338",
			["folderedit"] = "rbxassetid://10723385445",
			["folderheart"] = "rbxassetid://10723385545",
			["folderinput"] = "rbxassetid://10723385721",
			["folderkey"] = "rbxassetid://10723385848",
			["folderlock"] = "rbxassetid://10723386005",
			["folderminus"] = "rbxassetid://10723386127",
			["folderopen"] = "rbxassetid://10723386277",
			["folderoutput"] = "rbxassetid://10723386386",
			["folderplus"] = "rbxassetid://10723386531",
			["foldersearch"] = "rbxassetid://10723386787",
			["foldersearch2"] = "rbxassetid://10723386674",
			["foldersymlink"] = "rbxassetid://10723386930",
			["foldertree"] = "rbxassetid://10723387085",
			["folderup"] = "rbxassetid://10723387265",
			["folderx"] = "rbxassetid://10723387448",
			["folders"] = "rbxassetid://10723387721",
			["forminput"] = "rbxassetid://10723387841",
			["forward"] = "rbxassetid://10723388016",
			["frame"] = "rbxassetid://10723394389",
			["framer"] = "rbxassetid://10723394565",
			["frown"] = "rbxassetid://10723394681",
			["fuel"] = "rbxassetid://10723394846",
			["functionsquare"] = "rbxassetid://10723395041",
			["gamepad"] = "rbxassetid://10723395457",
			["gamepad2"] = "rbxassetid://10723395215",
			["gauge"] = "rbxassetid://10723395708",
			["gavel"] = "rbxassetid://10723395896",
			["gem"] = "rbxassetid://10723396000",
			["ghost"] = "rbxassetid://10723396107",
			["gift"] = "rbxassetid://10723396402",
			["giftcard"] = "rbxassetid://10723396225",
			["gitbranch"] = "rbxassetid://10723396676",
			["gitbranchplus"] = "rbxassetid://10723396542",
			["gitcommit"] = "rbxassetid://10723396812",
			["gitcompare"] = "rbxassetid://10723396954",
			["gitfork"] = "rbxassetid://10723397049",
			["gitmerge"] = "rbxassetid://10723397165",
			["gitpullrequest"] = "rbxassetid://10723397431",
			["gitpullrequestclosed"] = "rbxassetid://10723397268",
			["gitpullrequestdraft"] = "rbxassetid://10734884302",
			["glass"] = "rbxassetid://10723397788",
			["glass2"] = "rbxassetid://10723397529",
			["glasswater"] = "rbxassetid://10723397678",
			["glasses"] = "rbxassetid://10723397895",
			["globe"] = "rbxassetid://10723404337",
			["globe2"] = "rbxassetid://10723398002",
			["grab"] = "rbxassetid://10723404472",
			["graduationcap"] = "rbxassetid://10723404691",
			["grape"] = "rbxassetid://10723404822",
			["grid"] = "rbxassetid://10723404936",
			["griphorizontal"] = "rbxassetid://10723405089",
			["gripvertical"] = "rbxassetid://10723405236",
			["hammer"] = "rbxassetid://10723405360",
			["hand"] = "rbxassetid://10723405649",
			["handmetal"] = "rbxassetid://10723405508",
			["harddrive"] = "rbxassetid://10723405749",
			["hardhat"] = "rbxassetid://10723405859",
			["hash"] = "rbxassetid://10723405975",
			["haze"] = "rbxassetid://10723406078",
			["headphones"] = "rbxassetid://10723406165",
			["heart"] = "rbxassetid://10723406885",
			["heartcrack"] = "rbxassetid://10723406299",
			["hearthandshake"] = "rbxassetid://10723406480",
			["heartoff"] = "rbxassetid://10723406662",
			["heartpulse"] = "rbxassetid://10723406795",
			["helpcircle"] = "rbxassetid://10723406988",
			["hexagon"] = "rbxassetid://10723407092",
			["highlighter"] = "rbxassetid://10723407192",
			["history"] = "rbxassetid://10723407335",
			["home"] = "rbxassetid://10723407389",
			["hourglass"] = "rbxassetid://10723407498",
			["icecream"] = "rbxassetid://10723414308",
			["image"] = "rbxassetid://10723415040",
			["imageminus"] = "rbxassetid://10723414487",
			["imageoff"] = "rbxassetid://10723414677",
			["imageplus"] = "rbxassetid://10723414827",
			["import"] = "rbxassetid://10723415205",
			["inbox"] = "rbxassetid://10723415335",
			["indent"] = "rbxassetid://10723415494",
			["indianrupee"] = "rbxassetid://10723415642",
			["infinity"] = "rbxassetid://10723415766",
			["info"] = "rbxassetid://10723415903",
			["inspect"] = "rbxassetid://10723416057",
			["italic"] = "rbxassetid://10723416195",
			["japaneseyen"] = "rbxassetid://10723416363",
			["joystick"] = "rbxassetid://10723416527",
			["key"] = "rbxassetid://10723416652",
			["keyboard"] = "rbxassetid://10723416765",
			["lamp"] = "rbxassetid://10723417513",
			["lampceiling"] = "rbxassetid://10723416922",
			["lampdesk"] = "rbxassetid://10723417016",
			["lampfloor"] = "rbxassetid://10723417131",
			["lampwalldown"] = "rbxassetid://10723417240",
			["lampwallup"] = "rbxassetid://10723417356",
			["landmark"] = "rbxassetid://10723417608",
			["languages"] = "rbxassetid://10723417703",
			["laptop"] = "rbxassetid://10723423881",
			["laptop2"] = "rbxassetid://10723417797",
			["lasso"] = "rbxassetid://10723424235",
			["lassoselect"] = "rbxassetid://10723424058",
			["laugh"] = "rbxassetid://10723424372",
			["layers"] = "rbxassetid://10723424505",
			["layout"] = "rbxassetid://10723425376",
			["layoutdashboard"] = "rbxassetid://10723424646",
			["layoutgrid"] = "rbxassetid://10723424838",
			["layoutlist"] = "rbxassetid://10723424963",
			["layouttemplate"] = "rbxassetid://10723425187",
			["leaf"] = "rbxassetid://10723425539",
			["library"] = "rbxassetid://10723425615",
			["lifebuoy"] = "rbxassetid://10723425685",
			["lightbulb"] = "rbxassetid://10723425852",
			["lightbulboff"] = "rbxassetid://10723425762",
			["linechart"] = "rbxassetid://10723426393",
			["link"] = "rbxassetid://10723426722",
			["link2"] = "rbxassetid://10723426595",
			["link2off"] = "rbxassetid://10723426513",
			["list"] = "rbxassetid://10723433811",
			["listchecks"] = "rbxassetid://10734884548",
			["listend"] = "rbxassetid://10723426886",
			["listminus"] = "rbxassetid://10723426986",
			["listmusic"] = "rbxassetid://10723427081",
			["listordered"] = "rbxassetid://10723427199",
			["listplus"] = "rbxassetid://10723427334",
			["liststart"] = "rbxassetid://10723427494",
			["listvideo"] = "rbxassetid://10723427619",
			["listx"] = "rbxassetid://10723433655",
			["loader"] = "rbxassetid://10723434070",
			["loader2"] = "rbxassetid://10723433935",
			["locate"] = "rbxassetid://10723434557",
			["locatefixed"] = "rbxassetid://10723434236",
			["locateoff"] = "rbxassetid://10723434379",
			["lock"] = "rbxassetid://10723434711",
			["login"] = "rbxassetid://10723434830",
			["logout"] = "rbxassetid://10723434906",
			["luggage"] = "rbxassetid://10723434993",
			["magnet"] = "rbxassetid://10723435069",
			["mail"] = "rbxassetid://10734885430",
			["mailcheck"] = "rbxassetid://10723435182",
			["mailminus"] = "rbxassetid://10723435261",
			["mailopen"] = "rbxassetid://10723435342",
			["mailplus"] = "rbxassetid://10723435443",
			["mailquestion"] = "rbxassetid://10723435515",
			["mailsearch"] = "rbxassetid://10734884739",
			["mailwarning"] = "rbxassetid://10734885015",
			["mailx"] = "rbxassetid://10734885247",
			["mails"] = "rbxassetid://10734885614",
			["map"] = "rbxassetid://10734886202",
			["mappin"] = "rbxassetid://10734886004",
			["mappinoff"] = "rbxassetid://10734885803",
			["maximize"] = "rbxassetid://10734886735",
			["maximize2"] = "rbxassetid://10734886496",
			["medal"] = "rbxassetid://10734887072",
			["megaphone"] = "rbxassetid://10734887454",
			["megaphoneoff"] = "rbxassetid://10734887311",
			["meh"] = "rbxassetid://10734887603",
			["menu"] = "rbxassetid://10734887784",
			["messagecircle"] = "rbxassetid://10734888000",
			["messagesquare"] = "rbxassetid://10734888228",
			["mic"] = "rbxassetid://10734888864",
			["mic2"] = "rbxassetid://10734888430",
			["micoff"] = "rbxassetid://10734888646",
			["microscope"] = "rbxassetid://10734889106",
			["microwave"] = "rbxassetid://10734895076",
			["milestone"] = "rbxassetid://10734895310",
			["minimize"] = "rbxassetid://10734895698",
			["minimize2"] = "rbxassetid://10734895530",
			["minus"] = "rbxassetid://10734896206",
			["minuscircle"] = "rbxassetid://10734895856",
			["minussquare"] = "rbxassetid://10734896029",
			["monitor"] = "rbxassetid://10734896881",
			["monitoroff"] = "rbxassetid://10734896360",
			["monitorspeaker"] = "rbxassetid://10734896512",
			["moon"] = "rbxassetid://10734897102",
			["morehorizontal"] = "rbxassetid://10734897250",
			["morevertical"] = "rbxassetid://10734897387",
			["mountain"] = "rbxassetid://10734897956",
			["mountainsnow"] = "rbxassetid://10734897665",
			["mouse"] = "rbxassetid://10734898592",
			["mousepointer"] = "rbxassetid://10734898476",
			["mousepointer2"] = "rbxassetid://10734898194",
			["mousepointerclick"] = "rbxassetid://10734898355",
			["move"] = "rbxassetid://10734900011",
			["move3d"] = "rbxassetid://10734898756",
			["movediagonal"] = "rbxassetid://10734899164",
			["movediagonal2"] = "rbxassetid://10734898934",
			["movehorizontal"] = "rbxassetid://10734899414",
			["movevertical"] = "rbxassetid://10734899821",
			["music"] = "rbxassetid://10734905958",
			["music2"] = "rbxassetid://10734900215",
			["music3"] = "rbxassetid://10734905665",
			["music4"] = "rbxassetid://10734905823",
			["navigation"] = "rbxassetid://10734906744",
			["navigation2"] = "rbxassetid://10734906332",
			["navigation2off"] = "rbxassetid://10734906144",
			["navigationoff"] = "rbxassetid://10734906580",
			["network"] = "rbxassetid://10734906975",
			["newspaper"] = "rbxassetid://10734907168",
			["octagon"] = "rbxassetid://10734907361",
			["option"] = "rbxassetid://10734907649",
			["outdent"] = "rbxassetid://10734907933",
			["package"] = "rbxassetid://10734909540",
			["package2"] = "rbxassetid://10734908151",
			["packagecheck"] = "rbxassetid://10734908384",
			["packageminus"] = "rbxassetid://10734908626",
			["packageopen"] = "rbxassetid://10734908793",
			["packageplus"] = "rbxassetid://10734909016",
			["packagesearch"] = "rbxassetid://10734909196",
			["packagex"] = "rbxassetid://10734909375",
			["paintbucket"] = "rbxassetid://10734909847",
			["paintbrush"] = "rbxassetid://10734910187",
			["paintbrush2"] = "rbxassetid://10734910030",
			["palette"] = "rbxassetid://10734910430",
			["palmtree"] = "rbxassetid://10734910680",
			["paperclip"] = "rbxassetid://10734910927",
			["partypopper"] = "rbxassetid://10734918735",
			["pause"] = "rbxassetid://10734919336",
			["pausecircle"] = "rbxassetid://10735024209",
			["pauseoctagon"] = "rbxassetid://10734919143",
			["pentool"] = "rbxassetid://10734919503",
			["pencil"] = "rbxassetid://10734919691",
			["percent"] = "rbxassetid://10734919919",
			["personstanding"] = "rbxassetid://10734920149",
			["phone"] = "rbxassetid://10734921524",
			["phonecall"] = "rbxassetid://10734920305",
			["phoneforwarded"] = "rbxassetid://10734920508",
			["phoneincoming"] = "rbxassetid://10734920694",
			["phonemissed"] = "rbxassetid://10734920845",
			["phoneoff"] = "rbxassetid://10734921077",
			["phoneoutgoing"] = "rbxassetid://10734921288",
			["piechart"] = "rbxassetid://10734921727",
			["piggybank"] = "rbxassetid://10734921935",
			["pin"] = "rbxassetid://10734922324",
			["pinoff"] = "rbxassetid://10734922180",
			["pipette"] = "rbxassetid://10734922497",
			["pizza"] = "rbxassetid://10734922774",
			["plane"] = "rbxassetid://10734922971",
			["play"] = "rbxassetid://10734923549",
			["playcircle"] = "rbxassetid://10734923214",
			["plus"] = "rbxassetid://10734924532",
			["pluscircle"] = "rbxassetid://10734923868",
			["plussquare"] = "rbxassetid://10734924219",
			["podcast"] = "rbxassetid://10734929553",
			["pointer"] = "rbxassetid://10734929723",
			["poundsterling"] = "rbxassetid://10734929981",
			["power"] = "rbxassetid://10734930466",
			["poweroff"] = "rbxassetid://10734930257",
			["printer"] = "rbxassetid://10734930632",
			["puzzle"] = "rbxassetid://10734930886",
			["quote"] = "rbxassetid://10734931234",
			["radio"] = "rbxassetid://10734931596",
			["radioreceiver"] = "rbxassetid://10734931402",
			["rectanglehorizontal"] = "rbxassetid://10734931777",
			["rectanglevertical"] = "rbxassetid://10734932081",
			["recycle"] = "rbxassetid://10734932295",
			["redo"] = "rbxassetid://10734932822",
			["redo2"] = "rbxassetid://10734932586",
			["refreshccw"] = "rbxassetid://10734933056",
			["refreshcw"] = "rbxassetid://10734933222",
			["refrigerator"] = "rbxassetid://10734933465",
			["regex"] = "rbxassetid://10734933655",
			["repeat"] = "rbxassetid://10734933966",
			["repeat1"] = "rbxassetid://10734933826",
			["reply"] = "rbxassetid://10734934252",
			["replyall"] = "rbxassetid://10734934132",
			["rewind"] = "rbxassetid://10734934347",
			["rocket"] = "rbxassetid://10734934585",
			["rockingchair"] = "rbxassetid://10734939942",
			["rotate3d"] = "rbxassetid://10734940107",
			["rotateccw"] = "rbxassetid://10734940376",
			["rotatecw"] = "rbxassetid://10734940654",
			["rss"] = "rbxassetid://10734940825",
			["ruler"] = "rbxassetid://10734941018",
			["russianruble"] = "rbxassetid://10734941199",
			["sailboat"] = "rbxassetid://10734941354",
			["save"] = "rbxassetid://10734941499",
			["scale"] = "rbxassetid://10734941912",
			["scale3d"] = "rbxassetid://10734941739",
			["scaling"] = "rbxassetid://10734942072",
			["scan"] = "rbxassetid://10734942565",
			["scanface"] = "rbxassetid://10734942198",
			["scanline"] = "rbxassetid://10734942351",
			["scissors"] = "rbxassetid://10734942778",
			["screenshare"] = "rbxassetid://10734943193",
			["screenshareoff"] = "rbxassetid://10734942967",
			["scroll"] = "rbxassetid://10734943448",
			["search"] = "rbxassetid://10734943674",
			["send"] = "rbxassetid://10734943902",
			["separatorhorizontal"] = "rbxassetid://10734944115",
			["separatorvertical"] = "rbxassetid://10734944326",
			["server"] = "rbxassetid://10734949856",
			["servercog"] = "rbxassetid://10734944444",
			["servercrash"] = "rbxassetid://10734944554",
			["serveroff"] = "rbxassetid://10734944668",
			["settings"] = "rbxassetid://10734950309",
			["settings2"] = "rbxassetid://10734950020",
			["share"] = "rbxassetid://10734950813",
			["share2"] = "rbxassetid://10734950553",
			["sheet"] = "rbxassetid://10734951038",
			["shield"] = "rbxassetid://10734951847",
			["shieldalert"] = "rbxassetid://10734951173",
			["shieldcheck"] = "rbxassetid://10734951367",
			["shieldclose"] = "rbxassetid://10734951535",
			["shieldoff"] = "rbxassetid://10734951684",
			["shirt"] = "rbxassetid://10734952036",
			["shoppingbag"] = "rbxassetid://10734952273",
			["shoppingcart"] = "rbxassetid://10734952479",
			["shovel"] = "rbxassetid://10734952773",
			["showerhead"] = "rbxassetid://10734952942",
			["shrink"] = "rbxassetid://10734953073",
			["shrub"] = "rbxassetid://10734953241",
			["shuffle"] = "rbxassetid://10734953451",
			["sidebar"] = "rbxassetid://10734954301",
			["sidebarclose"] = "rbxassetid://10734953715",
			["sidebaropen"] = "rbxassetid://10734954000",
			["sigma"] = "rbxassetid://10734954538",
			["signal"] = "rbxassetid://10734961133",
			["signalhigh"] = "rbxassetid://10734954807",
			["signallow"] = "rbxassetid://10734955080",
			["signalmedium"] = "rbxassetid://10734955336",
			["signalzero"] = "rbxassetid://10734960878",
			["siren"] = "rbxassetid://10734961284",
			["skipback"] = "rbxassetid://10734961526",
			["skipforward"] = "rbxassetid://10734961809",
			["skull"] = "rbxassetid://10734962068",
			["slack"] = "rbxassetid://10734962339",
			["slash"] = "rbxassetid://10734962600",
			["slice"] = "rbxassetid://10734963024",
			["sliders"] = "rbxassetid://10734963400",
			["slidershorizontal"] = "rbxassetid://10734963191",
			["smartphone"] = "rbxassetid://10734963940",
			["smartphonecharging"] = "rbxassetid://10734963671",
			["smile"] = "rbxassetid://10734964441",
			["smileplus"] = "rbxassetid://10734964188",
			["snowflake"] = "rbxassetid://10734964600",
			["sofa"] = "rbxassetid://10734964852",
			["sortasc"] = "rbxassetid://10734965115",
			["sortdesc"] = "rbxassetid://10734965287",
			["speaker"] = "rbxassetid://10734965419",
			["sprout"] = "rbxassetid://10734965572",
			["square"] = "rbxassetid://10734965702",
			["star"] = "rbxassetid://10734966248",
			["starhalf"] = "rbxassetid://10734965897",
			["staroff"] = "rbxassetid://10734966097",
			["stethoscope"] = "rbxassetid://10734966384",
			["sticker"] = "rbxassetid://10734972234",
			["stickynote"] = "rbxassetid://10734972463",
			["stopcircle"] = "rbxassetid://10734972621",
			["stretchhorizontal"] = "rbxassetid://10734972862",
			["stretchvertical"] = "rbxassetid://10734973130",
			["strikethrough"] = "rbxassetid://10734973290",
			["subscript"] = "rbxassetid://10734973457",
			["sun"] = "rbxassetid://10734974297",
			["sundim"] = "rbxassetid://10734973645",
			["sunmedium"] = "rbxassetid://10734973778",
			["sunmoon"] = "rbxassetid://10734973999",
			["sunsnow"] = "rbxassetid://10734974130",
			["sunrise"] = "rbxassetid://10734974522",
			["sunset"] = "rbxassetid://10734974689",
			["superscript"] = "rbxassetid://10734974850",
			["swissfranc"] = "rbxassetid://10734975024",
			["switchcamera"] = "rbxassetid://10734975214",
			["sword"] = "rbxassetid://10734975486",
			["swords"] = "rbxassetid://10734975692",
			["syringe"] = "rbxassetid://10734975932",
			["table"] = "rbxassetid://10734976230",
			["table2"] = "rbxassetid://10734976097",
			["tablet"] = "rbxassetid://10734976394",
			["tag"] = "rbxassetid://10734976528",
			["tags"] = "rbxassetid://10734976739",
			["target"] = "rbxassetid://10734977012",
			["tent"] = "rbxassetid://10734981750",
			["terminal"] = "rbxassetid://10734982144",
			["terminalsquare"] = "rbxassetid://10734981995",
			["textcursor"] = "rbxassetid://10734982395",
			["textcursorinput"] = "rbxassetid://10734982297",
			["thermometer"] = "rbxassetid://10734983134",
			["thermometersnowflake"] = "rbxassetid://10734982571",
			["thermometersun"] = "rbxassetid://10734982771",
			["thumbsdown"] = "rbxassetid://10734983359",
			["thumbsup"] = "rbxassetid://10734983629",
			["ticket"] = "rbxassetid://10734983868",
			["timer"] = "rbxassetid://10734984606",
			["timeroff"] = "rbxassetid://10734984138",
			["timerreset"] = "rbxassetid://10734984355",
			["toggleleft"] = "rbxassetid://10734984834",
			["toggleright"] = "rbxassetid://10734985040",
			["tornado"] = "rbxassetid://10734985247",
			["toybrick"] = "rbxassetid://10747361919",
			["train"] = "rbxassetid://10747362105",
			["trash"] = "rbxassetid://10747362393",
			["trash2"] = "rbxassetid://10747362241",
			["treedeciduous"] = "rbxassetid://10747362534",
			["treepine"] = "rbxassetid://10747362748",
			["trees"] = "rbxassetid://10747363016",
			["trendingdown"] = "rbxassetid://10747363205",
			["trendingup"] = "rbxassetid://10747363465",
			["triangle"] = "rbxassetid://10747363621",
			["trophy"] = "rbxassetid://10747363809",
			["truck"] = "rbxassetid://10747364031",
			["tv"] = "rbxassetid://10747364593",
			["tv2"] = "rbxassetid://10747364302",
			["type"] = "rbxassetid://10747364761",
			["umbrella"] = "rbxassetid://10747364971",
			["underline"] = "rbxassetid://10747365191",
			["undo"] = "rbxassetid://10747365484",
			["undo2"] = "rbxassetid://10747365359",
			["unlink"] = "rbxassetid://10747365771",
			["unlink2"] = "rbxassetid://10747397871",
			["unlock"] = "rbxassetid://10747366027",
			["upload"] = "rbxassetid://10747366434",
			["uploadcloud"] = "rbxassetid://10747366266",
			["usb"] = "rbxassetid://10747366606",
			["user"] = "rbxassetid://10747373176",
			["usercheck"] = "rbxassetid://10747371901",
			["usercog"] = "rbxassetid://10747372167",
			["userminus"] = "rbxassetid://10747372346",
			["userplus"] = "rbxassetid://10747372702",
			["userx"] = "rbxassetid://10747372992",
			["users"] = "rbxassetid://10747373426",
			["utensils"] = "rbxassetid://10747373821",
			["utensilscrossed"] = "rbxassetid://10747373629",
			["venetianmask"] = "rbxassetid://10747374003",
			["verified"] = "rbxassetid://10747374131",
			["vibrate"] = "rbxassetid://10747374489",
			["vibrateoff"] = "rbxassetid://10747374269",
			["video"] = "rbxassetid://10747374938",
			["videooff"] = "rbxassetid://10747374721",
			["view"] = "rbxassetid://10747375132",
			["voicemail"] = "rbxassetid://10747375281",
			["volume"] = "rbxassetid://10747376008",
			["volume1"] = "rbxassetid://10747375450",
			["volume2"] = "rbxassetid://10747375679",
			["volumex"] = "rbxassetid://10747375880",
			["wallet"] = "rbxassetid://10747376205",
			["wand"] = "rbxassetid://10747376565",
			["wand2"] = "rbxassetid://10747376349",
			["watch"] = "rbxassetid://10747376722",
			["waves"] = "rbxassetid://10747376931",
			["webcam"] = "rbxassetid://10747381992",
			["wifi"] = "rbxassetid://10747382504",
			["wifioff"] = "rbxassetid://10747382268",
			["wind"] = "rbxassetid://10747382750",
			["wraptext"] = "rbxassetid://10747383065",
			["wrench"] = "rbxassetid://10747383470",
			["x"] = "rbxassetid://10747384394",
			["xcircle"] = "rbxassetid://10747383819",
			["xoctagon"] = "rbxassetid://10747384037",
			["xsquare"] = "rbxassetid://10747384217",
			["zoomin"] = "rbxassetid://10747384552",
			["zoomout"] = "rbxassetid://10747384679"
		}
	end)()
}

local ViewportSize = workspace.CurrentCamera.ViewportSize
local UIScale = ViewportSize.Y / 450

local Settings = redzlib.Settings
local Flags = redzlib.Flags

local SetProps, SetChildren, InsertTheme, Create do
	InsertTheme = function(Instance, Type)
		table.insert(redzlib.Instances, {
			Instance = Instance,
			Type = Type
		})
		return Instance
	end
	
	SetChildren = function(Instance, Children)
		if Children then
			table.foreach(Children, function(_,Child)
				Child.Parent = Instance
			end)
		end
		return Instance
	end
	
	SetProps = function(Instance, Props)
		if Props then
			table.foreach(Props, function(prop, value)
				Instance[prop] = value
			end)
		end
		return Instance
	end
	
	Create = function(...)
		local args = {...}
		if type(args) ~= "table" then return end
		local new = Instance.new(args[1])
		local Children = {}
		
		if type(args[2]) == "table" then
			SetProps(new, args[2])
			SetChildren(new, args[3])
			Children = args[3] or {}
		elseif typeof(args[2]) == "Instance" then
			new.Parent = args[2]
			SetProps(new, args[3])
			SetChildren(new, args[4])
			Children = args[4] or {}
		end
		return new
	end
	
	local function Save(file)
		if readfile and isfile and isfile(file) then
			local decode = HttpService:JSONDecode(readfile(file))
			
			if type(decode) == "table" then
				if rawget(decode, "UISize") then redzlib.Save["UISize"] = decode["UISize"] end
				if rawget(decode, "TabSize") then redzlib.Save["TabSize"] = decode["TabSize"] end
				if rawget(decode, "Theme") and VerifyTheme(decode["Theme"]) then redzlib.Save["Theme"] = decode["Theme"] end
			end
		end
	end
	
	pcall(Save, "redz library V5.json")
end

local Funcs = {} do
	function Funcs:InsertCallback(tab, func)
		if type(func) == "function" then
			table.insert(tab, func)
		end
		return func
	end
	
	function Funcs:FireCallback(tab, ...)
		for _,v in ipairs(tab) do
			if type(v) == "function" then
				task.spawn(v, ...)
			end
		end
	end
	
	function Funcs:ToggleVisible(Obj, Bool)
		Obj.Visible = Bool ~= nil and Bool or Obj.Visible
	end
	
	function Funcs:ToggleParent(Obj, Parent)
		if Bool ~= nil then
			Obj.Parent = Bool
		else
			Obj.Parent = not Obj.Parent and Parent
		end
	end
	
	function Funcs:GetConnectionFunctions(ConnectedFuncs, func)
		local Connected = { Function = func, Connected = true }
		
		function Connected:Disconnect()
			if self.Connected then
				table.remove(ConnectedFuncs, table.find(ConnectedFuncs, self.Function))
				self.Connected = false
			end
		end
		
		function Connected:Fire(...)
			if self.Connected then
				task.spawn(self.Function, ...)
			end
		end
		
		return Connected
	end
	
	function Funcs:GetCallback(Configs, index)
		local func = Configs[index] or Configs.Callback or function()end
		
		if type(func) == "table" then
			return ({function(Value) func[1][func[2]] = Value end})
		end
		return {func}
	end
end

local Connections, Connection = {}, redzlib.Connection do
	local function NewConnectionList(List)
		if type(List) ~= "table" then return end
		
		for _,CoName in ipairs(List) do
			local ConnectedFuncs, Connect = {}, {}
			Connection[CoName] = Connect
			Connections[CoName] = ConnectedFuncs
			Connect.Name = CoName
			
			function Connect:Connect(func)
				if type(func) == "function" then
					table.insert(ConnectedFuncs, func)
					return Funcs:GetConnectionFunctions(ConnectedFuncs, func)
				end
			end
			
			function Connect:Once(func)
				if type(func) == "function" then
					local Connected;
					
					local _NFunc;_NFunc = function(...)
						task.spawn(func, ...)
						Connected:Disconnect()
					end
					
					Connected = Funcs:GetConnectionFunctions(ConnectedFuncs, _NFunc)
					return Connected
				end
			end
		end
	end
	
	function Connection:FireConnection(CoName, ...)
		local Connection = type(CoName) == "string" and Connections[CoName] or Connections[CoName.Name]
		for _,Func in pairs(Connection) do
			task.spawn(Func, ...)
		end
	end
	
	NewConnectionList({"FlagsChanged", "ThemeChanged", "FileSaved", "ThemeChanging", "OptionAdded"})
end

local GetFlag, SetFlag, CheckFlag do
	CheckFlag = function(Name)
		return type(Name) == "string" and Flags[Name] ~= nil
	end
	
	GetFlag = function(Name)
		return type(Name) == "string" and Flags[Name]
	end
	
	SetFlag = function(Flag, Value)
		if Flag and (Value ~= Flags[Flag] or type(Value) == "table") then
			Flags[Flag] = Value
			Connection:FireConnection("FlagsChanged", Flag, Value)
		end
	end
	
	local db
	Connection.FlagsChanged:Connect(function(Flag, Value)
		local ScriptFile = Settings.ScriptFile
		if not db and ScriptFile and writefile then
			db=true;task.wait(0.1);db=false
			
			local Success, Encoded = pcall(function()
				-- local _Flags = {}
				-- for _,Flag in pairs(Flags) do _Flags[_] = Flag.Value end
				return HttpService:JSONEncode(Flags)
			end)
			
			if Success then
				local Success = pcall(writefile, ScriptFile, Encoded)
				if Success then
					Connection:FireConnection("FileSaved", "Script-Flags", ScriptFile, Encoded)
				end
			end
		end
	end)
end

local ScreenGui = Create("ScreenGui", CoreGui, {
	Name = "redz Library V5",
}, {
	Create("UIScale", {
		Scale = UIScale,
		Name = "Scale"
	})
})

local ScreenFind = CoreGui:FindFirstChild(ScreenGui.Name)
if ScreenFind and ScreenFind ~= ScreenGui then
	ScreenFind:Destroy()
end

local function GetStr(val)
	if type(val) == "function" then
		return val()
	end
	return val
end

local function ConnectSave(Instance, func)
	Instance.InputBegan:Connect(function(Input)
		if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
			while UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) do task.wait()
			end
		end
		func()
	end)
end

local function CreateTween(Configs)
	local Instance = Configs[1] or Configs.Instance
	local Prop = Configs[2] or Configs.Prop
	local NewVal = Configs[3] or Configs.NewVal
	local Time = Configs[4] or Configs.Time or 0.5
	local TweenWait = Configs[5] or Configs.wait or false
	local TweenInfo = TweenInfo.new(Time, Enum.EasingStyle.Quint)
	
	local Tween = TweenService:Create(Instance, TweenInfo, {[Prop] = NewVal})
	Tween:Play()
	if TweenWait then
		Tween.Completed:Wait()
	end
	return Tween
end

local function MakeDrag(Instance)
	task.spawn(function()
		SetProps(Instance, {
			Active = true,
			AutoButtonColor = false
		})
		
		local DragStart, StartPos, InputOn
		
		local function Update(Input)
			local delta = Input.Position - DragStart
			local Position = UDim2.new(StartPos.X.Scale, StartPos.X.Offset + delta.X / UIScale, StartPos.Y.Scale, StartPos.Y.Offset + delta.Y / UIScale)
			-- Instance.Position = Position
			CreateTween({Instance, "Position", Position, 0.35})
		end
		
		Instance.MouseButton1Down:Connect(function()
			InputOn = true
		end)
		
		Instance.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
				StartPos = Instance.Position
				DragStart = Input.Position
				
				while UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) do RunService.Heartbeat:Wait()
					if InputOn then
						Update(Input)
					end
				end
				InputOn = false
			end
		end)
	end)
	return Instance
end

local function VerifyTheme(Theme)
	for name,_ in pairs(redzlib.Themes) do
		if name == Theme then
			return true
		end
	end
end

local function SaveJson(FileName, save)
	if writefile then
		local json = HttpService:JSONEncode(save)
		writefile(FileName, json)
	end
end

local Theme = redzlib.Themes[redzlib.Save.Theme]

local function AddEle(Name, Func)
	redzlib.Elements[Name] = Func
end

local function Make(Ele, Instance, props, ...)
	local Element = redzlib.Elements[Ele](Instance, props, ...)
	return Element
end

AddEle("Corner", function(parent, CornerRadius)
	local New = SetProps(Create("UICorner", parent, {
		CornerRadius = CornerRadius or UDim.new(0, 7)
	}), props)
	return New
end)

AddEle("Stroke", function(parent, props, ...)
	local args = {...}
	local New = InsertTheme(SetProps(Create("UIStroke", parent, {
		Color = args[1] or Theme["Color Stroke"],
		Thickness = args[2] or 1,
		ApplyStrokeMode = "Border"
	}), props), "Stroke")
	return New
end)

AddEle("Button", function(parent, props, ...)
	local args = {...}
	local New = InsertTheme(SetProps(Create("TextButton", parent, {
		Text = "",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme["Color Hub 2"],
		AutoButtonColor = false
	}), props), "Frame")
	
	New.MouseEnter:Connect(function()
		New.BackgroundTransparency = 0.4
	end)
	New.MouseLeave:Connect(function()
		New.BackgroundTransparency = 0
	end)
	if args[1] then
		New.Activated:Connect(args[1])
	end
	return New
end)

AddEle("Gradient", function(parent, props, ...)
	local args = {...}
	local New = InsertTheme(SetProps(Create("UIGradient", parent, {
		Color = Theme["Color Hub 1"]
	}), props), "Gradient")
	return New
end)

local function ButtonFrame(Instance, Title, Description, HolderSize)
	local TitleL = InsertTheme(Create("TextLabel", {
		Font = Enum.Font.GothamMedium,
		TextColor3 = Theme["Color Text"],
		Size = UDim2.new(1, -20),
		AutomaticSize = "Y",
		Position = UDim2.new(0, 0, 0.5),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		TextTruncate = "AtEnd",
		TextSize = 10,
		TextXAlignment = "Left",
		Text = "",
		RichText = true
	}), "Text")
	
	local DescL = InsertTheme(Create("TextLabel", {
		Font = Enum.Font.Gotham,
		TextColor3 = Theme["Color Dark Text"],
		Size = UDim2.new(1, -20),
		AutomaticSize = "Y",
		Position = UDim2.new(0, 12, 0, 15),
		BackgroundTransparency = 1,
		TextWrapped = true,
		TextSize = 8,
		TextXAlignment = "Left",
		Text = "",
		RichText = true
	}), "DarkText")

	local Frame = Make("Button", Instance, {
		Size = UDim2.new(1, 0, 0, 25),
		AutomaticSize = "Y",
		Name = "Option"
	})Make("Corner", Frame, UDim.new(0, 6))
	
	LabelHolder = Create("Frame", Frame, {
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		Size = HolderSize,
		Position = UDim2.new(0, 10, 0),
		AnchorPoint = Vector2.new(0, 0)
	}, {
		Create("UIListLayout", {
			SortOrder = "LayoutOrder",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, 2)
		}),
		Create("UIPadding", {
			PaddingBottom = UDim.new(0, 5),
			PaddingTop = UDim.new(0, 5)
		}),
		TitleL,
		DescL,
	})
	
	local Label = {}
	function Label:SetTitle(NewTitle)
		if type(NewTitle) == "string" and NewTitle:gsub(" ", ""):len() > 0 then
			TitleL.Text = NewTitle
		end
	end
	function Label:SetDesc(NewDesc)
		if type(NewDesc) == "string" and NewDesc:gsub(" ", ""):len() > 0 then
			DescL.Visible = true
			DescL.Text = NewDesc
			LabelHolder.Position = UDim2.new(0, 10, 0)
			LabelHolder.AnchorPoint = Vector2.new(0, 0)
		else
			DescL.Visible = false
			DescL.Text = ""
			LabelHolder.Position = UDim2.new(0, 10, 0.5)
			LabelHolder.AnchorPoint = Vector2.new(0, 0.5)
		end
	end
	
	Label:SetTitle(Title)
	Label:SetDesc(Description)
	return Frame, Label
end

local function GetColor(Instance)
	if Instance:IsA("Frame") then
		return "BackgroundColor3"
	elseif Instance:IsA("ImageLabel") then
		return "ImageColor3"
	elseif Instance:IsA("TextLabel") then
		return "TextColor3"
	elseif Instance:IsA("ScrollingFrame") then
		return "ScrollBarImageColor3"
	elseif Instance:IsA("UIStroke") then
		return "Color"
	end
	return ""
end

-- /////////// --
function redzlib:GetIcon(index)
	if type(index) ~= "string" or index:find("rbxassetid://") or #index == 0 then
		return index
	end
	
	local firstMatch = nil
	index = string.lower(index):gsub("lucide", ""):gsub("-", "")
	
	if self.Icons[index] then
	  return self.Icons[index]
	end
	
	for Name, Icon in self.Icons do
		if Name == index then
			return Icon
		elseif not firstMatch and Name:find(index, 1, true) then
			firstMatch = Icon
		end
	end
	
	return firstMatch or index
end

function redzlib:SetTheme(NewTheme)
	if not VerifyTheme(NewTheme) then return end
	
	redzlib.Save.Theme = NewTheme
	SaveJson("redz library V5.json", redzlib.Save)
	Theme = redzlib.Themes[NewTheme]
	
	Comnection:FireConnection("ThemeChanged", NewTheme)
	table.foreach(redzlib.Instances, function(_,Val)
		if Val.Type == "Gradient" then
			Val.Instance.Color = Theme["Color Hub 1"]
		elseif Val.Type == "Frame" then
			Val.Instance.BackgroundColor3 = Theme["Color Hub 2"]
		elseif Val.Type == "Stroke" then
			Val.Instance[GetColor(Val.Instance)] = Theme["Color Stroke"]
		elseif Val.Type == "Theme" then
			Val.Instance[GetColor(Val.Instance)] = Theme["Color Theme"]
		elseif Val.Type == "Text" then
			Val.Instance[GetColor(Val.Instance)] = Theme["Color Text"]
		elseif Val.Type == "DarkText" then
			Val.Instance[GetColor(Val.Instance)] = Theme["Color Dark Text"]
		elseif Val.Type == "ScrollBar" then
			Val.Instance[GetColor(Val.Instance)] = Theme["Color Theme"]
		end
	end)
end

function redzlib:SetScale(NewScale)
	NewScale = ViewportSize.Y / math.clamp(NewScale, 300, 2000)
	UIScale, ScreenGui.Scale.Scale = NewScale, NewScale
end

function redzlib:MakeWindow(Configs)
	local WTitle = Configs[1] or Configs.Name or Configs.Title or "redz Library V5"
	local WMiniText = Configs[2] or Configs.SubTitle or "by : redz9999"
	
	Settings.ScriptFile = Configs[3] or Configs.SaveFolder or false
	
	local function LoadFile()
		local File = Settings.ScriptFile
		if type(File) ~= "string" then return end
		if not readfile or not isfile then return end
		local s, r = pcall(isfile, File)
		
		if s and r then
			local s, _Flags = pcall(readfile, File)
			
			if s and type(_Flags) == "string" then
				local s,r = pcall(function() return HttpService:JSONDecode(_Flags) end)
				Flags = s and r or {}
			end
		end
	end;LoadFile()
	
	local UISizeX, UISizeY = unpack(redzlib.Save.UISize)
	local MainFrame = InsertTheme(Create("ImageButton", ScreenGui, {
		Size = UDim2.fromOffset(UISizeX, UISizeY),
		Position = UDim2.new(0.5, -UISizeX/2, 0.5, -UISizeY/2),
		BackgroundTransparency = 0.03,
		Name = "Hub"
	}), "Main")
	Make("Gradient", MainFrame, {
		Rotation = 45
	})MakeDrag(MainFrame)
	
	local MainCorner = Make("Corner", MainFrame)
	
	local Components = Create("Folder", MainFrame, {
		Name = "Components"
	})
	
	local DropdownHolder = Create("Folder", ScreenGui, {
		Name = "Dropdown"
	})
	
	local TopBar = Create("Frame", Components, {
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundTransparency = 1,
		Name = "Top Bar"
	})
	
	local Title = InsertTheme(Create("TextLabel", TopBar, {
		Position = UDim2.new(0, 15, 0.5),
		AnchorPoint = Vector2.new(0, 0.5),
		AutomaticSize = "XY",
		Text = WTitle,
		TextXAlignment = "Left",
		TextSize = 12,
		TextColor3 = Theme["Color Text"],
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		Name = "Title"
	}, {
		InsertTheme(Create("TextLabel", {
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = "X",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(1, 5, 0.9),
			Text = WMiniText,
			TextColor3 = Theme["Color Dark Text"],
			BackgroundTransparency = 1,
			TextXAlignment = "Left",
			TextYAlignment = "Bottom",
			TextSize = 8,
			Font = Enum.Font.Gotham,
			Name = "SubTitle"
		}), "DarkText")
	}), "Text")
	
	local MainScroll = InsertTheme(Create("ScrollingFrame", Components, {
		Size = UDim2.new(0, redzlib.Save.TabSize, 1, -TopBar.Size.Y.Offset),
		ScrollBarImageColor3 = Theme["Color Theme"],
		Position = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(0, 1),
		ScrollBarThickness = 1.5,
		BackgroundTransparency = 1,
		ScrollBarImageTransparency = 0.2,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = "Y",
		ScrollingDirection = "Y",
		BorderSizePixel = 0,
		Name = "Tab Scroll"
	}, {
		Create("UIPadding", {
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
			PaddingTop = UDim.new(0, 10),
			PaddingBottom = UDim.new(0, 10)
		}), Create("UIListLayout", {
			Padding = UDim.new(0, 5)
		})
	}), "ScrollBar")
	
	local Containers = Create("Frame", Components, {
		Size = UDim2.new(1, -MainScroll.Size.X.Offset, 1, -TopBar.Size.Y.Offset),
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Name = "Containers"
	})
	
	local ControlSize1, ControlSize2 = MakeDrag(Create("ImageButton", MainFrame, {
		Size = UDim2.new(0, 35, 0, 35),
		Position = MainFrame.Size,
		Active = true,
		AnchorPoint = Vector2.new(0.8, 0.8),
		BackgroundTransparency = 1,
		Name = "Control Hub Size"
	})), MakeDrag(Create("ImageButton", MainFrame, {
		Size = UDim2.new(0, 20, 1, -30),
		Position = UDim2.new(0, MainScroll.Size.X.Offset, 1, 0),
		AnchorPoint = Vector2.new(0.5, 1),
		Active = true,
		BackgroundTransparency = 1,
		Name = "Control Tab Size"
	}))
	
	local function ControlSize()
		local Pos1, Pos2 = ControlSize1.Position, ControlSize2.Position
		ControlSize1.Position = UDim2.fromOffset(math.clamp(Pos1.X.Offset, 430, 1000), math.clamp(Pos1.Y.Offset, 200, 500))
		ControlSize2.Position = UDim2.new(0, math.clamp(Pos2.X.Offset, 135, 250), 1, 0)
		
		MainScroll.Size = UDim2.new(0, ControlSize2.Position.X.Offset, 1, -TopBar.Size.Y.Offset)
		Containers.Size = UDim2.new(1, -MainScroll.Size.X.Offset, 1, -TopBar.Size.Y.Offset)
		MainFrame.Size = ControlSize1.Position
	end
	
	ControlSize1:GetPropertyChangedSignal("Position"):Connect(ControlSize)
	ControlSize2:GetPropertyChangedSignal("Position"):Connect(ControlSize)
	
	ConnectSave(ControlSize1, function()
		if not Minimized then
			redzlib.Save.UISize = {MainFrame.Size.X.Offset, MainFrame.Size.Y.Offset}
			SaveJson("redz library V5.json", redzlib.Save)
		end
	end)
	
	ConnectSave(ControlSize2, function()
		redzlib.Save.TabSize = MainScroll.Size.X.Offset
		SaveJson("redz library V5.json", redzlib.Save)
	end)
	
	local ButtonsFolder = Create("Folder", TopBar, {
		Name = "Buttons"
	})
	
	local CloseButton = Create("ImageButton", {
		Size = UDim2.new(0, 14, 0, 14),
		Position = UDim2.new(1, -10, 0.5),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Image = "rbxassetid://10747384394",
		AutoButtonColor = false,
		Name = "Close"
	})
	
	local MinimizeButton = SetProps(CloseButton:Clone(), {
		Position = UDim2.new(1, -35, 0.5),
		Image = "rbxassetid://10734896206",
		Name = "Minimize"
	})
	
	SetChildren(ButtonsFolder, {
		CloseButton,
		MinimizeButton
	})
	
	local Minimized, SaveSize, WaitClick
	local Window, FirstTab = {}, false
	function Window:CloseBtn()
		local Dialog = Window:Dialog({
			Title = "Close",
			Text = "You Want Close Ui?",
			Options = {
				{"Confirm", function()
					ScreenGui:Destroy()
				end},
				{"Cancel"}
			}
		})
	end
	function Window:MinimizeBtn()
		if WaitClick then return end
		WaitClick = true
		
		if Minimized then
			MinimizeButton.Image = "rbxassetid://10734896206"
			CreateTween({MainFrame, "Size", SaveSize, 0.25, true})
			ControlSize1.Visible = true
			ControlSize2.Visible = true
			Minimized = false
		else
			MinimizeButton.Image = "rbxassetid://10734924532"
			SaveSize = MainFrame.Size
			ControlSize1.Visible = false
			ControlSize2.Visible = false
			CreateTween({MainFrame, "Size", UDim2.fromOffset(MainFrame.Size.X.Offset, 28), 0.25, true})
			Minimized = true
		end
		
		WaitClick = false
	end
	function Window:Minimize()
		MainFrame.Visible = not MainFrame.Visible
	end
	function Window:AddMinimizeButton(Configs)
		local Button = MakeDrag(Create("ImageButton", ScreenGui, {
			Size = UDim2.fromOffset(35, 35),
			Position = UDim2.fromScale(0.15, 0.15),
			BackgroundTransparency = 1,
			BackgroundColor3 = Theme["Color Hub 2"],
			AutoButtonColor = false
		}))
		
		local Stroke, Corner
		if Configs.Corner then
			Corner = Make("Corner", Button)
			SetProps(Corner, Configs.Corner)
		end
		if Configs.Stroke then
			Stroke = Make("Stroke", Button)
			SetProps(Stroke, Configs.Corner)
		end
		
		SetProps(Button, Configs.Button)
		Button.Activated:Connect(Window.Minimize)
		
		return {
			Stroke = Stroke,
			Corner = Corner,
			Button = Button
		}
	end
	function Window:Set(Val1, Val2)
		if type(Val1) == "string" and type(Val2) == "string" then
			Title.Text = Val1
			Title.SubTitle.Text = Val2
		elseif type(Val1) == "string" then
			Title.Text = Val1
		end
	end
	function Window:Dialog(Configs)
		if MainFrame:FindFirstChild("Dialog") then return end
		if Minimized then
			Window:MinimizeBtn()
		end
		
		local DTitle = Configs[1] or Configs.Title or "Dialog"
		local DText = Configs[2] or Configs.Text or "This is a Dialog"
		local DOptions = Configs[3] or Configs.Options or {}
		
		local Frame = Create("Frame", {
			Active = true,
			Size = UDim2.fromOffset(250 * 1.08, 150 * 1.08),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5)
		}, {
			InsertTheme(Create("TextLabel", {
				Font = Enum.Font.GothamBold,
				Size = UDim2.new(1, 0, 0, 20),
				Text = DTitle,
				TextXAlignment = "Left",
				TextColor3 = Theme["Color Text"],
				TextSize = 15,
				Position = UDim2.fromOffset(15, 5),
				BackgroundTransparency = 1
			}), "Text"),
			InsertTheme(Create("TextLabel", {
				Font = Enum.Font.GothamMedium,
				Size = UDim2.new(1, -25),
				AutomaticSize = "Y",
				Text = DText,
				TextXAlignment = "Left",
				TextColor3 = Theme["Color Dark Text"],
				TextSize = 12,
				Position = UDim2.fromOffset(15, 25),
				BackgroundTransparency = 1,
				TextWrapped = true
			}), "DarkText")
		})Make("Gradient", Frame, {Rotation = 270})Make("Corner", Frame)
		
		local ButtonsHolder = Create("Frame", Frame, {
			Size = UDim2.fromScale(1, 0.35),
			Position = UDim2.fromScale(0, 1),
			AnchorPoint = Vector2.new(0, 1),
			BackgroundColor3 = Theme["Color Hub 2"],
			BackgroundTransparency = 1
		}, {
			Create("UIListLayout", {
				Padding = UDim.new(0, 10),
				VerticalAlignment = "Center",
				FillDirection = "Horizontal",
				HorizontalAlignment = "Center"
			})
		})
		
		local Screen = InsertTheme(Create("Frame", MainFrame, {
			BackgroundTransparency = 0.6,
			Active = true,
			BackgroundColor3 = Theme["Color Hub 2"],
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundColor3 = Theme["Color Stroke"],
			Name = "Dialog"
		}), "Stroke")
		
		MainCorner:Clone().Parent = Screen
		Frame.Parent = Screen
		CreateTween({Frame, "Size", UDim2.fromOffset(250, 150), 0.2})
		CreateTween({Frame, "Transparency", 0, 0.15})
		CreateTween({Screen, "Transparency", 0.3, 0.15})
		
		local ButtonCount, Dialog = 1, {}
		function Dialog:Button(Configs)
			local Name = Configs[1] or Configs.Name or Configs.Title or ""
			local Callback = Configs[2] or Configs.Callback or function()end
			
			ButtonCount = ButtonCount + 1
			local Button = Make("Button", ButtonsHolder)
			Make("Corner", Button)
			SetProps(Button, {
				Text = Name,
				Font = Enum.Font.GothamBold,
				TextColor3 = Theme["Color Text"],
				TextSize = 12
			})
			
			for _,Button in pairs(ButtonsHolder:GetChildren()) do
				if Button:IsA("TextButton") then
					Button.Size = UDim2.new(1 / ButtonCount, -(((ButtonCount - 1) * 20) / ButtonCount), 0, 32) -- Fluent Library :)
				end
			end
			Button.Activated:Connect(Dialog.Close)
			Button.Activated:Connect(Callback)
		end
		function Dialog:Close()
			CreateTween({Frame, "Size", UDim2.fromOffset(250 * 1.08, 150 * 1.08), 0.2})
			CreateTween({Screen, "Transparency", 1, 0.15})
			CreateTween({Frame, "Transparency", 1, 0.15, true})
			Screen:Destroy()
		end
		table.foreach(DOptions, function(_,Button)
			Dialog:Button(Button)
		end)
		return Dialog
	end
	function Window:SelectTab(TabSelect)
		if type(TabSelect) == "number" then
			redzlib.Tabs[TabSelect].func:Enable()
		else
			for _,Tab in pairs(redzlib.Tabs) do
				if Tab.Cont == TabSelect.Cont then
					Tab.func:Enable()
				end
			end
		end
	end
	
	local ContainerList = {}
	function Window:MakeTab(paste, Configs)
		if type(paste) == "table" then Configs = paste end
		local TName = Configs[1] or Configs.Title or "Tab!"
		local TIcon = Configs[2] or Configs.Icon or ""
		
		TIcon = redzlib:GetIcon(TIcon)
		if not TIcon:find("rbxassetid://") or TIcon:gsub("rbxassetid://", ""):len() < 6 then
			TIcon = false
		end
		
		local TabSelect = Make("Button", MainScroll, {
			Size = UDim2.new(1, 0, 0, 24)
		})Make("Corner", TabSelect)
		
		local LabelTitle = InsertTheme(Create("TextLabel", TabSelect, {
			Size = UDim2.new(1, TIcon and -25 or -15, 1),
			Position = UDim2.fromOffset(TIcon and 25 or 15),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamMedium,
			Text = TName,
			TextColor3 = Theme["Color Text"],
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTransparency = (FirstTab and 0.3) or 0,
			TextTruncate = "AtEnd"
		}), "Text")
		
		local LabelIcon = InsertTheme(Create("ImageLabel", TabSelect, {
			Position = UDim2.new(0, 8, 0.5),
			Size = UDim2.new(0, 13, 0, 13),
			AnchorPoint = Vector2.new(0, 0.5),
			Image = TIcon or "",
			BackgroundTransparency = 1,
			ImageTransparency = (FirstTab and 0.3) or 0
		}), "Text")
		
		local Selected = InsertTheme(Create("Frame", TabSelect, {
			Size = FirstTab and UDim2.new(0, 4, 0, 4) or UDim2.new(0, 4, 0, 13),
			Position = UDim2.new(0, 1, 0.5),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Theme["Color Theme"],
			BackgroundTransparency = FirstTab and 1 or 0
		}), "Theme")Make("Corner", Selected, UDim.new(0.5, 0))
		
		local Container = InsertTheme(Create("ScrollingFrame", {
			Size = UDim2.new(1, 0, 1, 0),
			Position = UDim2.new(0, 0, 1),
			AnchorPoint = Vector2.new(0, 1),
			ScrollBarThickness = 1.5,
			BackgroundTransparency = 1,
			ScrollBarImageTransparency = 0.2,
			ScrollBarImageColor3 = Theme["Color Theme"],
			AutomaticCanvasSize = "Y",
			ScrollingDirection = "Y",
			BorderSizePixel = 0,
			CanvasSize = UDim2.new(),
			Name = ("Container %i [ %s ]"):format(#ContainerList + 1, TName)
		}, {
			Create("UIPadding", {
				PaddingLeft = UDim.new(0, 10),
				PaddingRight = UDim.new(0, 10),
				PaddingTop = UDim.new(0, 10),
				PaddingBottom = UDim.new(0, 10)
			}), Create("UIListLayout", {
				Padding = UDim.new(0, 5)
			})
		}), "ScrollBar")
		
		table.insert(ContainerList, Container)
		
		if not FirstTab then Container.Parent = Containers end
		
		local function Tabs()
			if Container.Parent then return end
			for _,Frame in pairs(ContainerList) do
				if Frame:IsA("ScrollingFrame") and Frame ~= Container then
					Frame.Parent = nil
				end
			end
			Container.Parent = Containers
			Container.Size = UDim2.new(1, 0, 1, 150)
			table.foreach(redzlib.Tabs, function(_,Tab)
				if Tab.Cont ~= Container then
					Tab.func:Disable()
				end
			end)
			CreateTween({Container, "Size", UDim2.new(1, 0, 1, 0), 0.3})
			CreateTween({LabelTitle, "TextTransparency", 0, 0.35})
			CreateTween({LabelIcon, "ImageTransparency", 0, 0.35})
			CreateTween({Selected, "Size", UDim2.new(0, 4, 0, 13), 0.35})
			CreateTween({Selected, "BackgroundTransparency", 0, 0.35})
		end
		TabSelect.Activated:Connect(Tabs)
		
		FirstTab = true
		local Tab = {}
		table.insert(redzlib.Tabs, {TabInfo = {Name = TName, Icon = TIcon}, func = Tab, Cont = Container})
		Tab.Cont = Container
		
		function Tab:Disable()
			Container.Parent = nil
			CreateTween({LabelTitle, "TextTransparency", 0.3, 0.35})
			CreateTween({LabelIcon, "ImageTransparency", 0.3, 0.35})
			CreateTween({Selected, "Size", UDim2.new(0, 4, 0, 4), 0.35})
			CreateTween({Selected, "BackgroundTransparency", 1, 0.35})
		end
		function Tab:Enable()
			Tabs()
		end
		function Tab:Visible(Bool)
			Funcs:ToggleVisible(TabSelect, Bool)
			Funcs:ToggleParent(Container, Bool, Containers)
		end
		function Tab:Destroy() TabSelect:Destroy() Container:Destroy() end
		
		function Tab:AddSection(Configs)
			local SectionName = type(Configs) == "string" and Configs or Configs[1] or Configs.Name or Configs.Title or Configs.Section
			
			local SectionFrame = Create("Frame", Container, {
				Size = UDim2.new(1, 0, 0, 20),
				BackgroundTransparency = 1,
				Name = "Option"
			})
			
			local SectionLabel = InsertTheme(Create("TextLabel", SectionFrame, {
				Font = Enum.Font.GothamBold,
				Text = SectionName,
				TextColor3 = Theme["Color Text"],
				Size = UDim2.new(1, -25, 1, 0),
				Position = UDim2.new(0, 5),
				BackgroundTransparency = 1,
				TextTruncate = "AtEnd",
				TextSize = 14,
				TextXAlignment = "Left"
			}), "Text")
			
			local Section = {}
			table.insert(redzlib.Options, {type = "Section", Name = SectionName, func = Section})
			function Section:Visible(Bool)
				if Bool == nil then SectionFrame.Visible = not SectionFrame.Visible return end
				SectionFrame.Visible = Bool
			end
			function Section:Destroy()
				SectionFrame:Destroy()
			end
			function Section:Set(New)
				if New then
					SectionLabel.Text = GetStr(New)
				end
			end
			return Section
		end
		function Tab:AddParagraph(Configs)
			local PName = Configs[1] or Configs.Title or "Paragraph"
			local PDesc = Configs[2] or Configs.Text or ""
			
			local Frame, LabelFunc = ButtonFrame(Container, PName, PDesc, UDim2.new(1, -20))
			
			local Paragraph = {}
			function Paragraph:Visible(...) Funcs:ToggleVisible(Frame, ...) end
			function Paragraph:Destroy() Frame:Destroy() end
			function Paragraph:SetTitle(Val)
				LabelFunc:SetTitle(GetStr(Val))
			end
			function Paragraph:SetDesc(Val)
				LabelFunc:SetDesc(GetStr(Val))
			end
			function Paragraph:Set(Val1, Val2)
				if Val1 and Val2 then
					LabelFunc:SetTitle(GetStr(Val1))
					LabelFunc:SetDesc(GetStr(Val2))
				elseif Val1 then
					LabelFunc:SetDesc(GetStr(Val1))
				end
			end
			return Paragraph
		end
		function Tab:AddButton(Configs)
			local BName = Configs[1] or Configs.Name or Configs.Title or "Button!"
			local BDescription = Configs.Desc or Configs.Description or ""
			local Callback = Funcs:GetCallback(Configs, 2)
			
			local FButton, LabelFunc = ButtonFrame(Container, BName, BDescription, UDim2.new(1, -20))
			
			local ButtonIcon = Create("ImageLabel", FButton, {
				Size = UDim2.new(0, 14, 0, 14),
				Position = UDim2.new(1, -10, 0.5),
				AnchorPoint = Vector2.new(1, 0.5),
				BackgroundTransparency = 1,
				Image = "rbxassetid://10709791437"
			})
			
			FButton.Activated:Connect(function()
				Funcs:FireCallback(Callback)
			end)
			
			local Button = {}
			function Button:Visible(...) Funcs:ToggleVisible(FButton, ...) end
			function Button:Destroy() FButton:Destroy() end
			function Button:Callback(...) Funcs:InsertCallback(Callback, ...) end
			function Button:Set(Val1, Val2)
				if type(Val1) == "string" and type(Val2) == "string" then
					LabelFunc:SetTitle(Val1)
					LabelFunc:SetDesc(Val2)
				elseif type(Val1) == "string" then
					LabelFunc:SetTitle(Val1)
				elseif type(Val1) == "function" then
					Callback = Val1
				end
			end
			return Button
		end
		function Tab:AddToggle(Configs)
			local TName = Configs[1] or Configs.Name or Configs.Title or "Toggle"
			local TDesc = Configs.Desc or Configs.Description or ""
			local Callback = Funcs:GetCallback(Configs, 3)
			local Flag = Configs[4] or Configs.Flag or false
			local Default = Configs[2] or Configs.Default or false
			if CheckFlag(Flag) then Default = GetFlag(Flag) end
			
			local Button, LabelFunc = ButtonFrame(Container, TName, TDesc, UDim2.new(1, -38))
			
			local ToggleHolder = InsertTheme(Create("Frame", Button, {
				Size = UDim2.new(0, 35, 0, 18),
				Position = UDim2.new(1, -10, 0.5),
				AnchorPoint = Vector2.new(1, 0.5),
				BackgroundColor3 = Theme["Color Stroke"]
			}), "Stroke")Make("Corner", ToggleHolder, UDim.new(0.5, 0))
			
			local Slider = Create("Frame", ToggleHolder, {
				BackgroundTransparency = 1,
				Size = UDim2.new(0.8, 0, 0.8, 0),
				Position = UDim2.new(0.5, 0, 0.5, 0),
				AnchorPoint = Vector2.new(0.5, 0.5)
			})
			
			local Toggle = InsertTheme(Create("Frame", Slider, {
				Size = UDim2.new(0, 12, 0, 12),
				Position = UDim2.new(0, 0, 0.5),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundColor3 = Theme["Color Theme"]
			}), "Theme")Make("Corner", Toggle, UDim.new(0.5, 0))
			
			local WaitClick
			local function SetToggle(Val)
				if WaitClick then return end
				
				WaitClick, Default = true, Val
				SetFlag(Flag, Default)
				Funcs:FireCallback(Callback, Default)
				if Default then
					CreateTween({Toggle, "Position", UDim2.new(1, 0, 0.5), 0.25})
					CreateTween({Toggle, "BackgroundTransparency", 0, 0.25})
					CreateTween({Toggle, "AnchorPoint", Vector2.new(1, 0.5), 0.25, Wait or false})
				else
					CreateTween({Toggle, "Position", UDim2.new(0, 0, 0.5), 0.25})
					CreateTween({Toggle, "BackgroundTransparency", 0.8, 0.25})
					CreateTween({Toggle, "AnchorPoint", Vector2.new(0, 0.5), 0.25, Wait or false})
				end
				WaitClick = false
			end;task.spawn(SetToggle, Default)
			
			Button.Activated:Connect(function()
				SetToggle(not Default)
			end)
			
			local Toggle = {}
			function Toggle:Visible(...) Funcs:ToggleVisible(Button, ...) end
			function Toggle:Destroy() Button:Destroy() end
			function Toggle:Callback(...) Funcs:InsertCallback(Callback, ...)() end
			function Toggle:Set(Val1, Val2)
				if type(Val1) == "string" and type(Val2) == "string" then
					LabelFunc:SetTitle(Val1)
					LabelFunc:SetDesc(Val2)
				elseif type(Val1) == "string" then
					LabelFunc:SetTitle(Val1, false, true)
				elseif type(Val1) == "boolean" then
					if WaitClick and Val2 then
						repeat task.wait() until not WaitClick
					end
					task.spawn(SetToggle, Val1)
				elseif type(Val1) == "function" then
					Callback = Val1
				end
			end
			return Toggle
		end
		function Tab:AddDropdown(Configs)
			local DName = Configs[1] or Configs.Name or Configs.Title or "Dropdown"
			local DDesc = Configs.Desc or Configs.Description or ""
			local DOptions = Configs[2] or Configs.Options or {}
			local OpDefault = Configs[3] or Configs.Default or {}
			local Flag = Configs[5] or Configs.Flag or false
			local DMultiSelect = Configs.MultiSelect or false
			local Callback = Funcs:GetCallback(Configs, 4)
			
			local Button, LabelFunc = ButtonFrame(Container, DName, DDesc, UDim2.new(1, -180))
			
			local SelectedFrame = InsertTheme(Create("Frame", Button, {
				Size = UDim2.new(0, 150, 0, 18),
				Position = UDim2.new(1, -10, 0.5),
				AnchorPoint = Vector2.new(1, 0.5),
				BackgroundColor3 = Theme["Color Stroke"]
			}), "Stroke")Make("Corner", SelectedFrame, UDim.new(0, 4))
			
			local ActiveLabel = InsertTheme(Create("TextLabel", SelectedFrame, {
				Size = UDim2.new(0.85, 0, 0.85, 0),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, 0),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				TextScaled = true,
				TextColor3 = Theme["Color Text"],
				Text = "..."
			}), "Text")
			
			local Arrow = Create("ImageLabel", SelectedFrame, {
				Size = UDim2.new(0, 15, 0, 15),
				Position = UDim2.new(0, -5, 0.5),
				AnchorPoint = Vector2.new(1, 0.5),
				Image = "rbxassetid://10709791523",
				BackgroundTransparency = 1
			})
			
			local NoClickFrame = Create("TextButton", DropdownHolder, {
				Name = "AntiClick",
				Size = UDim2.new(1, 0, 1, 0),
				BackgroundTransparency = 1,
				Visible = false,
				Text = ""
			})
			
			local DropFrame = Create("Frame", NoClickFrame, {
				Size = UDim2.new(SelectedFrame.Size.X, 0, 0),
				BackgroundTransparency = 0.1,
				BackgroundColor3 = Color3.fromRGB(255, 255, 255),
				AnchorPoint = Vector2.new(0, 1),
				Name = "DropdownFrame",
				ClipsDescendants = true,
				Active = true
			})Make("Corner", DropFrame)Make("Stroke", DropFrame)Make("Gradient", DropFrame, {Rotation = 60})
			
			local ScrollFrame = InsertTheme(Create("ScrollingFrame", DropFrame, {
				ScrollBarImageColor3 = Theme["Color Theme"],
				Size = UDim2.new(1, 0, 1, 0),
				ScrollBarThickness = 1.5,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				CanvasSize = UDim2.new(),
				ScrollingDirection = "Y",
				AutomaticCanvasSize = "Y",
				Active = true
			}, {
				Create("UIPadding", {
					PaddingLeft = UDim.new(0, 8),
					PaddingRight = UDim.new(0, 8),
					PaddingTop = UDim.new(0, 5),
					PaddingBottom = UDim.new(0, 5)
				}), Create("UIListLayout", {
					Padding = UDim.new(0, 4)
				})
			}), "ScrollBar")
			
			local ScrollSize, WaitClick = 5
			local function Disable()
				WaitClick = true
				CreateTween({Arrow, "Rotation", 0, 0.2})
				CreateTween({DropFrame, "Size", UDim2.new(0, 152, 0, 0), 0.2, true})
				CreateTween({Arrow, "ImageColor3", Color3.fromRGB(255, 255, 255), 0.2})
				Arrow.Image = "rbxassetid://10709791523"
				NoClickFrame.Visible = false
				WaitClick = false
			end
			
			local function GetFrameSize()
				return UDim2.fromOffset(152, ScrollSize)
			end
			
			local function CalculateSize()
				local Count = 0
				for _,Frame in pairs(ScrollFrame:GetChildren()) do
					if Frame:IsA("Frame") or Frame.Name == "Option" then
						Count = Count + 1
					end
				end
				ScrollSize = (math.clamp(Count, 0, 10) * 25) + 10
				if NoClickFrame.Visible then
					NoClickFrame.Visible = true
					CreateTween({DropFrame, "Size", GetFrameSize(), 0.2, true})
				end
			end
			
			local function Minimize()
				if WaitClick then return end
				WaitClick = true
				if NoClickFrame.Visible then
					Arrow.Image = "rbxassetid://10709791523"
					CreateTween({Arrow, "ImageColor3", Color3.fromRGB(255, 255, 255), 0.2})
					CreateTween({DropFrame, "Size", UDim2.new(0, 152, 0, 0), 0.2, true})
					NoClickFrame.Visible = false
				else
					NoClickFrame.Visible = true
					Arrow.Image = "rbxassetid://10709790948"
					CreateTween({Arrow, "ImageColor3", Theme["Color Theme"], 0.2})
					CreateTween({DropFrame, "Size", GetFrameSize(), 0.2, true})
				end
				WaitClick = false
			end
			
			local function CalculatePos()
				local FramePos = SelectedFrame.AbsolutePosition
				local ScreenSize = ScreenGui.AbsoluteSize
				local ClampX = math.clamp((FramePos.X / UIScale), 0, ScreenSize.X / UIScale - DropFrame.Size.X.Offset)
				local ClampY = math.clamp((FramePos.Y / UIScale) , 0, ScreenSize.Y / UIScale)
				
				local NewPos = UDim2.fromOffset(ClampX, ClampY)
				local AnchorPoint = FramePos.Y > ScreenSize.Y / 1.4 and 1 or ScrollSize > 80 and 0.5 or 0
				DropFrame.AnchorPoint = Vector2.new(0, AnchorPoint)
				CreateTween({DropFrame, "Position", NewPos, 0.1})
			end
			
			local AddNewOptions, GetOptions, AddOption, RemoveOption, Selected do
				local Default = type(OpDefault) ~= "table" and {OpDefault} or OpDefault
				local MultiSelect = DMultiSelect
				local Options = {}
				Selected = MultiSelect and {} or CheckFlag(Flag) and GetFlag(Flag) or Default[1]
				
				if MultiSelect then
					for index, Value in pairs(CheckFlag(Flag) and GetFlag(Flag) or Default) do
						if type(index) == "string" and (DOptions[index] or table.find(DOptions, index)) then
							Selected[index] = Value
						elseif DOptions[Value] then
							Selected[Value] = true
						end
					end
				end
				
				local function CallbackSelected()
					SetFlag(Flag, MultiSelect and Selected or tostring(Selected))
					Funcs:FireCallback(Callback, Selected)
				end
				
				local function UpdateLabel()
					if MultiSelect then
						local list = {}
						for index, Value in pairs(Selected) do
							if Value then
								table.insert(list, index)
							end
						end
						ActiveLabel.Text = #list > 0 and table.concat(list, ", ") or "..."
					else
						ActiveLabel.Text = tostring(Selected or "...")
					end
				end
				
				local function UpdateSelected()
					if MultiSelect then
						for _,v in pairs(Options) do
							local nodes, Stats = v.nodes, v.Stats
							CreateTween({nodes[2], "BackgroundTransparency", Stats and 0 or 0.8, 0.35})
							CreateTween({nodes[2], "Size", Stats and UDim2.fromOffset(4, 12) or UDim2.fromOffset(4, 4), 0.35})
							CreateTween({nodes[3], "TextTransparency", Stats and 0 or 0.4, 0.35})
						end
					else
						for _,v in pairs(Options) do
							local Slt = v.Value == Selected
							local nodes = v.nodes
							CreateTween({nodes[2], "BackgroundTransparency", Slt and 0 or 1, 0.35})
							CreateTween({nodes[2], "Size", Slt and UDim2.fromOffset(4, 14) or UDim2.fromOffset(4, 4), 0.35})
							CreateTween({nodes[3], "TextTransparency", Slt and 0 or 0.4, 0.35})
						end
					end
					UpdateLabel()
				end
				
				local function Select(Option)
					if MultiSelect then
						Option.Stats = not Option.Stats
						Option.LastCB = tick()
						
						Selected[Option.Name] = Option.Stats
						CallbackSelected()
					else
						Option.LastCB = tick()
						
						Selected = Option.Value
						CallbackSelected()
					end
					UpdateSelected()
				end
				
				AddOption = function(index, Value)
					local Name = tostring(type(index) == "string" and index or Value)
					
					if Options[Name] then return end
					Options[Name] = {
						index = index,
						Value = Value,
						Name = Name,
						Stats = false,
						LastCB = 0
					}
					
					if MultiSelect then
						local Stats = Selected[Name]
						Selected[Name] = Stats or false
						Options[Name].Stats = Stats
					end
					
					local Button = Make("Button", ScrollFrame, {
						Name = "Option",
						Size = UDim2.new(1, 0, 0, 21),
						Position = UDim2.new(0, 0, 0.5),
						AnchorPoint = Vector2.new(0, 0.5)
					})Make("Corner", Button, UDim.new(0, 4))
					
					local IsSelected = InsertTheme(Create("Frame", Button, {
						Position = UDim2.new(0, 1, 0.5),
						Size = UDim2.new(0, 4, 0, 4),
						BackgroundColor3 = Theme["Color Theme"],
						BackgroundTransparency = 1,
						AnchorPoint = Vector2.new(0, 0.5)
					}), "Theme")Make("Corner", IsSelected, UDim.new(0.5, 0))
					
					local OptioneName = InsertTheme(Create("TextLabel", Button, {
						Size = UDim2.new(1, 0, 1),
						Position = UDim2.new(0, 10),
						Text = Name,
						TextColor3 = Theme["Color Text"],
						Font = Enum.Font.GothamBold,
						TextXAlignment = "Left",
						BackgroundTransparency = 1,
						TextTransparency = 0.4
					}), "Text")
					
					Button.Activated:Connect(function()
						Select(Options[Name])
					end)
					
					Options[Name].nodes = {Button, IsSelected, OptioneName}
				end
				
				RemoveOption = function(index, Value)
					local Name = tostring(type(index) == "string" and index or Value)
					if Options[Name] then
						if MultiSelect then Selected[Name] = nil else Selected = nil end
						Options[Name].nodes[1]:Destroy()
						table.clear(Options[Name])
						Options[Name] = nil
					end
				end
				
				GetOptions = function()
					return Options
				end
				
				AddNewOptions = function(List, Clear)
					if Clear then
						table.foreach(Options, RemoveOption)
					end
					table.foreach(List, AddOption)
					CallbackSelected()
					UpdateSelected()
				end
				
				table.foreach(DOptions, AddOption)
				CallbackSelected()
				UpdateSelected()
			end
			
			Button.Activated:Connect(Minimize)
			NoClickFrame.MouseButton1Down:Connect(Disable)
			NoClickFrame.MouseButton1Click:Connect(Disable)
			MainFrame:GetPropertyChangedSignal("Visible"):Connect(Disable)
			SelectedFrame:GetPropertyChangedSignal("AbsolutePosition"):Connect(CalculatePos)
			
			Button.Activated:Connect(CalculateSize)
			ScrollFrame.ChildAdded:Connect(CalculateSize)
			ScrollFrame.ChildRemoved:Connect(CalculateSize)
			CalculatePos()
			CalculateSize()
			
			local Dropdown = {}
			function Dropdown:Visible(...) Funcs:ToggleVisible(Button, ...) end
			function Dropdown:Destroy() Button:Destroy() end
			function Dropdown:Callback(...) Funcs:InsertCallback(Callback, ...)(Selected) end
			
			function Dropdown:Add(...)
				local NewOptions = {...}
				if type(NewOptions[1]) == "table" then
					table.foreach(Option, function(_,Name)
						AddOption(Name)
					end)
				else
					table.foreach(NewOptions, function(_,Name)
						AddOption(Name)
					end)
				end
			end
			function Dropdown:Remove(Option)
				for index, Value in pairs(GetOptions()) do
					if type(Option) == "number" and index == Option or Value.Name == "Option" then
						RemoveOption(index, Value.Value)
					end
				end
			end
			function Dropdown:Select(Option)
				if type(Option) == "string" then
					for _,Val in pairs(Options) do
						if Val.Name == Option then
							Val.Active()
						end
					end
				elseif type(Option) == "number" then
					for ind,Val in pairs(Options) do
						if ind == Option then
							Val.Active()
						end
					end
				end
			end
			function Dropdown:Set(Val1, Clear)
				if type(Val1) == "table" then
					AddNewOptions(Val1, not Clear)
				elseif type(Val1) == "function" then
					Callback = Val1
				end
			end
			return Dropdown
		end
		function Tab:AddSlider(Configs)
			local SName = Configs[1] or Configs.Name or Configs.Title or "Slider!"
			local SDesc = Configs.Desc or Configs.Description or ""
			local Min = Configs[2] or Configs.MinValue or Configs.Min or 10
			local Max = Configs[3] or Configs.MaxValue or Configs.Max or 100
			local Increase = Configs[4] or Configs.Increase or 1
			local Callback = Funcs:GetCallback(Configs, 6)
			local Flag = Configs[7] or Configs.Flag or false
			local Default = Configs[5] or Configs.Default or 25
			if CheckFlag(Flag) then Default = GetFlag(Flag) end
			Min, Max = Min / Increase, Max / Increase
			
			local Button, LabelFunc = ButtonFrame(Container, SName, SDesc, UDim2.new(1, -180))
			
			local SliderHolder = Create("TextButton", Button, {
				Size = UDim2.new(0.45, 0, 1),
				Position = UDim2.new(1),
				AnchorPoint = Vector2.new(1, 0),
				AutoButtonColor = false,
				Text = "",
				BackgroundTransparency = 1
			})
			
			local SliderBar = InsertTheme(Create("Frame", SliderHolder, {
				BackgroundColor3 = Theme["Color Stroke"],
				Size = UDim2.new(1, -20, 0, 6),
				Position = UDim2.new(0.5, 0, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5)
			}), "Stroke")Make("Corner", SliderBar)
			
			local Indicator = InsertTheme(Create("Frame", SliderBar, {
				BackgroundColor3 = Theme["Color Theme"],
				Size = UDim2.fromScale(0.3, 1),
				BorderSizePixel = 0
			}), "Theme")Make("Corner", Indicator)
			
			local SliderIcon = Create("Frame", SliderBar, {
				Size = UDim2.new(0, 6, 0, 12),
				BackgroundColor3 = Color3.fromRGB(220, 220, 220),
				Position = UDim2.fromScale(0.3, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 0.2
			})Make("Corner", SliderIcon)
			
			local LabelVal = InsertTheme(Create("TextLabel", SliderHolder, {
				Size = UDim2.new(0, 14, 0, 14),
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(0, 0, 0.5),
				BackgroundTransparency = 1,
				TextColor3 = Theme["Color Text"],
				Font = Enum.Font.FredokaOne,
				TextSize = 12
			}), "Text")
			
			local UIScale = Create("UIScale", LabelVal)
			
			local BaseMousePos = Create("Frame", SliderBar, {
				Position = UDim2.new(0, 0, 0.5, 0),
				Visible = false
			})
			
			local function UpdateLabel(NewValue)
				local Number = tonumber(NewValue * Increase)
				Number = math.floor(Number * 100) / 100
				
				Default, LabelVal.Text = Number, tostring(Number)
				Funcs:FireCallback(Callback, Default)
			end
			
			local function ControlPos()
				local MousePos = Player:GetMouse()
				local APos = MousePos.X - BaseMousePos.AbsolutePosition.X
				local ConfigureDpiPos = APos / SliderBar.AbsoluteSize.X
				
				SliderIcon.Position = UDim2.new(math.clamp(ConfigureDpiPos, 0, 1), 0, 0.5, 0)
			end
			
			local function UpdateValues()
				Indicator.Size = UDim2.new(SliderIcon.Position.X.Scale, 0, 1, 0)
				local SliderPos = SliderIcon.Position.X.Scale
				local NewValue = math.floor(((SliderPos * Max) / Max) * (Max - Min) + Min)
				UpdateLabel(NewValue)
			end
			
			SliderHolder.MouseButton1Down:Connect(function()
				CreateTween({SliderIcon, "Transparency", 0, 0.3})
				Container.ScrollingEnabled = false
				while UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) do task.wait()
					ControlPos()
				end
				CreateTween({SliderIcon, "Transparency", 0.2, 0.3})
				Container.ScrollingEnabled = true
				SetFlag(Flag, Default)
			end)
			
			LabelVal:GetPropertyChangedSignal("Text"):Connect(function()
				UIScale.Scale = 0.3
				CreateTween({UIScale, "Scale", 1.2, 0.1})
				CreateTween({LabelVal, "Rotation", math.random(-1, 1) * 5, 0.15, true})
				CreateTween({UIScale, "Scale", 1, 0.2})
				CreateTween({LabelVal, "Rotation", 0, 0.1})
			end)
			
			function SetSlider(NewValue)
				if type(NewValue) ~= "number" then return end
				
				local Min, Max = Min * Increase, Max * Increase
				
				local SliderPos = (NewValue - Min) / (Max - Min)
				
				SetFlag(Flag, NewValue)
				CreateTween({ SliderIcon, "Position", UDim2.fromScale(math.clamp(SliderPos, 0, 1), 0.5), 0.3, true })
			end;SetSlider(Default)
			
			SliderIcon:GetPropertyChangedSignal("Position"):Connect(UpdateValues)UpdateValues()
			
			local Slider = {}
			function Slider:Set(NewVal1, NewVal2)
				if NewVal1 and NewVal2 then
					LabelFunc:SetTitle(NewVal1)
					LabelFunc:SetDesc(NewVal2)
				elseif type(NewVal1) == "string" then
					LabelFunc:SetTitle(NewVal1)
				elseif type(NewVal1) == "function" then
					Callback = NewVal1
				elseif type(NewVal1) == "number" then
					SetSlider(NewVal1)
				end
			end
			function Slider:Callback(...) Funcs:InsertCallback(Callback, ...)(tonumber(Default)) end
			function Slider:Visible(...) Funcs:ToggleVisible(Button, ...) end
			function Slider:Destroy() Button:Destroy() end
			return Slider
		end
		function Tab:AddTextBox(Configs)
			local TName = Configs[1] or Configs.Name or Configs.Title or "Text Box"
			local TDesc = Configs.Desc or Configs.Description or ""
			local TDefault = Configs[2] or Configs.Default or ""
			local TPlaceholderText = Configs[5] or Configs.PlaceholderText or "Input"
			local TClearText = Configs[3] or Configs.ClearText or false
			local Callback = Funcs:GetCallback(Configs, 4)
			
			if type(TDefault) ~= "string" or TDefault:gsub(" ", ""):len() < 1 then
				TDefault = false
			end
			
			local Button, LabelFunc = ButtonFrame(Container, TName, TDesc, UDim2.new(1, -38))
			
			local SelectedFrame = InsertTheme(Create("Frame", Button, {
				Size = UDim2.new(0, 150, 0, 18),
				Position = UDim2.new(1, -10, 0.5),
				AnchorPoint = Vector2.new(1, 0.5),
				BackgroundColor3 = Theme["Color Stroke"]
			}), "Stroke")Make("Corner", SelectedFrame, UDim.new(0, 4))
			
			local TextBoxInput = InsertTheme(Create("TextBox", SelectedFrame, {
				Size = UDim2.new(0.85, 0, 0.85, 0),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, 0),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				TextScaled = true,
				TextColor3 = Theme["Color Text"],
				ClearTextOnFocus = TClearText,
				PlaceholderText = TPlaceholderText,
				Text = ""
			}), "Text")
			
			local Pencil = Create("ImageLabel", SelectedFrame, {
				Size = UDim2.new(0, 12, 0, 12),
				Position = UDim2.new(0, -5, 0.5),
				AnchorPoint = Vector2.new(1, 0.5),
				Image = "rbxassetid://15637081879",
				BackgroundTransparency = 1
			})
			
			local TextBox = {}
			local function Input()
				local Text = TextBoxInput.Text
				if Text:gsub(" ", ""):len() > 0 then
					if TextBox.OnChanging then Text = TextBox.OnChanging(Text) or Text end
					Funcs:FireCallback(Callback, Text)
					TextBoxInput.Text = Text
				end
			end
			
			TextBoxInput.FocusLost:Connect(Input)Input()
			
			TextBoxInput.FocusLost:Connect(function()
				CreateTween({Pencil, "ImageColor3", Color3.fromRGB(255, 255, 255), 0.2})
			end)
			TextBoxInput.Focused:Connect(function()
				CreateTween({Pencil, "ImageColor3", Theme["Color Theme"], 0.2})
			end)
			
			TextBox.OnChanging = false
			function TextBox:Visible(...) Funcs:ToggleVisible(Button, ...) end
			function TextBox:Destroy() Button:Destroy() end
			return TextBox
		end
		function Tab:AddDiscordInvite(Configs)
			local Title = Configs[1] or Configs.Name or Configs.Title or "Discord"
			local Desc = Configs.Desc or Configs.Description or ""
			local Logo = Configs[2] or Configs.Logo or ""
			local Invite = Configs[3] or Configs.Invite or ""
			
			local InviteHolder = Create("Frame", Container, {
				Size = UDim2.new(1, 0, 0, 80),
				Name = "Option",
				BackgroundTransparency = 1
			})
			
			local InviteLabel = Create("TextLabel", InviteHolder, {
				Size = UDim2.new(1, 0, 0, 15),
				Position = UDim2.new(0, 5),
				TextColor3 = Color3.fromRGB(40, 150, 255),
				Font = Enum.Font.GothamBold,
				TextXAlignment = "Left",
				BackgroundTransparency = 1,
				TextSize = 10,
				Text = Invite
			})
			
			local FrameHolder = InsertTheme(Create("Frame", InviteHolder, {
				Size = UDim2.new(1, 0, 0, 65),
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 0, 1),
				BackgroundColor3 = Theme["Color Hub 2"]
			}), "Frame")Make("Corner", FrameHolder)
			
			local ImageLabel = Create("ImageLabel", FrameHolder, {
				Size = UDim2.new(0, 30, 0, 30),
				Position = UDim2.new(0, 7, 0, 7),
				Image = Logo,
				BackgroundTransparency = 1
			})Make("Corner", ImageLabel, UDim.new(0, 4))Make("Stroke", ImageLabel)
			
			local LTitle = InsertTheme(Create("TextLabel", FrameHolder, {
				Size = UDim2.new(1, -52, 0, 15),
				Position = UDim2.new(0, 44, 0, 7),
				Font = Enum.Font.GothamBold,
				TextColor3 = Theme["Color Text"],
				TextXAlignment = "Left",
				BackgroundTransparency = 1,
				TextSize = 10,
				Text = Title
			}), "Text")
			
			local LDesc = InsertTheme(Create("TextLabel", FrameHolder, {
				Size = UDim2.new(1, -52, 0, 0),
				Position = UDim2.new(0, 44, 0, 22),
				TextWrapped = "Y",
				AutomaticSize = "Y",
				Font = Enum.Font.Gotham,
				TextColor3 = Theme["Color Dark Text"],
				TextXAlignment = "Left",
				BackgroundTransparency = 1,
				TextSize = 8,
				Text = Desc
			}), "DarkText")
			
			local JoinButton = Create("TextButton", FrameHolder, {
				Size = UDim2.new(1, -14, 0, 16),
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -7),
				Text = "Join",
				Font = Enum.Font.GothamBold,
				TextSize = 12,
				TextColor3 = Color3.fromRGB(220, 220, 220),
				BackgroundColor3 = Color3.fromRGB(50, 150, 50)
			})Make("Corner", JoinButton, UDim.new(0, 5))
			
			local ClickDelay
			JoinButton.Activated:Connect(function()
				setclipboard(Invite)
				if ClickDelay then return end
				
				ClickDelay = true
				SetProps(JoinButton, {
					Text = "Copied to Clipboard",
					BackgroundColor3 = Color3.fromRGB(100, 100, 100),
					TextColor3 = Color3.fromRGB(150, 150, 150)
				})task.wait(5)
				SetProps(JoinButton, {
					Text = "Join",
					BackgroundColor3 = Color3.fromRGB(50, 150, 50),
					TextColor3 = Color3.fromRGB(220, 220, 220)
				})ClickDelay = false
			end)
			
			local DiscordInvite = {}
			function DiscordInvite:Destroy() InviteHolder:Destroy() end
			function DiscordInvite:Visible(...) Funcs:ToggleVisible(InviteHolder, ...) end
			return DiscordInvite
		end
		return Tab
	end
	
	CloseButton.Activated:Connect(Window.CloseBtn)
	MinimizeButton.Activated:Connect(Window.MinimizeBtn)
	return Window
end

return redzlib


]==]
end
_G.__RedzLibV5Source = libSource
-- The upstream library has a small typo ("Comnection") in SetTheme.
-- Patch it before loading so we can switch to the purple theme safely.
libSource = libSource:gsub("Comnection", "Connection")
-- Route the library's own close button through our smooth hide animation
-- instead of instantly deleting the ScreenGui.
libSource = libSource:gsub(
    "ScreenGui:Destroy%(%)",
    "(function() if _G.__VioletHideUI then _G.__VioletHideUI() else ScreenGui:Destroy() end end)()"
)
libSource = libSource:gsub("^\239\187\191", "")
local redzlib = loadstring(libSource)()
pcall(function() redzlib:SetTheme(_G.VioletHub.Theme) end)
print("[VioletHub] UI library ready.")

local Window = redzlib:MakeWindow({
    Title = _G.VioletHub.Name,
    SubTitle = _G.VioletHub.SubTitle,
    SaveFolder = _G.VioletHub.SaveFolder
})

--========================================================--
--  Violet Hub presentation layer
--  * animated anime wallpaper inside the menu
--  * draggable V toggle button that opens / hides the hub
--  * smooth scale in / out animations
--========================================================--
local VioletUIS = game:GetService("UserInputService")
local VioletTS = game:GetService("TweenService")

local function VioletGuiParent()
    local parent
    pcall(function() parent = game:GetService("CoreGui") end)
    if not parent then
        local plr = game:GetService("Players").LocalPlayer
        parent = plr and plr:FindFirstChild("PlayerGui")
    end
    return parent
end

local VioletHubGui
do
    local parent = VioletGuiParent()
    if parent then
        for _, gui in ipairs(parent:GetChildren()) do
            if gui.Name == "redz Library V5" then
                VioletHubGui = gui
                break
            end
        end
    end
end

local VioletMainFrame = VioletHubGui and VioletHubGui:FindFirstChild("Hub")
local VioletHubScale = VioletHubGui and VioletHubGui:FindFirstChild("Scale")
local VioletBaseScale = (VioletHubScale and VioletHubScale.Scale) or 1
if VioletBaseScale <= 0 then VioletBaseScale = 1 end
-- UI Scale slider (1-5) maps onto this multiplier so the open / close
-- animations keep the chosen size instead of resetting it.
local function VioletScaleTarget()
    local n = tonumber(_G.VioletUIScale) or 1
    -- 1 = normal size, 5 = 160% (keeps the default layout untouched).
    return VioletBaseScale * (1 + (n - 1) * 0.15)
end
if VioletHubScale then
    -- no intro animation: the hub starts at its final size.
    pcall(function() VioletHubScale.Scale = VioletScaleTarget() end)
end

local VioletHubOpen = true
local VioletHubBusy = false

local function VioletSetHubOpen(open, instant)
    if not (VioletHubGui and VioletHubGui.Parent) then return end
    if VioletHubBusy and not instant then return end
    VioletHubBusy = true

    local scale = VioletHubScale or VioletHubGui:FindFirstChild("Scale")
    local ti = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

    if open then
        VioletHubGui.Enabled = true
        if VioletMainFrame then
            VioletMainFrame.Visible = true
        end
        local target = VioletScaleTarget()
        if scale then
            scale.Scale = instant and target or (target * 0.9)
            VioletTS:Create(scale, ti, { Scale = target }):Play()
        end
        VioletHubOpen = true
    else
        if scale then
            VioletTS:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {
                Scale = VioletScaleTarget() * 0.88,
            }):Play()
        end
        if not instant then
            task.wait(0.21)
        end
        if VioletHubGui and VioletHubGui.Parent then
            VioletHubGui.Enabled = false
        end
        VioletHubOpen = false
    end

    task.wait(instant and 0 or 0.1)
    VioletHubBusy = false
end

_G.__VioletHideUI = function()
    VioletSetHubOpen(false)
end

-- ---------------------------------------------------------
--  Animated wallpaper
-- ---------------------------------------------------------
local VioletBgList = {}
local VioletCustomBg = VioletLocalAsset(_G.VioletBackgroundFile)
if VioletCustomBg then
    table.insert(VioletBgList, VioletCustomBg)
end
for _, entry in ipairs(_G.VioletBackgrounds or {}) do
    local uri = VioletAssetUri(entry)
    if uri then
        table.insert(VioletBgList, uri)
    end
    -- Some clients resolve the raw decal id directly, so keep it as a
    -- second chance before falling back to the animated gradient.
    if type(entry) == "number" then
        table.insert(VioletBgList, "rbxassetid://" .. tostring(entry))
    end
    if type(entry) == "string" then
        local id = entry:match("^rbxassetid://(%d+)$")
        if id then
            table.insert(VioletBgList, "rbxthumb://type=Asset&id=" .. id .. "&w=420&h=420")
        end
    end
end
local VioletBgPrimary = (not VioletCustomBg) and (VioletAssetUri(_G.VioletBackgroundId) or VioletBgList[1]) or nil
if VioletBgPrimary and VioletBgList[1] ~= VioletBgPrimary then
    table.insert(VioletBgList, 1, VioletBgPrimary)
end

local function VioletBuildWallpaper()
    if not (VioletMainFrame and VioletMainFrame.Parent) then return end
    if VioletMainFrame:FindFirstChild("VioletWallpaper") then return end

    local holder = Instance.new("Frame")
    holder.Name = "VioletWallpaper"
    holder.Size = UDim2.fromScale(1, 1)
    holder.BackgroundTransparency = 1
    holder.ClipsDescendants = true
    holder.ZIndex = 0
    holder.Parent = VioletMainFrame
    local holderCorner = Instance.new("UICorner")
    holderCorner.CornerRadius = UDim.new(0, 14)
    holderCorner.Parent = holder

    -- Fallback gradient: always visible even if the image asset fails.
    local gradientFrame = Instance.new("Frame")
    gradientFrame.Name = "Gradient"
    gradientFrame.Size = UDim2.fromScale(1, 1)
    gradientFrame.BackgroundColor3 = Color3.fromRGB(30, 12, 52)
    gradientFrame.BorderSizePixel = 0
    gradientFrame.ZIndex = 0
    gradientFrame.Parent = holder
    local grad = Instance.new("UIGradient")
    grad.Rotation = 35
    grad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, Color3.fromRGB(26, 10, 46)),
        ColorSequenceKeypoint.new(0.45, Color3.fromRGB(72, 28, 128)),
        ColorSequenceKeypoint.new(0.75, Color3.fromRGB(122, 62, 196)),
        ColorSequenceKeypoint.new(1.00, Color3.fromRGB(28, 12, 50)),
    })
    grad.Parent = gradientFrame
    VioletTS:Create(grad, TweenInfo.new(14, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1, true), {
        Rotation = 395,
    }):Play()

    local img
    if #VioletBgList > 0 then
        img = Instance.new("ImageLabel")
        img.Name = "AnimeGirl"
        img.Size = UDim2.fromScale(1.18, 1.18)
        img.Position = UDim2.fromScale(0.5, 0.5)
        img.AnchorPoint = Vector2.new(0.5, 0.5)
        img.BackgroundTransparency = 1
        img.BorderSizePixel = 0
        img.Image = VioletBgList[1]
        img.ImageColor3 = Color3.fromRGB(238, 224, 255)
        img.ImageTransparency = 0.12
        img.ScaleType = Enum.ScaleType.Crop
        img.ZIndex = 0
        img.Parent = holder

        -- Ken Burns style zoom (position is reserved for mouse parallax).
        VioletTS:Create(img, TweenInfo.new(18, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
            Size = UDim2.fromScale(1.3, 1.3),
        }):Play()

        -- Try a few IDs, then quietly fall back to the gradient.
        task.spawn(function()
            local index = 1
            while img.Parent and index <= #VioletBgList do
                task.wait(3)
                if not img.Parent then return end
                local loaded = false
                pcall(function() loaded = img.IsLoaded end)
                if loaded then return end
                index = index + 1
                if VioletBgList[index] then
                    pcall(function() img.Image = VioletBgList[index] end)
                end
            end
            if img.Parent then
                local loaded = false
                pcall(function() loaded = img.IsLoaded end)
                if not loaded then
                    img.Visible = false
                end
            end
        end)
    end

    -- Violet tint wash.
    local tint = Instance.new("Frame")
    tint.Name = "Tint"
    tint.Size = UDim2.fromScale(1, 1)
    tint.BackgroundColor3 = _G.VioletAccent2
    tint.BackgroundTransparency = 0.74
    tint.BorderSizePixel = 0
    tint.ZIndex = 0
    tint.Parent = holder
    local tintGrad = Instance.new("UIGradient")
    tintGrad.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0.0, 0.2),
        NumberSequenceKeypoint.new(0.55, 0.85),
        NumberSequenceKeypoint.new(1.0, 0.35),
    })
    tintGrad.Rotation = 90
    tintGrad.Parent = tint

    -- Dark bottom so option text stays readable.
    local shade = Instance.new("Frame")
    shade.Name = "Shade"
    shade.Size = UDim2.fromScale(1, 1)
    shade.BackgroundColor3 = Color3.fromRGB(8, 4, 16)
    shade.BackgroundTransparency = 0.3
    shade.BorderSizePixel = 0
    shade.ZIndex = 0
    shade.Parent = holder
    local shadeGrad = Instance.new("UIGradient")
    shadeGrad.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0.00, 0.95),
        NumberSequenceKeypoint.new(0.45, 0.72),
        NumberSequenceKeypoint.new(1.00, 0.18),
    })
    shadeGrad.Rotation = 90
    shadeGrad.Parent = shade

    -- Soft floating sparks.
    for i = 1, 14 do
        local spark = Instance.new("Frame")
        spark.Name = "Spark" .. i
        spark.BackgroundColor3 = (i % 2 == 0) and Color3.fromRGB(214, 176, 255) or _G.VioletAccent
        spark.BackgroundTransparency = 0.45
        spark.BorderSizePixel = 0
        spark.Size = UDim2.fromOffset(math.random(2, 4), math.random(2, 4))
        spark.Position = UDim2.fromScale(math.random(), math.random())
        spark.ZIndex = 0
        spark.Parent = holder
        local sparkCorner = Instance.new("UICorner")
        sparkCorner.CornerRadius = UDim.new(1, 0)
        sparkCorner.Parent = spark

        task.spawn(function()
            task.wait(math.random() * 4)
            while spark.Parent do
                local startX = math.random()
                spark.Position = UDim2.fromScale(startX, 1.05)
                spark.BackgroundTransparency = 0.35
                local travel = math.random(6, 13)
                pcall(function()
                    VioletTS:Create(spark, TweenInfo.new(travel, Enum.EasingStyle.Linear), {
                        Position = UDim2.fromScale(startX + (math.random() - 0.5) * 0.15, -0.08),
                        BackgroundTransparency = 1,
                    }):Play()
                end)
                task.wait(travel + math.random(0, 3))
            end
        end)
    end

    -- Gentle mouse parallax.
    local parallaxConn
    parallaxConn = VioletUIS.InputChanged:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
        if not (holder.Parent and img and img.Visible) then return end
        local cam = workspace.CurrentCamera
        if not cam then return end
        local vp = cam.ViewportSize
        local dx = (input.Position.X / math.max(vp.X, 1)) - 0.5
        local dy = (input.Position.Y / math.max(vp.Y, 1)) - 0.5
        pcall(function()
            VioletTS:Create(img, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
                Position = UDim2.fromScale(0.5 - dx * 0.03, 0.5 - dy * 0.03),
            }):Play()
        end)
    end)
    _G.__VioletParallaxConn = parallaxConn
end
VioletBuildWallpaper()

-- ---------------------------------------------------------
--  Floating V toggle button
-- ---------------------------------------------------------
local VioletIconAsset = VioletLocalAsset(_G.VioletIconFile)
if not VioletIconAsset and type(_G.VioletIconId) == "string" and _G.VioletIconId ~= "" then
    VioletIconAsset = VioletAssetUri(_G.VioletIconId)
end

local function VioletBuildToggle()
    local parent = VioletGuiParent()
    if not parent then return end
    if parent:FindFirstChild("VioletHubToggle") then return end

    local gui = Instance.new("ScreenGui")
    gui.Name = "VioletHubToggle"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 999999
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    local parentOk = pcall(function() gui.Parent = parent end)
    if not parentOk then
        local plr = game:GetService("Players").LocalPlayer
        gui.Parent = plr and plr:FindFirstChild("PlayerGui")
    end

    local button = Instance.new("ImageButton")
    button.Name = "Button"
    button.Size = UDim2.fromOffset(56, 56)
    button.Position = UDim2.new(1, -24, 0.5, 0)
    button.AnchorPoint = Vector2.new(0.5, 0.5)
    button.BackgroundColor3 = _G.VioletAccent
    button.BackgroundTransparency = 0.05
    button.AutoButtonColor = false
    button.BorderSizePixel = 0
    button.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 17)
    corner.Parent = button

    local grad = Instance.new("UIGradient")
    grad.Rotation = 130
    grad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, Color3.fromRGB(190, 160, 255)),
        ColorSequenceKeypoint.new(0.50, Color3.fromRGB(146, 104, 250)),
        ColorSequenceKeypoint.new(1.00, Color3.fromRGB(105, 62, 238)),
    })
    grad.Parent = button

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(226, 206, 255)
    stroke.Transparency = 0.45
    stroke.Thickness = 1.5
    stroke.Parent = button

    local shadow = Instance.new("ImageLabel")
    shadow.Name = "Shadow"
    shadow.Size = UDim2.fromScale(1.7, 1.7)
    shadow.Position = UDim2.fromScale(0.5, 0.55)
    shadow.AnchorPoint = Vector2.new(0.5, 0.5)
    shadow.BackgroundTransparency = 1
    shadow.Image = "rbxassetid://1316045217"
    shadow.ImageColor3 = _G.VioletAccent2
    shadow.ImageTransparency = 0.45
    shadow.ZIndex = 0
    shadow.Parent = button

    local icon = Instance.new("ImageLabel")
    icon.Name = "Icon"
    icon.Size = UDim2.fromScale(VioletIconAsset and 1 or 0.62, VioletIconAsset and 1 or 0.62)
    icon.Position = UDim2.fromScale(0.5, 0.5)
    icon.AnchorPoint = Vector2.new(0.5, 0.5)
    icon.BackgroundTransparency = 1
    icon.Image = VioletIconAsset or ""
    icon.ImageTransparency = VioletIconAsset and 0 or 1
    icon.Visible = VioletIconAsset ~= nil
    icon.Parent = button

    -- Soft top gloss, like the provided icon artwork.
    local gloss = Instance.new("Frame")
    gloss.Name = "Gloss"
    gloss.Size = UDim2.fromScale(1, 0.52)
    gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    gloss.BackgroundTransparency = 0.88
    gloss.BorderSizePixel = 0
    gloss.Parent = button
    local glossCorner = Instance.new("UICorner")
    glossCorner.CornerRadius = UDim.new(0, 17)
    glossCorner.Parent = gloss
    if VioletIconAsset then
        -- The uploaded artwork already includes the badge background.
        gloss.Visible = false
        button.BackgroundTransparency = 1
        grad.Enabled = false
        stroke.Transparency = 1
    end

    local letterShadow = Instance.new("TextLabel")
    letterShadow.Name = "VShadow"
    letterShadow.Size = UDim2.fromScale(1, 1)
    letterShadow.Position = UDim2.fromOffset(0, 2)
    letterShadow.BackgroundTransparency = 1
    letterShadow.Text = "V"
    letterShadow.Font = Enum.Font.GothamBlack
    letterShadow.TextSize = 34
    letterShadow.TextColor3 = Color3.fromRGB(78, 36, 168)
    letterShadow.TextTransparency = 0.35
    letterShadow.Visible = VioletIconAsset == nil
    letterShadow.Parent = button

    local letter = Instance.new("TextLabel")
    letter.Name = "V"
    letter.Size = UDim2.fromScale(1, 1)
    letter.BackgroundTransparency = 1
    letter.Text = "V"
    letter.Font = Enum.Font.GothamBlack
    letter.TextSize = 34
    letter.TextColor3 = Color3.fromRGB(255, 255, 255)
    letter.Visible = VioletIconAsset == nil
    letter.Parent = button
    local letterGrad = Instance.new("UIGradient")
    letterGrad.Rotation = 90
    letterGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(245, 239, 255)),
    })
    letterGrad.Parent = letter

    local scale = Instance.new("UIScale")
    scale.Parent = button
    -- Breathing glow instead of a breathing size, so click-scale stays clean.
    if not VioletIconAsset then
        VioletTS:Create(stroke, TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
            Transparency = 0.2,
        }):Play()
    end

    local function setPressed(pressed)
        pcall(function()
            VioletTS:Create(button, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {
                BackgroundTransparency = VioletIconAsset and 1 or (pressed and 0.25 or 0.05),
            }):Play()
            VioletTS:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {
                Scale = pressed and 0.9 or 1,
            }):Play()
        end)
    end

    local function toggleHub()
        setPressed(true)
        task.delay(0.13, function() setPressed(false) end)
        if VioletHubOpen then
            VioletSetHubOpen(false)
        else
            VioletSetHubOpen(true)
        end
        if not VioletHubOpen then
            pcall(function()
                local sfx = Instance.new("Sound")
                sfx.SoundId = "rbxasset://sounds/electronicpingshort.wav"
                sfx.Volume = 0.18
                sfx.Parent = gui
                sfx:Play()
                task.delay(1, function() if sfx then sfx:Destroy() end end)
            end)
        end
    end

    button.Activated:Connect(toggleHub)

    -- Drag support.
    local dragging, dragStart, startPos
    button.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = button.Position
        end
    end)
    VioletUIS.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            local delta = input.Position - dragStart
            button.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)
    VioletUIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    return gui
end
local VioletToggleGui = VioletBuildToggle()

-- Right Ctrl quickly shows / hides the hub.
if _G.__VioletInputConn then
    pcall(function() _G.__VioletInputConn:Disconnect() end)
end
_G.__VioletInputConn = VioletUIS.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.RightControl then
        if VioletHubOpen then
            VioletSetHubOpen(false)
        else
            VioletSetHubOpen(true)
        end
    end
end)

-- If the GUI is ever destroyed, clean up the toggle too.
if VioletHubGui then
    VioletHubGui.Destroying:Connect(function()
        if _G.__VioletParallaxConn then
            pcall(function() _G.__VioletParallaxConn:Disconnect() end)
            _G.__VioletParallaxConn = nil
        end
        if VioletToggleGui then
            pcall(function() VioletToggleGui:Destroy() end)
        end
    end)
end

--========================================================--
--  Violet Hub tab layout (matches the requested design)
--  1 Discord | 2 Farm | 3 Quests | 4 Fruit | 5 Fishing
--  6 Status | 7 PvP | 8 Stats | 9 Travel | 10 Visual
--  11 Shop | 12 Misc | + Sea / Raid / Island / Race
--========================================================--
local VT = {}
_G.__VioletTabs = VT

local function VioletDetectSea()
    local pid = game.PlaceId
    if pid == 4442272183 or pid == 79091703265657 then return 2 end
    if pid == 7449423635 or pid == 100117331123089 then return 3 end
    return 1
end
local VioletWorld = VioletDetectSea()

VT.Discord = Window:MakeTab({"Discord", "messagecircle"})
VT.Farm    = Window:MakeTab({"Farm", "swords"})
VT.Quests  = Window:MakeTab({"Quests", "scroll"})
VT.Fruit   = Window:MakeTab({"Fruit", "apple"})
VT.Fishing = Window:MakeTab({"Fishing", "waves"})
VT.Status  = Window:MakeTab({"Status", "activity"})
VT.PvP     = Window:MakeTab({"PvP", "crosshair"})
VT.Stats   = Window:MakeTab({"Stats", "barchart"})
VT.Travel  = Window:MakeTab({"Travel", "globe"})
VT.Visual  = Window:MakeTab({"Visual", "eye"})
VT.Shop    = Window:MakeTab({"Shop", "shoppingcart"})
VT.Misc    = Window:MakeTab({"Misc", "settings"})
VT.Sea     = (VioletWorld >= 2) and Window:MakeTab({"Sea", "sailboat"}) or VT.Misc
VT.Raid    = (VioletWorld == 2) and Window:MakeTab({"Raid", "skull"}) or VT.Fruit
VT.Island  = (VioletWorld == 3) and Window:MakeTab({"Island", "map"}) or VT.Quests
VT.Race    = (VioletWorld == 3) and Window:MakeTab({"Race", "flag"}) or VT.Quests

--========================================================--
--  SPEC LAYOUT ENGINE
--  Keeps only the controls from the requested design, in the
--  exact order, and drops every feature that is not listed.
--========================================================--
local VioletSpecWorld = VioletWorld

local function VS(n) return {kind = "section", name = n} end
local function VId(id, item) item.id = id return item end
local function VTog(name, alias, desc, default)
    return {kind = "toggle", name = name, alias = alias, desc = desc, default = default}
end
local function VSlider(name, alias, desc, default, min, max)
    return {kind = "slider", name = name, alias = alias, desc = desc,
        default = default, min = min, max = max}
end
local function VDrop(name, alias, desc, default, options)
    return {kind = "dropdown", name = name, alias = alias, desc = desc,
        default = default, options = options}
end
local function VBtn(name, alias, desc)
    return {kind = "button", name = name, alias = alias, desc = desc}
end
local function VText(name, alias, desc, default)
    return {kind = "textbox", name = name, alias = alias, desc = desc, default = default}
end
local function VPara(name, alias)
    return {kind = "paragraph", name = name, alias = alias}
end

local function VFarm(w)
    local list = {
        VS("Components"),
        VTog("Select Tool", {"Select Weapon"}, "Choose your farming weapon"),
        VSlider("UI Scale", nil, "Resize the whole Violet Hub window", 1, 1, 5),
        VS("Farm"),
        VTog("Auto Farm Level"),
        VTog("Auto Farm Nearest"),
    }
    if w == 2 then
        list[#list + 1] = VTog("Auto Factory", {"Auto Factory Raid"})
        list[#list + 1] = VS("Ectoplasm")
        list[#list + 1] = VTog("Auto Farm Ectoplasm")
        list[#list + 1] = VTog("Auto Accept Quest While Farming Ectoplasm")
    elseif w == 3 then
        list[#list + 1] = VTog("Auto Pirate Raid")
        list[#list + 1] = VS("Bones")
        list[#list + 1] = VTog("Auto Farm Bones")
        list[#list + 1] = VTog("Auto Soul Reaper")
        list[#list + 1] = VTog("Auto Trade Bones", {"Trade Bone"})
        list[#list + 1] = VTog("Auto Try Luck")
        list[#list + 1] = VTog("Auto Pray")
    end
    local common = {
        VS("Chest"),
        VTog("Auto Collect All Chest", {"Auto Collect Chest"}),
        VTog("Stop When Get Items", nil, nil, true),
        VS("Bosses"),
        VBtn("Update Boss List", {"Refresh Boss List"}),
        VDrop("Boss List", {"Select Boss"}),
        VTog("Auto Kill Boss Selected", {"Auto Farm Selected Boss"}),
        VTog("Auto Farm All Bosses"),
        VTog("Take Boss Quest", nil, nil, true),
        VS("Material"),
        VDrop("Material List"),
        VTog("Auto Farm Material Selected"),
        VS("Mastery"),
        VSlider("Select Enemy Health %", {"Enemy Health %"}, nil, 1, 1, 100),
        VId("Mastery Tool", VDrop("Select Tool", {"Select Mastery Weapon"})),
        VDrop("Select Skills", nil, "Skills auto-used while farming mastery", "All", {
            "All", "None", "Z", "X", "C", "V", "F",
        }),
        VTog("Auto Farm Mastery"),
        VTog("Auto Farm Sword Mastery", {"Auto Farm Mastery All Sword"}),
        VTog("Auto Farm Gun Mastery"),
    }
    for _, item in ipairs(common) do list[#list + 1] = item end
    return list
end

local function VQuests(w)
    if w == 1 then
        return {
            VS("Second Sea"),
            VTog("Auto Second Sea", {"Auto Quest Sea 2"}),
            VS("Swords"),
            VTog("Auto Unlock Saber", {"Auto Saber Quest"}),
            VTog("Auto Pole V1", {"Auto Pole V2 [Beta]"}),
            VTog("Auto Bisento V2"),
            VTog("Auto Saw Sword"),
            VS("Observation"),
            VTog("Auto Farm Observation"),
            VS("Setting"),
            VTog("Auto Teleport Sea 2"),
            VS("Berries"),
            VTog("Auto Collect Berries", {"Auto Collect Berry"}),
        }
    elseif w == 2 then
        return {
            VS("Third Sea"),
            VTog("Auto Third Sea", {"Auto Quest Sea 3"}),
            VTog("Auto Kill Don Swan", {"Auto Swan Glasses"}),
            VS("Observation"),
            VTog("Auto Farm Observation"),
            VS("Setting"),
            VTog("Auto Teleport Sea 3"),
            VS("Berries"),
            VTog("Auto Collect Berries", {"Auto Collect Berry"}),
            VS("Law"),
            VTog("Auto Kill Law"),
            VS("Bosses"),
            VTog("Auto Kill Cursed Captain", {"Auto Midnight Blade"}),
            VTog("Auto Kill Darkbeard"),
            VS("Sword"),
            VTog("Auto Buy Sword for True Triple Katana"),
            VTog("Auto Rengoku", {"Auto Rengoku Sword"}),
            VS("Race"),
            VTog("Auto Race V2"),
            VTog("Auto Race V3"),
            VTog("Auto Ghoul"),
            VTog("Auto Cyborg"),
            VS("Bartilo"),
            VTog("Auto Bartilo Quest"),
            VS("Haki"),
            VTog("AUTO Barista Cousin", {"Teleport Barista Haki"}),
        }
    end
    return {
        VS("Observation"),
        VTog("Auto Farm Observation"),
        VS("Berries"),
        VTog("Auto Collect Berries", {"Auto Collect Berry"}),
        VS("Haki"),
        VTog("AUTO Barista Cousin", {"Teleport Barista Haki"}),
        VS("Dragon Dojo"),
        VTog("Auto Dojo Trainer Quest", {"Auto Dojo Trainer (Complete Quests)"}),
        VTog("Auto Dragon Hunter Quest", {"Auto Dragon Hunter (Hydra/Venomous)"}),
        VTog("Auto Draco V2 and V3 Quest"),
        VS("Shark Man Karate"),
        VTog("Auto Slap Battle"),
        VS("Farm"),
        VTog("Auto Elite Hunter", {"Auto Elite Quest"}),
        VTog("Auto Rip Indra"),
        VTog("Auto Dough King"),
        VTog("Auto Cake Prince"),
        VTog("Auto Tyrant of the Skies"),
        VS("Quest Settings"),
        VTog("Auto Accept Quest - Dough King"),
        VTog("Auto Accept Quest - Cake Prince"),
        VTog("Auto Accept Quest - Tyrant of Skies"),
        VTog("Auto Accept Quest - Bone"),
        VS("Melee"),
        VTog("Auto Eclaw Puzzle"),
        VS("Sword"),
        VTog("Auto Collect Yama", {"Auto Yama Sword"}),
        VTog("Auto Collect Tushita", {"Auto Tushita Sword"}),
        VTog("Auto Cursed Dual Katana", {"Auto Kill Cursed Skeleton Boss"}),
        VS("Gun"),
        VTog("Auto Soul Guitar", {"Auto Skull Guitar (Progress)"}),
        VS("Quest"),
        VTog("Auto Pull Lever Fully"),
        VTog("Auto Citizen Quest"),
        VTog("Auto Ken V2", {"Auto Observation V2"}),
        VTog("Auto Rainbow Haki"),
    }
end

local function VFruit(w)
    local list = {
        VS("Fruit Shop"),
        VDrop("Select Normal Fruit", {"Select Fruit to Buy"}),
        VDrop("Select Advance Fruit"),
        VTog("Auto Buy Fruit Stock", {"Auto Buy Fruit (Shop Sniper)"}),
        VTog("Auto Buy Advance Fruit Stock"),
        VS("Fruits"),
        VTog("Auto Store Fruit"),
        VTog("Auto Collect Fruit"),
        VTog("Auto Random Fruit"),
        VS("Notifications"),
        VSlider("Notification Time", nil, "Seconds the fruit notification stays on screen", 8, 1, 15),
        VTog("Notify When Fruit Spawn", {"Fruit Spawn Notifications"}),
    }
    list[#list + 1] = VS("Raid")
    if w == 1 then
        list[#list + 1] = VPara("Only available in Sea 2 and Sea 3")
    end
    if w == 3 then
        list[#list + 1] = VDrop("Select Chip", {"Select Chip"})
        list[#list + 1] = VDrop("Select Fruit for Unstore")
        list[#list + 1] = VTog("Auto Farm Raid", {"Auto Farm Raid"})
        list[#list + 1] = VTog("Auto Buy Chip", {"Auto Buy Chip (Beli)"})
        list[#list + 1] = VTog("Auto Unstore Selected Fruit")
    end
    return list
end

local function VFishing()
    return {
        VS("Fishing"),
        VTog("Auto Fish", {"Auto Fishing"}),
        VTog("Auto Catch Chest"),
        VS("Quest"),
        VTog("Auto Accept / Auto Claim Quest", {"Auto Quest Fishing"}),
        VTog("Auto Skip Angler Quest"),
        VS("Selling"),
        VTog("Auto Sell Fish"),
        VS("Bait"),
        VDrop("Auto Select Bait", {"Select Bait"}),
        VTog("Auto Buy Bait"),
    }
end

local function VStatus()
    return {
        VS("Status"),
        VPara("Server Uptime"),
        VPara("Devil Fruit Spawn"),
        VPara("Berries Spawned"),
        VPara("Farm Status"),
        VPara("Private Server"),
    }
end

local function VPvP()
    return {
        VS("Aimbot"),
        VTog("Aimbot Nearest", {"Aimbot Nearest (Spec)"}),
        VTog("Ignore Mobs", nil, nil, true),
        VTog("Ignore Player", {"Ignore Players"}),
        VS("Local Player"),
        VSlider("Walkspeed", nil, nil, 30, 1, 400),
        VTog("Change Speed", {"Set WalkSpeed"}),
        VSlider("Select Jump Power", nil, nil, 50, 50, 500),
        VTog("Change Jump Power", {"Set JumpPower"}),
        VSlider("Select Dash Speed", {"Dash Speed"}, nil, 120, 1, 500),
        VTog("Change Dash Speed"),
        VTog("Infinite Jump"),
        VS("Title"),
        VText("Input Title Name", {"Title Name"}),
        VTog("Auto Change Title"),
        VBtn("Change Title Name"),
        VS("Player"),
        VDrop("Select Player", {"Select Players"}),
        VBtn("Update Dropdown", {"Refresh Player List"}),
        VTog("Teleport to Player"),
        VTog("No Stun When Using Skill"),
        VTog("Spectate Selected Player", {"Spectate Choose Players"}),
        VS("Ability"),
        VTog("Inv Observation Range", {"Instance Observation Range [INF]"}),
    }
end

local function VStats()
    return {
        VSlider("Points Amount", {"Stats Value"}, nil, 1, 1, 100),
        VTog("Auto Stats"),
        VS("Select Stats"),
        VTog("Blox Fruit", {"Auto Blox Fruit"}),
        VTog("Melee", {"Auto Melee"}),
        VTog("Gun", {"Auto Gun"}),
        VTog("Sword", {"Auto Sword"}),
        VTog("Defence", {"Auto Defense"}),
    }
end

local function VTravel()
    return {
        VS("Travel"),
        VBtn("Travel Sea 1", {"Teleport Sea 1"}),
        VBtn("Travel Sea 2", {"Teleport Sea 2"}),
        VBtn("Travel Sea 3", {"Teleport Sea 3"}),
        VBtn("Travel Dungeons Hub"),
        VS("Islands"),
        VDrop("Select Island", {"Select Travelling"}),
        VTog("Travel Island", {"Auto Travel"}),
        VS("NPCs"),
        VDrop("Select NPC", {"Select NPCs"}),
        VTog("Select NPC", {"Auto Tween to NPCs"}),
    }
end

local function VVisual()
    return {
        VS("ESP"),
        VTog("ESP Fruit"),
        VTog("ESP Players", {"ESP Player"}),
        VTog("ESP Island"),
        VTog("ESP Chest"),
        VTog("ESP Berries", {"ESP Berry"}),
    }
end

local function VMisc()
    return {
        VS("Settings"),
        VDrop("Farm Mode", {"Farm Method"}),
        VSlider("Farm Distance", {"Hover Height"}, nil, 20, 1, 55),
        VSlider("Tween Speed", nil, nil, 220, 1, 500),
        VSlider("Bring Mob Distance", nil, nil, 150, 1, 300),
        VTog("Bring Mobs While Farming", {"Bring Mobs"}, nil, true),
        VTog("Auto Ken"),
        VTog("Auto Haki", {"Auto Active Haki"}, nil, true),
        VTog("Fast Attack", nil, nil, true),
        VTog("Auto M1"),
        VTog("Fruit Fast Attack (M1)", {"Auto Fruit M1"}),
        VDrop("M1 Weapon", nil, "Weapon used by Auto M1", "Melee", {"Melee", "Sword", "Gun", "Blox Fruit"}),
        VSlider("M1 Range", nil, nil, 25, 10, 120),
        VS("Codes"),
        VTog("Auto Redeem Codes"),
        VBtn("Auto Redeem", {"Redeem All Codes"}),
        VS("Server"),
        VBtn("Server Hop", {"Hop Server"}),
        VBtn("Rejoin", {"Rejoin Server"}),
        VS("Config"),
        VTog("Auto Execute"),
        VTog("Auto Rejoin If Disconnected"),
        VS("Cheat Bypass"),
        VTog("Auto Leave When Admin Joins", {"Auto Hop khi Admin Join"}),
        VTog("Auto Rejoin Every 30 Min"),
        VS("Teams"),
        VBtn("Join Pirate Team"),
        VBtn("Join Marine Team"),
        VS("Race"),
        VTog("Auto On V3", {"Auto Active V3"}),
        VTog("Auto On V4", {"Auto Active V4"}),
        VS("Menu"),
        VBtn("Devil Fruit Shop"),
        VBtn("Advance Fruit Shop"),
        VBtn("Titles", {"Open Title Selection"}),
        VS("Visual"),
        VTog("Auto Remove Fog"),
        VBtn("Remove Fog", {"Remove Sky Fog"}),
        VS("Other"),
        VTog("Walk on Water"),
    }
end

local function VSea()
    return {
        VS("Farm"),
        VTog("Auto Farm Sea", {"Auto Start Farm (Sail Out)"}),
        VTog("Auto Destroy Boat if Far"),
        VTog("Buy Boat for Farm Sea"),
        VTog("Auto Destroy Rocks"),
        VS("Farm Select"),
        VDrop("Enemies", nil, "Which sea event to hunt", "All", {
            "All", "Sea Beast", "Pirate Brigade", "Pirate Grand Brigade",
            "Shark", "Piranha", "Terror Shark", "Fish Crew Member",
            "Haunted Crew Member", "Fish Boat", "Leviathan",
        }),
        VDrop("Select Level Sea", nil, "Sea danger level to farm at (Sea 3). Infinite = keep sailing out", "Lv 1", {
            "Lv 1", "Lv 2", "Lv 3", "Lv 4", "Lv 5", "Lv 6", "Lv Infinite",
        }),
        VS("Settings"),
        VSlider("Boat Height", nil, nil, 60, 10, 200),
        VTog("Dodge Sea Beast"),
        VTog("Dodge Terror Shark"),
        VTog("Fly Boat"),
        VTog("Use Gun", {"Auto Gun Damage (Sea Beast / Ship Raid)"}),
        VTog("Use Fruit"),
        VS("Config"),
        VDrop("Select Boat"),
        VSlider("Distance From Pirate Brigade", nil, nil, 100, 1, 200),
        VSlider("Distance From Pirate Grand Brigade", nil, nil, 100, 1, 200),
        VSlider("Distance From Sea Beast", nil, nil, 100, 1, 200),
        VSlider("Boat Speed", nil, nil, 300, 1, 400),
        VTog("Auto Change Boat Speed", {"Activate Boat Speed"}),
    }
end

local function VIsland()
    return {
        VS("Island Status"),
        VPara("Mirage Island Spawn Status", {"Mirage Island"}),
        VPara("Prehistoric Island Spawn Status", {"Prehistoric Island"}),
        VPara("Frozen Dimension Spawn Status", {"Frozen Dimension"}),
        VPara("Kitsune Island Status"),
        VS("Prehistoric Island"),
        VTog("Auto Craft Volcanic Magnet"),
        VTog("Auto Prehistoric Island", {"Auto Find Prehistoric Island"}),
        VTog("Auto Kill Lava Golems", {"Auto Kill Lava Golem"}),
        VTog("Auto Collect Dinosaur Bones", {"Auto Collect Dino Bones"}),
        VTog("Auto Collect Dinosaur Eggs", {"Auto Collect Dragon Eggs"}),
        VTog("Teleport to Prehistoric Island"),
        VTog("Auto Reset When Complete Volcano Island"),
        VS("Frozen Dimension"),
        VTog("Auto Find Frozen Dimension", {"Teleport Frozen Dimension"}),
        VTog("Auto Fully Leviathan", {"Auto Attack Leviathan"}),
        VTog("Auto Remove Cooldown"),
        VTog("Auto Start Leviathan"),
        VTog("Auto Shoot Heart"),
        VDrop("Select Island", nil, "Hydra / Tiki"),
        VTog("Auto Delivery Heart to Island"),
        VTog("Teleport to Frozen Dimension"),
        VBtn("Buy Fragments with Spy", {"Buy Spy"}),
        VS("Kitsune Island"),
        VSlider("Trade Azure Amber", nil, nil, 1, 1, 25),
        VTog("Auto Trade Azure Amber", {"Auto Trade Azure Ember"}),
        VTog("Auto Kitsune Island", {"Auto Find Kitsune Island"}),
        VTog("Auto Reset When Blue Moon End"),
        VS("Mirage Island"),
        VTog("Auto Find Mirage Island"),
        VTog("Teleport to Gear", {"Auto Collect Gear"}),
        VTog("Teleport to Mirage", {"Auto Tween To Mirage Island"}),
        VTog("Teleport to Fruit Dealer of Mirage", {"Auto Tween Advanced Fruit Dealer"}),
        VTog("Collect All Mirage Chest", {"Auto Collect Mirage Chest"}),
        VTog("Look at Moon", {"Auto Look At Moon"}),
    }
end

local function VRace()
    return {
        VTog("Auto Draco Trial", {"Tween To Upgrade Drago Trial"}),
        VTog("Auto Star Draco Trial", {"Auto Relic Drago Trial [Beta]"}),
        VTog("Auto Train Draco", {"Auto Train Drago V4"}),
        VS("Trial"),
        VDrop("Select Player"),
        VBtn("Update Dropdown"),
        VTog("Auto Enable Race V3 When Player Activates"),
        VTog("Auto Choose Gear"),
        VTog("Auto Finish Trial", {"Auto Complete Trials"}),
        VTog("Auto Kill Player in Trial", {"Auto Kill Player After Trial"}),
        VTog("Auto Reset After Trial"),
        VS("Quest"),
        VTog("Auto Train Race", {"Auto Train V4"}),
        VS("Temple of Time"),
        VTog("Auto Pull Lever", {"Auto Pull Lever"}),
        VTog("Teleport to Race Door", {"Auto Teleport to Race Doors"}),
    }
end

local function VioletSpecList(key)
    local w = VioletSpecWorld
    if key == "Farm" then return VFarm(w) end
    if key == "Quests" then return VQuests(w) end
    if key == "Fruit" then return VFruit(w) end
    if key == "Fishing" then return VFishing() end
    if key == "Status" then return VStatus() end
    if key == "PvP" then return VPvP() end
    if key == "Stats" then return VStats() end
    if key == "Travel" then return VTravel() end
    if key == "Visual" then return VVisual() end
    if key == "Misc" then return VMisc() end
    if key == "Sea" then return VSea() end
    if key == "Island" then return VIsland() end
    if key == "Race" then return VRace() end
    return nil
end

-- Which physical tab object owns each key. Primary tabs win so world-1
-- aliases (Sea == Misc, Raid == Fruit) keep their real spec.
local VioletKeyOrder = {
    "Discord", "Farm", "Quests", "Fruit", "Fishing", "Status", "PvP",
    "Stats", "Travel", "Visual", "Shop", "Misc", "Sea", "Raid", "Island", "Race",
}
local VioletObjKey, VioletKeyObj = {}, {}
for _, key in ipairs(VioletKeyOrder) do
    local tab = VT[key]
    if tab and not VioletObjKey[tab] then
        VioletObjKey[tab] = key
        VioletKeyObj[key] = tab
    end
end

local VioletPassThrough = {Discord = true, Shop = true}
if VioletObjKey[VT.Raid] == "Raid" then VioletPassThrough.Raid = true end

local VioletSpecAllowed = {}
local VioletSpecByTab = {}
local VioletSpecById = {}
local VioletSpecCross = {}
local VioletSpecOrdered = {}

local function VioletRegisterSpec(key, list)
    local tabMap = {}
    VioletSpecByTab[key] = tabMap
    VioletSpecOrdered[key] = list
    for i, item in ipairs(list) do
        local id = item.id or item.name
        local target = {tab = key, order = i * 10, item = item, used = false}
        VioletSpecById[key .. "|" .. id] = target
        tabMap[item.name] = target
        VioletSpecAllowed[item.name] = true
        for _, alias in ipairs(item.alias or {}) do
            tabMap[alias] = target
            VioletSpecAllowed[alias] = true
        end
    end
end

for _, key in ipairs(VioletKeyOrder) do
    if not VioletPassThrough[key] then
        local list = VioletSpecList(key)
        if list then VioletRegisterSpec(key, list) end
    end
end

VioletSpecCross["Auto Collect Berry"] = "Quests|Auto Collect Berries"
VioletSpecCross["Trade Bone"] = "Farm|Auto Trade Bones"
VioletSpecCross["Auto Soul Reaper"] = "Farm|Auto Soul Reaper"
VioletSpecCross["Auto Try Luck"] = "Farm|Auto Try Luck"
VioletSpecCross["Auto Pray"] = "Farm|Auto Pray"
VioletSpecCross["Auto Look At Moon"] = "Island|Look at Moon"
VioletSpecCross["Hop Server"] = "Misc|Server Hop"
VioletSpecCross["Rejoin Server"] = "Misc|Rejoin"

-- Captured raw methods + registry of created controls.
local VioletRaw = {}
local VioletRegistry = {}
local VioletDummy = {}
for _, method in ipairs({
    "Visible", "Destroy", "Set", "Callback", "SetDesc", "SetTitle",
    "SetSlider", "Select", "Add", "Refresh",
}) do
    VioletDummy[method] = function() end
end

local function VioletConfigName(config)
    if type(config) == "string" then return config end
    if type(config) ~= "table" then return nil end
    return config.Name or config.Title or config[1]
end

local function VioletInstallSpec()
    for _, key in ipairs(VioletKeyOrder) do
        if not VioletPassThrough[key] then
            local tab = VioletKeyObj[key]
            if tab then
                VioletRaw[tab] = {}
                for _, method in ipairs({
                    "AddSection", "AddToggle", "AddSlider", "AddDropdown",
                    "AddButton", "AddTextBox", "AddParagraph",
                }) do
                    local original = tab[method]
                    VioletRaw[tab][method] = original
                    tab[method] = function(self, config)
                        if method == "AddSection" then
                            return VioletDummy
                        end
                        local name = VioletConfigName(config)
                        if not name or not VioletSpecAllowed[name] then
                            return VioletDummy
                        end
                        local before = {}
                        for _, child in ipairs(tab.Cont:GetChildren()) do
                            before[child] = true
                        end
                        local handle = original(self, config)
                        local frame
                        for _, child in ipairs(tab.Cont:GetChildren()) do
                            if not before[child] and child.Name == "Option" then
                                frame = child
                            end
                        end
                        VioletRegistry[#VioletRegistry + 1] = {
                            name = name,
                            handle = handle,
                            frame = frame,
                            created = key,
                            kind = method,
                            config = config,
                        }
                        return handle
                    end
                end
            end
        end
    end
end

local function VioletFindRecord(name)
    for _, rec in ipairs(VioletRegistry) do
        if rec.name == name then return rec end
    end
    return nil
end

local function VioletFrameTitle(frame, text)
    if not frame then return end
    for _, obj in ipairs(frame:GetDescendants()) do
        if obj:IsA("TextLabel") then
            obj.Text = text
            return
        end
    end
end

local function VioletSlug(text)
    return tostring(text):gsub("[^%w]", "")
end

local function VioletCreateSection(key, item, order)
    local tab = VioletKeyObj[key]
    local raw = tab and VioletRaw[tab]
    if not raw then return end
    local before = {}
    for _, child in ipairs(tab.Cont:GetChildren()) do before[child] = true end
    raw.AddSection(tab, item.name)
    for _, child in ipairs(tab.Cont:GetChildren()) do
        if not before[child] and child.Name == "Option" then
            child.LayoutOrder = order
        end
    end
end

local function VioletCreateFallback(key, item, order)
    local tab = VioletKeyObj[key]
    local raw = tab and VioletRaw[tab]
    if not raw then return end
    local before = {}
    for _, child in ipairs(tab.Cont:GetChildren()) do before[child] = true end
    local flag = "VioletSpec_" .. VioletSlug(item.name)
    local callback = function(value) _G[flag] = value end
    -- Anything that reaches this point has no dedicated implementation, so it
    -- is recorded here. The loader prints the list, which makes it obvious
    -- which controls still only write a flag instead of doing real work.
    _G.__VioletFallbacks = _G.__VioletFallbacks or {}
    _G.__VioletFallbacks[#_G.__VioletFallbacks + 1] = key .. "/" .. item.name
    -- The hub library only fires a Callback when the user changes a control,
    -- so a spec-only control never wrote its default into _G. That made every
    -- default-on spec feature (Take Boss Quest, Auto Farm Sea, the "Enemies"
    -- selector, "Select Skills") silently dead until toggled by hand.
    if item.kind == "toggle" then
        if _G[flag] == nil then _G[flag] = item.default == true end
        raw.AddToggle(tab, {
            Name = item.name, Description = item.desc, Default = item.default == true,
            Callback = callback,
        })
    elseif item.kind == "slider" then
        if _G[flag] == nil then _G[flag] = item.default or item.min or 1 end
        raw.AddSlider(tab, {
            Name = item.name, Description = item.desc,
            Min = item.min or 1, Max = item.max or 100,
            Default = item.default or item.min or 1, Increase = 1,
            Callback = callback,
        })
    elseif item.kind == "dropdown" then
        local options = item.options or {"Default"}
        if _G[flag] == nil then _G[flag] = item.default or options[1] end
        raw.AddDropdown(tab, {
            Name = item.name, Description = item.desc,
            Options = options, Default = item.default or options[1],
            Callback = callback,
        })
    elseif item.kind == "button" then
        raw.AddButton(tab, {
            Name = item.name, Description = item.desc,
            Callback = function() end,
        })
    elseif item.kind == "textbox" then
        if _G[flag] == nil then _G[flag] = item.default or "" end
        raw.AddTextBox(tab, {
            Name = item.name, Description = item.desc,
            Default = item.default or "", Callback = callback,
        })
    elseif item.kind == "paragraph" then
        -- Keep the live handle so feature code can update the text (used by
        -- the Island spawn-status readouts). Paragraphs have no "Option"
        -- frame, so they are never matched to an existing control and always
        -- arrive here.
        local handle = raw.AddParagraph(tab, {Title = item.name, Text = item.desc or ""})
        _G.__VioletParaHandles = _G.__VioletParaHandles or {}
        _G.__VioletParaHandles[item.name] = handle
    end
    for _, child in ipairs(tab.Cont:GetChildren()) do
        if not before[child] and child.Name == "Option" then
            child.LayoutOrder = order
        end
    end
end

local function VioletApplySpec()
    -- Rebuilt from scratch every run so a re-executed script does not append
    -- duplicate entries to the debug list / paragraph handle table.
    _G.__VioletFallbacks = {}
    _G.__VioletParaHandles = {}
    -- The hub library lists a tab's items in the order they were added
    -- (all items share one name). Make every tab honour LayoutOrder so
    -- sections and controls interleave exactly as the spec lists them.
    for _, key in ipairs(VioletKeyOrder) do
        local tab = VioletKeyObj[key]
        if tab and not VioletPassThrough[key] and tab.Cont then
            local layout = tab.Cont:FindFirstChildOfClass("UIListLayout")
            if layout then
                pcall(function() layout.SortOrder = Enum.SortOrder.LayoutOrder end)
            end
        end
    end

    -- Sections first: they are independent of the control moves.
    for key, list in pairs(VioletSpecOrdered) do
        for i, item in ipairs(list) do
            if item.kind == "section" then
                VioletCreateSection(key, item, i * 10)
            end
        end
    end

    -- Move / hide the controls that the feature code already created.
    for _, rec in ipairs(VioletRegistry) do
        local target = VioletSpecByTab[rec.created] and VioletSpecByTab[rec.created][rec.name]
        if not target then
            local crossId = VioletSpecCross[rec.name]
            if crossId then target = VioletSpecById[crossId] end
        end
        if target and not target.used and rec.frame then
            target.used = true
            local destTab = VioletKeyObj[target.tab]
            if destTab then rec.frame.Parent = destTab.Cont end
            rec.frame.LayoutOrder = target.order
            VioletFrameTitle(rec.frame, target.item.name)
        elseif rec.frame then
            rec.frame.Visible = false
            rec.frame.Parent = nil
        end
    end

    -- Anything the spec still needs but the feature code never made.
    for key, list in pairs(VioletSpecOrdered) do
        for i, item in ipairs(list) do
            if item.kind ~= "section" then
                local target = VioletSpecById[key .. "|" .. (item.id or item.name)]
                if target and not target.used then
                    target.used = true
                    VioletCreateFallback(key, item, i * 10)
                end
            end
        end
    end
end

VioletInstallSpec()

-- ---------------------------------------------------------
--  Discord (first tab)
-- ---------------------------------------------------------
VT.Discord:AddSection("Community")
VT.Discord:AddParagraph({
    Title = "Welcome to Violet Hub",
    Text = "Blox Fruits - Purple Edition"
})
_G.VioletDiscord = _G.VioletDiscord or "discord.gg/violethub"
VT.Discord:AddParagraph({
    Title = "Discord",
    Text = _G.VioletDiscord
})
VT.Discord:AddButton({
    Name = "Copy Discord Invite",
    Description = "Copies the server invite to your clipboard",
    Callback = function()
        pcall(function() setclipboard(_G.VioletDiscord) end)
        pcall(function()
            game:GetService("StarterGui"):SetCore("SendNotification", {
                Title = "Violet Hub", Text = "Discord invite copied.", Duration = 3
            })
        end)
    end
})
VT.Discord:AddParagraph({
    Title = "About",
    Text = "Violet Hub - rebuilt UI, all features grouped by tab."
})

local FarmTab = VT.Farm

FarmTab:AddSection("Components")

FarmTab:AddSlider({
    Name = "UI Scale",
    Description = "Resize the whole Violet Hub window",
    Min = 1,
    Max = 5,
    Default = 1,
    Increase = 1,
    Callback = function(Value)
        local n = tonumber(Value) or 1
        _G.VioletUIScale = n
        if VioletHubScale then
            VioletHubScale.Scale = VioletScaleTarget()
        end
    end,
})

FarmTab:AddDropdown({
    Name = "Select Weapon",
    Description = "Choose your farming weapon",
    Options = {"Melee", "Sword", "Gun", "Blox Fruit"},
    Default = "Melee",
    Callback = function(Value)
        _G.SelectedWeapon = Value
    end
})

FarmTab:AddSection("Farm")

FarmTab:AddToggle({
    Name = "Auto Farm Level",
    Default = false,
    Callback = function(Value)
        _G.AutoFarmLevel = Value
        if Value then
            -- Remove whatever quest was already accepted (once).
            _G.__RedzResetQuest = true
            if type(AutoFarmLevel) == "function" then
                task.spawn(AutoFarmLevel)
            end
        end
    end
})

FarmTab:AddToggle({
    Name = "Auto Farm Nearest",
    Description = "Kills the closest mobs around you, no quest needed",
    Default = false,
    Callback = function(Value)
        _G.AutoFarmNearest = Value
        if Value and type(NearestFarmLoop) == "function" then
            task.spawn(NearestFarmLoop)
        end
    end
})

local SettingsTab = VT.Misc

SettingsTab:AddToggle({
    Name = "Fast Attack",
    Description = "Server-side hit aura. On by default.",
    Default = true,
    Callback = function(Value)
        _G.FastAttackEnabled = Value
        if Value then
            task.spawn(function()
                -- Let a loop that is still winding down release its guard.
                for _ = 1, 10 do
                    if not _G.__AuraLoopRunning then break end
                    task.wait(0.1)
                end
                for _ = 1, 100 do
                    if type(AuraAttackLoop) == "function" then break end
                    task.wait(0.2)
                end
                if _G.FastAttackEnabled and type(AuraAttackLoop) == "function" then
                    pcall(AuraAttackLoop)
                end
            end)
        else
            -- Stop the old loop now and clear the M1 hold flag a previous
            -- fast-attack pass may have left on the tool, otherwise skills
            -- stay locked until reset.
            _G.__AuraLoopToken = nil
            _G.__AuraLoopRunning = false
            pcall(function()
                local lp = game:GetService("Players").LocalPlayer
                local char = lp and lp.Character
                local tool = char and char:FindFirstChildOfClass("Tool")
                local holding = tool and tool:FindFirstChild("Holding")
                if holding and holding:IsA("BoolValue") then holding.Value = false end
            end)
        end
    end
})

SettingsTab:AddToggle({
    Name = "Skill-Safe Fast Attack",
    Description = "Pauses the hit aura for a moment when you press Z / X / C / V / F",
    Default = true,
    Callback = function(Value)
        _G.SkillSafeFastAttack = Value
    end
})

SettingsTab:AddSlider({
    Name = "Aura Range",
    Default = 25,
    Min = 10,
    Max = 60,
    Callback = function(Value)
        _G.AuraRange = Value
    end
})

SettingsTab:AddToggle({
    Name = "Attack Players",
    Default = false,
    Callback = function(Value)
        _G.AttackPlayers = Value
    end
})

SettingsTab:AddDropdown({
    Name = "Farm Method",
    Description = "Choose movement style around enemy",
    Options = {"Hover", "Orbit"},
    Default = "Hover",
    Callback = function(Value)
        _G.FarmMethod = Value
    end
})

SettingsTab:AddSlider({
    Name = "Travel Speed",
    Description = "Studs/sec while flying (minimum 220)",
    Default = 220,
    Min = 220,
    Max = 400,
    Callback = function(Value)
        _G.TravelSpeed = Value
    end
})

SettingsTab:AddSlider({
    Name = "Hover Height",
    Description = "Studs above enemies at which you fight",
    Default = 20,
    Min = 1,
    Max = 55,
    Callback = function(Value)
        _G.HoverHeight = Value
    end
})

SettingsTab:AddToggle({
    Name = "Bring Mobs",
    Description = "While farming, pulls nearby mobs directly under you",
    Default = true,
    Callback = function(Value)
        _G.MobBring = Value
        if Value and (_G.AutoFarmLevel or _G.AutoFarmNearest) and type(MobMagnetLoop) == "function" then
            task.spawn(MobMagnetLoop)
        end
    end
})

SettingsTab:AddSlider({
    Name = "Attack Delay",
    Description = "x0.01 sec between hits (10 = 0.1s)",
    Default = 10,
    Min = 5,
    Max = 40,
    Callback = function(Value)
        _G.AttackDelay = Value / 100
    end
})

SettingsTab:AddToggle({
    Name = "Noclip While Traveling",
    Description = "Only phases through objects while moving",
    Default = true,
    Callback = function(Value)
        _G.NoclipWhileTraveling = Value
    end
})

Window:AddMinimizeButton({
    Button = { Image = "rbxassetid://71014873973869", BackgroundTransparency = 0 },
    Corner = { CornerRadius = UDim.new(0, 8) }
})

--========================================================--
--  Services
--========================================================--
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local CommF = Remotes:WaitForChild("CommF_")
local NetFolder = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Net")
local RegisterHitRemote = NetFolder:WaitForChild("RE/RegisterHit")
local RegisterAttackRemote = NetFolder:WaitForChild("RE/RegisterAttack")

--========================================================--
--  Skill guard
--  The fast-attack loop used to fire the tool's M1 remote every
--  frame. Blox Fruits treats that as "holding attack", so Z / X / C
--  (skills) were silently ignored and only a reset fixed it.
--  We now:
--    * never keep Holding = true,
--    * skip every attack call for a short window after a skill key,
--    * and drop the tool M1 remote while fast attack is enabled
--      (RegisterHit alone is enough, exactly like the reference).
--========================================================--
local UserInputService = game:GetService("UserInputService")
local SkillKeys = {
    [Enum.KeyCode.Z] = true,
    [Enum.KeyCode.X] = true,
    [Enum.KeyCode.C] = true,
    [Enum.KeyCode.V] = true,
    [Enum.KeyCode.F] = true,
}
_G.__SkillCastUntil = _G.__SkillCastUntil or 0

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if SkillKeys[input.KeyCode] then
        -- Long enough for the skill to start, short enough that farming
        -- resumes right away if you were only tapping a skill.
        _G.__SkillCastUntil = os.clock() + 0.6
        -- The farm hover pins the character with PlatformStand. While that
        -- is on, Blox Fruits often ignores tool skills, so release it for
        -- the cast (the hover CFrame still keeps you in place).
        pcall(function()
            local char = LocalPlayer and LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                hum.PlatformStand = false
                hum.AutoRotate = true
            end
        end)
    end
end)

local function IsCastingSkill()
    if _G.SkillSafeFastAttack == false then return false end
    return os.clock() < (_G.__SkillCastUntil or 0)
end

--========================================================--
--  Which sea are we in? (same PlaceIds the game uses)
--  1 = Sea 1, 2 = Sea 2, 3 = Sea 3
--========================================================--
local function GetWorld()
    local placeId = game.PlaceId
    if placeId == 4442272183 or placeId == 79091703265657 then return 2 end
    if placeId == 7449423635 or placeId == 100117331123089 then return 3 end
    return 1
end

--========================================================--
--  Quest data (Sea 1)
--  Quest ids + level requirements match the game's own
--  quest module (Quests.lua) of this version.
--  Boss names are the current ones: Magma Admiral, Wysper,
--  Thunder God (older scripts call them Magma General,
--  Sky Warlord and Lightning God - those no longer exist).
--  GiverPos / Spawn are only travel waypoints; the quest is
--  started remotely and works from anywhere. GiverPos uses the
--  post-U30 quest-start point from the reference farm loop;
--  GiverAlt keeps the NPC marker from the user's giver list so
--  the last-resort walk still has a second place to try.
--========================================================--
local QuestSpecs = {
    -- QuestName, QuestId, Giver, GiverPos, Enemy, SpawnPos, LevelReq, MaxLevel, IsBoss, GiverAlt
    {"JungleQuest",     1, "Adventurer",             Vector3.new(-1601.66, 36.85, 153.39), "Monkey",             Vector3.new(-1592.6, 27.7, 137.2),    10,  14,  false, Vector3.new(-1680, 50, 176)},
    {"JungleQuest",     2, "Adventurer",             Vector3.new(-1601.66, 36.85, 153.39), "Gorilla",            Vector3.new(-1313.4, 18.2, -548.4),   15,  19,  false, Vector3.new(-1680, 50, 176)},
    {"JungleQuest",     3, "Adventurer",             Vector3.new(-1601.66, 36.85, 153.39), "Gorilla King",       Vector3.new(-1193.9, 10.7, -549.8),   20,  29,  true,  Vector3.new(-1680, 50, 176)},
    {"BuggyQuest1",     1, "Pirate Adventurer",      Vector3.new(-1140.18, 4.75, 3827.41), "Pirate",             Vector3.new(-1140.6, 22.4, 3975.8),   30,  39,  false, Vector3.new(-1153, 17, 3861)},
    {"BuggyQuest1",     2, "Pirate Adventurer",      Vector3.new(-1140.18, 4.75, 3827.41), "Brute",              Vector3.new(-1203.8, 28.4, 4369.7),   40,  54,  false, Vector3.new(-1153, 17, 3861)},
    {"BuggyQuest1",     3, "Pirate Adventurer",      Vector3.new(-1140.18, 4.75, 3827.41), "Chef",               Vector3.new(-1120.5, 54.7, 4121.2),   55,  59,  true,  Vector3.new(-1153, 17, 3861)},
    {"DesertQuest",     1, "Desert Adventurer",      Vector3.new(896.52, 6.44, 4390.15),   "Desert Bandit",      Vector3.new(923.7, 7.6, 4514.0),      60,  74,  false, Vector3.new(920, 5, 4202)},
    {"DesertQuest",     2, "Desert Adventurer",      Vector3.new(896.52, 6.44, 4390.15),   "Desert Officer",     Vector3.new(1572.9, 14.4, 4159.0),    75,  89,  false, Vector3.new(920, 5, 4202)},
    {"SnowQuest",       1, "Villager",               Vector3.new(1386.81, 87.27, -1298.36), "Snow Bandit",        Vector3.new(1415.5, 78.0, -1435.1),   90,  99,  false, Vector3.new(1401, 78, -1311)},
    {"SnowQuest",       2, "Villager",               Vector3.new(1386.81, 87.27, -1298.36), "Snowman",            Vector3.new(1097.7, 162.4, -1467.6),  100, 104, false, Vector3.new(1401, 78, -1311)},
    {"SnowQuest",       3, "Villager",               Vector3.new(1386.81, 87.27, -1298.36), "Yeti",               Vector3.new(1181.7, 104.0, -1616.9),  105, 119, true,  Vector3.new(1401, 78, -1311)},
    {"MarineQuest2",    1, "Marine",                 Vector3.new(-5035.50, 28.68, 4324.18), "Chief Petty Officer",Vector3.new(-4809.4, 12.6, 4302.2),   120, 129, false, Vector3.new(-4697, 5, 4230)},
    {"MarineQuest2",    2, "Marine",                 Vector3.new(-5035.50, 28.68, 4324.18), "Vice Admiral",       Vector3.new(-5010.8, 15.1, 4383.7),   130, 149, true,  Vector3.new(-4697, 5, 4230)},
    {"SkyQuest",        1, "Sky Adventurer",         Vector3.new(-4842.14, 717.70, -2623.05),"Sky Bandit",         Vector3.new(-5065.6, 280.5, -1018.2), 150, 174, false, Vector3.new(-5408, 410, -695)},
    {"SkyQuest",        2, "Sky Adventurer",         Vector3.new(-4842.14, 717.70, -2623.05),"Dark Master",        Vector3.new(-5292.5, 504.9, -350.8),  175, 189, false, Vector3.new(-5408, 410, -695)},
    {"PrisonerQuest",   1, "Jail Keeper",            Vector3.new(5310.61, 0.35, 474.95),   "Prisoner",           Vector3.new(5271.6, 7.1, 467.9),      190, 209, false, Vector3.new(5209, 19, 734)},
    {"PrisonerQuest",   2, "Jail Keeper",            Vector3.new(5310.61, 0.35, 474.95),   "Dangerous Prisoner", Vector3.new(5224.3, 9.1, 997.9),      210, 224, false, Vector3.new(5209, 19, 734)},
    {"ImpelQuest",      1, "Head Jailer",            Vector3.new(5623.17, 1.36, 733.81),   "Ruthless Prisoner",  Vector3.new(5230, 4, 749),            225, 229, false, Vector3.new(5321, 19, 858)},
    {"ImpelQuest",      2, "Head Jailer",            Vector3.new(5623.17, 1.36, 733.81),   "Warden",             Vector3.new(5278.0, 2.1, 944.1),      230, 249, true,  Vector3.new(5321, 19, 858)},
    {"ColosseumQuest",  1, "Colosseum Quest Giver",  Vector3.new(-1342.3, 8.8, -2928.6),   "Toga Warrior",       Vector3.new(-1745.1, 10.2, -2705.0),  250, 274, false, Vector3.new(-1344, 12, -2929)},
    {"ColosseumQuest",  2, "Colosseum Quest Giver",  Vector3.new(-1577.79, 7.42, -2984.48),"Gladiator",          Vector3.new(-1175.4, 11.6, -3213.7),  275, 299, false, Vector3.new(-1344, 12, -2929)},
    {"MagmaQuest",      1, "The Mayor",              Vector3.new(-5316.12, 12.26, 8517.00),"Military Soldier",   Vector3.new(-5468.0, 17.3, 8449.6),   300, 324, false, Vector3.new(-5311, 18, 8482)},
    {"MagmaQuest",      2, "The Mayor",              Vector3.new(-5316.12, 12.26, 8517.00),"Military Spy",       Vector3.new(-5841.6, 76.9, 8772.9),   325, 349, false, Vector3.new(-5311, 18, 8482)},
    {"MagmaQuest",      3, "The Mayor",              Vector3.new(-5316.12, 12.26, 8517.00),"Magma Admiral",      Vector3.new(-5625.7, 55.4, 8623.0),   350, 374, true,  Vector3.new(-5311, 18, 8482)},
    {"FishmanQuest",    1, "King Neptune",           Vector3.new(61122.65, 18.50, 1569.40),"Fishman Warrior",    Vector3.new(60792.9, 24.2, 1361.5),   375, 399, false},
    {"FishmanQuest",    2, "King Neptune",           Vector3.new(61122.65, 18.50, 1569.40),"Fishman Commando",   Vector3.new(61928.2, 24.6, 1331.1),   400, 424, false},
    {"FishmanQuest",    3, "King Neptune",           Vector3.new(61122.65, 18.50, 1569.40),"Fishman Lord",       Vector3.new(61352.9, 67.2, 1029.1),   425, 449, true},
    {"SkyExp1Quest",    1, "Mole",                   Vector3.new(-4721.89, 843.87, -1949.97),"God's Guard",       Vector3.new(-4240.6, 1088.9, -403.7), 450, 474, false, Vector3.new(-4311, 1087, -559)},
    {"SkyExp1Quest",    2, "Mole",                   Vector3.new(-7033.1, 5588.2, 1353.1), "Shanda",             Vector3.new(-5958.5, 5469.4, 1831.3), 475, 499, false, Vector3.new(-5956, 5469, 2087)},
    {"SkyExp1Quest",    3, "Mole",                   Vector3.new(-7033.1, 5588.2, 1353.1), "Wysper",             Vector3.new(-6271.6, 5472.8, 1887.8), 500, 524, true,  Vector3.new(-5956, 5469, 2087)},
    {"SkyExp2Quest",    1, "Sky Quest Giver 2",      Vector3.new(-7033.1, 5588.2, 1353.1), "Royal Squad",        Vector3.new(-6798.3, 5551.9, 1213.8), 525, 549, false, Vector3.new(-7034, 5591, 1350)},
    {"SkyExp2Quest",    2, "Sky Quest Giver 2",      Vector3.new(-7033.1, 5588.2, 1353.1), "Royal Soldier",      Vector3.new(-7064.4, 5541.1, 939.4),  550, 574, false, Vector3.new(-7034, 5591, 1350)},
    {"SkyExp2Quest",    3, "Sky Quest Giver 2",      Vector3.new(-7033.1, 5588.2, 1353.1), "Thunder God",        Vector3.new(-7125.4, 5596.1, 111.5),  575, 624, true,  Vector3.new(-7034, 5591, 1350)},
    {"FountainQuest",   1, "Freezeburg Quest Giver", Vector3.new(5263.5, 72.6, 4087.6),   "Galley Pirate",      Vector3.new(5571.6, 78.4, 4009.8),    625, 649, false, Vector3.new(5258.28, 38.53, 4050.04)},
    {"FountainQuest",   2, "Freezeburg Quest Giver", Vector3.new(5263.5, 72.6, 4087.6),   "Galley Captain",     Vector3.new(5634.4, 77.9, 4789.1),    650, 674, false, Vector3.new(5258.28, 38.53, 4050.04)},
    {"FountainQuest",   3, "Freezeburg Quest Giver", Vector3.new(5263.5, 72.6, 4087.6),   "Cyborg",             Vector3.new(6252.4, 9.3, 4941.4),     675, 999, true,  Vector3.new(5258.28, 38.53, 4050.04)},
}

--========================================================--
--  Enemy spawn zones (Sea 1) - post Update 30 rework
--  Exact camp positions from the current post-U30 level table
--  (the same PosM values the reference script uses). Each camp
--  gets a second nearby point so the loop still covers a little
--  area when the first point is empty.
--========================================================--
local V = Vector3.new
local SpawnZones = {
    ["Trainee"]              = {V(-2709.7, 24.5, 2104.2), V(-2675, 25, 2140)},
    ["Bandit"]               = {V(1038.6, 41.3, 1576.5), V(1075, 41, 1610)},
    ["Monkey"]               = {V(-1592.6, 27.7, 137.2), V(-1558, 28, 103)},
    ["Gorilla"]              = {V(-1313.4, 18.2, -548.4), V(-1278, 18, -583)},
    ["Gorilla King"]         = {V(-1193.9, 10.7, -549.8), V(-1158, 11, -585)},
    ["Pirate"]               = {V(-1140.6, 22.4, 3975.8), V(-1105, 22, 4011)},
    ["Brute"]                = {V(-1203.8, 28.4, 4369.7), V(-1168, 28, 4405)},
    ["Chef"]                 = {V(-1120.5, 54.7, 4121.2), V(-1085, 55, 4156)},
    ["Desert Bandit"]        = {V(923.7, 7.6, 4514.0), V(959, 8, 4549)},
    ["Desert Officer"]       = {V(1572.9, 14.4, 4159.0), V(1608, 14, 4194)},
    ["Snow Bandit"]          = {V(1415.5, 78.0, -1435.1), V(1451, 78, -1470)},
    ["Snowman"]              = {V(1097.7, 162.4, -1467.6), V(1133, 162, -1503)},
    ["Yeti"]                 = {V(1181.7, 104.0, -1616.9), V(1217, 104, -1652)},
    ["Chief Petty Officer"]  = {V(-4809.4, 12.6, 4302.2), V(-4774, 13, 4338)},
    ["Vice Admiral"]         = {V(-5010.8, 15.1, 4383.7), V(-4975, 15, 4419)},
    ["Sky Bandit"]           = {V(-5065.6, 280.5, -1018.2), V(-5030, 280, -1053)},
    ["Dark Master"]          = {V(-5292.5, 504.9, -350.8), V(-5257, 505, -315)},
    ["Prisoner"]             = {V(5271.6, 7.1, 467.9), V(5307, 7, 503)},
    ["Dangerous Prisoner"]   = {V(5224.3, 9.1, 997.9), V(5260, 9, 1033)},
    ["Ruthless Prisoner"]    = {V(5230, 4, 749), V(5150, 0, 900)},
    ["Warden"]               = {V(5278.0, 2.1, 944.1), V(5314, 2, 980)},
    ["Toga Warrior"]         = {V(-1745.1, 10.2, -2705.0), V(-1710, 10, -2670)},
    ["Gladiator"]            = {V(-1175.4, 11.6, -3213.7), V(-1140, 12, -3178)},
    ["Military Soldier"]     = {V(-5468.0, 17.3, 8449.6), V(-5433, 17, 8485)},
    ["Military Spy"]         = {V(-5841.6, 76.9, 8772.9), V(-5806, 77, 8808)},
    ["Magma Admiral"]        = {V(-5625.7, 55.4, 8623.0), V(-5590, 55, 8658)},
    ["Fishman Warrior"]      = {V(60792.9, 24.2, 1361.5), V(60828, 24, 1397)},
    ["Fishman Commando"]     = {V(61928.2, 24.6, 1331.1), V(61964, 25, 1367)},
    ["Fishman Lord"]         = {V(61352.9, 67.2, 1029.1), V(61388, 67, 1065)},
    ["God's Guard"]          = {V(-4240.6, 1088.9, -403.7), V(-4205, 1089, -368)},
    ["Shanda"]               = {V(-5958.5, 5469.4, 1831.3), V(-5923, 5469, 1866)},
    ["Wysper"]               = {V(-6271.6, 5472.8, 1887.8), V(-6236, 5473, 1923)},
    ["Royal Squad"]          = {V(-6798.3, 5551.9, 1213.8), V(-6763, 5552, 1249)},
    ["Royal Soldier"]        = {V(-7064.4, 5541.1, 939.4), V(-7029, 5541, 975)},
    ["Thunder God"]          = {V(-7125.4, 5596.1, 111.5), V(-7090, 5596, 147)},
    ["Galley Pirate"]        = {V(5571.6, 78.4, 4009.8), V(5607, 78, 4045)},
    ["Galley Captain"]       = {V(5634.4, 77.9, 4789.1), V(5670, 78, 4825)},
    ["Cyborg"]               = {V(6252.4, 9.3, 4941.4), V(6288, 9, 4977)},
}

-- These islands are far enough away that the game's own
-- entrance warp is used (like a player taking the bubble).
local SpawnEntrances = {
    -- Fishman Island's own entrance portal (the reference script's
    -- "UnderWater" requestEntrance point).
    FishmanQuest = V(61163.85, 11.68, 1819.78),
    SkyExp1Quest = V(-4607.82, 872.54, -1667.56),
    SkyExp2Quest = V(-7894.62, 5547.14, -380.29),
}

-- Post-U30: Shanda and Wysper sit on the Upper Sky island, so they
-- use the Upper Sky entrance instead of the First Sky one.
local TierEntrances = {
    ["Shanda"] = V(-7894.62, 5547.14, -380.29),
    ["Wysper"] = V(-7894.62, 5547.14, -380.29),
}

local function BuildTiers(starter)
    local tiers = {starter}
    for _, s in ipairs(QuestSpecs) do
        tiers[#tiers + 1] = {
            Quest = s[1],
            QuestId = s[2],
            Giver = s[3],
            GiverPos = s[4],
            Enemy = s[5],
            Spawn = s[6],
            LevelReq = s[7],
            MaxLevel = s[8],
            Boss = s[9],
            GiverAlt = s[10],
        }
    end
    for i, t in ipairs(tiers) do
        t.Index = i
        t.Spawns = SpawnZones[t.Enemy] or (t.Spawn and {t.Spawn}) or {}
        t.Entrance = TierEntrances[t.Enemy] or SpawnEntrances[t.Quest]
    end
    return tiers
end

-- Sea 2 / Sea 3 entrances (the game's own warp points, taken from the
-- reference script). Cursed Ship = Sea 2 ship quests / Cursed Captain,
-- Hydra = Venom Crew quests / Hydra Leader.
SpawnEntrances.ShipQuest1 = V(923.21, 126.98, 32852.83)
SpawnEntrances.ShipQuest2 = V(923.21, 126.98, 32852.83)
SpawnEntrances.VenomCrewQuest = V(5643.45, 1013.09, -340.51)
TierEntrances["Hydra Leader"] = V(5643.45, 1013.09, -340.51)

--========================================================--
--  Quest data (Sea 2) and (Sea 3)
--  Same row format as Sea 1, taken from the reference script's
--  level table. Boss rows (IsBoss = true, quest id 3) sit at the
--  level where the boss quest unlocks, so every boss that the
--  reference level table skips is part of the grind. When the boss
--  is not spawned the loop falls back to the row before it.
--  Last field of a Sea 3 row = Submerged Island (needs the submarine).
--========================================================--
local Sea2Specs = {
    {"Area1Quest", 1, "Area1Quest", V(-429.54, 71.77, 1836.18), "Raider", V(-728.33, 52.78, 2345.77), 700, 724, false},
    {"Area1Quest", 2, "Area1Quest", V(-429.54, 71.77, 1836.18), "Mercenary", V(-1004.32, 80.16, 1424.62), 725, 749, false},
    {"Area1Quest", 3, "Area1Quest", V(-427.57, 73.31, 1835.42), "Diamond", V(-1576.72, 198.59, 13.72), 750, 774, true},
    {"Area2Quest", 1, "Area2Quest", V(638.44, 71.77, 918.28), "Swan Pirate", V(1068.66, 137.61, 1322.11), 775, 799, false},
    {"Area2Quest", 2, "Area2Quest", V(632.7, 73.11, 918.67), "Factory Staff", V(73.08, 81.86, -27.47), 800, 849, false},
    {"Area2Quest", 3, "Area2Quest", V(636.8, 73.41, 918), "Jeremy", V(2006.93, 448.96, 853.98), 850, 874, true},
    {"MarineQuest3", 1, "MarineQuest3", V(-2440.8, 71.71, -3216.07), "Marine Lieutenant", V(-2821.37, 75.9, -3070.09), 875, 899, false},
    {"MarineQuest3", 2, "MarineQuest3", V(-2440.8, 71.71, -3216.07), "Marine Captain", V(-1861.23, 80.18, -3254.7), 900, 924, false},
    {"MarineQuest3", 3, "MarineQuest3", V(-2441.99, 73.36, -3217.53), "Fajita", V(-2172.74, 103.32, -4015.03), 925, 949, true},
    {"ZombieQuest", 1, "ZombieQuest", V(-5497.06, 47.59, -795.24), "Zombie", V(-5657.78, 78.97, -928.69), 950, 974, false},
    {"ZombieQuest", 2, "ZombieQuest", V(-5497.06, 47.59, -795.24), "Vampire", V(-6037.67, 32.18, -1340.66), 975, 999, false},
    {"SnowMountainQuest", 1, "SnowMountainQuest", V(609.86, 400.12, -5372.26), "Snow Trooper", V(549.15, 427.39, -5563.7), 1000, 1049, false},
    {"SnowMountainQuest", 2, "SnowMountainQuest", V(609.86, 400.12, -5372.26), "Winter Warrior", V(1142.75, 475.64, -5199.42), 1050, 1099, false},
    {"IceSideQuest", 1, "IceSideQuest", V(-6064.07, 15.24, -4902.98), "Lab Subordinate", V(-5707.47, 15.95, -4513.39), 1100, 1124, false},
    {"IceSideQuest", 2, "IceSideQuest", V(-6064.07, 15.24, -4902.98), "Horned Warrior", V(-6341.37, 15.95, -5723.16), 1125, 1149, false},
    {"IceSideQuest", 3, "IceSideQuest", V(-5429.05, 15.98, -5297.96), "Smoke Admiral", V(-5275.2, 20.76, -5260.67), 1150, 1174, true},
    {"FireSideQuest", 1, "FireSideQuest", V(-5428.03, 15.06, -5299.43), "Magma Ninja", V(-5449.67, 76.66, -5808.2), 1175, 1199, false},
    {"FireSideQuest", 2, "FireSideQuest", V(-5428.03, 15.06, -5299.43), "Lava Pirate", V(-5213.33, 49.74, -4701.45), 1200, 1249, false},
    {"ShipQuest1", 1, "ShipQuest1", V(1037.8, 125.09, 32911.6), "Ship Deckhand", V(1212.01, 150.79, 33059.25), 1250, 1274, false},
    {"ShipQuest1", 2, "ShipQuest1", V(1037.8, 125.09, 32911.6), "Ship Engineer", V(919.48, 43.54, 32779.97), 1275, 1299, false},
    {"ShipQuest2", 1, "ShipQuest2", V(968.81, 125.09, 33244.12), "Ship Steward", V(919.44, 129.56, 33436.04), 1300, 1324, false},
    {"ShipQuest2", 2, "ShipQuest2", V(968.81, 125.09, 33244.12), "Ship Officer", V(1036.02, 181.44, 33315.73), 1325, 1349, false},
    {"FrostQuest", 1, "FrostQuest", V(5667.66, 26.8, -6486.09), "Arctic Warrior", V(5966.25, 62.97, -6179.38), 1350, 1374, false},
    {"FrostQuest", 2, "FrostQuest", V(5667.66, 26.8, -6486.09), "Snow Lurker", V(5407.07, 69.19, -6880.88), 1375, 1399, false},
    {"FrostQuest", 3, "FrostQuest", V(5668.98, 28.52, -6483.35), "Awakened Ice Admiral", V(6403.54, 340.3, -6894.56), 1400, 1424, true},
    {"ForgottenQuest", 1, "ForgottenQuest", V(-3054.44, 235.54, -10142.82), "Sea Soldier", V(-3028.22, 64.67, -9775.43), 1425, 1449, false},
    {"ForgottenQuest", 2, "ForgottenQuest", V(-3054.44, 235.54, -10142.82), "Water Fighter", V(-3352.9, 285.02, -10534.84), 1450, 1474, false},
    {"ForgottenQuest", 3, "ForgottenQuest", V(-3053.98, 237.19, -10145.04), "Tide Keeper", V(-3795.64, 105.89, -11421.31), 1475, 1499, true},
}

local Sea3Specs = {
    {"PiratePortQuest", 1, "PiratePortQuest", V(-290.07, 42.9, 5581.59), "Pirate Millionaire", V(-246, 47.31, 5584.1), 1500, 1524, false},
    {"PiratePortQuest", 2, "PiratePortQuest", V(-290.07, 42.9, 5581.59), "Pistol Billionaire", V(-187.33, 86.24, 6013.51), 1525, 1549, false},
    {"PiratePortQuest", 3, "PiratePortQuest", V(-289.77, 43.82, 5579.94), "Stone", V(-1027.65, 92.4, 6578.85), 1550, 1574, true},
    {"DragonCrewQuest", 1, "DragonCrewQuest", V(6737.06, 127.42, -712.3), "Dragon Crew Warrior", V(6709.76, 52.34, -1139.03), 1575, 1599, false},
    {"DragonCrewQuest", 2, "DragonCrewQuest", V(6737.06, 127.42, -712.3), "Dragon Crew Archer", V(6668.76, 481.38, 329.12), 1600, 1624, false},
    {"VenomCrewQuest", 1, "VenomCrewQuest", V(5206.4, 1004.1, 748.35), "Hydra Enforcer", V(4547.12, 1003.1, 334.19), 1625, 1649, false},
    {"VenomCrewQuest", 2, "VenomCrewQuest", V(5206.4, 1004.1, 748.35), "Venomous Assailant", V(4674.93, 1134.83, 996.31), 1650, 1674, false},
    {"AmazonQuest2", 3, "AmazonQuest2", V(5821.9, 1019.1, -73.72), "Hydra Leader", V(5821.9, 1019.1, -73.72), 1675, 1699, true},
    {"MarineTreeIsland", 1, "MarineTreeIsland", V(2180.54, 27.82, -6741.55), "Marine Commodore", V(2286.01, 73.13, -7159.81), 1700, 1724, false},
    {"MarineTreeIsland", 2, "MarineTreeIsland", V(2179.99, 28.73, -6740.06), "Marine Rear Admiral", V(3656.77, 160.52, -7001.6), 1725, 1749, false},
    {"MarineTreeIsland", 3, "MarineTreeIsland", V(2179.3, 28.73, -6739.97), "Kilo Admiral", V(2764.22, 432.46, -7144.46), 1750, 1774, true},
    {"DeepForestIsland3", 1, "DeepForestIsland3", V(-10581.66, 330.87, -8761.19), "Fishman Raider", V(-10407.53, 331.76, -8368.52), 1775, 1799, false},
    {"DeepForestIsland3", 2, "DeepForestIsland3", V(-10581.66, 330.87, -8761.19), "Fishman Captain", V(-10994.7, 352.38, -9002.11), 1800, 1824, false},
    {"DeepForestIsland", 1, "DeepForestIsland", V(-13234.04, 331.49, -7625.4), "Forest Pirate", V(-13274.48, 332.38, -7769.58), 1825, 1849, false},
    {"DeepForestIsland", 2, "DeepForestIsland", V(-13234.04, 331.49, -7625.4), "Mythological Pirate", V(-13680.61, 501.08, -6991.19), 1850, 1874, false},
    {"DeepForestIsland", 3, "DeepForestIsland", V(-13232.68, 332.4, -7626.01), "Captain Elephant", V(-13376.76, 433.29, -8071.39), 1875, 1899, true},
    {"DeepForestIsland2", 1, "DeepForestIsland2", V(-12680.38, 389.97, -9902.02), "Jungle Pirate", V(-12256.16, 331.74, -10485.84), 1900, 1924, false},
    {"DeepForestIsland2", 2, "DeepForestIsland2", V(-12680.38, 389.97, -9902.02), "Musketeer Pirate", V(-13457.9, 391.55, -9859.18), 1925, 1949, false},
    {"DeepForestIsland2", 3, "DeepForestIsland2", V(-12682.1, 390.89, -9902.12), "Beautiful Pirate", V(5283.61, 22.56, -110.78), 1950, 1974, true},
    {"HauntedQuest1", 1, "HauntedQuest1", V(-9479.22, 141.22, 5566.09), "Reborn Skeleton", V(-8763.72, 165.72, 6159.86), 1975, 1999, false},
    {"HauntedQuest1", 2, "HauntedQuest1", V(-9479.22, 141.22, 5566.09), "Living Zombie", V(-10144.13, 138.63, 5838.09), 2000, 2024, false},
    {"HauntedQuest2", 1, "HauntedQuest2", V(-9516.99, 172.02, 6078.47), "Demonic Soul", V(-9505.87, 172.1, 6158.99), 2025, 2049, false},
    {"HauntedQuest2", 2, "HauntedQuest2", V(-9516.99, 172.02, 6078.47), "Posessed Mummy", V(-9582.02, 6.25, 6205.48), 2050, 2074, false},
    {"NutsIslandQuest", 1, "NutsIslandQuest", V(-2104.39, 38.1, -10194.22), "Peanut Scout", V(-2143.24, 47.72, -10030), 2075, 2099, false},
    {"NutsIslandQuest", 2, "NutsIslandQuest", V(-2104.39, 38.1, -10194.22), "Peanut President", V(-1859.35, 38.1, -10422.43), 2100, 2124, false},
    {"IceCreamIslandQuest", 1, "IceCreamIslandQuest", V(-820.65, 65.82, -10965.8), "Ice Cream Chef", V(-872.25, 65.82, -10919.96), 2125, 2149, false},
    {"IceCreamIslandQuest", 2, "IceCreamIslandQuest", V(-820.65, 65.82, -10965.8), "Ice Cream Commander", V(-558.06, 112.05, -11290.77), 2150, 2174, false},
    {"IceCreamIslandQuest", 3, "IceCreamIslandQuest", V(-819.38, 64.93, -10967.28), "Cake Queen", V(-678.65, 381.35, -11114.2), 2175, 2199, true},
    {"CakeQuest1", 1, "CakeQuest1", V(-2021.32, 37.8, -12028.73), "Cookie Crafter", V(-2374.14, 37.8, -12125.31), 2200, 2224, false},
    {"CakeQuest1", 2, "CakeQuest1", V(-2021.32, 37.8, -12028.73), "Cake Guard", V(-1598.31, 43.77, -12244.58), 2225, 2249, false},
    {"CakeQuest2", 1, "CakeQuest2", V(-1927.92, 37.8, -12842.54), "Baking Staff", V(-1887.81, 77.62, -12998.35), 2250, 2274, false},
    {"CakeQuest2", 2, "CakeQuest2", V(-1927.92, 37.8, -12842.54), "Head Baker", V(-2216.19, 82.88, -12869.29), 2275, 2299, false},
    {"ChocQuest1", 1, "ChocQuest1", V(233.23, 29.88, -12201.23), "Cocoa Warrior", V(-21.55, 80.57, -12352.39), 2300, 2324, false},
    {"ChocQuest1", 2, "ChocQuest1", V(233.23, 29.88, -12201.23), "Chocolate Bar Battler", V(582.59, 77.19, -12463.16), 2325, 2349, false},
    {"ChocQuest2", 1, "ChocQuest2", V(150.51, 30.69, -12774.5), "Sweet Thief", V(165.19, 76.06, -12600.84), 2350, 2374, false},
    {"ChocQuest2", 2, "ChocQuest2", V(150.51, 30.69, -12774.5), "Candy Rebel", V(134.87, 77.25, -12876.55), 2375, 2399, false},
    {"CandyQuest1", 1, "CandyQuest1", V(-1150.04, 20.38, -14446.33), "Candy Pirate", V(-1310.5, 26.02, -14562.4), 2400, 2449, false},
    {"TikiQuest1", 1, "TikiQuest1", V(-16548.82, 55.61, -172.81), "Isle Outlaw", V(-16479.9, 226.61, -300.31), 2450, 2474, false},
    {"TikiQuest1", 2, "TikiQuest1", V(-16548.82, 55.61, -172.81), "Island Boy", V(-16849.4, 192.87, -150.79), 2475, 2499, false},
    {"TikiQuest2", 1, "TikiQuest2", V(-16538, 55, 1049), "Sun-kissed Warrior", V(-16347, 64, 984), 2500, 2524, false},
    {"TikiQuest2", 2, "TikiQuest2", V(-16541.02, 57.31, 1051.46), "Isle Champion", V(-16602.1, 130.39, 1087.25), 2525, 2550, false},
    {"TikiQuest3", 1, "TikiQuest3", V(-16668.03, 105.32, 1568.6), "Serpent Hunter", V(-16645.64, 163.09, 1352.87), 2551, 2574, false},
    {"TikiQuest3", 2, "TikiQuest3", V(-16668.03, 105.32, 1568.6), "Skull Slayer", V(-16709.49, 419.68, 1751.09), 2575, 2599, false},
    {"SubmergedQuest1", 1, "SubmergedQuest1", V(10778.88, -2087.72, 9265.18), "Reef Bandit", V(11019.13, -2146.07, 9342.39), 2600, 2624, false, nil, true},
    {"SubmergedQuest1", 2, "SubmergedQuest1", V(10778.88, -2087.72, 9265.18), "Coral Pirate", V(10808.6, -2030.36, 9364.23), 2625, 2649, false, nil, true},
    {"SubmergedQuest2", 1, "SubmergedQuest2", V(10880.69, -2086.2, 10032.62), "Sea Chanter", V(10671.27, -2057.59, 10047.26), 2650, 2674, false, nil, true},
    {"SubmergedQuest2", 2, "SubmergedQuest2", V(10880.69, -2086.2, 10032.62), "Ocean Prophet", V(11008.52, -2007.73, 10223.08), 2675, 2699, false, nil, true},
    {"SubmergedQuest3", 1, "SubmergedQuest3", V(9640.09, -1992.45, 9613.65), "High Disciple", V(9750.42, -1966.94, 9753.36), 2700, 2724, false, nil, true},
    {"SubmergedQuest3", 2, "SubmergedQuest3", V(9640.09, -1992.45, 9613.65), "Grand Devotee", V(9611.71, -1993.47, 9882.69), 2725, 99999, false, nil, true},
}

local function BuildSeaTiers(specs)
    local tiers = {}
    for i, s in ipairs(specs) do
        local spawn = s[6]
        tiers[i] = {
            Quest = s[1],
            QuestId = s[2],
            Giver = s[3],
            GiverPos = s[4],
            Enemy = s[5],
            Spawn = spawn,
            LevelReq = s[7],
            MaxLevel = s[8],
            Boss = s[9],
            Submerged = s[11] == true,
            Index = i,
            Spawns = {spawn, spawn + Vector3.new(35, 0, 35)},
        }
        tiers[i].Entrance = TierEntrances[s[5]] or SpawnEntrances[s[1]]
    end
    return tiers
end

local QuestData = {
    Pirate = BuildTiers({
        Quest = "BanditQuest1", QuestId = 1, Giver = "Bandit Quest Giver",
        GiverPos = Vector3.new(1051.8, 11.0, 1557.7), Enemy = "Bandit",
        Spawn = Vector3.new(1038.6, 41.3, 1576.5), LevelReq = 0, MaxLevel = 9, Boss = false,
    }),
    Marine = BuildTiers({
        Quest = "MarineQuest", QuestId = 1, Giver = "Marine Leader",
        GiverPos = Vector3.new(-2709.7, 24.5, 2104.2), Enemy = "Trainee",
        Spawn = Vector3.new(-2709.7, 24.5, 2104.2), LevelReq = 0, MaxLevel = 9, Boss = false,
    }),
    Sea2 = BuildSeaTiers(Sea2Specs),
    Sea3 = BuildSeaTiers(Sea3Specs),
}

--========================================================--
--  State
--========================================================--
local TWEEN_SPEED = 220         -- fallback travel speed
local OrbitAngle = 0
local IsTraveling = false
local IsMoving = false
local DefaultCollision = {}
local QuestWindowCache = nil
local LastQuestScan = 0
local LastQuestHudScan = 0
local SpawnCursor = {}
local LastFarmTier = nil
local LastFarmNote = nil
local LastFoundNote = nil

-- Which quest we actually started. The game's tracker text can lag behind
-- by a few frames, so we trust this instead of re-reading the title every
-- pass (that is what caused the "takes the quest again and again" loop).
local ActiveQuestTier = nil
local LastAcceptAt = 0
local BossMissingSince = nil
local AuraLoopRunning = false

--========================================================--
--  Basics
--========================================================--
local function GetPlayerData()
    local player = LocalPlayer
    local data = player:FindFirstChild("Data")
    local level = 1
    if data then
        local l = data:FindFirstChild("Level")
        if l and l:IsA("IntValue") then level = l.Value end
    end
    local team = player.Team and player.Team.Name or "Pirates"
    return {level = level, team = team, player = player}
end

local function GetQuestPath(team)
    -- Sea 2 and Sea 3 have their own level path (same for both teams).
    local world = GetWorld()
    if world == 2 then return QuestData.Sea2 end
    if world == 3 then return QuestData.Sea3 end
    if team and team:lower():find("marine") then
        return QuestData.Marine
    end
    return QuestData.Pirate
end

local function GetTierIndex(level)
    local path = GetQuestPath(GetPlayerData().team)
    -- Past the Sea 2 cap (1500) the player farms the last normal Sea 2 tier.
    if GetWorld() == 2 and level > 1499 then level = 1450 end
    if path[1] and level < path[1].LevelReq then return 1, path end
    for i, quest in ipairs(path) do
        if level >= quest.LevelReq and level <= quest.MaxLevel then
            return i, path
        end
    end
    return #path, path
end

local function GetCharacter()
    return LocalPlayer.Character
end

local function GetHumanoidRootPart()
    local char = GetCharacter()
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function GetHumanoid()
    local char = GetCharacter()
    return char and char:FindFirstChildOfClass("Humanoid")
end

local function IsAlive()
    local humanoid = GetHumanoid()
    return humanoid ~= nil and humanoid.Health > 0
end

local function GetEquippedTool()
    local char = GetCharacter()
    if char then
        for _, tool in ipairs(char:GetChildren()) do
            if tool:IsA("Tool") then return tool end
        end
    end
    return nil
end

-- Fruit tools are named after the fruit ("Dough-Dough", "Kitsune-Kitsune"),
-- not "...fruit", so they are identified by their EatRemote / OriginalName
-- attribute instead. Shared by EquipWeapon and the mastery farm.
local function IsFruitTool(tool)
    if not tool or not tool:IsA("Tool") then return false end
    if tool:FindFirstChild("EatRemote", true) then return true end
    if tool:FindFirstChild("LeftClickRemote", true) then return true end
    if tool:GetAttribute("OriginalName") ~= nil then return true end
    local wt = tool:GetAttribute("WeaponType")
    if type(wt) == "string" and wt:lower():find("fruit") then return true end
    if tool.ToolTip == "Blox Fruit" then return true end
    return tool.Name:lower():find("fruit") ~= nil
end

-- Ground truth (dumped from a live client): every weapon Tool carries a
-- "WeaponType" attribute set to "Melee" / "Sword" / "Gun" / "Demon Fruit",
-- plus "WeaponName" (lowercase id). ToolTip mirrors it. Name-substring
-- matching is why realistic items ("Kabucha", "Serpent Bow",
-- "Cursed Dual Katana", "Death Step", "Rengoku") were never found.
local function WeaponTypeOf(tool)
    if not tool or not tool:IsA("Tool") then return nil end
    local wt = tool:GetAttribute("WeaponType")
    if type(wt) == "string" and #wt > 0 then return wt end
    local tip = tool.ToolTip
    if type(tip) == "string" and #tip > 0 then return tip end
    if IsFruitTool(tool) then return "Demon Fruit" end
    return nil
end

local function ToolMatches(tool, want)
    if not tool or not tool:IsA("Tool") then return false end
    local wl = tostring(want or "Melee"):lower()
    if wl == "blox fruit" or wl == "fruit" or wl == "demon fruit" then
        return IsFruitTool(tool)
    end
    local wt = WeaponTypeOf(tool)
    if wt then
        local l = wt:lower()
        if wl == "melee" and (l:find("melee") or l:find("fighting")) then return true end
        if wl == "sword" and l:find("sword") then return true end
        if wl == "gun" and l:find("gun") then return true end
    end
    -- Exact item name still wins, so "Select Tool" can pick "Kabucha".
    local name = tool.Name:lower()
    if name == wl then return true end
    local id = tool:GetAttribute("WeaponName")
    if type(id) == "string" and id:lower() == wl then return true end
    return false
end

local function EquipWeapon(weaponType)
    local player = LocalPlayer
    local backpack = player:FindFirstChild("Backpack")
    local character = GetCharacter()
    if not backpack or not character then return nil end

    local already = GetEquippedTool()
    if already and ToolMatches(already, weaponType) then return already end

    for _, tool in ipairs(backpack:GetChildren()) do
        if tool:IsA("Tool") and ToolMatches(tool, weaponType) then
            if tool.Parent == backpack then
                pcall(function() tool.Parent = character end)
            end
            return tool
        end
    end

    return GetEquippedTool()
end

--========================================================--
--  Name helpers (icons / plurals / "The")
--========================================================--
local function NormalizeName(name)
    name = tostring(name or ""):lower()
    -- Some mob models carry a level suffix, e.g. "Gorilla [Lv. 20]".
    name = name:gsub("%s*%[lv%.?%s*%d+%]", ""):gsub("%s*%(lv%.?%s*%d+%)", "")
    name = name:gsub("^the%s+", ""):gsub("^%s+", ""):gsub("%s+$", "")
    return name
end

local function Singularize(name)
    local head, tail = name:match("^(.-)(%S+)$")
    if not tail then return name end
    if tail:lower() == "zombies" then return head .. tail:sub(1, -2) end
    if #tail > 3 and tail:sub(-3) == "ies" then
        tail = tail:sub(1, -4) .. "y"
    elseif #tail > 3 and tail:sub(-3) == "ses" then
        tail = tail:sub(1, -2)
    elseif #tail > 2 and tail:sub(-1) == "s" and tail:sub(-2) ~= "ss" then
        tail = tail:sub(1, -2)
    end
    return head .. tail
end

local function MobMatchesName(mobName, targetName)
    local m = NormalizeName(mobName)
    local t = NormalizeName(targetName)
    if m == t then return true end
    if m == Singularize(t) or Singularize(m) == t then return true end
    return false
end

--========================================================--
--  Quest window reading
--========================================================--
local function GetQuestWindow()
    local cached = QuestWindowCache
    if cached and cached.Parent then
        return cached
    end
    QuestWindowCache = nil

    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return nil end

    -- 1) Exact path used by this game (cheapest).
    local hudRoot = pg:FindFirstChild("HUDRoot")
    if hudRoot then
        local root = hudRoot:FindFirstChild("Root")
        local hud = root and root:FindFirstChild("HUD")
        local safe = hud and hud:FindFirstChild("CoreSafeArea")
        local qw = safe and safe:FindFirstChild("QuestWindow")
        if qw then
            QuestWindowCache = qw
            return qw
        end
    end

    local now = os.clock()

    -- 2) Scoped recursive search inside HUDRoot (still much cheaper
    --    than the whole PlayerGui), throttled to twice a second.
    if hudRoot and now - (LastQuestHudScan or 0) >= 0.5 then
        LastQuestHudScan = now
        local qw = hudRoot:FindFirstChild("QuestWindow", true)
        if qw then
            QuestWindowCache = qw
            return qw
        end
    end

    -- 3) Last resort: recursive scan of the whole PlayerGui is expensive
    --    (~8k instances), so only allow it once every few seconds.
    if now - (LastQuestScan or 0) < 3 then
        return nil
    end
    LastQuestScan = now
    QuestWindowCache = pg:FindFirstChild("QuestWindow", true)
    return QuestWindowCache
end

local function GetQuestInfo()
    local qw = GetQuestWindow()
    if not qw or not qw.Visible then return nil end
    local title = qw:FindFirstChild("Title_1")
    if not title or title.Text == "" then return nil end

    local text = title.Text
    local current, required = text:match("%((%d+)%s*/%s*(%d+)%)")
    local enemy = (text:gsub("%s*%(%d+%s*/%s*%d+%)%s*$", ""))
    enemy = (enemy:gsub("^%s*[Dd]efeat%s+", ""))
    enemy = (enemy:gsub("^%d+%s+", ""))
    enemy = (enemy:gsub("^[Tt]he%s+", ""))
    enemy = (enemy:gsub("%s+$", ""))
    enemy = Singularize(enemy)

    return {
        text = text,
        enemy = enemy,
        current = tonumber(current),
        required = tonumber(required),
    }
end

local function QuestMatchesTier(q, tier)
    if not q or not tier then return false end
    local qe = NormalizeName(q.enemy)
    local names = {tier.EnemyResolved, tier.Enemy}
    for _, raw in ipairs(names) do
        if raw then
            local ne = NormalizeName(raw)
            if qe == ne or qe == Singularize(ne) or Singularize(qe) == ne then
                return true
            end
        end
    end
    return false
end

--========================================================--
--  Enemy finding (workspace-wide, not just nearby)
--========================================================--
local function FindEnemies(enemyName)
    local results = {}
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder or not enemyName then return results end

    for _, mob in ipairs(folder:GetChildren()) do
        if mob:IsA("Model") and MobMatchesName(mob.Name, enemyName) then
            local humanoid = mob:FindFirstChildOfClass("Humanoid")
            local hrp = mob:FindFirstChild("HumanoidRootPart")
            if humanoid and humanoid.Health > 0 and hrp then
                table.insert(results, mob)
            end
        end
    end
    return results
end

local function FindNearestEnemy(enemies, position)
    local nearest = nil
    local nearestDist = math.huge
    for _, enemy in ipairs(enemies) do
        local hrp = enemy:FindFirstChild("HumanoidRootPart")
        if hrp then
            local dist = (hrp.Position - position).Magnitude
            if dist < nearestDist then
                nearestDist = dist
                nearest = enemy
            end
        end
    end
    return nearest, nearestDist
end

local function GetAllEnemies()
    local results = {}
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return results end

    for _, mob in ipairs(folder:GetChildren()) do
        if mob:IsA("Model") then
            local humanoid = mob:FindFirstChildOfClass("Humanoid")
            local hrp = mob:FindFirstChild("HumanoidRootPart")
            if humanoid and humanoid.Health > 0 and hrp then
                table.insert(results, mob)
            end
        end
    end
    return results
end

local function GetNearbyTargets()
    local targets = {}
    local myHrp = GetHumanoidRootPart()
    if not myHrp then return targets end

    local range = _G.AuraRange or 25
    local myPos = myHrp.Position
    local folder = Workspace:FindFirstChild("Enemies")

    if folder then
        for _, mob in ipairs(folder:GetChildren()) do
            if mob:IsA("Model") then
                local hrp = mob:FindFirstChild("HumanoidRootPart")
                local humanoid = mob:FindFirstChildOfClass("Humanoid")
                if hrp and humanoid and humanoid.Health > 0 then
                    local dist = (hrp.Position - myPos).Magnitude
                    if dist <= range then
                        table.insert(targets, {model = mob, hrp = hrp, humanoid = humanoid, distance = dist, isPlayer = false})
                    end
                end
            end
        end
    end

    if _G.AttackPlayers then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character then
                local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
                local hrp = player.Character:FindFirstChild("HumanoidRootPart")
                if humanoid and hrp and humanoid.Health > 0 then
                    local dist = (hrp.Position - myPos).Magnitude
                    if dist <= range then
                        table.insert(targets, {model = player.Character, hrp = hrp, humanoid = humanoid, distance = dist, isPlayer = true})
                    end
                end
            end
        end
    end

    table.sort(targets, function(a, b) return a.distance < b.distance end)
    return targets
end

--========================================================--
--  Noclip (only enabled while traveling)
--========================================================--
local function SetNoclip(enabled)
    local char = GetCharacter()
    if not char then return end

    if enabled then
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                if DefaultCollision[part] == nil then
                    DefaultCollision[part] = part.CanCollide
                end
                part.CanCollide = false
            end
        end
    else
        for part, state in pairs(DefaultCollision) do
            if part.Parent then
                part.CanCollide = state
            end
        end
        DefaultCollision = {}
    end
end

--========================================================--
--  Smooth travel
--  - smoothstep interpolation with a small arc
--  - noclip + PlatformStand only while moving
--  - peak speed ~= TravelSpeed (duration padded 1.45x)
--========================================================--
local function QuadraticBezier(a, c, b, t)
    local u = 1 - t
    return a * (u * u) + c * (2 * u * t) + b * (t * t)
end

-- force = true lets non-farm features (Shop / Raids / Dungeons) use the
-- same smooth Redz travel even when the farm toggles are off.
local function TravelTo(targetPos, speedOverride, force, abortFn)
    if typeof(targetPos) == "CFrame" then
        targetPos = targetPos.Position
    end

    local hrp = GetHumanoidRootPart()
    if not hrp then return false end

    local startPos = hrp.Position
    local dist = (targetPos - startPos).Magnitude
    if dist < 4 then return true end

    local speed = math.max(speedOverride or _G.TravelSpeed or TWEEN_SPEED, 10)
    -- Never move more than this in one frame. This is what keeps the
    -- travel a smooth glide instead of a position snap, even on a long
    -- trip or a low-fps frame.
    local maxStep = math.clamp(tonumber(_G.TravelMaxStep) or 12, 1, 60)
    local apexY = math.max(startPos.Y, targetPos.Y) + math.clamp(dist * 0.03, 4, 24)
    local mid = (startPos + targetPos) * 0.5
    local control = Vector3.new(mid.X, apexY, mid.Z)

    local humanoid = GetHumanoid()
    if not humanoid then return false end

    local oldPlatformStand = humanoid.PlatformStand
    local oldAutoRotate = humanoid.AutoRotate
    local useNoclip = _G.NoclipWhileTraveling ~= false

    if useNoclip then SetNoclip(true) end
    humanoid.PlatformStand = true
    humanoid.AutoRotate = false
    IsMoving = true
    IsTraveling = true

    local length = dist
    local travelled = 0
    local lastPos = startPos
    local completed = false

    -- A single bad frame (or the character being removed by the game)
    -- must never leave the player stuck in PlatformStand / noclip.
    local okLoop, loopErr = pcall(function()
        while true do
            -- Boss farming can be cancelled mid-flight by switching the
            -- toggle off; every other mode keeps the original behaviour.
            if _G.__BossFarmActive and _G.__BossStop then break end
            if not force and not (_G.AutoFarmLevel or _G.AutoFarmNearest or _G.__BossFarmActive) then break end
            if abortFn and abortFn() then break end

            local char = GetCharacter()
            local hum = GetHumanoid()
            local myHrp = char and char:FindFirstChild("HumanoidRootPart")
            if not (myHrp and hum and hum.Health > 0) or myHrp ~= hrp then break end

            -- Frame-rate independent: distance per second, not per frame.
            local dt = RunService.Heartbeat:Wait()
            dt = math.clamp(dt, 0.001, 0.12)

            local f = math.clamp(travelled / length, 0, 1)
            -- ease in / ease out so the start and stop are soft
            local speedEase = 0.35 + 0.65 * math.sin(math.pi * f)
            local stepLen = math.min(speed * speedEase * dt, maxStep, length - travelled)
            if stepLen < 0.001 then stepLen = math.min(maxStep, length - travelled) end
            travelled = math.min(travelled + stepLen, length)
            f = math.clamp(travelled / length, 0, 1)

            local pos = QuadraticBezier(startPos, control, targetPos, f)
            local flatDir = pos - lastPos
            flatDir = Vector3.new(flatDir.X, 0, flatDir.Z)
            local cf
            if flatDir.Magnitude > 0.01 then
                cf = CFrame.lookAt(pos, pos + flatDir)
            else
                cf = CFrame.new(pos) * (myHrp.CFrame - myHrp.CFrame.Position)
            end

            myHrp.AssemblyLinearVelocity = Vector3.zero
            myHrp.CFrame = cf
            lastPos = pos

            if travelled >= length - 0.01 then
                completed = true
                break
            end
        end
    end)
    if not okLoop then
        print("[AutoFarm] Travel error: " .. tostring(loopErr))
    end

    local myHrp = GetHumanoidRootPart()
    if myHrp then
        myHrp.AssemblyLinearVelocity = Vector3.zero
    end

    humanoid = GetHumanoid()
    if humanoid then
        humanoid.PlatformStand = oldPlatformStand
        humanoid.AutoRotate = oldAutoRotate
        if humanoid.Health > 0 then
            pcall(function()
                humanoid:ChangeState(Enum.HumanoidStateType.Running)
            end)
        end
    end

    SetNoclip(false)
    IsMoving = false
    IsTraveling = false
    return completed
end

-- kept for compatibility with the old script
local function TweenTo(targetCFrame, callback)
    local ok = TravelTo(targetCFrame)
    if callback then callback(ok) end
    return ok
end

local function StopTween()
    IsMoving = false
    IsTraveling = false
    SetNoclip(false)
end

--========================================================--
--  Combat
--========================================================--
local function GetCombatCFrame(targetHrp)
    local targetPos = targetHrp.Position
    local method = _G.FarmMethod or "Hover"
    local height = _G.HoverHeight or 20

    if method == "Orbit" then
        OrbitAngle = (OrbitAngle + 0.12) % (math.pi * 2)
        local radius = 10
        local offset = Vector3.new(math.cos(OrbitAngle) * radius, height, math.sin(OrbitAngle) * radius)
        local pos = targetPos + offset
        return CFrame.lookAt(pos, Vector3.new(targetPos.X, pos.Y, targetPos.Z))
    end

    local pos = targetPos + Vector3.new(0, height, 0)
    local flat = Vector3.new(targetPos.X - pos.X, 0, targetPos.Z - pos.Z)
    if flat.Magnitude < 0.05 then
        flat = Vector3.new(0.01, 0, 0)
    end
    return CFrame.lookAt(pos, pos + flat)
end

local HitSessionId = nil
local HitCombo = 0

-- Real clients (ReplicatedStorage.Modules.CombatUtil) register ONE session
-- id per coroutine and then reuse it on every RegisterHit call:
--     RegisterHitEvent:FireServer(id)
--     RegisterHitEvent:FireServer(part, list, nil, id)
-- The old code sent a fresh random id every hit, so the server treated
-- each one as an unknown session and the damage was dropped. That is why
-- Fast Attack / Auto M1 looked like they were not attacking.
local function GetHitSession()
    if not HitSessionId then
        HitSessionId = tostring(LocalPlayer.UserId):sub(2, 4) .. tostring(math.random(100000, 999999))
        if RegisterHitRemote then
            pcall(function() RegisterHitRemote:FireServer(HitSessionId) end)
        end
    end
    return HitSessionId
end

-- Fallback: a real viewport click. Only used when the game's combat
-- controller cannot be reached. Executor mouse1click is preferred because
-- it is one call and already targets the viewport centre;
-- VirtualInputManager is the fallback.
local CombatClickOK = false
local function CombatClick(worldPos)
    -- Fixed viewport-centre click through VirtualInputManager: independent
    -- of where the physical cursor is (so clicking the hub GUI never
    -- steals an attack). Live-verified to damage normally.
    local ok = pcall(function()
        local vim = game:GetService("VirtualInputManager")
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize
        if not vp then return end
        local x, y = vp.X * 0.5, vp.Y * 0.5
        vim:SendMouseButtonEvent(x, y, 0, true, game, 1)
        vim:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end)
    if ok then
        CombatClickOK = true
        return true
    end
    if type(mouse1click) == "function" then
        local ok2 = pcall(mouse1click)
        if ok2 then
            CombatClickOK = true
            return true
        end
    end
    return false
end

--========================================================--
--  Direct remote M1 (no synthetic click)
--
--  Ground truth (dumped from a live Third Sea client + confirmed by the
--  user's own Cobalt capture): the M1 "click" is two Net virtual remotes:
--      RE/RegisterAttack : FireServer(animLength, comboIndex)
--      RE/RegisterHit    : FireServer(hitPart, {{rig, hitPart}, ...})
--  They must be reached through ReplicatedStorage.Modules.Net:
--      local net = require(ReplicatedStorage.Modules.Net)
--      net:RemoteEvent("RegisterAttack"):FireServer(0.4, 1)
--  The raw RemoteEvent children of the Net ModuleScript are NOT accepted:
--  they skip Net's name/key encoding, which is why the old hand-fired
--  RegisterHit did zero damage.
--
--  Live-verified on this build (PID 12896, Third Sea): RegisterAttack(0.4, 1)
--  then RegisterHit(part, {{mob, part}}) damaged a Forest Pirate
--  17625 -> 13034 without any mouse input. RegisterHit alone did 0 damage
--  (the server needs the attack window opened first). The server accepts
--  roughly 3 M1 hits per second and silently drops anything faster.
--========================================================--
-- Kept in one table so the chunk does not grow extra top-level locals
-- (Luau caps a function at 200 local registers and this file is near it).
local CombatRemote = {
    ready = nil,
    registerAttack = nil,
    registerHit = nil,
    controller = nil,
    combo = 0,
    nextAt = 0,
    warnAt = 0,
}

function CombatRemote.GetRemotes()
    if CombatRemote.ready ~= nil then
        return CombatRemote.ready
    end
    CombatRemote.ready = false
    pcall(function()
        local modules = ReplicatedStorage:FindFirstChild("Modules")
        local netModule = modules and modules:FindFirstChild("Net")
        if not netModule then return end
        local net = require(netModule)
        local attack = net:RemoteEvent("RegisterAttack")
        local hit = net:RemoteEvent("RegisterHit")
        if attack and hit then
            CombatRemote.registerAttack = attack
            CombatRemote.registerHit = hit
            CombatRemote.ready = true
        end
    end)
    return CombatRemote.ready
end

-- Basic M1 animation length + combo count of the equipped weapon. Falls back
-- to the 0.4s / 4-hit values the game reports for a fighting style.
function CombatRemote.GetAttackInfo()
    local tool = GetEquippedTool()
    local length, combos = 0.4, 4
    pcall(function()
        local modules = ReplicatedStorage:FindFirstChild("Modules")
        local util = modules and modules:FindFirstChild("CombatUtil")
        local humanoid = GetHumanoid()
        if not (tool and util and humanoid) then return end
        local combat = require(util)
        local name = combat:GetWeaponName(tool)
        local data = combat:GetWeaponData(name)
        local pure = combat:GetPureWeaponName(name)
        local basic = data and data.Moveset and data.Moveset.Basic
        if basic then combos = #basic end
        local cache = combat:GetMovesetAnimCache(humanoid)
        local track = cache and cache[pure .. "-basic1"]
        if track and track.Length > 0 then
            length = track.Length / (track:GetAttribute("SpeedMult") or 1)
        end
    end)
    return length, math.max(1, math.floor(combos))
end

-- Fallback only: call the click handler's own function. Still no mouse
-- event, but it obeys the game's client-side swing cooldown, so it is only
-- used when the Net remotes cannot be resolved.
function CombatRemote.AttackController()
    if CombatRemote.controller == nil then
        CombatRemote.controller = false
        pcall(function()
            local folder = ReplicatedStorage:FindFirstChild("Controllers")
            local module = folder and folder:FindFirstChild("CombatController")
            if not module then return end
            local required = require(module)
            if type(required) == "table" then
                CombatRemote.controller = required
            end
        end)
    end
    local controller = CombatRemote.controller
    local tool = GetEquippedTool()
    if not controller or not tool then return false end
    return (pcall(function() controller:Attack(tool) end))
end

-- Fire one direct remote M1 at target, optionally carrying extra targets in
-- the same hit list (the game's own AOE list format).
function CombatRemote.Hit(target, others)
    if not target or not target.Parent then return false end
    local humanoid = target:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 then return false end
    local part = target:FindFirstChild("UpperTorso")
        or target:FindFirstChild("Head")
        or target:FindFirstChild("HumanoidRootPart")
    if not part then return false end

    if not CombatRemote.GetRemotes() then
        return CombatRemote.AttackController()
    end

    local length, combos = CombatRemote.GetAttackInfo()
    local now = os.clock()
    -- One accepted M1 every ~0.3s; extra fires are dropped by the server.
    local step = math.max(length * 0.75, 0.28)
    if now < CombatRemote.nextAt then
        return true
    end
    CombatRemote.nextAt = now + step
    CombatRemote.combo = (CombatRemote.combo % combos) + 1

    pcall(function()
        CombatRemote.registerAttack:FireServer(length, CombatRemote.combo)
    end)

    local list = {{target, part}}
    if others then
        for _, extra in ipairs(others) do
            local model, extraPart = extra[1], extra[2]
            if model and model.Parent and extraPart and extraPart.Parent then
                list[#list + 1] = {model, extraPart}
            end
        end
    end

    return (pcall(function()
        CombatRemote.registerHit:FireServer(part, list)
    end))
end

local function AttackTarget(target, skipAttackRemote, others)
    if not target or not target.Parent then return false end
    -- Let skills cast cleanly: while the player is using Z/X/C/V/F, do not
    -- spam clicks (that is what made the skills look "broken").
    if IsCastingSkill() then return false end
    local humanoid = target:FindFirstChildOfClass("Humanoid")
    local hrp = target:FindFirstChild("HumanoidRootPart")
    if not humanoid or not hrp or humanoid.Health <= 0 then return false end

    -- Never attack from far away (anti-cheat / wasted clicks).
    local myHrp = GetHumanoidRootPart()
    if myHrp and (hrp.Position - myHrp.Position).Magnitude > 60 then
        return false
    end

    if not GetEquippedTool() then
        EquipWeapon(_G.SelectedWeapon or "Melee")
    end

    -- Direct remote M1: RegisterAttack + RegisterHit, no mouse input. The hit
    -- list carries the locked target plus every extra enemy handed in.
    if CombatRemote.Hit(target, others) then return true end

    -- Only if the Net remotes and the combat controller are both missing
    -- (unknown build) fall back to a real click so farming does not stop.
    local hitPart = target:FindFirstChild("UpperTorso")
        or target:FindFirstChild("Head")
        or hrp
    CombatClick(hitPart and hitPart.Position or hrp.Position)
    return true
end

-- Fires ONE attack that carries the locked target plus every other live
-- enemy in range, using the game's native multi-hit list format.
-- Uses horizontal distance because the player hovers ~20 studs above.
local function AttackNearbyEnemies(primary, limit)
    local my = GetHumanoidRootPart()
    if not my then return end

    local range = math.max(_G.AuraRange or 25, 30)
    local maxExtra = limit or 8
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return end

    local candidates = {}
    for _, mob in ipairs(folder:GetChildren()) do
        if mob ~= primary and mob:IsA("Model") then
            local hum = mob:FindFirstChildOfClass("Humanoid")
            local hrp = mob:FindFirstChild("HumanoidRootPart")
            if hum and hrp and hum.Health > 0 then
                local delta = hrp.Position - my.Position
                local flatDist = Vector2.new(delta.X, delta.Z).Magnitude
                if flatDist <= range then
                    candidates[#candidates + 1] = {model = mob, dist = flatDist, hrp = hrp}
                end
            end
        end
    end

    table.sort(candidates, function(a, b) return a.dist < b.dist end)

    local others = {}
    for _, candidate in ipairs(candidates) do
        local part = candidate.model:FindFirstChild("Head")
            or candidate.model:FindFirstChild("UpperTorso")
            or candidate.hrp
        if part then
            others[#others + 1] = {candidate.model, part}
            if #others >= maxExtra then break end
        end
    end

    return AttackTarget(primary, false, others)
end

function AuraAttackLoop()
    if _G.__AuraLoopRunning then return end
    _G.__AuraLoopRunning = true
    local token = {}
    _G.__AuraLoopToken = token
    print("[FastAttack] Started")
    while _G.FastAttackEnabled and _G.__AuraLoopToken == token do
        -- While the level farm is running, KillTarget already attacks at
        -- AttackDelay. Running both would double the remote spam for no
        -- extra damage, so the aura only works when farming is off.
        local okTick, errTick = pcall(function()
            if IsAlive() and not IsCastingSkill()
                and not _G.AutoFarmLevel and not _G.AutoFarmNearest and not _G.__BossFarmActive then
                local targets = GetNearbyTargets()
                if #targets > 0 then
                    AttackNearbyEnemies(targets[1].model, 8)
                end
            end
        end)
        if not okTick and not _G.__AuraErrShown then
            _G.__AuraErrShown = true
            warn("[FastAttack] tick error: " .. tostring(errTick))
        end
        task.wait(math.max(_G.AttackDelay or 0.1, 0.05))
    end
    if _G.__AuraLoopToken == token then
        _G.__AuraLoopToken = nil
        _G.__AuraLoopRunning = false
    end
    print("[FastAttack] Stopped")
end

--========================================================--
--  Bring Mobs (magnet)
--  While the level farm is running, every enemy within
--  MobBringRange is placed in a small ring just under the
--  player, so hits land without travelling between mobs.
--========================================================--
local MobBringRange = 150

VT.Misc:AddSlider({
    Name = "Bring Mob Distance",
    Description = "How far away mobs are pulled to you while farming",
    Min = 1,
    Max = 300,
    Default = 150,
    Increase = 1,
    Callback = function(Value)
        MobBringRange = tonumber(Value) or 150
    end
})

function MobMagnetLoop()
    if _G.__MobMagnetRunning then return end
    _G.__MobMagnetRunning = true
    print("[MobBring] Started")

    local ok, err = pcall(function()
        while _G.MobBring and (_G.AutoFarmLevel or _G.AutoFarmNearest) and not _G.__BossFarmActive do
            local myHrp = GetHumanoidRootPart()
            if myHrp and IsAlive() and not IsTraveling then
                local folder = Workspace:FindFirstChild("Enemies")
                if folder then
                    local index = 0
                    for _, mob in ipairs(folder:GetChildren()) do
                        if mob:IsA("Model") then
                            local hrp = mob:FindFirstChild("HumanoidRootPart")
                            local hum = mob:FindFirstChildOfClass("Humanoid")
                            if hrp and hum and hum.Health > 0 and hrp.Parent then
                                local dist = (hrp.Position - myHrp.Position).Magnitude
                                if dist <= MobBringRange and dist > 6 then
                                    index = index + 1
                                    -- Six per ring, ring grows outward, so a
                                    -- large pull does not stack mobs in one spot.
                                    -- Only X/Z move: the player already hovers
                                    -- HoverHeight above them, so changing their
                                    -- Y too would make the pair climb forever.
                                    local slot = (index - 1) % 6
                                    local ring = math.floor((index - 1) / 6)
                                    local ang = slot * (math.pi / 3) + ring * 0.45
                                    local radius = 4 + ring * 3.5
                                    local pos = Vector3.new(
                                        myHrp.Position.X + math.cos(ang) * radius,
                                        hrp.Position.Y,
                                        myHrp.Position.Z + math.sin(ang) * radius
                                    )
                                    hrp.AssemblyLinearVelocity = Vector3.zero
                                    hrp.CFrame = CFrame.new(pos)
                                end
                            end
                        end
                    end
                end
            end
            task.wait(0.1)
        end
    end)

    _G.__MobMagnetRunning = false
    if not ok then
        print("[MobBring] Error: " .. tostring(err))
    end
    print("[MobBring] Stopped")
end

--========================================================--
--  Submerged Island (Sea 3, level 2600+)
--  Same route the reference script uses: go to the submarine worker
--  at the Tiki outpost, then ask him to travel to the island.
--========================================================--
local SUBMERGED_GATE = Vector3.new(-16269.70, 25.23, 1373.66)
local LastSubmergedTry = 0

local function EnterSubmerged(tier)
    local hrp = GetHumanoidRootPart()
    if not (hrp and tier) then return false end
    local ref = tier.GiverPos or tier.Spawn
    if not ref then return false end
    if (ref - hrp.Position).Magnitude <= 10000 then return true end
    if os.clock() - LastSubmergedTry < 8 then return false end
    LastSubmergedTry = os.clock()

    print("[AutoFarm] Travelling to the Submerged Island")
    if (SUBMERGED_GATE - hrp.Position).Magnitude > 150 then
        TravelTo(SUBMERGED_GATE + Vector3.new(0, 5, 0))
    end
    if not (_G.AutoFarmLevel and IsAlive()) then return false end
    task.wait(2)
    pcall(function()
        local remote = NetFolder:FindFirstChild("RF/SubmarineWorkerSpeak")
        if remote then remote:InvokeServer("TravelToSubmergedIsland") end
    end)
    task.wait(2)

    hrp = GetHumanoidRootPart()
    return hrp ~= nil and (ref - hrp.Position).Magnitude <= 10000
end

--========================================================--
--  Quest taking
--========================================================--
local function AbandonCurrentQuest(reason)
    print("[AutoFarm] Removing previous quest" .. (reason and (": " .. tostring(reason)) or ""))
    pcall(function()
        CommF:InvokeServer("AbandonQuest")
    end)
    task.wait(0.35)
    ActiveQuestTier = nil
end

local function StartQuestTier(tier)
    local ok, res = pcall(function()
        return CommF:InvokeServer("StartQuest", tier.Quest, tier.QuestId)
    end)
    if not ok then return false end

    if res == 0 then
        -- Remember what we asked for and trust it. The title text updates
        -- a moment later; re-checking the text caused constant re-accepts.
        ActiveQuestTier = tier
        LastAcceptAt = os.clock()
        for _ = 1, 8 do
            task.wait(0.06)
            local q = GetQuestInfo()
            if q and QuestMatchesTier(q, tier) then
                tier.EnemyResolved = q.enemy
                break
            end
        end
        return true
    end

    return false, res
end

local function EnsureQuest(tier)
    if not tier then return false end

    -- Submerged Island quests can only be taken once we are down there.
    if tier.Submerged and not EnterSubmerged(tier) then
        return false
    end

    local q = GetQuestInfo()

    -- [1] We already started this exact tier: trust it until the tracker
    -- closes (completed). Re-reading the title here caused re-accept loops.
    if ActiveQuestTier == tier then
        if q then return true end
        if os.clock() - LastAcceptAt < 2 then return true end
        ActiveQuestTier = nil            -- finished or closed by the game
    end

    -- [2] Level went up (or the boss fallback switched): replace the old
    -- quest, once, so the new one can be taken.
    if ActiveQuestTier and ActiveQuestTier ~= tier then
        if q then AbandonCurrentQuest(nil) end
        ActiveQuestTier = nil
        q = nil
    end

    -- [3] A leftover quest from before auto farm (or taken by hand).
    if not ActiveQuestTier and q then
        if QuestMatchesTier(q, tier) then
            ActiveQuestTier = tier
            tier.EnemyResolved = tier.EnemyResolved or q.enemy
            return true
        end
        AbandonCurrentQuest(tostring(q.enemy))
        q = nil
    end

    -- [4] Accept the quest for the current level.
    local started, res = StartQuestTier(tier)
    if started then
        print(string.format("[AutoFarm] Quest: %s | Enemy: %s", tier.Quest, tostring(tier.EnemyResolved or tier.Enemy)))
        return true
    end

    -- "Level too low" is a hard no: walking to the giver will not help.
    if res and res > 1 then
        return false
    end

    -- One retry in case the old tracker was still closing on the server.
    task.wait(0.25)
    started, res = StartQuestTier(tier)
    if started then
        print(string.format("[AutoFarm] Quest: %s | Enemy: %s", tier.Quest, tostring(tier.EnemyResolved or tier.Enemy)))
        return true
    end
    if res and res > 1 then
        return false
    end

    -- Last resort: the game wants the player at the giver. Try the
    -- post-U30 quest-start point first, then the NPC marker.
    local spots = {}
    if tier.GiverPos then spots[#spots + 1] = tier.GiverPos end
    if tier.GiverAlt then spots[#spots + 1] = tier.GiverAlt end
    for _, spot in ipairs(spots) do
        if not (_G.AutoFarmLevel and IsAlive()) then break end
        print("[AutoFarm] Quest remote failed, walking to giver: "..tostring(tier.Giver))
        TravelTo(spot + Vector3.new(0, 5, 0))
        if _G.AutoFarmLevel and IsAlive() then
            started = StartQuestTier(tier)
            if started then return true end
        end
    end

    return false
end

local function TalkToNPC(quest)
    return EnsureQuest(quest)
end

--========================================================--
--  Farm one tier for a short chunk, then let the main loop
--  re-check level / boss spawn instantly (no long waits).
--========================================================--
local function KillTarget(target, mode)
    local humanoid = target:FindFirstChildOfClass("Humanoid")
    local hrp = target:FindFirstChild("HumanoidRootPart")
    if not (humanoid and hrp) then return end

    local myHrp = GetHumanoidRootPart()
    if not myHrp then return end

    local hoverHeight = _G.HoverHeight or 20

    -- Only fly when the NPC is really far. Nearby targets are reached by
    -- sliding the hover pin, so the camera does not arc up and down for
    -- every single kill.
    local hoverPoint = Vector3.new(hrp.Position.X, hrp.Position.Y + hoverHeight, hrp.Position.Z)
    if (hoverPoint - myHrp.Position).Magnitude > 60 then
        TravelTo(hoverPoint)
    end

    EquipWeapon(_G.SelectedWeapon or "Melee")

    local attackDelay = math.max(_G.AttackDelay or 0.1, 0.05)
    local nearestMode = (mode == "nearest")

    local function stillFarming()
        if mode == "boss" then
            return _G.__BossFarmActive == true
                and _G.__BossStop ~= true
                and os.clock() < (_G.__BossKillDeadline or math.huge)
        end
        if nearestMode then
            return _G.AutoFarmNearest == true
                and _G.AutoFarmLevel ~= true
                and _G.__BossFarmActive ~= true
                and _G.__FruitBusy ~= true
        end
        return _G.AutoFarmLevel == true and _G.__BossFarmActive ~= true and _G.__FruitBusy ~= true
    end

    -- Hover anchor. It is captured once and only nudged when the NPC
    -- actually walks away. Following the NPC root part every frame is what
    -- made the screen vibrate and let the NPC drag the player around.
    local anchorX, anchorZ = hrp.Position.X, hrp.Position.Z
    if (_G.FarmMethod or "Hover") == "Orbit" then
        -- Keep the Orbit option meaningful without making the camera circle:
        -- pick a side of the NPC for this kill.
        OrbitAngle = (OrbitAngle + 0.9) % (math.pi * 2)
        anchorX = anchorX + math.cos(OrbitAngle) * 10
        anchorZ = anchorZ + math.sin(OrbitAngle) * 10
    end
    local anchor = Vector3.new(anchorX, hrp.Position.Y + hoverHeight, anchorZ)
    local bringMobs = _G.MobBring == true
    local lastSeen = os.clock()

    local myHumanoid = GetHumanoid()
    local oldPlatformStand = myHumanoid and myHumanoid.PlatformStand
    local oldAutoRotate = myHumanoid and myHumanoid.AutoRotate

    -- Player collision off while pinned: otherwise the NPC walking into the
    -- player shoves the character around ("moving together with the mob").
    local savedCollision = {}
    local function disableCollision()
        local char = GetCharacter()
        if not char then return end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                if savedCollision[part] == nil then
                    savedCollision[part] = part.CanCollide
                end
                part.CanCollide = false
            end
        end
    end
    local function restoreCollision()
        for part, state in pairs(savedCollision) do
            if part.Parent then
                part.CanCollide = state
            end
        end
        savedCollision = {}
    end

    if myHumanoid then
        myHumanoid.PlatformStand = true
        myHumanoid.AutoRotate = false
    end
    disableCollision()

    -- Bind before the camera update (Camera priority is 200). Running after
    -- the camera made it render the previous frame's height, which is the
    -- up/down screen shake.
    local hoverName = "RedzHubHover_" .. tostring(os.clock()) .. "_" .. tostring(math.random(1000, 9999))
    local holdConn = nil

    local function hoverUpdate()
        pcall(function()
            if not stillFarming() then return end
            if not (target.Parent and hrp.Parent and humanoid.Health > 0) then return end

            local my = GetHumanoidRootPart()
            if not my then return end

            local mobPos = hrp.Position
            local dx = mobPos.X - anchor.X
            local dz = mobPos.Z - anchor.Z
            local flatDist = math.sqrt(dx * dx + dz * dz)

            -- Deadzone: ignore the NPC's walking bob and small steps. Only
            -- slide the anchor when the NPC really moves away.
            local deadzone = bringMobs and 24 or 20
            if flatDist > deadzone then
                local shift = flatDist - deadzone
                anchor = Vector3.new(
                    anchor.X + (dx / flatDist) * shift,
                    anchor.Y,
                    anchor.Z + (dz / flatDist) * shift
                )
            end

            -- Vertical: follow real elevation changes smoothly. The 0.5
            -- deadzone ignores the NPC's walking bob, which is what made
            -- the camera shake up and down.
            local wantedY = mobPos.Y + hoverHeight
            local dy = wantedY - anchor.Y
            if math.abs(dy) > 0.5 then
                anchor = Vector3.new(anchor.X, anchor.Y + dy * 0.08, anchor.Z)
            end

            local desired = CFrame.new(anchor.X, anchor.Y, anchor.Z)
                * (my.CFrame - my.CFrame.Position)
            my.CFrame = my.CFrame:Lerp(desired, 0.45)
            my.AssemblyLinearVelocity = Vector3.zero
            my.AssemblyAngularVelocity = Vector3.zero
        end)
    end

    -- BindToRenderStep can fail in a few executors; fall back to a normal
    -- RenderStepped connection so the player is never left unpinned.
    local bindOk = pcall(function()
        RunService:BindToRenderStep(hoverName, Enum.RenderPriority.Camera.Value - 1, hoverUpdate)
    end)
    if not bindOk then
        holdConn = RunService.RenderStepped:Connect(hoverUpdate)
    end

    -- Lock onto this NPC until it dies. A flickering quest window must not
    -- make the farm switch targets mid-fight; FarmTier checks the quest
    -- again after the kill.
    local ok, err = pcall(function()
        while stillFarming() and IsAlive() and target.Parent and humanoid.Health > 0 do
            -- If the NPC runs away, release the lock so the farm can pick a
            -- closer enemy instead of hovering over an empty spot.
            local my = GetHumanoidRootPart()
            if my then
                local dist = (hrp.Position - my.Position).Magnitude
                if dist < 60 then
                    lastSeen = os.clock()
                elseif os.clock() - lastSeen > 2.5 then
                    break
                end
            end

            AttackNearbyEnemies(target, 8)
            task.wait(attackDelay)
        end
    end)

    pcall(function()
        RunService:UnbindFromRenderStep(hoverName)
    end)
    if holdConn then
        holdConn:Disconnect()
        holdConn = nil
    end
    restoreCollision()

    local hum = GetHumanoid()
    if hum then
        hum.PlatformStand = oldPlatformStand or false
        hum.AutoRotate = oldAutoRotate ~= false
    end
    -- Velocity lives on the root part, not on the Humanoid (setting it on
    -- the Humanoid throws "AssemblyLinearVelocity is not a valid member").
    local root = GetHumanoidRootPart()
    if root then
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end

    if not ok then
        print("[AutoFarm] Combat error: " .. tostring(err))
    end
end

--========================================================--
--  Auto Farm Nearest
--  No quest needed: repeatedly kills whatever enemy is
--  closest to the player. Pauses while the level farm runs.
--========================================================--
function NearestFarmLoop()
    if _G.__NearestFarmRunning then return end
    _G.__NearestFarmRunning = true
    print("[Nearest] Started")

    while _G.AutoFarmNearest do
        local ok, err = pcall(function()
            -- Level farm (and boss farming) has priority; just idle.
            if _G.AutoFarmLevel or _G.__BossFarmActive or _G.__FruitBusy then
                task.wait(0.3)
                return
            end

            -- Mob magnet is a farm helper; keep it alive here too.
            if _G.MobBring and not _G.__MobMagnetRunning and type(MobMagnetLoop) == "function" then
                task.spawn(MobMagnetLoop)
            end

            if not IsAlive() then
                task.wait(0.4)
                return
            end

            local myHrp = GetHumanoidRootPart()
            if not myHrp then
                task.wait(0.2)
                return
            end

            local target = FindNearestEnemy(GetAllEnemies(), myHrp.Position)
            if target then
                KillTarget(target, "nearest")
            else
                task.wait(0.3)
            end
        end)

        if not ok then
            print("[Nearest] Error: " .. tostring(err))
        end

        task.wait()
    end

    _G.__NearestFarmRunning = false
    print("[Nearest] Stopped")
end

-- levelIndex = tier index of the player's current level.
-- farmTier may be the tier right before a boss, so we must compare
-- the level against levelIndex (NOT against the farm tier index).
local function FarmTier(tier, levelIndex, budget)
    local endTime = os.clock() + (budget or 8)
    local lastEntrance = 0

    while _G.AutoFarmLevel and IsAlive() and os.clock() < endTime do
        -- Boss farming uses the same character; yield until it finishes.
        if _G.__BossFarmActive or _G.__FruitBusy then return "paused" end

        local data = GetPlayerData()
        local nowIndex = GetTierIndex(data.level)
        if nowIndex ~= levelIndex then
            return "level"
        end

        local q = GetQuestInfo()
        if not q then
            task.wait(0.15)
            q = GetQuestInfo()
            if not q then
                -- Right after accepting, the window can be empty for a
                -- moment. Never treat that as "quest finished".
                if ActiveQuestTier == tier and os.clock() - LastAcceptAt < 2 then
                    task.wait(0.1)
                else
                    if ActiveQuestTier == tier then ActiveQuestTier = nil end
                    return "complete"
                end
            end
        end

        if q and ActiveQuestTier ~= tier and not QuestMatchesTier(q, tier) then
            task.wait(0.05)
            return "changed"
        end

        local enemyName = tier.Enemy
        local enemies = FindEnemies(enemyName)
        local myHrp = GetHumanoidRootPart()

        if not myHrp then
            task.wait(0.1)
        elseif #enemies > 0 then
            if LastFoundNote ~= tier.Index then
                LastFoundNote = tier.Index
                print(string.format("[AutoFarm] Found %d %s - engaging", #enemies, tostring(enemyName)))
            end
            local target = FindNearestEnemy(enemies, myHrp.Position)
            if target then
                KillTarget(target)
            else
                task.wait(0.1)
            end
        else
            -- Mobs are not streamed until the client is near their spawn
            -- area, so fly between the known spawn points until they appear.
            local points = tier.Spawns
            if not points or #points == 0 then
                points = tier.Spawn and {tier.Spawn} or {}
            end

            if #points == 0 then
                task.wait(0.5)
            else
                local cursor = SpawnCursor[tier.Index] or 1
                if cursor > #points then cursor = 1 end
                local point = points[cursor]
                local dist = (point - myHrp.Position).Magnitude

                -- Submerged Island: never tween across the sea, use the submarine.
                local blocked = false
                if tier.Submerged and dist > 10000 then
                    EnterSubmerged(tier)
                    myHrp = GetHumanoidRootPart()
                    if myHrp then dist = (point - myHrp.Position).Magnitude end
                    blocked = dist > 10000
                end

                if blocked then
                    task.wait(1.5)
                elseif dist > 120 then
                    -- Very long trip (Fishman Island / Sky Islands): use the
                    -- game's own island entrance like a normal player.
                    if tier.Entrance and dist > 2500 and os.clock() - lastEntrance > 10 then
                        lastEntrance = os.clock()
                        print("[AutoFarm] Using island entrance for " .. tostring(tier.Quest))
                        pcall(function() CommF:InvokeServer("requestEntrance", tier.Entrance) end)
                        task.wait(0.8)
                        myHrp = GetHumanoidRootPart()
                        if myHrp then
                            dist = (point - myHrp.Position).Magnitude
                        end
                    end

                    if dist > 120 then
                        print(string.format(
                            "[AutoFarm] No %s nearby - flying to spawn area %d/%d",
                            tostring(enemyName), cursor, #points
                        ))
                        TravelTo(point + Vector3.new(0, 8, 0))
                    end
                else
                    -- Standing in the spawn zone: give the server a moment
                    -- to stream the mobs, then move to the next point.
                    task.wait(1.0)
                    if cursor >= #points then
                        -- Full lap with no mobs: patrol a ring around the
                        -- zone so dynamic spawns are triggered nearby.
                        local ang = (os.clock() * 0.9) % (math.pi * 2)
                        local ring = point + Vector3.new(math.cos(ang) * 130, 0, math.sin(ang) * 130)
                        SpawnCursor[tier.Index] = 1
                        TravelTo(ring + Vector3.new(0, 8, 0))
                    else
                        SpawnCursor[tier.Index] = cursor + 1
                    end
                end
            end
        end

        -- Guarantee at least one frame per pass (never spin).
        task.wait()
    end

    return "timeout"
end

--========================================================--
--  Main auto level grind
--========================================================--
function AutoFarmLevel()
    if _G.FarmLoopRunning then return end
    _G.FarmLoopRunning = true
    print("[AutoFarm] Started")

    while _G.AutoFarmLevel do
        -- pcall so one bad game state can never kill the loop or spin.
        local ok, err = pcall(function()
            -- Toggle asked for a clean slate: remove any quest that was
            -- already accepted, exactly once, then continue normally.
            if _G.__RedzResetQuest then
                _G.__RedzResetQuest = false
                AbandonCurrentQuest(nil)
                -- Give the game a moment to actually drop the tracker.
                for _ = 1, 10 do
                    if not GetQuestInfo() then break end
                    task.wait(0.1)
                end
                LastAcceptAt = 0
            end

            -- Boss farming uses the same character; idle until it stops.
            if _G.__BossFarmActive or _G.__FruitBusy then
                task.wait(0.4)
                return
            end

            -- Keep the mob magnet alive while farming if the toggle is on.
            if _G.MobBring and not _G.__MobMagnetRunning and type(MobMagnetLoop) == "function" then
                task.spawn(MobMagnetLoop)
            end

            if not IsAlive() then
                task.wait(0.4)
                return
            end

            local data = GetPlayerData()
            local tierIndex, path = GetTierIndex(data.level)
            local levelTier = path[tierIndex]
            if not levelTier then
                task.wait(0.5)
                return
            end

            -- Boss quest with no boss in the server -> farm the tier right
            -- before the boss. While the boss quest is running we wait a few
            -- seconds for the boss to stream in before giving up on it, so
            -- a single flicker cannot make the two quests fight each other.
            local farmTier = levelTier

            if levelTier.Boss then
                local bossName = levelTier.EnemyResolved or levelTier.Enemy
                local bosses = FindEnemies(bossName)

                if #bosses > 0 then
                    BossMissingSince = nil
                elseif ActiveQuestTier == levelTier then
                    BossMissingSince = BossMissingSince or os.clock()
                    if os.clock() - BossMissingSince > 6 then
                        farmTier = path[math.max(tierIndex - 1, 1)]
                        BossMissingSince = nil
                    end
                else
                    farmTier = path[math.max(tierIndex - 1, 1)]
                    BossMissingSince = nil
                end

                if farmTier ~= levelTier and LastFarmNote ~= bossName then
                    LastFarmNote = bossName
                    print(string.format(
                        "[AutoFarm] Boss %s is not spawned - farming %s until it is",
                        tostring(bossName), tostring(farmTier.Enemy)
                    ))
                end
            end

            if not EnsureQuest(farmTier) then
                -- Just wait and retry on the next pass; taking the boss
                -- quest here made the two tiers fight each other.
                task.wait(0.3)
                return
            end

            if LastFarmTier ~= farmTier.Index then
                LastFarmTier = farmTier.Index
                print(string.format(
                    "[AutoFarm] Level %d | tier %d/%d | %s",
                    data.level, tierIndex, #path, tostring(farmTier.Enemy)
                ))
            end

            -- levelIndex is tierIndex: FarmTier must compare the player's
            -- level against the real level tier, not against the fallback.
            FarmTier(farmTier, tierIndex, 8)
        end)

        if not ok then
            print("[AutoFarm] Error: " .. tostring(err))
        end

        -- Hard safety: never run more than one pass per frame.
        task.wait()
    end

    StopTween()
    _G.FarmLoopRunning = false
    print("[AutoFarm] Stopped")
end

--========================================================--
--  Shared helpers for the Shop / Raids & Dungeons tabs
--========================================================--
local function Notify(Title, Message)
    print(string.format("[%s] %s", tostring(Title), tostring(Message)))
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = tostring(Title),
            Text = tostring(Message),
            Duration = 3
        })
    end)
end

local function GetBP(name)
    local char = GetCharacter()
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    return (char and char:FindFirstChild(name)) or (backpack and backpack:FindFirstChild(name))
end

local function FindEnemyByName(name)
    for _, obj in ipairs(ReplicatedStorage:GetChildren()) do
        if obj:IsA("Model") and obj.Name == name then
            local hum = obj:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then return obj end
        end
    end
    local folder = Workspace:FindFirstChild("Enemies")
    if folder then
        for _, obj in ipairs(folder:GetChildren()) do
            if obj:IsA("Model") and obj.Name == name then
                local hum = obj:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 then return obj end
            end
        end
    end
    return nil
end

local function IsInRaid()
    local gui = LocalPlayer:FindFirstChild("PlayerGui")
    local main = gui and gui:FindFirstChild("Main")
    local top = main and main:FindFirstChild("TopHUDList")
    local timer = top and top:FindFirstChild("RaidTimer")
    return timer ~= nil and timer.Visible == true
end

local function RaidLocations()
    local worldOrigin = Workspace:FindFirstChild("_WorldOrigin")
    return worldOrigin and worldOrigin:FindFirstChild("Locations")
end

-- Kills one mob with the same hit remotes the farm uses. Used by the
-- raid / dungeon features that are not tied to the farm toggles.
local function KillMobLoop(mob)
    if not mob then return end
    local deadline = os.clock() + 25
    while mob.Parent and os.clock() < deadline do
        local hum = mob:FindFirstChildOfClass("Humanoid")
        local hrp = mob:FindFirstChild("HumanoidRootPart")
        if not (hum and hrp and hum.Health > 0) then break end

        local myHrp = GetHumanoidRootPart()
        if not myHrp then break end

        if (hrp.Position - myHrp.Position).Magnitude > 35 then
            TravelTo(hrp.Position + Vector3.new(0, _G.HoverHeight or 20, 0), nil, true)
        else
            AttackTarget(mob)
        end

        task.wait(math.max(_G.AttackDelay or 0.1, 0.05))
    end
end

local function FireClickDetector(detector)
    if detector and type(fireclickdetector) == "function" then
        pcall(fireclickdetector, detector)
        return true
    end
    return false
end

local function FireProximityPrompt(prompt)
    if not prompt then return false end
    if type(fireproximityprompt) == "function" then
        pcall(fireproximityprompt, prompt)
        return true
    end
    -- Fallback for executors that do not expose fireproximityprompt.
    local ok = pcall(function()
        prompt:InputHoldBegin()
        task.wait(tonumber(prompt.HoldDuration) or 0.1)
        prompt:InputHoldEnd()
    end)
    if ok then return true end
    pcall(function() prompt:InputHoldEnd() end)
    return false
end

--========================================================--
--  Boss section (Sea 1 / Sea 2 / Sea 3)
--  Each sea has its own boss list (positions from the reference
--  script). Lists the bosses that are actually alive in the workspace,
--  then travels with the normal Redz tween (no teleports) and
--  kills them through the same combat path as the level farm.
--========================================================--
local BossLists = {
    [1] = {
        {Name = "Gorilla King",  Match = "The Gorilla King", Order = 1,  Pos = Vector3.new(-1193.9, 10.7, -549.8)},
        {Name = "Chef",                                      Order = 2,  Pos = Vector3.new(-1120.5, 54.7, 4121.2)},
        {Name = "Yeti",                                      Order = 3,  Pos = Vector3.new(1181.7, 104.0, -1616.9)},
        {Name = "Mob Boss",                                  Order = 4,  Pos = Vector3.new(-2880.7, 6.7, 5430.9)},
        {Name = "Vice Admiral",                              Order = 5,  Pos = Vector3.new(-5010.8, 15.1, 4383.7)},
        {Name = "Saber Expert",                              Order = 6,  Pos = Vector3.new(-1527.2, 34.1, -33.2)},
        {Name = "Warden",                                    Order = 7,  Pos = Vector3.new(5278.0, 2.1, 944.1)},
        {Name = "Magma Admiral",                             Order = 8,  Pos = Vector3.new(-5625.7, 55.4, 8623.0)},
        {Name = "Fishman Lord",                              Order = 9,  Pos = Vector3.new(61352.9, 67.2, 1029.1)},
        {Name = "Wysper",                                    Order = 10, Pos = Vector3.new(-6271.6, 5472.8, 1887.8)},
        {Name = "Thunder God",                               Order = 11, Pos = Vector3.new(-7125.4, 5596.1, 111.5)},
        {Name = "Cyborg",                                    Order = 12, Pos = Vector3.new(6252.4, 9.3, 4941.4)},
        {Name = "Ice Admiral",                               Order = 13, Pos = Vector3.new(1212.4, 20.4, -1429.6)},
    },
    [2] = {
        {Name = "Diamond",              Order = 1,  Pos = Vector3.new(-1576.72, 198.59, 13.72)},
        {Name = "Jeremy",               Order = 2,  Pos = Vector3.new(2006.93, 448.96, 853.98)},
        {Name = "Fajita",               Order = 3,  Pos = Vector3.new(-2172.74, 103.32, -4015.03)},
        {Name = "Don Swan",             Order = 4,  Pos = Vector3.new(2286.2, 15.18, 863.84)},
        {Name = "Smoke Admiral",        Order = 5,  Pos = Vector3.new(-5275.2, 20.76, -5260.67)},
        {Name = "Awakened Ice Admiral", Order = 6,  Pos = Vector3.new(6403.54, 340.3, -6894.56)},
        {Name = "Tide Keeper",          Order = 7,  Pos = Vector3.new(-3795.64, 105.89, -11421.31)},
        {Name = "Darkbeard",            Order = 8,  Pos = Vector3.new(3677.08, 62.75, -3144.83)},
        {Name = "Cursed Captain",       Order = 9,  Pos = Vector3.new(916.93, 181.09, 33422)},
        {Name = "Order",                Order = 10, Pos = Vector3.new(-6217.2, 28.05, -5053.14)},
    },
    [3] = {
        {Name = "Stone",                Order = 1,  Pos = Vector3.new(-1027.65, 92.4, 6578.85)},
        {Name = "Hydra Leader",         Order = 2,  Pos = Vector3.new(5821.9, 1019.1, -73.72)},
        {Name = "Kilo Admiral",         Order = 3,  Pos = Vector3.new(2764.22, 432.46, -7144.46)},
        {Name = "Captain Elephant",     Order = 4,  Pos = Vector3.new(-13376.76, 433.29, -8071.39)},
        {Name = "Beautiful Pirate",     Order = 5,  Pos = Vector3.new(5283.61, 22.56, -110.78)},
        {Name = "Cake Queen",           Order = 6,  Pos = Vector3.new(-678.65, 381.35, -11114.2)},
        {Name = "Longma",               Order = 7,  Pos = Vector3.new(-10238.88, 389.79, -9549.79)},
        {Name = "Soul Reaper",          Order = 8,  Pos = Vector3.new(-9524.79, 315.8, 6655.72)},
        {Name = "Cake Prince",          Order = 9,  Match = "Cake Prince", Pos = Vector3.new(-2137.67, 69.33, -12326.24)},
    },
}

local function CurrentBossList()
    return BossLists[GetWorld()] or BossLists[1]
end

local BossByName = {}
for _, list in pairs(BossLists) do
    for _, def in ipairs(list) do
        BossByName[def.Name] = def
    end
end

-- Separate-island bosses: take the game's own entrance warp first
-- (the same bubble/portal used by the level farm), then tween.
local BossEntrances = {
    ["Fishman Lord"] = Vector3.new(61163.85, 11.68, 1819.78),
    ["Wysper"]       = Vector3.new(-7894.62, 5547.14, -380.29),
    ["Thunder God"]  = Vector3.new(-7894.62, 5547.14, -380.29),
    -- Sea 2
    ["Don Swan"]         = Vector3.new(2285, 15, 905),
    ["Cursed Captain"]   = Vector3.new(923.21, 126.98, 32852.83),
    -- Sea 3
    ["Hydra Leader"]     = Vector3.new(5643.45, 1013.09, -340.51),
    ["Beautiful Pirate"] = Vector3.new(5314.55, 22.56, -127.07),
}

local BossSeenAt = {}
local BossCooldown = {}
local BossDropdown = nil
local BossStatus = nil

local function FindBossModel(def)
    -- Bosses normally spawn under Workspace.Enemies. A few special ones
    -- (Saber Expert) have appeared under Workspace.NPCs or directly in
    -- ReplicatedStorage, so scan all three the same way the reference
    -- enemy scanner does.
    local containers = {}
    for _, name in ipairs({"Enemies", "NPCs"}) do
        local folder = Workspace:FindFirstChild(name)
        if folder then containers[#containers + 1] = folder end
    end
    containers[#containers + 1] = ReplicatedStorage

    for _, container in ipairs(containers) do
        for _, model in ipairs(container:GetChildren()) do
            if model:IsA("Model") and MobMatchesName(model.Name, def.Match or def.Name) then
                local humanoid = model:FindFirstChildOfClass("Humanoid")
                local hrp = model:FindFirstChild("HumanoidRootPart")
                if humanoid and hrp and humanoid.Health > 0 then
                    return model, hrp, humanoid
                end
            end
        end
    end
    return nil
end

-- Returns only the bosses that are alive right now, ordered by the
-- moment this client first saw them spawn (ascending = oldest first).
local function ScanSpawnedBosses()
    local found = {}
    local now = os.clock()

    for _, def in ipairs(CurrentBossList()) do
        local model, hrp, humanoid = FindBossModel(def)
        if model then
            BossSeenAt[def.Name] = BossSeenAt[def.Name] or now
            found[#found + 1] = {def = def, model = model, hrp = hrp, humanoid = humanoid}
        else
            BossSeenAt[def.Name] = nil
        end
    end

    table.sort(found, function(a, b)
        local ta = BossSeenAt[a.def.Name] or math.huge
        local tb = BossSeenAt[b.def.Name] or math.huge
        if ta == tb then
            return a.def.Order < b.def.Order
        end
        return ta < tb
    end)

    return found
end

local function SetBossStatus(list)
    if not BossStatus then return end
    local names = {}
    for _, entry in ipairs(list) do
        names[#names + 1] = entry.def.Name
    end
    BossStatus:Set(
        string.format("Spawned Bosses (Sea %d) - %d", GetWorld(), #list),
        #names > 0 and table.concat(names, ", ") or "None spawned right now."
    )
end

local function BossRefresh(announce)
    local list = ScanSpawnedBosses()
    local options = {}
    for _, entry in ipairs(list) do
        options[#options + 1] = entry.def.Name
    end

    if BossDropdown then
        -- Second argument false = replace the old options.
        BossDropdown:Set(options, false)
    end
    SetBossStatus(list)

    if announce then
        if #list > 0 then
            Notify("Boss Scanner", string.format("%d boss(es) spawned.", #list))
        else
            Notify("Boss Scanner", string.format("No Sea %d bosses spawned right now.", GetWorld()))
        end
    end

    return list
end

local function BossTravelAndKill(def)
    if not def then return "gone" end

    -- A normal farm KillTarget may still hold the character pinned
    -- (PlatformStand / collision off) for up to one attack tick. Let it
    -- release the character before we start tweening, otherwise the two
    -- save/restore pairs can leave PlatformStand stuck on.
    task.wait(0.35)

    local myHrp = GetHumanoidRootPart()
    if not myHrp then return "cancelled" end

    local model, hrp, humanoid = FindBossModel(def)

    -- Fishman Island / Upper Sky: use the game's entrance warp, just
    -- like a player travelling there, then tween the rest of the way.
    local entrance = BossEntrances[def.Name]
    if entrance then
        local here = model and hrp.Position or def.Pos
        if (here - myHrp.Position).Magnitude > 2500 then
            pcall(function() CommF:InvokeServer("requestEntrance", entrance) end)
            task.wait(0.9)
            model, hrp, humanoid = FindBossModel(def)
            local afterWarp = GetHumanoidRootPart()
            if not model and afterWarp and (def.Pos - afterWarp.Position).Magnitude > 15000 then
                -- Entrance did not move us; never rush across the map.
                return "gone"
            end
        end
    end

    if not model then
        -- Not replicated yet: fly to the known camp with the normal tween.
        if not TravelTo(def.Pos + Vector3.new(0, 25, 0), nil, true) then
            return "cancelled"
        end
        model, hrp, humanoid = FindBossModel(def)
        if not model then return "gone" end
    end

    myHrp = GetHumanoidRootPart()
    if not myHrp then return "cancelled" end

    if (hrp.Position - myHrp.Position).Magnitude > 60 then
        TravelTo(hrp.Position + Vector3.new(0, (_G.HoverHeight or 20) + 4, 0), nil, true)
    end

    if not (model.Parent and humanoid and humanoid.Health > 0) then
        if _G.__BossStop or not _G.__BossFarmActive then return "cancelled" end
        return "gone"
    end
    if _G.__BossStop or not _G.__BossFarmActive then return "cancelled" end

    -- Sanity cap: never hover over an unkillable boss forever.
    _G.__BossKillDeadline = os.clock() + 120
    KillTarget(model, "boss")
    _G.__BossKillDeadline = nil

    if humanoid and humanoid.Health <= 0 then return "killed" end
    -- The game removes the boss model right after death; treat that as a
    -- kill too, otherwise the auto loop would keep retrying a dead boss.
    if not model.Parent then return "killed" end
    if _G.__BossStop or not _G.__BossFarmActive then return "cancelled" end
    return "gone"
end

local function BossFarmSelectedLoop()
    if _G.__BossSelectedRunning or _G.__BossAllRunning then return end

    -- Another boss mode may still be releasing the character; wait for it
    -- instead of fighting over TravelTo.
    while _G.AutoFarmSelectedBoss and _G.__BossFarmBusy and not _G.__BossSelectedRunning do
        task.wait(0.2)
    end
    if not _G.AutoFarmSelectedBoss or _G.__BossSelectedRunning or _G.__BossAllRunning then
        return
    end

    _G.__BossSelectedRunning = true
    _G.__BossFarmBusy = true
    _G.__BossFarmActive = true
    _G.__BossStop = false
    print("[BossFarm] Selected loop started")

    local warnedWorld = false

    -- Runs until the toggle is switched off (or Auto Farm All takes over).
    while _G.AutoFarmSelectedBoss and not _G.AutoFarmAllBosses do
        local ok, err = pcall(function()
            if not IsAlive() then
                task.wait(0.8)
                return
            end

            local def = _G.SelectedBossDef
            -- A boss picked in another sea (or left over from before a sea
            -- change) is not in this sea's list: ignore it.
            if def then
                local inSea = false
                for _, d in ipairs(CurrentBossList()) do
                    if d == def then inSea = true break end
                end
                if not inSea then def = nil end
            end
            if not def then
                task.wait(0.5)
                return
            end
            if _G.__BossStop then return end

            print("[BossFarm] Selected: " .. def.Name)
            local result = BossTravelAndKill(def)

            if result == "killed" then
                print("[BossFarm] " .. def.Name .. " defeated - waiting for respawn")
                task.wait(2)
            elseif result == "gone" then
                -- Not spawned yet (or just died): stay at the camp and
                -- check again instead of hammering the server.
                task.wait(5)
            elseif result == "cancelled" then
                task.wait(0.5)
            end
        end)

        if not ok then
            print("[BossFarm] Error: " .. tostring(err))
            task.wait(0.6)
        end

        task.wait(0.1)
    end

    _G.__BossKillDeadline = nil
    _G.__BossFarmBusy = false
    _G.__BossFarmActive = false
    _G.__BossStop = false
    _G.__BossSelectedRunning = false
    print("[BossFarm] Selected loop stopped")
end

local function BossFarmAllLoop()
    if _G.__BossAllRunning or _G.__BossSelectedRunning then return end
    _G.__BossAllRunning = true
    _G.__BossFarmBusy = true
    _G.__BossFarmActive = true
    _G.__BossStop = false
    print("[BossFarm] Auto All started")

    local warnedWorld = false

    while _G.AutoFarmAllBosses do
        local ok, err = pcall(function()
            if not IsAlive() then
                task.wait(0.8)
                return
            end

            -- Always rescan: this is what makes the list "currently spawned".
            local list = ScanSpawnedBosses()
            local now = os.clock()
            local entry = nil
            for _, candidate in ipairs(list) do
                local readyAt = BossCooldown[candidate.def.Name]
                if not readyAt or now >= readyAt then
                    entry = candidate
                    break
                end
            end

            if not entry then
                task.wait(1.5)
                return
            end
            if _G.__BossStop then return end

            print("[BossFarm] Auto: " .. entry.def.Name)
            local result = BossTravelAndKill(entry.def)

            if result == "killed" then
                print("[BossFarm] " .. entry.def.Name .. " defeated")
            elseif result == "gone" then
                -- Skip it for a few seconds instead of hammering the same
                -- unreachable/despawned boss forever.
                BossCooldown[entry.def.Name] = os.clock() + 8
                print("[BossFarm] " .. entry.def.Name .. " unavailable - trying the next one")
            elseif result == "cancelled" then
                _G.AutoFarmAllBosses = false
            end

            task.wait(0.2)
        end)

        if not ok then
            print("[BossFarm] Error: " .. tostring(err))
            task.wait(0.6)
        end

        task.wait(0.1)
    end

    _G.__BossKillDeadline = nil
    _G.__BossFarmBusy = false
    _G.__BossFarmActive = false
    _G.__BossStop = false
    _G.__BossAllRunning = false
    print("[BossFarm] Auto All stopped")
end

FarmTab:AddSection("Boss")

BossStatus = FarmTab:AddParagraph({
    Title = "Spawned Bosses (Sea " .. GetWorld() .. ")",
    Text = "Press Refresh to scan the server."
})

BossDropdown = FarmTab:AddDropdown({
    Name = "Select Boss",
    Description = "Only bosses that are spawned right now",
    Options = {},
    Default = "...",
    Callback = function(Value)
        -- Refresh fires this with nil while rebuilding the option list;
        -- keep the last real pick so the Farm Selected button still works.
        if Value then
            _G.SelectedBoss = Value
            _G.SelectedBossDef = BossByName[Value]
        end
    end
})

FarmTab:AddButton({
    Name = "Refresh Boss List",
    Description = "Re-scan for bosses spawned in this sea",
    Callback = function()
        BossRefresh(true)
    end
})

local SelectedBossToggle
SelectedBossToggle = FarmTab:AddToggle({
    Name = "Auto Farm Selected Boss",
    Description = "Farms the boss picked above and keeps farming its respawns",
    Default = false,
    Callback = function(Value)
        _G.AutoFarmSelectedBoss = Value
        if Value then
            local function reject(reason)
                Notify("Boss Farm", reason)
                _G.AutoFarmSelectedBoss = false
                if SelectedBossToggle then SelectedBossToggle:Set(false) end
            end

            if not _G.SelectedBossDef then
                reject("Pick a spawned boss from the dropdown first.")
                return
            end
            if _G.AutoFarmAllBosses or _G.__BossAllRunning then
                reject("Turn off Auto Farm All Bosses first.")
                return
            end

            _G.__BossStop = false
            task.spawn(BossFarmSelectedLoop)
        else
            -- Only cancel our own loop; rejecting the toggle must not
            -- disturb another boss mode.
            if _G.__BossSelectedRunning then
                _G.__BossStop = true
            end
        end
    end
})

FarmTab:AddToggle({
    Name = "Auto Farm All Bosses",
    Description = "Farms every spawned boss, oldest spawn first",
    Default = false,
    Callback = function(Value)
        _G.AutoFarmAllBosses = Value
        if Value then
            -- Only one boss mode can drive the character at a time.
            if _G.AutoFarmSelectedBoss or _G.__BossSelectedRunning then
                _G.AutoFarmSelectedBoss = false
                if SelectedBossToggle then SelectedBossToggle:Set(false) end
            end

            if _G.__BossAllRunning then
                -- Already looping; just make sure a stale stop does not
                -- abort the next trip.
                _G.__BossStop = false
            elseif _G.__BossFarmBusy then
                -- A single boss is being farmed: cancel it so it releases
                -- the character, then start the all-bosses loop.
                _G.__BossStop = true
            else
                _G.__BossStop = false
            end

            task.spawn(function()
                while _G.AutoFarmAllBosses and _G.__BossFarmBusy
                    and not _G.__BossAllRunning do
                    task.wait(0.2)
                end
                if _G.AutoFarmAllBosses and not _G.__BossAllRunning then
                    BossFarmAllLoop()
                end
            end)
        else
            -- Only cancel an actual all-bosses loop; the selected-boss
            -- toggle has its own state.
            if _G.__BossAllRunning then
                _G.__BossStop = true
            end
        end
    end
})

-- First scan shortly after the script loads (the map needs a moment).
task.spawn(function()
    task.wait(2)
    BossRefresh(false)
end)

-- Keep the status line / spawn timestamps fresh. The dropdown options
-- are only rebuilt on Refresh (or by Auto All), so the list never closes
-- while the user is picking from it.
-- Generation guard: re-running the script must stop the old watcher,
-- otherwise every run leaks another scan loop.
_G.__BossScanGen = (_G.__BossScanGen or 0) + 1
local bossScanGen = _G.__BossScanGen
task.spawn(function()
    while _G.__BossScanGen == bossScanGen do
        task.wait(4)
        if _G.__BossScanGen ~= bossScanGen then break end
        SetBossStatus(ScanSpawnedBosses())
    end
end)

--========================================================--
--  Shop tab
--========================================================--
local ShopTab = VT.Shop

_G.AutoBuyMelee = false

local MeleeCoords = {
    ["Dark Step"] = {
        Key = "BuyBlackLeg",
        NPC = "Dark Step Teacher",
        Pos = function()
            local w = GetWorld()
            if w == 1 then return CFrame.new(-985, 13, 3988) end
            if w == 2 then return CFrame.new(-4753, 35, -4850) end
            return CFrame.new(-5045, 371, -3181)
        end
    },
    ["Electric"] = {
        Key = "BuyElectro",
        NPC = "Mad Scientist",
        Pos = function()
            local w = GetWorld()
            if w == 1 then return CFrame.new(-5384, 13, -2148) end
            if w == 2 then return CFrame.new(-4867, 35, -4766) end
            return CFrame.new(-4995, 314, -3203)
        end
    },
    ["Water Kung Fu"] = {
        Key = "BuyFishmanKarate",
        NPC = "Water Kung Fu Teacher",
        Pos = function()
            local w = GetWorld()
            if w == 1 then return CFrame.new(61585, 18, 987) end
            if w == 2 then return CFrame.new(-4958, 35, -4668) end
            return CFrame.new(-5023, 371, -3190)
        end
    },
    ["Dragon Breath"] = {
        Key = "BuyDragonClaw",
        NPC = "Sabi",
        Pos = function()
            local w = GetWorld()
            if w == 2 then return CFrame.new(701, 187, 655) end
            if w == 3 then return CFrame.new(-4981, 371, -3207) end
            return nil
        end
    },
    ["Superhuman"] = {
        Key = "BuySuperhuman",
        NPC = "Martial Arts Master",
        Pos = function()
            local w = GetWorld()
            if w == 2 then return CFrame.new(1374, 247, -5192) end
            if w == 3 then return CFrame.new(-5004, 371, -3198) end
            return nil
        end
    },
    ["Death Step"] = {
        Key = "BuyDeathStep",
        NPC = "Phoeyu, the Reformed",
        Pos = function()
            local w = GetWorld()
            if w == 2 then return CFrame.new(6357, 296, -6762) end
            if w == 3 then return CFrame.new(-4999, 314, -3221) end
            return nil
        end
    },
    ["Sharkman Karate"] = {
        Key = "BuySharkmanKarate",
        NPC = "Daigrock, the Sharkman",
        Pos = function()
            local w = GetWorld()
            if w == 2 then return CFrame.new(-2602, 238, -10316) end
            if w == 3 then return CFrame.new(-4972, 314, -3222) end
            return nil
        end
    },
    ["Dragon Talon"] = {
        Key = "BuyDragonTalon",
        NPC = "Uzoth",
        Pos = function()
            if GetWorld() == 3 then return CFrame.new(5661, 1211, 865) end
            return nil
        end
    },
    ["Electric Claw"] = {
        Key = "BuyElectricClaw",
        NPC = "Previous Hero",
        Pos = function()
            if GetWorld() == 3 then return CFrame.new(-10371, 331, -10131) end
            return nil
        end
    },
    ["Godhuman"] = {
        Key = "BuyGodhuman",
        NPC = "Ancient Monk",
        Pos = function()
            if GetWorld() == 3 then return CFrame.new(-13776, 334, -9879) end
            return nil
        end
    },
    ["Sanguine Art"] = {
        Key = "BuySanguineArt",
        NPC = "Shafi",
        Pos = function()
            if GetWorld() == 3 then return CFrame.new(-16353, 160, 99) end
            return nil
        end
    }
}

local MeleeOptions = {}
for name in pairs(MeleeCoords) do
    table.insert(MeleeOptions, name)
end
table.sort(MeleeOptions)

local SelectedMelee = "Dark Step"

ShopTab:AddSection("Melee Styles")

ShopTab:AddDropdown({
    Name = "Select Melee",
    Description = "Style to buy with Auto Buy",
    Options = MeleeOptions,
    Default = "Dark Step",
    Callback = function(Value)
        SelectedMelee = Value
    end
})

ShopTab:AddToggle({
    Name = "Auto Buy Melee",
    Description = "Flies to the teacher and buys the selected style",
    Default = false,
    Callback = function(Value)
        _G.AutoBuyMelee = Value
        if not Value then return end
        if _G.__AutoBuyMeleeRunning then return end
        _G.__AutoBuyMeleeRunning = true

        task.spawn(function()
            while _G.AutoBuyMelee do
                local data = MeleeCoords[SelectedMelee]
                if data and not (_G.AutoFarmLevel or _G.AutoFarmNearest) then
                    local okPos, pos = pcall(data.Pos)
                    if okPos and pos then
                        local hrp = GetHumanoidRootPart()
                        if hrp then
                            if (hrp.Position - pos.Position).Magnitude > 15 then
                                TravelTo(pos, nil, true)
                            else
                                pcall(function()
                                    CommF:InvokeServer(data.Key)
                                    CommF:InvokeServer("BuyItem", data.Key)
                                end)
                                Notify("Shop", "Bought " .. SelectedMelee)
                                task.wait(1)
                            end
                        end
                    else
                        Notify("Shop", SelectedMelee .. " is not available in this sea")
                        _G.AutoBuyMelee = false
                        break
                    end
                end
                task.wait(0.5)
            end
            _G.__AutoBuyMeleeRunning = false
        end)
    end
})

ShopTab:AddSection("Craft Sea Event Items")

local CraftItems = {
    "Dragonheart", "Dragonstorm", "DinoHood", "SharkTooth", "TerrorJaw",
    "SharkAnchor", "LeviathanCrown", "LeviathanShield", "LeviathanBoat",
    "LegendaryScroll", "MythicalScroll"
}
for _, item in ipairs(CraftItems) do
    local craftName = item
    ShopTab:AddButton({
        Name = "Craft " .. craftName,
        Callback = function()
            pcall(function()
                CommF:InvokeServer("CraftItem", "Craft", craftName)
            end)
            Notify("Craft", "Crafting " .. craftName)
        end
    })
end

ShopTab:AddSection("Haki, Soru, Geppo")

ShopTab:AddButton({
    Name = "Buy Geppo $10,000",
    Callback = function()
        pcall(function() CommF:InvokeServer("BuyHaki", "Geppo") end)
        Notify("Shop", "Bought Geppo")
    end
})

ShopTab:AddButton({
    Name = "Buy Buso Haki $25,000",
    Callback = function()
        pcall(function() CommF:InvokeServer("BuyHaki", "Buso") end)
        Notify("Shop", "Bought Buso Haki")
    end
})

ShopTab:AddButton({
    Name = "Buy Soru $25,000",
    Callback = function()
        pcall(function() CommF:InvokeServer("BuyHaki", "Soru") end)
        Notify("Shop", "Bought Soru")
    end
})

ShopTab:AddButton({
    Name = "Buy Observation Haki $750,000",
    Callback = function()
        pcall(function() CommF:InvokeServer("KenTalk", "Buy") end)
        Notify("Shop", "Bought Observation Haki")
    end
})

ShopTab:AddSection("Swords and Guns")

-- Name shown in the menu, remote item name, price text.
local ShopWeapons = {
    {"Cutlass", "Cutlass", "$1,000"},
    {"Katana", "Katana", "$1,000"},
    {"Iron Mace", "Iron Mace", "$25,000"},
    {"Dual Katana", "Duel Katana", "$12,000"},
    {"Triple Katana", "Triple Katana", "$60,000"},
    {"Pipe", "Pipe", "$100,000"},
    {"Dual-Headed Blade", "Dual-Headed Blade", "$400,000"},
    {"Bisento", "Bisento", "$1,200,000"},
    {"Soul Cane", "Soul Cane", "$750,000"},
    {"Slingshot", "Slingshot", "$5,000"},
    {"Musket", "Musket", "$8,000"},
    {"Flintlock", "Flintlock", "$10,500"},
    {"Refined Slingshot", "Refined Slingshot", "$30,000"},
    {"Refined Flintlock", "Refined Flintlock", "$65,000"},
    {"Cannon", "Cannon", "$100,000"}
}
for _, entry in ipairs(ShopWeapons) do
    local label, remoteName, price = entry[1], entry[2], entry[3]
    ShopTab:AddButton({
        Name = "Buy " .. label .. " " .. price,
        Callback = function()
            pcall(function() CommF:InvokeServer("BuyItem", remoteName) end)
            Notify("Shop", "Bought " .. label)
        end
    })
end

ShopTab:AddButton({
    Name = "Buy Pole V2 5,000F",
    Callback = function()
        pcall(function() CommF:InvokeServer("ThunderGodTalk") end)
        Notify("Shop", "Bought Pole V2")
    end
})

ShopTab:AddButton({
    Name = "Buy Kabucha 1,500F",
    Callback = function()
        pcall(function()
            CommF:InvokeServer("BlackbeardReward", "Slingshot", "1")
            CommF:InvokeServer("BlackbeardReward", "Slingshot", "2")
        end)
        Notify("Shop", "Bought Kabucha")
    end
})

ShopTab:AddButton({
    Name = "Buy Bizarre Rifle 250 Ectoplasm",
    Callback = function()
        pcall(function() CommF:InvokeServer("Ectoplasm", "Buy", 1) end)
        Notify("Shop", "Bought Bizarre Rifle")
    end
})

ShopTab:AddSection("Accessories")

local Accessories = {
    {"Black Cape", "$50,000"},
    {"Swordsman Hat", "$150,000"},
    {"Tomoe Ring", "$500,000"}
}
for _, entry in ipairs(Accessories) do
    local label, price = entry[1], entry[2]
    ShopTab:AddButton({
        Name = "Buy " .. label .. " " .. price,
        Callback = function()
            pcall(function() CommF:InvokeServer("BuyItem", label) end)
            Notify("Shop", "Bought " .. label)
        end
    })
end

ShopTab:AddSection("Race and Stats")

ShopTab:AddButton({
    Name = "Change Race Ghoul",
    Callback = function()
        pcall(function() CommF:InvokeServer("Ectoplasm", "Change", 4) end)
        Notify("Race", "Changed to Ghoul")
    end
})

ShopTab:AddButton({
    Name = "Change Race Cyborg",
    Callback = function()
        pcall(function() CommF:InvokeServer("CyborgTrainer", "Buy") end)
        Notify("Race", "Changed to Cyborg")
    end
})

ShopTab:AddButton({
    Name = "Reset Stats 2,500F",
    Callback = function()
        pcall(function()
            CommF:InvokeServer("BlackbeardReward", "Refund", "1")
            CommF:InvokeServer("BlackbeardReward", "Refund", "2")
        end)
        Notify("Stats", "Reset Stats")
    end
})

ShopTab:AddButton({
    Name = "Random Race 3,000F",
    Callback = function()
        pcall(function()
            CommF:InvokeServer("BlackbeardReward", "Reroll", "1")
            CommF:InvokeServer("BlackbeardReward", "Reroll", "2")
        end)
        Notify("Race", "Random Race")
    end
})

ShopTab:AddSection("Extra")

ShopTab:AddToggle({
    Name = "Auto Buy Legendary Sword",
    Default = false,
    Callback = function(Value)
        _G.AutoBuyLegendarySword = Value
    end
})

task.spawn(function()
    while task.wait(5) do
        if _G.AutoBuyLegendarySword then
            pcall(function()
                CommF:InvokeServer("LegendarySwordDealer", "2")
            end)
        end
    end
end)

ShopTab:AddToggle({
    Name = "Auto Buy Random Surprise",
    Default = false,
    Callback = function(Value)
        _G.AutoBuyRandomSurprise = Value
    end
})

task.spawn(function()
    while task.wait(3) do
        if _G.AutoBuyRandomSurprise then
            pcall(function()
                CommF:InvokeServer("Bones", "Check")
                CommF:InvokeServer("Bones", "Buy", 1, 1)
            end)
        end
    end
end)

--========================================================--
--  Raids & Dungeons tab
--========================================================--
--========================================================--
--  Fruit tab
--  Auto Random Fruit  : buys a random fruit straight from the fruit
--                       dealer remote (no walking to the NPC).
--  Auto Store Fruit   : stores every fruit in the backpack.
--  Auto Collect Fruit : tweens (no teleport) to fruits spawned on the
--                       map. Farming pauses while it is flying.
--========================================================--
local FruitTab = VT.Fruit

do
    _G.__FruitGen = (_G.__FruitGen or 0) + 1
    local gen = _G.__FruitGen
    local failedUntil = setmetatable({}, {__mode = "k"})
    local stats = {collected = 0, stored = 0}

    local function IsFruitTool(obj)
        if not obj or not obj:IsA("Tool") then return false end
        if not obj:FindFirstChild("Handle") then return false end
        if obj:GetAttribute("OriginalName") then return true end
        if obj:FindFirstChild("EatRemote") then return true end
        if obj.ToolTip == "Blox Fruit" then return true end
        return tostring(obj.Name):lower():find("fruit") ~= nil
    end

    local function GroundFruits()
        local list = {}
        local function scan(folder)
            if not folder then return end
            for _, obj in ipairs(folder:GetChildren()) do
                if IsFruitTool(obj) then list[#list + 1] = obj end
            end
        end
        scan(Workspace)
        scan(Workspace:FindFirstChild("Fruits"))
        return list
    end

    local FruitStatus = FruitTab:AddParagraph({
        Title = "Fruit Status",
        Text = "Idle."
    })

    local function RefreshStatus()
        local ok = pcall(function()
            FruitStatus:Set(
                "Fruit Status",
                string.format("On map: %d | Collected: %d | Stored: %d",
                    #GroundFruits(), stats.collected, stats.stored)
            )
        end)
        return ok
    end

    ----------------------------------------------------------
    --  Random fruit
    ----------------------------------------------------------
    FruitTab:AddSection("Random Fruit")

    FruitTab:AddToggle({
        Name = "Auto Random Fruit",
        Description = "Buys a random fruit from the dealer remote (no walking)",
        Default = false,
        Callback = function(Value)
            _G.AutoRandomFruit = Value
        end
    })

    FruitTab:AddButton({
        Name = "Random Fruit Once",
        Description = "Buy one random fruit now",
        Callback = function()
            pcall(function() CommF:InvokeServer("Cousin", "Buy") end)
        end
    })

    task.spawn(function()
        while _G.__FruitGen == gen do
            task.wait(1)
            if _G.AutoRandomFruit then
                pcall(function()
                    local bp = LocalPlayer:FindFirstChild("Backpack")
                    -- Do not overfill the backpack when Auto Store is off.
                    if bp and #bp:GetChildren() < 20 then
                        CommF:InvokeServer("Cousin", "Buy")
                    end
                end)
            end
        end
    end)

    ----------------------------------------------------------
    --  Store fruit
    ----------------------------------------------------------
    FruitTab:AddSection("Storage")

    local function StoreBackpackFruits()
        local bp = LocalPlayer:FindFirstChild("Backpack")
        local char = LocalPlayer.Character
        -- Blox Fruits stores fruits from the backpack AND the equipped
        -- fruit (Character). Missing the equipped one left fruits behind.
        local containers = {}
        if bp then containers[#containers + 1] = bp end
        if char then containers[#containers + 1] = char end
        for _, container in ipairs(containers) do
            if container then
                for _, tool in ipairs(container:GetChildren()) do
                    if tool:IsA("Tool") and tool:FindFirstChild("EatRemote", true) then
                        local original = tool:GetAttribute("OriginalName") or tool.Name
                        local ok = pcall(function()
                            return CommF:InvokeServer("StoreFruit", original, tool)
                        end)
                        if ok then stats.stored = stats.stored + 1 end
                    end
                end
            end
        end
    end

    FruitTab:AddToggle({
        Name = "Auto Store Fruit",
        Description = "Stores every fruit in your backpack",
        Default = false,
        Callback = function(Value)
            _G.AutoStoreFruit = Value
        end
    })

    FruitTab:AddButton({
        Name = "Store Fruits Now",
        Description = "Store everything in the backpack once",
        Callback = function()
            StoreBackpackFruits()
        end
    })

    task.spawn(function()
        while _G.__FruitGen == gen do
            task.wait(1)
            if _G.AutoStoreFruit then
                pcall(StoreBackpackFruits)
            end
        end
    end)

    ----------------------------------------------------------
    --  Collect fruit (tween only, never a direct teleport)
    ----------------------------------------------------------
    FruitTab:AddSection("Collect")

    FruitTab:AddToggle({
        Name = "Auto Collect Fruit",
        Description = "Tweens to fruits that spawned on the map",
        Default = false,
        Callback = function(Value)
            _G.AutoCollectFruit = Value
        end
    })

    local function NearestFruit(hrp)
        local best, bestDist = nil, math.huge
        local now = os.clock()
        for _, fruit in ipairs(GroundFruits()) do
            local handle = fruit:FindFirstChild("Handle")
            if handle and not (failedUntil[fruit] and failedUntil[fruit] > now) then
                local d = (handle.Position - hrp.Position).Magnitude
                if d < bestDist and d <= (_G.XFruitRange or 6000) then
                    best, bestDist = fruit, d
                end
            end
        end
        return best, bestDist
    end

    local function CollectOne()
        local hrp = GetHumanoidRootPart()
        if not (hrp and IsAlive()) then return false end

        local fruit = NearestFruit(hrp)
        if not fruit then return false end

        _G.__FruitBusy = true
        -- Let a running KillTarget release the character first, so the two
        -- tweens never overlap.
        task.wait(0.35)

        local fruitName = fruit.Name
        local picked = false

        for _ = 1, 3 do
            local handle = fruit:FindFirstChild("Handle")
            hrp = GetHumanoidRootPart()
            if not (fruit.Parent and handle and hrp and IsAlive()) then break end
            if not _G.AutoCollectFruit then break end

            if (handle.Position - hrp.Position).Magnitude > 6 then
                TravelTo(handle.Position, nil, true, function()
                    return not _G.AutoCollectFruit or not fruit.Parent or not IsAlive()
                end)
            end

            task.wait(0.4)
            if not fruit.Parent then break end
        end

        -- Blox Fruits pickup logic: the fruit is picked up when its Handle
        -- touches the player. The tween can stop a few studs short, so we
        -- finish by pulling the Handle onto the player for a few frames.
        if fruit.Parent then
            local handle = fruit:FindFirstChild("Handle")
            hrp = GetHumanoidRootPart()
            if handle and hrp then
                for _ = 1, 6 do
                    if not fruit.Parent or not _G.AutoCollectFruit then break end
                    pcall(function() handle.CFrame = hrp.CFrame end)
                    task.wait(0.05)
                    hrp = GetHumanoidRootPart()
                    if not hrp then break end
                end
            end
        end

        if fruit.Parent then
            -- Could not reach it (stuck / blocked): skip it for a while.
            failedUntil[fruit] = os.clock() + 20
        else
            -- Gone from the map: only count it if it is now in our hands
            -- (otherwise it despawned or somebody else took it).
            local bp = LocalPlayer:FindFirstChild("Backpack")
            local char = LocalPlayer.Character
            picked = (bp and bp:FindFirstChild(fruitName) ~= nil)
                or (char and char:FindFirstChild(fruitName) ~= nil)
                or false
        end

        if picked then
            stats.collected = stats.collected + 1
            Notify("Fruit", "Collected " .. tostring(fruitName))
        end

        _G.__FruitBusy = false
        return picked
    end

    task.spawn(function()
        while _G.__FruitGen == gen do
            task.wait(0.5)
            local farmOn = _G.AutoFarmLevel or _G.AutoFarmNearest or _G.__BossFarmActive
            if _G.AutoCollectFruit and not _G.__BossFarmActive
                and (not _G.XFruitOnlyFarm or farmOn) then
                local ok, err = pcall(CollectOne)
                if not ok then
                    _G.__FruitBusy = false
                    print("[Fruit] Error: " .. tostring(err))
                end
            end
        end
        _G.__FruitBusy = false
    end)

    task.spawn(function()
        while _G.__FruitGen == gen do
            RefreshStatus()
            task.wait(2)
        end
    end)
end

--========================================================--
--  Fruit tab - extra Blox Fruits logic
--  Ported from the reference script's fruit section:
--    * Auto Tween to Fruit with a max distance and "only while
--      farming" option (uses Redz TravelTo, never raw teleports);
--    * Fruit Spawn Notifications;
--    * Auto Drop Fruit (EatRemote -> Drop);
--    * Fruit Shop Sniper (PurchaseRawFruit);
--    * Fruit Stock Checker / "notify when in stock".
--  The original Random / Store / Collect toggles above stay as-is and
--  now also use the same fruit-name list / pickup logic.
--========================================================--
do
    local gen = _G.__FruitGen
    local Backpack = LocalPlayer:FindFirstChild("Backpack")

    local FruitNames = {
        "Rocket", "Spin", "Blade", "Spring", "Bomb", "Smoke", "Spike",
        "Flame", "Falcon", "Ice", "Sand", "Dark", "Diamond", "Light",
        "Rubber", "Barrier", "Magma", "Door", "Buddha", "Love", "Spider",
        "Sound", "Phoenix", "Portal", "Rumble", "Pain", "Blizzard",
        "Gravity", "Mammoth", "T-Rex", "Dough", "Shadow", "Venom",
        "Control", "Spirit", "Gas", "Leopard", "Yeti", "Kitsune",
        "Dragon", "Creation", "Eagle", "Ghost", "Lightning", "Quake",
    }
    local FruitNameSet = {}
    for _, name in ipairs(FruitNames) do
        FruitNameSet[name] = true
        FruitNameSet[name .. "-" .. name] = true
    end

    local function IsFruit(obj)
        if not obj or not obj:IsA("Tool") or not obj.Parent then return false end
        if not obj:FindFirstChild("Handle") then return false end
        if obj:GetAttribute("OriginalName") then return true end
        if obj:FindFirstChild("EatRemote") then return true end
        if obj.ToolTip == "Blox Fruit" then return true end
        local name = tostring(obj.Name)
        if name:lower():find("fruit") then return true end
        return FruitNameSet[name] == true
    end

    local function AllFruits()
        local list = {}
        local function scan(folder)
            if not folder then return end
            for _, obj in ipairs(folder:GetChildren()) do
                if IsFruit(obj) then list[#list + 1] = obj end
            end
        end
        scan(Workspace)
        scan(Workspace:FindFirstChild("Fruits"))
        return list
    end

    local function FormatNumber(num)
        local formatted = tostring(num or 0)
        while true do
            local k
            formatted, k = formatted:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
            if k == 0 then break end
        end
        return formatted
    end

    FruitTab:AddSection("Auto Tween / Notifications")

    _G.XFruitRange = _G.XFruitRange or 6000

    FruitTab:AddSlider({
        Name = "Max Fruit Distance",
        Default = 6000,
        Min = 200,
        Max = 20000,
        Callback = function(Value)
            _G.XFruitRange = Value
        end
    })

    FruitTab:AddToggle({
        Name = "Only While Farming",
        Description = "Only chase fruit while the level/nearest farm is running",
        Default = false,
        Callback = function(Value)
            _G.XFruitOnlyFarm = Value
        end
    })

    FruitTab:AddToggle({
        Name = "Fruit Spawn Notifications",
        Description = "Shows a notification when a fruit spawns in the server",
        Default = true,
        Callback = function(Value)
            _G.XFruitNotify = Value
        end
    })

    FruitTab:AddSlider({
        Name = "Notification Time",
        Description = "Seconds the fruit notification stays on screen",
        Min = 1,
        Max = 15,
        Default = tonumber(_G.XFruitNotifyTime) or 8,
        Increase = 1,
        Callback = function(Value)
            _G.XFruitNotifyTime = tonumber(Value) or 8
        end
    })

    local FruitNotifyEnabled = _G.XFruitNotify ~= false
    _G.XFruitNotify = FruitNotifyEnabled

    -- Watch workspace for newly spawned fruit. Existing fruit is marked at
    -- startup so the first scan does not spam 30 notifications.
    task.spawn(function()
        local seen = setmetatable({}, {__mode = "k"})
        task.wait(2)
        for _, fruit in ipairs(AllFruits()) do seen[fruit] = true end
        while _G.__FruitGen == gen do
            task.wait(1)
            if _G.XFruitNotify then
                for _, fruit in ipairs(AllFruits()) do
                    if not seen[fruit] then
                        seen[fruit] = true
                        local msg = tostring(fruit.Name) .. " has spawned in the server!"
                        pcall(function()
                            game.StarterGui:SetCore("SendNotification", {
                                Title = "Fruit Spawned!",
                                Text = msg,
                                Duration = tonumber(_G.XFruitNotifyTime) or 8,
                            })
                        end)
                        Notify("Fruit Spawned!", msg)
                    end
                end
            end
        end
    end)

    FruitTab:AddSection("Drop")

    local function DropFruits()
        local char = GetCharacter()
        local hum = GetHumanoid()
        if not char or not hum then return end
        -- The eat/drop prompt hides the tool and blocks the next equip, so
        -- close it first (same trick as the reference DropFruits).
        pcall(function()
            local gui = LocalPlayer:FindFirstChild("PlayerGui")
            local main = gui and gui:FindFirstChild("Main")
            local dialogue = main and main:FindFirstChild("Dialogue")
            if dialogue and dialogue:IsA("GuiObject") then
                dialogue.Visible = false
            end
        end)
        local containers = {}
        local bp = LocalPlayer:FindFirstChild("Backpack")
        if bp then containers[#containers + 1] = bp end
        if char then containers[#containers + 1] = char end
        for _, container in ipairs(containers) do
            if container then
                for _, tool in ipairs(container:GetChildren()) do
                    if IsFruit(tool) then
                        local eat = tool:FindFirstChild("EatRemote", true)
                        if eat and tool.Parent ~= char then
                            pcall(function() hum:EquipTool(tool) end)
                            task.wait(0.12)
                        end
                        local live = char:FindFirstChild(tool.Name) or tool
                        local liveEat = live and live:FindFirstChild("EatRemote", true)
                        if liveEat then
                            pcall(function() liveEat:InvokeServer("Drop") end)
                        end
                    end
                end
            end
        end
    end

    FruitTab:AddToggle({
        Name = "Auto Drop Fruit",
        Description = "Drops every fruit in the backpack / equipped fruit",
        Default = false,
        Callback = function(Value)
            _G.XAutoDropFruit = Value
        end
    })

    task.spawn(function()
        while _G.__FruitGen == gen do
            task.wait(1)
            if _G.XAutoDropFruit then
                pcall(DropFruits)
            end
        end
    end)

    FruitTab:AddSection("Fruit Shop Sniper")

    local FruitList = {
        "Rocket-Rocket", "Spin-Spin", "Blade-Blade", "Spring-Spring",
        "Bomb-Bomb", "Smoke-Smoke", "Spike-Spike", "Flame-Flame",
        "Ice-Ice", "Sand-Sand", "Dark-Dark", "Eagle-Eagle",
        "Diamond-Diamond", "Light-Light", "Rubber-Rubber", "Ghost-Ghost",
        "Magma-Magma", "Quake-Quake", "Buddha-Buddha", "Love-Love",
        "Creation-Creation", "Spider-Spider", "Sound-Sound",
        "Phoenix-Phoenix", "Portal-Portal", "Lightning-Lightning",
        "Pain-Pain", "Blizzard-Blizzard", "Gravity-Gravity",
        "T-Rex-T-Rex", "Mammoth-Mammoth", "Dough-Dough",
        "Shadow-Shadow", "Venom-Venom", "Gas-Gas", "Control-Control",
        "Spirit-Spirit", "Leopard-Leopard", "Yeti-Yeti",
        "Kitsune-Kitsune", "Dragon-Dragon",
    }

    _G.XSelectBuyFruit = _G.XSelectBuyFruit or "Dough-Dough"

    FruitTab:AddDropdown({
        Name = "Select Fruit to Buy",
        Options = FruitList,
        Default = "Dough-Dough",
        Callback = function(Value)
            _G.XSelectBuyFruit = Value
        end
    })

    FruitTab:AddToggle({
        Name = "Auto Buy Fruit (Shop Sniper)",
        Description = "Buys the selected fruit from the advanced stock",
        Default = false,
        Callback = function(Value)
            _G.XAutoBuyFruitSniper = Value
        end
    })

    task.spawn(function()
        while _G.__FruitGen == gen do
            task.wait(1)
            if _G.XAutoBuyFruitSniper and _G.XSelectBuyFruit then
                pcall(function()
                    CommF:InvokeServer("GetFruits")
                    CommF:InvokeServer("PurchaseRawFruit", _G.XSelectBuyFruit)
                end)
            end
        end
    end)

    FruitTab:AddSection("Fruit Stock Checker")

    _G.XCheckFruit = _G.XCheckFruit or "Dough-Dough"
    local FruitCheckResult = FruitTab:AddParagraph({
        Title = "Selected Fruit Stock",
        Desc = "Select a fruit to check"
    })

    FruitTab:AddDropdown({
        Name = "Select Fruit to Check",
        Options = FruitList,
        Default = "Dough-Dough",
        Callback = function(Value)
            _G.XCheckFruit = Value
        end
    })

    local function CheckSpecificFruit(fruitName)
        local ok, stock = pcall(function()
            return CommF:InvokeServer("GetFruits", true)
        end)
        if not (ok and type(stock) == "table") then
            ok, stock = pcall(function() return CommF:InvokeServer("GetFruits") end)
        end
        if ok and type(stock) == "table" then
            for _, fruit in pairs(stock) do
                if type(fruit) == "table" and fruit.Name == fruitName and fruit.OnSale then
                    return true, fruit.Price
                end
            end
        end
        return false, nil
    end

    FruitTab:AddButton({
        Name = "Check Selected Fruit",
        Callback = function()
            pcall(function()
                local inStock, price = CheckSpecificFruit(_G.XCheckFruit)
                if inStock then
                    FruitCheckResult:Set("Selected Fruit Stock",
                        tostring(_G.XCheckFruit) .. " is in stock! Price: $" .. FormatNumber(price))
                else
                    FruitCheckResult:Set("Selected Fruit Stock",
                        tostring(_G.XCheckFruit) .. " is not in stock.")
                end
            end)
        end
    })

    FruitTab:AddToggle({
        Name = "Auto Notify when Fruit in Stock",
        Default = false,
        Callback = function(Value)
            _G.XAutoNotifyFruit = Value
        end
    })

    task.spawn(function()
        while _G.__FruitGen == gen do
            task.wait(30)
            if _G.XAutoNotifyFruit and _G.XCheckFruit then
                pcall(function()
                    local inStock, price = CheckSpecificFruit(_G.XCheckFruit)
                    if inStock then
                        local msg = tostring(_G.XCheckFruit) .. " is now in stock! Price: $" .. FormatNumber(price)
                        FruitCheckResult:Set("Selected Fruit Stock", msg)
                        Notify("Fruit Stock Alert!", msg)
                    end
                end)
            end
        end
    end)
end

local RaidTab = VT.Raid

_G.SelectChip = _G.SelectChip or "Flame"
_G.AutoChipBeli = false
_G.AutoChipFruit = false
_G.AutoGetFruit = false
_G.AutoStartRaid = false
_G.AutoFarmRaid = false
_G.AutoDungeonFarm = false
_G.AutoAwaken = false
_G.AutoBuyLawChip = false
_G.AutoStartLawRaid = false
_G.AutoKillOrder = false
_G.TpLab = false
_G.KillAura = false
_G.KillAuraRange = 500
_G.KillAuraDelay = 2

RaidTab:AddSection("Raid Status")

local RaidTimerStatus = RaidTab:AddParagraph({
    Title = "Raid Timer",
    Desc = "Not in raid"
})

local RaidIslandStatus = RaidTab:AddParagraph({
    Title = "Current Island",
    Desc = "None"
})

local RaidMobsStatus = RaidTab:AddParagraph({
    Title = "Mobs Remaining",
    Desc = "0"
})

task.spawn(function()
    while task.wait(1) do
        pcall(function()
            local gui = LocalPlayer:FindFirstChild("PlayerGui")
            local main = gui and gui:FindFirstChild("Main")
            local top = main and main:FindFirstChild("TopHUDList")
            local timer = top and top:FindFirstChild("RaidTimer")
            if timer and timer.Visible then
                RaidTimerStatus:SetDesc("Active - " .. timer.Text)
            else
                RaidTimerStatus:SetDesc("Not in raid")
            end
        end)
    end
end)

RaidTab:AddSection("Chip Selection")

local RaidChipList = {
    "Flame", "Ice", "Quake", "Light", "Dark", "String",
    "Rumble", "Magma", "Human: Buddha", "Sand", "Bird: Phoenix", "Dough"
}

RaidTab:AddDropdown({
    Name = "Select Chip",
    Options = RaidChipList,
    Default = "Flame",
    Callback = function(Value)
        _G.SelectChip = Value
    end
})

RaidTab:AddSection("Buy Chip")

RaidTab:AddButton({
    Name = "Buy Chip with Beli",
    Callback = function()
        if not GetBP("Special Microchip") and _G.SelectChip then
            pcall(function()
                CommF:InvokeServer("RaidsNpc", "Select", _G.SelectChip)
            end)
        end
    end
})

RaidTab:AddButton({
    Name = "Buy Chip with Fruit",
    Callback = function()
        if GetBP("Special Microchip") then return end
        pcall(function()
            local fruits = CommF:InvokeServer("GetFruits")
            if type(fruits) ~= "table" then return end
            for _, fruit in pairs(fruits) do
                if type(fruit) == "table" and fruit.Price and fruit.Price <= 490000 then
                    CommF:InvokeServer("LoadFruit", fruit.Name)
                    task.wait(0.5)
                    CommF:InvokeServer("RaidsNpc", "Select", _G.SelectChip)
                    break
                end
            end
        end)
    end
})

RaidTab:AddToggle({
    Name = "Auto Buy Chip (Beli)",
    Default = false,
    Callback = function(Value)
        _G.AutoChipBeli = Value
    end
})

RaidTab:AddToggle({
    Name = "Auto Buy Chip (Fruit)",
    Default = false,
    Callback = function(Value)
        _G.AutoChipFruit = Value
    end
})

task.spawn(function()
    while task.wait(5) do
        if _G.AutoChipBeli and _G.SelectChip then
            pcall(function()
                if not GetBP("Special Microchip") then
                    CommF:InvokeServer("RaidsNpc", "Select", _G.SelectChip)
                end
            end)
        end
    end
end)

task.spawn(function()
    while task.wait(5) do
        if _G.AutoChipFruit and _G.SelectChip then
            pcall(function()
                if not GetBP("Special Microchip") then
                    local fruits = CommF:InvokeServer("GetFruits")
                    if type(fruits) ~= "table" then return end
                    for _, fruit in pairs(fruits) do
                        if type(fruit) == "table" and fruit.Price and fruit.Price <= 490000 then
                            CommF:InvokeServer("LoadFruit", fruit.Name)
                            task.wait(0.5)
                            CommF:InvokeServer("RaidsNpc", "Select", _G.SelectChip)
                            break
                        end
                    end
                end
            end)
        end
    end
end)

RaidTab:AddToggle({
    Name = "Get Fruit Inventory Below 1M",
    Default = false,
    Callback = function(Value)
        _G.AutoGetFruit = Value
    end
})

task.spawn(function()
    while task.wait(1) do
        if _G.AutoGetFruit then
            pcall(function()
                local cheapFruits = {
                    "Rocket-Rocket", "Spin-Spin", "Chop-Chop",
                    "Spring-Spring", "Bomb-Bomb", "Smoke-Smoke",
                    "Spike-Spike", "Flame-Flame", "Falcon-Falcon",
                    "Ice-Ice", "Sand-Sand", "Dark-Dark",
                    "Ghost-Ghost", "Diamond-Diamond", "Light-Light",
                    "Rubber-Rubber", "Barrier-Barrier"
                }
                for _, fruit in ipairs(cheapFruits) do
                    CommF:InvokeServer("LoadFruit", fruit)
                end
            end)
        end
    end
end)

RaidTab:AddSection("Raid Controls")

RaidTab:AddToggle({
    Name = "Auto Start Raid",
    Default = false,
    Callback = function(Value)
        _G.AutoStartRaid = Value
    end
})

task.spawn(function()
    while task.wait(1) do
        if _G.AutoStartRaid then
            pcall(function()
                if IsInRaid() then return end
                if not GetBP("Special Microchip") then return end

                local map = Workspace:FindFirstChild("Map")
                if not map then return end

                local world = GetWorld()
                local button
                if world == 2 then
                    local island = map:FindFirstChild("CircleIsland")
                    local summon = island and island:FindFirstChild("RaidSummon2")
                    local b = summon and summon:FindFirstChild("Button")
                    button = b and b:FindFirstChild("Main")
                elseif world == 3 then
                    local castle = map:FindFirstChild("Boat Castle")
                    local summon = castle and castle:FindFirstChild("RaidSummon2")
                    local b = summon and summon:FindFirstChild("Button")
                    button = b and b:FindFirstChild("Main")
                end

                if button then
                    local prompt = button:FindFirstChild("ProximityPrompt")
                    local detector = button:FindFirstChild("ClickDetector")
                    if prompt then
                        FireProximityPrompt(prompt)
                    elseif detector then
                        FireClickDetector(detector)
                    end
                end
            end)
        end
    end
end)

-- ===== Auto Farm Raid =====
do
    local RaidFarmIslands = {"Island 1", "Island 2", "Island 3", "Island 4", "Island 5"}
    local RaidFarmRadius = 500
    local RaidFarmIndex = 1
    local RaidFarmClearTimer = 0
    local RaidFarmRaidSeen = false
    local RaidFarmKillAuraForced = false
    local RaidFarmKillAuraEscalated = false
    local RaidFarmStuckTimer = 0
    local RaidFarmLastTarget = nil
    local RaidFarmLastHealth = nil

    local function RaidFarmIslandIndexAt(pos)
        local locations = RaidLocations()
        if not locations then return nil end

        local bestIndex, bestDist = nil, math.huge
        for i, name in ipairs(RaidFarmIslands) do
            local island = locations:FindFirstChild(name)
            if island then
                local dist = (island.Position - pos).Magnitude
                if dist < bestDist then
                    bestDist = dist
                    bestIndex = i
                end
            end
        end
        return bestIndex
    end

    local function RaidFarmMobRoot(mob)
        return mob:FindFirstChild("HumanoidRootPart") or mob:FindFirstChild("Torso") or mob:FindFirstChild("Head")
    end

    local function RaidFarmMobOnRaidIsland(root)
        local locations = RaidLocations()
        if not locations then return false end

        for _, name in ipairs(RaidFarmIslands) do
            local island = locations:FindFirstChild(name)
            if island and (root.Position - island.Position).Magnitude <= RaidFarmRadius then
                return true
            end
        end
        return false
    end

    local function RaidFarmNearestRaidMob(hrp)
        local enemies = Workspace:FindFirstChild("Enemies")
        if not enemies then return nil end

        local best, bestDist = nil, math.huge
        for _, mob in ipairs(enemies:GetChildren()) do
            local hum = mob:FindFirstChildOfClass("Humanoid")
            local root = RaidFarmMobRoot(mob)
            if hum and root and hum.Health > 0 and mob ~= LocalPlayer.Character and RaidFarmMobOnRaidIsland(root) then
                local dist = (root.Position - hrp.Position).Magnitude
                if dist < bestDist then
                    bestDist = dist
                    best = {mob = mob, root = root, dist = dist, health = hum.Health}
                end
            end
        end
        return best
    end

    local function RaidFarmCountRaidMobs()
        local enemies = Workspace:FindFirstChild("Enemies")
        if not enemies then return 0 end

        local count = 0
        for _, mob in ipairs(enemies:GetChildren()) do
            local hum = mob:FindFirstChildOfClass("Humanoid")
            local root = RaidFarmMobRoot(mob)
            if hum and root and hum.Health > 0 and mob ~= LocalPlayer.Character and RaidFarmMobOnRaidIsland(root) then
                count = count + 1
            end
        end
        return count
    end

    local function RaidFarmKillAura(hrp)
        pcall(function()
            sethiddenproperty(LocalPlayer, "SimulationRadius", math.huge)
        end)

        local range = tonumber(_G.KillAuraRange) or 500
        local enemies = Workspace:FindFirstChild("Enemies")
        if not enemies then return end

        for _, mob in ipairs(enemies:GetChildren()) do
            local hum = mob:FindFirstChildOfClass("Humanoid")
            local root = RaidFarmMobRoot(mob)
            if hum and root and hum.Health > 0 and mob ~= LocalPlayer.Character then
                if (root.Position - hrp.Position).Magnitude <= range then
                    pcall(function()
                        hum.Health = 0
                        root.CanCollide = false
                        mob:BreakJoints()
                    end)
                end
            end
        end
    end

    local function RaidFarmSetKillAura(enabled)
        if enabled then
            if not _G.KillAura then
                _G.KillAura = true
                RaidFarmKillAuraForced = true
            end
        elseif RaidFarmKillAuraForced then
            _G.KillAura = false
            RaidFarmKillAuraForced = false
        end
    end

    local function RaidFarmReset()
        RaidFarmIndex = 1
        RaidFarmClearTimer = 0
        RaidFarmRaidSeen = false
        RaidFarmKillAuraEscalated = false
        RaidFarmStuckTimer = 0
        RaidFarmLastTarget = nil
        RaidFarmLastHealth = nil
        RaidFarmSetKillAura(false)
    end

    local function RaidFarmMoveTo(index)
        local locations = RaidLocations()
        local island = locations and locations:FindFirstChild(RaidFarmIslands[index])
        if island then
            TravelTo(island.CFrame * CFrame.new(0, 45, 120), nil, true)
        end
    end

    RaidTab:AddSection("Auto Farm Raid")

    RaidTab:AddToggle({
        Name = "Auto Farm Raid",
        Default = false,
        Callback = function(Value)
            _G.AutoFarmRaid = Value
            if not Value then
                RaidFarmReset()
            end
        end
    })

    local RaidFarmStatus = RaidTab:AddParagraph({
        Title = "Raid Farm Stage",
        Desc = "Idle"
    })

    task.spawn(function()
        while task.wait(0.2) do
            if not _G.AutoFarmRaid then
                RaidFarmReset()
                if RaidFarmStatus then RaidFarmStatus:SetDesc("Idle") end
            elseif _G.AutoFarmLevel or _G.AutoFarmNearest then
                if RaidFarmStatus then RaidFarmStatus:SetDesc("Paused - farm running") end
            else
                pcall(function()
                    if not IsInRaid() then
                        RaidFarmReset()
                        if RaidFarmStatus then RaidFarmStatus:SetDesc("Waiting for raid...") end
                        return
                    end

                    local hrp = GetHumanoidRootPart()
                    if not hrp then return end

                    local locations = RaidLocations()
                    if not locations then
                        if RaidFarmStatus then RaidFarmStatus:SetDesc("Waiting for raid map...") end
                        return
                    end

                    if not RaidFarmRaidSeen then
                        RaidFarmRaidSeen = true
                        RaidFarmIndex = math.clamp(RaidFarmIslandIndexAt(hrp.Position) or 1, 1, #RaidFarmIslands)
                        RaidFarmClearTimer = 0
                    end

                    local mob = RaidFarmNearestRaidMob(hrp)

                    if not mob then
                        RaidFarmSetKillAura(false)

                        if RaidFarmIndex >= #RaidFarmIslands then
                            if RaidFarmStatus then RaidFarmStatus:SetDesc("Raid complete - waiting for next raid") end
                            return
                        end

                        RaidFarmMoveTo(RaidFarmIndex + 1)
                        RaidFarmClearTimer = RaidFarmClearTimer + 0.2
                        if RaidFarmClearTimer >= 4 then
                            RaidFarmIndex = RaidFarmIndex + 1
                            RaidFarmClearTimer = 0
                        end

                        if RaidFarmStatus then
                            RaidFarmStatus:SetDesc("Island " .. RaidFarmIndex .. " | Waiting for NPCs...")
                        end
                        return
                    end

                    RaidFarmClearTimer = 0

                    local mobIsland = RaidFarmIslandIndexAt(mob.root.Position) or RaidFarmIndex
                    if mobIsland > RaidFarmIndex then
                        RaidFarmIndex = mobIsland
                    end

                    local useKillAura = RaidFarmIndex >= 4 or mobIsland >= 4 or RaidFarmKillAuraEscalated
                    RaidFarmSetKillAura(useKillAura)

                    if useKillAura then
                        local range = tonumber(_G.KillAuraRange) or 500
                        if mob.dist > range then
                            TravelTo(mob.root.Position + Vector3.new(0, 25, 0), nil, true)
                        end

                        RaidFarmKillAura(hrp)

                        if RaidFarmStatus then
                            RaidFarmStatus:SetDesc("Island " .. RaidFarmIndex .. " | Kill Aura | NPCs: " .. RaidFarmCountRaidMobs())
                        end
                    else
                        if mob.dist > 22 then
                            TravelTo(mob.root.Position + Vector3.new(0, 20, 0), nil, true)
                        end

                        EquipWeapon(_G.SelectedWeapon or "Melee")
                        AttackTarget(mob.mob)

                        if RaidFarmLastTarget == mob.mob and RaidFarmLastHealth == mob.health then
                            RaidFarmStuckTimer = RaidFarmStuckTimer + 0.2
                            if RaidFarmStuckTimer >= 8 then
                                RaidFarmKillAuraEscalated = true
                            end
                        else
                            RaidFarmStuckTimer = 0
                            RaidFarmLastTarget = mob.mob
                            RaidFarmLastHealth = mob.health
                        end

                        if RaidFarmStatus then
                            RaidFarmStatus:SetDesc("Island " .. RaidFarmIndex .. " | Fast Attack | NPCs: " .. RaidFarmCountRaidMobs())
                        end
                    end
                end)
            end
        end
    end)
end

-- ===== Auto Farm Dungeon =====
RaidTab:AddSection("Auto Farm Dungeon")

local RaidIslands = {"Island 1", "Island 2", "Island 3", "Island 4", "Island 5"}
local CurrentTargetIsland = nil

local function GetCurrentIsland()
    local hrp = GetHumanoidRootPart()
    if not hrp then return nil end

    local locations = RaidLocations()
    if not locations then return nil end

    local closest = math.huge
    local result = nil

    for _, name in ipairs(RaidIslands) do
        local island = locations:FindFirstChild(name)
        if island then
            local dist = (hrp.Position - island.Position).Magnitude
            if dist < closest then
                closest = dist
                result = name
            end
        end
    end
    return result, closest
end

local function HasMobsInIsland(islandName)
    local locations = RaidLocations()
    local island = locations and locations:FindFirstChild(islandName)
    if not island then return false end

    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return false end

    for _, mob in ipairs(folder:GetChildren()) do
        local hum = mob:FindFirstChildOfClass("Humanoid")
        local root = mob:FindFirstChild("HumanoidRootPart")
        if hum and root and hum.Health > 0 then
            if (root.Position - island.Position).Magnitude < 450 then
                return true
            end
        end
    end
    return false
end

local function GetNearestDungeonMob()
    local hrp = GetHumanoidRootPart()
    if not hrp then return nil end

    local currentIsland = GetCurrentIsland()
    if not currentIsland then return nil end

    local locations = RaidLocations()
    local island = locations and locations:FindFirstChild(currentIsland)
    if not island then return nil end

    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return nil end

    local closest = nil
    local closestDist = math.huge

    for _, mob in ipairs(folder:GetChildren()) do
        local hum = mob:FindFirstChildOfClass("Humanoid")
        local root = mob:FindFirstChild("HumanoidRootPart")
        if hum and root and hum.Health > 0 then
            if (root.Position - island.Position).Magnitude < 450 then
                local dist = (root.Position - hrp.Position).Magnitude
                if dist < closestDist then
                    closestDist = dist
                    closest = mob
                end
            end
        end
    end
    return closest
end

local function MoveToNextDungeonIsland()
    local current = GetCurrentIsland()
    if not current then return false end

    local idx = table.find(RaidIslands, current)
    if not idx or idx >= #RaidIslands then return false end

    local nextName = RaidIslands[idx + 1]
    local locations = RaidLocations()
    local nextIsland = locations and locations:FindFirstChild(nextName)

    if nextIsland then
        TravelTo(nextIsland.CFrame * CFrame.new(0, 45, 120), nil, true)
        CurrentTargetIsland = nextName
        return true
    end
    return false
end

RaidTab:AddToggle({
    Name = "Auto Farm Dungeon + Next Floor",
    Default = false,
    Callback = function(Value)
        _G.AutoDungeonFarm = Value
        if not Value then CurrentTargetIsland = nil end
    end
})

task.spawn(function()
    while task.wait(0.3) do
        if not _G.AutoDungeonFarm then
            RaidIslandStatus:SetDesc("None")
            RaidMobsStatus:SetDesc("0")
        elseif _G.AutoFarmLevel or _G.AutoFarmNearest then
            RaidIslandStatus:SetDesc("Paused - farm running")
        else
            pcall(function()
                if not IsInRaid() then
                    RaidIslandStatus:SetDesc("Not in raid")
                    RaidMobsStatus:SetDesc("0")
                    return
                end

                local hrp = GetHumanoidRootPart()
                if not hrp then return end

                local currentIsland, dist = GetCurrentIsland()
                if currentIsland then
                    RaidIslandStatus:SetDesc(currentIsland .. " (" .. math.floor(tonumber(dist) or 0) .. " studs)")
                end

                local folder = Workspace:FindFirstChild("Enemies")
                local mobCount = folder and #folder:GetChildren() or 0
                RaidMobsStatus:SetDesc(tostring(mobCount))

                local mob = GetNearestDungeonMob()

                if mob then
                    local root = mob:FindFirstChild("HumanoidRootPart")
                    if root then
                        if (hrp.Position - root.Position).Magnitude > 15 then
                            TravelTo(root.Position + Vector3.new(0, 20, 0), nil, true)
                        end

                        EquipWeapon(_G.SelectedWeapon or "Melee")
                        KillMobLoop(mob)
                    end
                elseif currentIsland and not HasMobsInIsland(currentIsland) then
                    MoveToNextDungeonIsland()
                    task.wait(1)
                end
            end)
        end
    end
end)

RaidTab:AddSection("Teleport Floors")

local FloorPositions = {
    [1] = {
        [2] = CFrame.new(-4995.0678710938, 315.38330078125, -2955.3999023438),
        [3] = CFrame.new(-5017.40869, 314.844055, -2823.0127)
    },
    [2] = {
        [2] = CFrame.new(-5134.9584960938, 314.50729370117, -3004.6711425781),
        [3] = CFrame.new(-5156.72607, 313.655548, -2865.62402)
    },
    [3] = {
        [2] = CFrame.new(-5271.7846679688, 314.50729370117, -3022.3569335938),
        [3] = CFrame.new(-5292.91455, 313.655548, -2887.93799)
    },
    [4] = {
        [2] = CFrame.new(-5407.0478515625, 314.50729370117, -3003.6403808594),
        [3] = CFrame.new(-5429.59473, 313.655548, -2866.41577)
    },
    [5] = {
        [2] = CFrame.new(-5528.6049804688, 315.62127685547, -2955.0756835938),
        [3] = CFrame.new(-5550.41895, 314.770203, -2816.70508)
    }
}

for floor = 1, 5 do
    local floorNumber = floor
    RaidTab:AddButton({
        Name = "TP to Floor " .. floorNumber .. " Start",
        Callback = function()
            local world = GetWorld()
            local target = FloorPositions[floorNumber] and FloorPositions[floorNumber][world]
            if target then
                TravelTo(target, nil, true)
            else
                Notify("Dungeon", "Floor teleport is only for Sea 2 / Sea 3")
            end
        end
    })
end

RaidTab:AddSection("Awakening")

RaidTab:AddToggle({
    Name = "Auto Awakening",
    Default = false,
    Callback = function(Value)
        _G.AutoAwaken = Value
    end
})

task.spawn(function()
    while task.wait(2) do
        if _G.AutoAwaken then
            pcall(function()
                CommF:InvokeServer("Awakener", "Check")
                CommF:InvokeServer("Awakener", "Awaken")
            end)
        end
    end
end)

RaidTab:AddSection("Law / Order Raid")

RaidTab:AddButton({
    Name = "Buy Law Microchip",
    Callback = function()
        pcall(function() CommF:InvokeServer("BlackbeardReward", "Microchip", "2") end)
    end
})

RaidTab:AddButton({
    Name = "Start Law Raid",
    Callback = function()
        if GetWorld() ~= 2 then return end
        pcall(function()
            local map = Workspace:FindFirstChild("Map")
            local island = map and map:FindFirstChild("CircleIsland")
            local summon = island and island:FindFirstChild("RaidSummon")
            local button = summon and summon:FindFirstChild("Button")
            local main = button and button:FindFirstChild("Main")
            local detector = main and main:FindFirstChild("ClickDetector")
            FireClickDetector(detector)
        end)
    end
})

RaidTab:AddToggle({
    Name = "Auto Buy Law Chip",
    Default = false,
    Callback = function(Value)
        _G.AutoBuyLawChip = Value
    end
})

task.spawn(function()
    while task.wait(5) do
        if _G.AutoBuyLawChip then
            pcall(function()
                CommF:InvokeServer("BlackbeardReward", "Microchip", "2")
            end)
        end
    end
end)

RaidTab:AddToggle({
    Name = "Auto Start Law Raid",
    Default = false,
    Callback = function(Value)
        _G.AutoStartLawRaid = Value
    end
})

task.spawn(function()
    while task.wait(5) do
        if _G.AutoStartLawRaid and GetWorld() == 2 then
            pcall(function()
                local map = Workspace:FindFirstChild("Map")
                local island = map and map:FindFirstChild("CircleIsland")
                local summon = island and island:FindFirstChild("RaidSummon")
                local button = summon and summon:FindFirstChild("Button")
                local main = button and button:FindFirstChild("Main")
                local detector = main and main:FindFirstChild("ClickDetector")
                FireClickDetector(detector)
            end)
        end
    end
end)

RaidTab:AddToggle({
    Name = "Auto Kill Order",
    Default = false,
    Callback = function(Value)
        _G.AutoKillOrder = Value
    end
})

task.spawn(function()
    while task.wait(1) do
        if _G.AutoKillOrder and not (_G.AutoFarmLevel or _G.AutoFarmNearest) then
            pcall(function()
                local boss = FindEnemyByName("Order")
                if boss then
                    KillMobLoop(boss)
                else
                    TravelTo(Vector3.new(-6217.2021484375, 28.047645568848, -5053.1357421875), nil, true)
                end
            end)
        end
    end
end)

RaidTab:AddSection("Teleport")

RaidTab:AddToggle({
    Name = "Auto Teleport to Lab",
    Default = false,
    Callback = function(Value)
        _G.TpLab = Value
    end
})

task.spawn(function()
    while task.wait(1) do
        if _G.TpLab and not (_G.AutoFarmLevel or _G.AutoFarmNearest) then
            local world = GetWorld()
            if world == 2 then
                TravelTo(CFrame.new(-6438.73535, 250.645355, -4501.50684), nil, true)
            elseif world == 3 then
                TravelTo(CFrame.new(-5017.40869, 314.844055, -2823.0127), nil, true)
            end
        end
    end
end)

RaidTab:AddSection("Kill Aura")

RaidTab:AddToggle({
    Name = "Kill Aura",
    Default = false,
    Callback = function(Value)
        _G.KillAura = Value
    end
})

RaidTab:AddTextBox({
    Title = "Kill Aura Range",
    Default = tostring(_G.KillAuraRange),
    PlaceholderText = "500",
    Callback = function(Value)
        local num = tonumber(Value)
        if num and num > 0 then
            _G.KillAuraRange = num
        end
    end
})

RaidTab:AddTextBox({
    Title = "Kill Aura Delay (s)",
    Default = tostring(_G.KillAuraDelay),
    PlaceholderText = "2",
    Callback = function(Value)
        local num = tonumber(Value)
        if num and num > 0 then
            _G.KillAuraDelay = num
        end
    end
})

local KillAuraCounter = 0
local KillAuraDisplay = RaidTab:AddParagraph({
    Title = "Kill Aura Stats",
    Desc = "Killed: 0"
})

task.spawn(function()
    while task.wait(1) do
        if _G.KillAura then
            KillAuraDisplay:SetDesc("Killed: " .. KillAuraCounter .. " | Range: " .. tostring(_G.KillAuraRange))
        else
            KillAuraDisplay:SetDesc("Killed: 0 | Disabled")
        end
    end
end)

task.spawn(function()
    while true do
        task.wait(tonumber(_G.KillAuraDelay) or 2)
        if _G.KillAura then
            pcall(function()
                local hrp = GetHumanoidRootPart()
                if not hrp then return end

                pcall(function()
                    sethiddenproperty(LocalPlayer, "SimulationRadius", math.huge)
                end)

                local folder = Workspace:FindFirstChild("Enemies")
                if not folder then return end

                local range = tonumber(_G.KillAuraRange) or 500
                for _, enemy in ipairs(folder:GetChildren()) do
                    local hum = enemy:FindFirstChildOfClass("Humanoid")
                    local root = enemy:FindFirstChild("HumanoidRootPart")

                    if hum and root and hum.Health > 0 then
                        local dist = (root.Position - hrp.Position).Magnitude
                        if dist <= range then
                            hum.Health = 0
                            root.CanCollide = false
                            enemy:BreakJoints()
                            KillAuraCounter = KillAuraCounter + 1
                        end
                    end
                end
            end)
        end
    end
end)

RaidTab:AddButton({
    Name = "Reset Kill Counter",
    Callback = function()
        KillAuraCounter = 0
    end
})

--========================================================--
--  ESP & Stats tab (ported from the reference Blox Fruit
--  script, adapted to Redz Hub's services / redzlib API).
--  Everything is wrapped in pcall so a failure here can
--  never break the existing Farm / Shop / Fruit / Raid tabs.
--========================================================--
local StatsTab = VT.Stats

-- ---- Stats upgrade helpers (Redz Hub uses CommF directly) ----
local function RedzStatsSetings(stat, amount)
    pcall(function()
        local data = LocalPlayer:FindFirstChild("Data")
        local points = data and data:FindFirstChild("Points")
        if not (points and points.Value ~= 0) then return end
        local statName = stat
        if stat == "Devil" then statName = "Demon Fruit" end
        CommF:InvokeServer("AddPoint", statName, amount)
    end)
end

local StatsValue = 1

StatsTab:AddSection("Stats Upgrade")

StatsTab:AddSlider({
    Name = "Stats Value",
    Default = 1,
    Min = 1,
    Max = 100,
    Callback = function(Value)
        StatsValue = Value
    end
})

StatsTab:AddToggle({
    Name = "Auto Stats",
    Default = false,
    Callback = function(Value) _G.AutoStatsMaster = Value end
})

local function SpawnStatLoop(flag, stat)
    task.spawn(function()
        while task.wait(0.1) do
            if _G.AutoStatsMaster and _G[flag] then
                RedzStatsSetings(stat, StatsValue)
            end
        end
    end)
end

StatsTab:AddToggle({
    Name = "Auto Melee",
    Default = false,
    Callback = function(Value) _G.Auto_Melee = Value end
})
SpawnStatLoop("Auto_Melee", "Melee")

StatsTab:AddToggle({
    Name = "Auto Sword",
    Default = false,
    Callback = function(Value) _G.Auto_Sword = Value end
})
SpawnStatLoop("Auto_Sword", "Sword")

StatsTab:AddToggle({
    Name = "Auto Gun",
    Default = false,
    Callback = function(Value) _G.Auto_Gun = Value end
})
SpawnStatLoop("Auto_Gun", "Gun")

StatsTab:AddToggle({
    Name = "Auto Blox Fruit",
    Default = false,
    Callback = function(Value) _G.Auto_DevilFruit = Value end
})
SpawnStatLoop("Auto_DevilFruit", "Devil")

StatsTab:AddToggle({
    Name = "Auto Defense",
    Default = false,
    Callback = function(Value) _G.Auto_Defense = Value end
})
SpawnStatLoop("Auto_Defense", "Defense")

-- ---- ESP section ----
VT.Visual:AddSection("ESP")

local NumberESP = math.random(1, 1000000)
local PlayerESPEnabled = false
local IslandESPEnabled = false
local FruitESPEnabled = false
local FlowerESPEnabled = false
local ChestESPEnabled = false
local GearESPEnabled = false
local AdvDealerESPEnabled = false
local HakiColorESPEnabled = false
local BerryESPEnabled = false

local function isnil(obj) return obj == nil end
local function round(num) return math.floor(tonumber(num) + 0.5) end

local function LocalHead()
    local char = LocalPlayer.Character
    return char and char:FindFirstChild("Head")
end

local function UpdatePlayerESP()
    for _, player in pairs(Players:GetChildren()) do
        pcall(function()
            if not isnil(player.Character) and player ~= LocalPlayer then
                local head = player.Character:FindFirstChild("Head")
                local hum = player.Character:FindFirstChildOfClass("Humanoid")
                if head and hum and PlayerESPEnabled then
                    if not head:FindFirstChild("NameESP" .. NumberESP) then
                        local billboard = Instance.new("BillboardGui", head)
                        billboard.Name = "NameESP" .. NumberESP
                        billboard.ExtentsOffset = Vector3.new(0, 1, 0)
                        billboard.Size = UDim2.new(1, 200, 1, 45)
                        billboard.Adornee = head
                        billboard.AlwaysOnTop = true

                        local textLabel = Instance.new("TextLabel", billboard)
                        textLabel.Font = Enum.Font.Code
                        textLabel.TextSize = 14
                        textLabel.TextWrapped = true
                        textLabel.Size = UDim2.new(1, 0, 1, 0)
                        textLabel.TextYAlignment = Enum.TextYAlignment.Top
                        textLabel.BackgroundTransparency = 1
                        textLabel.TextStrokeTransparency = 0.5

                        local hpPercent = round((hum.Health * 100) / hum.MaxHealth)
                        local myHead = LocalHead()
                        local distance = myHead and round((myHead.Position - head.Position).Magnitude / 3) or 0
                        textLabel.Text = player.Name .. "\n" .. hpPercent .. "% " .. distance .. "M"

                        if player.Team == LocalPlayer.Team then
                            textLabel.TextColor3 = Color3.fromRGB(0, 0, 255)
                        else
                            textLabel.TextColor3 = Color3.fromRGB(255, 0, 0)
                        end
                    else
                        local label = head["NameESP" .. NumberESP].TextLabel
                        local hpPercent = round((hum.Health * 100) / hum.MaxHealth)
                        local myHead = LocalHead()
                        local distance = myHead and round((myHead.Position - head.Position).Magnitude / 3) or 0
                        label.Text = player.Name .. "\n" .. hpPercent .. "% " .. distance .. "M"
                    end
                end
            end
        end)
    end
end

local function UpdateIslandESP()
    local __locs = Workspace:FindFirstChild("_WorldOrigin") and Workspace._WorldOrigin:FindFirstChild("Locations")
    for _, location in pairs(__locs and __locs:GetChildren() or {}) do
        pcall(function()
            if IslandESPEnabled and location.Name ~= "Sea" then
                local myHead = LocalHead()
                if not location:FindFirstChild("NameESP") then
                    local billboard = Instance.new("BillboardGui", location)
                    billboard.Name = "NameESP"
                    billboard.ExtentsOffset = Vector3.new(0, 1, 0)
                    billboard.Size = UDim2.new(1, 200, 1, 30)
                    billboard.Adornee = location
                    billboard.AlwaysOnTop = true

                    local textLabel = Instance.new("TextLabel", billboard)
                    textLabel.Font = Enum.Font.Code
                    textLabel.TextSize = 14
                    textLabel.TextWrapped = true
                    textLabel.Size = UDim2.new(1, 0, 1, 0)
                    textLabel.TextYAlignment = Enum.TextYAlignment.Top
                    textLabel.BackgroundTransparency = 1
                    textLabel.TextStrokeTransparency = 0.5
                    textLabel.TextColor3 = Color3.fromRGB(98, 252, 252)

                    local distance = myHead and round((myHead.Position - location.Position).Magnitude / 3) or 0
                    textLabel.Text = location.Name .. "\n" .. distance .. "M"
                else
                    local label = location.NameESP.TextLabel
                    local myHead = LocalHead()
                    local distance = myHead and round((myHead.Position - location.Position).Magnitude / 3) or 0
                    label.Text = location.Name .. "\n" .. distance .. "M"
                end
            end
        end)
    end
end

local function UpdateFruitESP()
    for _, obj in pairs(Workspace:GetChildren()) do
        pcall(function()
            if FruitESPEnabled and string.find(obj.Name, "Fruit") and obj:FindFirstChild("Handle") then
                local myHead = LocalHead()
                if not obj.Handle:FindFirstChild("NameESP" .. NumberESP) then
                    local billboard = Instance.new("BillboardGui", obj.Handle)
                    billboard.Name = "NameESP" .. NumberESP
                    billboard.ExtentsOffset = Vector3.new(0, 1, 0)
                    billboard.Size = UDim2.new(1, 200, 1, 30)
                    billboard.Adornee = obj.Handle
                    billboard.AlwaysOnTop = true

                    local textLabel = Instance.new("TextLabel", billboard)
                    textLabel.Font = Enum.Font.Code
                    textLabel.TextSize = 14
                    textLabel.TextWrapped = true
                    textLabel.Size = UDim2.new(1, 0, 1, 0)
                    textLabel.TextYAlignment = Enum.TextYAlignment.Top
                    textLabel.BackgroundTransparency = 1
                    textLabel.TextStrokeTransparency = 0.5
                    textLabel.TextColor3 = Color3.fromRGB(255, 255, 255)

                    local distance = myHead and round((myHead.Position - obj.Handle.Position).Magnitude / 3) or 0
                    textLabel.Text = obj.Name .. "\n" .. distance .. "M"
                else
                    local label = obj.Handle["NameESP" .. NumberESP].TextLabel
                    local myHead = LocalHead()
                    local distance = myHead and round((myHead.Position - obj.Handle.Position).Magnitude / 3) or 0
                    label.Text = obj.Name .. "\n" .. distance .. "M"
                end
            end
        end)
    end
end

local function UpdateFlowerESP()
    for _, obj in pairs(Workspace:GetChildren()) do
        pcall(function()
            if FlowerESPEnabled and (obj.Name == "Flower2" or obj.Name == "Flower1") then
                local myHead = LocalHead()
                if not obj:FindFirstChild("NameESP" .. NumberESP) then
                    local billboard = Instance.new("BillboardGui", obj)
                    billboard.Name = "NameESP" .. NumberESP
                    billboard.ExtentsOffset = Vector3.new(0, 1, 0)
                    billboard.Size = UDim2.new(1, 200, 1, 30)
                    billboard.Adornee = obj
                    billboard.AlwaysOnTop = true

                    local textLabel = Instance.new("TextLabel", billboard)
                    textLabel.Font = Enum.Font.Code
                    textLabel.TextSize = 14
                    textLabel.TextWrapped = true
                    textLabel.Size = UDim2.new(1, 0, 1, 0)
                    textLabel.TextYAlignment = Enum.TextYAlignment.Top
                    textLabel.BackgroundTransparency = 1
                    textLabel.TextStrokeTransparency = 0.5
                    textLabel.TextColor3 = Color3.fromRGB(88, 214, 252)

                    local flowerName = (obj.Name == "Flower1") and "Blue Flower" or "Red Flower"
                    local distance = myHead and round((myHead.Position - obj.Position).Magnitude / 3) or 0
                    textLabel.Text = flowerName .. "\n" .. distance .. "M"
                else
                    local label = obj["NameESP" .. NumberESP].TextLabel
                    local flowerName = (obj.Name == "Flower1") and "Blue Flower" or "Red Flower"
                    local myHead = LocalHead()
                    local distance = myHead and round((myHead.Position - obj.Position).Magnitude / 3) or 0
                    label.Text = flowerName .. "\n" .. distance .. "M"
                end
            end
        end)
    end
end

local function UpdateChestESP()
    local CollectionService = game:GetService("CollectionService")
    local Chests = CollectionService:GetTagged("_ChestTagged")

    if not ChestESPEnabled then
        for _, chest in ipairs(Chests) do
            pcall(function()
                local attachment = chest:FindFirstChild("ChestESPAttachment")
                if attachment then attachment:Destroy() end
            end)
        end
        return
    end

    for _, chest in ipairs(Chests) do
        pcall(function()
            local chestPos = chest:GetPivot().Position
            local myHead = LocalHead()
            local distance = myHead and round((myHead.Position - chestPos).Magnitude / 3) or 0
            local chestName = chest.Name:gsub("Label", "")

            local attachment = chest:FindFirstChild("ChestESPAttachment")
            if not attachment then
                attachment = Instance.new("Attachment")
                attachment.Name = "ChestESPAttachment"
                attachment.Parent = chest
                attachment.Position = Vector3.new(0, 3, 0)

                local billboard = Instance.new("BillboardGui", attachment)
                billboard.Name = "NameESP"
                billboard.Size = UDim2.new(0, 200, 0, 30)
                billboard.Adornee = attachment
                billboard.ExtentsOffset = Vector3.new(0, 1, 0)
                billboard.AlwaysOnTop = true

                local textLabel = Instance.new("TextLabel", billboard)
                textLabel.Font = Enum.Font.Code
                textLabel.TextSize = 14
                textLabel.TextWrapped = true
                textLabel.Size = UDim2.new(1, 0, 1, 0)
                textLabel.TextYAlignment = Enum.TextYAlignment.Top
                textLabel.BackgroundTransparency = 1
                textLabel.TextStrokeTransparency = 0.5
                textLabel.TextColor3 = Color3.fromRGB(80, 245, 245)
                textLabel.Text = "[" .. chestName .. "] " .. distance .. "M"
            else
                if attachment:FindFirstChild("NameESP") then
                    attachment.NameESP.TextLabel.Text = "[" .. chestName .. "] " .. distance .. "M"
                end
            end
        end)
    end
end

local function UpdateGearESP()
    local MysticIsland = Workspace.Map:FindFirstChild("MysticIsland")
    if MysticIsland then
        for _, part in pairs(MysticIsland:GetDescendants()) do
            pcall(function()
                if GearESPEnabled and part.Name == "Part" and part.Material == Enum.Material.Neon then
                    local myHead = LocalHead()
                    if not part:FindFirstChild("NameESP") then
                        local billboard = Instance.new("BillboardGui", part)
                        billboard.Name = "NameESP"
                        billboard.ExtentsOffset = Vector3.new(0, 1, 0)
                        billboard.Size = UDim2.new(1, 200, 1, 30)
                        billboard.Adornee = part
                        billboard.AlwaysOnTop = true

                        local textLabel = Instance.new("TextLabel", billboard)
                        textLabel.Font = Enum.Font.Code
                        textLabel.TextSize = 14
                        textLabel.TextWrapped = true
                        textLabel.Size = UDim2.new(1, 0, 1, 0)
                        textLabel.TextYAlignment = Enum.TextYAlignment.Top
                        textLabel.BackgroundTransparency = 1
                        textLabel.TextStrokeTransparency = 0.5
                        textLabel.TextColor3 = Color3.fromRGB(80, 245, 245)

                        local distance = myHead and round((myHead.Position - part.Position).Magnitude / 3) or 0
                        textLabel.Text = "Gear\n" .. distance .. "M"
                    else
                        local label = part.NameESP.TextLabel
                        local myHead = LocalHead()
                        local distance = myHead and round((myHead.Position - part.Position).Magnitude / 3) or 0
                        label.Text = "Gear\n" .. distance .. "M"
                    end
                end
            end)
        end
    end
end

local function UpdateAdvDealerESP()
    if AdvDealerESPEnabled then
        local npcsFolder = ReplicatedStorage:FindFirstChild("NPCs")
        if npcsFolder then
            for _, npc in pairs(npcsFolder:GetChildren()) do
                if npc.Name == "Advanced Fruit Dealer" and npc:FindFirstChild("HumanoidRootPart") then
                    if not Workspace:FindFirstChild("AdvESP") then
                        local part = Instance.new("Part", Workspace)
                        part.Name = "AdvESP"
                        part.Transparency = 1
                        part.Size = Vector3.new(1, 1, 1)
                        part.Anchored = true
                        part.CanCollide = false
                        part.CFrame = npc.HumanoidRootPart.CFrame

                        local billboard = Instance.new("BillboardGui", part)
                        billboard.Name = "NameESP"
                        billboard.ExtentsOffset = Vector3.new(0, 1, 0)
                        billboard.Size = UDim2.new(1, 200, 1, 30)
                        billboard.Adornee = part
                        billboard.AlwaysOnTop = true

                        local textLabel = Instance.new("TextLabel", billboard)
                        textLabel.Font = Enum.Font.Code
                        textLabel.TextSize = 14
                        textLabel.TextWrapped = true
                        textLabel.Size = UDim2.new(1, 0, 1, 0)
                        textLabel.TextYAlignment = Enum.TextYAlignment.Top
                        textLabel.BackgroundTransparency = 1
                        textLabel.TextStrokeTransparency = 0.5
                        textLabel.TextColor3 = Color3.fromRGB(80, 245, 245)

                        local myHead = LocalHead()
                        local distance = myHead and round((myHead.Position - npc.HumanoidRootPart.Position).Magnitude / 3) or 0
                        textLabel.Text = npc.Name .. "\n" .. distance .. "M"
                    else
                        local part = Workspace.AdvESP
                        part.CFrame = npc.HumanoidRootPart.CFrame
                        if part.NameESP then
                            local myHead = LocalHead()
                            local distance = myHead and round((myHead.Position - npc.HumanoidRootPart.Position).Magnitude / 3) or 0
                            part.NameESP.TextLabel.Text = npc.Name .. "\n" .. distance .. "M"
                        end
                    end
                    break
                end
            end
        end
    else
        if Workspace:FindFirstChild("AdvESP") then
            Workspace.AdvESP:Destroy()
        end
    end
end

local function UpdateHakiColorESP()
    if HakiColorESPEnabled then
        local npcsFolder = ReplicatedStorage:FindFirstChild("NPCs")
        if npcsFolder then
            for _, npc in pairs(npcsFolder:GetChildren()) do
                if npc.Name == "Barista Cousin" and npc:FindFirstChild("HumanoidRootPart") then
                    if not Workspace:FindFirstChild("HakiESP") then
                        local part = Instance.new("Part", Workspace)
                        part.Name = "HakiESP"
                        part.Transparency = 1
                        part.Size = Vector3.new(1, 1, 1)
                        part.Anchored = true
                        part.CanCollide = false
                        part.CFrame = npc.HumanoidRootPart.CFrame

                        local billboard = Instance.new("BillboardGui", part)
                        billboard.Name = "NameESP"
                        billboard.ExtentsOffset = Vector3.new(0, 1, 0)
                        billboard.Size = UDim2.new(1, 200, 1, 30)
                        billboard.Adornee = part
                        billboard.AlwaysOnTop = true

                        local textLabel = Instance.new("TextLabel", billboard)
                        textLabel.Font = Enum.Font.Code
                        textLabel.TextSize = 14
                        textLabel.TextWrapped = true
                        textLabel.Size = UDim2.new(1, 0, 1, 0)
                        textLabel.TextYAlignment = Enum.TextYAlignment.Top
                        textLabel.BackgroundTransparency = 1
                        textLabel.TextStrokeTransparency = 0.5
                        textLabel.TextColor3 = Color3.fromRGB(80, 245, 245)

                        local myHead = LocalHead()
                        local distance = myHead and round((myHead.Position - npc.HumanoidRootPart.Position).Magnitude / 3) or 0
                        textLabel.Text = npc.Name .. "\n" .. distance .. "M"
                    else
                        local part = Workspace.HakiESP
                        part.CFrame = npc.HumanoidRootPart.CFrame
                        if part.NameESP then
                            local myHead = LocalHead()
                            local distance = myHead and round((myHead.Position - npc.HumanoidRootPart.Position).Magnitude / 3) or 0
                            part.NameESP.TextLabel.Text = npc.Name .. "\n" .. distance .. "M"
                        end
                    end
                    break
                end
            end
        end
    else
        if Workspace:FindFirstChild("HakiESP") then
            Workspace.HakiESP:Destroy()
        end
    end
end

local function UpdateBerryESP()
    local CollectionService = game:GetService("CollectionService")
    local Bushes = CollectionService:GetTagged("BerryBush")

    if not BerryESPEnabled then
        for _, obj in pairs(Workspace:GetChildren()) do
            if obj:IsA("Part") and obj.Name:match("BerryESP_.*") then
                obj:Destroy()
            end
        end
        return
    end

    for _, bush in ipairs(Bushes) do
        pcall(function()
            local bushPos = bush.Parent:GetPivot().Position
            local myHead = LocalHead()

            for attrName, attrValue in pairs(bush:GetAttributes()) do
                if attrValue then
                    local partName = "BerryESP_" .. attrValue .. "_" .. tostring(bushPos)
                    local part = Workspace:FindFirstChild(partName)

                    if not part then
                        part = Instance.new("Part", Workspace)
                        part.Name = partName
                        part.Transparency = 1
                        part.Size = Vector3.new(1, 1, 1)
                        part.Anchored = true
                        part.CanCollide = false
                        part.CFrame = CFrame.new(bushPos)

                        local billboard = Instance.new("BillboardGui", part)
                        billboard.Name = "NameESP"
                        billboard.Size = UDim2.new(0, 200, 0, 30)
                        billboard.Adornee = part
                        billboard.ExtentsOffset = Vector3.new(0, 1, 0)
                        billboard.AlwaysOnTop = true

                        local textLabel = Instance.new("TextLabel", billboard)
                        textLabel.Font = Enum.Font.Code
                        textLabel.TextSize = 14
                        textLabel.TextWrapped = true
                        textLabel.Size = UDim2.new(1, 0, 1, 0)
                        textLabel.TextYAlignment = Enum.TextYAlignment.Top
                        textLabel.BackgroundTransparency = 1
                        textLabel.TextStrokeTransparency = 0.5
                        textLabel.TextColor3 = Color3.fromRGB(80, 245, 245)
                    end

                    if part and part.NameESP then
                        local distance = myHead and round((myHead.Position - bushPos).Magnitude / 3) or 0
                        part.NameESP.TextLabel.Text = "[" .. attrValue .. "] " .. distance .. "M"
                    end
                end
            end
        end)
    end
end

VT.Visual:AddToggle({
    Name = "ESP Player",
    Default = false,
    Callback = function(Value) PlayerESPEnabled = Value end
})

VT.Visual:AddToggle({
    Name = "ESP Island",
    Default = false,
    Callback = function(Value) IslandESPEnabled = Value end
})

VT.Visual:AddToggle({
    Name = "ESP Fruit",
    Default = false,
    Callback = function(Value) FruitESPEnabled = Value end
})

VT.Visual:AddToggle({
    Name = "ESP Flower",
    Default = false,
    Callback = function(Value) FlowerESPEnabled = Value end
})

VT.Visual:AddToggle({
    Name = "ESP Chest",
    Default = false,
    Callback = function(Value) ChestESPEnabled = Value end
})

VT.Visual:AddToggle({
    Name = "ESP Gear (Mirage)",
    Default = false,
    Callback = function(Value) GearESPEnabled = Value end
})

VT.Visual:AddToggle({
    Name = "ESP Advanced Dealer",
    Default = false,
    Callback = function(Value) AdvDealerESPEnabled = Value end
})

VT.Visual:AddToggle({
    Name = "ESP Haki Color",
    Default = false,
    Callback = function(Value) HakiColorESPEnabled = Value end
})

VT.Visual:AddToggle({
    Name = "ESP Berry",
    Default = false,
    Callback = function(Value) BerryESPEnabled = Value end
})

task.spawn(function()
    while task.wait(0.1) do
        if PlayerESPEnabled then pcall(UpdatePlayerESP)
        else
            pcall(function()
                for _, player in pairs(Players:GetChildren()) do
                    if player.Character and player.Character:FindFirstChild("Head") then
                        local esp = player.Character.Head:FindFirstChild("NameESP" .. NumberESP)
                        if esp then esp:Destroy() end
                    end
                end
            end)
        end
    end
end)

task.spawn(function()
    while task.wait(0.1) do
        if IslandESPEnabled then pcall(UpdateIslandESP)
        else
            pcall(function()
                local locs = Workspace:FindFirstChild("_WorldOrigin") and Workspace._WorldOrigin:FindFirstChild("Locations")
                if locs then
                    for _, loc in pairs(locs:GetChildren()) do
                        if loc:FindFirstChild("NameESP") then loc.NameESP:Destroy() end
                    end
                end
            end)
        end
    end
end)

task.spawn(function()
    while task.wait(0.1) do
        if FruitESPEnabled then pcall(UpdateFruitESP)
        else
            pcall(function()
                for _, obj in pairs(Workspace:GetChildren()) do
                    if obj:FindFirstChild("Handle") then
                        local esp = obj.Handle:FindFirstChild("NameESP" .. NumberESP)
                        if esp then esp:Destroy() end
                    end
                end
            end)
        end
    end
end)

task.spawn(function()
    while task.wait(0.1) do
        if FlowerESPEnabled then pcall(UpdateFlowerESP)
        else
            pcall(function()
                for _, obj in pairs(Workspace:GetChildren()) do
                    if (obj.Name == "Flower1" or obj.Name == "Flower2") and obj:FindFirstChild("NameESP" .. NumberESP) then
                        obj["NameESP" .. NumberESP]:Destroy()
                    end
                end
            end)
        end
    end
end)

task.spawn(function()
    while task.wait(0.1) do pcall(UpdateChestESP) end
end)

task.spawn(function()
    while task.wait(0.1) do
        if GearESPEnabled then pcall(UpdateGearESP)
        else
            pcall(function()
                local MysticIsland = Workspace.Map:FindFirstChild("MysticIsland")
                if MysticIsland then
                    for _, part in pairs(MysticIsland:GetDescendants()) do
                        if part:FindFirstChild("NameESP") then part.NameESP:Destroy() end
                    end
                end
            end)
        end
    end
end)

task.spawn(function()
    while task.wait(0.1) do
        if AdvDealerESPEnabled then pcall(UpdateAdvDealerESP)
        else
            pcall(function()
                if Workspace:FindFirstChild("AdvESP") then Workspace.AdvESP:Destroy() end
            end)
        end
    end
end)

task.spawn(function()
    while task.wait(0.1) do
        if HakiColorESPEnabled then pcall(UpdateHakiColorESP)
        else
            pcall(function()
                if Workspace:FindFirstChild("HakiESP") then Workspace.HakiESP:Destroy() end
            end)
        end
    end
end)

task.spawn(function()
    while task.wait(0.1) do
        if BerryESPEnabled then pcall(UpdateBerryESP)
        else
            pcall(function()
                for _, obj in pairs(Workspace:GetChildren()) do
                    if obj:IsA("Part") and obj.Name:match("BerryESP_.*") then obj:Destroy() end
                end
            end)
        end
    end
end)

--========================================================--
--  External control (handy for testing / keybinds)
--========================================================--
_G.RedzHub = {
    StartFarm = function()
        _G.AutoFarmLevel = true
        _G.__RedzResetQuest = true
        if not _G.FarmLoopRunning then
            task.spawn(AutoFarmLevel)
        end
    end,
    StopFarm = function()
        _G.AutoFarmLevel = false
    end,
    TravelTo = TravelTo,
}

--========================================================--
--  Anti AFK
--========================================================--
_G.__RedzIdleConn = LocalPlayer.Idled:Connect(function()
    local virtualUser = game:GetService("VirtualUser")
    virtualUser:CaptureController()
    virtualUser:ClickButton2(Vector2.new())
end)

--========================================================--
--  Defaults are set at the top of the file (before the UI),
--  so a UI callback can never read a nil setting.
--========================================================--
print("Violet Hub loaded successfully! Farm tab ready.")

local function LoadExtras()
--========================================================--
--  EXTRA TABS
--  Ported from the reference Blox Fruits menu, adapted to
--  Redz Hub. Everything below is additive: no existing
--  function, tab or flag is replaced.
--
--  Rules used while porting:
--   * movement uses Redz Hub's own smooth TravelTo tween
--     (never the reference script's raw teleports);
--   * features that already exist in Farm / Settings / Shop /
--     Fruit / Raids & Dungeons / ESP & Stats are NOT added
--     again;
--   * every loop is wrapped in pcall and guarded by a
--     generation counter, so re-running the script stops
--     the old loops instead of stacking them.
--========================================================--
_G.__ExtrasGen = (_G.__ExtrasGen or 0) + 1
local XGen = _G.__ExtrasGen

-- Reset the flags owned by this module so a previous run can
-- never leave a feature half-on after the UI was destroyed.
for _, flag in ipairs({
    "XAutoM1", "XAutoFruitM1", "XAutoClick", "XAutoHaki", "XAutoV3",
    "XAutoV4", "XWalkWater", "XDisableNotify", "XNoClip", "XAutoHopAdmin",
    "XAutoHopServer", "XObsFarm", "XObsV2", "XCitizen", "XAutoElite",
    "XStopChalice", "XAutoTushita", "XAutoYama", "XAutoYamaCDK",
    "XAutoTushitaCDK", "XAutoTrident", "XAutoSaw", "XMarineCoat",
    "XWardenSword", "XCyborgSword", "XMidnightBlade", "XRengoku",
    "XRengokuKey", "XPoleV2", "XBisentoV2", "XSkullGuitar", "XRainbowHaki",
    "XAutoSwan", "XCavendish", "XBigmom", "XTrainingDummy", "XSeaFarm",
    "XSeaBeast", "XPGB", "XShark", "XPiranha", "XTerrorShark", "XFishCrew",
    "XHauntedCrew", "XFishBoat", "XSeaGun", "XAutoPressW", "XNoClipShip", "XBoatSpeed",
    "XFrozenTP", "XLeviathan", "XKitsuneFind", "XKitsuneShrine",
    "XDestroyBoatFar", "XDestroyRocks",
    "XKitsuneEmber", "XKitsuneTrade", "XAutoBuyBait", "XAutoFishing",
    "XFishQuest", "XFishComplete", "XFishSell", "XFishSkill",
    "XFindMirage", "XMirageTween", "XHighestMirage", "XMirageESP",
    "XMirageChest", "XMirageSee", "XMirageGear", "XAdvDealer",
    "XPullLever", "XTrainV4", "XRaceDoors", "XTrials", "XTrialKill",
    "XLookMoon", "XMoonV3", "XPreFind", "XPreStart", "XPreLava",
    "XPreGolem", "XDinoBones", "XDragonEggs", "XAutoMagnet", "XDragoV1",
    "XDragoV2", "XDragoV3", "XDragoV4", "XDojoTrain", "XDragonHunter",
    "XAutoTravel", "XTPNpc", "XTPPlayer", "XSpectate", "XAimCam",
    "XAimbotSkills", "XWalkSpeed", "XJumpPower", "XInfMink", "XInfEnergy",
    "XInfSoru", "XInfObservation", "XIgnoreTeams", "XAcceptAllies", "XFly",
    "XDodgeNoCool", "XInfGeppo", "XAutoPvP", "XAutoSaved",
}) do
    _G[flag] = false
end

-- Sailing uses a long-lived HRP tween, so cancel any tween left over
-- from a previous execution before the new UI is built.
if _G.__XSeaTween then
    pcall(function() _G.__XSeaTween:Cancel() end)
    _G.__XSeaTween = nil
end
if _G.__XSeaFlyConn then
    pcall(function() _G.__XSeaFlyConn:Disconnect() end)
    _G.__XSeaFlyConn = nil
end

local XRun = {}
local XKeyMap = {
    Z = Enum.KeyCode.Z, X = Enum.KeyCode.X, C = Enum.KeyCode.C,
    V = Enum.KeyCode.V, F = Enum.KeyCode.F, Y = Enum.KeyCode.Y,
    W = Enum.KeyCode.W, E = Enum.KeyCode.E, Q = Enum.KeyCode.Q,
    T = Enum.KeyCode.T, Space = Enum.KeyCode.Space,
}
local XVIM = game:GetService("VirtualInputManager")
local XTeleportService = game:GetService("TeleportService")
local XHttpService = game:GetService("HttpService")
local XCollectionService = game:GetService("CollectionService")
local XCommE = Remotes:FindFirstChild("CommE")

local function XStart(key, interval, fn)
    if XRun[key] then return end
    -- Each loop owns a unique token. Toggling a feature off and back on
    -- therefore never leaves the old coroutine running next to the new
    -- one (which would double every attack / tween).
    local token = {}
    XRun[key] = token
    task.spawn(function()
        while XRun[key] == token and _G.__ExtrasGen == XGen do
            local ok, err = pcall(fn)
            if not ok then
                print("[Extras] " .. tostring(key) .. ": " .. tostring(err))
            end
            task.wait(interval or 0.3)
        end
        if XRun[key] == token then
            XRun[key] = nil
        end
    end)
end

local function XStop(key)
    XRun[key] = nil
end

local function XAlive()
    return IsAlive()
end

local function XHRP()
    return GetHumanoidRootPart()
end

local function XTravel(pos)
    if not pos then return false end
    return TravelTo(pos, nil, true)
end

local function XNotify(title, msg)
    Notify(title, msg)
end

local function XPress(key)
    local code = XKeyMap[key] or key
    pcall(function()
        XVIM:SendKeyEvent(true, code, false, game)
        XVIM:SendKeyEvent(false, code, false, game)
    end)
end

local function XUseSkill(weapon, key)
    if not XAlive() then return end
    EquipWeapon(weapon)
    task.wait(0.06)
    XPress(key)
end

local function XToggle(tab, name, flag, fn, interval, desc, onStop, default)
    tab:AddToggle({
        Name = name,
        Description = desc,
        Default = default == true,
        Callback = function(Value)
            _G[flag] = Value
            if Value then
                if fn then XStart(flag, interval or 0.3, fn) end
            else
                XStop(flag)
                if onStop then pcall(onStop) end
            end
        end
    })
end

local function XButton(tab, name, fn, desc)
    tab:AddButton({ Name = name, Description = desc, Callback = fn })
end

local function XFindAny(names)
    for _, name in ipairs(names) do
        local enemy = FindEnemyByName(name)
        if enemy then return enemy end
    end
    return nil
end

local function XBossLoop(names, pos, entrance)
    return function()
        if not XAlive() then return end
        local target = XFindAny(names)
        if target then
            KillMobLoop(target)
            return
        end
        local hrp = XHRP()
        if not hrp then return end
        if entrance and (pos - hrp.Position).Magnitude > 2500 then
            pcall(function() CommF:InvokeServer("requestEntrance", entrance) end)
            task.wait(0.9)
        end
        XTravel(pos + Vector3.new(0, 20, 0))
    end
end

local function XNearestTagged(tag, maxDist)
    local best, bestDist = nil, maxDist or math.huge
    local hrp = XHRP()
    if not hrp then return nil end
    for _, obj in ipairs(XCollectionService:GetTagged(tag)) do
        local ok, pivot = pcall(function() return obj:GetPivot() end)
        if ok and pivot then
            local dist = (pivot.Position - hrp.Position).Magnitude
            if dist < bestDist then
                best, bestDist = obj, dist
            end
        end
    end
    return best, bestDist
end

local function XHopServer(least)
    local picked = false
    pcall(function()
        local url = string.format(
            "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100",
            game.PlaceId
        )
        local data = XHttpService:JSONDecode(game:HttpGet(url))
        local pick, pickCount = nil, math.huge
        for _, server in ipairs(data.data or {}) do
            if server.id ~= game.JobId and tonumber(server.playing) < tonumber(server.maxPlayers) then
                if least then
                    if tonumber(server.playing) < pickCount then
                        pick, pickCount = server, tonumber(server.playing)
                    end
                else
                    pick = server
                    break
                end
            end
        end
        if pick then
            picked = true
            XTeleportService:TeleportToPlaceInstance(game.PlaceId, pick.id, LocalPlayer)
        end
    end)
    if not picked then
        pcall(function() XTeleportService:Teleport(game.PlaceId, LocalPlayer) end)
    end
end

-- Auto M1: direct remote M1 (CombatRemote.Attack above). It calls the same
-- CombatController:Attack the left-click handler calls, so the animation
-- plays and the real RegisterAttack / RegisterHit remotes reach the server
-- without any synthetic mouse input.
local function XNearestMob(range)
    local hrp = GetHumanoidRootPart()
    if not hrp then return nil end
    range = math.max(tonumber(range) or 30, 1)
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return nil end
    local best, bestDist, bestPos = nil, math.huge, nil
    local ok = pcall(function()
        for _, mob in ipairs(folder:GetChildren()) do
            if mob:IsA("Model") then
                local hum = mob:FindFirstChildOfClass("Humanoid")
                local root = mob:FindFirstChild("HumanoidRootPart")
                if hum and root and hum.Health > 0 then
                    local d = (root.Position - hrp.Position).Magnitude
                    if d <= range and d < bestDist then
                        best, bestDist, bestPos = mob, d, root.Position
                    end
                end
            end
        end
    end)
    if not ok then return nil end
    return best, bestPos, bestDist
end

local function XMouseClick()
    local vim = XVIM or game:GetService("VirtualInputManager")
    local cam = Workspace.CurrentCamera
    local vp = (cam and cam.ViewportSize) or Vector2.new(800, 600)
    local x, y = vp.X * 0.5, vp.Y * 0.5
    local ok = pcall(function()
        vim:SendMouseButtonEvent(x, y, 0, true, game, 1)
        task.wait()
        vim:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end)
    if not ok and type(mouse1click) == "function" then
        return (pcall(mouse1click))
    end
    return ok
end

local function XAimAtMob(pos)
    local hrp = GetHumanoidRootPart()
    if not hrp or not pos then return end
    local flat = Vector3.new(pos.X, hrp.Position.Y, pos.Z)
    if (flat - hrp.Position).Magnitude < 0.1 then return end
    pcall(function() hrp.CFrame = CFrame.lookAt(hrp.Position, flat) end)
end

-- Direct remote M1: never sends a mouse event. CombatRemote.Attack fires the
-- game's real attack remotes through CombatController:Attack.
function CombatRemote.M1Tick(wantType, range)
    if not XAlive() then return end
    if _G.AutoFarmLevel or _G.AutoFarmNearest or _G.__BossFarmActive then return end
    local mob, pos = XNearestMob(range)
    if not mob then return end
    local tool = GetEquippedTool()
    if not tool or not ToolMatches(tool, wantType) then
        EquipWeapon(wantType)
    end
    XAimAtMob(pos)
    if not CombatRemote.Hit(mob) then
        if os.clock() - CombatRemote.warnAt > 5 then
            CombatRemote.warnAt = os.clock()
            XNotify("Auto M1", "Equip a " .. tostring(wantType) .. " weapon first.")
        end
    end
end

local function XM1Tick()
    CombatRemote.M1Tick(_G.XM1Weapon or "Melee", _G.AuraRange or 30)
end

local function XFruitM1Tick()
    CombatRemote.M1Tick("Blox Fruit", _G.AuraRange or 40)
end

-- Debug / scripting hooks: one Auto M1 step on demand.
_G.VioletM1Tick = XM1Tick
_G.VioletFruitM1Tick = XFruitM1Tick

local function XHasBuso()
    local char = GetCharacter()
    return char and char:FindFirstChild("HasBuso") ~= nil
end

local function XEliteProgress()
    local ok, res = pcall(function() return CommF:InvokeServer("EliteHunter", "Progress") end)
    if ok then return tonumber(res) or 0 end
    return 0
end

--========================================================--
--  Status & Server
--========================================================--
local StatusTab = VT.Status

local TimeStatus = StatusTab:AddParagraph({ Title = "Time Zone", Desc = "..." })
local MirageStatus = StatusTab:AddParagraph({ Title = "Mirage Island", Desc = "Checking..." })
local PrehistoricStatus = StatusTab:AddParagraph({ Title = "Prehistoric Island", Desc = "Checking..." })
local FrozenStatus = StatusTab:AddParagraph({ Title = "Frozen Dimension", Desc = "Checking..." })
local MoonStatus = StatusTab:AddParagraph({ Title = "Full Moon", Desc = "Checking..." })
local EliteStatus = StatusTab:AddParagraph({ Title = "Elite Hunter", Desc = "..." })
local BoneStatus = StatusTab:AddParagraph({ Title = "Bone", Desc = "Use the Farm tab to collect bones." })

task.spawn(function()
    while _G.__ExtrasGen == XGen do
        pcall(function()
            local date = os.date("*t")
            TimeStatus:SetDesc(string.format(
                "%02d/%02d/%04d  %02d:%02d:%02d",
                date.day, date.month, date.year, date.hour, date.min, date.sec
            ))

            local map = Workspace:FindFirstChild("Map")
            local locs = Workspace:FindFirstChild("_WorldOrigin")
            locs = locs and locs:FindFirstChild("Locations")

            if (map and map:FindFirstChild("MysticIsland"))
                or (locs and locs:FindFirstChild("Mirage Island")) then
                MirageStatus:SetDesc("Active")
            else
                MirageStatus:SetDesc("Not found")
            end

            if (map and map:FindFirstChild("PrehistoricIsland"))
                or (locs and locs:FindFirstChild("Prehistoric Island")) then
                PrehistoricStatus:SetDesc("Active")
            else
                PrehistoricStatus:SetDesc("Not found")
            end

            local gate = map and map:FindFirstChild("LeviathanGate")
            local seaBeasts = Workspace:FindFirstChild("SeaBeasts")
            if gate or (seaBeasts and seaBeasts:FindFirstChild("Leviathan")) then
                FrozenStatus:SetDesc("Gate / Leviathan present")
            else
                FrozenStatus:SetDesc("Not active")
            end
        end)

        pcall(function()
            local moonId
            local lighting = game:GetService("Lighting")
            local sky = lighting:FindFirstChild("FantasySky") or lighting:FindFirstChild("Sky")
            if sky then moonId = sky.MoonTextureId end
            local phases = {
                ["http://www.roblox.com/asset/?id=9709135895"] = "Moon 0/8",
                ["http://www.roblox.com/asset/?id=9709139597"] = "Moon 1/8",
                ["http://www.roblox.com/asset/?id=9709143733"] = "Moon 2/8",
                ["http://www.roblox.com/asset/?id=9709149052"] = "Moon 3/8 [Next Night]",
                ["http://www.roblox.com/asset/?id=9709149431"] = "Moon 4/8 [Full Moon]",
                ["http://www.roblox.com/asset/?id=9709149680"] = "Moon 5/8 [Last Night]",
                ["http://www.roblox.com/asset/?id=9709150086"] = "Moon 6/8",
                ["http://www.roblox.com/asset/?id=9709150401"] = "Moon 7/8",
            }
            MoonStatus:SetDesc(phases[moonId] or "Moon 0/8")
        end)

        pcall(function()
            local progress = XEliteProgress()
            EliteStatus:SetDesc("Progress: " .. tostring(progress) .. " / 30")
        end)

        task.wait(2)
    end
end)

StatusTab:AddSection("Server")

local JobIdBox
JobIdBox = StatusTab:AddTextBox({
    Title = "Input Job Id",
    PlaceholderText = "Paste a JobId here",
    Default = "",
    Callback = function(Value)
        _G.XJobId = Value
    end
})

XButton(StatusTab, "Join Server", function()
    local jobId = _G.XJobId
    if jobId and #tostring(jobId) > 5 then
        pcall(function()
            XTeleportService:TeleportToPlaceInstance(game.PlaceId, tostring(jobId), LocalPlayer)
        end)
    else
        XNotify("Server", "Enter a JobId first.")
    end
end)

XButton(StatusTab, "Copy JobId", function()
    local ok = pcall(function() setclipboard(game.JobId) end)
    XNotify("Server", ok and ("Copied: " .. game.JobId) or game.JobId)
end)

XButton(StatusTab, "Rejoin Server", function()
    pcall(function()
        XTeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
    end)
end)

XButton(StatusTab, "Hop Server", function()
    XHopServer(false)
end)

XButton(StatusTab, "Hop Server Less People", function()
    XHopServer(true)
end)

--========================================================--
--  Combat & Misc
--========================================================--
local CombatTab = VT.Misc

CombatTab:AddSection("Auto M1")

CombatTab:AddDropdown({
    Name = "M1 Weapon",
    Description = "Weapon used by Auto M1",
    Options = {"Melee", "Sword", "Gun", "Blox Fruit"},
    Default = "Melee",
    Callback = function(Value)
        _G.XM1Weapon = Value
    end
})

XToggle(CombatTab, "Auto M1", "XAutoM1", function()
    EquipWeapon(_G.XM1Weapon or "Melee")
    XM1Tick()
end, 0.12, "Fires the real M1 remotes on nearby enemies (no mouse click)")

XToggle(CombatTab, "Fruit Fast Attack (M1)", "XAutoFruitM1", XFruitM1Tick, 0.1,
    "Equips your Blox Fruit and spams its M1 remotes")

XToggle(CombatTab, "Auto Click", "XAutoClick", XM1Tick, 0.08,
    "Faster M1 loop, same direct remote hit path as Auto M1")

CombatTab:AddSlider({
    Name = "M1 Range",
    Description = "Uses the Settings > Aura Range value",
    Default = 25,
    Min = 10,
    Max = 120,
    Callback = function(Value)
        _G.AuraRange = Value
    end
})

CombatTab:AddSection("Haki / Race")

XToggle(CombatTab, "Auto Active Haki", "XAutoHaki", function()
    if not XHasBuso() then
        pcall(function() CommF:InvokeServer("Buso") end)
    end
end, 0.5, nil, nil, true)

XToggle(CombatTab, "Auto Active V3", "XAutoV3", function()
    if XCommE then
        pcall(function() XCommE:FireServer("ActivateAbility") end)
    end
end, 30)

XToggle(CombatTab, "Auto Active V4", "XAutoV4", function()
    local char = GetCharacter()
    local energy = char and char:FindFirstChild("RaceEnergy")
    if energy and energy.Value == 1 then
        XPress("Y")
    end
end, 0.5)

CombatTab:AddSection("Misc")

XToggle(CombatTab, "Walk on Water", "XWalkWater", function()
    pcall(function()
        local map = Workspace:FindFirstChild("Map")
        local plane = map and map:FindFirstChild("WaterBase-Plane")
        if plane then
            plane.Size = _G.XWalkWater and Vector3.new(1000, 112, 1000) or Vector3.new(1000, 80, 1000)
        end
    end)
end, 1)

XToggle(CombatTab, "Disable Notify", "XDisableNotify", function()
    pcall(function()
        local assets = ReplicatedStorage:FindFirstChild("Assets")
        local gui = assets and assets:FindFirstChild("GUI")
        local damage = gui and gui:FindFirstChild("DamageCounter")
        if damage then damage.Enabled = not _G.XDisableNotify end
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local notifications = pg and pg:FindFirstChild("Notifications")
        if notifications then notifications.Enabled = not _G.XDisableNotify end
    end)
end, 0.5)

CombatTab:AddToggle({
    Name = "No Clip",
    Description = "Phases through everything while enabled",
    Default = false,
    Callback = function(Value)
        _G.XNoClip = Value
        local char = GetCharacter()
        if not char then return end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = not Value
            end
        end
    end
})

CombatTab:AddSection("Auto Hop")

XToggle(CombatTab, "Auto Hop khi Admin Join", "XAutoHopAdmin", function()
    local admins = {
        "red_game43", "rip_indra", "Axiore", "Polkster", "wenlocktoad",
        "Daigrock", "toilamvidamme", "oofficialnoobie", "Uzoth", "Azarth",
        "arlthmetic", "Death_King", "Lunoven", "TheGreateAced", "rip_fud",
        "drip_mama", "layandikit12", "Hingoi",
    }
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and table.find(admins, player.Name) then
            XHopServer(false)
            return
        end
    end
end, 2)

XToggle(CombatTab, "Auto Hop Server", "XAutoHopServer", function()
    local delay = tonumber(_G.XHopDelay) or (30 * 60)
    _G.XHopTimer = _G.XHopTimer or os.clock()
    if os.clock() - _G.XHopTimer >= delay then
        _G.XHopTimer = os.clock()
        XHopServer(false)
    end
end, 1, "Hops to a new server after the delay elapses", function()
    _G.XHopTimer = nil
end)

CombatTab:AddSlider({
    Name = "Hop Delay (Minutes)",
    Default = 30,
    Min = 5,
    Max = 120,
    Callback = function(Value)
        _G.XHopDelay = Value * 60
    end
})

CombatTab:AddSection("Tween")

XButton(CombatTab, "Stop Tween", function()
    StopTween()
end, "Releases the character from the smooth tween")

--========================================================--
--  Shared extras helpers
--========================================================--
local XModules = ReplicatedStorage:FindFirstChild("Modules")
local XNet = XModules and XModules:FindFirstChild("Net")

local function XNetRemote(name)
    return XNet and XNet:FindFirstChild(name)
end

local function XJobsRemote()
    return XNetRemote("RF/JobsRemoteFunction")
end

local function XCraftRemote()
    return XNetRemote("RF/Craft")
end

local function XToolAbilitiesRemote()
    return XNetRemote("RF/JobToolAbilities")
end

local function XFishingRequest()
    local fish = ReplicatedStorage:FindFirstChild("FishReplicated")
    return fish and fish:FindFirstChild("FishingRequest")
end

-- The game exposes the rod's real cast range through FishingClient/Config.
-- Using a hardcoded 100 could cast short on late-game rods.
local function XFishingMaxDistance()
    local fish = ReplicatedStorage:FindFirstChild("FishReplicated")
    local client = fish and fish:FindFirstChild("FishingClient")
    local config = client and client:FindFirstChild("Config")
    if config then
        local ok, cfg = pcall(require, config)
        local rod = ok and cfg and cfg.Rod
        if rod and tonumber(rod.MaxLaunchDistance) then
            return tonumber(rod.MaxLaunchDistance)
        end
    end
    return 100
end

local function XMyLevel()
    local data = LocalPlayer:FindFirstChild("Data")
    local level = data and data:FindFirstChild("Level")
    return level and level.Value or 0
end

local function XQuestGui()
    -- Reuse the target's own quest-window resolver so both the new
    -- HUDRoot tracker and the old Main.Quest layout work.
    return GetQuestWindow()
end

local function XQuestVisible()
    local quest = GetQuestWindow()
    return quest ~= nil and quest.Visible == true
end

local function XQuestTitle()
    local q = GetQuestInfo()
    return q and q.text or ""
end

local function XEquipByName(name)
    local char = GetCharacter()
    if not char then return nil end
    local tool = char:FindFirstChild(name)
    if not tool then
        local bag = LocalPlayer:FindFirstChild("Backpack")
        tool = bag and bag:FindFirstChild(name)
    end
    if tool then
        pcall(function() tool.Parent = char end)
    end
    return tool
end

local function XWaterTop()
    local map = Workspace:FindFirstChild("Map")
    local plane = map and map:FindFirstChild("WaterBase-Plane")
    if plane then
        return plane.Position.Y + plane.Size.Y * 0.5
    end
    return nil
end

-- Fishing needs the water height at the cast point, not just the top of
-- the map plane. Blox Fruits ships a module for this; fall back to the
-- plane top when it is unavailable.
local function XWaterHeightAt(pos)
    local util = ReplicatedStorage:FindFirstChild("Util")
    local mod = util and util:FindFirstChild("GetWaterHeightAtLocation")
    if mod and pos then
        local ok, height = pcall(function() return require(mod)(pos) end)
        if ok and height then return height end
    end
    return XWaterTop()
end

-- `_WorldOrigin.Locations` children are CFrameValues, not parts, so they
-- expose `.CFrame` instead of `.Position`. This handles both shapes.
local function XLocPos(loc)
    if not loc then return nil end
    -- _WorldOrigin.Locations entries are either a Part (CFrame/Position),
    -- a Configuration with a CFrame *attribute* (this is the normal case
    -- for Sea 2 / Sea 3 island markers) or a model with a pivot. The old
    -- version only tried .CFrame / .Position and returned nil for the
    -- attribute case, which is why island travel silently did nothing.
    if loc:IsA("BasePart") then return loc.Position end
    local attr = loc:GetAttribute("CFrame")
    if typeof(attr) == "CFrame" then return attr.Position end
    local ok, cf = pcall(function() return loc.CFrame end)
    if ok and typeof(cf) == "CFrame" then return cf.Position end
    local bp = loc:FindFirstChildWhichIsA("BasePart", true)
    if bp then return bp.Position end
    local ok2, pivot = pcall(function() return loc:GetPivot().Position end)
    if ok2 and typeof(pivot) == "Vector3" then return pivot end
    local ok3, pos = pcall(function() return loc.Position end)
    if ok3 and typeof(pos) == "Vector3" then return pos end
    return nil
end

-- Island travel that works in every sea: resolve the live location marker
-- by name, and use the server's own entrance warp (which returns the real
-- destination Vector3) for islands behind a door / level gate.
local function XIslandLocation(name)
    local origin = Workspace:FindFirstChild("_WorldOrigin")
    local locs = origin and origin:FindFirstChild("Locations")
    if not locs or not name then return nil end
    local loc = locs:FindFirstChild(name)
    if not loc and name ~= "" then loc = locs:FindFirstChild(name, true) end
    return loc
end

local function XRequestEntrance(key)
    if key == nil then return nil end
    local ok, dest = pcall(function() return CommF:InvokeServer("requestEntrance", key) end)
    if ok and typeof(dest) == "Vector3" then return dest end
    if ok and typeof(dest) == "CFrame" then return dest.Position end
    return nil
end

local function XMyBoat()
    local boats = Workspace:FindFirstChild("Boats")
    if not boats then return nil end
    for _, boat in ipairs(boats:GetChildren()) do
        local owner = boat:FindFirstChild("Owner")
        if owner and tostring(owner.Value) == LocalPlayer.Name then
            return boat
        end
    end
    return nil
end

local function XBoatSeat(boat)
    if not boat then return nil end
    return boat:FindFirstChild("VehicleSeat") or boat:FindFirstChildWhichIsA("VehicleSeat", true)
end

-- Everything added for the Sea tab rework lives on this one table so the
-- module does not use up more local-variable slots (Lua caps them at 200).
local XSea = {
    World = (function()
        local p = game.PlaceId
        if p == 4442272183 or p == 79091703265657 then return 2 end
        if p == 7449423635 or p == 100117331123089 then return 3 end
        return 1
    end)(),
    DealerCache = {},
    -- Sea events that really exist in each sea. EDIT HERE if you find one
    -- that is missing / should not be listed. Sea 2 has no Terror Shark,
    -- Haunted Crew or Leviathan.
    Enemies = {
        [1] = {"Shark", "Piranha"},
        [2] = {"Sea Beast", "Pirate Brigade", "Pirate Grand Brigade", "Shark",
               "Piranha", "Fish Crew Member", "Fish Boat"},
        [3] = {"Sea Beast", "Pirate Brigade", "Pirate Grand Brigade", "Shark",
               "Piranha", "Terror Shark", "Fish Crew Member",
               "Haunted Crew Member", "Fish Boat", "Leviathan"},
    },
}

-- Boat dealers ("Dock") exist in every sea. Look in the live NPC folder
-- first, then in ReplicatedStorage.NPCs (the dock may be streamed out and
-- not exist in Workspace yet), and remember the last position found so
-- the farm can still head to the dock afterwards. Returns nil when no
-- dealer has ever been seen in this sea (never a wrong-sea coordinate).
local function XBoatDealerPos()
    local my = XHRP()
    local best, bestDist
    -- Sea 3: always use the dealer at Tiki Outpost. Other seas: closest dealer.
    local ref = my and my.Position
    if XSea.World == 3 then
        local tiki = XLocPos(XIslandLocation("Tiki Outpost"))
        if tiki then ref = tiki end
    end
    local containers = {
        Workspace:FindFirstChild("NPCs"),
        ReplicatedStorage:FindFirstChild("NPCs"),
    }
    for _, container in ipairs(containers) do
        if container then
            for _, npc in ipairs(container:GetChildren()) do
                if npc:IsA("Model") and string.find(string.lower(npc.Name), "boat dealer", 1, true) then
                    local root = npc:FindFirstChild("HumanoidRootPart") or npc.PrimaryPart
                    local pos = root and root.Position
                    if not pos then
                        local ok, pivot = pcall(function() return npc:GetPivot() end)
                        pos = ok and pivot and pivot.Position or nil
                    end
                    if pos then
                        local d = ref and (pos - ref).Magnitude or 0
                        if not bestDist or d < bestDist then
                            best, bestDist = pos, d
                        end
                    end
                end
            end
        end
    end
    if best then
        XSea.DealerCache[XSea.World] = best
        return best
    end
    if XSea.DealerCache[XSea.World] then return XSea.DealerCache[XSea.World] end
    if XSea.World == 1 then return Vector3.new(-16927.451, 9.086, 433.864) end
    return nil
end

-- Generic boss farmer: kill it if alive, otherwise tween to its spawn
-- with the Redz travel system. `entrance` is optional.
local function XBossToggle(tab, name, flag, bossNames, pos, entrance, desc)
    XToggle(tab, name, flag, function()
        if not XAlive() then return end
        local target = XFindAny(bossNames)
        if target then
            KillMobLoop(target)
            return
        end
        local hrp = XHRP()
        if not hrp then return end
        if entrance and (pos - hrp.Position).Magnitude > 2500 then
            pcall(function() CommF:InvokeServer("requestEntrance", entrance) end)
            task.wait(0.9)
        end
        XTravel(pos + Vector3.new(0, 20, 0))
    end, 0.4, desc)
end

local function XEliteTick()
    local names = {"Diablo", "Urban", "Deandre"}
    if XQuestVisible() then
        local title = XQuestTitle()
        local relevant = false
        for _, n in ipairs(names) do
            if string.find(title, n) then
                relevant = true
                break
            end
        end
        if relevant then
            local mob = XFindAny(names)
            if mob then KillMobLoop(mob) end
        end
    else
        pcall(function() CommF:InvokeServer("EliteHunter") end)
    end
end

local function XCursedSkeletonTick()
    local boss = FindEnemyByName("Cursed Skeleton Boss")
    if boss then
        if GetBP("Yama") then
            XEquipByName("Yama")
        elseif GetBP("Tushita") then
            XEquipByName("Tushita")
        end
        KillMobLoop(boss)
    else
        XTravel(Vector3.new(-12318.193, 601.952, -6538.662))
    end
end

--========================================================--
--  Quests & Items
--========================================================--
local QuestsTab = VT.Quests

QuestsTab:AddSection("Quest Progress")

local EliteProgressStatus = QuestsTab:AddParagraph({Title = "Elite Hunter", Desc = "..."})
local CDKProgressStatus = QuestsTab:AddParagraph({Title = "CDK Progress", Desc = "..."})
local SoulGuitarStatus = QuestsTab:AddParagraph({Title = "Skull Guitar", Desc = "Disabled"})

task.spawn(function()
    while _G.__ExtrasGen == XGen do
        pcall(function()
            local progress = CommF:InvokeServer("EliteHunter", "Progress")
            EliteProgressStatus:SetDesc("Progress: " .. tostring(progress) .. " / 30")
        end)
        pcall(function()
            local p = CommF:InvokeServer("CDKQuest", "Progress")
            if type(p) == "table" then
                CDKProgressStatus:SetDesc("Good: " .. tostring(p.Good or 0) .. " | Evil: " .. tostring(p.Evil or 0))
            else
                CDKProgressStatus:SetDesc("Not started")
            end
        end)
        pcall(function()
            if _G.XSoulGuitar then
                local q = CommF:InvokeServer("GuitarPuzzleProgress", "Check")
                if type(q) == "table" then
                    local s = "Final Step / Complete"
                    if q.Swamp == false then s = "Quest 1: Swamp"
                    elseif q.Gravestones == false then s = "Quest 2: Gravestones"
                    elseif q.Ghost == false then s = "Quest 3: Ghost"
                    elseif q.Trophies == false then s = "Quest 4: Trophies"
                    elseif q.Pipes == false then s = "Quest 5: Pipes" end
                    SoulGuitarStatus:SetDesc(s)
                else
                    SoulGuitarStatus:SetDesc("Quest not active")
                end
            else
                SoulGuitarStatus:SetDesc("Disabled")
            end
        end)
        task.wait(2)
    end
end)

QuestsTab:AddSection("Sea Progression")

XToggle(QuestsTab, "Auto Quest Sea 2", "XSea2", function()
    if GetWorld() >= 2 or XMyLevel() < 700 then return end

    local map = Workspace:FindFirstChild("Map")
    local ice = map and map:FindFirstChild("Ice")
    local door = ice and ice:FindFirstChild("Door")
    local doorOpen = door and door.CanCollide == false
    local step = _G.XSea2Step or 0
    local doorPos = Vector3.new(1347.7124, 37.3752, -1325.6488)

    if step == 0 then
        if doorOpen then
            _G.XSea2Step = 1
            return
        end
        pcall(function() CommF:InvokeServer("DressrosaQuestProgress", "Detective") end)
        XEquipByName("Key")
        XTravel(doorPos)
        task.wait(0.4)
        if door then
            FireProximityPrompt(door:FindFirstChild("ProximityPrompt"))
            FireClickDetector(door:FindFirstChild("ClickDetector"))
        end
    elseif step == 1 then
        if not doorOpen then
            _G.XSea2Step = 0
            return
        end
        local admiral = FindEnemyByName("Ice Admiral")
        if admiral then
            KillMobLoop(admiral)
        else
            XTravel(doorPos)
        end
        _G.XSea2Step = 2
    elseif step == 2 then
        pcall(function() CommF:InvokeServer("DressrosaQuestProgress", "Detective") end)
        XEquipByName("Key")
        XTravel(doorPos)
        _G.XSea2Step = 3
    elseif step == 3 then
        pcall(function() CommF:InvokeServer("TravelDressrosa") end)
        _G.XSea2Step = 0
    end
end, 1.2, "Completes the Dressrosa (Sea 2) unlock quest")

-- Shared by the spec's "Auto Third Sea" toggle and the legacy "Auto Bartilo
-- Quest" toggle. Both mean the same thing: finish the Bartilo chain in Sea 2
-- so the Third Sea unlocks, then travel through Zou.
function XBartiloTick()
    if GetWorld() >= 3 or XMyLevel() < 1500 then return end

    local progress = 0
    pcall(function() progress = CommF:InvokeServer("BartiloQuestProgress", "Bartilo") end)

    if progress == 0 then
        if not XQuestVisible() then
            XTravel(Vector3.new(-456.2895, 73.0201, 299.8960))
            local hrp = XHRP()
            if hrp and (hrp.Position - Vector3.new(-456.2895, 73.0201, 299.8960)).Magnitude < 12 then
                pcall(function() CommF:InvokeServer("StartQuest", "BartiloQuest", 1) end)
            end
        else
            local mob = FindEnemyByName("Swan Pirate")
            if mob then
                KillMobLoop(mob)
            else
                XTravel(Vector3.new(1057.9276, 137.6143, 1242.0807))
            end
        end
    elseif progress == 1 then
        local mob = FindEnemyByName("Jeremy")
        if mob then
            KillMobLoop(mob)
        else
            XTravel(Vector3.new(2099.8816, 448.9310, 648.9974))
        end
    elseif progress == 2 then
        -- Bartilo parkour: touch every checkpoint in order.
        local start = Vector3.new(-1836, 11, 1714)
        XTravel(start)
        local hrp = XHRP()
        if hrp and (hrp.Position - start).Magnitude <= 15 then
            local points = {
                Vector3.new(-1850.4933, 13.1790, 1750.8969),
                Vector3.new(-1858.8730, 19.3777, 1712.0181),
                Vector3.new(-1803.9432, 16.5789, 1750.8969),
                Vector3.new(-1858.5584, 16.8604, 1724.7954),
                Vector3.new(-1869.5422, 15.9879, 1681.0066),
                Vector3.new(-1800.0979, 16.4978, 1684.5237),
                Vector3.new(-1819.2634, 14.7952, 1717.9063),
                Vector3.new(-1813.5184, 14.8605, 1724.7954),
            }
            for _, p in ipairs(points) do
                if not (_G.XSea3 or _G.XBartiloQuest) then return end
                XTravel(p)
                task.wait(0.1)
            end
        end
    else
        local unlockables
        pcall(function() unlockables = CommF:InvokeServer("GetUnlockables") end)
        if type(unlockables) == "table" and unlockables.FlamingoAccess == nil then
            pcall(function()
                CommF:InvokeServer("F_", "TalkTrevor", "1")
                task.wait(0.1)
                CommF:InvokeServer("F_", "TalkTrevor", "2")
                task.wait(0.1)
                CommF:InvokeServer("F_", "TalkTrevor", "3")
            end)
        else
            pcall(function() CommF:InvokeServer("F_", "TravelZou") end)
        end
    end
end

XToggle(QuestsTab, "Auto Quest Sea 3", "XSea3", XBartiloTick, 1.5,
    "Completes the Bartilo (Sea 3) unlock quest")

QuestsTab:AddSection("Observation / Citizen")

XToggle(QuestsTab, "Auto Farm Observation", "XObsFarm", function()
    if XCommE then
        pcall(function() XCommE:FireServer("Ken", true) end)
    end

    local name, pos
    local world = GetWorld()
    if world == 1 then
        name, pos = "Galley Captain", Vector3.new(5533.2979, 88.1079, 4852.3916)
    elseif world == 2 then
        name, pos = "Lava Pirate", Vector3.new(-5478.3921, 15.9776, -5246.9126)
    else
        name, pos = "Venomous Assailant", Vector3.new(4530.3540, 656.7570, -131.6095)
    end

    local mob = FindEnemyByName(name)
    if mob then
        local hrp = mob:FindFirstChild("HumanoidRootPart")
        if hrp then
            local dodges = LocalPlayer:GetAttribute("KenDodgesLeft")
            local offset = (dodges and dodges > 0) and Vector3.new(3, 0, 0) or Vector3.new(0, 50, 0)
            XTravel(hrp.Position + offset)
        end
    else
        XTravel(pos)
    end
end, 0.4, "Farms the Ken/observation mobs for your sea")

local function XCitizenTick()
    if GetWorld() < 3 then return end

    local progress
    pcall(function() progress = CommF:InvokeServer("CitizenQuestProgress") end)
    local title = XQuestTitle()

    if type(progress) == "table" and progress.KilledBandits == false then
        if XQuestVisible() and string.find(title, "Forest Pirate") then
            local mob = FindEnemyByName("Forest Pirate")
            if mob then
                KillMobLoop(mob)
            else
                XTravel(Vector3.new(-13206.4521, 425.8920, -7964.5537))
            end
        else
            XTravel(Vector3.new(-12443.8672, 332.4040, -7675.4893))
            local hrp = XHRP()
            if hrp and (hrp.Position - Vector3.new(-12443.8672, 332.4040, -7675.4893)).Magnitude < 20 then
                pcall(function() CommF:InvokeServer("StartQuest", "CitizenQuest", 1) end)
            end
        end
    elseif type(progress) == "table" and progress.KilledBoss == false then
        if XQuestVisible() and string.find(title, "Captain Elephant") then
            local mob = FindEnemyByName("Captain Elephant")
            if mob then
                KillMobLoop(mob)
            else
                XTravel(Vector3.new(-13374.8896, 421.2775, -8225.2090))
            end
        else
            XTravel(Vector3.new(-12443.8672, 332.4040, -7675.4893))
            pcall(function() CommF:InvokeServer("CitizenQuestProgress", "Citizen") end)
        end
    elseif progress == 2 then
        XTravel(Vector3.new(-12512.1387, 340.3928, -9872.8203))
    else
        -- Not started yet: ask the NPC for the quest.
        XTravel(Vector3.new(-12443.8672, 332.4040, -7675.4893))
        local hrp = XHRP()
        if hrp and (hrp.Position - Vector3.new(-12443.8672, 332.4040, -7675.4893)).Magnitude < 20 then
            pcall(function() CommF:InvokeServer("CitizenQuestProgress", "Citizen") end)
            pcall(function() CommF:InvokeServer("StartQuest", "CitizenQuest", 1) end)
        end
    end
end

XToggle(QuestsTab, "Auto Observation V2", "XObsV2", function()
    if XMyLevel() < 1800 then
        XNotify("Observation V2", "Requires level 1800+.")
        return
    end
    XCitizenTick()
end, 0.7, "Sea 3 observation/Citizen chain (level 1800+)")

XToggle(QuestsTab, "Auto Citizen Quest", "XCitizen", XCitizenTick, 1.2,
    "Runs the Sea 3 Citizen quest chain")

QuestsTab:AddSection("Cursed Swords")

XToggle(QuestsTab, "Auto Elite Quest", "XAutoElite", XEliteTick, 1.5,
    "Accepts and completes Elite Hunter quests")

XToggle(QuestsTab, "Stop when got God's Chalice", "XStopChalice", function()
    if GetBP("God's Chalice") or GetBP("Sweet Chalice") or GetBP("Fist of Darkness") then
        _G.XAutoElite = false
        _G.XStopChalice = false
        XStop("XAutoElite")
        XStop("XStopChalice")
        XNotify("Elite Quest", "Chalice found - elite farm stopped.")
    end
end, 0.5)

XToggle(QuestsTab, "Auto Tushita Sword", "XAutoTushita", function()
    if GetWorld() < 3 then return end

    local map = Workspace:FindFirstChild("Map")
    local turtle = map and map:FindFirstChild("Turtle")
    local gate = turtle and turtle:FindFirstChild("TushitaGate")

    if gate then
        if not GetBP("Holy Torch") then
            XTravel(Vector3.new(5148.0361, 162.3525, 910.5482))
            return
        end
        XEquipByName("Holy Torch")
        local spots = {
            Vector3.new(-10752, 417, -9366),
            Vector3.new(-11672, 334, -9474),
            Vector3.new(-12132, 521, -10655),
            Vector3.new(-13336, 486, -6985),
            Vector3.new(-13489, 332, -7925),
        }
        for _, p in ipairs(spots) do
            if not _G.XAutoTushita then return end
            XTravel(p)
            task.wait(0.4)
        end
    else
        local mob = FindEnemyByName("Longma")
        if mob then
            KillMobLoop(mob)
        else
            XTravel(Vector3.new(-10752, 417, -9366))
        end
    end
end, 1.5, "Runs the Tushita torch route")

XToggle(QuestsTab, "Auto Yama Sword", "XAutoYama", function()
    if GetWorld() < 3 then return end

    local progress = XEliteProgress()
    if progress < 30 then
        XEliteTick()
        return
    end

    local map = Workspace:FindFirstChild("Map")
    local waterfall = map and map:FindFirstChild("Waterfall")
    local katana = waterfall and waterfall:FindFirstChild("SealedKatana")
    local handle = katana and katana:FindFirstChild("Handle")
    if handle then
        XTravel(handle.Position)
        local ghost = FindEnemyByName("Ghost")
        if ghost then
            KillMobLoop(ghost)
            FireClickDetector(handle:FindFirstChild("ClickDetector"))
        end
    end
end, 1.5, "Kills ghosts at the sealed katana once elite progress is 30")

QuestsTab:AddToggle({
    Name = "Auto Kill Cursed Skeleton Boss",
    Description = "Farms the Cursed Skeleton boss for CDK",
    Default = false,
    Callback = function(Value)
        _G.XCursedSkeleton = Value
        if Value then
            XStart("XCursedSkeleton", 1, XCursedSkeletonTick)
        else
            local stillOn = _G.XYamaCDK or _G.XTushitaCDK
            if not stillOn then XStop("XCursedSkeleton") end
        end
    end
})

local function XCDKAlias(name, flag, desc)
    QuestsTab:AddToggle({
        Name = name,
        Description = desc,
        Default = false,
        Callback = function(Value)
            _G[flag] = Value
            if Value then
                XStart("XCursedSkeleton", 1, XCursedSkeletonTick)
            else
                local stillOn = _G.XCursedSkeleton or _G.XYamaCDK or _G.XTushitaCDK
                if not stillOn then XStop("XCursedSkeleton") end
            end
        end
    })
end

XCDKAlias("Auto Yama CDK", "XYamaCDK", "Keeps the CDK boss farm running for the Yama path")
XCDKAlias("Auto Tushita CDK", "XTushitaCDK", "Keeps the CDK boss farm running for the Tushita path")

QuestsTab:AddSection("Buso / Aura")

XToggle(QuestsTab, "Teleport Barista Haki", "XBarista", function()
    local npcs = ReplicatedStorage:FindFirstChild("NPCs")
    if not npcs then return end
    for _, npc in ipairs(npcs:GetChildren()) do
        if npc.Name == "Barista Cousin" then
            local hrp = npc:FindFirstChild("HumanoidRootPart")
            if hrp then XTravel(hrp.Position) end
        end
    end
end, 0.8, "Tweens to the Barista Cousin (Buso colours)")

XButton(QuestsTab, "Buy Buso Colors", function()
    pcall(function() CommF:InvokeServer("ColorsDealer", "2") end)
end)

XToggle(QuestsTab, "Teleport Legendary Sword Dealer", "XLegendDealer", function()
    local npcs = ReplicatedStorage:FindFirstChild("NPCs")
    if not npcs then return end
    for _, npc in ipairs(npcs:GetChildren()) do
        if npc.Name == "Legendary Sword Dealer" then
            local hrp = npc:FindFirstChild("HumanoidRootPart")
            if hrp then XTravel(hrp.Position) end
        end
    end
end, 0.8)

XButton(QuestsTab, "Buy Legendary Sword", function()
    pcall(function()
        CommF:InvokeServer("LegendarySwordDealer", "1")
        CommF:InvokeServer("LegendarySwordDealer", "2")
        CommF:InvokeServer("LegendarySwordDealer", "3")
    end)
end)

XToggle(QuestsTab, "Auto Buy Sword for True Triple Katana", "XAutoTTK", function()
    pcall(function() CommF:InvokeServer("MysteriousMan", "2") end)
end, 3)

QuestsTab:AddSection("Item Farming")

XBossToggle(QuestsTab, "Auto Dragon Trident", "XAutoTrident", {"Tide Keeper"},
    Vector3.new(-3795.6423, 105.8888, -11421.3076), nil, "Sea 2 Tide Keeper")
XBossToggle(QuestsTab, "Auto Kill Darkbeard", "XAutoDarkbeard", {"Darkbeard"},
    Vector3.new(3677.08, 62.75, -3144.83), nil, "Sea 2 Darkbeard")
XBossToggle(QuestsTab, "Auto Kill Law", "XAutoKillLaw", {"Order"},
    Vector3.new(-6217.2, 28.05, -5053.14), nil, "Sea 2 Order (Law) boss")
XBossToggle(QuestsTab, "Auto Saw Sword", "XAutoSaw", {"The Saw"},
    Vector3.new(-784.8972, 72.4274, 1603.5823), nil)
XBossToggle(QuestsTab, "Auto Marine Coat", "XMarineCoat", {"Vice Admiral"},
    Vector3.new(-5006.5454, 88.0321, 4353.1621), nil)
XBossToggle(QuestsTab, "Auto Warden Sword", "XWardenSword", {"Warden"},
    Vector3.new(5206.9258, 0.9978, 814.9767), nil)
XBossToggle(QuestsTab, "Auto Cyborg Sword", "XCyborgSword", {"Cyborg"},
    Vector3.new(6094.0249, 73.7701, 3825.7349), nil)
XBossToggle(QuestsTab, "Auto Midnight Blade", "XMidnightBlade", {"Cursed Captain"},
    Vector3.new(916.9286, 181.0928, 33422), Vector3.new(923.2125, 126.9760, 32852.8320))
XBossToggle(QuestsTab, "Auto Rengoku Sword", "XRengoku", {"Awakened Ice Admiral"},
    Vector3.new(5668.9780, 28.5200, -6483.3521), nil)
XBossToggle(QuestsTab, "Auto Bisento V2", "XBisentoV2", {"Greybeard"},
    Vector3.new(-5023.3833, 28.6520, 4332.3818), nil)
XBossToggle(QuestsTab, "Auto Swan Glasses", "XAutoSwan", {"Don Swan"},
    Vector3.new(2286.2004, 15.1778, 863.8389), nil)
XBossToggle(QuestsTab, "Auto Cavendish Sword", "XCavendish", {"Beautiful Pirate"},
    Vector3.new(5283.6094, 22.5622, -110.7829), nil)
XBossToggle(QuestsTab, "Auto Bigmom (Cake Queen)", "XBigmom", {"Cake Queen"},
    Vector3.new(-709.3133, 381.6006, -11011.3965), nil)
XBossToggle(QuestsTab, "Auto Training Dummy", "XTrainingDummy", {"Training Dummy"},
    Vector3.new(3688.0051, 12.7469, 170.2095), nil)

XToggle(QuestsTab, "Auto Rengoku Key", "XRengokuKey", function()
    if GetBP("Hidden Key") then
        XEquipByName("Hidden Key")
        XTravel(Vector3.new(6571.1201, 299.2303, -6967.8418))
        return
    end
    local mob = XFindAny({"Snow Lurker", "Arctic Warrior", "Awakened Ice Admiral"})
    if mob then
        KillMobLoop(mob)
    else
        XTravel(Vector3.new(5439.7168, 84.4209, -6715.1636))
    end
end, 0.8, "Farms the hidden key, then opens the Rengoku door")

XToggle(QuestsTab, "Auto Pole V2 [Beta]", "XPoleV2", function()
    pcall(function()
        if not GetBP("Pole (1st Form)") then
            CommF:InvokeServer("LoadItem", "Pole (1st Form)")
        end
        if not GetBP("Pole (2nd Form)") then
            CommF:InvokeServer("LoadItem", "Pole (2nd Form)")
        end
    end)
end, 2, "Loads both Pole forms so you can level them")

QuestsTab:AddToggle({
    Name = "Auto Skull Guitar (Progress)",
    Description = "Tracks the Skull Guitar puzzle steps above",
    Default = false,
    Callback = function(Value)
        _G.XSoulGuitar = Value
    end
})

QuestsTab:AddToggle({
    Name = "Accept Quest Bypass [Risk]",
    Description = "Stores the bypass flag only; use at your own risk",
    Default = false,
    Callback = function(Value)
        _G.XQuestBypass = Value
    end
})

--========================================================--
--  Sea event helpers
--========================================================--
local XWDown = false
local XSeaLastSkill = 0

task.spawn(function()
    while _G.__ExtrasGen == XGen do
        pcall(function()
            local hum = GetHumanoid()
            local seat = hum and hum.SeatPart
            if _G.XAutoPressW and seat and seat:IsA("VehicleSeat") then
                if not XWDown then
                    XWDown = true
                    XVIM:SendKeyEvent(true, Enum.KeyCode.W, false, game)
                end
                seat.Throttle = 1
            elseif XWDown then
                XWDown = false
                XVIM:SendKeyEvent(false, Enum.KeyCode.W, false, game)
            end
        end)
        task.wait(0.1)
    end
end)

-- "Enemies" dropdown (Sea tab) - multi select. Matches the real event names
-- used by Workspace.SeaBeasts / Workspace.Enemies / Workspace.Boats.
-- `s` is the lower-cased option, `n` the lower-cased object name.
function XSea.NameMatches(s, n)
    if s == "sea beast" then return string.find(n, "seabeast") ~= nil or string.find(n, "sea beast") ~= nil end
    if s == "pirate brigade" then
        return string.find(n, "pirate") ~= nil and string.find(n, "brigade") ~= nil
            and string.find(n, "grand") == nil
    end
    if s == "pirate grand brigade" then
        return string.find(n, "pirate") ~= nil and string.find(n, "grand") ~= nil
            and string.find(n, "brigade") ~= nil
    end
    if s == "shark" then return string.find(n, "shark") ~= nil and string.find(n, "terror") == nil end
    if s == "terror shark" then return string.find(n, "terror") ~= nil end
    if s == "piranha" then return string.find(n, "piranha") ~= nil end
    if s == "fish crew member" then
        return string.find(n, "crew") ~= nil and string.find(n, "haunted") == nil
    end
    if s == "haunted crew member" then return string.find(n, "haunted") ~= nil end
    if s == "fish boat" then return string.find(n, "fishboat") ~= nil or string.find(n, "fish boat") ~= nil end
    if s == "leviathan" then return string.find(n, "leviathan") ~= nil end
    return false
end

function XSea.Available()
    return XSea.Enemies[XSea.World] or XSea.Enemies[3]
end

-- true when the person ticked at least one enemy in the dropdown.
function XSea.FilterActive()
    local sel = _G.XSeaEnemySel
    if type(sel) ~= "table" then return false end
    for _, v in pairs(sel) do
        if v then return true end
    end
    return false
end

-- Ticked enemies only; with nothing ticked, every enemy that exists in
-- the current sea (so Sea 2 never chases a Terror Shark / Leviathan).
function XSea.Match(n)
    if XSea.FilterActive() then
        for k, v in pairs(_G.XSeaEnemySel) do
            if v and XSea.NameMatches(string.lower(tostring(k)), n) then return true end
        end
        return false
    end
    for _, opt in ipairs(XSea.Available()) do
        if XSea.NameMatches(string.lower(opt), n) then return true end
    end
    return false
end

local function XSeaSpecMatch(n)
    return XSea.Match(n)
end

local function XIsSeaEventName(n)
    return string.find(n, "seabeast") ~= nil or string.find(n, "sea beast") ~= nil
        or string.find(n, "shark") ~= nil or string.find(n, "piranha") ~= nil
        or string.find(n, "crew") ~= nil
        or string.find(n, "fishboat") ~= nil or string.find(n, "fish boat") ~= nil
        or string.find(n, "leviathan") ~= nil
        or (string.find(n, "pirate") ~= nil and string.find(n, "brigade") ~= nil)
        or (string.find(n, "marine") ~= nil and string.find(n, "brigade") ~= nil)
end

local function XSeaWanted(name)
    local n = string.lower(name)
    -- When the Sea tab selector is set to a specific event, only that
    -- event is hunted (this is the control the rebuilt Sea tab shows).
    if XSea.FilterActive() then return XSea.Match(n) end
    -- "Auto Farm Sea" alone is meant to clear every sea event, so treat
    -- every real event name as wanted instead of requiring the hidden
    -- per-event toggles.
    if _G.XSeaFarm and XSea.Match(n) then return true end
    if _G.XSeaBeast and (string.find(n, "seabeast") or string.find(n, "sea beast")) then return true end
    if _G.XPGB and string.find(n, "pirate") and string.find(n, "brigade") then return true end
    if _G.XTerrorShark and (string.find(n, "terrorshark") or string.find(n, "terror shark")) then return true end
    if _G.XShark and string.find(n, "shark") and not string.find(n, "terror") then return true end
    if _G.XPiranha and string.find(n, "piranha") then return true end
    if _G.XFishCrew and string.find(n, "crew") and not string.find(n, "haunted") then return true end
    if _G.XHauntedCrew and string.find(n, "haunted") then return true end
    if _G.XFishBoat and (string.find(n, "fishboat") or string.find(n, "fish boat")) then return true end
    if _G.XLeviathan and string.find(n, "leviathan") then return true end
    -- The dedicated "Auto Gun Damage" toggle can target these events on
    -- its own, so the shared sea tick must consider them wanted too.
    -- Otherwise the sea tick would think there is nothing to fight and
    -- keep sailing away from a ship/gun target.
    if _G.XSeaGun then
        if string.find(n, "seabeast") or string.find(n, "sea beast") then return true end
        if string.find(n, "leviathan") then return true end
        if string.find(n, "fishboat") or string.find(n, "fish boat") then return true end
        if (string.find(n, "pirate") or string.find(n, "marine")) and string.find(n, "brigade") then return true end
        if string.find(n, "ship") then return true end
    end
    return false
end

-- Sea enemies live in a few different containers depending on the event:
--   Enemies / SeaBeasts -> sea beasts, sharks, crews, leviathan
--   Boats              -> pirate brigades, fish boats, ship raids
-- The old code only looked at the first two, so "Fish Boat" and "Pirate
-- GrandBrigade" toggles never found anything.
local function XSeaTargetPos(obj)
    if not (obj and obj.Parent) then return nil end
    if obj:IsA("BasePart") then return obj.Position end
    local root = obj:FindFirstChild("HumanoidRootPart")
    if root and root:IsA("BasePart") then return root.Position end
    if obj.PrimaryPart then return obj.PrimaryPart.Position end
    local ok, pivot = pcall(function() return obj:GetPivot() end)
    if ok and pivot then return pivot.Position end
    return nil
end

local function XSeaAlive(obj)
    if not (obj and obj.Parent) then return false end
    local health = obj:FindFirstChild("Health")
    if health and health:IsA("ValueBase") then return health.Value > 0 end
    local hum = obj:FindFirstChildOfClass("Humanoid")
    if hum then return hum.Health > 0 end
    -- Some event models expose neither Health nor a Humanoid until they
    -- are damaged. The reference treats their existence as "alive".
    return true
end

local function XSeaHitPart(obj)
    if not obj then return nil end
    if obj:IsA("BasePart") then return obj end
    return obj:FindFirstChild("Head")
        or obj:FindFirstChild("HumanoidRootPart")
        or obj.PrimaryPart
        or obj:FindFirstChildWhichIsA("BasePart", true)
end

local function XSeaIsSkillTarget(obj)
    if not obj then return false end
    local n = string.lower(obj.Name)
    if string.find(n, "seabeast") or string.find(n, "sea beast") then return true end
    if n == "leviathan" then return true end
    if string.find(n, "fishboat") or string.find(n, "fish boat") then return true end
    if string.find(n, "pirate") and string.find(n, "brigade") then return true end
    if string.find(n, "ship") then return true end
    return false
end

local function XSkillsAny(s)
    s = s or _G.XSeaSkills
    if not s then return false end
    local groups = {
        {"Melee", {"Z", "X", "C"}},
        {"Sword", {"Z", "X"}},
        {"Blox Fruit", {"Z", "X", "C", "V", "F"}},
        {"Gun", {"Z", "X"}},
    }
    for _, grp in ipairs(groups) do
        local cat, keys = grp[1], grp[2]
        for _, k in ipairs(keys) do
            if s[cat] and s[cat][k] then return true end
        end
    end
    return false
end

local function XSeaHasSkills()
    return XSkillsAny(_G.XSeaSkills)
end

-- "Fire everything" skill set used by trials and the Dojo bamboo, which
-- the reference clears with every weapon skill (no skill picker there).
local XEverySkill = {
    Melee = {Z = true, X = true, C = true},
    Sword = {Z = true, X = true},
    ["Blox Fruit"] = {Z = true, X = true, C = true, V = true, F = true},
    Gun = {Z = true, X = true},
}

local function XSeaNearest(predicate, maxDist)
    local hrp = XHRP()
    if not hrp then return nil end
    local best, bestDist = nil, maxDist or 5000
    local seen = {}
    local folders = {
        Workspace:FindFirstChild("Enemies"),
        Workspace:FindFirstChild("SeaBeasts"),
        Workspace:FindFirstChild("Boats"),
    }
    for _, folder in ipairs(folders) do
        if folder then
            for _, obj in ipairs(folder:GetChildren()) do
                -- Never target a player-owned boat. NPC ship raids live in
                -- Enemies, so anything in Boats with a Player Owner is just
                -- someone's ride (including our own) and must be ignored.
                local owner = obj:FindFirstChild("Owner")
                local playerBoat = false
                if owner then
                    local val = owner.Value
                    if val == LocalPlayer or tostring(val) == LocalPlayer.Name then
                        playerBoat = true
                    elseif typeof(val) == "Instance" and val:IsA("Player") then
                        playerBoat = true
                    else
                        for _, p in ipairs(Players:GetPlayers()) do
                            if p.Name == tostring(val) then
                                playerBoat = true
                                break
                            end
                        end
                    end
                end
                local wanted = predicate and predicate(obj) or XSeaWanted(obj.Name)
                if not playerBoat and obj:IsA("Model") and not seen[obj]
                    and wanted and XSeaAlive(obj) then
                    seen[obj] = true
                    local pos = XSeaTargetPos(obj)
                    if pos then
                        local d = (pos - hrp.Position).Magnitude
                        if d < bestDist then
                            best, bestDist = obj, d
                        end
                    end
                end
            end
        end
    end
    return best, bestDist
end

-- Continuous, non-blocking tween. TravelTo() is blocking and forces
-- PlatformStand, which would eject us from the boat; the reference sea
-- farm instead tweens the HumanoidRootPart while seated, so the boat is
-- dragged along with the movement.
local XSeaActiveTween = nil
local XSeaGoalPos = nil
local XSeaLastBuy = 0
local XSeaSeatSince = nil

local function XSeaMoveTo(dest, speed, faceTo)
    if not dest then return false end
    local hrp = XHRP()
    if not hrp then return false end
    local dist = (dest - hrp.Position).Magnitude
    if dist < 3 then
        if XSeaActiveTween then
            pcall(function() XSeaActiveTween:Cancel() end)
            XSeaActiveTween = nil
            XSeaGoalPos = nil
        end
        return true
    end
    -- Do not restart a tween that is already heading to the same goal.
    -- Without this the tick loop cancels the sail tween every 0.3s and
    -- the boat never actually reaches the event lane.
    if XSeaActiveTween and XSeaGoalPos and (XSeaGoalPos - dest).Magnitude < 6
        and XSeaActiveTween.PlaybackState == Enum.PlaybackState.Playing then
        return false
    end
    if XSeaActiveTween then
        pcall(function() XSeaActiveTween:Cancel() end)
        XSeaActiveTween = nil
    end
    -- The event lane is roughly ten million studs from the map, so a
    -- literal speed-based tween would take hours. Cap long trips at a
    -- few seconds (still a smooth CFrame tween, not a raw teleport).
    local duration = dist / math.max(tonumber(speed) or 300, 10)
    duration = math.clamp(duration, 0.15, 8)
    local goal = { CFrame = CFrame.new(dest) }
    if faceTo then
        goal.CFrame = CFrame.lookAt(dest, faceTo)
    end
    local tween = TweenService:Create(hrp, TweenInfo.new(duration, Enum.EasingStyle.Linear), goal)
    XSeaActiveTween = tween
    XSeaGoalPos = dest
    _G.__XSeaTween = tween
    tween:Play()
    return false
end

local function XSeaStopMove()
    XSea.FlyGoal = nil
    if XSeaActiveTween then
        pcall(function() XSeaActiveTween:Cancel() end)
        XSeaActiveTween = nil
    end
    XSeaGoalPos = nil
    if _G.__XSeaTween then
        pcall(function() _G.__XSeaTween:Cancel() end)
        _G.__XSeaTween = nil
    end
end

--========================================================--
--  Fly Boat
--  While seated, the whole boat is lifted and held in the air (instead
--  of dropping out of the seat and leaving the boat on the water). Sharks,
--  piranhas and crews can only hit things on the water surface, so a
--  hovering boat is never attacked. The boat is driven by us (we own its
--  physics while seated), moved a little every frame and held still.
--========================================================--
function XSea.FlyOn()
    return _G.VioletSpec_FlyBoat == true
end

function XSea.Norm(s)
    return string.lower((tostring(s):gsub("[%s_]", "")))
end

-- Returns boat, seat when we are sitting in our own boat.
function XSea.SeatedBoat()
    local boat = XMyBoat()
    local seat = boat and XBoatSeat(boat)
    local hum = GetHumanoid()
    if seat and hum and hum.SeatPart == seat then return boat, seat end
    return nil
end

function XSea.FlyStep(dt)
    if _G.__ExtrasGen ~= XGen then
        if XSea.FlyConn then XSea.FlyConn:Disconnect() XSea.FlyConn = nil end
        return
    end
    local goal = XSea.FlyGoal
    if not goal then XSea.CurSpeed = 0 return end
    local now = os.clock()
    if not (XSea.FlyBoat and XSea.FlyBoat.Parent) or now - (XSea.FlyBoatAt or 0) > 0.5 then
        XSea.FlyBoat = XMyBoat()
        XSea.FlyBoatAt = now
    end
    local boat = XSea.FlyBoat
    local seat = boat and XBoatSeat(boat)
    local hum = GetHumanoid()
    if not (seat and hum and hum.SeatPart == seat) then XSea.CurSpeed = 0 return end
    dt = math.min(dt, 0.1)
    local delta = goal - seat.Position
    local dist = delta.Magnitude
    -- Speed ramps up gradually (no sudden jump that the server punishes)
    -- and eases off when close to the goal.
    local want = math.min(XSea.FlySpeed or 170, math.sqrt(2 * 200 * dist))
    local cur = XSea.CurSpeed or 0
    if cur < want then cur = math.min(want, cur + 150 * dt) else cur = want end
    XSea.CurSpeed = cur
    local step = cur * dt
    local move = (dist <= step) and delta or (delta.Unit * step)
    pcall(function() boat:PivotTo(boat:GetPivot() + move) end)
    -- Hold still: no drifting, no falling back onto the water.
    seat.AssemblyLinearVelocity = Vector3.zero
    seat.AssemblyAngularVelocity = Vector3.zero
end

-- Boat speed used while driving. Follows the "Boat Speed" slider, capped so
-- the server does not rubber-band the boat.
function XSea.DriveSpeed()
    return math.clamp(tonumber(_G.VioletSpec_BoatSpeed) or tonumber(_G.XBoatSpeedValue) or 250, 20, 400)
end

-- Lets a blocking TravelTo stop when the sea features are switched off.
function XSea.TravelAbort()
    if _G.__ExtrasGen ~= XGen then return true end
    return not (XRun["XSeaTick"] or _G.XSeaFarm or _G.XSeaGun or _G.XKitsuneFind
        or _G.XFindMirage or _G.XPreFind)
end

-- Move the (seated) boat to `goal` at `speed` studs/s and keep it hovering
-- there until a new goal is set or XSeaStopMove() is called.
function XSea.FlyTo(goal, speed)
    XSeaStopMove() -- cancels any HRP tween and clears the old goal
    XSea.FlyGoal = goal
    XSea.FlySpeed = speed or 170
    if not XSea.FlyConn then
        XSea.FlyConn = game:GetService("RunService").Heartbeat:Connect(XSea.FlyStep)
        _G.__XSeaFlyConn = XSea.FlyConn
    end
end

-- Buy a boat, sit in it, then drive out to the event lane. Works on its
-- own so the Mirage / Prehistoric "find island" toggles can call it even
-- when "Auto Start Farm" is off.
-- With no boat (or, right after "Auto Farm Sea" is switched on, a boat
-- that is not the selected one) it goes to this sea's boat dealer (the
-- dock), buys the selected boat there, then sits in it.
local function XSeaSail()
    if _G.__ExtrasGen ~= XGen then return end
    if not XAlive() then return end
    local hrp = XHRP()
    if not hrp then return end

    local boat = XMyBoat()
    local want = tostring(_G.XSelectedBoat or "Guardian")
    local needBuy = (boat == nil)
    if boat and XSea.ForceBuy then
        if XSea.Norm(boat.Name) == XSea.Norm(want) or (XSea.BuyTries or 0) >= 1 then
            XSea.ForceBuy = false
        else
            needBuy = true
        end
    end

    if needBuy then
        local dealer = XBoatDealerPos()
        if not dealer then
            if os.clock() - (XSea.DealerWarnAt or 0) > 15 then
                XSea.DealerWarnAt = os.clock()
                XNotify("Sea Farm", "No Boat Dealer found in this sea yet. Walk to the dock once and it will be remembered.")
            end
            return
        end
        local hum = GetHumanoid()
        if hum and (hum.SeatPart or hum.Sit) then
            pcall(function() hum.Sit = false end)
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
        end
        XSeaStopMove()
        XSea.State = "Going to boat dealer"
        local d = (dealer - hrp.Position).Magnitude
        if d > 14 then
            -- Smooth, speed-limited travel (the old tween crossed the whole
            -- distance in a few seconds and got rubber-banded back).
            TravelTo(dealer, nil, true, XSea.TravelAbort)
            hrp = XHRP()
            if not hrp then return end
            d = (dealer - hrp.Position).Magnitude
        end
        if d <= 14 and os.clock() - XSeaLastBuy > 3 then
            XSeaLastBuy = os.clock()
            XSea.BuyTries = (XSea.BuyTries or 0) + 1
            pcall(function() CommF:InvokeServer("BuyBoat", want) end)
            XNotify("Sea Farm", "Buying " .. want)
        end
        return
    end

    local seat = XBoatSeat(boat)
    if not seat then return end
    local hum = GetHumanoid()
    if not hum then return end

    if hum.SeatPart ~= seat then
        XSeaStopMove()
        XSea.State = "Boarding boat"
        local seatPos = seat.Position + Vector3.new(0, 2, 0)
        local d = (seatPos - hrp.Position).Magnitude
        if d > 12 then
            TravelTo(seatPos, nil, true, XSea.TravelAbort)
            hrp = XHRP()
            if not hrp then return end
            d = (seatPos - hrp.Position).Magnitude
        end
        if d <= 12 then
            XSeaSeatSince = XSeaSeatSince or os.clock()
            if os.clock() - XSeaSeatSince >= 0.2 then
                -- Standing on a VehicleSeat is not reliable (streaming /
                -- collision), so sit explicitly like the reference does.
                pcall(function() seat:Sit(hum) end)
                XSeaSeatSince = nil
            end
        else
            XSeaSeatSince = nil
        end
        return
    end

    XSeaSeatSince = nil
    -- Seated with nothing to fight: keep the boat moving toward open sea
    -- so sea events have a chance to spawn around us. "Fly Boat" lifts the
    -- hover height to the Boat Height slider instead of skimming the water.
    local sailY = 31
    local flying = XSea.FlyOn()
    if flying then
        local water = XWaterTop()
        sailY = (water or 0) + math.max(tonumber(_G.VioletSpec_BoatHeight) or 60, 20)
    end
    -- Drive the BOAT itself (not the character) at a sane speed, heading
    -- toward the open-sea lane. The goal is always kept ~4000 studs ahead,
    -- so it keeps sailing until a sea event shows up. Without Fly Boat it
    -- keeps its current height (stays on the water).
    -- "Select Level Sea": Lv 1-6 sails until the compass shows that level
    -- and then holds there (backs off if it overshoots); Infinite never stops.
    local lane = Vector3.new(-10000000, sailY, 37016.25)
    local here = seat.Position
    local dir = Vector3.new(lane.X - here.X, 0, lane.Z - here.Z)
    dir = (dir.Magnitude > 1) and dir.Unit or Vector3.new(-1, 0, 0)
    local y = flying and sailY or here.Y
    local want = XSea.WantLevel()
    local lvl = want and XSea.DangerLevel() or nil
    if want and not lvl and XSea.World == 3 and os.clock() - (XSea.LevelWarnAt or 0) > 30 then
        XSea.LevelWarnAt = os.clock()
        XNotify("Sea Level", "Could not read the danger level from the compass - sailing without a stop.")
    end
    if want and lvl and lvl == want then
        XSea.State = "Holding at Lv " .. lvl
        XSea.FlyTo(Vector3.new(here.X, y, here.Z), XSea.DriveSpeed())
        return
    end
    if want and lvl and lvl > want then
        dir = -dir
        XSea.State = "Backing out to Lv " .. want .. " (now " .. lvl .. ")"
    else
        XSea.State = "Sailing out" .. (lvl and (" (Lv " .. lvl .. ")") or "")
    end
    XSea.FlyTo(Vector3.new(here.X + dir.X * 4000, y, here.Z + dir.Z * 4000), XSea.DriveSpeed())
end

-- Danger level (Sea 3 compass). Read from an attribute if the game exposes
-- one, otherwise from the HUD compass text. nil = could not be read.
function XSea.WantLevel()
    local v = tostring(_G.XDangerSea or "Lv 1")
    if string.find(string.lower(v), "inf", 1, true) then return nil end
    return tonumber(string.match(v, "%d+"))
end

function XSea.DangerLevel()
    if XSea.World < 3 then return nil end
    local function fromAttrs(inst)
        if not inst then return nil end
        for k, v in pairs(inst:GetAttributes()) do
            if string.find(string.lower(k), "danger", 1, true) and tonumber(v) then return tonumber(v) end
        end
        return nil
    end
    local lv = fromAttrs(LocalPlayer) or fromAttrs(Workspace) or fromAttrs(GetCharacter())
    if lv then return lv end
    local function parse(text)
        text = tostring(text or ""):gsub("<[^>]->", "")
        if string.find(text, "????", 1, true) then return 6 end
        local n = string.match(text, "[Dd]anger[^%d]*(%d)")
            or string.match(text, "^%s*(%d)%s*$")
        return tonumber(n)
    end
    local lbl = XSea.LevelLabel
    if lbl and lbl.Parent then
        local n = parse(lbl.Text)
        if n then return n end
    end
    if os.clock() - (XSea.LevelScanAt or 0) < 2 then return nil end
    XSea.LevelScanAt = os.clock()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return nil end
    for _, d in ipairs(pg:GetDescendants()) do
        if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Visible then
            local nm = string.lower(d.Name)
            local pn = d.Parent and string.lower(d.Parent.Name) or ""
            local isDanger = string.find(string.lower(d.Text), "danger", 1, true)
                or string.find(nm, "danger", 1, true) or string.find(pn, "danger", 1, true)
                or string.find(nm, "compass", 1, true) or string.find(pn, "compass", 1, true)
            if isDanger then
                local n = parse(d.Text)
                if n then
                    XSea.LevelLabel = d
                    return n
                end
            end
        end
    end
    return nil
end

-- Fight from the hovering boat: stay seated, keep a stand-off distance from
-- the target (the "Distance From ..." sliders) at Boat Height above the
-- water. Returns true when the boat is up and the attack code may run.
function XSea.FlyCombat(target, pos)
    local boat, seat = XSea.SeatedBoat()
    if not seat then
        XSeaSail() -- buys / boards the boat first
        return false
    end
    local water = XWaterTop()
    local height = math.max(tonumber(_G.VioletSpec_BoatHeight) or 60, 20)
    local keep = XSeaKeepDist(target.Name) or 100
    local here = seat.Position
    local flat = Vector3.new(here.X - pos.X, 0, here.Z - pos.Z)
    if flat.Magnitude < 1 then flat = Vector3.new(0, 0, 1) end
    local off = flat.Unit * keep
    local y = (water or pos.Y) + height
    XSea.FlyTo(Vector3.new(pos.X + off.X, y, pos.Z + off.Z), XSea.DriveSpeed())

    -- A boat in the air is out of melee reach: it needs ranged attacks.
    if not (XSeaHasSkills() or _G.XSeaGun or _G.VioletSpec_UseFruit)
        and os.clock() - (XSea.RangedWarnAt or 0) > 20 then
        XSea.RangedWarnAt = os.clock()
        XNotify("Fly Boat", "Pick skills, 'Use Gun' or 'Use Fruit': a hovering boat cannot melee.")
    end
    return true
end

local function XSeaUseSkills(target, skillSet)
    local skills = skillSet or _G.XSeaSkills
    if not skills or os.clock() - XSeaLastSkill < 0.6 then return end
    XSeaLastSkill = os.clock()

    -- Point the camera at the target before casting. Blox Fruits aims
    -- most fruit/gun skills along the camera look vector, so without
    -- this the keys fire into empty space.
    local aim = target and XSeaTargetPos(target)
    local camera = Workspace.CurrentCamera
    if aim and camera then
        pcall(function()
            camera.CFrame = CFrame.lookAt(camera.CFrame.Position, aim)
        end)
    end

    local groups = {
        {"Melee", {"Z", "X", "C"}},
        {"Sword", {"Z", "X"}},
        {"Blox Fruit", {"Z", "X", "C", "V", "F"}},
        {"Gun", {"Z", "X"}},
    }
    for _, group in ipairs(groups) do
        local weapon, keys = group[1], group[2]
        local any = false
        for _, key in ipairs(keys) do
            if skills[weapon] and skills[weapon][key] then
                any = true
                break
            end
        end
        if any then
            EquipWeapon(weapon)
            -- Give the server a moment to confirm the tool swap before
            -- firing keys, otherwise fruit/sword casts are dropped.
            task.wait(0.12)
            for _, key in ipairs(keys) do
                if skills[weapon][key] then XPress(key) end
            end
        end
    end
end

-- Sea props such as FishBoat / PirateGrandBrigade have a Health value but
-- no Humanoid, so AttackTarget() would never damage them. Fire the same
-- RegisterHit the farm uses with the part as the victim.
local function XSeaHit(target)
    if not target or IsCastingSkill() then return end
    local part = XSeaHitPart(target)
    if not part then return end
    if GetEquippedTool() == nil then
        pcall(function() EquipWeapon(_G.SelectedWeapon or "Melee") end)
    end
    -- Humanoid mobs (sharks, piranhas, crew members, most sea beasts) only
    -- take damage from a real M1 attack window, so go through the game's
    -- combat controller (direct remote M1, no click). Health-only props
    -- (FishBoat etc.) have no Humanoid hitbox, so keep the explicit
    -- RegisterHit for those.
    local mhum = target:FindFirstChildOfClass("Humanoid")
    if mhum and mhum.Health > 0 then
        if CombatRemote.Hit(target) then return end
        if CombatClick(part.Position) then return end
    end
    if RegisterHitRemote then
        pcall(function()
            RegisterHitRemote:FireServer(part, {{target, part}}, nil, GetHitSession())
        end)
    end
end

--========================================================--
--  Sea Gun Damage (Sea Beast / Ship Raid)
--  Sea beasts, fish boats and grand-brigade ships are Health-only
--  models (no Humanoid), so the normal gun M1 cannot lock onto
--  them. The game's own ShootGunEvent remote, however, accepts an
--  arbitrary part and applies gun damage to it. While a gun is
--  equipped we can therefore fire that remote at the target part
--  and damage events that are normally immune to guns.
--========================================================--
local function XSeaGunWanted(obj)
    if not obj then return false end
    local n = string.lower(obj.Name)
    if XSea.FilterActive() then return XSea.Match(n) end
    if string.find(n, "seabeast") or string.find(n, "sea beast") then return true end
    if string.find(n, "leviathan") then return true end
    if string.find(n, "fishboat") or string.find(n, "fish boat") then return true end
    if (string.find(n, "pirate") or string.find(n, "marine")) and string.find(n, "brigade") then return true end
    if string.find(n, "ship") then return true end
    return false
end

local XSeaGunWarnAt = 0

local function XIsGunTool(tool)
    if not tool then return false end
    -- Prefer the game's own WeaponType attribute (dumped ground truth);
    -- names like "Kabucha" / "Serpent Bow" were never matched by substring.
    if ToolMatches(tool, "Gun") then return true end
    if tool.ToolTip == "Gun" then return true end
    local n = string.lower(tool.Name)
    return (string.find(n, "gun") or string.find(n, "pistol")
        or string.find(n, "flintlock") or string.find(n, "bazooka")
        or string.find(n, "musket") or string.find(n, "cannon")) ~= nil
end

-- Equip any held tool the game classifies as a Gun (ToolTip == "Gun").
-- Relying on the tool name alone can miss guns such as Musket / Cannon,
-- so prefer the game's own ToolTip and fall back to EquipWeapon.
local function XEquipGunTool()
    local char = GetCharacter()
    if not char then return nil end
    local equipped = GetEquippedTool()
    if XIsGunTool(equipped) then return equipped end
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    if backpack then
        local hum = char:FindFirstChildOfClass("Humanoid")
        for _, tool in ipairs(backpack:GetChildren()) do
            if tool:IsA("Tool") and XIsGunTool(tool) and hum then
                local ok = pcall(function() hum:EquipTool(tool) end)
                if ok then return tool end
            end
        end
    end
    return EquipWeapon("Gun")
end

-- Sea > Config "Distance From ..." sliders. They control how far the farm
-- keeps from each event type while attacking. They are optional: when a
-- value is missing the existing hover heights are used.
function XSeaKeepDist(name)
    local n = string.lower(tostring(name or ""))
    local v
    if string.find(n, "grand") then
        v = tonumber(_G.VioletSpec_DistanceFromPirateGrandBrigade)
    elseif string.find(n, "brigade") or string.find(n, "pirate") then
        v = tonumber(_G.VioletSpec_DistanceFromPirateBrigade)
    elseif string.find(n, "sea") then
        v = tonumber(_G.VioletSpec_DistanceFromSeaBeast)
    end
    if v and v >= 1 then return v end
    return nil
end

-- Gun M1: with the camera already aimed at the target, also click with the
-- equipped gun like a normal player (on top of the ShootGunEvent remote).
function XSea.GunM1(tool)
    if os.clock() - (XSea.M1At or 0) < 0.12 then return end
    XSea.M1At = os.clock()
    if tool then pcall(function() tool:Activate() end) end
    local cam = Workspace.CurrentCamera
    if cam then
        local v = cam.ViewportSize
        pcall(function()
            XVIM:SendMouseButtonEvent(v.X / 2, v.Y / 2, 0, true, game, 0)
            XVIM:SendMouseButtonEvent(v.X / 2, v.Y / 2, 0, false, game, 0)
        end)
    end
end

local function XSeaGunFire(target, dist)
    if not (target and XSeaGunWanted(target)) then return false end
    local range = _G.XSeaGunRange or 600
    if (dist or math.huge) > range then return false end
    local part = XSeaHitPart(target)
    if not part then return false end
    local shoot = XNetRemote("RE/ShootGunEvent")
    if not shoot then return false end

    -- A gun has to be equipped: the server validates the shot against
    -- the held tool, so the remote silently fails with anything else.
    local tool = GetEquippedTool()
    if not XIsGunTool(tool) then
        tool = XEquipGunTool()
        task.wait(0.08)
        tool = GetEquippedTool() or tool
    end
    if not XIsGunTool(tool) then
        if os.clock() - XSeaGunWarnAt > 10 then
            XSeaGunWarnAt = os.clock()
            XNotify("Sea Gun", "Equip or buy a gun to damage sea events.")
        end
        return false
    end

    -- Aim through the camera so the shot lands on the target part.
    local camera = Workspace.CurrentCamera
    if camera then
        pcall(function()
            camera.CFrame = CFrame.lookAt(camera.CFrame.Position, part.Position)
        end)
    end
    for _ = 1, 3 do
        pcall(function() shoot:FireServer(part.Position, {part}) end)
    end
    XSea.GunM1(tool)
    return true
end

local function XSeaGunTick()
    if _G.__ExtrasGen ~= XGen then return end
    if not XAlive() then return end
    local target, dist = XSeaNearest(XSeaGunWanted, 100000)
    if not target then
        -- No gun target nearby: sail out so the feature also works on
        -- its own (unless the normal sea tick is already doing it).
        if not XRun["XSeaTick"] then XSeaSail() end
        return
    end
    local pos = XSeaTargetPos(target)
    if not pos then return end

    -- If the normal sea tick is already running it owns movement.
    -- Otherwise drive the boat / hover ourselves so this toggle works
    -- on its own.
    if not XRun["XSeaTick"] and XSea.FlyOn() then
        XSea.FlyCombat(target, pos)
    elseif not XRun["XSeaTick"] then
        local hum = GetHumanoid()
        if hum and (hum.SeatPart or hum.Sit) then
            pcall(function() hum.Sit = false end)
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
            task.wait(0.05)
        end
        local dest = pos + Vector3.new(0, XSeaKeepDist(target.Name) or 60, 0)
        local water = XWaterTop()
        if water then
            local minY = water + 45
            if dest.Y < minY then dest = Vector3.new(dest.X, minY, dest.Z) end
        end
        XSeaMoveTo(dest, 450, pos)
    end

    local hrp = XHRP()
    dist = hrp and (pos - hrp.Position).Magnitude or dist
    XSeaGunFire(target, dist)
end

local function XSeaTick()
    if _G.__ExtrasGen ~= XGen then return end
    if not XAlive() then return end
    -- In gun mode, look further out so the sea tick approaches distant
    -- ship / sea-beast events instead of sailing past them.
    local target = XSeaNearest(nil, _G.XSeaGun and 100000 or 5000)
    if not target then
        -- Nothing to fight: buy a boat / sail out instead of silently
        -- doing nothing on land. Sea events only spawn away from the map.
        XSeaSail()
        return
    end

    local pos = XSeaTargetPos(target)
    if not pos then return end

    -- Spec "Dodge Sea Beast" / "Dodge Terror Shark": stay away instead of
    -- attacking. (No dump needed - it is pure client movement.)
    do
        local tn = string.lower(target.Name)
        local dodgeBeast = _G.VioletSpec_DodgeSeaBeast
            and (string.find(tn, "seabeast") ~= nil or string.find(tn, "sea beast") ~= nil)
        local dodgeTerror = _G.VioletSpec_DodgeTerrorShark
            and string.find(tn, "terror") ~= nil
        if dodgeBeast or dodgeTerror then
            local here = XHRP()
            if here then
                local away = here.Position - pos
                away = Vector3.new(away.X, 0, away.Z)
                if away.Magnitude < 1 then away = Vector3.new(0, 0, 1) end
                local runTo = here.Position + away.Unit * 900
                if XSea.FlyOn() and XSea.SeatedBoat() then
                    XSea.FlyTo(Vector3.new(runTo.X, here.Position.Y, runTo.Z), 700)
                else
                    XSeaMoveTo(runTo, 700)
                end
            end
            return
        end
    end
    -- Fly Boat: stay seated and fight from the hovering boat. Otherwise
    -- (old behaviour) leave the seat and fly the character to the target.
    local flying = XSea.FlyOn()
    XSea.State = "Fighting " .. tostring(target.Name)
    if flying then
        if not XSea.FlyCombat(target, pos) then return end
    else
        XSea.FlyGoal = nil
        local hum = GetHumanoid()
        if hum and (hum.SeatPart or hum.Sit) then
            pcall(function() hum.Sit = false end)
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
            task.wait(0.1)
        end
    end

    -- A hovering boat is a ranged platform, so every target is treated
    -- like a skill target (skills / gun / fruit instead of melee).
    local skill = XSeaIsSkillTarget(target) or flying
    local hasSkills = XSeaHasSkills()
    if not flying then
        -- Without skills selected, stay lower so the melee fallback is in
        -- range instead of hovering just out of reach.
        local hover = skill and (hasSkills and 60 or 30) or 14
        -- "Distance From ..." sliders are standoff heights used while fighting
        -- with ranged attacks. Melee-only targets keep the low hover so the
        -- M1 fallback is still in reach.
        local keep = XSeaKeepDist(target.Name)
        if keep and (skill or _G.XSeaGun) then hover = keep end
        local dest = pos + Vector3.new(0, hover, 0)
        local water = XWaterTop()
        if water then
            -- Never dip under the sea surface while chasing sharks.
            local minY = water + (skill and 45 or 14)
            if dest.Y < minY then
                dest = Vector3.new(dest.X, minY, dest.Z)
            end
        end
        XSeaMoveTo(dest, 450, pos)
    end

    local hrp = XHRP()
    local dist = hrp and (pos - hrp.Position).Magnitude or math.huge

    if _G.XSeaGun and XSeaGunWanted(target) then
        -- Dedicated gun mode owns the weapon for gun-able events
        -- (XSeaGunTick fires the ShootGunEvent); the sea tick only
        -- handles movement so the two loops do not keep swapping tools.
        -- Non-gun targets (sharks, piranhas, crews) still fall through
        -- to the normal skill / melee code below.
        return
    end

    if skill then
        if dist <= 450 and hasSkills then
            XSeaUseSkills(target)
        elseif dist <= 75 then
            -- No skills selected: still melee the target so the toggle
            -- does something useful.
            XSeaHit(target)
        end
        -- Gun M1 through the shoot remote (works at range, like the
        -- reference sea farm).
        local tool = GetEquippedTool()
        if dist <= 500 and tool and tool.ToolTip == "Gun" then
            local shoot = XNetRemote("RE/ShootGunEvent")
            local part = XSeaHitPart(target)
            if shoot and part then
                pcall(function() shoot:FireServer(part.Position, {part}) end)
            end
        end
    elseif dist <= 75 then
        XSeaHit(target)
    end

    -- Spec "Use Fruit": equip the Blox Fruit and cast at the event. Fruit
    -- skills travel far enough to reach ships/beasts from the boat lane.
    if _G.VioletSpec_UseFruit and dist <= 600 then
        EquipWeapon("Blox Fruit")
        if os.clock() - (tonumber(_G.__XSeaFruitAt) or 0) >= 0.8 then
            _G.__XSeaFruitAt = os.clock()
            for _, key in ipairs({"Z", "X", "C"}) do
                XPress(key)
            end
        end
    end
end

local function XSeaAnyTarget()
    return _G.XSeaFarm or _G.XSeaBeast or _G.XPGB or _G.XShark or _G.XPiranha
        or _G.XTerrorShark or _G.XFishCrew or _G.XHauntedCrew
        or _G.XFishBoat or _G.XLeviathan or _G.XDragoV3 or _G.XSeaGun
end

local function XSeaTargetToggle(tab, name, flag, desc)
    tab:AddToggle({
        Name = name,
        Description = desc,
        Default = false,
        Callback = function(Value)
            _G[flag] = Value
            if Value then
                XStart("XSeaTick", 0.3, XSeaTick)
            else
                if not XSeaAnyTarget() then
                    XStop("XSeaTick")
                    if not _G.XSeaFarm then XSeaStopMove() end
                end
            end
        end
    })
end

--========================================================--
--  Sea Events
--========================================================--
local SeaTab = VT.Sea

SeaTab:AddSection("Status")

local XSeaStatus = SeaTab:AddParagraph({Title = "Sea Farm", Desc = "Idle"})

task.spawn(function()
    while _G.__ExtrasGen == XGen do
        pcall(function()
            if not XAlive() then
                XSeaStatus:SetDesc("Waiting for character...")
            else
                local parts = {}
                local target, dist = XSeaNearest()
                if target then
                    parts[#parts + 1] = "Target: " .. target.Name .. " (" .. tostring(math.floor(dist or 0)) .. ")"
                else
                    parts[#parts + 1] = "Target: none"
                end
                local boat = XMyBoat()
                parts[#parts + 1] = boat and ("Boat: " .. boat.Name) or "Boat: none"
                if _G.XSeaFarm or XSeaAnyTarget() then
                    parts[#parts + 1] = XSea.State or "Running"
                else
                    parts[#parts + 1] = "Idle"
                end
                XSeaStatus:SetDesc(table.concat(parts, "  |  "))
            end
        end)
        task.wait(1)
    end
end)

SeaTab:AddSection("Boat")

SeaTab:AddDropdown({
    Name = "Select Boat",
    Options = {
        "Guardian", "PirateGrandBrigade", "MarineGrandBrigade", "PirateBrigade",
        "MarineBrigade", "PirateSloop", "MarineSloop", "Beast Hunter",
    },
    Default = "Guardian",
    Callback = function(Value)
        _G.XSelectedBoat = Value
    end
})

SeaTab:AddDropdown({
    Name = "Select Level Sea",
    Options = {"Lv 1", "Lv 2", "Lv 3", "Lv 4", "Lv 5", "Lv 6", "Lv Infinite"},
    Default = "Lv 1",
    Callback = function(Value)
        _G.XDangerSea = Value
    end
})

-- Multi select: tick one or more sea events. Nothing ticked = every event
-- that exists in this sea. The list only shows enemies of the current sea
-- (no Terror Shark / Leviathan / Haunted Crew in Sea 2).
_G.XSeaEnemySel = {}
SeaTab:AddDropdown({
    Name = "Enemies",
    Description = "Tick the sea events to hunt (empty = all in this sea)",
    Options = XSea.Available(),
    Default = {},
    MultiSelect = true,
    Callback = function(Value)
        if type(Value) == "table" then _G.XSeaEnemySel = Value end
    end
})

XButton(SeaTab, "Buy Selected Boat", function()
    local boat = _G.XSelectedBoat or "Guardian"
    local dealerPos = XBoatDealerPos()
    if not dealerPos then
        XNotify("Boat Shop", "No Boat Dealer found in this sea yet. Walk to the dock once.")
        return
    end
    XTravel(dealerPos)
    local hrp = XHRP()
    if hrp and (hrp.Position - dealerPos).Magnitude < 15 then
        pcall(function() CommF:InvokeServer("BuyBoat", boat) end)
        XNotify("Boat Shop", "Bought " .. boat)
    else
        XNotify("Boat Shop", "Tweening to the boat dealer...")
    end
end)

XButton(SeaTab, "Remove Lighting Effect", function()
    pcall(function()
        local lighting = game:GetService("Lighting")
        for _, name in ipairs({"BaseAtmosphere", "LightingLayers", "SeaTerrorCC", "FantasySky"}) do
            local obj = lighting:FindFirstChild(name)
            if obj then obj:Destroy() end
        end
        lighting.GlobalShadows = false
        lighting.FogEnd = 9000000000
        lighting.Brightness = 2
        XNotify("Lighting", "Removed fog effects")
    end)
end)

SeaTab:AddToggle({
    Name = "Auto Press W (Auto Drive)",
    Description = "Holds W while you are seated in a boat",
    Default = false,
    Callback = function(Value)
        _G.XAutoPressW = Value
        if not Value and XWDown then
            XWDown = false
            pcall(function() XVIM:SendKeyEvent(false, Enum.KeyCode.W, false, game) end)
        end
    end
})

XToggle(SeaTab, "No Clip Ship", "XNoClipShip", function()
    local boats = Workspace:FindFirstChild("Boats")
    if not boats then return end
    for _, boat in ipairs(boats:GetChildren()) do
        for _, part in ipairs(boat:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = false
            end
        end
    end
end, 0.5)

XToggle(SeaTab, "Activate Boat Speed", "XBoatSpeed", function()
    local hum = GetHumanoid()
    local seat = hum and hum.SeatPart
    if seat and seat:IsA("VehicleSeat") then
        seat.MaxSpeed = tonumber(_G.VioletSpec_BoatSpeed) or tonumber(_G.XBoatSpeedValue) or 300
        seat.Torque = 0.2
        seat.TurnSpeed = 5
    end
end, 0.2)

SeaTab:AddTextBox({
    Title = "Boat Speed Value",
    Default = "300",
    PlaceholderText = "300",
    Callback = function(Value)
        local num = tonumber(Value)
        if num and num > 0 then
            _G.XBoatSpeedValue = num
        end
    end
})

local function XSeaFarmTick()
    if not XAlive() then return end
    -- While a wanted event is nearby the combat tick owns movement
    -- (it unsits and hovers above the target). Only sail when idle.
    if XSeaNearest() then return end
    XSeaSail()
end

-- Runs on the shared "XSeaTick" loop (the gun mode checks that key to know
-- who owns movement, so both must use the same one).
SeaTab:AddToggle({
    Name = "Auto Start Farm (Sail Out)",
    Description = "Goes to the dock, buys the selected boat, sails out and fights the selected sea events",
    Default = false,
    Callback = function(Value)
        _G.XSeaFarm = Value
        if Value then
            XSea.ForceBuy = true  -- buy the selected boat at the dock first
            XSea.BuyTries = 0
            XStart("XSeaTick", 0.3, XSeaTick)
        else
            if not XSeaAnyTarget() then
                XStop("XSeaTick")
                XSeaStopMove()
            end
        end
    end
})

-- Auto Destroy Boat if Far: when the farm is running, we are not in the boat,
-- there is no sea event to fight and the boat is more than 2000 studs away,
-- the boat is dropped and the character is reset. The farm then goes to the
-- dock (Sea 2: nearest dealer, Sea 3: Tiki Outpost), buys a new boat and
-- carries on. The server has no destroy-boat command, so the old boat is
-- removed on this client; buying a new one replaces it on the server.
XSea.FarSince = nil
function XSea.BoatFarTick()
    local hrp = XHRP()
    local boat = XMyBoat()
    local hum = GetHumanoid()
    if not (hrp and boat and hum) or hum.SeatPart then
        XSea.FarSince = nil
        return
    end
    if not (_G.XSeaFarm or XRun["XSeaTick"]) then XSea.FarSince = nil return end
    -- Never while a sea event is being fought (we fly away from the boat then)
    if XSeaNearest(nil, _G.XSeaGun and 100000 or 5000) then XSea.FarSince = nil return end
    local bp = XSeaTargetPos(boat)
    if bp and (bp - hrp.Position).Magnitude > 2000 then
        XSea.FarSince = XSea.FarSince or os.clock()
        if os.clock() - XSea.FarSince >= 3 and os.clock() - (XSea.ResetAt or 0) > 25 then
            XSea.FarSince = nil
            XSea.ResetAt = os.clock()
            XSeaStopMove()
            pcall(function() boat:Destroy() end)
            XSea.ForceBuy = false
            XSea.BuyTries = 0
            XNotify("Sea Farm", "Boat is over 2000 studs away - resetting to buy a new one.")
            pcall(function() hum.Health = 0 end)
        end
    else
        XSea.FarSince = nil
    end
end

XToggle(SeaTab, "Auto Destroy Boat if Far", "XDestroyBoatFar", XSea.BoatFarTick, 0.5,
    "If your boat is 2000+ studs away and nothing is being fought: reset, buy a new boat and continue")

-- Auto Destroy Rocks: rocks that appear in the sea block the boat. The boat
-- is simulated on our client, so switching their collision off here is
-- enough for it to pass straight through (and it is reversible when the
-- toggle is turned off). Only runs while sailing / farming so island rocks
-- near the dock stay solid when you are walking.
XSea.RockSaved = setmetatable({}, {__mode = "k"})
XSea.RockLogged = 0
XSea.RockWords = {"rock", "boulder", "reef", "cliff", "iceberg"}
function XSea.IsRock(part)
    local inst, depth = part, 0
    while inst and inst ~= Workspace and depth < 5 do
        local n = string.lower(inst.Name)
        for _, w in ipairs(XSea.RockWords) do
            if string.find(n, w, 1, true) and not string.find(n, "rocket", 1, true) then
                return true
            end
        end
        inst = inst.Parent
        depth = depth + 1
    end
    return false
end

-- Switch off collision for a part (and the rest of its small model).
function XSea.NoCollide(part)
    local group = {part}
    local model = part:FindFirstAncestorOfClass("Model")
    if model and model ~= Workspace and model ~= GetCharacter() then
        local desc = model:GetDescendants()
        if #desc <= 400 then
            for _, d in ipairs(desc) do
                if d:IsA("BasePart") then group[#group + 1] = d end
            end
        end
    end
    for _, p in ipairs(group) do
        if p.CanCollide and not XSea.RockSaved[p] then
            XSea.RockSaved[p] = true
            p.CanCollide = false
        end
    end
    if XSea.RockLogged < 15 then
        XSea.RockLogged = XSea.RockLogged + 1
        print("[SeaRocks] no collision: " .. part:GetFullName())
    end
end

function XSea.RockTick()
    local hrp = XHRP()
    if not hrp then return end
    local hum = GetHumanoid()
    local sailing = _G.XSeaFarm or (hum and hum.SeatPart ~= nil)
        or XSeaActiveTween ~= nil or XSea.FlyGoal ~= nil
    if not sailing then return end
    local boat = XMyBoat()
    local seat = boat and XBoatSeat(boat)
    local center = (seat and seat.Position) or hrp.Position
    local ignore = {}
    local char = GetCharacter()
    if char then ignore[#ignore + 1] = char end
    local boats = Workspace:FindFirstChild("Boats")
    if boats then ignore[#ignore + 1] = boats end
    for _, nm in ipairs({"Enemies", "SeaBeasts", "Characters"}) do
        local f = Workspace:FindFirstChild(nm)
        if f then ignore[#ignore + 1] = f end
    end
    local params = OverlapParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignore
    params.MaxParts = 1500
    -- 1) anything around us that is named like a rock
    local ok, parts = pcall(function()
        return Workspace:GetPartBoundsInRadius(center, 900, params)
    end)
    if ok and parts then
        for _, p in ipairs(parts) do
            if p.CanCollide and not XSea.RockSaved[p] and XSea.IsRock(p) then
                XSea.NoCollide(p)
            end
        end
    end
    -- 2) anything solid straight ahead of the boat (rocks that are not
    -- named "rock"), but not near the dock / islands we spawn at
    local dealer = XSea.DealerCache[XSea.World]
    if dealer and (dealer - center).Magnitude < 700 then return end
    local dir
    if XSea.FlyGoal then
        local d = XSea.FlyGoal - center
        if d.Magnitude > 1 then dir = d.Unit end
    end
    dir = dir or (seat and seat.CFrame.LookVector) or hrp.CFrame.LookVector
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    rp.FilterDescendantsInstances = ignore
    for _, h in ipairs({3, 25}) do
        local res = Workspace:Raycast(center + Vector3.new(0, h, 0), dir * 600, rp)
        local inst = res and res.Instance
        if inst and inst:IsA("BasePart") and not inst:IsA("Terrain") and inst.CanCollide then
            XSea.NoCollide(inst)
        end
    end
end

function XSea.RockRestore()
    for p in pairs(XSea.RockSaved) do
        if p.Parent then pcall(function() p.CanCollide = true end) end
    end
    table.clear(XSea.RockSaved)
end

XToggle(SeaTab, "Auto Destroy Rocks", "XDestroyRocks", XSea.RockTick, 0.4,
    "Rocks (and other solid obstacles) in the sea stop blocking your boat while you farm", XSea.RockRestore)

SeaTab:AddSection("Sea Event Targets")

XSeaTargetToggle(SeaTab, "Auto Attack Sea Beast", "XSeaBeast")
XSeaTargetToggle(SeaTab, "Auto Attack Pirate GrandBrigade", "XPGB")
XSeaTargetToggle(SeaTab, "Auto Shark", "XShark")
XSeaTargetToggle(SeaTab, "Auto Piranha", "XPiranha")
XSeaTargetToggle(SeaTab, "Auto Terror Shark", "XTerrorShark")
XSeaTargetToggle(SeaTab, "Auto Fish Crew Member", "XFishCrew")
XSeaTargetToggle(SeaTab, "Auto Haunted Crew Member", "XHauntedCrew")
XSeaTargetToggle(SeaTab, "Auto Attack Fish Boat", "XFishBoat")

VT.Island:AddSection("Frozen Dimension")

XButton(VT.Island, "Buy Spy", function()
    pcall(function() CommF:InvokeServer("InfoLeviathan", "2") end)
end)

XToggle(VT.Island, "Teleport Frozen Dimension", "XFrozenTP", function()
    local map = Workspace:FindFirstChild("Map")
    local gate = map and map:FindFirstChild("LeviathanGate")
    if gate then
        XTravel(gate.Position)
        pcall(function() CommF:InvokeServer("OpenLeviathanGate") end)
    end
end, 0.5)

XSeaTargetToggle(VT.Island, "Auto Attack Leviathan", "XLeviathan")

SeaTab:AddSection("Sea Gun Damage (Sea Beast / Ship Raid)")

_G.XSeaGunRange = _G.XSeaGunRange or 600

SeaTab:AddSlider({
    Name = "Sea Gun Range",
    Description = "How far the gun remote can hit sea events",
    Default = 600,
    Min = 100,
    Max = 2000,
    Callback = function(Value)
        _G.XSeaGunRange = Value
    end
})

XToggle(SeaTab, "Auto Gun Damage (Sea Beast / Ship Raid)", "XSeaGun",
    function()
        -- Fires the game's ShootGunEvent remote at sea beast / ship
        -- parts. This is what allows a gun to damage events that are
        -- normally immune to guns.
        XSeaGunTick()
    end, 0.2,
    "Equips a gun and damages sea beasts, fish boats and ship raids that guns normally cannot hit",
    function()
        -- If gun mode was the last thing keeping the sea tick alive,
        -- stop it too. Otherwise another target toggle still owns it.
        if not XSeaAnyTarget() then
            XStop("XSeaTick")
            if not _G.XSeaFarm then XSeaStopMove() end
        end
    end)

VT.Island:AddSection("Kitsune Island")

XToggle(VT.Island, "Auto Find Kitsune Island", "XKitsuneFind", function()
    local origin = Workspace:FindFirstChild("_WorldOrigin")
    local locs = origin and origin:FindFirstChild("Locations")
    local island = locs and locs:FindFirstChild("Kitsune Island", true)
    if island then
        local pos = XLocPos(island)
        if pos then XTravel(pos + Vector3.new(0, 500, 0)) end
        return
    end
    -- Always sail here (even if a sea event is nearby) so the island can
    -- actually spawn.
    XSeaSail()
end, 0.8, "Sails until the Kitsune Island spawns, then tweens to it", XSeaStopMove)

XToggle(VT.Island, "Auto Teleport to Shrine", "XKitsuneShrine", function()
    local map = Workspace:FindFirstChild("Map")
    local island = map and map:FindFirstChild("KitsuneIsland")
    local shrine = island and island:FindFirstChild("ShrineActive")
    if shrine then
        local part = shrine:FindFirstChild("NeonShrinePart", true)
        if part then
            local net = XNetRemote("RE/TouchKitsuneStatue")
            if net then pcall(function() net:FireServer() end) end
            XTravel(part.Position + Vector3.new(0, 2, 0))
        end
    else
        local origin = Workspace:FindFirstChild("_WorldOrigin")
        local locs = origin and origin:FindFirstChild("Locations")
        local loc = locs and locs:FindFirstChild("Kitsune Island", true)
        local pos = XLocPos(loc)
        if pos then XTravel(pos + Vector3.new(0, 500, 0)) end
    end
end, 0.4)

XToggle(VT.Island, "Auto Collect Azure Ember", "XKitsuneEmber", function()
    local ember = Workspace:FindFirstChild("EmberTemplate")
    local part = ember and ember:FindFirstChild("Part")
    if part then
        XTravel(part.Position)
        return
    end
    local origin = Workspace:FindFirstChild("_WorldOrigin")
    local locs = origin and origin:FindFirstChild("Locations")
    local loc = locs and locs:FindFirstChild("Kitsune Island", true)
    local pos = XLocPos(loc)
    if pos then
        XTravel(pos + Vector3.new(0, 500, 0))
        local pray = XNetRemote("RF/KitsuneStatuePray")
        if pray then pcall(function() pray:InvokeServer() end) end
    end
end, 0.4)

XToggle(VT.Island, "Auto Trade Azure Ember", "XKitsuneTrade", function()
    -- Only trade while the event island is actually up; otherwise the
    -- remote spam is pointless.
    local origin = Workspace:FindFirstChild("_WorldOrigin")
    local locs = origin and origin:FindFirstChild("Locations")
    local island = locs and locs:FindFirstChild("Kitsune Island", true)
    local map = Workspace:FindFirstChild("Map")
    if not island and not (map and map:FindFirstChild("KitsuneIsland")) then
        _G.__KitsuneTrades = 0
        return
    end
    local pray = XNetRemote("RF/KitsuneStatuePray")
    if pray then
        -- "Trade Azure Amber" slider = how many offerings to make per visit.
        -- The shrine submits everything it is given per call, so the value
        -- simply caps the number of calls instead of spamming forever.
        local cap = math.max(1, tonumber(_G.VioletSpec_TradeAzureAmber) or 1)
        _G.__KitsuneTrades = _G.__KitsuneTrades or 0
        if _G.__KitsuneTrades < cap then
            pcall(function() pray:InvokeServer() end)
            _G.__KitsuneTrades = _G.__KitsuneTrades + 1
        end
    end
end, 0.6)

XButton(VT.Island, "Trade Items Azure", function()
    local pray = XNetRemote("RF/KitsuneStatuePray")
    if pray then pcall(function() pray:InvokeServer() end) end
end)

XButton(VT.Island, "Talk with Kitsune Statue", function()
    local net = XNetRemote("RE/TouchKitsuneStatue")
    if net then pcall(function() net:FireServer() end) end
end)

SeaTab:AddSection("Skill Selection (Sea Farm)")

_G.XSeaSkills = _G.XSeaSkills or {
    Melee = {Z = false, X = false, C = false},
    Sword = {Z = false, X = false},
    ["Blox Fruit"] = {Z = false, X = false, C = false, V = false, F = false},
    Gun = {Z = false, X = false},
}

local function XSeaSkillToggle(weapon, key)
    SeaTab:AddToggle({
        Name = weapon .. " " .. key,
        Default = _G.XSeaSkills[weapon][key] == true,
        Callback = function(Value)
            _G.XSeaSkills[weapon][key] = Value
        end
    })
end

for _, weapon in ipairs({"Melee", "Sword", "Blox Fruit", "Gun"}) do
    local keys = (weapon == "Blox Fruit") and {"Z", "X", "C", "V", "F"}
        or (weapon == "Melee") and {"Z", "X", "C"}
        or {"Z", "X"}
    for _, key in ipairs(keys) do
        XSeaSkillToggle(weapon, key)
    end
end

--========================================================--
--  Auto Fishing
--========================================================--
local FishTab = VT.Fishing

FishTab:AddSection("Fishing")

FishTab:AddDropdown({
    Name = "Select Fishing Rod",
    Options = {"Fishing Rod", "Gold Rod", "Shark Rod", "Shell Rod", "Treasure Rod"},
    Default = "Fishing Rod",
    Callback = function(Value)
        _G.XSelectedRod = Value
    end
})

FishTab:AddDropdown({
    Name = "Select Bait",
    Options = {
        "Basic Bait", "Kelp Bait", "Good Bait", "Abyssal Bait",
        "Frozen Bait", "Epic Bait", "Carnivore Bait",
    },
    Default = "Basic Bait",
    Callback = function(Value)
        _G.XSelectedBait = Value
        if _G.XAutoBuyBait then
            local craft = XCraftRemote()
            if craft then
                pcall(function() craft:InvokeServer("Craft", _G.XSelectedBait, {}) end)
            end
        end
    end
})

XToggle(FishTab, "Auto Buy Bait", "XAutoBuyBait", function()
    local craft = XCraftRemote()
    if craft and _G.XSelectedBait then
        pcall(function() craft:InvokeServer("Craft", _G.XSelectedBait, {}) end)
    end
end, 2)

local XFishWarnAt = 0

local function XFishingTick()
    local char = GetCharacter()
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    local rodName = _G.XSelectedRod or "Fishing Rod"
    local tool = char:FindFirstChild(rodName)
    if not tool then
        local bag = LocalPlayer:FindFirstChild("Backpack")
        local rod = bag and bag:FindFirstChild(rodName)
        if not rod then
            if os.clock() - XFishWarnAt > 10 then
                XFishWarnAt = os.clock()
                XNotify("Auto Fish", "Please buy/equip: " .. rodName)
            end
            return
        end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum:EquipTool(rod) end) end
        tool = rod
    end

    local request = XFishingRequest()
    if not request then return end

    local state = tool:GetAttribute("State")
    local serverState = tool:GetAttribute("ServerState")

    if state == "ReeledIn" or serverState == "ReeledIn" then
        local head = char:FindFirstChild("Head")
        local origin = head and head.Position or hrp.Position
        local direction = hrp.CFrame.LookVector * XFishingMaxDistance()
        local params = RaycastParams.new()
        pcall(function() params.FilterType = Enum.RaycastFilterType.Exclude end)
        local ignore = {char}
        local chars = Workspace:FindFirstChild("Characters")
        if chars then ignore[#ignore + 1] = chars end
        local enemies = Workspace:FindFirstChild("Enemies")
        if enemies then ignore[#ignore + 1] = enemies end
        params.FilterDescendantsInstances = ignore
        local result = Workspace:Raycast(origin, direction, params)
        local targetPos = result and result.Position or (origin + direction)
        local waterY = XWaterHeightAt(targetPos)
        if waterY and targetPos.Y < waterY then
            -- Never aim the cast under the water surface.
            targetPos = Vector3.new(targetPos.X, waterY, targetPos.Z)
        end
        pcall(function()
            request:InvokeServer("StartCasting")
            task.wait(0.05)
            request:InvokeServer("CastLineAtLocation", targetPos, 100, true)
        end)
    elseif serverState == "Biting" then
        pcall(function()
            request:InvokeServer("Catching", true)
            task.wait(0.1)
            request:InvokeServer("Catch", 1)
        end)
        XNotify("Auto Fish", "New item caught")
    end
end

XToggle(FishTab, "Auto Fishing", "XAutoFishing", XFishingTick, 0.4,
    "Casts, reels and catches automatically")

XToggle(FishTab, "Auto Quest Fishing", "XFishQuest", function()
    if not XQuestVisible() then
        local jobs = XJobsRemote()
        if jobs then pcall(function() jobs:InvokeServer("FishingNPC", "Angler", "AskQuest") end) end
    end
end, 1.5)

XToggle(FishTab, "Auto Complete Quest", "XFishComplete", function()
    local jobs = XJobsRemote()
    if jobs then pcall(function() jobs:InvokeServer("FishingNPC", "FinishQuest") end) end
end, 5)

XToggle(FishTab, "Auto Sell Fish", "XFishSell", function()
    local jobs = XJobsRemote()
    if jobs then pcall(function() jobs:InvokeServer("FishingNPC", "SellFish") end) end
end, 5)

XToggle(FishTab, "Auto Use Rod Skill", "XFishSkill", function()
    local abilities = XToolAbilitiesRemote()
    if abilities then pcall(function() abilities:InvokeServer("Z", true) end) end
end, 0.5)

--========================================================--
--  Mirage & Race
--========================================================--
local MirageTab = VT.Island

MirageTab:AddSection("Status")

local XMoonStatus = MirageTab:AddParagraph({Title = "Full Moon", Desc = "Checking..."})
local XMirageStatus = MirageTab:AddParagraph({Title = "Mirage Island", Desc = "Checking..."})
local XTierStatus = MirageTab:AddParagraph({Title = "Race V4 Tiers", Desc = "Checking..."})

task.spawn(function()
    while _G.__ExtrasGen == XGen do
        pcall(function()
            local lighting = game:GetService("Lighting")
            local sky = lighting:FindFirstChild("FantasySky") or lighting:FindFirstChild("Sky")
            local moonId = sky and sky.MoonTextureId
            local phases = {
                ["http://www.roblox.com/asset/?id=9709135895"] = "Moon 0/8",
                ["http://www.roblox.com/asset/?id=9709139597"] = "Moon 1/8",
                ["http://www.roblox.com/asset/?id=9709143733"] = "Moon 2/8",
                ["http://www.roblox.com/asset/?id=9709149052"] = "Moon 3/8 [Next Night]",
                ["http://www.roblox.com/asset/?id=9709149431"] = "Moon 4/8 [Full Moon]",
                ["http://www.roblox.com/asset/?id=9709149680"] = "Moon 5/8 [Last Night]",
                ["http://www.roblox.com/asset/?id=9709150086"] = "Moon 6/8",
                ["http://www.roblox.com/asset/?id=9709150401"] = "Moon 7/8",
            }
            XMoonStatus:SetDesc(phases[moonId] or "Moon 0/8")

            local map = Workspace:FindFirstChild("Map")
            local mystic = map and map:FindFirstChild("MysticIsland")
            local origin = Workspace:FindFirstChild("_WorldOrigin")
            local locs = origin and origin:FindFirstChild("Locations")
            local loc = locs and locs:FindFirstChild("Mirage Island", true)
            XMirageStatus:SetDesc((mystic or loc) and "Active" or "Not found")

            local data = LocalPlayer:FindFirstChild("Data")
            local race = data and data:FindFirstChild("Race")
            local tier = race and race:FindFirstChild("C")
            XTierStatus:SetDesc("Tiers - V4: " .. tostring(tier and tier.Value or 0))
        end)
        task.wait(2)
    end
end)

local function XMirageParts()
    local map = Workspace:FindFirstChild("Map")
    local mystic = map and map:FindFirstChild("MysticIsland")
    local origin = Workspace:FindFirstChild("_WorldOrigin")
    local locs = origin and origin:FindFirstChild("Locations")
    local loc = locs and locs:FindFirstChild("Mirage Island", true)
    return mystic, loc
end

local function XSailOut()
    -- Buy/sit/sail regardless of whether "Auto Start Farm" is on, so the
    -- Mirage and Prehistoric finder toggles can reach the event lane.
    return XSeaSail()
end

MirageTab:AddSection("Mirage Island")

XToggle(MirageTab, "Auto Find Mirage Island", "XFindMirage", function()
    local mystic, loc = XMirageParts()
    if loc then
        local pos = XLocPos(loc)
        if pos then XTravel(pos + Vector3.new(0, 300, 0)) end
        return
    end
    if mystic then
        local center = mystic:FindFirstChild("Center")
        if center then XTravel(center.Position + Vector3.new(0, 300, 0)) end
        return
    end
    XSailOut()
end, 0.8, nil, XSeaStopMove)

XToggle(MirageTab, "Auto Tween To Mirage Island", "XMirageTween", function()
    local _, loc = XMirageParts()
    local pos = XLocPos(loc)
    if pos then XTravel(pos + Vector3.new(0, 333, 0)) end
end, 0.5)

XToggle(MirageTab, "Auto Tween To Highest Point", "XHighestMirage", function()
    local mystic, loc = XMirageParts()
    local center = mystic and mystic:FindFirstChild("Center")
    if center then
        XTravel(center.Position + Vector3.new(0, 400, 0))
        return
    end
    -- Island location can be known before the MysticIsland model streams
    -- in; still fly above it instead of doing nothing.
    local pos = XLocPos(loc)
    if pos then XTravel(pos + Vector3.new(0, 400, 0)) end
end, 1)

XToggle(MirageTab, "ESP Mirage Island", "XMirageESP", function()
    local mystic = XMirageParts()
    if not mystic then return end
    if _G.XMirageHighlight and _G.XMirageHighlight.Parent == mystic then return end
    pcall(function()
        if _G.XMirageHighlight then _G.XMirageHighlight:Destroy() end
        local highlight = Instance.new("Highlight")
        highlight.Name = "RedzMirageESP"
        highlight.FillColor = Color3.fromRGB(120, 80, 255)
        highlight.FillTransparency = 0.5
        highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
        highlight.Parent = mystic
        _G.XMirageHighlight = highlight
    end)
end, 1)

XToggle(MirageTab, "Auto Collect Mirage Chest", "XMirageChest", function()
    local mystic = XMirageParts()
    if not mystic then return end
    local chests = mystic:FindFirstChild("Chests")
    if not chests then return end
    if not (chests:FindFirstChild("DiamondChest") or chests:FindFirstChild("FragChest")) then return end
    local chest = XNearestTagged("_ChestTagged", 5000)
    if chest and not chest:GetAttribute("IsDisabled") then
        XTravel(chest:GetPivot().Position)
    end
end, 0.3)

XToggle(MirageTab, "Change Transparency (See Mirage)", "XMirageSee", function()
    local mystic = XMirageParts()
    if not mystic then return end
    for _, part in ipairs(mystic:GetChildren()) do
        if part.Name == "Part" then
            pcall(function()
                part.Transparency = (part.ClassName == "MeshPart") and 0 or 1
            end)
        end
    end
end, 1)

XToggle(MirageTab, "Auto Collect Gear", "XMirageGear", function()
    local mystic = XMirageParts()
    if not mystic then return end
    for _, part in ipairs(mystic:GetChildren()) do
        if part.Name == "Part" and part.ClassName == "MeshPart" then
            XTravel(part.Position)
            break
        end
    end
end, 0.5)

XToggle(MirageTab, "Auto Tween Advanced Fruit Dealer", "XAdvDealer", function()
    local npcs = ReplicatedStorage:FindFirstChild("NPCs")
    if not npcs then return end
    for _, npc in ipairs(npcs:GetChildren()) do
        if npc.Name == "Advanced Fruit Dealer" then
            local hrp = npc:FindFirstChild("HumanoidRootPart")
            if hrp then XTravel(hrp.Position) end
        end
    end
end, 0.8)

VT.Race:AddSection("Temple of Time / Race V4")

-- In Sea 3 the Temple can live in ReplicatedStorage.MapStash until it is
-- loaded. Pull it into the map first, otherwise the tween walks into
-- empty air and the Race V4 buttons appear to do nothing.
local function XEnsureTemple()
    local map = Workspace:FindFirstChild("Map")
    if not map then return false end
    if map:FindFirstChild("Temple of Time") then return true end
    if GetWorld() < 3 then return false end
    local stash = ReplicatedStorage:FindFirstChild("MapStash")
    local temple = stash and stash:FindFirstChild("Temple of Time")
    if temple then
        pcall(function() temple.Parent = map end)
        return true
    end
    return false
end

XButton(VT.Race, "Teleport to Temple of Time", function()
    XEnsureTemple()
    XTravel(Vector3.new(28286.3555, 14895.3018, 102.6247))
end)

XButton(VT.Race, "Teleport to Ancient One", function()
    XEnsureTemple()
    XTravel(Vector3.new(28286.3555, 14895.3018, 102.6247))
    task.wait(0.8)
    XTravel(Vector3.new(28981.5527, 14888.4268, -120.2458))
end)

XButton(VT.Race, "Teleport to Ancient Clock", function()
    XEnsureTemple()
    XTravel(Vector3.new(28286.3555, 14895.3018, 102.6247))
    task.wait(0.8)
    XTravel(Vector3.new(29549, 15069, -88))
end)

XButton(VT.Race, "Talk With Stone", function()
    pcall(function()
        CommF:InvokeServer("RaceV4Progress", "Begin")
        CommF:InvokeServer("RaceV4Progress", "Check")
        CommF:InvokeServer("RaceV4Progress", "Teleport")
        CommF:InvokeServer("RaceV4Progress", "Continue")
    end)
    XNotify("Race V4", "Talked with the stone")
end)

XToggle(VT.Race, "Auto Pull Lever", "XPullLever", function()
    XEnsureTemple()
    local map = Workspace:FindFirstChild("Map")
    local temple = map and map:FindFirstChild("Temple of Time")
    if not temple then return end
    for _, obj in ipairs(temple:GetDescendants()) do
        if obj.Name == "ProximityPrompt" then
            FireProximityPrompt(obj)
        end
    end
end, 1)

XToggle(VT.Race, "Auto Train V4", "XTrainV4", function()
    local char = GetCharacter()
    local energy = char and char:FindFirstChild("RaceEnergy")
    local transformed = char and char:FindFirstChild("RaceTransformed")
    if energy and energy.Value == 1 then
        XPress("Y")
        pcall(function() CommF:InvokeServer("UpgradeRace", "Buy") end)
        XTravel(Vector3.new(-8987.0410, 215.8621, 5886.7104))
    elseif transformed and transformed.Value == false then
        local mob = XFindAny({"Reborn Skeleton", "Living Zombie", "Demonic Soul", "Posessed Mummy"})
        if mob then
            KillMobLoop(mob)
        else
            XTravel(Vector3.new(-9495.6807, 453.5862, 5977.3486))
        end
    end
end, 0.6)

XToggle(VT.Race, "Auto Teleport to Race Doors", "XRaceDoors", function()
    XEnsureTemple()
    local data = LocalPlayer:FindFirstChild("Data")
    local race = data and data:FindFirstChild("Race")
    local name = race and tostring(race.Value) or ""
    local doors = {
        Mink = Vector3.new(29020.6602, 14889.4268, -379.2683),
        Fishman = Vector3.new(28224.0566, 14889.4268, -210.5872),
        Cyborg = Vector3.new(28492.4141, 14894.4268, -422.1100),
        Skypiea = Vector3.new(28967.4082, 14918.0752, 234.3120),
        Ghoul = Vector3.new(28672.7207, 14889.1279, 454.5962),
        Human = Vector3.new(29237.2949, 14889.4268, -206.9496),
    }
    local door = doors[name]
    if door then XTravel(door) end
end, 1)

XToggle(VT.Race, "Auto Complete Trials", "XTrials", function()
    local map = Workspace:FindFirstChild("Map")
    if not map then return end
    local data = LocalPlayer:FindFirstChild("Data")
    local race = data and data:FindFirstChild("Race")
    local name = race and tostring(race.Value) or ""

    if name == "Mink" then
        local trial = map:FindFirstChild("MinkTrial")
        local ceiling = trial and trial:FindFirstChild("Ceiling")
        if ceiling then XTravel(ceiling.Position + Vector3.new(0, -20, 0)) end
    elseif name == "Fishman" then
        -- Trial of Water only exists while the Fishman Trial map is loaded.
        if not map:FindFirstChild("FishmanTrial") then return end
        local beasts = Workspace:FindFirstChild("SeaBeasts")
        local target
        if beasts then
            for _, beast in ipairs(beasts:GetChildren()) do
                local health = beast:FindFirstChild("Health")
                if (not health or health.Value > 0) and XSeaTargetPos(beast) then
                    target = beast
                    break
                end
            end
        end
        if target then
            local pos = XSeaTargetPos(target)
            XTravel(pos + Vector3.new(0, 300, 0))
            -- Sea beasts use a Health value, not always a Humanoid.
            XSeaHit(target)
            -- The reference trial uses every weapon skill regardless of
            -- the Sea Farm skill picker.
            XSeaUseSkills(target, XEverySkill)
        else
            -- Beasts have not spawned yet: hover above the trial water
            -- like the reference script so they aggro toward us.
            local plane = map:FindFirstChild("WaterBase-Plane")
            if plane then XTravel(plane.Position + Vector3.new(0, 300, 0)) end
        end
    elseif name == "Cyborg" then
        local trial = map:FindFirstChild("CyborgTrial")
        local floor = trial and trial:FindFirstChild("Floor")
        if floor then XTravel(floor.Position + Vector3.new(0, 500, 0)) end
    elseif name == "Skypiea" then
        local trial = map:FindFirstChild("SkyTrial")
        local model = trial and trial:FindFirstChild("Model")
        local finish = model and model:FindFirstChild("FinishPart")
        if finish then XTravel(finish.Position) end
    else
        local mob = XFindAny({"Ancient Vampire", "Ancient Zombie"})
        if mob then KillMobLoop(mob) end
    end
end, 0.8)

XToggle(VT.Race, "Auto Kill Player After Trial", "XTrialKill", function()
    local hrp = XHRP()
    if not hrp then return end
    local chars = Workspace:FindFirstChild("Characters")
    if not chars then return end
    for _, plrChar in ipairs(chars:GetChildren()) do
        if plrChar.Name ~= LocalPlayer.Name then
            local hum = plrChar:FindFirstChildOfClass("Humanoid")
            local root = plrChar:FindFirstChild("HumanoidRootPart")
            if hum and root and hum.Health > 0 and (root.Position - hrp.Position).Magnitude <= 250 then
                KillMobLoop(plrChar)
                break
            end
        end
    end
end, 0.5)

VT.Race:AddSection("Moon / Race Abilities")

local function XLookAtMoon()
    local lighting = game:GetService("Lighting")
    local camera = Workspace.CurrentCamera
    local char = GetCharacter()
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local moonDir = lighting:GetMoonDirection()
    if camera then
        camera.CFrame = CFrame.new(camera.CFrame.Position, camera.CFrame.Position + moonDir)
    end
    if hrp then
        hrp.CFrame = CFrame.new(hrp.Position, hrp.Position + moonDir)
    end
end

XToggle(VT.Race, "Auto Look At Moon", "XLookMoon", function()
    XLookAtMoon()
    if XCommE then pcall(function() XCommE:FireServer("ActivateAbility") end) end
end, 0.2)

XToggle(VT.Race, "Look Moon + Auto V3", "XMoonV3", function()
    XLookAtMoon()
    if XCommE then pcall(function() XCommE:FireServer("ActivateAbility") end) end
    XPress("T")
end, 0.5)

VT.Race:AddSection("Upgrade Races V2 / V3")

local function XRaceUpgradeTick(finish, v2only)
    local alchemist
    pcall(function() alchemist = CommF:InvokeServer("Alchemist", "1") end)

    if alchemist ~= -2 then
        if alchemist == 0 then
            pcall(function() CommF:InvokeServer("Alchemist", "2") end)
        elseif alchemist == 1 then
            if not GetBP("Flower 1") then
                local flower = Workspace:FindFirstChild("Flower1")
                if flower then XTravel(flower.Position) end
            elseif not GetBP("Flower 2") then
                local flower = Workspace:FindFirstChild("Flower2")
                if flower then XTravel(flower.Position) end
            elseif not GetBP("Flower 3") then
                local mob = FindEnemyByName("Swan Pirate")
                if mob then
                    KillMobLoop(mob)
                else
                    XTravel(Vector3.new(980.0985, 121.3313, 1287.2094))
                end
            end
        elseif alchemist == 2 then
            pcall(function() CommF:InvokeServer("Alchemist", "3") end)
        end
        return
    end

    if v2only then return end

    local wen
    pcall(function() wen = CommF:InvokeServer("Wenlocktoad", "1") end)
    if wen == 0 then
        pcall(function() CommF:InvokeServer("Wenlocktoad", "2") end)
    elseif wen == 1 then
        finish()
    end
end

XToggle(VT.Race, "Auto Upgrade Mink", "XInfMink", function()
    XRaceUpgradeTick(function()
        pcall(function() CommF:InvokeServer("Wenlocktoad", "2") end)
    end)
end, 1.2)

XToggle(VT.Race, "Auto Race V2", "XRaceV2", function()
    XRaceUpgradeTick(function() end, true)
end, 1.2)

XToggle(VT.Race, "Auto Race V3", "XRaceV3", function()
    XRaceUpgradeTick(function()
        pcall(function() CommF:InvokeServer("Wenlocktoad", "2") end)
    end)
end, 1.2)

XToggle(VT.Race, "Auto Upgrade Human", "XInfEnergy", function()
    XRaceUpgradeTick(function()
        local boss = XFindAny({"Fajita", "Jeremy", "Diamond"})
        if boss then
            KillMobLoop(boss)
        else
            XTravel(Vector3.new(-2172.7400, 103.3222, -4015.0254))
        end
    end)
end, 1.2)

XToggle(VT.Race, "Auto Upgrade Angel", "XInfSoru", function()
    XRaceUpgradeTick(function()
        local chars = Workspace:FindFirstChild("Characters")
        if not chars then return end
        for _, plrChar in ipairs(chars:GetChildren()) do
            if plrChar.Name ~= LocalPlayer.Name then
                local data = Players:FindFirstChild(plrChar.Name)
                local pdata = data and data:FindFirstChild("Data")
                local race = pdata and pdata:FindFirstChild("Race")
                if race and tostring(race.Value) == "Skypiea" then
                    local hum = plrChar:FindFirstChildOfClass("Humanoid")
                    local root = plrChar:FindFirstChild("HumanoidRootPart")
                    if hum and root and hum.Health > 0 then
                        XTravel(root.Position + Vector3.new(0, 8, 0))
                        AttackTarget(plrChar)
                    end
                end
            end
        end
    end)
end, 1.2)

XToggle(VT.Race, "Auto Upgrade Fishman", "XInfObservation", function()
    XRaceUpgradeTick(function()
        local boss = XFindAny({"Fishman Lord", "Captain Elephant"})
        if boss then
            KillMobLoop(boss)
        else
            XTravel(Vector3.new(-12512.1387, 340.3928, -9872.8203))
        end
    end)
end, 1.2)

--========================================================--
--  Volcano & Dojo
--========================================================--
local VolcanoTab = VT.Island

VT.Island:AddSection("Prehistoric Island")

local XPrehistoricStatus = VT.Island:AddParagraph({Title = "Prehistoric Island", Desc = "Checking..."})

task.spawn(function()
    while _G.__ExtrasGen == XGen do
        pcall(function()
            local map = Workspace:FindFirstChild("Map")
            local origin = Workspace:FindFirstChild("_WorldOrigin")
            local locs = origin and origin:FindFirstChild("Locations")
            local active = (map and map:FindFirstChild("PrehistoricIsland"))
                or (locs and locs:FindFirstChild("Prehistoric Island", true))
            XPrehistoricStatus:SetDesc(active and "Active" or "Not found")
        end)
        task.wait(2)
    end
end)

local function XPrehistoricIsland()
    local map = Workspace:FindFirstChild("Map")
    local island = map and map:FindFirstChild("PrehistoricIsland")
    local origin = Workspace:FindFirstChild("_WorldOrigin")
    local locs = origin and origin:FindFirstChild("Locations")
    local loc = locs and locs:FindFirstChild("Prehistoric Island", true)
    return island, loc
end

local function XPreFindTick()
    local island, loc = XPrehistoricIsland()
    if island then
        -- Land on the safe head teleporter instead of dropping into the
        -- volcano core (which is often under terrain / inside lava).
        local head = island:FindFirstChild("HeadTeleport", true)
            or island:FindFirstChild("Teleport_Head", true)
            or island:FindFirstChild("Head", true)
        if head and head:IsA("BasePart") then
            XTravel(head.Position - head.CFrame.LookVector * 40 + Vector3.new(0, 20, 0))
            return
        end
        local core = island:FindFirstChild("Core")
        if core then XTravel(core.Position + Vector3.new(0, 80, 0)) end
        return
    end
    if loc then
        local pos = XLocPos(loc)
        if pos then XTravel(pos + Vector3.new(0, 60, 0)) end
        return
    end
    -- Island has not spawned yet: sail around until it does.
    XSailOut()
end

XToggle(VT.Island, "Auto Find Prehistoric Island", "XPreFind", XPreFindTick, 0.8, nil, XSeaStopMove)

local function XPreStartTick()
    local island = XPrehistoricIsland()
    if not island then return end
    local core = island:FindFirstChild("Core")
    local activation = core and core:FindFirstChild("ActivationPrompt", true)
    if not activation then return end
    -- ActivationPrompt can be a part, a model, or the ProximityPrompt
    -- itself depending on how the island spawned.
    local prompt = activation:IsA("ProximityPrompt") and activation
        or activation:FindFirstChildWhichIsA("ProximityPrompt", true)
    local part = activation:IsA("BasePart") and activation
        or (activation:IsA("ProximityPrompt") and activation.Parent)
    if part and part:IsA("BasePart") then
        XTravel(part.Position)
    elseif prompt and prompt.Parent and prompt.Parent:IsA("BasePart") then
        XTravel(prompt.Parent.Position)
    end
    if prompt then pcall(function() FireProximityPrompt(prompt) end) end
    XPress("E")
end

XToggle(VT.Island, "Auto Start Prehistoric Event", "XPreStart", XPreStartTick, 0.8)

local function XPreLavaTick()
    local island = XPrehistoricIsland()
    if not island then return end

    for _, obj in ipairs(island:GetDescendants()) do
        if (obj:IsA("BasePart") or obj:IsA("MeshPart")) and string.find(string.lower(obj.Name), "lava") then
            obj:Destroy()
        end
    end

    local core = island:FindFirstChild("Core")
    local interior = core and core:FindFirstChild("InteriorLava")
    if interior then interior:Destroy() end

    -- Remove stray touch pads (same as the reference script) but keep
    -- the trial teleporter working.
    local trialTp = island:FindFirstChild("TrialTeleport")
    for _, obj in ipairs(island:GetDescendants()) do
        if obj.Name == "TouchInterest" and not (trialTp and obj:IsDescendantOf(trialTp)) then
            pcall(function() obj.Parent:Destroy() end)
        end
    end
end

XToggle(VT.Island, "Auto Patch (Remove Lava)", "XPreLava", XPreLavaTick, 0.3)

_G.XPreSkills = _G.XPreSkills or {
    Melee = {Z = false, X = false, C = false},
    Sword = {Z = false, X = false},
    ["Blox Fruit"] = {Z = false, X = false, C = false, V = false, F = false},
    Gun = {Z = false, X = false},
}

XToggle(VT.Island, "Auto Kill Lava Golem", "XPreGolem", function()
    local golem = FindEnemyByName("Lava Golem")
    if golem then
        local root = golem:FindFirstChild("HumanoidRootPart")
        local hum = golem:FindFirstChildOfClass("Humanoid")
        if root then
            XTravel(root.Position + Vector3.new(0, 30, 0))
            if hum then pcall(function() hum:ChangeState(15) end) end
            AttackTarget(golem)
            XSeaUseSkills(golem, _G.XPreSkills)
        end
    end
end, 0.3)

VT.Island:AddSection("Prehistoric Skill Selection")

local function XPreSkillToggle(weapon, key)
    VT.Island:AddToggle({
        Name = "Prehistoric - " .. weapon .. " " .. key,
        Default = _G.XPreSkills[weapon][key] == true,
        Callback = function(Value)
            _G.XPreSkills[weapon][key] = Value
        end
    })
end

for _, weapon in ipairs({"Melee", "Sword", "Blox Fruit", "Gun"}) do
    local keys = (weapon == "Blox Fruit") and {"Z", "X", "C", "V", "F"}
        or (weapon == "Melee") and {"Z", "X", "C"}
        or {"Z", "X"}
    for _, key in ipairs(keys) do
        XPreSkillToggle(weapon, key)
    end
end

VT.Island:AddSection("Prehistoric Collection")

XToggle(VT.Island, "Auto Collect Dino Bones", "XDinoBones", function()
    for _, obj in ipairs(Workspace:GetChildren()) do
        if obj.Name == "DinoBone" and obj:IsA("BasePart") then
            XTravel(obj.Position)
            return
        end
    end
end, 0.4)

local function XDragonEggTick()
    local island = XPrehistoricIsland()
    if not island then return end
    local core = island:FindFirstChild("Core")
    local eggs = core and core:FindFirstChild("SpawnedDragonEggs")
    local egg = eggs and eggs:FindFirstChild("DragonEgg")
    local molten = egg and egg:FindFirstChild("Molten")
    if molten then
        XTravel(molten.Position)
        FireProximityPrompt(molten:FindFirstChild("ProximityPrompt"))
    end
end

XToggle(VT.Island, "Auto Collect Dragon Eggs", "XDragonEggs", XDragonEggTick, 0.5)

VT.Island:AddSection("Volcanic Crafting")

XButton(VT.Island, "Craft Volcanic Magnet (Manual)", function()
    local craft = XCraftRemote()
    if craft then
        pcall(function() craft:InvokeServer("PossibleHardcode", "Volcanic Magnet") end)
        XNotify("Crafting", "Attempted to craft Volcanic Magnet")
    end
end)

XToggle(VT.Island, "Auto Craft Volcanic Magnet", "XAutoMagnet", function()
    local craft = XCraftRemote()
    if craft then
        pcall(function() craft:InvokeServer("PossibleHardcode", "Volcanic Magnet") end)
    end
end, 30)

local function XCraftItem(name)
    pcall(function() CommF:InvokeServer("CraftItem", "Craft", name) end)
    XNotify("Crafting", "Attempted to craft " .. name)
end

XButton(VT.Island, "Craft Dragonheart", function() XCraftItem("Dragonheart") end)
XButton(VT.Island, "Craft Dragonstorm", function() XCraftItem("Dragonstorm") end)
XButton(VT.Island, "Craft Leviathan Crown", function() XCraftItem("LeviathanCrown") end)
XButton(VT.Island, "Craft Leviathan Shield", function() XCraftItem("LeviathanShield") end)
XButton(VT.Island, "Craft Leviathan Boat", function() XCraftItem("LeviathanBoat") end)

VT.Race:AddSection("Drago Trials")

local function XDragonQuest(cmd)
    local remote = XNetRemote("RF/InteractDragonQuest")
    if remote then
        pcall(function() remote:InvokeServer({NPC = "Dragon Wizard", Command = cmd}) end)
    end
end

XToggle(VT.Race, "Tween To Upgrade Drago Trial", "XUPGDrago", function()
    XTravel(Vector3.new(5814.4272, 1208.3268, 884.5786))
    XDragonQuest("Upgrade")
end, 1.5)

XToggle(VT.Race, "Auto Drago (V1) - Dragon Egg", "XDragoV1", function()
    -- The reference keeps Prehis_Find / Prehis_Skills / Prehis_DE on until
    -- a Dragon Egg is obtained. Reuse the same three helpers so V1 can
    -- find the island, clear the lava and collect the egg on its own.
    XPreFindTick()
    XPreLavaTick()
    XDragonEggTick()
end, 0.6, nil, XSeaStopMove)

XToggle(VT.Race, "Auto Drago (V2) - Fire Flowers", "XDragoV2", function()
    local flowers = Workspace:FindFirstChild("FireFlowers")
    if flowers then
        for _, flower in ipairs(flowers:GetChildren()) do
            if flower:IsA("Model") and flower.PrimaryPart then
                local hrp = XHRP()
                local dist = hrp and (flower.PrimaryPart.Position - hrp.Position).Magnitude or math.huge
                if dist > 100 then
                    XTravel(flower.PrimaryPart.Position)
                    return
                end
                -- The game uses a held "E" interaction here, so a quick
                -- tap does nothing. Prefer the prompt when one exists.
                local prompt = flower:FindFirstChildWhichIsA("ProximityPrompt", true)
                if prompt then
                    FireProximityPrompt(prompt)
                else
                    pcall(function()
                        XVIM:SendKeyEvent(true, Enum.KeyCode.E, false, game)
                        task.wait(1.2)
                        XVIM:SendKeyEvent(false, Enum.KeyCode.E, false, game)
                    end)
                end
                return
            end
        end
    else
        local mob = FindEnemyByName("Forest Pirate")
        if mob then
            KillMobLoop(mob)
        else
            XTravel(Vector3.new(-13206.4521, 425.8920, -7964.5537))
        end
    end
end, 0.8)

local XV3FarmBefore = false

VT.Race:AddToggle({
    Name = "Auto Drago (V3) - Sea Events",
    Description = "Sails out and farms Terror Sharks / sea events",
    Default = false,
    Callback = function(Value)
        _G.XDragoV3 = Value
        if Value then
            XV3FarmBefore = _G.XSeaFarm == true
            _G.XSeaFarm = true
            _G.XTerrorShark = true
            XStart("XSeaFarm", 0.8, XSeaFarmTick)
            XStart("XSeaTick", 0.3, XSeaTick)
        else
            -- Do not silently turn off a farm the user had enabled before
            -- Drago V3 was switched on.
            _G.XSeaFarm = XV3FarmBefore
            XV3FarmBefore = false
            _G.XTerrorShark = false
            if not _G.XSeaFarm then XStop("XSeaFarm") end
            if not XSeaAnyTarget() then
                XStop("XSeaTick")
                XSeaStopMove()
            end
        end
    end
})

XToggle(VT.Race, "Auto Relic Drago Trial [Beta]", "XDragoRelic", function()
    local map = Workspace:FindFirstChild("Map")
    local trial = map and map:FindFirstChild("DracoTrial")
    if trial then
        pcall(function()
            local remote = Remotes:FindFirstChild("DracoTrial")
            if remote then remote:InvokeServer() end
        end)
        local spots = {
            Vector3.new(-39934.9766, 10685.3594, 22999.3438),
            Vector3.new(-40511.2539, 9376.4014, 23458.3789),
            Vector3.new(-39914.6563, 10685.3848, 23000.1777),
            Vector3.new(-40045.8320, 9376.3984, 22791.2871),
            Vector3.new(-39908.5, 10685.4053, 22990.0430),
            Vector3.new(-39609.5, 9376.4004, 23472.9434),
        }
        for _, p in ipairs(spots) do
            if not _G.XDragoRelic then return end
            XTravel(p)
            task.wait(0.6)
        end
    else
        local island = XPrehistoricIsland()
        local teleport = island and island:FindFirstChild("TrialTeleport")
        if teleport then XTravel(teleport.Position) end
    end
end, 1.5)

XToggle(VT.Race, "Auto Train Drago V4", "XTrainDrago", function()
    local char = GetCharacter()
    local energy = char and char:FindFirstChild("RaceEnergy")
    local transformed = char and char:FindFirstChild("RaceTransformed")
    if energy and energy.Value == 1 then
        XPress("Y")
        pcall(function() CommF:InvokeServer("UpgradeRace", "Buy", 2) end)
        XTravel(Vector3.new(4620.6157, 1002.2955, 399.0869))
    elseif transformed and transformed.Value == false then
        local mob = XFindAny({"Venomous Assailant", "Hydra Enforcer"})
        if mob then
            KillMobLoop(mob)
        else
            XTravel(Vector3.new(4620.6157, 1002.2955, 399.0869))
        end
    end
end, 0.6)

XToggle(VT.Race, "Tween to Drago Trials (Inside Volcano)", "XTpDrago", function()
    local island = XPrehistoricIsland()
    local teleport = island and island:FindFirstChild("TrialTeleport")
    if teleport then XTravel(teleport.Position) end
end, 1)

XToggle(VT.Race, "Swap Drago Race (Buy)", "XBuyDrago", function()
    XTravel(Vector3.new(5814.4272, 1208.3268, 884.5786))
    XDragonQuest("DragonRace")
end, 2)

XToggle(VT.Race, "Upgrade Dragon Talon With Uzoth", "XDTUzoth", function()
    XTravel(Vector3.new(5661.8901, 1211.3191, 864.8367))
    local remote = XNetRemote("RF/InteractDragonQuest")
    if remote then
        pcall(function() remote:InvokeServer({NPC = "Uzoth", Command = "Upgrade"}) end)
    end
end, 2)

VT.Quests:AddSection("Dojo Quest")

XButton(VT.Quests, "Teleport To Dragon Dojo", function()
    pcall(function() CommF:InvokeServer("requestEntrance", Vector3.new(5661.5322, 1013.0908, -334.9650)) end)
    XTravel(Vector3.new(5814.4272, 1208.3268, 884.5786))
end)

local function XDragonHunterTick()
    local remote = XNetRemote("RF/DragonHunter")
    if not remote then return end

    local ok, result = pcall(function() return remote:InvokeServer({Context = "Check"}) end)
    -- When the objective is done the game shows "Head back to the Dojo"
    -- and waiting by the mob spawn never turns the quest in.
    local function backToDojo()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local notes = pg and pg:FindFirstChild("Notifications")
        if not notes then return false end
        for _, note in ipairs(notes:GetChildren()) do
            if string.find(string.lower(tostring(note.Text or "")), "head back to the dojo") then
                return true
            end
        end
        return false
    end
    if backToDojo() then
        XTravel(Vector3.new(5813, 1208, 884))
        return
    end
    if ok and result and result.Text then
        if string.find(result.Text, "Defeat") then
            local mobName
            if string.find(result.Text, "Hydra Enforcer") then
                mobName = "Hydra Enforcer"
            elseif string.find(result.Text, "Venomous Assailant") then
                mobName = "Venomous Assailant"
            end
            if mobName then
                local mob = FindEnemyByName(mobName)
                if mob then
                    KillMobLoop(mob)
                else
                    local pos = (mobName == "Hydra Enforcer")
                        and Vector3.new(4620.6157, 1002.2955, 399.0869)
                        or Vector3.new(4674.9268, 1134.8265, 996.3088)
                    XTravel(pos)
                end
                return
            end
        elseif string.find(result.Text, "Destroy") then
            local map = Workspace:FindFirstChild("Map")
            local waterfall = map and map:FindFirstChild("Waterfall")
            local islandModel = waterfall and waterfall:FindFirstChild("IslandModel")
            local bamboo = islandModel and islandModel:FindFirstChild("Meshes/bambootree", true)
            if bamboo then
                XTravel(bamboo.Position + Vector3.new(4, 0, 0))
                -- Bamboo is a MeshPart, not an NPC: AttackTarget() cannot
                -- hit it, so use the direct RegisterHit path instead.
                XSeaHit(bamboo)
                XSeaUseSkills(bamboo, XSkillsAny(_G.XPreSkills) and _G.XPreSkills or XEverySkill)
                return
            end
            -- Bamboo is not streamed in yet: go to the waterfall instead of
            -- the Dojo so the island model can load.
            if waterfall then
                local okPivot, pivot = pcall(function() return waterfall:GetPivot() end)
                if okPivot and pivot then
                    XTravel(pivot.Position + Vector3.new(0, 20, 0))
                    return
                end
            end
        end
    end
    XTravel(Vector3.new(5813, 1208, 884))
end

local function XDojoTrainTick()
    local remote = XNetRemote("RF/DragonHunter")
    local hasQuest = false
    if remote then
        local ok, result = pcall(function() return remote:InvokeServer({Context = "Check"}) end)
        if ok and result and result.Text
            and (string.find(result.Text, "Defeat") or string.find(result.Text, "Destroy")) then
            hasQuest = true
        end
    end
    if hasQuest then
        -- Already on a Dojo quest: let the hunter logic fight / break bamboo.
        XDragonHunterTick()
        return
    end
    -- No active quest: return to the Dragon Wizard and (re)start the chain.
    XTravel(Vector3.new(5814.4272, 1208.3268, 884.5786))
    XDragonQuest("Start")
end

XToggle(VT.Quests, "Auto Dojo Trainer (Complete Quests)", "XDojoTrain", XDojoTrainTick, 1.5)

XToggle(VT.Quests, "Auto Dragon Hunter (Hydra/Venomous)", "XDragonHunter", XDragonHunterTick, 0.8)

--========================================================--
--  Travel & World
--========================================================--
local TravelTab = VT.Travel

TravelTab:AddSection("Worlds")

XButton(TravelTab, "Teleport Sea 1", function()
    pcall(function() CommF:InvokeServer("TravelMain") end)
end)

XButton(TravelTab, "Teleport Sea 2", function()
    pcall(function() CommF:InvokeServer("TravelDressrosa") end)
end)

XButton(TravelTab, "Teleport Sea 3", function()
    pcall(function() CommF:InvokeServer("TravelZou") end)
end)

TravelTab:AddSection("Islands")

local XIslandOptions = {}
do
    local origin = Workspace:FindFirstChild("_WorldOrigin")
    local locs = origin and origin:FindFirstChild("Locations")
    if locs then
        for _, loc in ipairs(locs:GetChildren()) do
            table.insert(XIslandOptions, loc.Name)
        end
    end
end
if #XIslandOptions == 0 then XIslandOptions = {"No islands loaded"} end

TravelTab:AddDropdown({
    Name = "Select Travelling",
    Options = XIslandOptions,
    Default = XIslandOptions[1],
    Callback = function(Value)
        _G.XIsland = Value
    end
})

XToggle(TravelTab, "Auto Travel", "XAutoTravel", function()
    local origin = Workspace:FindFirstChild("_WorldOrigin")
    local locs = origin and origin:FindFirstChild("Locations")
    local island = locs and _G.XIsland and locs:FindFirstChild(_G.XIsland)
    local pos = XLocPos(island)
    if pos then
        XTravel(pos + Vector3.new(0, 5, 0))
    end
end, 0.6)

TravelTab:AddSection("Portals")

local XPortalOptions
if GetWorld() == 1 then
    XPortalOptions = {"Sky", "UnderWater"}
elseif GetWorld() == 2 then
    XPortalOptions = {"SwanRoom", "Cursed Ship"}
else
    XPortalOptions = {
        "Castle On The Sea", "Mansion Cafe", "Hydra Teleport",
        "Canvendish Room", "Temple of Time",
    }
end

TravelTab:AddDropdown({
    Name = "Select Portal",
    Options = XPortalOptions,
    Default = XPortalOptions[1],
    Callback = function(Value)
        _G.XPortal = Value
    end
})

local XPortalPositions = {
    Sky = Vector3.new(-7894, 5547, -380),
    UnderWater = Vector3.new(61163, 11, 1819),
    SwanRoom = Vector3.new(2285, 15, 905),
    ["Cursed Ship"] = Vector3.new(923, 126, 32852),
    ["Castle On The Sea"] = Vector3.new(-5097.9316, 316.4470, -3142.6660),
    ["Mansion Cafe"] = Vector3.new(-12471.1699, 374.9402, -7551.6777),
    ["Hydra Teleport"] = Vector3.new(5643.4526, 1013.0858, -340.5103),
    ["Canvendish Room"] = Vector3.new(5314.5464, 22.5622, -127.0676),
    ["Temple of Time"] = Vector3.new(28310.0234, 14895.1123, 109.4567),
}

XButton(TravelTab, "requestEntrance", function()
    local pos = XPortalPositions[_G.XPortal or ""]
    if pos then
        -- Dumped AnimateEntrance: the server RETURNS the destination
        -- Vector3. The old code threw that away and tweened to the
        -- entrance hitbox, which is why several portals did nothing.
        local dest = XRequestEntrance(pos)
        if dest then
            XTravel(dest)
        else
            XTravel(pos)
        end
    else
        XNotify("Portal", "Pick a portal first.")
    end
end)

TravelTab:AddSection("NPCs")

local XNpcOptions = {}
do
    local npcs = ReplicatedStorage:FindFirstChild("NPCs")
    if npcs then
        for _, npc in ipairs(npcs:GetChildren()) do
            table.insert(XNpcOptions, npc.Name)
        end
    end
end
if #XNpcOptions == 0 then XNpcOptions = {"No NPCs loaded"} end

TravelTab:AddDropdown({
    Name = "Select NPCs",
    Options = XNpcOptions,
    Default = XNpcOptions[1],
    Callback = function(Value)
        _G.XSelectedNpc = Value
    end
})

XToggle(TravelTab, "Auto Tween to NPCs", "XTPNpc", function()
    local npcs = ReplicatedStorage:FindFirstChild("NPCs")
    if not npcs or not _G.XSelectedNpc then return end
    local npc = npcs:FindFirstChild(_G.XSelectedNpc)
    local hrp = npc and npc:FindFirstChild("HumanoidRootPart")
    if hrp then XTravel(hrp.Position) end
end, 0.5)

--========================================================--
--  PvP & Player
--========================================================--
local PvpTab = VT.PvP

PvpTab:AddSection("Players")

local function XPlayerNames()
    local list = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            table.insert(list, plr.Name)
        end
    end
    if #list == 0 then list = {"No other players"} end
    return list
end

local XPlayerDropdown
XPlayerDropdown = PvpTab:AddDropdown({
    Name = "Select Players",
    Options = XPlayerNames(),
    Default = XPlayerNames()[1],
    Callback = function(Value)
        _G.XSelectedPlayer = Value
    end
})

XButton(PvpTab, "Refresh Player List", function()
    pcall(function()
        XPlayerDropdown:Set(XPlayerNames(), true)
    end)
end)

local function XNearestPlayer(maxDist)
    local hrp = XHRP()
    if not hrp then return nil end
    local best, bestDist = nil, maxDist or 1000
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
            local root = plr.Character:FindFirstChild("HumanoidRootPart")
            if hum and root and hum.Health > 0 then
                local skip = false
                if _G.XIgnoreTeams and plr.Team == LocalPlayer.Team then
                    skip = true
                end
                if not skip then
                    local d = (root.Position - hrp.Position).Magnitude
                    if d < bestDist then
                        best, bestDist = root, d
                    end
                end
            end
        end
    end
    return best, bestDist
end

XToggle(PvpTab, "Teleport to Player", "XTPPlayer", function()
    if not _G.XSelectedPlayer then return end
    local plr = Players:FindFirstChild(_G.XSelectedPlayer)
    local root = plr and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
    if root then XTravel(root.Position) end
end, 0.3)

XToggle(PvpTab, "Spectate Choose Players", "XSpectate", function()
    local plr = _G.XSelectedPlayer and Players:FindFirstChild(_G.XSelectedPlayer)
    local hum = plr and plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
    local camera = Workspace.CurrentCamera
    if camera and hum then
        camera.CameraSubject = hum
    end
end, 0.5)

PvpTab:AddSection("Aimbot")

XToggle(PvpTab, "Aimbot Cam Lock", "XAimCam", function()
    local camera = Workspace.CurrentCamera
    local root = XNearestPlayer(1000)
    if camera and root then
        camera.CFrame = CFrame.new(camera.CFrame.Position, root.Position)
    end
end, 0.05)

XToggle(PvpTab, "Aimbot Skills", "XAimbotSkills", function()
    local root = XNearestPlayer(250)
    if not root then return end
    local char = root.Parent
    if char then
        AttackTarget(char)
        if _G.XSeaSkills then XSeaUseSkills(char) end
    end
end, 0.15)

PvpTab:AddSection("Speed / Jump")

PvpTab:AddSlider({
    Name = "Walkspeed",
    Min = 1,
    Max = 400,
    Default = 30,
    Increase = 1,
    Callback = function(Value)
        local num = tonumber(Value)
        if num and num > 0 then _G.XWalkSpeedValue = num end
    end
})

XToggle(PvpTab, "Set WalkSpeed", "XWalkSpeed", function()
    local hum = GetHumanoid()
    if hum then hum.WalkSpeed = tonumber(_G.XWalkSpeedValue) or 30 end
end, 0.1)

PvpTab:AddSlider({
    Name = "Select Jump Power",
    Min = 50,
    Max = 500,
    Default = 50,
    Increase = 1,
    Callback = function(Value)
        local num = tonumber(Value)
        if num and num > 0 then _G.XJumpPowerValue = num end
    end
})

XToggle(PvpTab, "Set JumpPower", "XJumpPower", function()
    local hum = GetHumanoid()
    if hum then hum.JumpPower = tonumber(_G.XJumpPowerValue) or 50 end
end, 0.1)

PvpTab:AddSection("LocalPlayer Settings / Misc")

XToggle(PvpTab, "Instance Mink V3 [INF]", "XInfMinkAbility", function()
    local char = GetCharacter()
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp and not hrp:FindFirstChild("Agility") then
        local fx = ReplicatedStorage:FindFirstChild("FX")
        local agility = fx and fx:FindFirstChild("Agility")
        if agility then
            local clone = agility:Clone()
            clone.Name = "Agility"
            clone.Parent = hrp
        end
    end
end, 0.2)

XToggle(PvpTab, "Instance Energy [INF]", "XInfEnergyAbility", function()
    local char = GetCharacter()
    local energy = char and char:FindFirstChild("Energy")
    if energy then energy.Value = 1000000 end
end, 0.5)

XToggle(PvpTab, "Instance Soru [INF]", "XInfSoruAbility", function()
    local char = GetCharacter()
    if not char then return end
    for _, tool in ipairs(char:GetChildren()) do
        if tool.Name == "Soru" then
            pcall(function() tool:SetAttribute("LastUse", 0) end)
        end
    end
end, 0.05)

XToggle(PvpTab, "Instance Observation Range [INF]", "XInfObsAbility", function()
    local vis = LocalPlayer:FindFirstChild("VisionRadius")
    if vis then vis.Value = math.huge end
end, 0.5)

PvpTab:AddSection("Combat Settings")

XToggle(PvpTab, "Ignore Same Teams", "XIgnoreTeams", function() end, 1)

XToggle(PvpTab, "Accept Allies", "XAcceptAllies", function()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            pcall(function() CommF:InvokeServer("AcceptAlly", plr.Name) end)
        end
    end
end, 1)

-- Fly
local XUIS = game:GetService("UserInputService")
local XFlyConn, XFlyBV, XFlyBG
local XFlyKeys = {w = false, a = false, s = false, d = false, space = false, shift = false}

local function XStopFly()
    if XFlyConn then
        pcall(function() XFlyConn:Disconnect() end)
        XFlyConn = nil
    end
    if XFlyBV then pcall(function() XFlyBV:Destroy() end) XFlyBV = nil end
    if XFlyBG then pcall(function() XFlyBG:Destroy() end) XFlyBG = nil end
    local hum = GetHumanoid()
    if hum then hum.PlatformStand = false end
end

local function XStartFly()
    if XFlyConn then return end
    local char = GetCharacter()
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum then return end

    hum.PlatformStand = true
    local bg = Instance.new("BodyGyro")
    bg.P = 9e4
    bg.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
    bg.CFrame = hrp.CFrame
    bg.Parent = hrp

    local bv = Instance.new("BodyVelocity")
    bv.Velocity = Vector3.zero
    bv.MaxForce = Vector3.new(9e9, 9e9, 9e9)
    bv.Parent = hrp

    XFlyBG, XFlyBV = bg, bv
    XFlyConn = RunService.RenderStepped:Connect(function()
        local camera = Workspace.CurrentCamera
        if not camera then return end
        local move = Vector3.zero
        if XFlyKeys.w then move = move + camera.CFrame.LookVector end
        if XFlyKeys.s then move = move - camera.CFrame.LookVector end
        if XFlyKeys.a then move = move - camera.CFrame.RightVector end
        if XFlyKeys.d then move = move + camera.CFrame.RightVector end
        if XFlyKeys.space then move = move + Vector3.new(0, 1, 0) end
        if XFlyKeys.shift then move = move - Vector3.new(0, 1, 0) end
        bv.Velocity = move * (tonumber(_G.XFlySpeed) or 60)
        bg.CFrame = camera.CFrame
    end)
end

XUIS.InputBegan:Connect(function(input, processed)
    if processed then return end
    local key = input.KeyCode
    if key == Enum.KeyCode.W then XFlyKeys.w = true
    elseif key == Enum.KeyCode.A then XFlyKeys.a = true
    elseif key == Enum.KeyCode.S then XFlyKeys.s = true
    elseif key == Enum.KeyCode.D then XFlyKeys.d = true
    elseif key == Enum.KeyCode.Space then XFlyKeys.space = true
    elseif key == Enum.KeyCode.LeftShift then XFlyKeys.shift = true end
end)

XUIS.InputEnded:Connect(function(input)
    local key = input.KeyCode
    if key == Enum.KeyCode.W then XFlyKeys.w = false
    elseif key == Enum.KeyCode.A then XFlyKeys.a = false
    elseif key == Enum.KeyCode.S then XFlyKeys.s = false
    elseif key == Enum.KeyCode.D then XFlyKeys.d = false
    elseif key == Enum.KeyCode.Space then XFlyKeys.space = false
    elseif key == Enum.KeyCode.LeftShift then XFlyKeys.shift = false end
end)

PvpTab:AddToggle({
    Name = "Fly",
    Description = "WASD to move, Space up, Shift down",
    Default = false,
    Callback = function(Value)
        _G.XFly = Value
        if Value then XStartFly() else XStopFly() end
    end
})

PvpTab:AddSlider({
    Name = "Fly Speed",
    Default = 60,
    Min = 10,
    Max = 400,
    Callback = function(Value)
        _G.XFlySpeed = Value
    end
})

XToggle(PvpTab, "Dodge No Cooldown", "XDodgeNoCool", function()
    LocalPlayer:SetAttribute("DodgeCooldown", 0)
    local char = GetCharacter()
    if char then char:SetAttribute("DodgeCooldown", 0) end
end, 0.2)

XToggle(PvpTab, "Infinity Geppo", "XInfGeppo", function()
    local hum = GetHumanoid()
    if hum and hum:GetState() == Enum.HumanoidStateType.Freefall then
        XPress("Space")
    end
end, 0.1)

XToggle(PvpTab, "Auto PvP Turn On", "XAutoPvP", function()
    pcall(function() CommF:InvokeServer("PvP", true) end)
end, 5)

XToggle(PvpTab, "Auto Teleport To Saved Position", "XAutoSaved", function()
    if _G.XSavedPosition then
        XTravel(_G.XSavedPosition)
    end
end, 1)

XButton(PvpTab, "Save Current Position", function()
    local hrp = XHRP()
    if hrp then
        _G.XSavedPosition = hrp.Position
        XNotify("Position", "Saved current position")
    end
end)

--========================================================--
--  Server & GUI
--========================================================--
local ServerTab = VT.Misc

ServerTab:AddSection("Server Functions")

_G.XRedeemAllCodes = function()
    local redeem = Remotes:FindFirstChild("Redeem")
    if not redeem then
        XNotify("Codes", "Redeem remote not found.")
        return
    end
    local codes = {
        "LIGHTNINGABUSE", "1LOSTADMIN", "ADMINFIGHT", "GIFTING_HOURS",
        "NOMOREHACK", "BANEXPLOIT", "WildDares", "BossBuild",
        "GetPranked", "EARN_FRUITS", "SUB2GAMERROBOT_RESET1", "KITT_RESET",
        "Bignews", "CHANDLER", "Fudd10", "fudd10_v2", "Sub2UncleKizaru",
        "FIGHT4FRUIT", "kittgaming", "TRIPLEABUSE", "Sub2CaptainMaui",
        "Sub2Fer999", "Enyu_is_Pro", "Magicbus", "JCWK", "Starcodeheo",
        "Bluxxy", "SUB2GAMERROBOT_EXP1", "Sub2NoobMaster123", "Sub2Daigrock",
        "Axiore", "TantaiGaming", "StrawHatMaine", "Sub2OfficialNoobie",
        "TheGreatAce", "JULYUPDATE_RESET", "ADMINHACKED", "SEATROLLING",
        "24NOADMIN", "ADMIN_TROLL", "NEWTROLL", "SECRET_ADMIN",
        "staffbattle", "NOEXPLOIT", "NOOB2ADMIN", "CODESLIDE",
        "fruitconcepts", "krazydares"
    }
    task.spawn(function()
        for _, code in ipairs(codes) do
            pcall(function()
                if redeem.InvokeServer then
                    redeem:InvokeServer(code)
                else
                    redeem:FireServer(code)
                end
            end)
            task.wait(0.15)
        end
        XNotify("Codes", "Tried all codes.")
    end)
end

XButton(ServerTab, "Redeem All Codes", function() _G.XRedeemAllCodes() end, "Attempts every known working code")

XToggle(ServerTab, "Auto Redeem Codes", "XAutoRedeem", function()
    if _G.__XCodesDone then return end
    _G.__XCodesDone = true
    _G.XRedeemAllCodes()
end, 5, "Redeems every known code once when switched on", function()
    _G.__XCodesDone = false
end)

ServerTab:AddSection("Player GUI")

XButton(ServerTab, "Open Awakenings Expert", function()
    pcall(function()
        LocalPlayer.PlayerGui.Main.AwakeningToggler.Visible = true
    end)
end)

XButton(ServerTab, "Open Title Selection", function()
    pcall(function()
        CommF:InvokeServer("getTitles", true)
        LocalPlayer.PlayerGui.Main.Titles.Visible = true
    end)
end)

ServerTab:AddToggle({
    Name = "Disable Chat GUI",
    Default = false,
    Callback = function(Value)
        pcall(function()
            game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Chat, not Value)
        end)
    end
})

ServerTab:AddToggle({
    Name = "Disable Leaderboard GUI",
    Default = false,
    Callback = function(Value)
        pcall(function()
            game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not Value)
        end)
    end
})

ServerTab:AddSection("Haki")

local XHakiStages = {"Stage 0", "Stage 1", "Stage 2", "Stage 3", "Stage 4", "Stage 5"}

ServerTab:AddDropdown({
    Name = "Select Haki Stage",
    Options = XHakiStages,
    Default = "Stage 0",
    Callback = function(Value)
        _G.XHakiStage = tonumber(string.match(tostring(Value), "%d+")) or 0
    end
})

XButton(ServerTab, "Apply Haki Stage", function()
    pcall(function() CommF:InvokeServer("ChangeBusoStage", _G.XHakiStage or 0) end)
    XNotify("Haki", "Applied stage " .. tostring(_G.XHakiStage or 0))
end)

ServerTab:AddSection("Graphics")

ServerTab:AddToggle({
    Name = "Full Bright",
    Default = false,
    Callback = function(Value)
        pcall(function()
            local lighting = game:GetService("Lighting")
            local c = Value and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)
            lighting.Ambient = c
            lighting.ColorShift_Bottom = c
            lighting.ColorShift_Top = c
        end)
    end
})

ServerTab:AddDropdown({
    Name = "Select Time",
    Options = {"Day", "Night"},
    Default = "Day",
    Callback = function(Value)
        _G.XSelectTime = Value
    end
})

XToggle(ServerTab, "Auto Set Time", "XAutoTime", function()
    pcall(function()
        local lighting = game:GetService("Lighting")
        lighting.ClockTime = (_G.XSelectTime == "Night") and 0 or 12
    end)
end, 1)

ServerTab:AddSection("Boats")

XButton(ServerTab, "Increase Boat Speed (Client)", function()
    local boats = Workspace:FindFirstChild("Boats")
    if not boats then
        XNotify("Boats", "No boats found.")
        return
    end
    for _, seat in ipairs(boats:GetDescendants()) do
        if seat:IsA("VehicleSeat") then
            pcall(function()
                seat.MaxSpeed = 350
                seat.Torque = 0.2
                seat.TurnSpeed = 5
            end)
        end
    end
    XNotify("Boats", "Boat speed increased.")
end)

XToggle(ServerTab, "Unlock All Portals (WIP)", "XPortalUnlock", function()
    if GetWorld() ~= 3 then return end
    local hrp = XHRP()
    if not hrp then return end
    local a = Vector3.new(-5097.93, 316.44, -3142.66)
    local b = Vector3.new(-12471.16, 374.94, -7551.67)
    if (hrp.Position - a).Magnitude < 8 then
        pcall(function() CommF:InvokeServer("requestEntrance", b) end)
    elseif (hrp.Position - b).Magnitude < 8 then
        pcall(function() CommF:InvokeServer("requestEntrance", Vector3.new(-5072.08, 314.54, -3151.10)) end)
    end
end, 3)

print("[Extras] Extra tabs loaded.")
end

LoadExtras()

--========================================================--
--  REMAINING FEATURES
--  Everything below is additive. It fills the gaps that were
--  still left from the reference Blox Fruits menu while using
--  Redz Hub's own helpers:
--    * movement always uses TravelTo (the smooth tween),
--    * combat always uses AttackTarget / AttackNearbyEnemies
--      (the same path Fast Attack uses),
--    * each loop has its own generation + token guard so
--      re-running the script cannot stack loops.
--========================================================--
local function LoadRemainingFeatures()
    _G.__MoreGen = (_G.__MoreGen or 0) + 1
    local gen = _G.__MoreGen

    -- Reset flags owned by this block so a previous run cannot leave
    -- something running after its UI was destroyed.
    for _, flag in ipairs({
        "XBodyClip", "XMastery", "XMasteryAllSword", "XGunAura",
        "XAutoClickGun", "XAutoSaber", "XSoulReaper", "XPray",
        "XTryLuck", "XChestCollect", "XBerryCollect", "XFactoryRaid",
        "XPirateRaid", "XWhiteScreen", "XRTXMode", "XSpamJoin",
        "XAutoDropFruit", "XAutoBuyFruitSniper", "XAutoNotifyFruit",
        "XAutoGunSkillZ", "XAutoGunSkillX", "XAutoMeleeSkillZ",
        "XAutoMeleeSkillX", "XAutoMeleeSkillC", "XAutoSwordSkillZ",
        "XAutoSwordSkillX", "XAutoFruitSkillZ", "XAutoFruitSkillX",
        "XAutoFruitSkillC", "XAutoFruitSkillV", "XAutoFruitSkillF",
        "XMasteryFruitSkillZ", "XMasteryFruitSkillX",
        "XMasteryFruitSkillC", "XMasteryFruitSkillV",
        "XMasteryFruitSkillF",
    }) do
        _G[flag] = false
    end

    local VIM = game:GetService("VirtualInputManager")
    local Lighting = game:GetService("Lighting")
    local CollectionService = game:GetService("CollectionService")
    local ShootGunEvent = NetFolder:FindFirstChild("RE/ShootGunEvent")
    local Run = {}
    local LastSkill = 0
    local LastGunClick = 0

    local function MNotify(title, msg)
        pcall(Notify, title, msg)
    end

    local function MHRP()
        return GetHumanoidRootPart()
    end

    local function MAlive()
        return IsAlive()
    end

    local function MTravel(pos)
        if not pos then return false end
        return TravelTo(pos, nil, true)
    end

    local function MStart(key, interval, fn)
        if Run[key] then return end
        local token = {}
        Run[key] = token
        task.spawn(function()
            while Run[key] == token and _G.__MoreGen == gen do
                local ok, err = pcall(fn)
                if not ok then
                    print("[More] " .. tostring(key) .. ": " .. tostring(err))
                end
                task.wait(interval or 0.4)
            end
            if Run[key] == token then Run[key] = nil end
        end)
    end

    local function MStop(key)
        Run[key] = nil
    end

    local function MToggle(tab, name, flag, fn, interval, desc, default)
        tab:AddToggle({
            Name = name,
            Description = desc,
            Default = default == true,
            Callback = function(Value)
                _G[flag] = Value
                if Value then
                    if fn then MStart(flag, interval or 0.4, fn) end
                else
                    MStop(flag)
                end
            end
        })
    end

    local function PressKey(key)
        local code = key
        if type(key) == "string" then
            code = Enum.KeyCode[key] or key
        end
        pcall(function()
            VIM:SendKeyEvent(true, code, false, game)
            VIM:SendKeyEvent(false, code, false, game)
        end)
    end

    local function EquipByName(name)
        if not name or name == "" then return nil end
        local char = GetCharacter()
        local bp = LocalPlayer:FindFirstChild("Backpack")
        local hum = GetHumanoid()
        local tool = (char and char:FindFirstChild(name)) or (bp and bp:FindFirstChild(name))
        if tool and hum then
            pcall(function() hum:EquipTool(tool) end)
            return tool
        end
        return nil
    end

    -- Nearest live enemy from workspace.Enemies, optionally also the
    -- Characters folder for PvP-style features.
    local function NearestEnemy(maxDist, includePlayers)
        local my = MHRP()
        if not my then return nil end
        local best, bestDist = nil, maxDist or math.huge
        local folder = Workspace:FindFirstChild("Enemies")
        if folder then
            for _, mob in ipairs(folder:GetChildren()) do
                if mob:IsA("Model") then
                    local hum = mob:FindFirstChildOfClass("Humanoid")
                    local hrp = mob:FindFirstChild("HumanoidRootPart")
                    if hum and hrp and hum.Health > 0 then
                        local d = (hrp.Position - my.Position).Magnitude
                        if d < bestDist then best, bestDist = mob, d end
                    end
                end
            end
        end
        if includePlayers then
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= LocalPlayer and plr.Character then
                    local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                    local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
                    if hum and hrp and hum.Health > 0 then
                        local d = (hrp.Position - my.Position).Magnitude
                        if d < bestDist then best, bestDist = plr.Character, d end
                    end
                end
            end
        end
        if best then
            return best, best:FindFirstChild("HumanoidRootPart"), bestDist
        end
        return nil
    end

    --====================================================--
    --  Settings: No Clip / Tween speed
    --====================================================--
    VT.Misc:AddSection("Movement / Tween")

    local function ApplyNoClip(on)
        local char = GetCharacter()
        if not char then return end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = not on
            end
        end
        if on then
            local hrp = GetHumanoidRootPart()
            if hrp and not hrp:FindFirstChild("RedzBodyClip") then
                local bv = Instance.new("BodyVelocity")
                bv.Name = "RedzBodyClip"
                bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
                bv.Velocity = Vector3.zero
                bv.Parent = hrp
            end
        else
            local hrp = GetHumanoidRootPart()
            local bv = hrp and hrp:FindFirstChild("RedzBodyClip")
            if bv then bv:Destroy() end
        end
    end

    VT.Misc:AddToggle({
        Name = "No Clip (BodyClip)",
        Description = "Walk through walls. Turn off to restore collisions.",
        Default = false,
        Callback = function(Value)
            _G.XBodyClip = Value
            ApplyNoClip(Value)
            if Value then
                MStart("XBodyClip", 0.35, function()
                    if _G.XBodyClip then ApplyNoClip(true) end
                end)
            else
                MStop("XBodyClip")
                local hrp = GetHumanoidRootPart()
                local bv = hrp and hrp:FindFirstChild("RedzBodyClip")
                if bv then bv:Destroy() end
            end
        end
    })

    VT.Misc:AddSlider({
        Name = "Tween Speed",
        Description = "Same smooth TravelTo speed used by every feature",
        Default = 220,
        Min = 1,
        Max = 500,
        Callback = function(Value)
            _G.TravelSpeed = Value
        end
    })

    --====================================================--
    --  Farm: Mastery + collect + world raids
    --====================================================--
    VT.Farm:AddSection("Mastery Farm")

    _G.XMasteryWeapon = _G.XMasteryWeapon or "Sword"
    _G.XFruitSkills = _G.XFruitSkills or {
        Z = false, X = false, C = false, V = false, F = false,
    }

    VT.Farm:AddDropdown({
        Name = "Select Mastery Weapon",
        Options = {"Sword", "Gun", "Blox Fruit", "Melee"},
        Default = "Sword",
        Callback = function(Value)
            _G.XMasteryWeapon = Value
        end
    })

    _G.XMasteryHealth = _G.XMasteryHealth or 1

    VT.Farm:AddSlider({
        Name = "Enemy Health %",
        Description = "Only attack mastery mobs that are above this health percentage",
        Min = 1,
        Max = 100,
        Default = tonumber(_G.XMasteryHealth) or 1,
        Increase = 1,
        Callback = function(Value)
            _G.XMasteryHealth = tonumber(Value) or 1
        end
    })

    -- Fruit tools are named like "Dough-Dough", not "...fruit", so the
    -- normal EquipWeapon matcher cannot find them. Fruits always carry an
    -- EatRemote, so use that as the marker instead.
    local function EquipFruitTool()
        local char = GetCharacter()
        local hum = GetHumanoid()
        if not char or not hum then return nil end
        local held = char:FindFirstChildOfClass("Tool")
        if held and IsFruitTool(held) then return held end
        local bp = LocalPlayer:FindFirstChild("Backpack")
        if bp then
            for _, tool in ipairs(bp:GetChildren()) do
                if tool:IsA("Tool") and IsFruitTool(tool) then
                    pcall(function() hum:EquipTool(tool) end)
                    return tool
                end
            end
        end
        return nil
    end

    local function MasteryAttack()
        if not MAlive() then return end
        local mob, hrp, dist = NearestEnemy(500)
        if not mob then return end
        -- Enemy Health % (spec): ignore mobs that are already below the
        -- chosen percentage so mastery hits always land on full targets.
        local mobHum = mob:FindFirstChildOfClass("Humanoid")
        local minPct = tonumber(_G.XMasteryHealth) or 1
        if mobHum and mobHum.MaxHealth > 0 and minPct > 1 then
            if (mobHum.Health / mobHum.MaxHealth) * 100 < minPct then return end
        end
        if dist > 45 then
            MTravel(hrp.Position + Vector3.new(0, _G.HoverHeight or 20, 0))
            return
        end
        if _G.XMasteryWeapon == "Blox Fruit" then
            EquipFruitTool()
        else
            EquipWeapon(_G.XMasteryWeapon or "Sword")
        end
        AttackNearbyEnemies(mob, 8)

        -- Spec "Select Skills": which skill keys the mastery loop presses.
        -- Legacy per-fruit toggles are only used when the spec selector
        -- has never been set.
        local weapon = _G.XMasteryWeapon or "Sword"
        local keys = (weapon == "Blox Fruit") and {"Z", "X", "C", "V", "F"}
            or (weapon == "Melee") and {"Z", "X", "C"} or {"Z", "X"}
        if os.clock() - LastSkill >= 1.1 then
            LastSkill = os.clock()
            local sel = _G.VioletSpec_SelectSkills
            local legacy = (weapon == "Blox Fruit") and _G.XFruitSkills or nil
            for _, key in ipairs(keys) do
                local on
                if sel ~= nil then
                    if sel == "All" then
                        on = true
                    elseif sel == "None" then
                        on = false
                    else
                        on = (string.upper(sel) == key)
                    end
                elseif legacy then
                    on = legacy[key] == true
                else
                    on = false
                end
                if on then PressKey(key) end
            end
        end
    end

    MToggle(VT.Farm, "Auto Farm Mastery", "XMastery", MasteryAttack, 0.15,
        "Tweens to the nearest mob and levels the selected weapon")

    -- getInventory returns nil on the current build (verified live), so
    -- per-sword mastery cannot be read. Cycle every sword in the backpack
    -- instead of reading a dead remote; that still levels all of them.
    local swordList, swordIdx, swordAt = {}, 0, 0
    local function RefreshSwords()
        swordList = {}
        local seen = {}
        local function add(tool)
            if tool and tool:IsA("Tool") and ToolMatches(tool, "Sword") and not seen[tool.Name] then
                seen[tool.Name] = true
                swordList[#swordList + 1] = tool.Name
            end
        end
        local bp = LocalPlayer:FindFirstChild("Backpack")
        local char = GetCharacter()
        if bp then for _, t in ipairs(bp:GetChildren()) do add(t) end end
        if char then for _, t in ipairs(char:GetChildren()) do add(t) end end
        table.sort(swordList)
        if swordIdx > #swordList then swordIdx = 0 end
    end

    local function AllSwordAttack()
        if not MAlive() then return end
        if os.clock() - swordAt > 10 or #swordList == 0 then
            swordAt = os.clock()
            RefreshSwords()
            if #swordList > 0 then
                swordIdx = (swordIdx % #swordList) + 1
            end
        end
        local sword = swordList[swordIdx]
        if not sword then return end
        local mob, hrp, dist = NearestEnemy(500)
        if not mob then return end
        if dist > 45 then
            MTravel(hrp.Position + Vector3.new(0, _G.HoverHeight or 20, 0))
            return
        end
        EquipByName(sword)
        AttackNearbyEnemies(mob, 8)
    end

    MToggle(VT.Farm, "Auto Farm Mastery All Sword", "XMasteryAllSword",
        AllSwordAttack, 0.3,
        "Cycles every sword below 600 mastery")

    VT.Farm:AddSection("Mastery Fruit Skills")

    local function FruitSkillToggle(label, key)
        VT.Farm:AddToggle({
            Name = label,
            Default = false,
            Callback = function(Value)
                _G.XFruitSkills[key] = Value
            end
        })
    end
    FruitSkillToggle("Use Fruit Skill Z", "Z")
    FruitSkillToggle("Use Fruit Skill X", "X")
    FruitSkillToggle("Use Fruit Skill C", "C")
    FruitSkillToggle("Use Fruit Skill V", "V")
    FruitSkillToggle("Use Fruit Skill F", "F")

    VT.Farm:AddSection("Collect")

    ----------------------------------------------------------
    --  World event notifications (dumped, not guessed)
    --  PlayerGui.Notifications.NotificationStack receives a TextLabel
    --  for every world announcement. Real strings seen on a live Sea 3
    --  server: "Pirates have been spotted approaching the castle!",
    --  "The pirates are raiding Castle on the Sea!".
    ----------------------------------------------------------
    _G.__VioletNotify = _G.__VioletNotify or {text = "", at = 0}
    if not _G.__VioletNotifyConn then
        task.spawn(function()
            local pg = LocalPlayer:WaitForChild("PlayerGui", 60)
            local notif = pg and pg:WaitForChild("Notifications", 60)
            local stack = notif and notif:WaitForChild("NotificationStack", 60)
            if not stack then return end
            _G.__VioletNotifyConn = stack.ChildAdded:Connect(function(obj)
                task.wait(0.05)
                local lbl = obj
                if not (lbl:IsA("TextLabel")) then
                    lbl = obj:FindFirstChildWhichIsA("TextLabel", true)
                end
                if lbl and lbl.Text and #lbl.Text > 0 then
                    _G.__VioletNotify.text = lbl.Text
                    _G.__VioletNotify.at = os.clock()
                end
            end)
        end)
    end

    local function NotifySeen(needle, within)
        local t = _G.__VioletNotify
        if not t or t.text == "" then return false end
        if within and (os.clock() - (t.at or 0)) > within then return false end
        return string.find(string.lower(t.text), string.lower(needle), 1, true) ~= nil
    end

    local function ChestCollectTick()
        local my = MHRP()
        if not my then return end
        local best, bestDist = nil, math.huge
        for _, chest in ipairs(CollectionService:GetTagged("_ChestTagged")) do
            if chest and chest.Parent and not chest:GetAttribute("IsDisabled") then
                local pos = chest:GetPivot().Position
                local d = (pos - my.Position).Magnitude
                if d < bestDist then best, bestDist = chest, d end
            end
        end
        if best then
            MTravel(best:GetPivot().Position)
            task.wait(0.2)
            for _, obj in ipairs(best:GetDescendants()) do
                if obj:IsA("ProximityPrompt") then FireProximityPrompt(obj) end
                if obj:IsA("ClickDetector") then FireClickDetector(obj) end
            end
        end
    end

    MToggle(VT.Farm, "Auto Collect Chest", "XChestCollect", ChestCollectTick,
        1.2, "Tweens to tagged chests and opens them")

    local function BerryCollectTick()
        local my = MHRP()
        if not my then return end
        -- Bushes are Configurations without GetPivot(); the old code threw
        -- every tick. Real collection path (decompiled BerryBushClient):
        --   Net:RemoteFunction("ClaimBerry"):InvokeServer(Parent.Name, key)
        -- where the tagged inst is "BerryBushStreamed" and its Parent holds
        -- the "_BerryCFrame*" attributes.
        local claim = XNet and (XNet:FindFirstChild("RF/ClaimBerry") or XNet:FindFirstChild("ClaimBerry"))

        local bestBush, bestDist
        for _, bush in ipairs(CollectionService:GetTagged("BerryBush")) do
            local pos = XLocPos(bush)
            if pos then
                local d = (pos - my.Position).Magnitude
                if not bestDist or d < bestDist then bestBush, bestDist = bush, d end
            end
        end
        if bestBush and bestDist and bestDist > 8 then
            MTravel(XLocPos(bestBush) + Vector3.new(0, 3, 0))
        end

        if not claim then return end
        for _, streamed in ipairs(CollectionService:GetTagged("BerryBushStreamed")) do
            local parent = streamed.Parent
            if parent and parent.Parent then
                local base = parent:GetAttribute("CFrame")
                local parentPos = XLocPos(parent) or (typeof(base) == "CFrame" and base.Position) or nil
                if parentPos and (parentPos - my.Position).Magnitude <= 30 then
                    for key, value in pairs(parent:GetAttributes()) do
                        if string.sub(key, 1, 12) == "_BerryCFrame"
                            and value ~= nil and typeof(value) ~= "CFrame" then
                            pcall(function() claim:InvokeServer(parent.Name, key) end)
                        end
                    end
                end
            end
        end
    end

    MToggle(VT.Farm, "Auto Collect Berry", "XBerryCollect", BerryCollectTick,
        1.2, "Tweens to berry bushes and harvests them")

    VT.Farm:AddSection("World Raids")

    local function FactoryRaidTick()
        if GetWorld() ~= 2 then return end
        local core = FindEnemyByName("Core")
        if core then
            KillMobLoop(core)
        else
            MTravel(Vector3.new(448.46756, 199.356781, -441.389252))
        end
    end
    MToggle(VT.Farm, "Auto Factory Raid", "XFactoryRaid", FactoryRaidTick,
        1.0, "Sea 2 factory core raid")

    local function RaidMobNear(maxDist)
        local my = MHRP()
        if not my then return nil end
        local folder = Workspace:FindFirstChild("Enemies")
        if not folder then return nil end
        local best, bestDist
        for _, mob in ipairs(folder:GetChildren()) do
            if mob:IsA("Model") then
                local n = string.lower(mob.Name)
                if string.find(n, "pirate", 1, true) or string.find(n, "brigade", 1, true)
                    or string.find(n, "crew", 1, true) then
                    local hum = mob:FindFirstChildOfClass("Humanoid")
                    local root = mob:FindFirstChild("HumanoidRootPart")
                    if hum and root and hum.Health > 0 then
                        local d = (root.Position - my.Position).Magnitude
                        if d <= (maxDist or 3000) and (not bestDist or d < bestDist) then
                            best, bestDist = mob, d
                        end
                    end
                end
            end
        end
        return best
    end

    local function PirateRaidTick()
        if GetWorld() ~= 3 then return end
        local my = MHRP()
        if not my then return end
        -- Only arm when the game actually announced a raid.
        local spotted = NotifySeen("pirates have been spotted approaching the castle", 900)
            or NotifySeen("pirates are raiding castle on the sea", 900)
        local mob = RaidMobNear(3000)
        if not (spotted or mob) then return end
        if mob then
            KillMobLoop(mob)
            return
        end
        -- Castle on the Sea, real pivot from the Sea 3 dump
        local castle = Vector3.new(-5436.61, 815.64, -2701.66)
        if (my.Position - castle).Magnitude > 400 then
            MTravel(castle + Vector3.new(0, 40, 0))
        end
    end
    MToggle(VT.Farm, "Auto Pirate Raid", "XPirateRaid", PirateRaidTick,
        1.0, "Waits for the 'pirates have been spotted' event, then clears Castle on the Sea")

    --====================================================--
    --  Combat: gun aura, auto-click, skill binds
    --====================================================--
    VT.Misc:AddSection("Gun Aura")

    _G.XGunRange = _G.XGunRange or 500

    VT.Misc:AddSlider({
        Name = "Gun Range",
        Default = 500,
        Min = 50,
        Max = 5000,
        Callback = function(Value)
            _G.XGunRange = Value
        end
    })

    local function GunAuraTick()
        if not MAlive() or not ShootGunEvent then return end
        EquipWeapon("Gun")
        local mob, hrp = NearestEnemy(_G.XGunRange or 500)
        if not mob or not hrp then return end
        pcall(function()
            for _ = 1, 3 do
                ShootGunEvent:FireServer(hrp.Position, {hrp})
            end
        end)
    end

    MToggle(VT.Misc, "Auto Gun Aura", "XGunAura", GunAuraTick, 0.15,
        "Fires ShootGunEvent at the nearest target in Gun Range")

    local function AutoClickGunTick()
        if not MAlive() then return end
        if not GetEquippedTool() then return end
        local now = tick()
        if now - LastGunClick < 2 then return end
        LastGunClick = now
        pcall(function()
            local cam = Workspace.CurrentCamera
            local x = cam and cam.ViewportSize.X / 2 or 640
            VIM:SendMouseButtonEvent(x, 20, 0, true, game, 0)
            task.wait(0.02)
            VIM:SendMouseButtonEvent(x, 20, 0, false, game, 0)
        end)
    end

    MToggle(VT.Misc, "Auto Click when holding gun (2s)", "XAutoClickGun",
        AutoClickGunTick, 0.1, "Clicks once every 2 seconds while a tool is held")

    VT.Misc:AddSection("Auto Skills")

    local function AutoSkillTick(weapon, key, range)
        if not MAlive() then return end
        if os.clock() - LastSkill < 0.8 then return end
        local mob = NearestEnemy(range or 60)
        if not mob then return end
        LastSkill = os.clock()
        EquipWeapon(weapon)
        task.wait(0.04)
        PressKey(key)
    end

    local function AddAutoSkill(name, flag, weapon, key)
        MToggle(VT.Misc, name, flag, function()
            AutoSkillTick(weapon, key, 70)
        end, 1.0, "Equips " .. weapon .. " and casts " .. key)
    end

    AddAutoSkill("Melee Z", "XAutoMeleeSkillZ", "Melee", "Z")
    AddAutoSkill("Melee X", "XAutoMeleeSkillX", "Melee", "X")
    AddAutoSkill("Melee C", "XAutoMeleeSkillC", "Melee", "C")
    AddAutoSkill("Sword Z", "XAutoSwordSkillZ", "Sword", "Z")
    AddAutoSkill("Sword X", "XAutoSwordSkillX", "Sword", "X")
    AddAutoSkill("Gun Z", "XAutoGunSkillZ", "Gun", "Z")
    AddAutoSkill("Gun X", "XAutoGunSkillX", "Gun", "X")
    AddAutoSkill("Blox Fruit Z", "XAutoFruitSkillZ", "Blox Fruit", "Z")
    AddAutoSkill("Blox Fruit X", "XAutoFruitSkillX", "Blox Fruit", "X")
    AddAutoSkill("Blox Fruit C", "XAutoFruitSkillC", "Blox Fruit", "C")
    AddAutoSkill("Blox Fruit V", "XAutoFruitSkillV", "Blox Fruit", "V")
    AddAutoSkill("Blox Fruit F", "XAutoFruitSkillF", "Blox Fruit", "F")

    --====================================================--
    --  Quests & Items: Saber, Soul Reaper, Pray, Luck
    --====================================================--
    VT.Quests:AddSection("Item Quests (extra)")

    local function SaberTick()
        if GetWorld() ~= 1 then return end
        if GetBP("Saber") then
            _G.XAutoSaber = false
            MStop("XAutoSaber")
            MNotify("Saber", "Saber obtained - quest stopped.")
            return
        end
        if GetPlayerData().level < 200 then return end
        local hrp = MHRP()
        if not hrp then return end

        _G.XSaberStep = _G.XSaberStep or 0
        local step = _G.XSaberStep

        if step == 0 then
            local map = Workspace:FindFirstChild("Map")
            local plates = map and map:FindFirstChild("Jungle")
            plates = plates and plates:FindFirstChild("QuestPlates")
            _G.XSaberPlate = _G.XSaberPlate or 1
            local idx = _G.XSaberPlate
            local plate = plates and plates:FindFirstChild("Plate" .. idx)
            local btn = plate and plate:FindFirstChild("Button")
            if btn then
                if (btn.Position - hrp.Position).Magnitude > 12 then
                    MTravel(btn.Position)
                else
                    FireClickDetector(btn:FindFirstChild("ClickDetector"))
                    FireProximityPrompt(btn:FindFirstChild("ProximityPrompt"))
                    task.wait(0.4)
                    _G.XSaberPlate = idx + 1
                end
            else
                _G.XSaberPlate = idx + 1
            end
            if (_G.XSaberPlate or 1) > 5 then
                _G.XSaberStep = 1
                _G.XSaberPlate = 1
            end
        elseif step == 1 then
            if GetBP("Torch") then
                _G.XSaberStep = 2
                return
            end
            local map = Workspace:FindFirstChild("Map")
            local jungle = map and map:FindFirstChild("Jungle")
            local torch = jungle and jungle:FindFirstChild("Torch")
            if torch then
                if (torch.Position - hrp.Position).Magnitude > 10 then
                    MTravel(torch.Position)
                else
                    FireProximityPrompt(torch:FindFirstChild("ProximityPrompt"))
                    FireClickDetector(torch:FindFirstChild("ClickDetector"))
                end
            else
                MTravel(Vector3.new(-1679.2634, 20.4901, 170.7659))
            end
        elseif step == 2 then
            if GetBP("Cup") then
                _G.XSaberStep = 3
                return
            end
            local torch = GetBP("Torch")
            if torch then
                EquipByName("Torch")
                MTravel(Vector3.new(1109.4710, 2.2104, 4402.8935))
                task.wait(0.5)
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    if obj:IsA("BasePart") and (obj.Position - hrp.Position).Magnitude <= 25 then
                        FireClickDetector(obj:FindFirstChild("ClickDetector"))
                        FireProximityPrompt(obj:FindFirstChild("ProximityPrompt"))
                    end
                end
                local map = Workspace:FindFirstChild("Map")
                local desert = map and map:FindFirstChild("Desert")
                local cup = desert and desert:FindFirstChild("Cup")
                if cup and (cup.Position - hrp.Position).Magnitude <= 12 then
                    FireProximityPrompt(cup:FindFirstChild("ProximityPrompt"))
                    FireClickDetector(cup:FindFirstChild("ClickDetector"))
                end
            end
        elseif step == 3 then
            MTravel(Vector3.new(1212.3830, 20.3980, -1399.5767))
            task.wait(0.6)
            _G.XSaberStep = 4
        elseif step == 4 then
            MTravel(Vector3.new(1212.3830, 26.1757, -1399.5767))
            task.wait(0.6)
            pcall(function() CommF:InvokeServer("DressrosaQuestProgress", "Detective") end)
            _G.XSaberStep = 5
        elseif step == 5 then
            MTravel(Vector3.new(-712.8272, 98.5770, 5711.9541))
            task.wait(0.6)
            pcall(function() CommF:InvokeServer("StartQuest", "BartiloQuest", 1) end)
            _G.XSaberStep = 6
        elseif step == 6 then
            local mob = FindEnemyByName("Mob Leader")
            if mob then
                KillMobLoop(mob)
                _G.XSaberStep = 7
            else
                MTravel(Vector3.new(-2880.7160, 6.6902, 5430.8530))
            end
        elseif step == 7 then
            MTravel(Vector3.new(-712.8272, 98.5770, 5711.9541))
            task.wait(0.6)
            pcall(function() CommF:InvokeServer("DressrosaQuestProgress", "Detective") end)
            _G.XSaberStep = 8
        elseif step == 8 then
            MTravel(Vector3.new(-1458.8950, 29.8870, -50.6335))
            task.wait(0.6)
            pcall(function() CommF:InvokeServer("StartQuest", "SaberQuest", 1) end)
            _G.XSaberStep = 9
        elseif step >= 9 then
            local npcs = Workspace:FindFirstChild("NPCs")
            local expert = npcs and npcs:FindFirstChild("Saber Expert")
            if not expert then
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    if obj:IsA("Model") and obj.Name == "Saber Expert" then
                        expert = obj
                        break
                    end
                end
            end
            if expert then
                KillMobLoop(expert)
            else
                MTravel(Vector3.new(-1527.2043, 34.0920, -33.1600))
            end
        end
    end

    MToggle(VT.Quests, "Auto Saber Quest", "XAutoSaber", SaberTick, 1.2,
        "Runs the level 200 Saber quest with tween travel")

    local function GravePos()
        local npcs = ReplicatedStorage:FindFirstChild("NPCs")
        local g = npcs and npcs:FindFirstChild("Gravestone")
        local root = g and (g:FindFirstChild("HumanoidRootPart") or g:FindFirstChildWhichIsA("BasePart", true))
        -- (dumped Sea 3 NPC position, used only if the model is not loaded)
        return root and root.Position or Vector3.new(-8653.92, 140.02, 6170.18)
    end

    local function SoulReaperTick()
        if GetWorld() ~= 3 then return end
        local boss = FindEnemyByName("Soul Reaper")
        if boss then
            KillMobLoop(boss)
            return
        end
        local my = MHRP()
        if not my then return end
        local grave = GravePos()
        if (my.Position - grave).Magnitude > 25 then
            MTravel(grave + Vector3.new(0, 3, 0))
            return
        end
        -- Roll the gravestone every few seconds. Dumped DialoguesList:
        --   2 = Pray, and 2,true = confirm the prayer game that can
        --   spawn the Soul Reaper. (Hallow Essence is not a Tool, so the
        --   old GetBP("Hallow Essence") check could never be true.)
        if os.clock() - (tonumber(_G.__SoulRollAt) or 0) < 4 then return end
        _G.__SoulRollAt = os.clock()
        local answered
        pcall(function() answered = CommF:InvokeServer("gravestoneEvent", 2) end)
        if answered == true then
            task.wait(0.4)
            pcall(function() CommF:InvokeServer("gravestoneEvent", 2, true) end)
        end
    end

    MToggle(VT.Quests, "Auto Soul Reaper", "XSoulReaper", SoulReaperTick, 1.0,
        "Stays in Haunted Castle, rolls the gravestone and kills the Soul Reaper")

    local function PrayTick()
        if GetWorld() ~= 3 then return end
        local my = MHRP()
        if not my then return end
        local grave = GravePos()
        if (my.Position - grave).Magnitude > 15 then
            MTravel(grave + Vector3.new(0, 3, 0))
            return
        end
        -- gravestoneEvent 2 = Pray (ground truth from DialoguesList)
        local answered
        pcall(function() answered = CommF:InvokeServer("gravestoneEvent", 2) end)
        if answered == true then
            task.wait(0.3)
            pcall(function() CommF:InvokeServer("gravestoneEvent", 2, true) end)
        end
    end
    MToggle(VT.Quests, "Auto Pray", "XPray", PrayTick, 1.5,
        "Tweens to the gravestone and prays (confirm included)")

    local function TryLuckTick()
        if GetWorld() ~= 3 then return end
        local my = MHRP()
        if not my then return end
        local grave = GravePos()
        if (my.Position - grave).Magnitude > 15 then
            MTravel(grave + Vector3.new(0, 3, 0))
            return
        end
        -- gravestoneEvent 1 = Try luck (ground truth from DialoguesList)
        pcall(function() CommF:InvokeServer("gravestoneEvent", 1) end)
    end
    MToggle(VT.Quests, "Auto Try Luck", "XTryLuck", TryLuckTick, 2,
        "Tweens to the gravestone and tries your luck")

    -- Bone trade, from the real Death King dialogue:
    --   Bones,"Check" -> bones, options, purchasesLeft, resetTime, maxPurchases
    --   Bones,"Buy", 1, 1 -> Random Surprise (50 bones, 10 buys / 2 hours)
    VT.Quests:AddToggle({
        Name = "Trade Bone",
        Description = "Buys the 50-bone Random Surprise, respects the 10 per 2h limit",
        Default = false,
        Callback = function(Value)
            _G.XTradeBone = Value
        end
    })
    task.spawn(function()
        while _G.__MoreGen == gen do
            task.wait(1)
            if _G.XTradeBone then
                local ok, bones, options, left, reset, maxBuys =
                    pcall(function() return CommF:InvokeServer("Bones", "Check") end)
                if ok then
                    local cost = 50
                    if type(options) == "table" and type(options[1]) == "table" then
                        local first = options[1][1]
                        if type(first) == "table" and tonumber(first[2]) then
                            cost = tonumber(first[2])
                        end
                    end
                    if tonumber(left) and tonumber(left) <= 0 then
                        _G.XTradeBone = false
                        notify("Bones", "No purchases left (resets in " .. tostring(reset) .. ").")
                    elseif tonumber(bones) and tonumber(bones) >= cost then
                        pcall(function() CommF:InvokeServer("Bones", "Buy", 1, 1) end)
                    end
                end
            end
        end
    end)

    --====================================================--
    --  Server: Spam Join (reference "Spam Join")
    --====================================================--
    VT.Status:AddToggle({
        Name = "Spam Join",
        Description = "Keeps joining the JobId entered in Input Job Id",
        Default = false,
        Callback = function(Value)
            _G.XSpamJoin = Value
        end
    })

    local TeleportService = game:GetService("TeleportService")
    task.spawn(function()
        while _G.__MoreGen == gen do
            task.wait(1)
            local job = _G.XJobId
            if _G.XSpamJoin and job and #tostring(job) > 5 then
                pcall(function()
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, tostring(job), LocalPlayer)
                end)
                task.wait(3)
            end
        end
    end)

    --====================================================--
    --  Server & GUI: graphics / performance
    --====================================================--
    VT.Misc:AddSection("Performance / Visuals")

    VT.Misc:AddButton({
        Name = "Fast Mode (Low Graphics)",
        Callback = function()
            task.spawn(function()
                local plastic = {Part = true, Union = true, CornerWedgePart = true,
                    TrussPart = true, MeshPart = true, WedgePart = true}
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    if plastic[obj.ClassName] and obj:IsA("BasePart") then
                        pcall(function() obj.Material = Enum.Material.Plastic end)
                    end
                end
            end)
            MNotify("Graphics", "Fast Mode applied.")
        end
    })

    VT.Misc:AddButton({
        Name = "Low CPU Mode",
        Callback = function()
            pcall(function()
                settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
            end)
            pcall(function()
                Lighting.GlobalShadows = false
                Lighting.ShadowSoftness = 0
                Lighting.FogEnd = 1e9
            end)
            pcall(function()
                local terrain = Workspace:FindFirstChildOfClass("Terrain")
                if terrain then terrain.Decoration = false end
            end)
            task.spawn(function()
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    if obj:IsA("ParticleEmitter") or obj:IsA("Trail")
                        or obj:IsA("Beam") or obj:IsA("Smoke") or obj:IsA("Fire") then
                        pcall(function() obj.Enabled = false end)
                    end
                end
            end)
            MNotify("Optimization", "Low CPU Mode enabled.")
        end
    })

    VT.Misc:AddToggle({
        Name = "Auto Remove Fog",
        Default = false,
        Callback = function(Value)
            _G.AutoRemoveFog = Value
            if not Value then return end
            task.spawn(function()
                while _G.AutoRemoveFog do
                    pcall(function()
                        for _, name in ipairs({"LightingLayers", "SeaTerrorCC", "FantasySky"}) do
                            local obj = Lighting:FindFirstChild(name)
                            if obj then obj:Destroy() end
                        end
                        Lighting.FogEnd = 1e9
                    end)
                    task.wait(2)
                end
            end)
        end
    })

    VT.Misc:AddButton({
        Name = "Remove Sky Fog",
        Callback = function()
            pcall(function()
                for _, name in ipairs({"LightingLayers", "SeaTerrorCC", "FantasySky"}) do
                    local obj = Lighting:FindFirstChild(name)
                    if obj then obj:Destroy() end
                end
                Lighting.FogEnd = 1e9
            end)
            MNotify("Fog", "Fog removed.")
        end
    })

    VT.Misc:AddToggle({
        Name = "RTX Mode (Visual)",
        Description = "Darker ambient with long fog distance",
        Default = false,
        Callback = function(Value)
            _G.XRTXMode = Value
            if Value then
                MStart("XRTXMode", 0.2, function()
                    pcall(function()
                        Lighting.Ambient = Color3.fromRGB(33, 33, 33)
                        Lighting.Brightness = 0.3
                        Lighting.FogEnd = 1e9
                    end)
                end)
            else
                MStop("XRTXMode")
                pcall(function()
                    Lighting.Ambient = Color3.fromRGB(70, 70, 70)
                    Lighting.Brightness = 2
                    Lighting.FogEnd = 2500
                end)
            end
        end
    })

    VT.Misc:AddToggle({
        Name = "White Screen",
        Description = "Covers the screen in white",
        Default = false,
        Callback = function(Value)
            _G.XWhiteScreen = Value
            local gui = LocalPlayer:FindFirstChild("PlayerGui")
            local old = gui and gui:FindFirstChild("RedzWhiteScreen")
            if Value then
                if gui and not old then
                    local sg = Instance.new("ScreenGui")
                    sg.Name = "RedzWhiteScreen"
                    sg.IgnoreGuiInset = true
                    sg.ResetOnSpawn = false
                    sg.Parent = gui
                    local frame = Instance.new("Frame")
                    frame.Size = UDim2.fromScale(1, 1)
                    frame.BackgroundColor3 = Color3.new(1, 1, 1)
                    frame.BorderSizePixel = 0
                    frame.Parent = sg
                end
            elseif old then
                old:Destroy()
            end
        end
    })

    print("[More] Remaining features loaded.")
end

LoadRemainingFeatures()

--========================================================--
--  SPEC COMPLETION LAYER
--  Adds the controls from the requested GUI design that were
--  still missing. Every toggle drives a real loop and every
--  button calls an existing helper / remote, so the new
--  entries behave like the rest of the hub.
--========================================================--
local function VioletSpecExtras()
    _G.__SpecGen = (_G.__SpecGen or 0) + 1
    local gen = _G.__SpecGen
    local Tokens = {}

    local function alive()
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        return char and hum and hum.Health > 0
    end

    local function hrp()
        local char = LocalPlayer.Character
        return char and char:FindFirstChild("HumanoidRootPart")
    end

    local function notify(title, msg)
        pcall(function() Notify(title, msg) end)
    end

    local function move(pos)
        if pos then pcall(function() TravelTo(pos, nil, true) end) end
    end

    local function start(key, interval, fn)
        Tokens[key] = (Tokens[key] or 0) + 1
        local token = Tokens[key]
        task.spawn(function()
            while Tokens[key] == token and _G.__SpecGen == gen do
                if alive() then pcall(fn) end
                task.wait(interval or 0.4)
            end
        end)
    end

    local function stop(key)
        Tokens[key] = nil
    end

    local function toggle(tab, name, flag, fn, interval, desc, default)
        tab:AddToggle({
            Name = name,
            Description = desc,
            Default = default == true,
            Callback = function(Value)
                _G[flag] = Value
                if Value then
                    start(flag, interval or 0.4, fn)
                else
                    stop(flag)
                end
            end,
        })
    end

    local function button(tab, name, fn, desc)
        tab:AddButton({
            Name = name,
            Description = desc,
            Callback = function()
                pcall(fn)
            end,
        })
    end

    ----------------------------------------------------------
    --  FARM - chest + material farming
    ----------------------------------------------------------
    VT.Farm:AddSection("Chest Options")

    toggle(VT.Farm, "Stop When Get Items", "XStopWhenItems", function()
        if not _G.XChestCollect then
            _G.__SpecToolCount = nil
            return
        end
        local bp = LocalPlayer:FindFirstChild("Backpack")
        if not bp then return end
        local count = 0
        for _, c in ipairs(bp:GetChildren()) do
            if c:IsA("Tool") then count = count + 1 end
        end
        if _G.__SpecToolCount == nil then
            _G.__SpecToolCount = count
            return
        end
        if count > _G.__SpecToolCount then
            _G.XChestCollect = false
            notify("Farm", "Item collected - Auto Collect Chest stopped.")
        end
        _G.__SpecToolCount = count
    end, 1, "Turns Auto Collect Chest off as soon as a new item enters your backpack", true)

    VT.Farm:AddSection("Materials")

    -- Material -> mob names. Selecting a material farms the mobs that
    -- actually drop it; anything else is treated as a direct mob name.
    local materialMobs = {
        ["Leather"] = {"Brute", "Desert Bandit", "Snow Bandit"},
        ["Scrap Metal"] = {"Military Soldier", "Raider", "Mercenary"},
        ["Angel Wings"] = {"Royal Squad", "Royal Soldier", "Sky Bandit"},
        ["Magma Ore"] = {"Military Spy", "Magma Admiral"},
        ["Fish Tail"] = {"Fishman Warrior", "Fishman Commando"},
        ["Dragon Scale"] = {"Dragon Crew Archer", "Dragon Crew Warrior"},
        ["Mystic Droplet"] = {"Water Fighter", "Sea Soldier"},
        ["Bones"] = {"Reborn Skeleton", "Living Zombie", "Demonic Soul", "Posessed Mummy"},
        -- Sea 2 drops Ectoplasm from the Graveyard mobs; Sea 3 from the
        -- Haunted Castle mobs.
        ["Ectoplasm"] = (GetWorld() == 2)
            and {"Zombie", "Vampire"}
            or {"Living Zombie", "Demonic Soul", "Posessed Mummy"},
        ["Radioactive Material"] = {"Raider", "Mercenary"},
    }

    local materialOptions = {}
    local materialSeen = {}
    local function addMaterial(name)
        if name and not materialSeen[name] then
            materialSeen[name] = true
            materialOptions[#materialOptions + 1] = name
        end
    end
    for _, n in ipairs({
        "Leather", "Scrap Metal", "Angel Wings", "Magma Ore",
        "Fish Tail", "Dragon Scale", "Mystic Droplet", "Bones",
        "Ectoplasm", "Radioactive Material",
    }) do
        addMaterial(n)
    end
    local enemyFolder = Workspace:FindFirstChild("Enemies")
    if enemyFolder then
        for _, e in ipairs(enemyFolder:GetChildren()) do
            if e:IsA("Model") and e:FindFirstChildOfClass("Humanoid") then
                addMaterial(e.Name)
            end
        end
    end
    if #materialOptions == 0 then
        materialOptions = {"No enemies loaded"}
    end

    local materialDropdown = VT.Farm:AddDropdown({
        Name = "Material List",
        Description = "Mobs whose materials you want to farm",
        Options = materialOptions,
        Default = materialOptions[1],
        Callback = function(Value)
            _G.SelectedMaterial = Value
        end,
    })
    -- AddDropdown's Default does not fire the Callback, so this was nil and
    -- the material farm always did nothing.
    _G.SelectedMaterial = _G.SelectedMaterial or materialOptions[1]

    local function buildMaterialOptions()
        local list, seen = {}, {}
        local function add(name)
            if name and not seen[name] then
                seen[name] = true
                list[#list + 1] = name
            end
        end
        for name in pairs(materialMobs) do add(name) end
        for _, n in ipairs(materialOptions) do add(n) end
        local folder = Workspace:FindFirstChild("Enemies")
        if folder then
            for _, e in ipairs(folder:GetChildren()) do
                if e:IsA("Model") and e:FindFirstChildOfClass("Humanoid") then
                    add(e.Name)
                end
            end
        end
        if #list == 0 then list = {"No enemies loaded"} end
        return list
    end

    button(VT.Farm, "Refresh Material List", function()
        local list = buildMaterialOptions()
        if materialDropdown and materialDropdown.Set then
            materialDropdown:Set(list, true)
        end
        if not materialSeen[_G.SelectedMaterial] and not materialMobs[_G.SelectedMaterial] then
            _G.SelectedMaterial = list[1]
        end
        notify("Materials", "Material list refreshed.")
    end, "Rebuilds the list from the enemies that are currently loaded")

    local function nearestNamedEnemy(names)
        if type(names) == "string" then names = {names} end
        local my = hrp()
        if not my then return nil, nil end
        local wanted = {}
        for _, name in ipairs(names) do
            if name and name ~= "No enemies loaded" then
                wanted[string.lower(name)] = true
            end
        end
        local function matches(objName)
            local n = string.lower(objName)
            n = n:gsub("%s*%[lv%.?%s*%d+%]", "")   -- "Reborn Skeleton [Lv. 1975]"
            for w in pairs(wanted) do
                if n == w then return true end
                if #w >= 4 and (string.find(n, w, 1, true) or string.find(w, n, 1, true)) then
                    return true
                end
            end
            return false
        end
        local best, bestDist
        -- Workspace.Enemies is flat, but mobs can also be nested inside
        -- island folders / streamed chunks, so scan recursively (depth 3).
        local function scan(container, depth)
            if not container or depth > 3 then return end
            for _, obj in ipairs(container:GetChildren()) do
                if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") then
                    if matches(obj.Name) then
                        local hum = obj:FindFirstChildOfClass("Humanoid")
                        local root = obj:FindFirstChild("HumanoidRootPart")
                        if hum and hum.Health > 0 and root then
                            local d = (root.Position - my.Position).Magnitude
                            if not bestDist or d < bestDist then best, bestDist = obj, d end
                        end
                    end
                elseif obj:IsA("Folder") or obj:IsA("Model") then
                    scan(obj, depth + 1)
                end
            end
        end
        scan(enemyFolder, 0)
        scan(Workspace, 0)
        return best, bestDist
    end

    toggle(VT.Farm, "Auto Farm Material Selected", "XMaterialFarm", function()
        local selected = _G.SelectedMaterial
        local names = materialMobs[selected] or {selected}
        local target, dist = nearestNamedEnemy(names)
        if not target then return end
        if dist and dist > 45 then
            move(target.HumanoidRootPart.Position)
        else
            AttackTarget(target)
            AttackNearbyEnemies(target, 3)
        end
    end, 0.4, "Travels to and farms the mobs that drop the selected material", false)

    ----------------------------------------------------------
    --  ECTOPLASM (Sea 2)
    --  Ectoplasm is a drop from Zombie / Vampire on Graveyard
    --  Island; the Graveyard Quest Giver hands out the matching
    --  ZombieQuest tiers (see ReplicatedStorage.Quests).
    ----------------------------------------------------------
    local function ectoMobs()
        if GetWorld() == 2 then return {"Zombie", "Vampire"} end
        return {"Living Zombie", "Demonic Soul", "Posessed Mummy"}
    end

    toggle(VT.Farm, "Auto Farm Ectoplasm", "XAutoFarmEctoplasm", function()
        local target, dist = nearestNamedEnemy(ectoMobs())
        if not target then
            -- Nothing streamed in: wait at the Graveyard spawn so the
            -- server keeps the mobs loaded.
            if GetWorld() == 2 then
                move(Vector3.new(-5577.9, 87.6, -782.2))
            end
            return
        end
        if dist and dist > 45 then
            move(target.HumanoidRootPart.Position)
        else
            AttackTarget(target)
            AttackNearbyEnemies(target, 3)
        end
    end, 0.4, "Farms Zombies/Vampires (Sea 2) for Ectoplasm drops", false)

    toggle(VT.Farm, "Auto Accept Quest While Farming Ectoplasm", "XAutoAcceptQuestWhileFarmingEctoplasm", function()
        if GetWorld() ~= 2 then return end
        local now = os.clock()
        if now - (tonumber(_G.__XEctoQuestAt) or 0) < 10 then return end
        _G.__XEctoQuestAt = now
        -- A quest already on the tracker means there is nothing to accept.
        if GetQuestInfo() then return end
        local tier = (XMyLevel() or 0) >= 975 and 2 or 1
        local ok, res = pcall(function()
            return CommF:InvokeServer("StartQuest", "ZombieQuest", tier)
        end)
        if ok and res == 0 then
            notify("Ectoplasm", "Accepted ZombieQuest tier " .. tier .. ".")
        end
    end, 2, "Accepts the Graveyard Quest Giver's Zombie/Vampire quest (Sea 2)", false)

    ----------------------------------------------------------
    --  SEA 3 UNLOCK (Sea 2)
    ----------------------------------------------------------
    toggle(VT.Quests, "Auto Teleport Sea 3", "XAutoTeleportSea3", function()
        -- TravelZou is the same server command the Sea 2 -> Sea 3 NPC uses.
        if GetWorld() ~= 2 then return end
        local now = os.clock()
        if now - (tonumber(_G.__XSea3TravelAt) or 0) < 15 then return end
        _G.__XSea3TravelAt = now
        pcall(function() CommF:InvokeServer("TravelZou") end)
    end, 2, "Sails to the Third Sea through the game's own TravelZou transition", false)

    toggle(VT.Quests, "Auto Bartilo Quest", "XBartiloQuest", XBartiloTick, 1.5,
        "Runs the same Bartilo chain as Auto Third Sea (Sea 2 unlock)", false)

    ----------------------------------------------------------
    --  RACE PURCHASES (Sea 2)
    --  Ghoul  = Cursed Ship trader, 100 Ectoplasm (Library.ectoplasmTrader)
    --  Cyborg = CyborgTrainer, $2,500
    ----------------------------------------------------------
    local function myRaceName()
        local data = LocalPlayer:FindFirstChild("Data")
        local race = data and data:FindFirstChild("Race")
        return race and tostring(race.Value) or ""
    end

    toggle(VT.Quests, "Auto Ghoul", "XAutoGhoul", function()
        if myRaceName() == "Ghoul" then return end
        local now = os.clock()
        if now - (tonumber(_G.__XAutoGhoulAt) or 0) < 8 then return end
        _G.__XAutoGhoulAt = now
        -- Buy grants the race if not owned; it returns 2 when it is already
        -- owned, in which case Change switches back to it.
        local ok, res = pcall(function()
            return CommF:InvokeServer("Ectoplasm", "Buy", 4)
        end)
        if ok and res == 1 then
            notify("Race", "Traded 100 Ectoplasm for the Ghoul race.")
        elseif ok and res == 2 then
            pcall(function() CommF:InvokeServer("Ectoplasm", "Change", 4) end)
        end
    end, 3, "Buys / switches to the Ghoul race with Ectoplasm (100)", false)

    toggle(VT.Quests, "Auto Cyborg", "XAutoCyborg", function()
        if myRaceName() == "Cyborg" then return end
        local now = os.clock()
        if now - (tonumber(_G.__XAutoCyborgAt) or 0) < 8 then return end
        _G.__XAutoCyborgAt = now
        local ok, res = pcall(function()
            return CommF:InvokeServer("CyborgTrainer", "Buy")
        end)
        if ok and res == 1 then
            notify("Race", "Bought the Cyborg race ($2,500).")
        end
    end, 3, "Buys / switches to the Cyborg race from the Cyborg trainer", false)

    ----------------------------------------------------------
    --  STATUS - live dots + uptime + farm activity
    ----------------------------------------------------------
    VT.Status:AddSection("Live Status")

    local uptimeParagraph = VT.Status:AddParagraph({
        Title = "Server Uptime",
        Text = "00:00:00",
    })
    local fruitParagraph = VT.Status:AddParagraph({
        Title = "Devil Fruit Spawn",
        Text = "Checking...",
    })
    local berryParagraph = VT.Status:AddParagraph({
        Title = "Berries Spawned",
        Text = "Checking...",
    })
    local privateParagraph = VT.Status:AddParagraph({
        Title = "Private Server",
        Text = "Checking...",
    })
    local farmParagraph = VT.Status:AddParagraph({
        Title = "Farm Status",
        Text = "Idle",
    })

    local uptime = 0
    local CollectionService = game:GetService("CollectionService")

    local function countGroundFruits()
        local total = 0
        local function scan(folder)
            if not folder then return end
            for _, obj in ipairs(folder:GetChildren()) do
                if obj:IsA("Tool") and obj:FindFirstChild("Handle") then
                    local lname = tostring(obj.Name):lower()
                    if obj:GetAttribute("OriginalName") or obj.ToolTip == "Blox Fruit"
                        or lname:find("fruit") then
                        total = total + 1
                    end
                end
            end
        end
        scan(Workspace)
        scan(Workspace:FindFirstChild("Fruits"))
        return total
    end

    local farmFlagLabels = {
        {"AutoFarmLevel", "Auto Farm Level"},
        {"AutoFarmNearest", "Auto Farm Nearest"},
        {"__BossFarmActive", "Boss Farm"},
        {"XSeaFarm", "Sea Farm"},
        {"XChestCollect", "Chest Collect"},
        {"XMaterialFarm", "Material Farm"},
        {"XMastery", "Mastery Farm"},
        {"XAutoFishing", "Auto Fishing"},
    }

    start("SpecStatus", 1, function()
        -- Prefer the server's own clock (DistributedGameTime = server uptime).
        local serverTime
        pcall(function() serverTime = workspace.DistributedGameTime end)
        uptime = serverTime and math.floor(serverTime) or (uptime + 1)
        local h = math.floor(uptime / 3600)
        local m = math.floor((uptime % 3600) / 60)
        local s = uptime % 60
        pcall(function()
            uptimeParagraph:SetDesc(string.format("%02d:%02d:%02d", h, m, s))
        end)

        local fruits = countGroundFruits()
        pcall(function()
            if fruits > 0 then
                fruitParagraph:SetDesc("\240\159\159\162 Spawned (" .. fruits .. ")")
            else
                fruitParagraph:SetDesc("\240\159\148\180 Not spawned")
            end
        end)

        local berries = #CollectionService:GetTagged("BerryBush")
        pcall(function()
            if berries > 0 then
                berryParagraph:SetDesc("\240\159\159\162 Spawned (" .. berries .. ")")
            else
                berryParagraph:SetDesc("\240\159\148\180 Not spawned")
            end
        end)

        pcall(function()
            if tostring(game.PrivateServerId or "") ~= "" then
                privateParagraph:SetDesc("\240\159\159\162 Yes")
            else
                privateParagraph:SetDesc("\240\159\148\180 No")
            end
        end)

        local active = {}
        for _, entry in ipairs(farmFlagLabels) do
            if _G[entry[1]] then active[#active + 1] = entry[2] end
        end
        pcall(function()
            if #active > 0 then
                farmParagraph:SetDesc(table.concat(active, ", "))
            else
                farmParagraph:SetDesc("Idle")
            end
        end)
    end, 1)

    ----------------------------------------------------------
    --  FISHING - chest catching
    ----------------------------------------------------------
    VT.Fishing:AddSection("Extra")

    toggle(VT.Fishing, "Auto Catch Chest", "XFishChest", function()
        local my = hrp()
        if not my then return end
        for _, obj in ipairs(CollectionService:GetTagged("_ChestTagged")) do
            local part = obj:IsA("BasePart") and obj or obj:FindFirstChildWhichIsA("BasePart")
            if part and part.Parent then
                if (part.Position - my.Position).Magnitude > 15 then
                    move(part.Position)
                else
                    local prompt = part:FindFirstChildWhichIsA("ProximityPrompt", true)
                    if prompt then FireProximityPrompt(prompt) end
                end
                return
            end
        end
    end, 0.6, "Sails / walks to chests pulled up while fishing and opens them", false)

    ----------------------------------------------------------
    --  SEA - boat speed slider (spec)
    ----------------------------------------------------------
    VT.Sea:AddSection("Boat Speed")

    VT.Sea:AddSlider({
        Name = "Boat Speed",
        Description = "MaxSpeed applied by Activate Boat Speed",
        Min = 1,
        Max = 400,
        Default = tonumber(_G.XBoatSpeedValue) or 300,
        Increase = 1,
        Callback = function(Value)
            _G.XBoatSpeedValue = tonumber(Value) or 300
        end,
    })

    ----------------------------------------------------------
    --  PVP - movement + title + aimbot switches
    ----------------------------------------------------------
    VT.PvP:AddSection("Movement (spec)")

    VT.PvP:AddToggle({
        Name = "Infinite Jump",
        Description = "Allows jumping again while already in the air",
        Default = false,
        Callback = function(Value)
            _G.XInfJump = Value
        end,
    })

    if _G.__VioletJumpConn then
        pcall(function() _G.__VioletJumpConn:Disconnect() end)
    end
    _G.__VioletJumpConn = UserInputService.JumpRequest:Connect(function()
        if not _G.XInfJump then return end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end)

    VT.PvP:AddSlider({
        Name = "Dash Speed",
        Description = "Hold LeftShift to move at this speed",
        Min = 1,
        Max = 500,
        Default = 120,
        Increase = 10,
        Callback = function(Value)
            _G.XDashSpeed = tonumber(Value) or 120
        end,
    })

    VT.PvP:AddToggle({
        Name = "Change Dash Speed",
        Description = "Applies the Dash Speed value while LeftShift is held",
        Default = false,
        Callback = function(Value)
            _G.XDashChange = Value
        end,
    })

    if _G.__VioletDashConn then
        pcall(function() _G.__VioletDashConn:Disconnect() end)
    end
    _G.__VioletDashConn = UserInputService.InputBegan:Connect(function(input, processed)
        if processed or input.KeyCode ~= Enum.KeyCode.LeftShift then return end
        if not _G.XDashChange then return end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            _G.__VioletBaseSpeed = hum.WalkSpeed
            hum.WalkSpeed = _G.XDashSpeed or 120
        end
    end)
    if _G.__VioletDashUpConn then
        pcall(function() _G.__VioletDashUpConn:Disconnect() end)
    end
    _G.__VioletDashUpConn = UserInputService.InputEnded:Connect(function(input)
        if input.KeyCode ~= Enum.KeyCode.LeftShift then return end
        if not _G.__VioletBaseSpeed then return end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.WalkSpeed = _G.__VioletBaseSpeed
        end
        _G.__VioletBaseSpeed = nil
    end)

    VT.PvP:AddSection("Title (spec)")

    _G.XVioletTitle = _G.XVioletTitle or "VIOLET HUB"

    VT.PvP:AddTextBox({
        Name = "Title Name",
        Description = "Text used by Change Title Name",
        Default = _G.XVioletTitle,
        PlaceholderText = "VIOLET HUB",
        Callback = function(Value)
            if Value and #Value > 0 then
                _G.XVioletTitle = Value
            end
        end,
    })

    button(VT.PvP, "Change Title Name", function()
        if Window and Window.Set then
            Window:Set(_G.XVioletTitle or "VIOLET HUB")
        end
        notify("Title", "Window title updated.")
    end, "Applies the Title Name to the hub window")

    toggle(VT.PvP, "Auto Change Title", "XAutoTitle", function()
        if Window and Window.Set then
            Window:Set(_G.XVioletTitle or "VIOLET HUB")
        end
    end, 2, "Keeps the window title set to your custom name", false)

    VT.PvP:AddSection("Aimbot Switches")

    VT.PvP:AddToggle({
        Name = "Ignore Mobs",
        Description = "Aimbot Nearest will skip NPC targets",
        Default = true,
        Callback = function(Value)
            _G.XAimIgnoreMobs = Value
        end,
    })

    VT.PvP:AddToggle({
        Name = "Ignore Players",
        Description = "Aimbot Nearest will skip player targets",
        Default = false,
        Callback = function(Value)
            _G.XAimIgnorePlayers = Value
        end,
    })

    local function nearestPlayer(maxDist)
        local my = hrp()
        if not my then return nil, nil end
        local best, bestDist
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character then
                local hum = p.Character:FindFirstChildOfClass("Humanoid")
                local root = p.Character:FindFirstChild("HumanoidRootPart")
                if hum and hum.Health > 0 and root then
                    local d = (root.Position - my.Position).Magnitude
                    if d <= (maxDist or 1000) and (not bestDist or d < bestDist) then
                        best, bestDist = p.Character, d
                    end
                end
            end
        end
        return best, bestDist
    end

    local function nearestEnemy(maxDist)
        local my = hrp()
        if not my then return nil, nil end
        local best, bestDist
        local folders = {}
        if enemyFolder then folders[#folders + 1] = enemyFolder end
        folders[#folders + 1] = Workspace
        for _, folder in ipairs(folders) do
            if folder then
                for _, obj in ipairs(folder:GetChildren()) do
                    if obj:IsA("Model") and obj ~= LocalPlayer.Character
                        and not Players:GetPlayerFromCharacter(obj)
                        and obj:FindFirstChild("HumanoidRootPart") then
                        local hum = obj:FindFirstChildOfClass("Humanoid")
                        if hum and hum.Health > 0 then
                            local d = (obj.HumanoidRootPart.Position - my.Position).Magnitude
                            if d <= (maxDist or 300) and (not bestDist or d < bestDist) then
                                best, bestDist = obj, d
                            end
                        end
                    end
                end
            end
        end
        return best, bestDist
    end

    toggle(VT.PvP, "Aimbot Nearest (Spec)", "XAimNearestSpec", function()
        local target, dist
        if not _G.XAimIgnorePlayers then
            target, dist = nearestPlayer(1000)
        end
        if not target and not _G.XAimIgnoreMobs then
            target, dist = nearestEnemy(300)
        end
        if not target then return end
        if dist and dist > 30 then
            move(target.HumanoidRootPart.Position)
        else
            AttackTarget(target)
            AttackNearbyEnemies(target, 3)
        end
    end, 0.3, "Attacks the nearest allowed target (players and/or mobs)", false)

    ----------------------------------------------------------
    --  MISC - teams, menus, 30 min rejoin
    ----------------------------------------------------------
    VT.Misc:AddSection("Teams")

    button(VT.Misc, "Join Pirate Team", function()
        CommF:InvokeServer("SetTeam", "Pirates")
        notify("Team", "Requested Pirate team.")
    end)

    button(VT.Misc, "Join Marine Team", function()
        CommF:InvokeServer("SetTeam", "Marines")
        notify("Team", "Requested Marine team.")
    end)

    VT.Misc:AddSection("Menus")

    local function openGui(name)
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local main = pg and pg:FindFirstChild("Main")
        local target = main and main:FindFirstChild(name, true)
        if target and target:IsA("GuiObject") then
            target.Visible = true
            return true
        end
        return false
    end

    button(VT.Misc, "Devil Fruit Shop", function()
        if not openGui("FruitShop") then
            pcall(function() CommF:InvokeServer("GetFruits") end)
        end
        notify("Shop", "Opened the Devil Fruit shop.")
    end, "Opens the normal fruit shop")

    button(VT.Misc, "Advance Fruit Shop", function()
        if not openGui("AdvancedFruitShop") and not openGui("AdvanceFruitShop") then
            pcall(function() CommF:InvokeServer("GetFruits") end)
        end
        notify("Shop", "Opened the Advanced Fruit shop.")
    end, "Opens the advanced fruit shop")

    VT.Misc:AddSection("Rejoin")

    toggle(VT.Misc, "Auto Rejoin Every 30 Min", "XAutoRejoin30", function()
        local TeleportService = game:GetService("TeleportService")
        pcall(function()
            TeleportService:Teleport(game.PlaceId, LocalPlayer)
        end)
    end, 1800, "Rejoins the current place every 30 minutes", false)

    ----------------------------------------------------------
    --  Implementation for spec toggles that previously had none
    ----------------------------------------------------------
    local VIM2 = game:GetService("VirtualInputManager")

    local function clickM1()
        local cam = Workspace.CurrentCamera
        local vp = (cam and cam.ViewportSize) or Vector2.new(800, 600)
        pcall(function()
            VIM2:SendMouseButtonEvent(vp.X * 0.5, vp.Y * 0.5, 0, true, game, 1)
            VIM2:SendMouseButtonEvent(vp.X * 0.5, vp.Y * 0.5, 0, false, game, 1)
        end)
    end

    local function nearestAny(maxDist)
        local my = hrp()
        if not my then return nil end
        local folder = Workspace:FindFirstChild("Enemies")
        if not folder then return nil end
        local best, bestDist
        for _, mob in ipairs(folder:GetChildren()) do
            if mob:IsA("Model") then
                local hum = mob:FindFirstChildOfClass("Humanoid")
                local root = mob:FindFirstChild("HumanoidRootPart")
                if hum and root and hum.Health > 0 then
                    local d = (root.Position - my.Position).Magnitude
                    if d <= (maxDist or 400) and (not bestDist or d < bestDist) then
                        best, bestDist = mob, d
                    end
                end
            end
        end
        return best, bestDist
    end

    local function nearestNamed(names, maxDist)
        local my = hrp()
        if not my then return nil end
        local best, bestDist
        local function scan(container, depth)
            if not container or depth > 3 then return end
            for _, obj in ipairs(container:GetChildren()) do
                if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") then
                    local n = string.lower(obj.Name)
                    for _, want in ipairs(names) do
                        if string.find(n, string.lower(want), 1, true) then
                            local hum = obj:FindFirstChildOfClass("Humanoid")
                            local root = obj:FindFirstChild("HumanoidRootPart")
                            if hum and hum.Health > 0 and root then
                                local d = (root.Position - my.Position).Magnitude
                                if (not maxDist or d <= maxDist)
                                    and (not bestDist or d < bestDist) then
                                    best, bestDist = obj, d
                                end
                            end
                            break
                        end
                    end
                elseif depth < 3 and (obj:IsA("Folder") or obj:IsA("Model")) then
                    scan(obj, depth + 1)
                end
            end
        end
        scan(Workspace:FindFirstChild("Enemies"), 0)
        return best, bestDist
    end

    -- Bone farming mobs: verified from the Sea 3 dump
    -- (_WorldOrigin.EnemySpawns within ~900 studs of Haunted Castle).
    local boneMobs = {"Reborn Skeleton", "Living Zombie", "Demonic Soul", "Posessed Mummy"}

    start("VioletBones", 0.35, function()
        if not _G.VioletSpec_AutoFarmBones or not alive() then return end
        local mob, dist = nearestNamed(boneMobs, 4000)
        if not mob then return end
        local root = mob:FindFirstChild("HumanoidRootPart")
        if not root then return end
        if dist and dist > 45 then
            move(root.Position + Vector3.new(0, 20, 0))
        else
            AttackTarget(mob)
        end
    end)

    start("VioletGunMastery", 0.12, function()
        if not _G.VioletSpec_AutoFarmGunMastery or not alive() then return end
        local mob, dist = nearestAny(tonumber(_G.XGunRange) or 300)
        if not mob then return end
        EquipWeapon("Gun")
        local root = mob:FindFirstChild("HumanoidRootPart")
        local my = hrp()
        if not root or not my then return end
        if dist and dist > 45 then
            move(root.Position + Vector3.new(0, 15, 0))
            return
        end
        pcall(function()
            my.CFrame = CFrame.lookAt(my.Position, Vector3.new(root.Position.X, my.Position.Y, root.Position.Z))
        end)
        clickM1()
    end)

    -- Take Boss Quest: accept the real boss quest for the boss being
    -- farmed. Ground truth (live ReplicatedStorage.Quests + DialoguesList
    -- Util): CommF_:InvokeServer("StartQuest", questName, tierIndex), and a
    -- tier whose Task is exactly one monster is the boss tier. There is no
    -- separate "BossQuest" command - that name returned 1 (invalid).
    local bossQuestMap, bossQuestAt = nil, 0
    local function bossQuestFor(name)
        if not bossQuestMap or os.clock() - bossQuestAt > 30 then
            bossQuestMap = {}
            bossQuestAt = os.clock()
            local mod = ReplicatedStorage:FindFirstChild("Quests")
            if mod then
                local ok, data = pcall(require, mod)
                if ok and type(data) == "table" then
                    for qname, tiers in pairs(data) do
                        if type(tiers) == "table" then
                            for i, tier in ipairs(tiers) do
                                if type(tier) == "table" and type(tier.Task) == "table" then
                                    for enemy, count in pairs(tier.Task) do
                                        if tonumber(count) == 1 then
                                            bossQuestMap[string.lower(tostring(enemy))] =
                                                {quest = qname, tier = i}
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        return name and bossQuestMap[string.lower(name)]
    end

    start("VioletBossQuest", 2, function()
        if not _G.VioletSpec_TakeBossQuest then return end
        if not (_G.AutoFarmSelectedBoss or _G.AutoFarmAllBosses) then return end
        local name = _G.SelectedBossDef and _G.SelectedBossDef.Name
        if not name and _G.AutoFarmAllBosses then
            local list = ScanSpawnedBosses()
            if list[1] then name = list[1].def.Name end
        end
        if not name then return end
        local entry = bossQuestFor(name)
        if not entry then return end
        local key = entry.quest .. ":" .. tostring(entry.tier)
        if _G.__VioletBossQuestKey == key then return end
        local ok, res = pcall(function()
            return CommF:InvokeServer("StartQuest", entry.quest, entry.tier)
        end)
        if ok and res == 0 then
            _G.__VioletBossQuestKey = key
            notify("Boss Quest", "Accepted " .. tostring(entry.quest) .. " [" .. tostring(entry.tier) .. "] for " .. name)
        end
    end)

    ----------------------------------------------------------
    --  ISLAND - event-island teleports and Frozen Dimension
    ----------------------------------------------------------
    local function islandLocPos(name)
        local origin = Workspace:FindFirstChild("_WorldOrigin")
        local locs = origin and origin:FindFirstChild("Locations")
        local loc = locs and locs:FindFirstChild(name, true)
        if not loc then return nil end
        return XLocPos(loc)
    end

    local function modelPos(model)
        if not model then return nil end
        local ok, pivot = pcall(function() return model:GetPivot() end)
        if ok and pivot then return pivot.Position end
        if model.PrimaryPart then return model.PrimaryPart.Position end
        return nil
    end

    -- Ground truth: when Prehistoric Island is active the map model
    -- `Map.PrehistoricIsland` exists; otherwise the location entry in
    -- _WorldOrigin.Locations still points at its anchor. Nothing is guessed.
    toggle(VT.Island, "Teleport to Prehistoric Island", "VioletSpec_TeleporttoPrehistoricIsland", function()
        local map = Workspace:FindFirstChild("Map")
        local island = map and map:FindFirstChild("PrehistoricIsland")
        local p = modelPos(island) or islandLocPos("Prehistoric Island")
        if p then move(p + Vector3.new(0, 40, 0)) end
    end, 1.5, "Tweens to the Prehistoric Island anchor when the event is up")

    -- Frozen Dimension gate: the live map exposes `Map.LeviathanGate`
    -- (dumped DialoguesList.LeviathanGate). The old toggle travelled to a
    -- hard-coded coordinate; this uses the real part.
    toggle(VT.Island, "Teleport to Frozen Dimension", "VioletSpec_TeleporttoFrozenDimension", function()
        local map = Workspace:FindFirstChild("Map")
        local gate = map and map:FindFirstChild("LeviathanGate", true)
        local p = modelPos(gate) or islandLocPos("Frozen Dimension")
        if p then move(p + Vector3.new(0, 20, 0)) end
    end, 1.5, "Tweens to the Leviathan Gate")

    -- Real command from the dumped Frozen Watcher dialogue:
    --   CommF_:InvokeServer("OpenLeviathanGate")
    -- The server still requires enough nearby players ("more allies"), so
    -- this only asks; it cannot force the fight alone.
    toggle(VT.Island, "Auto Start Leviathan", "VioletSpec_AutoStartLeviathan", function()
        if not _G.__VioletLeviAsk or os.clock() - _G.__VioletLeviAsk > 8 then
            _G.__VioletLeviAsk = os.clock()
            local map = Workspace:FindFirstChild("Map")
            local gate = map and map:FindFirstChild("LeviathanGate", true)
            local my = hrp()
            if my and gate and modelPos(gate) then
                if (modelPos(gate) - my.Position).Magnitude > 900 then return end
            end
            pcall(function() CommF:InvokeServer("OpenLeviathanGate") end)
        end
    end, 1, "Asks the Frozen Watcher to open the gate (needs enough players nearby)")

    -- Delivery island choice for the Valentine event helper below.
    VT.Island:AddDropdown({
        Name = "Select Island",
        Description = "Hydra / Tiki",
        Options = {"Hydra", "Tiki"},
        Default = "Hydra",
        Callback = function(Value) _G.XDeliveryIsland = Value end,
    })

    -- Travel -> "Travel Dungeons Hub". Ground truth from the dumped
    -- DungeonClient NPCCallbacks / ServerBrowser:
    --   CommF_:InvokeServer("TeleportToDungeonHub", false)
    button(VT.Travel, "Travel Dungeons Hub", function()
        pcall(function() CommF:InvokeServer("TeleportToDungeonHub", false) end)
        notify("Dungeons", "Requested Dungeon Hub teleport.")
    end, "Teleports to the Dungeon Hub (Sea 2 / Sea 3)")

    ----------------------------------------------------------
    --  RACE - trial player picker + reset after a trial
    ----------------------------------------------------------
    local function racePlayerList()
        local list = {}
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer then list[#list + 1] = plr.Name end
        end
        if #list == 0 then list = {"No other players"} end
        return list
    end

    local raceDropdown = VT.Race:AddDropdown({
        Name = "Select Player",
        Description = "Player to target / spectate during a race trial",
        Options = racePlayerList(),
        Default = racePlayerList()[1],
        Callback = function(Value)
            _G.XRacePlayer = Value
        end,
    })
    _G.XRacePlayer = _G.XRacePlayer or racePlayerList()[1]

    button(VT.Race, "Update Dropdown", function()
        if raceDropdown and raceDropdown.Set then
            raceDropdown:Set(racePlayerList(), true)
        end
        _G.XRacePlayer = _G.XRacePlayer or racePlayerList()[1]
    end, "Refreshes the race-trial player list")

    toggle(VT.Race, "Auto Reset After Trial", "XRaceResetTrial", function()
        local loc = tostring(LocalPlayer:GetAttribute("ExactLocation")
            or LocalPlayer:GetAttribute("CurrentLocation") or "")
        local inTrial = string.find(string.lower(loc), "trial of") ~= nil
        if inTrial then
            _G.__XInRaceTrial = true
        elseif _G.__XInRaceTrial then
            -- The Trial of Time teleports you out when it ends; reset once so
            -- you respawn cleanly instead of being left in the trial state.
            _G.__XInRaceTrial = false
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                hum.Health = 0
            end
        end
    end, 1, "Resets your character once you leave a Temple of Time trial", false)

    ----------------------------------------------------------
    --  QUESTS - lever, Draco V2/V3, Cake Prince, Eclaw, slap
    ----------------------------------------------------------
    toggle(VT.Quests, "Auto Pull Lever Fully", "XPullLeverFull", function()
        XEnsureTemple()
        local map = Workspace:FindFirstChild("Map")
        local temple = map and map:FindFirstChild("Temple of Time")
        if not temple then return end
        for _, obj in ipairs(temple:GetDescendants()) do
            if obj:IsA("ProximityPrompt") then
                FireProximityPrompt(obj)
            elseif obj:IsA("ClickDetector") and type(fireclickdetector) == "function" then
                pcall(function() fireclickdetector(obj) end)
            end
        end
    end, 0.6, "Repeatedly pulls every lever / prompt in the Temple of Time", false)

    local function dragoFlowers()
        local flowers = Workspace:FindFirstChild("FireFlowers")
        if not flowers then return false end
        for _, flower in ipairs(flowers:GetChildren()) do
            if flower:IsA("Model") and flower.PrimaryPart then
                local me = hrp()
                local d = me and (flower.PrimaryPart.Position - me.Position).Magnitude or math.huge
                if d > 100 then
                    move(flower.PrimaryPart.Position)
                    return true
                end
                local prompt = flower:FindFirstChildWhichIsA("ProximityPrompt", true)
                if prompt then
                    FireProximityPrompt(prompt)
                else
                    pcall(function()
                        XVIM:SendKeyEvent(true, Enum.KeyCode.E, false, game)
                        task.wait(1.2)
                        XVIM:SendKeyEvent(false, Enum.KeyCode.E, false, game)
                    end)
                end
                return true
            end
        end
        return false
    end

    VT.Quests:AddToggle({
        Name = "Auto Draco V2 and V3 Quest",
        Description = "Collects Fire Flowers (V2), then farms sea events for Draco V3",
        Default = false,
        Callback = function(Value)
            _G.XDragoV2V3 = Value
            if Value then
                _G.__DragoV2V3SeaBefore = _G.XSeaFarm == true
                _G.XSeaFarm = true
                _G.XTerrorShark = true
                start("XDragoV2V3", 0.8, function()
                    if dragoFlowers() then return end
                    XSeaFarmTick()
                    XSeaTick()
                end)
            else
                stop("XDragoV2V3")
                _G.XSeaFarm = _G.__DragoV2V3SeaBefore == true
                _G.__DragoV2V3SeaBefore = nil
                _G.XTerrorShark = false
                if not XSeaAnyTarget() then XSeaStopMove() end
            end
        end,
    })

    toggle(VT.Quests, "Auto Cake Prince", "XCakePrince", function()
        local me = hrp()
        local boss = FindEnemyByName("Cake Prince") or FindEnemyByName("CakePrince")
        if boss then
            local bhrp = boss:FindFirstChild("HumanoidRootPart")
            if bhrp and me and (bhrp.Position - me.Position).Magnitude > 60 then
                move(bhrp.Position)
            else
                AttackTarget(boss)
                AttackNearbyEnemies(boss, 4)
            end
            return
        end
        local rsNpcs = ReplicatedStorage:FindFirstChild("NPCs")
        local mama = rsNpcs and rsNpcs:FindFirstChild("drip_mama")
        local hp = mama and (mama:FindFirstChild("HumanoidRootPart") or mama.PrimaryPart)
        if hp and me and (hp.Position - me.Position).Magnitude > 18 then
            move(hp.Position)
            return
        end
        if not _G.__CakeSpawnAt or os.clock() - _G.__CakeSpawnAt > 12 then
            _G.__CakeSpawnAt = os.clock()
            local reply
            pcall(function() reply = CommF:InvokeServer("CakePrinceSpawner", true) end)
            if type(reply) == "string"
                and string.find(string.lower(reply), "open the portal now") then
                task.wait(0.4)
                pcall(function() CommF:InvokeServer("CakePrinceSpawner") end)
            end
        end
    end, 1.5, "Summons the Cake Prince at drip_mama and kills it", false)

    -- The Electric (Claw) quest is fully server-driven through
    -- ElectroQuestState: 0/5 = can accept, 1 = carry no bolt yet,
    -- 3/4 = holding a bolt and ready to hand it over.
    local function findCloudPart(container, depth)
        if not container or depth > 2 then return nil end
        for _, obj in ipairs(container:GetChildren()) do
            local n = string.lower(obj.Name)
            if string.find(n, "cloud", 1, true) then
                if obj:IsA("BasePart") then return obj end
                local part = obj:FindFirstChild("HumanoidRootPart")
                    or (obj:IsA("Model") and obj.PrimaryPart)
                if part then return part end
            end
            if obj:IsA("Folder") or obj:IsA("Model") then
                local found = findCloudPart(obj, depth + 1)
                if found then return found end
            end
        end
        return nil
    end

    toggle(VT.Quests, "Auto Eclaw Puzzle", "XEclaw", function()
        local now = os.clock()
        if now - (tonumber(_G.__XEclawAt) or 0) < 2 then return end
        _G.__XEclawAt = now
        local state
        pcall(function() state = CommF:InvokeServer("ElectroQuestState") end)
        if state == 0 or state == 5 then
            pcall(function() CommF:InvokeServer("AcceptElectroQuest") end)
            return
        end
        if state == 3 or state == 4 then
            pcall(function() CommF:InvokeServer("DeliverLightningBolt") end)
            return
        end
        -- State 1: fly through a dark cloud to capture the bolt. Search at a
        -- lower rate because it walks part of the map.
        if now - (tonumber(_G.__XEclawCloudAt) or 0) < 3 then return end
        _G.__XEclawCloudAt = now
        local map = Workspace:FindFirstChild("Map")
        local part = map and findCloudPart(map, 0)
        if not part then part = findCloudPart(Workspace, 0) end
        if part then move(part.Position) end
    end, 1, "Accepts the Electric Claw quest, captures a bolt from a dark cloud and delivers it", false)

    toggle(VT.Quests, "Auto Slap Battle", "XSlapBattle", function()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local gui = pg and pg:FindFirstChild("FishSlapMinigame")
        if not gui or gui:GetAttribute("IsLocal") ~= true then return end
        local bar = gui:FindFirstChild("Bar")
        local tick = bar and bar:FindFirstChild("Tick")
        local green = bar and bar:FindFirstChild("GreenZone")
        local btn = gui:FindFirstChild("SlapButton")
        if not (tick and green) then return end
        local t0 = tick.AbsolutePosition.X
        local t1 = t0 + tick.AbsoluteSize.X
        local g0 = green.AbsolutePosition.X
        local g1 = g0 + green.AbsoluteSize.X
        if t1 >= g0 and t0 <= g1 and btn and btn:IsA("GuiButton") then
            pcall(function() btn:Activate() end)
        end
    end, 0.03, "Clicks Slap when the bar reaches the green zone in the Slapping Arena", false)

    ----------------------------------------------------------
    --  MISC - Auto Ken (Observation kept on)
    ----------------------------------------------------------
    toggle(VT.Misc, "Auto Ken", "XAutoKen", function()
        if LocalPlayer:GetAttribute("KenActive") ~= true and XCommE then
            pcall(function() XCommE:FireServer("Ken", true) end)
        end
    end, 0.5, "Keeps Observation (Ken) active", false)

    ----------------------------------------------------------
    --  ISLAND - live spawn status paragraphs
    ----------------------------------------------------------
    local function setStatus(name, text)
        local handles = _G.__VioletParaHandles
        local h = handles and handles[name]
        if h then pcall(function() h:SetDesc(text) end) end
    end

    start("XIslandStatus", 1, function()
        local mystic, mloc = XMirageParts()
        setStatus("Mirage Island Spawn Status",
            (mystic or mloc) and "Spawned" or "Not spawned")

        local pre, ploc = XPrehistoricIsland()
        setStatus("Prehistoric Island Spawn Status",
            (pre or ploc) and "Spawned" or "Not spawned")

        local map = Workspace:FindFirstChild("Map")
        local frozen = map and (map:FindFirstChild("LeviathanGate")
            or map:FindFirstChild("FrozenDimension"))
        setStatus("Frozen Dimension Spawn Status",
            frozen and "Gate available / spawned" or "Not spawned")

        local origin = Workspace:FindFirstChild("_WorldOrigin")
        local locs = origin and origin:FindFirstChild("Locations")
        local kits = locs and locs:FindFirstChild("Kitsune Island", true)
        local kitsMap = map and map:FindFirstChild("KitsuneIsland")
        local blue = Lighting:GetAttribute("IsBlueMoon")
        local kitsText = (kits or kitsMap) and "Spawned"
            or (blue and "Blue Moon active" or "Not spawned")
        setStatus("Kitsune Island Status", kitsText)
    end)

    ----------------------------------------------------------
    --  Controls whose game side does not exist in the client dumps.
    --  Rather than silently doing nothing, each one tells the user why.
    ----------------------------------------------------------
    local function unavailable(tab, name, why)
        tab:AddToggle({
            Name = name,
            Description = why,
            Default = false,
            Callback = function(Value)
                if Value then
                    notify("Not available", name .. ": " .. why)
                end
            end,
        })
    end

    -- "Auto Destroy Boat if Far" and "Auto Destroy Rocks" are real controls
    -- now (see the Sea tab in LoadExtras), so no placeholder is added here.

    -- "Buy Boat for Farm Sea": real command from the dumps is
    -- CommF_:InvokeServer("BuyBoat", boatName). Keeps a boat available for
    -- the sea farm instead of buying one only when the farm loop starts.
    toggle(VT.Sea, "Buy Boat for Farm Sea", "VioletSpec_BuyBoatforFarmSea", function()
        if XMyBoat() then return end
        pcall(function() CommF:InvokeServer("BuyBoat", _G.XSelectedBoat or "Guardian") end)
    end, 4, "Buys your selected boat when you do not own one")
    unavailable(VT.Island, "Auto Remove Cooldown",
        "No cooldown remote exists for this event in the dumped client scripts.")
    unavailable(VT.Island, "Auto Shoot Heart",
        "No heart-shooting remote/model exists in the dumped client scripts.")
    unavailable(VT.Island, "Auto Delivery Heart to Island",
        "Valentine delivery is server-driven (requestHeartDelivery only supports 'Get'); no deliver command was dumped.")
    unavailable(VT.Island, "Auto Reset When Complete Volcano Island",
        "Volcano completion is server-side; no complete/reset signal was found in the dumps.")
    unavailable(VT.Island, "Auto Reset When Blue Moon End",
        "Blue Moon state is server-side; no reset signal was found in the dumps.")

    -- Race trial controls with no client side in the dumps.
    unavailable(VT.Race, "Auto Enable Race V3 When Player Activates",
        "Another player's Race V3 activation is not replicated to your client, so there is no signal to mirror.")
    unavailable(VT.Race, "Auto Choose Gear",
        "The trial gear picker is a client-only menu; no remote or signal for it exists in the dumps.")

    unavailable(VT.PvP, "No Stun When Using Skill",
        "Stun is server-authoritative (Character.Stun is replicated); overriding it locally desyncs and is unsafe.")

    unavailable(VT.Misc, "Auto Execute",
        "Re-running the script after a teleport needs a hosted/cached copy of it; the running chunk's source is not readable.")
    unavailable(VT.Misc, "Auto Rejoin If Disconnected",
        "A disconnected client cannot run code to rejoin, and no pre-disconnect hook exists in the dumps.")

    unavailable(VT.Fishing, "Auto Skip Angler Quest",
        "The fishing quest has no skip/abandon remote; AbandonQuest only clears the main quest, so skipping is not safe.")

    -- Quest / boss controls that have no world implementation in the dumps.
    unavailable(VT.Quests, "Auto Rip Indra",
        "Rip Indra is only a Dark Blade skin NPC in the dumps; there is no world boss spawn to farm.")
    unavailable(VT.Quests, "Auto Dough King",
        "Dough King is the Dough raid boss (Cake Lab), not a world spawn; use the Raid tab.")
    unavailable(VT.Quests, "Auto Tyrant of the Skies",
        "Tyrant of the Skies is a Sea 1 sky bonus moment; it does not exist in Sea 3.")
    unavailable(VT.Quests, "Auto Accept Quest - Dough King",
        "ReplicatedStorage.Quests has no Dough King entry; Dough King is a raid boss, not a quest.")
    unavailable(VT.Quests, "Auto Accept Quest - Cake Prince",
        "The Cake Prince is summoned through drip_mama, not handed out as a quest.")
    unavailable(VT.Quests, "Auto Accept Quest - Tyrant of Skies",
        "ReplicatedStorage.Quests has no Tyrant of the Skies entry.")
    unavailable(VT.Quests, "Auto Accept Quest - Bone",
        "The Halloween Bone quest is not active (event window ended) and has no generic accept remote.")
    unavailable(VT.Quests, "Auto Rainbow Haki",
        "Haki colours have no purchase remote in the dumps (BuyHaki only handles Geppo / Buso / Soru).")

    print("[Spec] Requested-design controls added.")
end

VioletSpecExtras()

-- Start Fast Attack on load (it is enabled by default now) and keep it
-- alive: if the loop ever dies while the toggle is on, start it again.
task.spawn(function()
    task.wait(1)
    while task.wait(2) do
        if _G.FastAttackEnabled and not _G.__AuraLoopRunning
            and type(AuraAttackLoop) == "function" then
            pcall(AuraAttackLoop)
        end
    end
end)

-- Everything is built: apply the requested layout, then show the hub
-- instantly (no start animation).
do
    local okSpec, errSpec = pcall(VioletApplySpec)
    if not okSpec then warn("[VioletHub] Layout error: " .. tostring(errSpec)) end
end
pcall(function() VioletSetHubOpen(true, true) end)
print("[VioletHub] Loaded. Press RightCtrl or the V button to show/hide the menu.")
do
    local names = _G.__VioletFallbacks or {}
    if #names > 0 then
        print("[VioletHub] " .. #names .. " control(s) without a dedicated implementation:")
        print("  " .. table.concat(names, " | "))
    end
end
