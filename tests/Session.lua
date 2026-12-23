-- Run with Lua 5.3+ from the root of the Quick Drive source directory.
local function read(path)
    local f = assert(io.open(path, "rb"))
    local data = f:read("*a")
    f:close()
    return data
end

local adapter = adapter_source or read("mod/CreatorRallySession/Scripts/main.lua")
local fixture = fixture_source or read("tests/MockGame.lua")
local cases = {"weekend","weekend-upload","weekend-mismatch","weekend-tyres","chain","chain-changed","chain-upload","factory", "custom", "bad-livery", "missing-livery", "wrong-livery", "timed", "freedrive", "title", "busy", "saved", "online", "forged-mode",
               "wrong-world", "wrong-car", "cancel", "upload", "late-upload", "expired", "idle", "night", "wrong-time", "unknown-time",
               "morning", "noon", "evening", "explicit_night", "invalid_minute",
               "clear", "lightclouds", "heavyclouds", "lightfog", "heavyfog", "lightrain", "heavyrain", "storm",
               "lightsnow", "heavysnow", "blizzard", "rain-evening", "unknown-weather", "bad-clock", "missing-minute",
               "wrong-weather", "random-weather", "dynamic-weather", "rejected-weather",
               "clear-wet", "clear-dry", "wet-only", "rain-minimum", "storm-minimum", "wrong-wetness",
               "rejected-wetness", "wetness-too-high", "negative-wetness", "fractional-wetness", "dry-storm",
               "dry-game-rain", "wetness-unknown-weather",
               "blizzard-covered", "snow-only", "bare-snow", "snow-wet", "wrong-snow", "rejected-snow",
               "snow-out-of-range", "snow-negative", "snow-fraction", "snow-malformed", "snow-factory"}
for _, scenario in ipairs(cases) do
    local env = setmetatable({scenario = scenario}, {__index = _G})
    assert(load(fixture, "@mock-game", "t", env))()
    assert(load(adapter, "@D:/mod/main.lua", "t", env))()
    local ok, reason = pcall(env.finish_test)
    assert(ok, scenario .. ": " .. tostring(reason))
end
print(#cases .. " offline session scenarios passed")
