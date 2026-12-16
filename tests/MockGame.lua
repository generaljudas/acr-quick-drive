local root = 'D:\\bridge\\'
local rid = ('a'):rep(32)
local cfgid,stage,savedcar,packed = 'None', '', '', false
local park,testtitle = false,scenario=='title'

local clock=1000
local v = {}
local m = scenario=='freedrive' and 'freedrive' or (scenario=='forged-mode' and 'multiplayer' or 'hotlap')
local expires = scenario=='expired' and 950 or 1260
if scenario~='idle' then v[root..'request.txt']=('ACRQ1 %s %d 26756580 %s ZeliForward Car306 GreeceS3Elatia\n'):format(rid,expires,m) end
if scenario=='night' or scenario=='wrong-time' or scenario=='unknown-time' then
 v[root..'request.txt']=('ACRQ2 %s %d 26756580 %s ZeliForward Car306 GreeceS3Elatia %s\n'):format(
    rid,expires,m,scenario=='unknown-time' and 'invalid' or 'night')
end
local minute_cases = {morning=485, noon=720, evening=945, explicit_night=1380, invalid_minute=1440}
local minute = minute_cases[scenario]
local requested = (scenario=='explicit_night' or scenario=='invalid_minute') and 'night' or scenario
if minute then
 v[root..'request.txt']=('ACRQ3 %s %d 26756580 %s ZeliForward Car306 GreeceS3Elatia %s %d\n'):format(rid,expires,m,requested,minute)
end
local presets = {clear=0,lightclouds=1,heavyclouds=2,lightfog=3,heavyfog=4,lightrain=5,heavyrain=6,
                 storm=7,lightsnow=8,heavysnow=9,blizzard=10}
local wet_cases = {
 ['clear-wet']={'noon 720 clear 100',1,'noon 12:00 clear wetness=100%'},
 ['clear-dry']={'default - clear 0',0,'clear wetness=0%'},
 ['wet-only']={'default - default 37',0.37,'wetness=37%'},
 ['rain-minimum']={'default - lightrain 20',0.2,'lightrain wetness=20%'},
 ['storm-minimum']={'default - storm 25',0.25,'storm wetness=25%'},
 ['wrong-wetness']={'default - clear 100'}, ['rejected-wetness']={'default - clear 100'},
 ['wetness-too-high']={'default - clear 101'}, ['negative-wetness']={'default - clear -1'},
 ['fractional-wetness']={'default - clear 0.5'}, ['dry-storm']={'default - storm 24'},
 ['dry-game-rain']={'default - default 0'}, ['wetness-unknown-weather']={'default - ash 100'}
}
local wet = wet_cases[scenario]
local park_change = scenario=='wrong-weather' or scenario=='random-weather' or scenario=='dynamic-weather'
local weather_ok = presets[scenario] or scenario=='rain-evening'
local weather_case = weather_ok or park_change or scenario=='unknown-weather' or scenario=='bad-clock'
                     or scenario=='missing-minute' or scenario=='rejected-weather'
local level = (weather_case or wet) and 'ContourLidar123456789abc' or 'GreeceS3Elatia'
local weather = presets[scenario] and scenario or 'heavyrain'
if wet then
 if scenario=='wet-only' then m='freedrive' end
 v[root..'request.txt']=('ACRQ5 %s %d 26756580 %s ZeliForward Car306 %s %s\n'):format(rid,expires,m,level,wet[1])
elseif weather_case then
 local time = 'default -'
 if scenario=='rain-evening' then time='evening 945'; m='freedrive' end
 if scenario=='unknown-weather' then weather='ash' end
 if scenario=='bad-clock' then time='default 720' end
 if scenario=='missing-minute' then time='morning -' end
 v[root..'request.txt']=('ACRQ4 %s %d 26756580 %s ZeliForward Car306 %s %s %s\n'):format(rid,expires,m,level,time,weather)
end
local attack = scenario:match('^attack') ~= nil
local track, car = 'ZeliForward', 'Car306'
if attack then
 m,track,car = 'timeattack','WelesS4HafrenSouthFullForward','SubaruImprezaS3'
 level = 'WalesS4HafrenSouth'
 if scenario=='attack-custom' then track='CustomFullForward' end
 if scenario=='attack-world' then level='ContourLidar123456789abc' end
 if scenario=='attack-car' then car='CustomCar' end
 if scenario=='attack-wrong-mode' then m='hotlap' end
 if scenario=='attack-sweden' then track='SwedenS3FredriksbergCu1Reverse';level='SwedenS3Fredriksberg' end
 local version = scenario=='attack-legacy' and 'ACRQ1' or 'ACRQ6'
 local extra = scenario=='attack-conditions' and ' default - clear 0' or ''
 v[root..'request.txt']=('%s %s %d 26756580 %s %s %s %s%s\n'):format(version,rid,expires,m,track,car,level,extra)
end
v['D:/mod/bridge-path.txt']='D:\\bridge'
io={open=function(path,mode)
 if mode=='rb' and not v[path] then return nil end
 local obj={}
 function obj:read(n) return v[path] end
 function obj:write(...) v[path]=table.concat({...});return true end
 function obj:close() return true end
 return obj
end}
os={time=function() return clock end, remove=function(path) v[path]=nil;return true end,
rename=function(a,b) if not v[a] or v[b] then return nil end v[b]=v[a];v[a]=nil;return true end}
local function name(n)return {ToString=function()return n end} end
FName=name
local world={IsValid=function()return true end}
function world:GetFName()return name(park and (scenario=='wrong-world' and 'Other' or level) or 'MainMenuWales') end
function world:GetFullName()return self:GetFName():ToString() end
local function obj(n)
 return {IsValid=function()return true end,GetFullName=function()return n end,GetWorld=function()return world end, IsVisible=function()return true end,IsA=function(self,cls)return cls=='/Script/UMG.UserWidget' end, IsInViewport=function()return true end}
end
local pc=obj('pc'); local cfg=obj('cfg');local flow=obj('flow');local title=obj('title');local settings=obj('settings')
local options={StartingTime={TimeSeconds=34200},Preset={WeatherType=1,bRandom=true,RandomUniform=0.4},
               bDynamicWeather=true,StartingWetness=0.35,StartingAccumulatedSnow=0.1,StartingGripLevel=2,TimeSpeed=1}
settings.WeatherOptions=options
if scenario=='dry-game-rain' then options.Preset.WeatherType=6; options.Preset.bRandom=false end
if scenario=='rejected-wetness' then
 options.StartingWetness=nil
 setmetatable(options,{__newindex=function() end, __index={StartingWetness=0.35}})
end
if scenario=='rejected-weather' then
 options.Preset.WeatherType=nil
 setmetatable(options.Preset,{__newindex=function() end})
end
settings.FreePracticeRaceOptions={bFreeDrive=false};settings.bTimeUploadAllowed=scenario=='upload'
if attack then
 settings.FreePracticeRaceOptions=nil
 settings.bTimeUploadAllowed=scenario~='attack-no-upload'
end
function settings:IsA(cls)
 local kind=attack and scenario~='attack-settings' and 'TimeAttack' or 'FreePractice'
 return cls=='/Script/acr.RaceEventRaceSettings'..kind..'Component'
end
function cfg:GetOwner()return pc end;function flow:GetOwner()return pc end
local nset,nstart,ntitle=0,0,0
function title:HandleAnyKey()testtitle=false; ntitle=ntitle+1 end
function cfg:ServerSetRaceEventConfigurationId(t) cfgid=t.Row:ToString();assert(cfgid==(attack and 'DefaultTimeAttack' or 'DefaultFreePractice'));nset=nset+1 end
function cfg:ServerSetTrack(t)stage=t:ToString() end
function cfg:ServerSetCar(x)savedcar=x:ToString() end
function flow:ServerExecuteFlow(x)
 if x:ToString()=='FSM.Flow.SetupRaceEvent' then packed=true; return end
 assert(x:ToString()=='FSM.Flow.StartRaceEvent')
 nstart=nstart+1;park=true
 if scenario=='attack-park-upload' then settings.bTimeUploadAllowed=false end
 if scenario=='attack-park-config' then cfgid='DefaultFreePractice' end
 if scenario=='wrong-time' then options.StartingTime.TimeSeconds=34200 end
 if scenario=='wrong-weather' then options.Preset.WeatherType=0 end
 if scenario=='random-weather' then options.Preset.bRandom=true end
 if scenario=='dynamic-weather' then options.bDynamicWeather=true end
 if scenario=='wrong-wetness' then options.StartingWetness=0 end
 if scenario=='rain-minimum' then options.StartingWetness=0.20000000298023224 end
end
function FindAllOf(c)
 if c=='WB_MainMenu_C' and not park and not testtitle then return {obj('main')} end
 if c=='WB_SplashScreen_C' and testtitle then return {title} end
 if c=='WB_ServiceParkPage_C' and park then return {obj('park')} end
 if c=='PlayerFlowComponent' then return {flow} end
 if c=='PlayerRaceConfigurationComponent' then return {cfg} end
 return {}
end
local lib={IsValid=function()return true end,IsRallyInProgress=function()return false end,
GetRaceEvent=function() if packed or scenario=='busy' then return obj('event') end end,
GetRaceEventConfigurationId=function()return name(cfgid)end,
GetRaceEventRaceSettingsComponent=function()return settings end,
GetCurrentTrackId=function()return name(stage)end,
GetLocalPlayerParticipantDataComponent=function(self,ctx,index) assert(index==0);local d=obj('data');d.CarId=name((park and scenario=='wrong-car') and 'wrong' or savedcar);return d end,
IsRaceEventConsistent=function()return true end,
IsRaceEventTrackVariantEligible=function(self,ctx,variant)return variant:ToString()==track and scenario~='attack-ineligible' end}
function StaticFindObject(path)
 if path:find('KismetSystemLibrary') then return {IsValid=function()return true end,IsStandalone=function()return scenario~='online' and scenario~='attack-network' end} end
 if path:find('AcrGameUtilsFunctionLibrary') then return {IsValid=function()return true end,HasSavedRaceEvent=function()return scenario=='saved' end} end
 assert(path:find('RaceEventUtilsFunctionLibrary')); return lib
end
function require(s)assert(s=='UEHelpers');return {GetPlayerController=function()return pc end}end
local callback
function LoopInGameThreadWithDelay(_,f) callback=f end
function finish_test()
 if scenario=='idle' then assert(not callback and nset==0);return end
 if scenario=='cancel' then v[root..'cancel-'..rid..'.txt']='' end
 if callback then for i=1,8 do if i==3 and scenario=='late-upload' then settings.bTimeUploadAllowed=true end; if callback() then break end end end
 local status=v[root..'status.txt']
 assert(status,'missing status');local good=scenario=='timed' or scenario=='freedrive' or scenario=='title' or scenario=='night' or minute and scenario~='invalid_minute'
 assert(options.StartingAccumulatedSnow==0.1 and options.StartingGripLevel==2 and options.TimeSpeed==1 and options.Preset.RandomUniform==0.4)
 if not wet then assert(options.StartingWetness==0.35) end
 if not weather_case and (not wet or scenario=='wet-only') then assert(options.Preset.WeatherType==1 and options.Preset.bRandom and options.bDynamicWeather) end
 if attack then
    assert(options.StartingTime.TimeSeconds==34200 and settings.FreePracticeRaceOptions==nil)
    if scenario=='attack' or scenario=='attack-sweden' then
        assert(status:find(' park Service park confirmed '..track..' '..car..' timeattack '..level,1,true),status)
        assert(nset==1 and nstart==1)
    else
        assert(status:find(' error ',1,true),status)
        assert(nstart==(scenario:match('^attack%-park') and 1 or 0))
        if scenario~='attack-settings' and scenario~='attack-no-upload' and scenario~='attack-ineligible'
           and not scenario:match('^attack%-park') then assert(nset==0) end
    end
    return
 end
 if good or weather_ok or (wet and wet[2]) then
    assert(options.StartingTime.TimeSeconds==(minute and minute*60 or scenario=='night' and 82800 or scenario=='rain-evening' and 56700 or scenario=='clear-wet' and 43200 or 34200))
    if wet then
        assert(math.abs(options.StartingWetness-wet[2])<0.000001)
        assert(status:find(level..' '..wet[3]..'\n',1,true),status)
        if scenario~='wet-only' then
            local preset=wet[1]:match(' (%a+) %d+$')
            assert(options.Preset.WeatherType==presets[preset] and not options.Preset.bRandom and not options.bDynamicWeather)
        end
    end
    if weather_ok then
        assert(options.Preset.WeatherType==presets[weather] and not options.Preset.bRandom and not options.bDynamicWeather)
        local suffix = scenario=='rain-evening' and ' evening 15:45 ' or ' '
        assert(status:find(level..suffix..weather..'\n',1,true),status)
    end
    if minute then
        local clock = ('%02d:%02d'):format(math.floor(minute/60),minute%60)
        assert(status:find(' GreeceS3Elatia '..requested..' '..clock..'\n',1,true),status)
    end
    if scenario=='night' then assert(status:match(' GreeceS3Elatia night\n$')) end
    assert(status:find(' park Service park confirmed ZeliForward Car306 '..m..' '..level,1,true),status);assert(nstart==1 and nset==1); assert(ntitle==(scenario=='title' and 1 or 0))
 else
    assert(status:find(' error ',1,true),status)
    local late = park_change or scenario=='wrong-world' or scenario=='wrong-car' or scenario=='wrong-time' or scenario=='wrong-wetness'
    assert(nstart==(late and 1 or 0))
    if wet and not late and scenario~='rejected-wetness' and scenario~='dry-game-rain' then assert(nset==0) end
    if scenario=='forged-mode' or scenario=='online' or scenario=='unknown-weather' or scenario=='bad-clock' or scenario=='missing-minute' then assert(nset==0) end
 end
end
