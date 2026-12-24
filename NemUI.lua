local addonName, NemUI = ...

NemUI.name = addonName
NemUI.version = "0.1.0-dev"
NemUI.initialized = false

local PREFIX = "|cff9d8bffNemUI|r: "

function NemUI:Print(message)
    print(PREFIX .. message)
end

function NemUI:Initialize()
    if self.initialized then
        return
    end

    -- SavedVariables are available after this addon's ADDON_LOADED event.
    if type(NemUIDB) ~= "table" then
        NemUIDB = {}
    end

    if NemUIDB.schemaVersion == nil then
        NemUIDB.schemaVersion = 1
    end

    self.db = NemUIDB
    self.initialized = true
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(self, event, loadedAddonName)
    if loadedAddonName ~= addonName then
        return
    end

    NemUI:Initialize()
    self:UnregisterEvent("ADDON_LOADED")
end)

SLASH_NEMUI1 = "/nemui"
SlashCmdList["NEMUI"] = function(message)
    local command = (message or ""):match("^%s*(%S*)"):lower()

    if command == "" or command == "status" then
        local state = NemUI.initialized and "loaded" or "waiting to initialize"
        NemUI:Print("v" .. NemUI.version .. " - " .. state .. ".")
        NemUI:Print("Foundation only. Feature modules are planned in ROADMAP.md.")
    elseif command == "version" then
        NemUI:Print("v" .. NemUI.version)
    elseif command == "help" then
        NemUI:Print("Commands: /nemui, /nemui status, /nemui version, /nemui help.")
    else
        NemUI:Print("Unknown command. Type /nemui help for available commands.")
    end
end
