--========================================================--
--  Redz Hub | Blox Fruits | Farm (patched)
--  Kept the original Redz Hub UI / function layout.
--  Fixed quest ids, added full Sea 1 auto-level grind,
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

if _G.__RedzIdleConn then
    pcall(function() _G.__RedzIdleConn:Disconnect() end)
    _G.__RedzIdleConn = nil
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
                if gui.Name == "redz Library V5" then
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

--========================================================--
--  Safe defaults first (so nothing reads nil if the UI fires
--  a callback while it is still being built).
--========================================================--
_G.SelectedWeapon = _G.SelectedWeapon or "Melee"
_G.FastAttackEnabled = false
_G.AuraRange = _G.AuraRange or 25
_G.AttackPlayers = false
_G.FarmMethod = _G.FarmMethod or "Hover"
_G.TravelSpeed = 220
_G.HoverHeight = 20
_G.AttackDelay = _G.AttackDelay or 0.1
_G.NoclipWhileTraveling = _G.NoclipWhileTraveling ~= false

--========================================================--
--  UI library (cached so re-running the script does not
--  re-download it, which can freeze the client).
--========================================================--
print("[RedzHub] Loading UI...")
local RedzLibURL = "https://raw.githubusercontent.com/PlockScripts/Library-ui/refs/heads/main/Redzhubui"
local LibCacheFile = "RedzHub_LibV5.lua"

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

local function WriteLibCache(src)
    if type(writefile) ~= "function" then return end
    pcall(writefile, LibCacheFile, src)
end

local libSource = _G.__RedzLibV5Source
if type(libSource) ~= "string" or #libSource < 1000 then
    libSource = ReadLibCache()
end
if type(libSource) ~= "string" or #libSource < 1000 then
    local okGet, fetched = pcall(function() return game:HttpGet(RedzLibURL) end)
    if not okGet or type(fetched) ~= "string" or #fetched < 1000 then
        error("[RedzHub] Could not load the Redz UI library: " .. tostring(fetched))
    end
    libSource = fetched
    WriteLibCache(libSource)
end
_G.__RedzLibV5Source = libSource
local redzlib = loadstring(libSource)()
print("[RedzHub] UI library ready.")

local Window = redzlib:MakeWindow({
    Title = "Redz Hub | Blox Fruits",
    SubTitle = "Farm",
    SaveFolder = "RedzHub_BloxFruits"
})

local FarmTab = Window:MakeTab({"Farm", "swords"})

FarmTab:AddDropdown({
    Name = "Select Weapon",
    Description = "Choose your farming weapon",
    Options = {"Melee", "Sword", "Gun", "Blox Fruit"},
    Default = "Melee",
    Callback = function(Value)
        _G.SelectedWeapon = Value
    end
})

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

local SettingsTab = Window:MakeTab({"Settings", "settings"})

SettingsTab:AddToggle({
    Name = "Fast Attack",
    Default = false,
    Callback = function(Value)
        _G.FastAttackEnabled = Value
        if Value and type(AuraAttackLoop) == "function" then
            task.spawn(AuraAttackLoop)
        end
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
    Min = 10,
    Max = 40,
    Callback = function(Value)
        _G.HoverHeight = Value
    end
})

SettingsTab:AddToggle({
    Name = "Bring Mobs",
    Description = "While farming, pulls nearby mobs directly under you",
    Default = false,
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
    if team and team:lower():find("marine") then
        return QuestData.Marine
    end
    return QuestData.Pirate
end

local function GetTierIndex(level)
    local path = GetQuestPath(GetPlayerData().team)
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

local function EquipWeapon(weaponType)
    local player = LocalPlayer
    local backpack = player:FindFirstChild("Backpack")
    local character = GetCharacter()
    if not backpack or not character then return nil end

    local already = GetEquippedTool()
    if already then
        local n = already.Name:lower()
        local ok = (weaponType == "Melee" and (n:find("combat") or n:find("melee") or n:find("fist") or n:find("buso")))
            or (weaponType == "Sword" and (n:find("sword") or n:find("cutlass") or n:find("saber") or n:find("katana") or n:find("blade") or n:find("trident")))
            or (weaponType == "Gun" and (n:find("gun") or n:find("pistol") or n:find("flintlock") or n:find("bazooka")))
            or (weaponType == "Blox Fruit" and n:find("fruit"))
        if ok then return already end
    end

    for _, tool in ipairs(backpack:GetChildren()) do
        if tool:IsA("Tool") then
            local name = tool.Name:lower()
            if (weaponType == "Melee" and (name:find("combat") or name:find("melee") or name:find("fist") or name:find("buso")))
            or (weaponType == "Sword" and (name:find("sword") or name:find("cutlass") or name:find("saber") or name:find("katana") or name:find("blade") or name:find("trident")))
            or (weaponType == "Gun" and (name:find("gun") or name:find("pistol") or name:find("flintlock") or name:find("bazooka")))
            or (weaponType == "Blox Fruit" and name:find("fruit")) then
                tool.Parent = character
                return tool
            end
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
local function TravelTo(targetPos, speedOverride, force)
    if typeof(targetPos) == "CFrame" then
        targetPos = targetPos.Position
    end

    local hrp = GetHumanoidRootPart()
    if not hrp then return false end

    local startPos = hrp.Position
    local dist = (targetPos - startPos).Magnitude
    if dist < 4 then return true end

    local speed = math.max(speedOverride or _G.TravelSpeed or TWEEN_SPEED, 10)
    local duration = math.clamp((dist / speed) * 1.45, 0.3, 120)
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

    local t0 = os.clock()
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

            local char = GetCharacter()
            local hum = GetHumanoid()
            local myHrp = char and char:FindFirstChild("HumanoidRootPart")
            if not (myHrp and hum and hum.Health > 0) or myHrp ~= hrp then break end

            local alpha = math.clamp((os.clock() - t0) / duration, 0, 1)
            local eased = alpha * alpha * (3 - 2 * alpha) -- smoothstep
            local pos = QuadraticBezier(startPos, control, targetPos, eased)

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

            if alpha >= 1 then
                completed = true
                break
            end

            RunService.RenderStepped:Wait()
        end
    end)
    if not okLoop then
        print("[AutoFarm] Travel error: " .. tostring(loopErr))
    end

    local myHrp = GetHumanoidRootPart()
    if myHrp then
        myHrp.AssemblyLinearVelocity = Vector3.zero
        if completed then
            myHrp.CFrame = CFrame.new(targetPos) * (myHrp.CFrame - myHrp.CFrame.Position)
        end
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

local function AttackTarget(target, skipAttackRemote, others)
    if not target or not target.Parent then return false end
    local humanoid = target:FindFirstChildOfClass("Humanoid")
    local hrp = target:FindFirstChild("HumanoidRootPart")
    if not humanoid or not hrp or humanoid.Health <= 0 then return false end

    -- Never fire hits from far away (anti-cheat / wasted remotes).
    local myHrp = GetHumanoidRootPart()
    if myHrp and (hrp.Position - myHrp.Position).Magnitude > 60 then
        return false
    end

    local tool = GetEquippedTool() or EquipWeapon(_G.SelectedWeapon or "Melee")

    local hitPart = target:FindFirstChild("UpperTorso")
        or target:FindFirstChild("Head")
        or hrp

    -- The game accepts a list of {enemy, part} pairs as the second argument
    -- of RegisterHit. Firing that once damages the whole group; separate
    -- RegisterHit calls only ever hit one NPC.
    if RegisterHitRemote and hitPart then
        local hitList = {}
        if others then
            for _, entry in ipairs(others) do
                if entry and entry[1] and entry[1].Parent and entry[2] and entry[2].Parent then
                    hitList[#hitList + 1] = entry
                end
            end
        end
        RegisterHitRemote:FireServer(hitPart, hitList, nil, tostring(math.random(10000000, 99999999)))
    end

    if RegisterAttackRemote and not skipAttackRemote then
        RegisterAttackRemote:FireServer(0.5, 1)
    end

    if tool then
        local remoteEvent = tool:FindFirstChild("RemoteEvent")
        local holding = tool:FindFirstChild("Holding")
        local mousePos = tool:FindFirstChild("MousePos")
        if remoteEvent and holding and mousePos then
            if holding:IsA("BoolValue") then holding.Value = true end
            if mousePos:IsA("Vector3Value") then mousePos.Value = hrp.Position end
            remoteEvent:FireServer("Attack", hrp.Position)
        end
    end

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
    if AuraLoopRunning then return end
    AuraLoopRunning = true
    print("[FastAttack] Started")
    while _G.FastAttackEnabled do
        -- While the level farm is running, KillTarget already attacks at
        -- AttackDelay. Running both would double the remote spam for no
        -- extra damage, so the aura only works when farming is off.
        if IsAlive() and not _G.AutoFarmLevel and not _G.AutoFarmNearest and not _G.__BossFarmActive then
            local targets = GetNearbyTargets()
            if #targets > 0 then
                AttackNearbyEnemies(targets[1].model, 8)
            end
        end
        task.wait(math.max(_G.AttackDelay or 0.1, 0.05))
    end
    AuraLoopRunning = false
    print("[FastAttack] Stopped")
end

--========================================================--
--  Bring Mobs (magnet)
--  While the level farm is running, every enemy within
--  MobBringRange is placed in a small ring just under the
--  player, so hits land without travelling between mobs.
--========================================================--
local MobBringRange = 150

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
        end
        return _G.AutoFarmLevel == true and _G.__BossFarmActive ~= true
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
            if _G.AutoFarmLevel or _G.__BossFarmActive then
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
        if _G.__BossFarmActive then return "paused" end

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

                if dist > 120 then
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
            if _G.__BossFarmActive then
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

-- 1 = Sea 1, 2 = Sea 2, 3 = Sea 3 (same PlaceIds the game uses)
local function GetWorld()
    local placeId = game.PlaceId
    if placeId == 4442272183 or placeId == 79091703265657 then return 2 end
    if placeId == 7449423635 or placeId == 100117331123089 then return 3 end
    return 1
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
    if prompt and type(fireproximityprompt) == "function" then
        pcall(fireproximityprompt, prompt)
        return true
    end
    return false
end

--========================================================--
--  Boss section (Sea 1)
--  Lists the bosses that are actually alive in the workspace,
--  then travels with the normal Redz tween (no teleports) and
--  kills them through the same combat path as the level farm.
--========================================================--
local Sea1Bosses = {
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
}

local BossByName = {}
for _, def in ipairs(Sea1Bosses) do
    BossByName[def.Name] = def
end

-- Separate-island bosses: take the game's own entrance warp first
-- (the same bubble/portal used by the level farm), then tween.
local BossEntrances = {
    ["Fishman Lord"] = Vector3.new(61163.85, 11.68, 1819.78),
    ["Wysper"]       = Vector3.new(-7894.62, 5547.14, -380.29),
    ["Thunder God"]  = Vector3.new(-7894.62, 5547.14, -380.29),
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

    for _, def in ipairs(Sea1Bosses) do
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
        string.format("Spawned Bosses (Sea 1) - %d", #list),
        #names > 0 and table.concat(names, ", ") or "None spawned right now."
    )
end

local function BossRefresh(announce)
    if GetWorld() ~= 1 then
        if BossDropdown then BossDropdown:Set({}, false) end
        if BossStatus then BossStatus:Set("Spawned Bosses", "Available in Sea 1 only.") end
        if announce then Notify("Boss Scanner", "Boss scanning is Sea 1 only.") end
        return {}
    end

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
            Notify("Boss Scanner", "No Sea 1 bosses spawned right now.")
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
            if GetWorld() ~= 1 then
                if not warnedWorld then
                    warnedWorld = true
                    Notify("Boss Farm", "Boss farming is available in Sea 1 only.")
                end
                task.wait(2)
                return
            end
            warnedWorld = false

            if not IsAlive() then
                task.wait(0.8)
                return
            end

            local def = _G.SelectedBossDef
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
            if GetWorld() ~= 1 then
                if not warnedWorld then
                    warnedWorld = true
                    Notify("Boss Farm", "Boss farming is available in Sea 1 only.")
                end
                task.wait(2)
                return
            end
            warnedWorld = false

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
    Title = "Spawned Bosses (Sea 1)",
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
    Description = "Re-scan for spawned Sea 1 bosses",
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

            if GetWorld() ~= 1 then
                reject("Boss farming is available in Sea 1 only.")
                return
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
        if GetWorld() == 1 then
            SetBossStatus(ScanSpawnedBosses())
        end
    end
end)

--========================================================--
--  Shop tab
--========================================================--
local ShopTab = Window:MakeTab({"Shop", "shopping-cart"})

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
local RaidTab = Window:MakeTab({"Raids & Dungeons", "skull"})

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
print("Redz Hub loaded successfully! Farm tab ready.")
