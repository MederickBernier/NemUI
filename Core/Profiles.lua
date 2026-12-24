local _, NemUI = ...
local Profiles = {schemaVersion = 2}
NemUI.Profiles = Profiles
local scopes = {account = true, character = true, specialization = true}
local function integrateReplacements(layer)
    for id,key in pairs({bags="nativeRouting",character="nativeRouting",tracker="hideBlizzard"}) do
        local entry=layer.modules and layer.modules[id]
        if entry and entry.options then entry.options[key]=true end
    end
end

function Profiles:ValidateData(data)
    if type(data) ~= "table" then return false, "Profile settings must be a table." end
    if data.general ~= nil then
        if type(data.general) ~= "table" then return false, "Invalid general settings." end
        local general = data.general
        local scale = general.windowScale
        if scale ~= nil and (type(scale) ~= "number" or scale ~= scale or scale < 0.75 or scale > 1.25) then
            return false, "Window scale must be between 75% and 125%."
        end
        if general.accent ~= nil and not NemUI.themes[general.accent] then return false, "Invalid accent color." end
    end
    if data.modules ~= nil then
        if type(data.modules) ~= "table" then return false, "Invalid module settings." end
        for id, entry in pairs(data.modules) do
            if type(id) ~= "string" or type(entry) ~= "table" then return false, "Invalid module entry." end
            if entry.enabled ~= nil and type(entry.enabled) ~= "boolean" then return false, "Invalid module switch." end
            if entry.options ~= nil then
                if type(entry.options) ~= "table" then return false, "Invalid module options." end
                local module = NemUI.Modules.registry[id]
                if module then
                    for key, default in pairs(module.defaults or {}) do
                        local value = entry.options[key]
                        if value ~= nil and type(value) ~= type(default) then return false, "Invalid " .. id .. " option: " .. key end
                    end
                    if module.ValidateOptions then
                        local options = NemUI:Merge(NemUI:Copy(module.defaults or {}), entry.options)
                        local valid, err = module:ValidateOptions(options)
                        if not valid then return false, err or ("Invalid " .. id .. " options.") end
                    end
                end
            end
        end
    end
    return true
end

local function ensureTable(parent, key)
    if parent[key] == nil then parent[key] = {} end
    if type(parent[key]) ~= "table" then error("Invalid saved " .. key .. " data; original database was retained.") end
    return parent[key]
end

function Profiles:InitializeDatabase()
    local ok, result = pcall(function()
        if NemUIDB ~= nil and type(NemUIDB) ~= "table" then error("Saved database is not a table; it was not overwritten.") end
        local db = NemUI:Copy(NemUIDB or {})
        local version = db.schemaVersion or 1
        if type(version) ~= "number" or version < 1 or version % 1 ~= 0 then error("Invalid database version.") end
        if version > self.schemaVersion then error("Database is from a newer NemUI version; it was not overwritten.") end
        -- v1 held only schemaVersion. Retain any extra fields when introducing v2.
        ensureTable(db, "profiles")
        ensureTable(db, "characters")
        if db.profiles.Default == nil then db.profiles.Default = {} end
        for name, profile in pairs(db.profiles) do
            if type(name) ~= "string" or type(profile) ~= "table" then error("Invalid saved profile.") end
            ensureTable(profile, "general")
            ensureTable(profile, "modules")
            local valid, err = self:ValidateData(profile)
            if not valid then error(err) end
        end
        for _, character in pairs(db.characters) do
            if type(character) ~= "table" then error("Invalid saved character record.") end
            local overrides = ensureTable(character, "overrides")
            for _, layers in pairs(overrides) do
                if type(layers) ~= "table" then error("Invalid override record.") end
                local valid, err = self:ValidateData(ensureTable(layers, "character"))
                if not valid then error(err) end
                for _, settings in pairs(ensureTable(layers, "specializations")) do
                    valid, err = self:ValidateData(settings)
                    if not valid then error(err) end
                end
            end
        end
        local replacementVersion=db.nativeReplacementVersion or 0
        if type(replacementVersion) ~= "number" or replacementVersion % 1 ~= 0 or replacementVersion < 0 or replacementVersion > 1 then
            error("Invalid or newer native-replacement settings; original database was retained.")
        end
        if replacementVersion < 1 then
            for _,profile in pairs(db.profiles) do integrateReplacements(profile) end
            for _,character in pairs(db.characters) do
                for _,layers in pairs(character.overrides) do
                    integrateReplacements(layers.character)
                    for _,settings in pairs(layers.specializations) do integrateReplacements(settings) end
                end
            end
            db.nativeReplacementVersion=1
        end
        db.schemaVersion = self.schemaVersion
        return db
    end)
    if not ok then return false, result end
    NemUIDB = result
    NemUI.db = result
    return true
end

function Profiles:RefreshContext()
    local name, realm = UnitFullName("player")
    if not name or name == "" then return false, "Player identity is not available yet." end
    realm = (realm and realm ~= "" and realm) or GetNormalizedRealmName()
    if not realm or realm == "" then return false, "Player realm is not available yet." end
    local specID, specName
    local api = C_SpecializationInfo
    local index = api and api.GetSpecialization and api.GetSpecialization()
    if index and api.GetSpecializationInfo then specID, specName = api.GetSpecializationInfo(index) end
    if specID == 0 then specID, specName = nil, nil end
    local context = {characterKey = name .. "-" .. realm, characterName = name, specID = specID, specName = specName}
    local characters = NemUI.db.characters
    local character = characters[context.characterKey]
    if type(character) ~= "table" then
        if character ~= nil then return false, "Invalid saved character record." end
        character = {profileName = "Default", scope = "account", overrides = {}}
        characters[context.characterKey] = character
    end
    if type(character.overrides) ~= "table" then character.overrides = {} end
    if not scopes[character.scope] then character.scope = "account" end
    if not NemUI.db.profiles[character.profileName] then character.profileName = "Default" end
    self.character = character
    self.context = context
    return true
end

function Profiles:GetDefaults()
    local defaults = {general = {windowScale = 1, accent = "violet"}, modules = {}}
    for id, module in pairs(NemUI.Modules.registry) do
        defaults.modules[id] = {enabled = module.defaultEnabled == true, options = NemUI:Copy(module.defaults or {})}
    end
    return defaults
end

function Profiles:GetOverrides(create)
    local all = self.character.overrides
    local name = self.character.profileName
    if not all[name] and create then all[name] = {character = {}, specializations = {}} end
    return all[name]
end

function Profiles:Resolve()
    local result = self:GetDefaults()
    NemUI:Merge(result, NemUI.db.profiles[self.character.profileName])
    local overrides = self:GetOverrides(false)
    local scope = self.character.scope
    if overrides and scope ~= "account" then
        NemUI:Merge(result, overrides.character)
        if scope == "specialization" and self.context.specID then
            NemUI:Merge(result, (overrides.specializations or {})[tostring(self.context.specID)])
        end
    end
    return result
end

function Profiles:GetLayer()
    if self.character.scope == "account" then return NemUI.db.profiles[self.character.profileName] end
    local overrides = self:GetOverrides(true)
    overrides.character = overrides.character or {}
    overrides.specializations = overrides.specializations or {}
    if self.character.scope == "character" then return overrides.character end
    local specID = self.context.specID
    if not specID then return nil, "No specialization is available yet." end
    local key = tostring(specID)
    overrides.specializations[key] = overrides.specializations[key] or {}
    return overrides.specializations[key]
end

function Profiles:GetSummary()
    local context = self.context
    return self.character.profileName .. " / " .. self.character.scope .. " / " .. context.characterKey
        .. (context.specName and " / " .. context.specName or "")
end

function Profiles:List()
    local names = {}
    for name in pairs(NemUI.db.profiles) do names[#names + 1] = name end
    table.sort(names)
    return names
end

function Profiles:CheckName(name)
    if type(name) ~= "string" then return nil, "Enter a profile name." end
    name = name:match("^%s*(.-)%s*$")
    if #name < 1 or #name > 48 or name:find("[%c|]") then return nil, "Use 1-48 bytes without control characters or |." end
    if NemUI.db.profiles[name] then return nil, "A profile with that name already exists." end
    return name
end

function Profiles:Select(name)
    local ok, err = NemUI:CanEdit()
    if not ok then return false, err end
    if not NemUI.db.profiles[name] then return false, "Profile not found." end
    self.character.profileName = name
    NemUI:ApplyProfile("profile-selected")
    return true
end

function Profiles:Create(name, copyActive)
    local ok, err = NemUI:CanEdit()
    if not ok then return false, err end
    name, err = self:CheckName(name)
    if not name then return false, err end
    NemUI.db.profiles[name] = copyActive and NemUI:Copy(NemUI.profile) or {general = {}, modules = {}}
    return self:Select(name)
end

function Profiles:SetScope(scope)
    local ok, err = NemUI:CanEdit()
    if not ok then return false, err end
    if not scopes[scope] then return false, "Unknown profile scope." end
    if scope == "specialization" and not self.context.specID then return false, "Choose a specialization first." end
    self.character.scope = scope
    NemUI:ApplyProfile("scope-change")
    return true
end

function Profiles:Write(section, key, value)
    local ok, err = NemUI:CanEdit()
    if not ok then return false, err end
    local layer
    layer, err = self:GetLayer()
    if not layer then return false, err end
    layer[section] = layer[section] or {}
    layer[section][key] = NemUI:Copy(value)
    NemUI:ApplyProfile("setting-change")
    return true
end

function Profiles:SetGeneral(key, value)
    if key == "windowScale" then
        if type(value) ~= "number" or value ~= value or value < 0.75 or value > 1.25 then return false, "Window scale must be between 75% and 125%." end
    elseif key == "accent" then
        if not NemUI.themes[value] then return false, "Unknown accent color." end
    else
        return false, "Unknown general setting."
    end
    return self:Write("general", key, value)
end

function Profiles:SetModuleEnabled(id, enabled)
    if not NemUI.Modules.registry[id] or type(enabled) ~= "boolean" then return false, "Invalid module setting." end
    local ok, err = NemUI:CanEdit()
    if not ok then return false, err end
    local layer
    layer, err = self:GetLayer()
    if not layer then return false, err end
    layer.modules = layer.modules or {}
    layer.modules[id] = layer.modules[id] or {}
    layer.modules[id].enabled = enabled
    NemUI:ApplyProfile("module-toggle")
    return true
end

function Profiles:SetModuleOption(id, key, value)
    return self:SetModuleOptions(id, {[key] = value})
end

-- Write related changes atomically, preserving sparse nested overrides.
function Profiles:SetModuleOptions(id, patch)
    local ok, err = NemUI:CanEdit()
    if not ok then return false, err end
    local module = NemUI.Modules.registry[id]
    if not module or type(patch) ~= "table" then return false, "Unknown module options." end
    for key, value in pairs(patch) do
        if not module.defaults or module.defaults[key] == nil then return false, "Unknown module option." end
        if type(value) ~= type(module.defaults[key]) then return false, "Invalid module option type." end
        if type(value) == "number" and not NemUI:IsPlainNumber(value) then return false, "Invalid module number." end
    end
    if module.ValidateOptions then
        local options = NemUI:Copy(NemUI.profile.modules[id].options)
        NemUI:Merge(options, patch)
        local valid, validationError = module:ValidateOptions(options)
        if not valid then return false, validationError end
    end
    local layer
    layer, err = self:GetLayer()
    if not layer then return false, err end
    layer.modules = layer.modules or {}
    layer.modules[id] = layer.modules[id] or {}
    local entry = layer.modules[id]
    entry.options = entry.options or {}
    NemUI:Merge(entry.options, patch)
    NemUI:ApplyModuleOptions(id)
    return true
end

function Profiles:ResetScope(moduleID)
    local ok, err = NemUI:CanEdit()
    if not ok then return false, err end
    local layer
    layer, err = self:GetLayer()
    if not layer then return false, err end
    if moduleID then
        if not NemUI.Modules.registry[moduleID] then return false, "Unknown module." end
        if layer.modules then layer.modules[moduleID] = nil end
    else
        for key in pairs(layer) do layer[key] = nil end
    end
    NemUI:ApplyProfile("scope-reset")
    return true
end

function Profiles:Export()
    return NemUI.Codec:Encode({format = 1, nativeReplacementVersion = 1, profile = NemUI:Copy(NemUI.profile)})
end

function Profiles:Import(name, text)
    local ok, err = NemUI:CanEdit()
    if not ok then return false, err end
    name, err = self:CheckName(name)
    if not name then return false, err end
    local payload
    payload, err = NemUI.Codec:Decode(text)
    if not payload then return false, err end
    if type(payload) ~= "table" or payload.format ~= 1 or type(payload.profile) ~= "table" then return false, "Unsupported profile format." end
    local data = payload.profile
    if type(data.general) ~= "table" or type(data.modules) ~= "table" then return false, "Missing profile settings." end
    local valid, validationError = self:ValidateData(data)
    if not valid then return false, validationError end
    local replacementVersion=payload.nativeReplacementVersion or 0
    if type(replacementVersion) ~= "number" or replacementVersion % 1 ~= 0 or replacementVersion < 0 or replacementVersion > 1 then
        return false,"Invalid or newer native-replacement profile format."
    end
    if replacementVersion < 1 then integrateReplacements(data) end
    NemUI.db.profiles[name] = NemUI:Copy(data)
    return self:Select(name)
end
