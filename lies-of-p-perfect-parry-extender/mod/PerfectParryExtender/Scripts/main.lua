-- PerfectParryExtender for Lies of P (UE4SS Lua mod)
--
-- Widens the perfect-guard (perfect parry) window by scaling the game's
-- "PerfectGuardDuration" value on LActionSystemData / ActionSystemDataBP_C.
-- Vanilla window: 0.155 s.
--
-- Control: run "Parry Panel.bat" in this mod's folder (dropdown + live status).
-- The panel and the mod talk through two files in the mod folder:
--   control.txt  (panel -> mod)  enabled=1 / multiplier=1.5
--   status.txt   (mod -> panel)  what was found and what is applied
--
-- Hotkeys still work and keep the panel in sync:
--   F7 toggle on/off, F8 next multiplier, F6 full rescan (fallback discovery)

local PROP = "PerfectGuardDuration"
local KNOWN_CLASSES = { "ActionSystemDataBP_C", "LActionSystemData" }
local CDO_PATH = "/Script/ProjectP.Default__LActionSystemData"
local MULTIPLIERS = { 1.0, 1.25, 1.5, 2.0, 3.0, 5.0, 10.0 }

-- ---------------------------------------------------------------- paths
local function modDir()
    local src = debug.getinfo(1, "S").source or ""
    src = src:gsub("^@", ""):gsub("/", "\\")
    local dir = src:match("^(.*)\\Scripts\\[^\\]+$")
    return dir or "."
end
local MOD_DIR      = modDir()
local CONTROL_FILE = MOD_DIR .. "\\control.txt"
local STATUS_FILE  = MOD_DIR .. "\\status.txt"

-- ---------------------------------------------------------------- state
local enabled    = true
local multiplier = 1.5
local classes    = {}           -- [className] = true
for _, c in ipairs(KNOWN_CLASSES) do classes[c] = true end

local originals  = {}           -- [fullName] = vanilla value
local live = { found = false, base = nil, current = nil, object = "", count = 0, lastApply = "never" }
local lastControlText = nil

local function log(msg)
    print("[PerfectParryExtender] " .. tostring(msg) .. "\n")
end

local function nearlyEqual(a, b) return math.abs(a - b) < 1e-5 end

-- ---------------------------------------------------------------- files
local function readFile(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local t = f:read("*a")
    f:close()
    return t
end

local function writeFile(path, text)
    local f = io.open(path, "w")
    if not f then return false end
    f:write(text)
    f:close()
    return true
end

local function writeControl()
    local text = string.format("enabled=%d\nmultiplier=%s\n", enabled and 1 or 0, tostring(multiplier))
    lastControlText = text
    writeFile(CONTROL_FILE, text)
end

local function writeStatus()
    local lines = {
        "heartbeat=" .. tostring(os.time()),
        "enabled=" .. (enabled and 1 or 0),
        "multiplier=" .. tostring(multiplier),
        "found=" .. (live.found and 1 or 0),
        "objects=" .. tostring(live.count),
        "base=" .. (live.base and string.format("%.4f", live.base) or ""),
        "current=" .. (live.current and string.format("%.4f", live.current) or ""),
        "object=" .. live.object,
        "lastapply=" .. live.lastApply,
    }
    writeFile(STATUS_FILE, table.concat(lines, "\n") .. "\n")
end

-- returns true if control settings changed
local function readControl()
    local text = readFile(CONTROL_FILE)
    if not text or text == lastControlText then return false end
    lastControlText = text
    local e = text:match("enabled%s*=%s*(%d)")
    local m = tonumber(text:match("multiplier%s*=%s*([%d%.]+)"))
    local changed = false
    if e ~= nil then
        local ne = (e == "1")
        if ne ~= enabled then enabled = ne; changed = true end
    end
    if m and m > 0 and m <= 20 and not nearlyEqual(m, multiplier) then
        multiplier = m; changed = true
    end
    if changed then
        log(string.format("control: enabled=%s multiplier=%.2fx", tostring(enabled), multiplier))
    end
    return changed
end

-- ---------------------------------------------------------------- patching
-- Patches one object; returns base, applied value (or nil if not applicable).
local function applyToObject(obj)
    if not obj or not obj:IsValid() then return nil end
    local ok, cur = pcall(function() return obj[PROP] end)
    if not ok or type(cur) ~= "number" then return nil end
    local full = obj:GetFullName()
    if originals[full] == nil then
        originals[full] = cur
        log(string.format("found %s = %.4f on %s", PROP, cur, full))
    end
    local base = originals[full]
    local want = enabled and (base * multiplier) or base
    if not nearlyEqual(cur, want) then
        obj[PROP] = want
        log(string.format("set %s %.4f -> %.4f on %s", PROP, cur, want, full))
    end
    return base, want, full
end

local function applyAll()
    local count = 0
    local report = nil   -- prefer a live world instance over the class default
    local seen = {}
    for className, _ in pairs(classes) do
        local list = FindAllOf(className)
        if list then
            for _, inst in ipairs(list) do
                local base, want, full = applyToObject(inst)
                if base and not seen[full] then
                    seen[full] = true
                    count = count + 1
                    report = report or { base, want, full }
                end
            end
        end
    end
    local cdo = StaticFindObject(CDO_PATH)
    if cdo and cdo:IsValid() then
        local base, want, full = applyToObject(cdo)
        if base and not seen[full] then
            count = count + 1
            report = report or { base, want, full .. " (class default - load into the world)" }
        end
    end
    live.found = report ~= nil
    if report then
        live.base, live.current, live.object = report[1], report[2], report[3]
    end
    live.count = count
    live.lastApply = os.date("%H:%M:%S")
    return count
end

-- slow fallback: discover any class declaring the property
local function discoverOwners()
    ForEachUObject(function(obj)
        pcall(function()
            if not obj:IsValid() then return end
            local meta = obj:GetClass():GetFName():ToString()
            if meta ~= "Class" and meta ~= "BlueprintGeneratedClass" then return end
            obj:ForEachProperty(function(prop)
                if prop:GetFName():ToString() == PROP then
                    local short = obj:GetFName():ToString()
                    if not classes[short] then log("discovered owner class " .. short) end
                    classes[short] = true
                end
            end)
        end)
    end)
end

local function applySoon()
    ExecuteInGameThread(function()
        local ok, err = pcall(applyAll)
        if not ok then log("apply error: " .. tostring(err)) end
        pcall(writeStatus)
    end)
end

-- ---------------------------------------------------------------- hotkeys
local function multIndex()
    for i, m in ipairs(MULTIPLIERS) do
        if nearlyEqual(m, multiplier) then return i end
    end
    return 0
end

RegisterKeyBind(Key.F7, function()
    enabled = not enabled
    log("hotkey toggle: " .. (enabled and "ON" or "OFF"))
    writeControl()
    applySoon()
end)

RegisterKeyBind(Key.F8, function()
    local i = multIndex() % #MULTIPLIERS + 1
    multiplier = MULTIPLIERS[i]
    enabled = true   -- picking a multiplier means "use it"
    log(string.format("hotkey multiplier: %.2fx (enabled)", multiplier))
    writeControl()
    applySoon()
end)

RegisterKeyBind(Key.F6, function()
    log("manual rescan")
    ExecuteInGameThread(function()
        pcall(discoverOwners)
        pcall(applyAll)
        pcall(writeStatus)
    end)
end)

-- ---------------------------------------------------------------- hooks / loops
RegisterInitGameStatePostHook(function()
    ExecuteWithDelay(2000, applySoon)
end)

-- poll control file every 500 ms; re-assert values every 2 s (covers map loads)
local tick = 0
LoopAsync(500, function()
    tick = tick + 1
    local ok, changed = pcall(readControl)
    if (ok and changed) or tick % 4 == 0 then
        applySoon()
    else
        pcall(writeStatus)  -- heartbeat so the panel knows the game is running
    end
    return false  -- keep looping
end)

-- initial state: respect an existing control file, else create one
if not readControl() then writeControl() end
pcall(writeStatus)
log(string.format("loaded. dir=%s enabled=%s multiplier=%.2fx", MOD_DIR, tostring(enabled), multiplier))
