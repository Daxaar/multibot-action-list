-- Lua 5.1 simulated WoW frames/events for compact-window lifecycle.
local frames, all = {}, {}
local function noop() end
local function widget(name)
    local w={scripts={},events={},shown=true,left=400,top=600,width=180,checked=false}
    local methods={}
    function methods:SetScript(event,fn) self.scripts[event]=fn end
    function methods:RegisterEvent(event) self.events[event]=true end
    function methods:UnregisterEvent(event) self.events[event]=nil end
    function methods:Show() self.shown=true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
    function methods:Hide() self.shown=false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
    function methods:IsShown() return self.shown end
    function methods:SetPoint(...) self.point={...} end
    function methods:ClearAllPoints() self.point=nil end
    function methods:SetFrameStrata(v) self.strata=v end
    function methods:SetWidth(v) self.width=v end
    function methods:SetSize(width,height) self.width,self.height=width,height end
    function methods:GetWidth() return self.width end
    function methods:SetText(v) self.text=v end
    function methods:GetText() return rawget(self,"text") or "" end
    function methods:ClearFocus() if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end end
    function methods:GetLeft() return self.left end
    function methods:GetTop() return self.top end
    function methods:GetBottom() return 0 end
    function methods:SetChecked(v) self.checked=v end
    function methods:GetChecked() return self.checked end
    function methods:CreateFontString() local child=widget();child.parent=self;return child end
    function methods:CreateTexture() return widget() end
    setmetatable(w,{__index=function(_,k) return methods[k] or noop end})
    if name then frames[name]=w;_G[name]=w end
    all[#all+1]=w
    return w
end
function CreateFrame(_,name,parent,template) local w=widget(name);w.parent=parent;w.template=template;if name=="MultiBotActionListScroll" then widget(name.."ScrollBar") end;return w end
UIParent=widget("UIParent"); UIParent.left=0
GameTooltip=widget("GameTooltip")
StaticPopupDialogs={}; StaticPopup_Hide=noop; StaticPopup_Show=noop
SlashCmdList={}; InterfaceOptions_AddCategory=noop; InterfaceOptionsFrame_OpenToCategory=noop
function hooksecurefunc(o, name, callback) local old=o[name]; o[name]=function(...) if old then old(...) end;callback(...) end end
local names={}; function GetNumPartyMembers() return #names end
function GetNumRaidMembers() return 0 end
function UnitName(u) if u=="player" then return "Me" end;return names[tonumber(u:match("%d+"))] end
function UnitIsConnected() return true end; function UnitIsUnit(a,b) return a==b end
function UnitClass() return "Mage","MAGE" end; function UnitHealthMax() return 100 end; function UnitHealth() return 70 end
function UnitLevel() return 20 end
function UnitExists() return false end; function GetTime() return 100 end
function wipe(t) for k in pairs(t) do t[k]=nil end end
RAID_CLASS_COLORS={MAGE={r=0,g=1,b=1}}; DEFAULT_CHAT_FRAME=widget(); UNKNOWNOBJECT="Unknown"
local timers, requests = {}, 0
MultiBot={bridge={connected=true,roster={},states={pin={combat="dps"}}},Comm={ApplyRosterPayload=function() end}}
function MultiBot.TimerAfter(_, callback) timers[#timers+1]=callback end
function MultiBot.Comm.RequestRoster() requests=requests+1 end
local function tick()
    local pending=timers;timers={}
    for _,callback in ipairs(pending) do callback() end
end
MultiBotActionListSettings={dockPosition={x=222,y=333}}
assert(loadfile("MultiBotActionList.lua"))()
local dock=frames.MultiBotCompactRoster; local main=frames.MultiBotActionListFrame
local function event(name) for _,w in ipairs(all) do if w.events[name] and w.scripts.OnEvent then w.scripts.OnEvent(w,name) end end end
local function command(name) SlashCmdList[name]() end
names={"Human"};event("PLAYER_ENTERING_WORLD");assert(not dock:IsShown())
tick();tick();assert(requests==2 and not dock:IsShown())
names={"Dax"};event("PARTY_MEMBERS_CHANGED");assert(not dock:IsShown())
MultiBot.bridge.roster={{name="Dax"}};MultiBot.Comm.ApplyRosterPayload();assert(dock:IsShown());assert(dock.point[4]==222 and dock.point[5]==333);assert(MultiBotActionListLayout.roster.x==222 and MultiBotActionListLayout.roster.y==333)
command("MULTIBOTACTIONLISTCOMMANDS");assert(dock:IsShown() and main:IsShown() and main.strata=="BACKGROUND")
-- Drag the distinct compact window, then the roster, preserving separate account coordinates.
for _,w in ipairs(all) do if w.scripts.OnDragStop then w.scripts.OnDragStop() end end
assert(MultiBotActionListLayout.commands and MultiBotActionListLayout.roster)
assert(MultiBotActionListLayout.commands.x==400 and MultiBotActionListLayout.roster.y==600)
command("MULTIBOTACTIONLISTCOMMANDS");assert(dock:IsShown() and not main:IsShown())
command("MULTIBOTACTIONLISTROSTER");assert(not dock:IsShown());MultiBot.Comm.ApplyRosterPayload();assert(not dock:IsShown())
names={"Dax","Pin"};event("PARTY_MEMBERS_CHANGED");assert(not dock:IsShown())
tick();assert(requests==3)
MultiBot.bridge.roster={{name="Dax"},{name="Pin"}};MultiBot.Comm.ApplyRosterPayload()
assert(dock:IsShown());tick();assert(requests==3)
local options=frames.MultiBotActionListOptions
local inputs,levelCheck = {},nil
for _,w in ipairs(all) do
    if w.parent==options and w.template=="InputBoxTemplate" then inputs[#inputs+1]=w end
    if w:GetText()=="Show level next to roster role" then levelCheck=w.point[2] end
end
options:Show()
assert(inputs[1]:GetText()=="104" and inputs[2]:GetText()=="22")
inputs[1]:SetText("150");inputs[1].scripts.OnEnterPressed(inputs[1])
inputs[2]:SetText("32");inputs[2].scripts.OnEditFocusLost(inputs[2])
assert(MultiBotActionListSettings.healthBarWidth==150 and MultiBotActionListSettings.healthBarHeight==32)
assert(dock.width==230 and dock.height==91)
levelCheck:SetChecked(true);levelCheck.scripts.OnClick(levelCheck)
local function findLabel(text)
    for _,w in ipairs(all) do if w:GetText()==text then return w end end
end
local pin=findLabel("Pin (D:20)")
assert(pin and pin.parent.width==150 and pin.parent.height==32)
levelCheck:SetChecked(false);levelCheck.scripts.OnClick(levelCheck)
assert(pin:GetText()=="Pin (D)")
inputs[1]:SetText("");inputs[1].scripts.OnEditFocusLost(inputs[1])
assert(inputs[1]:GetText()=="150")
names={};event("PARTY_MEMBERS_CHANGED");assert(not dock:IsShown())
MultiBotActionListSettings.autoRoster=false;names={"Dax"};event("PARTY_MEMBERS_CHANGED");assert(not dock:IsShown())
command("MULTIBOTACTIONLISTROSTER");assert(dock:IsShown());MultiBotActionListSettings.keepCompactTogether=false;command("MULTIBOTACTIONLISTCOMMANDS");assert(main:IsShown() and not dock:IsShown())
-- Simulate another character logging in with a different legacy position and the same account data.
MultiBotActionListSettings={dockPosition={x=999,y=999}}; names={"Dax"}
assert(loadfile("MultiBotActionList.lua"))()
local second=frames.MultiBotCompactRoster; command("MULTIBOTACTIONLISTROSTER")
assert(second.point[4]==400 and second.point[5]==600)
command("MULTIBOTACTIONLISTCOMMANDS");assert(frames.MultiBotActionListFrame.point[4]==400 and frames.MultiBotActionListFrame.point[5]==600)
assert(frames.MultiBotActionListFrame.strata=="BACKGROUND"); SlashCmdList.MULTIBOTACTIONLIST("Dax"); assert(frames.MultiBotActionListFrame.strata=="DIALOG")
print("Compact roster lifecycle, positions and strata tests passed")
