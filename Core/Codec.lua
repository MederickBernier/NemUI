local _, NemUI = ...
local Codec = {}
NemUI.Codec = Codec

-- A bounded, data-only format. Imports never execute Lua or deserialize functions.
local PREFIX, MAX_BYTES, MAX_ITEMS, MAX_DEPTH = "NEMUI1:", 65536, 2048, 12

function Codec:Encode(value)
    local seen, entries = {}, 0
    local function encode(entry, depth)
        if depth > MAX_DEPTH then error("Profile nesting is too deep.") end
        local kind = type(entry)
        if kind == "string" then
            if #entry > MAX_BYTES then error("Profile string is too large.") end
            return "s" .. #entry .. ":" .. entry
        end
        if kind == "boolean" then return entry and "b1" or "b0" end
        if kind == "number" then
            if entry ~= entry or entry == math.huge or entry == -math.huge then error("Invalid profile number.") end
            return "n" .. string.format("%.17g", entry) .. ";"
        end
        if kind ~= "table" or getmetatable(entry) then error("Unsupported profile data.") end
        if seen[entry] then error("Profile data contains a cycle.") end
        seen[entry] = true
        local keys = {}
        for key in pairs(entry) do
            if type(key) ~= "string" and type(key) ~= "number" then error("Invalid profile key.") end
            keys[#keys + 1] = key
        end
        table.sort(keys, function(a, b)
            if type(a) == type(b) then return a < b end
            return type(a) < type(b)
        end)
        entries = entries + #keys
        if entries > MAX_ITEMS then error("Profile contains too many entries.") end
        local parts = {"t", tostring(#keys), ":"}
        for _, key in ipairs(keys) do
            parts[#parts + 1] = encode(key, depth + 1)
            parts[#parts + 1] = encode(entry[key], depth + 1)
        end
        seen[entry] = nil
        return table.concat(parts)
    end
    local ok, result = pcall(encode, value, 0)
    if not ok then return nil, result end
    result = PREFIX .. result
    if #result > MAX_BYTES then return nil, "Profile is too large to export." end
    return result
end

function Codec:Decode(text)
    if type(text) ~= "string" then return nil, "Paste a NemUI profile first." end
    text = text:match("^%s*(.-)%s*$")
    if #text > MAX_BYTES then return nil, "Profile exceeds the 64 KB limit." end
    if text:sub(1, #PREFIX) ~= PREFIX then return nil, "Not a supported NemUI profile string." end
    local position, entries = #PREFIX + 1, 0
    local function readLength()
        local finish = text:find(":", position, true)
        if not finish then error("Incomplete profile length.") end
        local digits = text:sub(position, finish - 1)
        if not digits:match("^%d+$") or #digits > 6 then error("Invalid profile length.") end
        position = finish + 1
        return tonumber(digits)
    end
    local function decode(depth)
        if depth > MAX_DEPTH then error("Profile nesting is too deep.") end
        local tag = text:sub(position, position)
        position = position + 1
        if tag == "s" then
            local length = readLength()
            if position + length - 1 > #text then error("Incomplete profile string.") end
            local value = text:sub(position, position + length - 1)
            position = position + length
            return value
        elseif tag == "b" then
            local digit = text:sub(position, position)
            position = position + 1
            if digit ~= "0" and digit ~= "1" then error("Invalid profile boolean.") end
            return digit == "1"
        elseif tag == "n" then
            local finish = text:find(";", position, true)
            if not finish then error("Incomplete profile number.") end
            local raw = text:sub(position, finish - 1)
            if #raw > 32 or not raw:match("^[%d%.eE%+%-]+$") then error("Invalid profile number.") end
            local value = tonumber(raw)
            if not value or value ~= value or value == math.huge or value == -math.huge then error("Invalid profile number.") end
            position = finish + 1
            return value
        elseif tag == "t" then
            local count = readLength()
            entries = entries + count
            if entries > MAX_ITEMS then error("Profile contains too many entries.") end
            local value = {}
            for _ = 1, count do
                local key = decode(depth + 1)
                if type(key) ~= "string" and type(key) ~= "number" then error("Invalid profile key.") end
                if value[key] ~= nil then error("Duplicate profile key.") end
                value[key] = decode(depth + 1)
            end
            return value
        end
        error("Invalid profile token.")
    end
    local ok, result = pcall(decode, 0)
    if not ok then return nil, result end
    if position <= #text then return nil, "Unexpected data after the profile." end
    return result
end
