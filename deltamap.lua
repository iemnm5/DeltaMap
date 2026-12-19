local N=120
local mapHoldMs=5000
local speedSteps,fullBarKmh=600,20
local prevSpeed
local history,points={},{}
local active,selected,best,origin,record,key
local prevCount,prevP,prevTime,reset,session
local span,openRoad,lastResult,completed=1,false,nil,nil
local outLapPending=false
local prevLapInvalid=false
local validityResetMs=250
local expanded=false
local historyOffset,previousCount,wheelRemainder=0,0,0
local thumbGrab
local checkIn=0
local status='wait'
local xmin,xmax,zmin,zmax
local trafficTime,excursions=0,{}
local trafficPref=ac.storage({visible=false,mono=false,mode=''},'deltaMapTraffic')
if trafficPref.mode=='' then trafficPref.mode=trafficPref.visible and 'on' or 'off' end
local autoTraffic=false
local nextTrafficCheck,clearSince,trafficSession,gridHandled=0,nil,nil,false

local function resetTraffic()
  autoTraffic,nextTrafficCheck,clearSince,trafficSession,gridHandled=false,0,nil,nil,false
end

local function updateTraffic(sim,c)
  if trafficPref.mode~='auto' or not sim.isOnlineRace or sim.isReplayActive then
    autoTraffic,nextTrafficCheck,clearSince=false,0,nil
    return
  end
  local current=ac.getSession(sim.currentSessionIndex)
  local kind=current and current.type
  if kind~=trafficSession then
    resetTraffic()
    trafficSession=kind
  end
  local onTrack=c.isActive and not c.isInPit and not c.isInPitlane
  if kind==ac.SessionType.Race then
    if onTrack then
      autoTraffic=true
      if not gridHandled and not sim.isInMainMenu then
        gridHandled=true
        if sim.isSessionStarted==false then
          selected=nil
          if active then active.holdMap=false end
        end
      end
    end
    return
  end
  if kind==ac.SessionType.Qualify then
    autoTraffic=autoTraffic or onTrack
    return
  end
  if kind~=ac.SessionType.Practice or not onTrack then
    autoTraffic,nextTrafficCheck,clearSince=false,0,nil
    return
  end
  if trafficTime<nextTrafficCheck then return end
  nextTrafficCheck=trafficTime+0.2
  local threshold=autoTraffic and 150 or 100
  local length=sim.trackLengthM
  if length and length>0 and c.splinePosition>=0 and c.splinePosition<=1 then
    for i=1,sim.carsCount-1 do
      local car=ac.getCar(i)
      if car and car.isActive and car.isConnected and not car.isInPit and not car.isInPitlane
          and car.splinePosition>=0 and car.splinePosition<=1 then
        local d=math.abs(car.splinePosition-c.splinePosition)
        if math.min(d,1-d)*length<=threshold then
          autoTraffic,clearSince=true,nil
          return
        end
      end
    end
  end
  if autoTraffic then
    clearSince=clearSince or trafficTime
    if trafficTime-clearSince>=5 then autoTraffic,clearSince=false,nil end
  end
end

local function timeText(ms)
  return string.format('%d:%06.3f',math.floor(ms/60000),(ms%60000)/1000)
end

local function setGrid(fraction)
  local meters=ac.getSim().trackLengthM or 0
  N=meters>0 and math.max(120,math.min(1000,math.floor(meters*fraction/40+0.5))) or 120
  speedSteps=N*5
end

local function resample(data,n,target)
  if n==target then return data end
  local out={[0]=data[0],[target]=data[n]}
  for i=1,target-1 do
    local x=i*n/target
    local k=math.floor(x)
    out[i]=data[k]+(data[k+1]-data[k])*(x-k)
  end
  return out
end

local function readBest()
  local fields={}
  for token in record:get():gmatch('[^,]+') do
    local v=tonumber(token)
    if not v or v~=v or math.abs(v)==math.huge then return end
    fields[#fields+1]=v
  end
  -- Legacy time-only records have 121 fields. Other records contain
  -- origin, n timestamps, 5n+1 speeds and optionally the timed fraction.
  local length=1
  if #fields%6==3 then length=table.remove(fields) end
  local n=#fields==121 and 120 or (#fields-2)/6
  if n<120 or n>1000 or n%1~=0 or length<=0 or length>1
      or fields[1]<0 or fields[1]>=1 then return end
  local times={[0]=0}
  for i=1,n do
    if fields[i+1]<=times[i-1] then return end
    times[i]=fields[i+1]
  end
  span=length
  setGrid(span)
  local speeds
  if #fields>n+1 then
    speeds={}
    for i=0,n*5 do speeds[i]=fields[n+2+i] end
    speeds=resample(speeds,n*5,speedSteps)
  end
  origin,best=fields[1],{times=resample(times,n,N),ms=times[n],speeds=speeds}
end

local function context()
  local car,track=ac.getCarID(0),ac.getTrackFullID('/')
  if not car or not track or car=='' or track=='' then return false end
  local id='v1.'..#car..'.'..car..'.'..track
  if key==id then return true end
  key=id
  record=ac.storage(id,'')
  active,selected,best,origin,prevCount,prevP,session=nil,nil,nil,nil,nil,nil,nil
  history,points={},{}
  historyOffset,previousCount,wheelRemainder,thumbGrab=0,0,0,nil
  xmin,xmax,zmin,zmax=nil,nil,nil,nil
  span,openRoad,completed=1,false,nil
  setGrid(span)
  readBest()
  for i=0,360-1 do
    local w=ac.trackCoordinateToWorld(vec3(0,0,i/360))
    if not w or w.x~=w.x or w.z~=w.z then points={} break end
    points[i+1]={x=w.x,z=w.z}
    xmin,xmax=math.min(xmin or w.x,w.x),math.max(xmax or w.x,w.x)
    zmin,zmax=math.min(zmin or w.z,w.z),math.max(zmax or w.z,w.z)
  end
  if #points>1 then
    local a,b=points[1],points[#points]
    openRoad=(a.x-b.x)^2+(a.z-b.z)^2>((xmax-xmin)^2+(zmax-zmin)^2)*0.0016
  end
  return true
end

local function sampleSpeeds(l,p0,p1,v0,v1)
  if p1<=p0 then return end
  while l.nextSpeed<=speedSteps and l.nextSpeed/speedSteps<=p1 do
    local f=math.max(0,math.min(1,(l.nextSpeed/speedSteps-p0)/(p1-p0)))
    l.speeds[l.nextSpeed]=v0+(v1-v0)*f
    l.nextSpeed=l.nextSpeed+1
  end
end

local function speedDifference(l)
  if not l or not l.ref or not l.ref.speeds then return end
  local position=math.max(0,math.min(1,l.progress))*speedSteps
  local i=math.min(speedSteps-1,math.floor(position))
  local a,b=l.ref.speeds[i],l.ref.speeds[i+1]
  return l.currentSpeed-(a+(b-a)*(position-i))
end

-- Resample the first confirmed stage to the same grid as a circuit lap.
local function fitStage(l,length,ms,speed)
  local a=l.samples
  if not a or #a<3 then return end
  while #a>1 and (length<=a[#a][1] or ms<=a[#a][2]) do table.remove(a) end
  a[#a+1]={length,ms,speed}
  setGrid(length)
  local j=2
  local times,speeds={[0]=0},{[0]=a[1][3]}
  for i=1,speedSteps do
    local x=length*i/speedSteps
    while j<#a and a[j][1]<x do j=j+1 end
    local u,v=a[j-1],a[j]
    local f=(x-u[1])/(v[1]-u[1])
    speeds[i]=u[3]+(v[3]-u[3])*f
    local stride=speedSteps/N
    if i%stride==0 then times[i/stride]=math.floor(u[2]+(v[2]-u[2])*f+0.5) end
  end
  l.progress=1
  span,l.span,l.times,l.speeds,l.nextGate,l.nextSpeed=length,length,times,speeds,N,speedSteps+1
end

local function finish(c,lineSpeed)
  local l=active
  if not l then return end
  -- A single frame can cross the last gate and the timing line together.
  if l.nextGate<N and l.progress>=0.99 and l.progress<1 and c.previousLapTimeMs>l.lastClock then
    while l.nextGate<N do
      local k=l.nextGate
      local f=(k/N-l.progress)/(1-l.progress)
      l.times[k]=math.floor(l.lastClock+(c.previousLapTimeMs-l.lastClock)*f+0.5)
      l.nextGate=k+1
    end
  end
  if l.nextGate~=N then
    status='incomplete'
    return
  end
  l.ms=c.previousLapTimeMs
  if l.invalid and (l.ms<=l.times[N-1] or math.abs(l.ms-l.lastClock)>1500) then
    l.ms=math.max(l.times[N-1]+1,l.lastClock)
    l.estimated=true
  end
  if l.ms<=l.times[N-1] then return end
  sampleSpeeds(l,l.progress,1,prevSpeed,lineSpeed)
  l.speeds[speedSteps]=lineSpeed
  l.progress,l.currentSpeed=1,lineSpeed
  l.times[N]=l.ms
  l.previousMap,l.samples=nil,nil
  history[#history+1]=l
  -- Use the same latched lap state as history. The last-lap flag can still
  -- refer to the preceding lap on the frame when lapCount advances.
  if l.invalid==false and not l.estimated and not l.visitedPits and (not best or l.ms<best.ms) then
    local fields={string.format('%.9f',origin)}
    for i=1,N do fields[#fields+1]=tostring(l.times[i]) end
    for i=0,speedSteps do fields[#fields+1]=string.format('%.2f',l.speeds[i]) end
    if span<1 then fields[#fields+1]=string.format('%.9f',span) end
    record:set(table.concat(fields,','))
    best={ms=l.ms,times=l.times,speeds=l.speeds}
  end
  return l
end

function script.update(dt)
  local c,sim=ac.getCar(0),ac.getSim()
  if not c then return end
  checkIn=checkIn-dt
  if checkIn<=0 or session~=sim.currentSessionIndex or not key then
    if not context() then return end
    checkIn=1
    if session~=sim.currentSessionIndex then
      active,prevCount,prevP,completed=nil,nil,nil,nil
      resetTraffic()
      outLapPending=false
      excursions={}
      session=sim.currentSessionIndex
    end
  end
  if sim.isReplayActive then
    active,prevCount,prevP,completed=nil,nil,nil,nil
    autoTraffic,nextTrafficCheck,clearSince=false,0,nil
    status='replay'
    return
  end
  if sim.isPaused then return end
  trafficTime=trafficTime+dt
  updateTraffic(sim,c)
  local inPits=c.isInPitlane or c.isInPit
  if inPits then outLapPending=true end
  local count,p,t=c.lapCount,c.splinePosition,c.lapTimeMs
  local step=prevP and (p-prevP+0.5)%1-0.5 or 0
  local jumped=reset~=nil and c.resetCounter~=reset
  local continuous=prevP and not jumped and dt<=1 and math.abs(step)<0.08
    and (count==prevCount or count==prevCount+1)
  local advanced=continuous and count==prevCount+1
  local result=c.previousLapTimeMs or 0
  local fresh=continuous and result>0 and result~=lastResult
  local restart=continuous and not inPits and t<=dt*1000+80
    and ((t<prevTime and prevTime>250) or (prevTime==0 and t>0 and not active))
  if restart and (openRoad or span<1) and origin and math.abs((p-origin+0.5)%1-0.5)>0.02 then
    restart=false
  end
  local afterLine=math.max(0,math.min(1,t/math.max(1,dt*1000)))
  local lineSpeed=prevSpeed and c.speedKmh+(prevSpeed-c.speedKmh)*afterLine or c.speedKmh
  local ended=false
  if active and (advanced or fresh) and prevTime>0 then
    local length=active.progress*span+step*math.max(0,math.min(1,(result-prevTime)/math.max(1,dt*1000)))
    local confirmed=result>0 and math.abs(result-prevTime)<=math.max(300,dt*1200)
    if confirmed and not active.visitedPits and length>0.01 and length<0.996 and span==1 and not best and (fresh or not restart) then
      fitStage(active,length,result,c.speedKmh)
    end
    if (confirmed or (advanced and (active.invalid or (restart and span==1 and not openRoad)))) and active.progress*span+step>=span*0.99 then
      completed=finish(c,lineSpeed)
      active=nil
      ended=true
    end
  end
  local start=continuous and (restart or (advanced and not openRoad and span==1 and not inPits))
  if start and (not ended or (not openRoad and span==1)) then
    local finishedLap=completed
    completed=nil
    if outLapPending and not inPits then
      if selected then
        selected=nil
        finishedLap=nil
      end
      outLapPending=false
    end
    -- Estimate timing-line position from the first sample past the line.
    if not origin or (not best and span==1) then origin=(p-step*afterLine)%1 end
    active={previousMap=finishedLap,holdMap=finishedLap~=nil,number=count+1,times={[0]=0},nextGate=1,ref=best,progress=(p-origin+0.5)%1-0.5}
    active.span=span
    active.progress=active.progress/span
    if not best and span==1 then active.samples={{0,0,lineSpeed}} end
    active.awaitingValidity=prevLapInvalid
    active.speeds,active.nextSpeed={[0]=lineSpeed},1
    sampleSpeeds(active,0,active.progress,lineSpeed,c.speedKmh)
    status='recording'
  elseif not continuous or advanced then
    active=nil
    status='nextLap'
  elseif active then
    local before=active.progress
    step=step/span
    active.progress=before+step
    local a=active.samples
    if a and active.progress>a[#a][1]+1/speedSteps and t>a[#a][2] then
      a[#a+1]={active.progress,t,c.speedKmh}
    end
    sampleSpeeds(active,before,active.progress,prevSpeed,c.speedKmh)
    if t<prevTime then
      if active.nextGate~=N or active.progress<0.98 then active=nil status='reset' end
    else
      while active.nextGate<N and active.nextGate/N<=active.progress and step>0 do
        local k=active.nextGate
        local f=math.max(0,math.min(1,(k/N-before)/step))
        active.times[k]=math.floor(prevTime+(t-prevTime)*f+0.5)
        active.nextGate=k+1
      end
    end
  end
  if active then
    if t>=mapHoldMs then active.holdMap=false end
    active.currentSpeed=c.speedKmh
    -- Only debounce a continuing invalid signal across the timing line.
    -- Once valid, any new CUT is immediately latched for the entire lap.
    if c.isLapValid==true or t>=validityResetMs then active.awaitingValidity=false end
    if not active.awaitingValidity and c.isLapValid~=nil then
      active.invalid=active.invalid or c.isLapValid==false
    end
    active.visitedPits=active.visitedPits or inPits
    active.lastClock=math.max(active.lastClock or 0,t)
  end
  lastResult=result
  prevLapInvalid=c.isLapValid==false
  prevCount,prevP,prevTime,reset,prevSpeed=count,p,t,c.resetCounter,c.speedKmh
end

local function hex(r,g,b) return rgbm(r/255,g/255,b/255,1) end
local white,black,grey=hex(250,250,250),hex(9,9,9),hex(144,144,144)
local cutRed,gain,loss=hex(245,48,51),hex(37,247,32),hex(255,54,55)
local rowGain=hex(116,235,83)
local panel=rgbm(0.11,0.11,0.12,0.94)
local numeric='BarlowCondensed-ExtraBoldItalic.ttf'
local interfaceFont

-- Signed intensity: gains are negative, losses positive.
local heatColors={[0]=hex(175,175,175)}
for i=1,100 do
  local t=i/100
  heatColors[-i]=hex(175-138*t,175+72*t,175-143*t)
  heatColors[i]=hex(175+80*t,175-121*t,175-120*t)
end

local function segmentHeat(l,k)
  if not l or not l.ref or not l.times[k] then return 0 end
  l.heat=l.heat or {}
  if l.heat[k]~=nil then return l.heat[k] end
  local a,b=l.times,l.ref.times
  local diff=(a[k]-a[k-1])-(b[k]-b[k-1])
  local magnitude=math.sqrt(math.max(0,math.min(1,(math.abs(diff)-5)/(200-5))))
  local value=diff<0 and -magnitude or magnitude
  l.heat[k]=value
  return value
end

local function trackHeat(l,position)
  position=position%1
  if not l or position>=(l.span or 1) then return 0 end
  local pos=position/(l.span or 1)*N
  local k=math.floor(pos)+1
  local center=segmentHeat(l,k)
  if center==0 then return 0 end
  local offset=pos-k+0.5
  local neighbor=segmentHeat(l,offset<0 and (k-2)%N+1 or k%N+1)
  -- Meet at neutral grey when changing sign or entering an unmeasured segment.
  local edge=center*neighbor>0 and (center+neighbor)*0.5 or 0
  local t=math.abs(offset)*2
  return center+(edge-center)*t*t*(3-2*t)
end

local hud=ac.storage({percent=100, baseWidth=0, locked=false, fixedWidth=0, fixedHeight=0})
local handle
local langPref=ac.storage({mode='auto'},'deltaMapLanguage')
local viewPref=ac.storage({folded=false,nearby=false},'deltaMapView')
local mapPref=ac.storage({overlay=false},'deltaMapDisplay')
local freshEdge=hex(250,250,250)
local trafficColors={
  self=hex(0,219,255), leader=hex(162,38,235), blue=hex(0,100,239),
  ahead=hex(255,97,0), behind=hex(0,164,81), off=hex(255,224,0),
  neutral=hex(102,108,120), dark=hex(57,59,64),
}

local function offTrackWarning(i,car)
  if car.isInPit or car.isInPitlane or (car.wheelsOutside or 0)<4 then
    excursions[i]=nil
    return false
  end
  if not excursions[i] then excursions[i]=trafficTime end
  return trafficTime-excursions[i]<3
end

local function driverColor(i,car,player,race,warning)
  if trafficPref.mono then return i==0 and white or trafficColors.dark end
  if warning then return trafficColors.off end
  if race and car.racePosition==1 then return trafficColors.leader end
  if i==0 then return trafficColors.self end
  if race and car.lapCount and player.lapCount and car.splinePosition and player.splinePosition then
    local gap=car.lapCount-player.lapCount+car.splinePosition-player.splinePosition
    if gap>=1 then return trafficColors.blue end
  end
  if car.racePosition and player.racePosition and car.racePosition>0 and player.racePosition>0 then
    if car.racePosition<player.racePosition then return trafficColors.ahead end
    if car.racePosition>player.racePosition then return trafficColors.behind end
  end
  return trafficColors.neutral
end
local messages={
  wait={zh='等待通过计时线',en='Waiting for the timing line'},
  incomplete={zh='上一圈缺少完整分段',en='Incomplete previous lap'},
  replay={zh='回放中',en='Replay'},
  recording={zh='正在记录',en='Recording'},
  nextLap={zh='等待下个完整圈',en='Waiting for a full lap'},
  reset={zh='圈计时重置',en='Lap timer reset'},
  review={zh='回看',en='Review'},
  reference={zh='参考',en='Ref.'},
  noSpline={zh='等待赛道中心线',en='Waiting for track spline'},
  live={zh='返回实时',en='Back to live'},
  history={zh='圈速记录',en='Lap history'},
  unlock={zh='解锁',en='Unlock'},
  lock={zh='锁定',en='Lock'},
  notReady={zh='窗口未就绪，请重试',en='Window unavailable. Try again.'},
}

local function languageOf(raw)
  if type(raw)~='string' then return nil end
  local value=raw:lower():match('^%s*(.-)%s*$')
  if value=='' or value=='c' or value=='posix' or value:match('^c%.') then return nil end
  if value=='zh' or value:match('^zh[%W_]') or value:find('chinese',1,true)
      or value=='chs' or value=='cht' or value:find('中文',1,true) then return 'zh' end
  return 'en'
end

local function autoLanguage()
  -- Steam records the per-game selection in its library manifest.
  local ok,acf=pcall(function()
    return io.load(ac.getFolder(ac.FolderID.Root)..'/../../appmanifest_244210.acf','')
  end)
  if ok and type(acf)=='string' then
    local config=acf:lower():match('"userconfig"%s*{([^}]*)}')
    local chosen=config and languageOf(config:match('"language"%s*"([^"]+)"'))
    if chosen then return chosen end
  end
  -- Optional process-locale hints; restricted CSP environments can omit them.
  if os.getenv then
    for _,key in ipairs({'LC_ALL','LC_MESSAGES','LANG'}) do
      local found,value=pcall(os.getenv,key)
      local lang=found and languageOf(value)
      if lang then return lang end
    end
  end
  if os.setlocale then
    local found,value=pcall(os.setlocale,nil,'ctype')
    if found and languageOf(value) then return languageOf(value) end
  end
  return 'en'
end

local detected=autoLanguage()
local lang
local function applyLanguage()
  lang=langPref.mode=='zh' and 'zh' or langPref.mode=='en' and 'en' or detected
  interfaceFont=lang=='zh' and 'Microsoft YaHei UI:@System;Weight=Bold' or 'Segoe UI:@System;Weight=Bold'
end
applyLanguage()
local function tr(key) return messages[key][lang] end

local function windowHandle()
  if handle and handle:valid() then return handle end
  for _,w in ipairs(ac.getAppWindows()) do
    local id=(w.name or ''):lower()
    if w.title=='Delta Map' or id=='delta map' or id=='deltamap' or id:match('deltamap[_:/.%-]+deltamap$') or id:match('deltamap[_:/.%-]+main$') then
      handle=ac.accessAppWindow(w.name)
      if handle then return handle end
    end
  end
end

local anchor
local lockNotice=false
local resizeWindowPending=true
local resetHeld=false
local constrainedWidth

function script.windowMain(dt)
  local sim=ac.getSim()
  if not ui.mouseDown(ui.MouseButton.Left) then resetHeld=false end
  -- CSP can restore the native pin separately from the Lua app's saved lock.
  -- Reconcile both states before querying hover or registering any inputs.
  local h=windowHandle()
  if h and h:pinned()~=hud.locked then h:setPinned(hud.locked) end
  local l=selected or active or completed
  local folded=viewPref.folded
  local driver=not folded and viewPref.nearby and not selected and ac.getCar(0)
  local forward=driver and driver.look
  local localView=forward and forward.x*forward.x+forward.z*forward.z>0.001
  local overlay=mapPref.overlay and active and not selected
  local mapLap=selected or (not overlay and active and active.holdMap and active.previousMap) or active or completed
  local base=ui.getCursor()
  local window=ui.windowSize()
  -- Give the auto-sized window an independent content width: using its own
  -- available width here would feed the previous frame back into the layout.
  local display=ac.getUI()
  local uiScale=display.uiScale>0 and display.uiScale or 1
  local scale=hud.percent/100/uiScale
  local contentWidth=540*scale
  if constrainedWidth~=contentWidth then
    ac.setWindowSizeConstraints('deltamap',vec2(contentWidth,0),vec2(contentWidth,100000))
    constrainedWidth=contentWidth
  end
  local maxHeight=display.windowSize.y*0.92/uiScale
  local rowRoom=maxHeight/scale-178-100-12-61-(selected and 36 or 0)
  local visible=math.min(5,#history,math.max(1,math.floor(rowRoom/52)))
  local listHeight=61+(expanded and visible*52 or 0)+(selected and 36 or 0)
  local function pt(x,y) return vec2(base.x+x*scale,base.y+y*scale) end
  local function rect(x,y,w,h,c,r) ui.drawRectFilled(pt(x,y),pt(x+w,y+h),c,(r or 0)*scale) end
  local function slant(x,y,w,h,c)
    local tilt=h*0.4
    ui.drawQuadFilled(pt(x+tilt,y),pt(x+w,y),pt(x+w-tilt,y+h),pt(x,y+h),c)
  end
  -- Fit every label to the same reference box at any window width.
  local function label(str,x,y,w,h,size,c,font)
    ui.pushDWriteFont(font or numeric)
    local px=size*scale
    local extent=ui.measureDWriteText(str,px)
    if extent.x>w*scale then px=px*w*scale/extent.x end
    ui.dwriteDrawTextClipped(str,px,pt(x,y),pt(x+w,y+h),ui.Alignment.Center,ui.Alignment.Center,false,c)
    ui.popDWriteFont()
  end
  local function button(id,x,y,w,h)
    ui.setCursor(pt(x,y))
    return ui.invisibleButton(id,vec2(w*scale,h*scale))
  end
  local function badge(str,x,y,w,h,bg,fg,size)
    slant(x,y,w,h,bg)
    label(str,x+3,y,w-6,h,size,fg)
  end

  rect(0,0,540,55,panel,5)
  label(l and string.format('LAP %02d',l.number) or 'LAP —',12,0,143,55,43,white)
  if l and l.invalid then badge('CUT',164,3,116,49,cutRed,black,39)
  elseif selected then label(tr('review'),166,0,110,55,24,white,interfaceFont) end
  label('/',279,0,27,55,32,grey)
  label(tr('reference'),312,0,70,55,25,white,interfaceFont)
  local ref=l and l.ref or best
  label(ref and timeText(ref.ms) or '—',384,0,148,55,35,white)
  rect(0,60,540,45,rgbm(0.04,0.04,0.04,0.9),5)
  rect(11,75,518,18,grey,8)
  local k=l and (l.ms and N or l.nextGate-1)
  local delta=l and l.ref and (l.times[k]-l.ref.times[k])/1000
  local speedDiff=speedDifference(l)
  if speedDiff and speedDiff~=0 then
    local width=259*math.min(1,math.abs(speedDiff)/fullBarKmh)
    rect(speedDiff>0 and 270 or 270-width,75,width,18,speedDiff>0 and gain or loss,4)
  end
  rect(268,64,5,37,white)
  slant(143,105,258,56,rgbm(0.025,0.025,0.025,0.93))
  local deltaColor=delta and (delta<0 and gain or delta>0 and loss) or white
  label(delta and string.format('%+.3f',delta) or '—',151,97,240,66,58,deltaColor)

  local factor=1
  local mapTop=178
  local markerRadius=15
  local mapBottom=mapTop+100
  if folded then mapBottom=164
  elseif #points>0 and xmax-xmin>0.01 then
    -- Reserve room for the marker even at the outermost point.
    local mapRoom=math.max(1,maxHeight/scale-mapTop-12-listHeight-2*markerRadius)
    local fit=math.min((540-2*markerRadius)/(xmax-xmin),mapRoom/math.max(0.01,zmax-zmin))
    mapBottom=mapTop+2*markerRadius+(zmax-zmin)*fit
    local fx,fz,center,ppm
    if localView then
      local norm=math.sqrt(forward.x^2+forward.z^2)
      fx,fz,center=forward.x/norm,forward.z/norm,driver.position
      local height=math.min(330*factor,mapRoom+2*markerRadius)
      mapBottom=mapTop+height
      ppm=math.min(height/340,contentWidth/scale/540)
      ui.pushClipRect(vec2(base.x+(540*scale-contentWidth)/2,base.y+mapTop*scale),
        vec2(base.x+(540*scale+contentWidth)/2,base.y+mapBottom*scale),true)
    end
    local function screen(p)
      if localView then
        local x,z=p.x-center.x,p.z-center.z
        return pt(270+(z*fx-x*fz)*ppm,mapTop+(mapBottom-mapTop)*0.68-(x*fx+z*fz)*ppm)
      end
      return pt(270+(p.x-(xmin+xmax)/2)*fit,mapTop+markerRadius+(p.z-zmin)*fit)
    end
    -- Use the same segment source for its outline and fill, including around spline zero.
    local function edgeSource(i)
      if not overlay then return mapLap,black end
      local mid=((i-0.5)/#points-(origin or 0))%1
      if mid/span*N<active.nextGate-1 then return active,freshEdge end
      return active.previousMap,black
    end
    -- Round joins cover the wedge left by two independent line ends.
    -- Paint every outline before the heat layer so joins never cover the fill.
    local last=#points-(openRoad and 1 or 0)
    local vertices={}
    for i,p in ipairs(points) do vertices[i]=screen(p) end
    vertices[#points+1]=vertices[1]
    for i=1,last do
      local _,edge=edgeSource(i)
      ui.drawLine(vertices[i],vertices[i+1],edge,10*scale)
      ui.drawCircleFilled(vertices[i],5*scale,edge,12)
      if openRoad and i==last then ui.drawCircleFilled(vertices[i+1],5*scale,edge,12) end
    end
    for i=1,last do
      local source=edgeSource(i)
      local startPos=(i-1)/#points-(origin or 0)
      local a,b=vertices[i],vertices[i+1]
      local startHeat=trackHeat(source,startPos)
      local endHeat=trackHeat(source,startPos+1/#points)
      local pieces=math.max(math.min(12,math.ceil(N/(span*#points))),math.min(6,math.ceil(math.abs(endHeat-startHeat)*12)))
      local from=a
      for j=1,pieces do
        local to=j==pieces and b or a+(b-a)*(j/pieces)
        local value=trackHeat(source,startPos+(j-0.5)/(pieces*#points))
        local color=heatColors[math.floor(value*100+0.5)]
        ui.drawLine(from,to,color,6*scale)
        local join=trackHeat(source,startPos+(j-1)/(pieces*#points))
        ui.drawCircleFilled(from,3*scale,heatColors[math.floor(join*100+0.5)],12)
        if openRoad and i==last and j==pieces then ui.drawCircleFilled(to,3*scale,color,12) end
        from=to
      end
    end
    local c=not selected and ac.getCar(0)
    if c then
      if (trafficPref.mode=='on' or (trafficPref.mode=='auto' and autoTraffic)) and sim.isOnlineRace and not sim.isReplayActive then
        local current=ac.getSession(sim.currentSessionIndex)
        local race=current and current.type==ac.SessionType.Race
        -- Draw self last so its outline is visible in a tight group.
        for i=sim.carsCount-1,0,-1 do
          local car=ac.getCar(i)
          if car and (i==0 or (car.isConnected and (car.isActive or car.isInPit or car.isInPitlane))) then
            local pos=screen(car.position)
            local r=i==0 and 15 or 12
            local fill=driverColor(i,car,c,race,offTrackWarning(i,car))
            if pos.x==pos.x and pos.y==pos.y and (not localView or
                (math.abs(pos.x-base.x-270*scale)<contentWidth/2 and
                pos.y>=base.y+mapTop*scale and pos.y<=base.y+mapBottom*scale)) then
              pos.x=math.max(base.x+r*scale,math.min(base.x+contentWidth-r*scale,pos.x))
              pos.y=math.max(base.y+(mapTop+r)*scale,math.min(base.y+(mapBottom-r)*scale,pos.y))
              ui.drawCircleFilled(pos,r*scale,black,24)
              if i==0 then
                ui.drawCircleFilled(pos,(r-1)*scale,trafficPref.mono and white or trafficColors.self,24)
                ui.drawCircleFilled(pos,(r-3)*scale,black,24)
              end
              local inner=i==0 and r-4 or r-1
              ui.drawCircleFilled(pos,inner*scale,fill,24)
              local rank=car.racePosition
              label(rank and rank>=1 and rank<=sim.carsCount and tostring(rank) or '–',
                (pos.x-base.x)/scale-inner,(pos.y-base.y)/scale-inner,2*inner,2*inner,
                1.7*inner,(fill==trafficColors.self or fill==trafficColors.off or fill==white) and black or white)
            end
          else excursions[i]=nil end
        end
      else
        local pos=screen(c.position)
        ui.drawCircleFilled(pos,15*scale,black,32)
        ui.drawCircleFilled(pos,9*scale,white,32)
      end
    end
    if localView then
      local cy=mapTop+(mapBottom-mapTop)*0.68
      ui.drawTriangleFilled(pt(270,cy-29),pt(263,cy-17),pt(277,cy-17),white)
      ui.popClipRect()
    end
  else label(tr('noSpline'),0,mapTop,540,100,20,white,interfaceFont) end
  local mouse=ui.mouseLocalPos()
  local inside=mouse.x>=0 and mouse.y>=0 and mouse.x<window.x and mouse.y<window.y
  local hovered=ui.windowHovered() or (hud.locked and inside)
  local pressed=hovered and ui.mouseClicked(ui.MouseButton.Left)
  local overflow=math.max(0,#history-visible)
  if historyOffset>0 then historyOffset=historyOffset+math.max(0,#history-previousCount) end
  historyOffset=math.max(0,math.min(overflow,historyOffset))
  previousCount=#history
  local y=mapBottom+12
  if not folded then
  if selected then
    rect(0,y,540,32,panel,4)
    if button('##live',0,y,540,32) then
      selected=nil
      if active then active.holdMap=false end
    end
    label(tr('live'),6,y,120,32,18,white,interfaceFont)
    label((l.estimated and '≈' or '')..timeText(l.ms),385,y,150,32,24,white)
    y=y+36
  end
  rect(0,y,540,55,panel,5)
  local toggle=button('##history',0,y,540,55)
  label(tr('history'),12,y,151,55,31,white,interfaceFont)
  label(string.format('%02d',#history),178,y,72,55,39,white)
  local dy=expanded and -6 or 6
  ui.drawLine(pt(490,y+28-dy),pt(502,y+28+dy),white,4*scale)
  ui.drawLine(pt(502,y+28+dy),pt(514,y+28-dy),white,4*scale)
  y=y+61
  if expanded then
    local rowWidth=540
    if overflow>0 then
      rowWidth=520
      local trackHeight=visible*52-3
      local thumbHeight=math.max(24,trackHeight*visible/#history)
      local travel=trackHeight-thumbHeight
      local mx,my=(mouse.x-base.x)/scale,(mouse.y-base.y)/scale-y
      if hovered and mx>=0 and mx<540 and my>=0 and my<trackHeight then
        wheelRemainder=wheelRemainder-ui.mouseWheel()
        local steps=wheelRemainder>=0 and math.floor(wheelRemainder) or math.ceil(wheelRemainder)
        wheelRemainder=wheelRemainder-steps
        historyOffset=math.max(0,math.min(overflow,historyOffset+steps))
      end
      button('##historyScroll',rowWidth,y,540-rowWidth,trackHeight)
      local thumbY=travel*historyOffset/overflow
      if pressed and mx>=rowWidth and mx<540 and my>=0 and my<trackHeight then
        thumbGrab=(my>=thumbY and my<thumbY+thumbHeight) and my-thumbY or thumbHeight/2
      end
      if thumbGrab then
        if ui.mouseDown(ui.MouseButton.Left) then
          historyOffset=math.max(0,math.min(overflow,math.floor((my-thumbGrab)*overflow/travel+0.5)))
        else thumbGrab=nil end
      end
      rect(523,y,17,trackHeight,panel,4)
      rect(527,y+travel*historyOffset/overflow,9,thumbHeight,thumbGrab and white or grey,4)
    end
    local first=#history-historyOffset
    for i=first,first-visible+1,-1 do
      local h=history[i]
      local clicked=button('##lap'..i,0,y,rowWidth,49)
      rect(0,y,rowWidth,49,(ui.itemHovered() or selected==h) and hex(58,58,60) or panel,5)
      label(string.format('%02d',h.number),14,y,55,49,35,white)
      label((h.estimated and '≈' or '')..timeText(h.ms),99,y,180,49,35,white)
      local d=h.ref and (h.ms-h.ref.ms)/1000
      label(d and string.format('%+.3f',d) or '—',304,y,115,49,35,d and (d<0 and rowGain or d>0 and loss) or white)
      if h.invalid then badge('CUT',rowWidth-90,y+7,78,35,cutRed,black,29)
      elseif best and best.ms==h.ms then badge('PB',rowWidth-90,y+7,78,35,hex(43,43,45),white,29) end
      if clicked then selected=h end
      y=y+52
    end
  end
  if toggle then
    expanded=not expanded
    historyOffset,wheelRemainder,thumbGrab=0,0,nil
  end
  end
  local contentHeight=(folded and 178 or y-3)*scale
  -- On cold start the window accessor can become available after the first draw.
  if resizeWindowPending and h then
    h:resize(vec2(math.floor(540*hud.percent/100+0.5),math.ceil(contentHeight*uiScale)))
    resizeWindowPending=false
  end
  local zoom=0
  if hovered then
    local function tool(id,x,w,str,enabled,y,height)
      y,height=y or 109,height or 40
      button(id,x,y,w,height)
      local over=ui.itemHovered()
      local click=ui.itemClicked(ui.MouseButton.Left)
      if hud.locked and (id=='##foldMap' or id=='##localMap' or id=='##lock' or id=='##mapDisplay' or id=='##traffic' or id=='##trafficMode') then
        local a,b=pt(x,y),pt(x+w,y+height)
        over=over or mouse.x>=a.x and mouse.x<b.x and mouse.y>=a.y and mouse.y<b.y
        click=click or (over and pressed)
      end
      rect(x,y,w,height,(enabled and over) and hex(78,78,80) or panel,4)
      label(str,x,y,w,height,math.min(22,height-4),enabled and white or grey,interfaceFont)
      return enabled and click
    end
    if tool('##smaller',0,38,'−',not hud.locked and hud.percent>40) then zoom=-10 end
    local percentText=string.format('%d%%',hud.percent)
    if hud.locked then
      rect(39,109,59,40,panel,4)
      label(percentText,39,109,59,40,22,grey,interfaceFont)
    else
      ui.setCursor(pt(39,109))
      ui.pushStyleVar(ui.StyleVar.Alpha,0)
      ui.button(percentText..'###deltaMapResetWidth',vec2(59*scale,40*scale))
      ui.popStyleVar()
      local over=ui.itemHovered()
      local clicked=ui.itemClicked(ui.MouseButton.Left)
      if not resetHeld and (clicked or (over and pressed) or (ui.itemActive() and ui.mouseDown(ui.MouseButton.Left))) then
        hud.percent=100
        constrainedWidth=nil
        resizeWindowPending=true
        resetHeld=true
      end
      rect(39,109,59,40,over and hex(78,78,80) or panel,4)
      label(percentText,39,109,59,40,22,white,interfaceFont)
      if over then ui.setTooltip(lang=='zh' and '复位：100% / 540 px' or 'Reset: 100% / 540 px') end
    end
    if tool('##larger',99,38,'+',not hud.locked and hud.percent<200) then zoom=10 end
    local foldText=lang=='zh' and (folded and '展开' or '折叠') or (folded and 'Show' or 'Hide')
    if tool('##foldMap',140,84,foldText,true,151,25) then
      viewPref.folded=not folded
      selected=nil
      resizeWindowPending=true
    end
    local viewText=lang=='zh' and (viewPref.nearby and '全图' or '局部') or (viewPref.nearby and 'Full' or 'Local')
    if tool('##localMap',228,86,viewText,true,151,25) then
      viewPref.nearby=not viewPref.nearby
      viewPref.folded=false
      selected=nil
      resizeWindowPending=true
    end
    local mapMode=lang=='zh' and (mapPref.overlay and '逐段覆盖' or '延时刷新') or (mapPref.overlay and 'Overlay' or '5s hold')
    if tool('##mapDisplay',0,136,mapMode,true,151,25) then mapPref.overlay=not mapPref.overlay end
    if sim.isOnlineRace and not sim.isReplayActive then
      local mode=trafficPref.mode
      local caption=lang=='zh' and (mode=='off' and '车手：关' or mode=='auto' and '车手：自动' or '车手：常开')
        or (mode=='off' and 'Drivers: Off' or mode=='auto' and 'Drivers: Auto' or 'Drivers: On')
      if tool('##traffic',404,136,caption,true,151,25) then
        trafficPref.mode=mode=='off' and 'auto' or mode=='auto' and 'on' or 'off'
        autoTraffic,nextTrafficCheck,clearSince=false,0,nil
      end
      local style=lang=='zh' and (trafficPref.mono and '单色' or '彩色') or (trafficPref.mono and 'Mono' or 'Colour')
      if tool('##trafficMode',318,82,style,true,151,25) then trafficPref.mono=not trafficPref.mono end
    end
    local mode=langPref.mode
    local modeLabel=mode=='zh' and '中文' or mode=='en' and 'EN' or (lang=='zh' and '自动' or 'Auto')
    if tool('##language',404,59,modeLabel,true) then
      langPref.mode=mode=='auto' and 'zh' or mode=='zh' and 'en' or 'auto'
      applyLanguage()
    end
    if tool('##lock',465,75,hud.locked and tr('unlock') or tr('lock'),true) then
      lockNotice=not h
      if h then
        hud.locked=not hud.locked
        if hud.locked then
          local pos=h:position()
          anchor=vec2(pos.x,pos.y)
        else anchor=nil end
        h:setPinned(hud.locked)
      end
    end
    if lockNotice then label(tr('notReady'),150,151,240,24,16,white,interfaceFont) end
  end
  if hud.locked then
    if h then
      local pos=h:position()
      if not anchor then anchor=vec2(pos.x,pos.y)
      elseif math.abs(anchor.x-pos.x)>0.5 or math.abs(anchor.y-pos.y)>0.5 then h:move(anchor) end
    end
  elseif zoom~=0 then
    hud.percent=hud.percent+zoom
  end
  ui.setCursor(base)
  ui.dummy(vec2(contentWidth,contentHeight))
end
