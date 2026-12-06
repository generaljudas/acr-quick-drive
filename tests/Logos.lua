-- Run with Lua 5.3+ from the project root. Game state and all file writes are simulated.
local source = adapter_source
if not source then
    local file = assert(io.open("mod/CreatorRallySession/Scripts/main.lua", "r"))
    source = file:read("*a")
    file:close()
end

local function test(scenario)
    local id, dir = ("a"):rep(32), "D:\\bridge\\"
    local now = 1000
    local files = {
        ["D:/mod/bridge-path.txt"] = "D:\\bridge",
        [dir .. "request.txt"] = ("ACRQ1 %s 1200 26756580 hotlap MyTrack MyCar MyLevel\n"):format(id)
    }
    local marker = dir .. "skip-logos-" .. id .. ".txt"
    if scenario ~= "baseline" then files[marker] = id .. "\n" end
    if scenario == "wrong_marker" then files[marker] = ("b"):rep(32) .. "\n" end
    if scenario == "ordinary" then files[dir .. "request.txt"] = nil end
    local env = setmetatable({}, {__index = _G})
    env.io = {open = function(path, mode)
        if mode == "rb" and not files[path] then return end
        if mode == "wb" then files[path] = "" end
        return {
            read = function() return files[path] end,
            write = function(_, ...)
                files[path] = (files[path] or "") .. table.concat({...})
                return true
            end,
            close = function() return true end
        }
    end}
    env.os = {
        clock = function() return now - 1000 end,
        time = function() return now end,
        remove = function(path) files[path] = nil end,
        rename = function(a,b)
            if not files[a] or files[b] then return nil end
            files[a], files[b] = nil, files[a]
            return true
        end
    }
    local valid = function() return true end
    local map = {ToString = function() return "MainMenuWales" end}
    local world = {IsValid = valid, GetFullName = map.ToString, GetFName = function() return map end}
    local pc = {IsValid = valid, GetWorld = function() return world end}
    env.require = function() return {GetPlayerController = function() return pc end} end
    env.StaticFindObject = function() return {IsValid = valid, IsStandalone = valid} end
    local active, playing, speed_calls, opacity = true, false, 0, 0.85
    local anim = {IsValid = valid, GetStartTime = function() return 0 end, GetEndTime = function() return 14 end}
    local logo = {
        IsValid = valid, GetFullName = function() return "Logo instance" end,
        IsVisible = valid, IsA = valid, IsInViewport = valid, GetWorld = pc.GetWorld,
        IsAnimationPlaying = function(_, target) assert(target == anim); return playing end,
        GetAnimationCurrentTime = function() return 0.2 end,
        GetRenderOpacity = function() return opacity end,
        SetRenderOpacity = function(_, value) opacity = value end,
        SetPlaybackSpeed = function(_, target, rate)
            assert(target == anim and playing and rate == 64)
            speed_calls = speed_calls + 1
            if scenario == "unavailable" then error("unavailable") end
        end
    }
    if scenario ~= "no_animation" then logo.LogoAnimation = anim end
    env.FindAllOf = function(class)
        if active and class == "WB_LogoSplashScreen_C" then return {logo} end
        return {}
    end
    local tick
    env.LoopInGameThreadWithDelay = function(_, callback) tick = callback end
    assert(load(source, "@D:/mod/main.lua", "t", env))()
    if scenario == "ordinary" then assert(not tick); return end
    assert(not tick() and speed_calls == 0 and opacity == 0.85)
    playing = true
    assert(not tick())
    local opted = scenario ~= "baseline" and scenario ~= "wrong_marker" and scenario ~= "no_animation"
    assert(speed_calls == (opted and 1 or 0))
    assert(opacity == (opted and scenario ~= "unavailable" and 0 or 0.85))
    assert(not tick() and speed_calls == (opted and 1 or 0))
    if scenario == "cancel" then
        files[dir .. "cancel-" .. id .. ".txt"] = "cancel"
        assert(tick() and opacity == 0.85)
    elseif scenario == "stalled" then
        now = now + 4
        assert(not tick() and opacity == 0.85)
    else
        active = false
        assert(not tick())
    end
    local trace = assert(files[dir .. "intro-" .. id .. ".tsv"])
    assert(trace:find("logo_visible", 1, true))
    if opted and scenario ~= "unavailable" then assert(trace:find("speed_applied", 1, true)) end
    if scenario == "unavailable" then assert(trace:find("logo_error", 1, true)) end
end

for _, case in ipairs({"fast", "baseline", "wrong_marker", "no_animation", "unavailable", "stalled", "cancel", "ordinary"}) do
    test(case)
end
print("8 logo launch scenarios passed")
