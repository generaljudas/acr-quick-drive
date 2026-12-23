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
local snow_cases = {
 ['snow-factory']={'default - blizzard - 100 factory',1,'blizzard snow=100% livery=factory'},
 ['blizzard-covered']={'default - blizzard - 100',1,'blizzard snow=100%'},
 ['snow-only']={'default - default - 37',0.37,'snow=37%'},
 ['bare-snow']={'default - heavysnow - 0',0,'heavysnow snow=0%'},
 ['snow-wet']={'default - clear 75 50',0.5,'clear wetness=75% snow=50%'},
 ['wrong-snow']={'default - default - 50'}, ['rejected-snow']={'default - default - 50'},
 ['snow-out-of-range']={'default - default - 101'}, ['snow-negative']={'default - default - -1'},
 ['snow-fraction']={'default - default - 0.5'}, ['snow-malformed']={'default - default - x'}
}
local snow = snow_cases[scenario]
local wet = wet_cases[scenario]
local park_change = scenario=='wrong-weather' or scenario=='random-weather' or scenario=='dynamic-weather'
local weather_ok = presets[scenario] or scenario=='rain-evening'
local weather_case = weather_ok or park_change or scenario=='unknown-weather' or scenario=='bad-clock'
                     or scenario=='missing-minute' or scenario=='rejected-weather'
local level = (weather_case or wet or snow) and 'ContourLidar123456789abc' or 'GreeceS3Elatia'
local weather = presets[scenario] and scenario or 'heavyrain'
if snow then
 v[root..'request.txt']=('ACRQ8 %s %d 26756580 %s ZeliForward Car306 %s %s\n'):format(rid,expires,m,level,snow[1])
elseif wet then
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
local livery = ({factory='factory',custom='user-426c7565205465616d',['bad-livery']='user-f',
    ['missing-livery']='user-7878',['wrong-livery']='factory'})[scenario]
if scenario=='snow-factory' then livery='factory'
elseif livery then
 v[root..'request.txt']=('ACRQ7 %s %d 26756580 %s ZeliForward Car306 %s default - default - %s\n'):format(rid,expires,m,level,livery)
end
local native = scenario:match('^weekend') ~= nil
local native_index, native_rows = 0, {}
local second = 'ContourLidarabcdef123456FullForward'
if native then
    level='ContourLidar123456789abc'
    local first=level..'FullForward'
    local calendar=first..':485:clear:0:0,'..second..':945:lightrain:50:0'
    v[root..'request.txt']=('ACRQ9 %s %d 26756580 weekend %s Car306 %s morning %s\n'):format(rid,expires,first,level,calendar)
end
local chain = scenario:match("^chain") ~= nil
if chain then v[root..'rally-'..rid..'.txt']=rid..'\n' end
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
local function param(x) return {get=function() return x end} end
local game=obj('instance')
local selected={}
function selected:Add(key,value) assert(key:ToString()=='Car306'); self.value=value end
function selected:Contains(key) return key:ToString()=='Car306' and self.value~=nil end
function selected:Find(key) return param(self.value) end
game.PlayerProfile=obj('profile')
game.PlayerProfile.PlayerData={CarsLivery=selected}
world.OwningGameInstance=game
local registry=obj('registry')
function registry:GetOuter() return game end
local factory,user=obj('factory'),obj('user')
function user:IsA(cls) return cls=='/Script/acr.UserAcrLivery' end
user.DisplayName=name('Blue Team')
local skins={ForEach=function(_,fn)
 fn(param(name('Car306')),param(factory))
 fn(param(name('internal_id_7')),param(user))
end}
registry.CarLiveriesMap={Contains=function(_,key) return key:ToString()=='Car306' end,
    Find=function() return param({Liveries=skins}) end}
local pc=obj('pc'); local cfg=obj('cfg');local flow=obj('flow');local title=obj('title');local settings=obj('settings')
local options={StartingTime={TimeSeconds=34200},Preset={WeatherType=1,bRandom=true,RandomUniform=0.4},
               bDynamicWeather=true,StartingWetness=0.35,StartingAccumulatedSnow=0.1,StartingGripLevel=2,TimeSpeed=1}
settings.WeatherOptions=options
if scenario=='dry-game-rain' then options.Preset.WeatherType=6; options.Preset.bRandom=false end
if scenario=='rejected-wetness' then
 options.StartingWetness=nil
 setmetatable(options,{__newindex=function() end, __index={StartingWetness=0.35}})
end
if scenario=='rejected-snow' then
 options.StartingAccumulatedSnow=nil
 setmetatable(options,{__newindex=function() end, __index={StartingAccumulatedSnow=0.1}})
end
if scenario=='rejected-weather' then
 options.Preset.WeatherType=nil
 setmetatable(options.Preset,{__newindex=function() end})
end
settings.FreePracticeRaceOptions={bFreeDrive=false};settings.bTimeUploadAllowed=scenario=='upload'
function settings:IsA(cls)return cls=='/Script/acr.RaceEventRaceSettingsFreePracticeComponent' end
function cfg:GetOwner()return pc end;function flow:GetOwner()return pc end
local nset,nstart,ntitle=0,0,0
function title:HandleAnyKey()testtitle=false; ntitle=ntitle+1 end
function cfg:ServerSetRaceEventConfigurationId(t) cfgid=t.Row:ToString();assert(cfgid==(native and 'DefaultRally' or 'DefaultFreePractice'));nset=nset+1 end
function cfg:ServerSetTrack(t)stage=t:ToString() end
function cfg:ServerSetCar(x)savedcar=x:ToString() end
function flow:ServerExecuteFlow(x)
 if x:ToString()=='FSM.Flow.Exit' then
    assert(park and chain)
    packed=false;park=false;return
 end
 if x:ToString()=='FSM.Flow.SetupRaceEvent' then packed=true; return end
 assert(x:ToString()=='FSM.Flow.StartRaceEvent')
 nstart=nstart+1;park=true
 if scenario=='wrong-livery' then selected.value=name('other') end
 if scenario=='wrong-snow' then options.StartingAccumulatedSnow=0 end
 if scenario=='wrong-time' then options.StartingTime.TimeSeconds=34200 end
 if scenario=='wrong-weather' then options.Preset.WeatherType=0 end
 if scenario=='random-weather' then options.Preset.bRandom=true end
 if scenario=='dynamic-weather' then options.bDynamicWeather=true end
 if scenario=='wrong-wetness' then options.StartingWetness=0 end
 if scenario=='rain-minimum' then options.StartingWetness=0.20000000298023224 end
end
function FindAllOf(c)
 if c=='LiveryCustomizationSubsystem' then return {registry} end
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
IsRaceEventTrackVariantEligible=function(self,ctx,variant)return variant:ToString()=='ZeliForward' end}
if native then
 settings.bTimeUploadAllowed=scenario=='weekend-upload'
 settings.RallyWeekendCalendar={RallyWeekendSubEvents=native_rows}
 settings.AIOptions={}
 function lib:GetRaceEventRaceSettingsRallyWeekendComponent() return settings end
 function lib:SetRaceEventRallyWeekendCalendarPreset(ctx,preset) assert(preset:ToString()=='WalesWeekendShort') end
 function lib:AddDefaultedRallyWeekendSubEvent(ctx,road,first,no_service,index)
   assert(first==(index==0) and no_service==(index==1))
   native_rows[index+1]={TrackId=road,WeatherOptions={Preset={},TargetPreset={},StartingTime={}}}
 end
 function lib:SelectRallyWeekendSubEvent(ctx,index)
   assert(index==0)
   if scenario=='weekend-mismatch' then native_rows[2].WeatherOptions.StartingWetness=0 end
 end
 function lib:AutoSetTiresAllocationForLocalPlayerParticipant() end
 function lib:HasTiresAllocatedForLocalPlayerParticipant() return scenario~='weekend-tyres' end
 function lib:GetRallyWeekendSubEventIndex() return native_index end
end
function StaticFindObject(path)
 if path:find('KismetSystemLibrary') then return {IsValid=function()return true end,IsStandalone=function()return scenario~='online' end} end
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
 if native then
    if scenario~='weekend' then
        assert(nstart==0 and status:find(' error ',1,true),status)
        return
    end
    assert(nstart==1 and status:find(' park ',1,true) and status:find('calendar=',1,true),status)
    assert(native_rows[2].WeatherOptions.Preset.WeatherType==5 and native_rows[2].WeatherOptions.StartingTime.TimeSeconds==56700)
    assert(native_rows[1].PreRaceZoneConfigurationId:ToString()=='ServiceParkDefault')
    assert(native_rows[2].PreRaceZoneConfigurationId:ToString()=='NoZone')
    native_index=1;level='ContourLidarabcdef123456'
    assert(not callback() and nstart==1 and nset==1)
    return
 end
 if chain then
    assert(nstart==1 and status:find(' park ',1,true),status)
    clock=1400 -- the Steam request has expired
    v[root..'ping-'..rid..'.txt']=('c'):rep(32)
    assert(not callback())
    assert(v[root..'pong-'..rid..'.txt']==('c'):rep(32))
    local id=('b'):rep(32)
    v[root..'next-'..rid..'.txt']='ACRQ8 '..id..' 1500 26756580 hotlap ZeliForward Car306 '..level..' morning 485 clear 0 0\n'
    if scenario=='chain-changed' then savedcar='Wrong' end
    if scenario=='chain-upload' then settings.bTimeUploadAllowed=true end
    for i=1,10 do if callback() then break end end
    if scenario~='chain' then assert(nstart==1 and nset==1 and park);return end
    assert(nstart==2 and nset==2 and park,v[root..'status.txt'])
    assert(v[root..'status.txt']:find(id..' park ',1,true))
    assert(v[root..'status.txt']:find('morning 08:05 clear wetness=0% snow=0%',1,true))
    return
 end
 assert(status,'missing status');local good=scenario=='timed' or scenario=='freedrive' or scenario=='title' or scenario=='night' or minute and scenario~='invalid_minute'
 if not snow then assert(options.StartingAccumulatedSnow==0.1) end
 assert(options.StartingGripLevel==2 and options.TimeSpeed==1 and options.Preset.RandomUniform==0.4)
 if not wet then assert(options.StartingWetness==(scenario=='snow-wet' and 0.75 or 0.35)) end
 if not weather_case and (not wet or scenario=='wet-only') and (not snow or snow[1]:find('default - default',1,true)) then assert(options.Preset.WeatherType==1 and options.Preset.bRandom and options.bDynamicWeather) end
 if scenario=='custom' or scenario=='factory' or scenario=='snow-factory' then
    assert(selected.value:ToString()==(livery=='factory' and 'Car306' or 'internal_id_7'))
    assert(status:find(' livery='..livery,1,true),status)
    good=true
 elseif scenario~='wrong-livery' then assert(selected.value==nil) end
 if good or weather_ok or (wet and wet[2]) or (snow and snow[2]) then
    if snow then
        assert(math.abs(options.StartingAccumulatedSnow-snow[2])<0.000001)
        assert(status:find(level..' '..snow[3]..'\n',1,true),status)
        local preset = snow[1]:match('default %- (%a+)')
        if preset~='default' then assert(options.Preset.WeatherType==presets[preset]) end
    end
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
    local late = scenario=='wrong-livery' or scenario=='wrong-snow' or park_change or scenario=='wrong-world' or scenario=='wrong-car' or scenario=='wrong-time' or scenario=='wrong-wetness'
    assert(nstart==(late and 1 or 0))
    if snow and not late and scenario~='rejected-snow' then assert(nset==0) end
    if wet and not late and scenario~='rejected-wetness' and scenario~='dry-game-rain' then assert(nset==0) end
    if scenario=='forged-mode' or scenario=='online' or scenario=='unknown-weather' or scenario=='bad-clock' or scenario=='missing-minute' then assert(nset==0) end
 end
end
