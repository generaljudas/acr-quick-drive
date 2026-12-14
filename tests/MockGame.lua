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
function world:GetFName()return name(park and (scenario=='wrong-world' and 'Other' or 'GreeceS3Elatia') or 'MainMenuWales') end
function world:GetFullName()return self:GetFName():ToString() end
local function obj(n)
 return {IsValid=function()return true end,GetFullName=function()return n end,GetWorld=function()return world end, IsVisible=function()return true end,IsA=function(self,cls)return cls=='/Script/UMG.UserWidget' end, IsInViewport=function()return true end}
end
local pc=obj('pc'); local cfg=obj('cfg');local flow=obj('flow');local title=obj('title');local settings=obj('settings')
settings.WeatherOptions={StartingTime={TimeSeconds=34200}}
settings.FreePracticeRaceOptions={bFreeDrive=false};settings.bTimeUploadAllowed=scenario=='upload'
function settings:IsA(cls)return cls=='/Script/acr.RaceEventRaceSettingsFreePracticeComponent' end
function cfg:GetOwner()return pc end;function flow:GetOwner()return pc end
local nset,nstart,ntitle=0,0,0
function title:HandleAnyKey()testtitle=false; ntitle=ntitle+1 end
function cfg:ServerSetRaceEventConfigurationId(t) cfgid=t.Row:ToString();assert(cfgid=='DefaultFreePractice');nset=nset+1 end
function cfg:ServerSetTrack(t)stage=t:ToString() end
function cfg:ServerSetCar(x)savedcar=x:ToString() end
function flow:ServerExecuteFlow(x)
 if x:ToString()=='FSM.Flow.SetupRaceEvent' then packed=true else assert(x:ToString()=='FSM.Flow.StartRaceEvent');nstart=nstart+1;park=true; if scenario=='wrong-time' then settings.WeatherOptions.StartingTime.TimeSeconds=34200 end end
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
IsRaceEventTrackVariantEligible=function(self,ctx,variant)return variant:ToString()=='ZeliForward' end}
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
 assert(status,'missing status');local good=scenario=='timed' or scenario=='freedrive' or scenario=='title' or scenario=='night' or minute and scenario~='invalid_minute'
 if good then
    assert(settings.WeatherOptions.StartingTime.TimeSeconds==(minute and minute*60 or scenario=='night' and 82800 or 34200))
    if minute then
        local clock = ('%02d:%02d'):format(math.floor(minute/60),minute%60)
        assert(status:find(' GreeceS3Elatia '..requested..' '..clock..'\n',1,true),status)
    end
    if scenario=='night' then assert(status:match(' GreeceS3Elatia night\n$')) end
    assert(status:find(' park Service park confirmed ZeliForward Car306 '..m..' GreeceS3Elatia',1,true),status);assert(nstart==1 and nset==1); assert(ntitle==(scenario=='title' and 1 or 0))
 else assert(status:find(' error ',1,true),status);if scenario~='wrong-world' and scenario~='wrong-car' and scenario~='wrong-time' then assert(nstart==0) end; if scenario=='forged-mode' or scenario=='online' then assert(nset==0) end end
end
