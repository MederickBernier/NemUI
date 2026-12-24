local _, NemUI = ...
local UI = {}
NemUI.QuestUI=UI
local backdrop={bgFile="Interface/Buttons/WHITE8X8",edgeFile="Interface/Buttons/WHITE8X8",edgeSize=1}

function UI:Text(parent,value,x,y,width,font)
    local label=parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlight")
    label:SetPoint("TOPLEFT",x,y)
    label:SetWidth(width)
    label:SetJustifyH("LEFT"); label:SetJustifyV("TOP"); label:SetWordWrap(true)
    label:SetText(value or "")
    return label
end

function UI:Theme()
    return NemUI.themes[NemUI.profile.general.accent] or NemUI.themes.violet
end

function UI:Button(parent,label,x,y,width,callback)
    local button=CreateFrame("Button",nil,parent,"BackdropTemplate")
    button:SetPoint("TOPLEFT",x,y); button:SetSize(width,26)
    button:SetBackdrop(backdrop); button:SetBackdropColor(0.075,0.09,0.14,0.98)
    button:SetBackdropBorderColor(0.22,0.24,0.32,1)
    button.label=button:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    button.label:SetWidth(width-10); button.label:SetWordWrap(false)
    button.label:SetPoint("CENTER"); button.label:SetText(label)
    button:SetScript("OnClick",function()
        local ok,result,err=NemUI:SafeCall(callback)
        if not ok then NemUI:ReportError("quest interface",result)
        elseif result == false then NemUI:Print(err or "That action is unavailable.") end
    end)
    return button
end

function UI:Panel(module,name,title)
    local frame=module:TrackFrame(CreateFrame("Frame",name,UIParent,"BackdropTemplate"))
    frame:Hide(); frame:SetFrameStrata("MEDIUM"); frame:SetClampedToScreen(true)
    frame:SetMovable(true); frame:EnableMouse(true); frame:SetBackdrop(backdrop)
    frame:SetBackdropColor(0.035,0.045,0.07,0.94)
    frame.title=self:Text(frame,title,12,-10,260,"GameFontNormal")
    frame.drag=CreateFrame("Frame",nil,frame)
    frame.drag:SetPoint("TOPLEFT",0,0); frame.drag:SetHeight(32); frame.drag:SetWidth(260)
    frame.drag:EnableMouse(true); frame.drag:RegisterForDrag("LeftButton")
    frame.drag:SetScript("OnDragStart",function()
        if not NemUI:IsInCombat() and not module:GetOptions().locked then frame:StartMoving() end
    end)
    frame.drag:SetScript("OnDragStop",function()
        frame:StopMovingOrSizing()
        if NemUI:IsInCombat() then NemUI.Layout.pending=true; return end
        local x,y=NemUI.Layout:ReadPosition(frame,module:GetOptions().respectPanels)
        local ok,err=NemUI.Profiles:SetModuleOptions(module.id,{x=x,y=y})
        if not ok then NemUI:Print(err) end
    end)
    return frame
end

function UI:Scroll(parent,top)
    local scroll=CreateFrame("ScrollFrame",nil,parent,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",10,-top)
    local child=CreateFrame("Frame",nil,scroll)
    child:SetSize(300,1); scroll:SetScrollChild(child)
    return scroll,child
end

function UI:QuestRow(parent)
    local row=CreateFrame("Button",nil,parent,"BackdropTemplate")
    row:RegisterForClicks("LeftButtonUp","RightButtonUp")
    row:SetBackdrop(backdrop); row:SetBackdropColor(0.065,0.075,0.11,0.8)
    row:SetBackdropBorderColor(0.12,0.14,0.20,1)
    row.title=self:Text(row,"",8,-7,280,"GameFontNormal")
    row.body=self:Text(row,"",8,-29,280,"GameFontHighlightSmall")
    row.barBG=row:CreateTexture(nil,"BACKGROUND")
    row.barBG:SetColorTexture(0.12,0.14,0.20,1)
    row.barFill=row:CreateTexture(nil,"ARTWORK")
    row.barFill:SetColorTexture(0.62,0.55,1,1)
    row:SetScript("OnClick",function(_,button)
        if row.header then row.onHeader(row.header.key)
        elseif row.record then NemUI.Quests:Click(row.record.questID,button) end
    end)
    row:SetScript("OnEnter",function()
        if row.record then NemUI.Quests:Tooltip(row,row.record) end
    end)
    row:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return row
end

function UI:RenderTrackerRow(row,entry,width,fontSize,onHeader)
    row:SetWidth(width)
    row.header,row.record,row.onHeader=entry.header and entry or nil,entry.record,onHeader
    row.title:SetWidth(width-18); row.body:SetWidth(width-18)
    local font,_,flags=row.title:GetFont()
    row.title:SetFont(font,fontSize,flags)
    row.body:SetFont(font,math.max(10,fontSize-1),flags)
    local theme=self:Theme()
    if entry.header then
        row.title:SetText((entry.collapsed and "+ " or "- ") .. entry.title .. " (" .. entry.count .. ")")
        row.title:SetTextColor(theme.r,theme.g,theme.b)
        row.body:SetText(""); row.barBG:Hide(); row.barFill:Hide()
        row:SetHeight(28); return 28
    end
    local record=entry.record
    row.title:SetText((record.superTracked and "> " or "") .. record.title)
    row.title:SetTextColor(record.complete and 0.45 or (record.superTracked and theme.r or 0.95),record.complete and 0.9 or (record.superTracked and theme.g or 0.90),record.complete and 0.55 or (record.superTracked and theme.b or 0.75))
    local lines={}
    if record.complete then lines[#lines+1]="|cff77dd88Ready to turn in|r" end
    for i,objective in ipairs(record.objectives) do
        if i > 12 then lines[#lines+1]="More objectives: open quest details"; break end
        lines[#lines+1]=(objective.finished and "|cff77dd88" or "") .. "- " .. objective.text .. (objective.finished and "|r" or "")
    end
    if #lines == 0 then lines[1]="Open the map for quest details" end
    if record.isWorld then lines[#lines+1]=NemUI.Quests:TimeText(record) end
    local titleHeight=math.max(fontSize,row.title:GetStringHeight())
    row.body:ClearAllPoints(); row.body:SetPoint("TOPLEFT",8,-titleHeight-12)
    row.body:SetText(table.concat(lines,"\n"))
    local height=titleHeight+math.max(12,row.body:GetStringHeight())+24
    row.barBG:ClearAllPoints(); row.barBG:SetPoint("BOTTOMLEFT",8,5); row.barBG:SetSize(width-16,3)
    row.barFill:ClearAllPoints(); row.barFill:SetPoint("BOTTOMLEFT",8,5); row.barFill:SetSize(math.max(1,(width-16)*(record.progress or 0)),3)
    row.barFill:SetColorTexture(theme.r,theme.g,theme.b,1)
    row.barBG:SetShown(record.progress ~= nil); row.barFill:SetShown(record.progress ~= nil and record.progress > 0)
    row:SetHeight(height)
    return height
end

function UI:Fit(module,frame)
    local options=module:GetOptions()
    local _,_,width,height=NemUI.Layout:GetBounds(options.respectPanels)
    frame:SetSize(math.max(260,math.min(options.width,width-12)),math.max(180,math.min(options.height,height-12)))
    frame.drag:SetWidth(frame:GetWidth()-56)
    local theme=self:Theme()
    frame:SetBackdropBorderColor(theme.r,theme.g,theme.b,0.7)
    frame.title:SetTextColor(theme.r,theme.g,theme.b)
    NemUI.Layout:Place(frame,options.x,options.y,options.respectPanels)
end

function UI:HideTooltip(module)
    if GameTooltip:IsOwned(module.window) then GameTooltip:Hide(); return end
    for _,row in ipairs(module.rows or {}) do
        if GameTooltip:IsOwned(row) then GameTooltip:Hide(); return end
    end
end
