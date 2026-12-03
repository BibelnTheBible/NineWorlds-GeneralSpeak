-- Nine Worlds GeneralSpeak v0.1.0; Forever WoW 1.60.1 / Lua 5.0
-- Fictional military comedy without extremist or discriminatory content.
local addon=CreateFrame("Frame","NWGeneralSpeakFrame")
local db
local defaults={enabled=true,language="sv",level=2,titles=true,combatQuotes=true,victorySalute=true,quoteChance=10,channels={SAY=true,YELL=true,PARTY=true,RAID=true,GUILD=false,WHISPER=false}}
local names={}
local guildNames={}
local lastGuildRequest=-60
local recent={}
local history=setmetatable({},{__mode="k"})
local wrapped={}
local panel,mini,status
local paused=false
local encounterPaused=false
local currentChannel="SAY"
local currentRecipient
local currentChatBox
local function choose(a) return a[math.random(1,table.getn(a))] end
local function say(s) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffc5bb86GeneralSpeak:|r "..s) end end
local function copy(dst,src)
 for k,v in pairs(src) do
  if dst[k]==nil then
   if type(v)=="table" then dst[k]={};copy(dst[k],v) else dst[k]=v end
  elseif type(v)=="table" and type(dst[k])=="table" then copy(dst[k],v) end
 end
end
local function combat()
 return paused or encounterPaused or (IsEncounterInProgress and IsEncounterInProgress()) or (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
end
local function shortName(name)
 if type(name)~="string" then return nil end
 name=string.gsub(name,"%-.*$","")
 if string.len(name)<3 then return nil end
 return name
end
local function addName(name)
 name=shortName(name)
 if not name then return end
 local me=shortName(UnitName and UnitName("player"))
 if me and string.lower(name)==string.lower(me) then return end
 local key=string.lower(name)
 if key=="the" or key=="and" or key=="general" or key=="soldat" or key=="soldier" then return end
 names[key]=name
 local first=string.match(name,"^(%S+)%s+%S+")
 if first then
  local firstKey=string.lower(first)
  if firstKey~="the" and firstKey~="and" and firstKey~="general" and firstKey~="soldat" and firstKey~="soldier" then names[firstKey]=first end
 end
end
local function requestGuild()
 local now=GetTime and GetTime() or 0
 if now-lastGuildRequest<15 then return end
 lastGuildRequest=now
 if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster)
 elseif GuildRoster then pcall(GuildRoster) end
end
local function scanNames(recipient)
 names={}
 addName(recipient)
 if UnitExists and UnitExists("target") and UnitIsPlayer and UnitIsPlayer("target") and UnitIsFriend and UnitIsFriend("player","target") then addName(UnitName("target")) end
 if GetNumPartyMembers then for i=1,GetNumPartyMembers() do addName(UnitName("party"..i)) end end
 if GetNumRaidMembers then for i=1,GetNumRaidMembers() do addName(UnitName("raid"..i)) end end
 if IsInGuild and IsInGuild() then
  requestGuild()
  if GetNumGuildMembers and GetGuildRosterInfo then
   local count=GetNumGuildMembers(true) or 0
   if count>0 then
    local fresh={}
    for i=1,count do local name=GetGuildRosterInfo(i);if type(name)=="string" then fresh[name]=true end end
    if next(fresh) then guildNames=fresh end
   end
  end
  for name in pairs(guildNames) do addName(name) end
 else guildNames={} end
end
local function boundary(c)
 return c=="" or (not string.find(c,"[%w_]") and string.byte(c)<128)
end
local function title(lang,level)
 local parts=NWGeneralSpeakTitleParts[lang][level]
 return choose(parts[1]).." "..choose(parts[2])
end
-- Replace only complete recognized names, preserving user's spelling and punctuation.
local function addTitles(message,recipient)
 if not db.titles then return message end
 scanNames(recipient)
 local lower=string.lower(message)
 local out,at="",1
 while at<=string.len(message) do
  local bestStart,bestEnd
  for key,_ in pairs(names) do
   local pos=at
   while true do
    local a,b=string.find(lower,key,pos,1)
    if not a then break end
    if boundary(string.sub(lower,a-1,a-1)) and boundary(string.sub(lower,b+1,b+1)) then
     if not bestStart or a<bestStart or (a==bestStart and b>bestEnd) then bestStart,bestEnd=a,b end
     break
    end
    pos=b+1
   end
  end
  if not bestStart then out=out..string.sub(message,at);break end
  local front=string.sub(message,at,bestStart-1)
  local word=string.sub(message,bestStart,bestEnd)
  local t=title(db.language,db.level)
  local candidate=out..front..word..", "..t
  -- Leave enough room for chat's 255-byte limit (UTF-8 counts as bytes).
  if string.len(candidate)+string.len(message)-bestEnd<=240 then out=candidate
  else out=out..front..word end
  at=bestEnd+1
 end
 return out
end
local function normalize(s)
 s=string.gsub(s,"^%s+","")
 s=string.gsub(s,"%s+$","")
 return string.lower(s)
end
-- Fictional movie accent; whole words only, never arbitrary letter replacement.
local accentWords={
 the={"ze",1},this={"zis",1},that={"zat",1},these={"zese",1},those={"zose",1},
 they={"zey",2},them={"zem",2},their={"zeir",2},there={"zere",2},with={"wiz",2},
 what={"vhat",2},we={"ve",2},where={"vhere",2},why={"vhy",2},welcome={"velcome",2},
 very={"fery",3},when={"vhen",3},will={"vill",3},was={"vas",3},were={"vere",3},
 would={"vould",3},think={"zink",3},thing={"zing",3},thanks={"zanks",3},
 ["then"]={"zen",3},["than"]={"zan",3},without={"wizout",3},together={"togezer",3}
}
local function accentWord(word,level)
 local entry=accentWords[string.lower(word)]
 local result=word
 if entry and level>=entry[2] then
  result=entry[1]
  if word==string.upper(word) then result=string.upper(result)
  elseif string.sub(word,1,1)==string.upper(string.sub(word,1,1)) then
   result=string.upper(string.sub(result,1,1))..string.sub(result,2)
  end
 end
 -- Escalating S-to-Z movie accent, preserving short WoW abbreviations.
 if string.len(word)>2 and not (string.len(word)<=4 and word==string.upper(word)) then
  local chance=level==3 and 90 or (level==2 and 50 or 0)
  result=string.gsub(result,"[sS]",function(c)
   if math.random(100)<=chance then return c=="S" and "Z" or "z" end
   return c
  end)
 end
 return result
end
local function normalGenerated(text,level)
 if level~=3 then return text end
 -- Only normalize generated all-caps lines, never player input or names.
 if string.find(text,"%l") or not string.find(text,"%u") then return text end
 text=string.lower(text)
 text=string.gsub(text,"Å","å");text=string.gsub(text,"Ä","ä");text=string.gsub(text,"Ö","ö")
 text=string.gsub(text,"^%l",string.upper)
 text=string.gsub(text,"([.!?]%s+)(%l)",function(a,b) return a..string.upper(b) end)
 return text
end
local function accentPhrase(text,level)
 text=normalGenerated(text,level)
 return (string.gsub(text,"[%a]+",function(word)
  if string.lower(word)~="the" and names[string.lower(word)] then return word end
  return accentWord(word,level)
 end))
end
-- Per-client shuffle bags prevent repeats until a pool is exhausted.
local dialogueBags={}
local function variedDialogue(key,lang,level,bank,variants)
 local pool=NWGeneralSpeakPools and NWGeneralSpeakPools[lang] and NWGeneralSpeakPools[lang][key]
 local id=lang..":"..level..":"..(pool and pool.id or key)
 local state=dialogueBags[id]
 if not state then state={};dialogueBags[id]=state end
 if not state.remaining or #state.remaining==0 then
  local options,seen={},{}
  local function add(v)
   if v and not seen[v] then seen[v]=true;table.insert(options,v) end
  end
  if pool then
   for _,v in ipairs(pool.tiers[level]) do add(v) end
  else
   add(bank[key] and bank[key][level])
   add(variants[key] and variants[key][level])
  end
  if #options==0 then return nil end
  state.remaining=options
 end
 local options=state.remaining
 local index=math.random(#options)
 if #options>1 and options[index]==state.last then index=index%#options+1 end
 local result=table.remove(options,index)
 state.last=result
 return result
end
local function translate(message,recipient)
 if type(message)~="string" or message=="" or not db then return message end
 if string.sub(message,1,1)=="/" or string.find(message,"|",1,true) then return message end
 scanNames(recipient)
 local lang,level=db.language,db.level
 local bank=NWGeneralSpeakDialogue[lang] or NWGeneralSpeakDialogue.sv
 local variants=NWGeneralSpeakVariants[lang]
 local terms=NWGeneralSpeakTerms[lang]
 local function phrase(key)
  local result=variedDialogue(key,lang,level,bank,variants)
  return result and accentPhrase(result,level)
 end
 local exact=normalize(message)
 exact=string.gsub(exact,"[!?.,]+$","")
 if not names[exact] then
  local p=phrase(exact)
  if p then return p end
 end
 local keys,seen={},{}
 -- Full dramatic phrases are only valid as standalone messages.
 for _,source in ipairs({terms,names}) do
  for k in pairs(source) do
   if not seen[k] then seen[k]=true;table.insert(keys,k) end
  end
 end
 table.sort(keys,function(x,y) return string.len(x)>string.len(y) end)
 local lower=string.lower(message)
 local out,at="",1
 while at<=string.len(message) do
  local found
  for _,key in ipairs(keys) do
   local last=at+string.len(key)-1
   if string.sub(lower,at,last)==key and boundary(string.sub(lower,at-1,at-1)) and boundary(string.sub(lower,last+1,last+1)) then
    local original=string.sub(message,at,last)
    local replacement
    if names[key] and key~="the" then
     if db.titles then replacement=original..", "..title(lang,level) else replacement=original end
    elseif terms[key] and (key~="if" or original=="IF") then
     local term=terms[key]
     replacement=type(term)=="table" and term[level] or term
    end
    if replacement then
     if string.len(out..replacement)+string.len(message)-last<=255 then out=out..replacement else out=out..original end
     at=last+1;found=true;break
    end
   end
  end
  if not found then
   local first,last=string.find(message,"[%a]+",at)
   -- Lua's anchored search can vary by client; require a match at this position.
   if first==at and boundary(string.sub(message,at-1,at-1)) and boundary(string.sub(message,last+1,last+1)) then
    local original=string.sub(message,at,last)
    local replacement=accentWord(original,level)
    if string.len(out..replacement)+string.len(message)-last<=255 then out=out..replacement else out=out..original end
    at=last+1
   else out=out..string.sub(message,at,at);at=at+1 end
  end
 end
 return out
end
local function enabledFor(channel)
 return db and db.enabled and db.channels[channel or ""] and not combat()
end
local function boxKind(box)
 local kind=box.GetAttribute and box:GetAttribute("chatType") or box.chatType
 if type(kind)=="string" then return string.upper(kind) end
 return "SAY"
end
local function parse(box,raw)
 local command,body=string.match(raw,"^(/%S+)%s+(.+)$")
 local kind=boxKind(box)
 local recipient
 if command then
  local cmd=string.lower(command)
  if cmd=="/s" or cmd=="/say" then kind="SAY"
  elseif cmd=="/y" or cmd=="/yell" then kind="YELL"
  elseif cmd=="/p" or cmd=="/party" then kind="PARTY"
  elseif cmd=="/ra" or cmd=="/raid" then kind="RAID"
  elseif cmd=="/g" or cmd=="/guild" then kind="GUILD"
  elseif cmd=="/o" or cmd=="/officer" then kind="OFFICER"
  elseif cmd=="/i" or cmd=="/instance" then kind="INSTANCE_CHAT"
  elseif cmd=="/rw" then kind="RAID_WARNING"
  elseif cmd=="/w" or cmd=="/whisper" then
   recipient,body=string.match(body,"^(%S+)%s+(.+)$")
   kind="WHISPER"
   if not recipient then return nil end
  else return nil end
 end
 if kind=="WHISPER" and not recipient then recipient=(box.GetAttribute and box:GetAttribute("tellTarget")) or box.tellTarget end
 return kind,body or raw,command,recipient
end
local function transformBox(box)
 if not box or not box.GetText or not box.SetText then return end
 local raw=box:GetText()
 if type(issecretvalue)=="function" and issecretvalue(raw) then return end
 if type(raw)~="string" or raw=="" then return end
 local kind,body,command,recipient=parse(box,raw)
 if not kind then return end
 currentChannel=kind
 currentRecipient=recipient
 currentChatBox=box
 if not enabledFor(kind) then return end
 if recent[body] and (GetTime and GetTime() or 0)-recent[body]<5 then return end
 local out=translate(body,recipient)
 if out==body then return end
 local formatted
 if command and recipient then formatted=command.." "..recipient.." "..out
 elseif command then formatted=command.." "..out
 else formatted=out end
 if string.len(formatted)>255 then return end
 recent[out]=GetTime and GetTime() or 0
 for k,v in pairs(recent) do if (GetTime and GetTime() or 0)-v>5 then recent[k]=nil end end
 history[box]=history[box] or {}
 history[box][formatted]=raw
 box:SetText(formatted)
end
local enterHooks=setmetatable({},{__mode="k"})
local function restoreHistory(box)
 if combat() or not db or not db.enabled then return end
 local h=history[box]
 if not h then return end
 local current=box:GetText()
 if type(issecretvalue)=="function" and issecretvalue(current) then return end
 local original=h[current]
 if original then
  box:SetText(original)
  if box.SetCursorPosition then box:SetCursorPosition(string.len(original)) end
 end
end
local function removeHooks()
 -- No Blizzard send methods are replaced by the Enter observer.
end
local function installHooks()
 for i=1,(NUM_CHAT_WINDOWS or 10) do
  local box=_G["ChatFrame"..i.."EditBox"]
  if box and box.HookScript and not enterHooks[box] then
   local revision=0
   local ok=pcall(box.HookScript,box,"OnKeyDown",function(self,key)
    revision=revision+1
    if combat() or not db or not db.enabled then return end
    if key=="UP" or key=="DOWN" then
     if C_Timer and C_Timer.After then
      local ticket=revision
      C_Timer.After(0,function()
       if revision~=ticket or combat() or not self:IsShown() or not self:HasFocus() then return end
       restoreHistory(self)
      end)
     end
     return
    end
    if key~="ENTER" and key~="NUMPADENTER" then return end
    if not self:IsShown() or not self:HasFocus() then return end
    local ok,err=pcall(transformBox,self)
    if not ok then say("Chat translation error: "..tostring(err)) end
   end)
   if ok then enterHooks[box]=true;table.insert(wrapped,box) end
  end
 end
end
local function prepareExtra(kind)
 if not db then return end
 local bank=NWGeneralSpeakExtras[db.language] or NWGeneralSpeakExtras.sv
 local lines=bank[kind] and bank[kind][db.level]
 if not lines then return end
 scanNames()
 local quote=accentPhrase(choose(lines),db.level)
 -- Generated quotes already have their final accent; skip normal chat translation.
 recent[quote]=GetTime and GetTime() or 0
 -- Prepare text for player action; do not programmatically send chat.
 if ChatFrame_OpenChat and not combat() then
  local prefix=({SAY="/s",YELL="/y",PARTY="/p",RAID="/ra",GUILD="/g",OFFICER="/o",INSTANCE_CHAT="/i",RAID_WARNING="/rw"})[currentChannel]
  if currentChannel=="WHISPER" then
   if not currentRecipient or currentRecipient=="" then say("No previous whisper recipient.");return end
   prefix="/w "..currentRecipient
  end
  if not prefix then say("Unsupported previous chat channel: "..tostring(currentChannel));return end
  ChatFrame_OpenChat(prefix.." "..quote,currentChatBox and currentChatBox.chatFrame)

 else say(quote) end
end
local combatLines={sv={{"Wunderbar! En god strid!","Jawohl! Operationen avslutad!","Sehr gut, Kameraden!","Ännu en seger för Kartoffelbrigaden!","Detta var godkänt!"},{"Ziz vas a gut Blitzkrieg!","Fienden hade ingen chans mot Kartoffeldivisionen!","Utmärkt! Informera generalstaben!","Det där gick nästan enligt planen!","Moltke hade varit imponerad!","Bismarck hade godkänt operationen!"},{"ACHTUNG! ÄNNU EN ÄROFULL SEGER FÖR KARTOFFELDIVISIONEN!","MEIN GOTT! VI ÖVERLEVDE FAKTISKT!","SCHNELL SCHNELL! LOOTA FÖRE NÄSTA OFFENSIV!","WUNDERBAR! FÖRBERED SEGERPARADEN!","GENERALEN KRÄVER EN MEDALJ OCH TVÅ KOKTA POTATISAR!","JAWOHL! TILL OCH MED FREDRIK DEN STORE HADE VARIT IMPONERAD!"}},en={{"Wunderbar! Ziz vas a gut fight!","Jawohl! Operation complete!","Sehr gut, Kameraden!","Another victory for ze Kartoffelbrigade!","Zat vas acceptable!"},{"Ziz vas a gut Blitzkrieg!","Ze enemy vas no match for our Kartoffeldivision!","Excellent! Notify ze Generalstab!","Zat vas almost according to ze plan!","Jawohl! Even Moltke vould be impressed!","Bismarck vould approve of ziz operation!"},{"ACHTUNG! ANOTHER GLORIOUS VICTORY FOR ZE KARTOFFELDIVISION!","MEIN GOTT! VE ACTUALLY SURVIVED!","SCHNELL SCHNELL! LOOT ZE ENEMY BEFORE ZE NEXT OFFENSIVE!","WUNDERBAR! PREPARE ZE VICTORY PARADE!","ZE GENERAL DEMANDS A MEDAL AND TWO BOILED POTATOES!","JAWOHL! EVEN FREDERICK ZE GREAT VOULD BE IMPRESSED!"}}}
local function postCombat()
 if not db or not db.enabled or combat() or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then return end
 if math.random(100)>(tonumber(db.quoteChance) or 10) then return end
 if db.victorySalute and DoEmote then pcall(DoEmote,"SALUTE") end
 if db.combatQuotes then
  local quote=normalGenerated(choose(combatLines[db.language][db.level]),db.level)
  local function deliver()
   if not db or not db.enabled or combat() or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then return end
   local inRaid=(IsInRaid and IsInRaid()) or (GetNumRaidMembers and GetNumRaidMembers()>0)
   local inParty=(IsInGroup and IsInGroup()) or (GetNumPartyMembers and GetNumPartyMembers()>0)
   local channel=inRaid and "RAID" or (inParty and "PARTY" or nil)
   if channel and db.channels[channel] and SendChatMessage then
    local ok=pcall(SendChatMessage,quote,channel)
    if not ok then say(quote) end
   else say(quote) end
  end
  if C_Timer and C_Timer.After then C_Timer.After(0.5,deliver) else deliver() end
 end
end
local stateButtons={}
local function updateStatus()
 if not status or not db then return end
 local levelNames={"Leutnant - Lite","Oberst - Full","General - MAX"}
 status:SetText((db.enabled and "|cff70df80ON|r" or "|cffff6666OFF|r").."   |   "..string.upper(db.language).."   |   "..levelNames[db.level].."   |   Titles: "..(db.titles and "ON" or "OFF"))
 for _,entry in ipairs(stateButtons) do
  local active=entry.get()
  local r,g,b
  if entry.toggle then
   if active then r,g,b=.12,.42,.18 else r,g,b=.48,.12,.12 end
   entry.button:SetText(entry.label..(active and ": ON" or ": OFF"))
  else
   if active then r,g,b=.58,.43,.13 else r,g,b=.19,.20,.21 end
   entry.button:SetText(entry.label..(active and " *" or ""))
  end
  entry.fill:SetVertexColor(r,g,b,1)
  local fs=entry.button:GetFontString()
  if fs then
   if entry.toggle and active then fs:SetTextColor(.65,1,.65)
   elseif entry.toggle then fs:SetTextColor(1,.65,.65)
   elseif active then fs:SetTextColor(1,.88,.48)
   else fs:SetTextColor(.78,.78,.78) end
  end
 end
end
local function button(parent,text,x,y,w,action)
 local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
 b:SetWidth(w);b:SetHeight(25);b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
 b:SetText(text)
 b:SetScript("OnClick",function() action();updateStatus() end)
 return b
end
local function stateButton(parent,label,x,y,w,action,get,toggle)
 local b=button(parent,label,x,y,w,action)
 local fill=b:CreateTexture(nil,"ARTWORK")
 fill:SetPoint("TOPLEFT",b,"TOPLEFT",5,-5)
 fill:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-5,5)
 fill:SetTexture("Interface\\Buttons\\WHITE8X8")
 table.insert(stateButtons,{button=b,fill=fill,label=label,get=get,toggle=toggle})
 return b
end
local function makePanel()
 panel=CreateFrame("Frame","NWGeneralSpeakPanel",UIParent,BackdropTemplateMixin and "BackdropTemplate" or nil)
 panel:SetWidth(655);panel:SetHeight(445)
 panel:SetPoint("CENTER",UIParent,"CENTER",0,0)
 panel:SetFrameStrata("DIALOG")
 panel:SetMovable(true);panel:EnableMouse(true)
 panel:RegisterForDrag("LeftButton")
 panel:SetScript("OnDragStart",function(self) self:StartMoving() end)
 panel:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
 if panel.SetBackdrop then
 panel:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=32,insets={left=11,right=12,top=12,bottom=11}})
 panel:SetBackdropColor(.08,.14,.08,.97)
 else
  local bg=panel:CreateTexture(nil,"BACKGROUND")
  bg:SetAllPoints(panel)
  if bg.SetColorTexture then bg:SetColorTexture(.08,.14,.08,.97) else bg:SetTexture(.08,.14,.08,.97) end
 end
 local function ornament(file,x,y,w,h)
  local t=panel:CreateTexture(nil,"ARTWORK")
  t:SetPoint("TOPLEFT",panel,"TOPLEFT",x,y)
  t:SetWidth(w);t:SetHeight(h)
  t:SetTexture("Interface\\AddOns\\NineWorldsGeneralSpeak\\"..file)
 end
 ornament("GeneralCross",12,-12,34,34)
 ornament("GeneralCross",12,-400,30,30)
 ornament("GeneralCross",610,-400,30,30)
 ornament("GeneralEagle",465,-13,94,47)
 local heading=panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
 heading:SetPoint("TOP",panel,"TOP",0,-20)
 heading:SetText("Nine Worlds - GeneralSpeak")
 status=panel:CreateFontString(nil,"OVERLAY","GameFontHighlight")
 status:SetPoint("TOP",heading,"BOTTOM",0,-12)
 stateButton(panel,"Addon",20,-85,105,function() db.enabled=not db.enabled end,function() return db.enabled end,true)
 stateButton(panel,"Svenska",135,-85,95,function() db.language="sv" end,function() return db.language=="sv" end,false)
 stateButton(panel,"English",240,-85,95,function() db.language="en" end,function() return db.language=="en" end,false)
 button(panel,"X",589,-16,42,function() panel:Hide() end)
 stateButton(panel,"Leutnant",20,-125,130,function() db.level=1 end,function() return db.level==1 end,false)
 stateButton(panel,"Oberst",160,-125,130,function() db.level=2 end,function() return db.level==2 end,false)
 stateButton(panel,"General!",300,-125,130,function() db.level=3 end,function() return db.level==3 end,false)
 stateButton(panel,"Titles",20,-165,160,function() db.titles=not db.titles end,function() return db.titles end,true)
 stateButton(panel,"Guild",190,-165,140,function() db.channels.GUILD=not db.channels.GUILD end,function() return db.channels.GUILD end,true)
 stateButton(panel,"Whisper",20,-205,160,function() db.channels.WHISPER=not db.channels.WHISPER end,function() return db.channels.WHISPER end,true)
 button(panel,"Roast",20,-250,130,function() prepareExtra("roast") end)
 button(panel,"Wisdom",160,-250,130,function() prepareExtra("wisdom") end)
 button(panel,"Battle Order",300,-250,130,function() prepareExtra("order") end)
 local combatHeading=panel:CreateFontString(nil,"OVERLAY","GameFontNormal")
 combatHeading:SetPoint("TOPLEFT",panel,"TOPLEFT",20,-290)
 combatHeading:SetText("Post-Combat Settings")
 stateButton(panel,"Combat Quotes",20,-315,195,function() db.combatQuotes=not db.combatQuotes end,function() return db.combatQuotes end,true)
 stateButton(panel,"Victory Salute",225,-315,205,function() db.victorySalute=not db.victorySalute end,function() return db.victorySalute end,true)
 local chance=CreateFrame("Slider","NWGeneralSpeakCombatChance",panel,"OptionsSliderTemplate")
 chance:SetPoint("TOPLEFT",panel,"TOPLEFT",35,-365)
 chance:SetWidth(380);chance:SetHeight(16)
 chance:SetMinMaxValues(0,100);chance:SetValueStep(1)
 local label=_G["NWGeneralSpeakCombatChanceText"]
 local low=_G["NWGeneralSpeakCombatChanceLow"]
 local high=_G["NWGeneralSpeakCombatChanceHigh"]
 if low then low:SetText("0%") end
 if high then high:SetText("100%") end
 chance:SetValue(db.quoteChance)
 if label then label:SetText("Quote / Salute Chance: "..db.quoteChance.."%") end
 chance:SetScript("OnValueChanged",function(self,value)
  local v=math.floor((tonumber(value) or chance:GetValue())+.5)
  db.quoteChance=v
  if label then label:SetText("Quote / Salute Chance: "..v.."%") end
 end)
 local portraitFrame=panel:CreateTexture(nil,"ARTWORK")
 portraitFrame:SetPoint("TOPLEFT",panel,"TOPLEFT",456,-65)
 portraitFrame:SetWidth(154);portraitFrame:SetHeight(246)
 if portraitFrame.SetColorTexture then portraitFrame:SetColorTexture(.55,.45,.25,1) else portraitFrame:SetTexture(.55,.45,.25,1) end
 local portrait=panel:CreateTexture(nil,"OVERLAY")
 portrait:SetPoint("TOPLEFT",portraitFrame,"TOPLEFT",3,-3)
 portrait:SetWidth(148);portrait:SetHeight(240)
 portrait:SetTexture("Interface\\AddOns\\NineWorldsGeneralSpeak\\GeneralPortrait")
 local foot=panel:CreateFontString(nil,"OVERLAY","GameFontDisableSmall")
 foot:SetPoint("BOTTOM",panel,"BOTTOM",0,18)
 foot:SetText("Fictional military humor only   |   Made by Bibeln")
 panel:SetScript("OnShow",updateStatus)
 panel:Hide();updateStatus()
end
local function makeMinimap()
 mini=CreateFrame("Button","NWGeneralSpeakMinimapButton",Minimap)
 mini:SetWidth(30);mini:SetHeight(30)
 mini:SetPoint("TOPLEFT",Minimap,"TOPLEFT",-8,0)
 mini:SetFrameStrata("MEDIUM")
 mini:SetNormalTexture("Interface\\Icons\\INV_Misc_Map_01")
 mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
 mini:RegisterForClicks("LeftButtonUp")
 mini:SetScript("OnClick",function() if panel:IsShown() then panel:Hide() else panel:Show() end end)
 mini:SetScript("OnEnter",function(self)
  GameTooltip:SetOwner(self,"ANCHOR_LEFT")
  GameTooltip:AddLine("GeneralSpeak")
  GameTooltip:AddLine("Left-click: settings",1,1,1)
  GameTooltip:Show()
 end)
 mini:SetScript("OnLeave",function() GameTooltip:Hide() end)
end
local mumbleButton
local mumbleRecent={}
local mumblePools={sv={{"Jag misstänker att min häst har bättre lokalsinne än generalstaben.","Var är min karta? Jag håller ju i den.","En armé marscherar på potatis och kaffe.","Jag borde befordra den där brevlådan.","Min hjälm behöver en egen försörjningslinje.","Vem har tagit min reservpotatis?","Den här fontänen är strategiskt viktig.","Jag väntar på förstärkning från fältköket."},{"Jag har beordrat tredje kompaniet att leta efter min vänstra stövel.","Kartoffeldivisionen behöver en ny kaffemaskin.","Min taktiska reträtt till banken var planerad.","Jag misstänker att duvorna bedriver spaning.","Fältköket har högre prioritet än nästa offensiv.","Jag har begärt en bataljon vatten från stridsmagikern.","Generalstaben har ännu inte godkänt min lunch.","Min häst vägrar följa marschordern."},{"Jag sammankallar hela generalstaben för att utreda vem som åt min potatis.","Sjunde pansardivisionen har tillfälligt omdirigerats till närmaste värdshus.","Jag kräver en fullständig rapport om den försvunna kaffekannan.","Tredje armékåren har säkrat fontänen. Ingen vet varför.","Jag har utnämnt min ryggsäck till självständigt regemente.","Operation Kartoffelsallad kräver ytterligare tre divisioner.","Överkommandot har förbjudit måndagar av taktiska skäl.","Jag har mobiliserat hela manareserven för att öppna en dörr."}},en={{"I suspect my horse has a better sense of direction than headquarters.","Vhere is my map? I am holding it.","An army marches on potatoes and coffee.","I should promote zat mailbox.","My helmet needs its own supply line.","Who has taken my reserve potato?","Zis fountain is strategically important.","I await reinforcements from ze field kitchen."},{"I ordered ze third company to locate my left boot.","Ze Kartoffeldivision needs a new coffee machine.","My tactical retreat to ze bank vas planned.","I suspect ze pigeons are conducting reconnaissance.","Ze field kitchen takes priority over ze next offensive.","I requested a battalion of water from ze battle mage.","High command has yet to approve my lunch.","My horse refuses to follow marching orders."},{"I hereby convene ze entire general staff to investigate who ate my potato.","Ze seventh Panzerdivision has been redirected to ze nearest inn.","I demand a full report on ze missing coffee pot.","Ze third army corps has secured zis fountain. Nobody knows why.","I have appointed my backpack as an independent regiment.","Operation Kartoffelsalat requires three additional divisions.","High command has banned Mondays for tactical reasons.","I mobilized ze entire mana reserve to open a door."}}}
local function makeMumble()
 if mumbleButton then return end
 local b=CreateFrame("Button","NWGeneralSpeakMumble",UIParent)
 mumbleButton=b
 b:SetWidth(36);b:SetHeight(36);b:SetFrameStrata("MEDIUM")
 b:SetMovable(true);b:SetClampedToScreen(true)
 b:RegisterForClicks("LeftButtonUp","RightButtonUp")
 b:RegisterForDrag("LeftButton")
 b:SetNormalTexture("Interface\\Icons\\INV_Misc_Map_01")
 b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
 local pos=db.mumblePosition
 b:SetPoint("CENTER",UIParent,"CENTER",pos and pos.x or 240,pos and pos.y or -120)
 local moving,suppress=false,false
 b:SetScript("OnMouseDown",function(self,button) suppress=(button or arg1)=="LeftButton" and IsAltKeyDown() end)
 b:SetScript("OnDragStart",function()
  if suppress or IsAltKeyDown() then suppress=true;moving=true;b:StartMoving() end
 end)
 b:SetScript("OnDragStop",function()
  if not moving then return end
  moving=false;b:StopMovingOrSizing()
  local x,y=b:GetCenter();local cx,cy=UIParent:GetCenter()
  if x and y and cx and cy then db.mumblePosition={x=x-cx,y=y-cy} end
 end)
 b:SetScript("OnClick",function(self,button)
  if moving or suppress or IsAltKeyDown() or not db.enabled then return end
  local channel,target="SAY",nil
  if (button or arg1)=="RightButton" then
   local box=ChatEdit_GetLastActiveWindow and ChatEdit_GetLastActiveWindow()
   if not box then box=currentChatBox or _G["ChatFrame1EditBox"] end
   channel=box and boxKind(box) or currentChannel
   if channel=="WHISPER" then
    target=box and box.GetAttribute and box:GetAttribute("tellTarget")
    if type(issecretvalue)=="function" and issecretvalue(target) then return end
    if type(target)~="string" or target=="" then say("No whisper target.");return end
   end
  end
  if not db.channels[channel] then return end
  local now=GetTime()
  local available={}
  for _,line in ipairs(mumblePools[db.language][db.level]) do
   if not mumbleRecent[line] or now-mumbleRecent[line]>=300 then table.insert(available,line) end
  end
  if table.getn(available)==0 then say("Even ze General needs a moment of silence.");return end
  local line=choose(available)
  if type(SendChatMessage)=="function" then
   mumbleRecent[line]=now
   SendChatMessage(line,channel,nil,target)
  end
 end)
 b:SetScript("OnEnter",function()
  GameTooltip:SetOwner(b,"ANCHOR_RIGHT");GameTooltip:SetText("General's Mumblings")
  GameTooltip:AddLine("Left click: SAY",1,1,1)
  GameTooltip:AddLine("Right click: Last used chat",1,1,1)
  GameTooltip:AddLine("ALT + left drag: Move button",1,1,1)
  GameTooltip:Show()
 end)
 b:SetScript("OnLeave",function() GameTooltip:Hide() end)
 if db.mumbleVisible==false then b:Hide() end
end
local function initialize()
 if db then return end
 if type(NWGeneralSpeakDB)~="table" then NWGeneralSpeakDB={} end
 db=NWGeneralSpeakDB;copy(db,defaults)
 makePanel();makeMinimap();makeMumble()
 installHooks()
 requestGuild()
 say("v0.1.0 ready! /general or /gs help. ACHTUNG!")
end
SLASH_NWGENERAL1="/general"
SLASH_NWGENERAL2="/gs"
SlashCmdList["NWGENERAL"]=function(msg)
 initialize()
 local command,rest=string.match(msg or "","^(%S+)%s*(.-)%s*$")
 command=command and string.lower(command) or ""
 if command=="on" then db.enabled=true
 elseif command=="off" then db.enabled=false
 elseif command=="sv" or command=="en" then db.language=command
 elseif command=="lite" then db.level=1
 elseif command=="full" then db.level=2
 elseif command=="max" then db.level=3
 elseif command=="mumble" then
  db.mumbleVisible=not mumbleButton:IsShown()
  if db.mumbleVisible then mumbleButton:Show() else mumbleButton:Hide() end
 elseif command=="titles" then db.titles=not db.titles
 elseif command=="channel" then
  local channel=string.upper(rest or "")
  if db.channels[channel]~=nil then db.channels[channel]=not db.channels[channel];say(channel.." "..tostring(db.channels[channel])) end
 elseif command=="debug" then
  say("Hooks: "..table.getn(wrapped).." | Combat: "..tostring(combat()).." | Enabled: "..tostring(db.enabled))
  for k,v in pairs(db.channels) do say(k..": "..tostring(v)) end
 elseif command=="guildscan" then lastGuildRequest=-60;requestGuild();scanNames();local n=0;for _ in pairs(guildNames) do n=n+1 end;say(n.." guild members cached | Titles: "..tostring(db.titles).." | Guild: "..tostring(db.channels.GUILD))
 elseif command=="test" then say(translate(rest~="" and rest or "hej Bibeln"))
 elseif command=="roast" or command=="wisdom" or command=="order" then prepareExtra(command)
 elseif command=="help" then
  say("/gs on|off|sv|en|lite|full|max|titles")
  say("/gs channel guild | /gs channel whisper | /gs guildscan")
  say("/gs roast | wisdom | order | mumble | test <text>")
 else if panel:IsShown() then panel:Hide() else panel:Show() end end
 updateStatus()
end
addon:RegisterEvent("VARIABLES_LOADED")
addon:RegisterEvent("PLAYER_ENTERING_WORLD")
addon:RegisterEvent("PLAYER_REGEN_DISABLED")
addon:RegisterEvent("PLAYER_REGEN_ENABLED")
addon:RegisterEvent("GUILD_ROSTER_UPDATE")
pcall(addon.RegisterEvent,addon,"ENCOUNTER_START")
pcall(addon.RegisterEvent,addon,"ENCOUNTER_END")
addon:SetScript("OnEvent",function(self,evt)
 local e=evt or event
 if e=="VARIABLES_LOADED" or e=="PLAYER_ENTERING_WORLD" then initialize();installHooks()
 elseif e=="ENCOUNTER_START" then encounterPaused=true
 elseif e=="ENCOUNTER_END" then encounterPaused=false;installHooks()
 elseif e=="PLAYER_REGEN_DISABLED" then paused=true;removeHooks()
 elseif e=="PLAYER_REGEN_ENABLED" then paused=false;installHooks();postCombat()
 elseif e=="GUILD_ROSTER_UPDATE" then if db then scanNames() end end
end)
