-- Offline Free Practice and an explicit Contour Rally Weekend trial.
-- This mod stays idle throughout ordinary game launches. No network or input injection.
local here = debug.getinfo(1, "S").source:match("^@(.*[/\\])")
if not here then return end

local function read_file(path, limit)
    local file = io.open(path, "rb")
    if not file then return nil end
    local text = file:read(limit + 1)
    file:close()
    if text and #text <= limit then return text end
end

local dir = read_file(here .. "bridge-path.txt", 512)
if not dir or not dir:match("^%a:[/\\]") or dir:find("[%c]") then return end
dir = dir .. "\\"
local step
local function begin(request_file, previous_car)
local raw = read_file(dir .. request_file, 1536)
if not raw then return end
local id, expiry, build, mode, track, car, level = raw:match(
    "^ACRQ1 ([0-9a-f]+) (%d+) (%d+) (%a+) ([%w_]+) ([%w_]+) ([%w_]+)\r?\n$")
local time_choice
if not id then
    id, expiry, build, mode, track, car, level, time_choice = raw:match(
        "^ACRQ2 ([0-9a-f]+) (%d+) (%d+) (%a+) ([%w_]+) ([%w_]+) ([%w_]+) (%a+)\r?\n$")
end
local minute_token
if not id then
    id, expiry, build, mode, track, car, level, time_choice, minute_token = raw:match(
        "^ACRQ3 ([0-9a-f]+) (%d+) (%d+) (%a+) ([%w_]+) ([%w_]+) ([%w_]+) (%a+) (%d+)\r?\n$")
end
local weather, wetness_token
if not id then
    id, expiry, build, mode, track, car, level, time_choice, minute_token, weather = raw:match(
        "^ACRQ4 ([0-9a-f]+) (%d+) (%d+) (%a+) ([%w_]+) ([%w_]+) ([%w_]+) (%a+) (%S+) (%a+)\r?\n$")
end
if not id then
    id, expiry, build, mode, track, car, level, time_choice, minute_token, weather, wetness_token = raw:match(
        "^ACRQ5 ([0-9a-f]+) (%d+) (%d+) (%a+) ([%w_]+) ([%w_]+) ([%w_]+) (%a+) (%S+) (%a+) (%S+)\r?\n$")
    if weather == "default" then weather = nil end
end
local livery_token, custom_name, selected_id
if not id then
    id, expiry, build, mode, track, car, level, time_choice, minute_token, weather, wetness_token, livery_token = raw:match(
        "^ACRQ7 ([0-9a-f]+) (%d+) (%d+) (%a+) ([%w_]+) ([%w_]+) ([%w_]+) (%a+) (%S+) (%a+) (%S+) (%S+)\r?\n$")
    if weather == "default" then weather = nil end
    if wetness_token == "-" then wetness_token = nil end
end
local snow_token
if not id then
    id, expiry, build, mode, track, car, level, time_choice, minute_token, weather, wetness_token, snow_token = raw:match(
        "^ACRQ8 ([0-9a-f]+) (%d+) (%d+) (%a+) ([%w_]+) ([%w_]+) ([%w_]+) (%a+) (%S+) (%a+) (%S+) (%S+)\r?\n$")
    if not id then
        id, expiry, build, mode, track, car, level, time_choice, minute_token, weather, wetness_token, snow_token, livery_token = raw:match(
            "^ACRQ8 ([0-9a-f]+) (%d+) (%d+) (%a+) ([%w_]+) ([%w_]+) ([%w_]+) (%a+) (%S+) (%a+) (%S+) (%S+) (%S+)\r?\n$")
    end
    if weather == "default" then weather = nil end
    if wetness_token == "-" then wetness_token = nil end
end
if time_choice == "default" and minute_token == "-" then time_choice, minute_token = nil, nil end
-- EWeatherType values in DT_WeatherTypes for Steam build 26756580.
local weather_types = {
    clear=0, lightclouds=1, heavyclouds=2, lightfog=3, heavyfog=4, lightrain=5,
    heavyrain=6, storm=7, lightsnow=8, heavysnow=9, blizzard=10
}
-- Separate protocol so an older single-stage adapter cannot run only SS1.
local weekend, calendar
if not id then
    id, expiry, build, mode, track, car, level, time_choice, calendar = raw:match(
        "^ACRQ9 ([0-9a-f]+) (%d+) (%d+) (weekend) ([%w_]+) ([%w_]+) ([%w_]+) (%a+) ([%w_:,]+)\r?\n$")
    if id then
        weekend = {}
        for row in (calendar .. ","):gmatch("(.-),") do
            local road, minute, sky, wet, snow = row:match("^([%w_]+):(%d+):(%a+):(%d+):(%d+)$")
            local key = road and road:match("^ContourLidar([0-9a-f]+)FullForward$")
            if not key or #key ~= 12 or (#weekend == 0 and (road ~= track or road ~= level .. "FullForward"))
                or not weather_types[sky] or #minute > 4 or #wet > 3 or #snow > 3 then return end
            if #weekend == 0 then
                minute_token, weather, wetness_token, snow_token = minute, sky, wet, snow
            end
            weekend[#weekend+1] = {road=road, minute=tonumber(minute), sky=weather_types[sky],
                wet=tonumber(wet), snow=tonumber(snow)}
        end
    end
end
local weather_type = weather_types[weather]
local min_wetness = {[weather_types.lightrain]=20, [weather_types.heavyrain]=25, [weather_types.storm]=25}
local snow_percent = tonumber(snow_token)
local wetness_percent = tonumber(wetness_token)
local legacy_times = {morning=360, noon=720, evening=1080, night=1380}
local start_minute = tonumber(minute_token) or legacy_times[time_choice]
local start_seconds = start_minute and start_minute * 60
local start_clock
if not id or #id ~= 32 then return end
local claimed = dir .. "claimed-" .. id .. ".txt"
if not os.rename(dir .. request_file, claimed) then return end
-- Detect replacement between inspecting and claiming a freshly published request.
if read_file(claimed, 1536) ~= raw then return end

local function status(state, message)
    message = tostring(message):gsub("[%c]", " "):sub(1, 1536)
    local path = dir .. "status.txt"
    local tmp = dir .. "status-" .. id .. ".tmp"
    local file, reason = io.open(tmp, "wb")
    if not file then error("Cannot publish status: " .. tostring(reason)) end
    local result = file:write("ACRS1 ", id, " ", state, " ", message, "\n")
    local closed = file:close()
    if not (result and closed) then error("Cannot finish status file") end
    -- Windows rename cannot replace an existing destination. Readers tolerate the gap.
    os.remove(path)
    assert(os.rename(tmp, path))
end

expiry = tonumber(expiry)
local function check_request()
    local now = os.time()
    assert(expiry and expiry > now and expiry <= now + 300, "Request expired or invalid")
    local cancelled = io.open(dir .. "cancel-" .. id .. ".txt", "rb")
    if cancelled then cancelled:close(); error("Cancelled by launcher") end
end

local ok, why = pcall(function()
    check_request()
    assert(build == "26756580", "Unaudited game build")
    assert(mode == "hotlap" or mode == "freedrive" or weekend, "Unknown session mode")
    if weekend then
        local clocks = {morning=485, noon=720, evening=945, night=1380}
        assert(not previous_car and #weekend >= 2 and #weekend <= 12 and clocks[time_choice] == start_minute, "Invalid calendar")
        for _, s in ipairs(weekend) do
            assert((s.minute == 485 or s.minute == 720 or s.minute == 945 or s.minute == 1380)
                and s.wet >= (min_wetness[s.sky] or 0) and s.wet <= 100 and s.snow <= 100, "Invalid conditions")
        end
    end
    if previous_car then
        assert(mode == "hotlap" and car == previous_car and not livery_token and time_choice
            and minute_token and weather and wetness_token and snow_token, "Incomplete continuation")
    end
    if livery_token and livery_token ~= "factory" then
        local hex = livery_token:match("^user%-([0-9a-f]+)$")
        assert(hex and #hex <= 192 and #hex % 2 == 0, "Invalid livery name")
        custom_name = hex:gsub("..", function(pair) return string.char(tonumber(pair, 16)) end)
        assert(not custom_name:find("[%c/\\]") and not custom_name:match("^_"), "Invalid livery name")
    end
    assert(not weather or weather_type ~= nil, "Unknown weather preset")
    if snow_token then
        assert(snow_token:match("^%d+$") and #snow_token <= 3 and snow_percent <= 100
            and tostring(snow_percent) == snow_token, "Invalid starting snow cover")
    end
    if wetness_token then
        assert(#wetness_token <= 3 and wetness_token:match("^%d+$") and wetness_percent <= 100
            and tostring(wetness_percent) == wetness_token, "Invalid starting road wetness")
        assert(wetness_percent >= (min_wetness[weather_type] or 0), "Starting wetness below the weather minimum")
    end
    assert(not time_choice or legacy_times[time_choice], "Unknown time of day")
    if minute_token then
        assert(minute_token:match("^%d+$") and #minute_token <= 4 and start_minute < 1440, "Invalid starting time")
        start_clock = ("%02d:%02d"):format(math.floor(start_minute / 60), start_minute % 60)
    end
    assert(#track <= 128 and #car <= 128 and #level <= 128, "Invalid row length")
end)
if not ok then status("error", why); return end
status("waiting", "Waiting for the game to initialize")

local fast_logos = read_file(dir .. "skip-logos-" .. id .. ".txt", 64) == id .. "\n"
-- os.time is Unix wall time; os.clock is process-relative CRT seconds on Windows.
-- Tracing is independent of the session state and may fail without affecting launch.
local function trace(event, detail)
    pcall(function()
        local path = dir .. "intro-" .. id .. ".tsv"
        local file = io.open(path, "ab")
        if not file then return end
        local clock = os.clock and ("%.3f"):format(os.clock()) or "-"
        local clean = tostring(detail or ""):gsub("[%c]", " "):sub(1, 300)
        file:write(("%d\t%s\t%s\t%s\n"):format(os.time(), clock, event, clean))
        file:close()
    end)
end
trace("claimed", fast_logos and "fast" or "normal")

local UE = require("UEHelpers")
local function valid(object)
    return object and object:IsValid()
end

-- A title/page can stay in the object registry after leaving the screen.
-- Follow its UMG attachment and active switcher slots up to the actual viewport.
local function shown(widget)
    local node = widget
    for _ = 1, 64 do
        if not valid(node) or not node:IsVisible() then return false end
        if node:IsA("/Script/UMG.UserWidget") and node:IsInViewport() then return true end
        local parent = node:GetParent()
        if valid(parent) then
            if parent:IsA("/Script/UMG.WidgetSwitcher") then
                local active = parent:GetActiveWidget()
                if not valid(active) or active:GetFullName() ~= node:GetFullName() then return false end
            end
            node = parent
        else
            local tree = node:GetOuter()
            if not valid(tree) or not tree:IsA("/Script/UMG.WidgetTree") then return false end
            node = tree:GetOuter()
        end
    end
    return false
end

local function current_object(class, world, predicate)
    local found
    for _, obj in ipairs(FindAllOf(class) or {}) do
        if valid(obj) and not obj:GetFullName():find("Default__", 1, true) then
            local owner_world = obj:GetWorld()
            if valid(owner_world) and owner_world:GetFullName() == world:GetFullName()
                and predicate(obj) then
                assert(not found, "Ambiguous live " .. class)
                found = obj
            end
        end
    end
    return found
end

local logo_seen, playing_seen, logo_gone, speed_attempted = false, false, false, false
local masked_name, masked_opacity, masked_at
local function restore_logo(logo)
    if masked_name and valid(logo) and logo:GetFullName() == masked_name then
        logo:SetRenderOpacity(masked_opacity)
        masked_name = nil
        trace("opacity_restored")
    end
end

local function observe_logo(world)
    local logo = current_object("WB_LogoSplashScreen_C", world, shown)
    if not logo then
        if logo_seen and not logo_gone then
            trace("logo_gone")
            logo_gone = true
        end
        return
    end
    if not logo_seen then
        trace("logo_visible")
        logo_seen = true
    end
    if speed_attempted then
        -- A still-attached splash must remain readable if its player stalls.
        if masked_at and os.time() >= masked_at + 3 then restore_logo(logo) end
        return
    end
    if playing_seen and not fast_logos then return end
    local anim = logo.LogoAnimation
    if not valid(anim) or not logo:IsAnimationPlaying(anim) then return end
    playing_seen = true
    local timed, timeline = pcall(function()
        return ("timeline_s=%.3f duration_s=%.3f"):format(
            logo:GetAnimationCurrentTime(anim), anim:GetEndTime() - anim:GetStartTime())
    end)
    trace("logo_playing", timed and timeline or "")
    if not fast_logos then return end
    speed_attempted = true
    -- Let the game bind its finish event and start its own animation first.
    -- Changing that player's rate preserves game ownership of the transition.
    logo:SetPlaybackSpeed(anim, 64.0)
    trace("speed_applied", "64")
    local opacity = logo:GetRenderOpacity()
    if type(opacity) == "number" then
        masked_name, masked_opacity, masked_at = logo:GetFullName(), opacity, os.time()
        logo:SetRenderOpacity(0.0)
        trace("opacity_applied")
    end
end

local function cdo(path)
    local value = StaticFindObject(path)
    assert(valid(value), "Missing native object " .. path)
    return value
end

local function library()
    return cdo("/Script/acr.Default__RaceEventUtilsFunctionLibrary")
end

local function player_component(class, world, pc)
    return current_object(class, world, function(obj)
        local owner = obj:GetOwner()
        if not valid(owner) then return false end
        -- The build can attach the component to the local controller or its player state.
        return owner:GetFullName() == pc:GetFullName() or
            (valid(pc.PlayerState) and owner:GetFullName() == pc.PlayerState:GetFullName())
    end)
end

local function typed_settings(lib, pc)
    local event = lib:GetRaceEvent(pc)
    if not valid(event) then return nil end
    assert(lib:GetRaceEventConfigurationId(pc):ToString() == (weekend and "DefaultRally" or "DefaultFreePractice"),
        "A different race event is active")
    local settings = lib:GetRaceEventRaceSettingsComponent(pc)
    if not valid(settings) then return nil end
    if weekend then
        assert(settings.bTimeUploadAllowed == false, "Offline Rally Weekend required")
        local component = lib:GetRaceEventRaceSettingsRallyWeekendComponent(pc)
        if valid(component) then return component end
        return nil
    end
    assert(settings:IsA("/Script/acr.RaceEventRaceSettingsFreePracticeComponent"),
        "Event has a different settings type")
    assert(settings.bTimeUploadAllowed == false, "Free Practice allows uploading times")
    return settings
end

local function weather_matches(options)
    return options.Preset.WeatherType == weather_type and options.Preset.bRandom == false
        and options.bDynamicWeather == false
end

local function wetness_matches(options)
    -- StartingWetness is a single-precision fraction. The live surface can evolve.
    return math.abs(options.StartingWetness - wetness_percent / 100) < 0.000001
end

-- The game stores a per-car FName in LocalPlayerData.CarsLivery.
-- Resolve the actual ID through the active game's registry, never make
-- an ID from a folder name or rewrite a save file.
local function livery_map(world)
    local instance = world.OwningGameInstance
    assert(valid(instance) and valid(instance.PlayerProfile), "Player profile unavailable")
    return instance.PlayerProfile.PlayerData.CarsLivery
end

local function choose_livery(world)
    local game = world.OwningGameInstance
    local registry
    for _, obj in ipairs(FindAllOf("LiveryCustomizationSubsystem") or {}) do
        if valid(obj) and not obj:GetFullName():find("Default__", 1, true)
            and valid(obj:GetOuter()) and obj:GetOuter():GetFullName() == game:GetFullName() then
            assert(not registry, "Ambiguous livery registry")
            registry = obj.CarLiveriesMap
        end
    end
    local key = FName(car)
    assert(registry and registry:Contains(key), "No registered liveries for this car")
    local entries = registry:Find(key):get().Liveries
    local chosen
    entries:ForEach(function(entry, value)
        local skin = value:get()
        if not valid(skin) then return end
        local name = entry:get():ToString()
        local is_user = skin:IsA("/Script/acr.UserAcrLivery")
        local match = not custom_name and not is_user and name == car
        if custom_name and is_user then
            match = name:lower() == custom_name:lower()
                or skin.DisplayName:ToString():lower() == custom_name:lower()
        end
        if match then
            assert(not chosen, "Ambiguous livery name")
            chosen = name
        end
    end)
    assert(chosen, "ACR did not register this livery. Choose another livery or Game setting.")
    selected_id = chosen
    livery_map(world):Add(key, FName(chosen))
end

local function check_livery(world)
    if not livery_token then return end
    local map, key = livery_map(world), FName(car)
    assert(selected_id and map:Contains(key) and map:Find(key):get():ToString() == selected_id,
        "ACR did not retain the selected livery")
end

local function snow_matches(options)
    return math.abs(options.StartingAccumulatedSnow - snow_percent / 100) < 0.000001
end

local function weekend_check(settings)
    local rows = settings.RallyWeekendCalendar.RallyWeekendSubEvents
    assert(#rows == #weekend, "Unexpected native stage count: " .. #rows)
    for i, spec in ipairs(weekend) do
        local row = rows[i]
        local w = row.WeatherOptions
        assert(row.TrackId:ToString() == spec.road and row.Day == 0
            and row.PreRaceZoneConfigurationId:ToString() == (i == 1 and "ServiceParkDefault" or "NoZone")
            and w.Preset.WeatherType == spec.sky and w.Preset.bRandom == false
            and w.bDynamicWeather == false and w.TimeSpeed == 0
            and w.StartingTime.TimeSeconds == spec.minute * 60
            and math.abs(w.StartingWetness - spec.wet / 100) < 0.000001
            and math.abs(w.StartingAccumulatedSnow - spec.snow / 100) < 0.000001,
            "Calendar mismatch at stage " .. i)
    end
end

local function weekend_setup(lib, pc, settings)
    lib:SetRaceEventRallyWeekendCalendarPreset(pc, FName("WalesWeekendShort"))
    for i, spec in ipairs(weekend) do
        lib:AddDefaultedRallyWeekendSubEvent(pc, FName(spec.road), i == 1, i > 1, i-1, false)
    end
    local cal = settings.RallyWeekendCalendar
    assert(#cal.RallyWeekendSubEvents == #weekend, "ACR rejected native stage count")
    for i, spec in ipairs(weekend) do
        local row = cal.RallyWeekendSubEvents[i]
        assert(row.TrackId:ToString() == spec.road, "Unexpected native stage")
        row.Day = 0
        row.PreRaceZoneConfigurationId = FName(i == 1 and "ServiceParkDefault" or "NoZone")
        local w = row.WeatherOptions
        w.bDynamicWeather = false
        w.Preset.WeatherType = spec.sky
        w.Preset.bRandom = false
        w.TargetPreset.WeatherType = spec.sky
        w.TargetPreset.bRandom = false
        w.TimeSpeed = 0
        w.StartingTime.TimeSeconds = spec.minute * 60.0
        w.StartingWetness = spec.wet / 100
        w.StartingAccumulatedSnow = spec.snow / 100
    end
    cal.bIsCustomPreset = true
    weekend_check(settings)
    lib:SelectRallyWeekendSubEvent(pc, 0)
    assert(lib:IsRaceEventConsistent(pc), "Inconsistent native itinerary")
    lib:GetRaceEventRaceSettingsComponent(pc).AIOptions.NumOfOpponents = 1
    trace("calendar", calendar)
end

local function selection(lib, pc, settings)
    check_livery(pc:GetWorld())
    local data = lib:GetLocalPlayerParticipantDataComponent(pc, 0)
    if not valid(data) then return false end
    if weekend then
        weekend_check(settings)
        return lib:GetRallyWeekendSubEventIndex(pc) == 0 and data.CarId:ToString() == car
    end
    return lib:GetCurrentTrackId(pc):ToString() == track and data.CarId:ToString() == car
        and settings.FreePracticeRaceOptions.bFreeDrive == (mode == "freedrive")
        and (not time_choice or settings.WeatherOptions.StartingTime.TimeSeconds == start_seconds)
        and (not weather or weather_matches(settings.WeatherOptions))
        and (not snow_percent or snow_matches(settings.WeatherOptions))
        and (not wetness_percent or wetness_matches(settings.WeatherOptions))
end

local phase = previous_car and "leave" or "menu"
local follow = mode == "hotlap" and read_file(dir .. "rally-" .. id .. ".txt", 64) == id .. "\n"
local deadline
local function await_next()
    if os.time() > deadline then return true end
    -- Do no engine work until the launcher has a verified finish for this request.
    local next_file = "next-" .. id .. ".txt"
    local queued = read_file(dir .. next_file, 800)
    local ping = read_file(dir .. "ping-" .. id .. ".txt", 64)
    if not queued and not ping then return false end
    local pc = UE.GetPlayerController()
    if not valid(pc) then return false end
    local world = pc:GetWorld()
    if not valid(world) or world:GetFName():ToString() ~= level then return false end
    if not current_object("WB_ServiceParkPage_C", world, shown) then return false end
    if not cdo("/Script/Engine.Default__KismetSystemLibrary"):IsStandalone(pc) then return true end
    local lib = library()
    local settings = typed_settings(lib, pc)
    if not settings or not selection(lib, pc, settings) then return true end
    if queued then
        step = nil
        begin(next_file, car)
        return not step
    end
    if ping and #ping == 32 and ping:match("^[0-9a-f]+$") then
        local file = io.open(dir .. "pong-" .. id .. ".txt", "wb")
        if file then file:write(ping); file:close() end
    end
    return false
end
local title_used = false
local title_seen, main_seen, observation_failed = false, false, false
local last_wait = ""
local function waiting(message)
    if message ~= last_wait then
        status("waiting", message)
        last_wait = message
    end
end

local function tick()
    check_request()
    local pc = UE.GetPlayerController()
    if not valid(pc) then return false end
    local world = pc:GetWorld()
    if not valid(world) then return false end
    local map = world:GetFName():ToString():gsub("^UEDPIE_%d+_", "")
    local menu = map == "MainMenuWales"
    local lib = library()
    local standalone = cdo("/Script/Engine.Default__KismetSystemLibrary"):IsStandalone(pc)
    assert(standalone == true, "World is not standalone")
    if phase == "leave" then
        assert(not menu and current_object("WB_ServiceParkPage_C", world, shown)
            and typed_settings(lib, pc), "Left the previous service park")
        local flow = player_component("PlayerFlowComponent", world, pc)
        assert(flow, "Missing local player flow at service park")
        phase = "travel"
        status("setup", "Leaving the previous service park")
        trace("rally_exit")
        flow:ServerExecuteFlow(FName("FSM.Flow.Exit"))
        return false
    elseif phase == "travel" then
        if not menu or valid(lib:GetRaceEvent(pc)) then return false end
        phase = "menu"
        trace("rally_menu")
    end
    if phase == "menu" and not observation_failed then
        local observed, problem = pcall(observe_logo, world)
        if not observed then
            trace("logo_error", problem)
            observation_failed = true
            if masked_name then
                pcall(function() restore_logo(current_object("WB_LogoSplashScreen_C", world, shown)) end)
            end
        end
    end
    if phase == "park" then
        if menu then return false end
        if map ~= level then
            -- Travel can pass through a temporary world, but a service park on a
            -- different stage is a real mismatch.
            if current_object("WB_ServiceParkPage_C", world, shown) then
                error("Service park loaded on unexpected map " .. map)
            end
            return false
        end
        if not current_object("WB_ServiceParkPage_C", world, shown) then return false end
        local settings = typed_settings(lib, pc)
        if not settings or not selection(lib, pc, settings) then
            error("Service park visible but the requested session settings could not be confirmed")
        end
        local proof = "Service park confirmed " .. track .. " " .. car .. " " .. mode .. " " .. map
        if time_choice then proof = proof .. " " .. time_choice end
        if start_clock then proof = proof .. " " .. start_clock end
        if weather then proof = proof .. " " .. weather end
        if wetness_percent then proof = proof .. " wetness=" .. wetness_token .. "%" end
        if snow_percent then proof = proof .. " snow=" .. snow_token .. "%" end
        if livery_token then proof = proof .. " livery=" .. livery_token end
        if weekend then proof = proof .. " calendar=" .. calendar end
        status("park", proof)
        trace("park", map)
        if weekend then
            local until_time, last_index = os.time() + 3600, -1
            step = function()
                if os.time() > until_time then return true end
                local owner = UE.GetPlayerController()
                if not valid(owner) then return false end
                local scene = owner:GetWorld()
                if not valid(scene) then return false end
                local name = scene:GetFName():ToString()
                if name == "MainMenuWales" then trace("weekend_menu"); return true end
                if not name:match("^ContourLidar[0-9a-f]+$") then return false end
                if not cdo("/Script/Engine.Default__KismetSystemLibrary"):IsStandalone(owner) then return true end
                local api = library()
                local component = typed_settings(api, owner)
                if not component then return false end
                local index = api:GetRallyWeekendSubEventIndex(owner)
                if index ~= last_index then
                    weekend_check(component)
                    local current = weekend[index+1]
                    if current and current.road ~= name .. "FullForward" then return false end
                    trace("weekend_index", index .. " " .. name)
                    last_index = index
                end
                return false
            end
            return false
        end
        if follow then
            deadline = os.time() + 7200
            step = await_next
            return false
        end
        return true
    end
    if not menu then
        if phase == "menu" then waiting("Waiting for MainMenuWales"); return false end
        error("Unexpected map change before Start Session")
    end
    if phase == "menu" then
        local main = current_object("WB_MainMenu_C", world, shown)
        local title = current_object("WB_SplashScreen_C", world, shown)
        if title then
            if not title_seen then trace("title_visible"); title_seen = true end
            if not title_used and not current_object("WB_LogoSplashScreen_C", world, shown) then
                title_used = true
                check_request()
                title:HandleAnyKey()
                waiting("Entered the game's title handler; waiting for the main menu")
            end
            return false
        end
        if not main then waiting("Waiting for the active game menu"); return false end
        if not main_seen then trace("main_menu_visible"); main_seen = true end
        local cfg = player_component("PlayerRaceConfigurationComponent", world, pc)
        local flow = player_component("PlayerFlowComponent", world, pc)
        if not cfg or not flow then waiting("Waiting for local player's event services"); return false end
        assert(not valid(lib:GetRaceEvent(pc)), "An event is already active; left it intact")
        local game = cdo("/Script/acr.Default__AcrGameUtilsFunctionLibrary")
        assert(game:HasSavedRaceEvent(pc) == false, "A saved race event exists; left it intact")
        assert(lib:IsRallyInProgress(pc) == false, "A rally is in progress; left it intact")
        check_request()
        cfg:ServerSetRaceEventConfigurationId({Table=FName("DefaultRaceEventConfigurations"), Row=FName(weekend and "DefaultRally" or "DefaultFreePractice")})
        flow:ServerExecuteFlow(FName("FSM.Flow.SetupRaceEvent"))
        phase = "select"
        status("setup", weekend and "Requested native Rally Weekend" or "Requested native Free Practice")
        return false
    end

    local settings = typed_settings(lib, pc)
    if not settings then return false end
    if weekend and phase == "select" then
        weekend_setup(lib, pc, settings)
        phase = "weekend_car"
        return false
    elseif phase == "weekend_car" then
        local cfg = player_component("PlayerRaceConfigurationComponent", world, pc)
        assert(cfg, "No local car selector")
        cfg:ServerSetCar(FName(car))
        phase = "weekend_tyres"
        return false
    elseif phase == "weekend_tyres" then
        lib:AutoSetTiresAllocationForLocalPlayerParticipant(pc)
        assert(lib:HasTiresAllocatedForLocalPlayerParticipant(pc), "No native tyre allocation")
        phase = "verify"
        return false
    end
    if phase == "select" then
        local cfg = player_component("PlayerRaceConfigurationComponent", world, pc)
        if not cfg then return false end
        check_request()
        assert(lib:IsRaceEventTrackVariantEligible(pc, FName(track)) == true,
            "Free Practice did not accept the selected track variant")
        cfg:ServerSetTrack(FName(track))
        if livery_token then
            choose_livery(world)
            check_livery(world)
        end
        cfg:ServerSetCar(FName(car))
        settings.FreePracticeRaceOptions.bFreeDrive = mode == "freedrive"
        if time_choice then
            settings.WeatherOptions.StartingTime.TimeSeconds = start_seconds
            assert(settings.WeatherOptions.StartingTime.TimeSeconds == start_seconds,
                "Free Practice did not accept the selected starting time")
        end
        if weather then
            local options = settings.WeatherOptions
            options.bDynamicWeather = false
            options.Preset.bRandom = false
            options.Preset.WeatherType = weather_type
            assert(weather_matches(settings.WeatherOptions), "Free Practice did not accept the selected weather")
        end
        if wetness_percent then
            local options = settings.WeatherOptions
            if not weather and not options.Preset.bRandom then
                local minimum = min_wetness[options.Preset.WeatherType] or 0
                assert(wetness_percent >= minimum,
                    "Game weather requires at least " .. minimum .. "% wetness. Choose Clear for a dry start.")
            end
            options.StartingWetness = wetness_percent / 100
            assert(wetness_matches(settings.WeatherOptions), "Free Practice did not accept the starting road wetness")
        end
        if snow_percent then
            settings.WeatherOptions.StartingAccumulatedSnow = snow_percent / 100
            assert(snow_matches(settings.WeatherOptions), "Free Practice did not accept the starting snow cover")
        end
        phase = "verify"
        status("setup", "Waiting for the game to confirm the session settings")
        return false
    end
    if phase == "verify" then
        if not selection(lib, pc, settings) then return false end
        if not lib:IsRaceEventConsistent(pc) then
            error("The game reports inconsistent Free Practice setup")
        end
        local flow = player_component("PlayerFlowComponent", world, pc)
        assert(flow, "Missing local player flow before start")
        check_request()
        phase = "park"
        status("starting", "Selections confirmed; starting the session and waiting for service park")
        trace("start_requested", level)
        flow:ServerExecuteFlow(FName("FSM.Flow.StartRaceEvent"))
        return false
    end
    error("Unexpected launcher phase")
end

-- This scheduler is available in the UE4SS revision used for ACR Daily.
-- Stop permanently on a terminal state, including any incomplete native call.
step = function()
    local succeeded, result = pcall(tick)
    if not succeeded then
        if masked_name then
            pcall(function()
                local pc = UE.GetPlayerController()
                if valid(pc) then restore_logo(current_object("WB_LogoSplashScreen_C", pc:GetWorld(), shown)) end
            end)
        end
        trace("session_error", result)
        pcall(status, "error", "During " .. phase .. ": " .. tostring(result))
        return true
    end
    return result == true
end
end

begin("request.txt")
if step then
    LoopInGameThreadWithDelay(250, function()
        if not step then return true end
        local ok, done = pcall(step)
        if not ok or done then step = nil; return true end
        return false
    end)
end
