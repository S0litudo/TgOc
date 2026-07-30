-- /home/install_bot.lua
-- Простой установщик Telegram бота

local filesystem = require("filesystem")
local term = require("term")
local event = require("event")

local BOT_DIR = "/home/telegram_bot"

-- ===== СОДЕРЖИМОЕ ФАЙЛОВ =====

local TELEGRAM_LUA = [[
local component = require("component")
local internet = require("internet")

local Telegram = {}

function Telegram:new(token, chat_id)
    local obj = {
        token = token,
        chat_id = chat_id,
        base_url = "https://api.telegram.org/bot" .. token
    }
    setmetatable(obj, self)
    self.__index = self
    return obj
end

function Telegram:urlEncode(str)
    if not str then return "" end
    str = string.gsub(str, "\n", "\r\n")
    str = string.gsub(str, "([^%w%-%.%_%~ ])", function(c)
        return string.format("%%%02X", string.byte(c))
    end)
    str = string.gsub(str, " ", "+")
    return str
end

function Telegram:request(method, params)
    local url = self.base_url .. "/" .. method
    
    local query = {}
    for key, value in pairs(params or {}) do
        table.insert(query, key .. "=" .. self:urlEncode(tostring(value)))
    end
    if #query > 0 then
        url = url .. "?" .. table.concat(query, "&")
    end
    
    local success, response = pcall(function()
        local req = internet.request(url)
        local data = ""
        for chunk in req do
            data = data .. chunk
        end
        return data
    end)
    
    if not success then
        return nil, response
    end
    
    return response, nil
end

function Telegram:sendMessage(text, options)
    options = options or {}
    local params = {
        chat_id = options.chat_id or self.chat_id,
        text = text,
        parse_mode = options.parse_mode or "HTML"
    }
    return self:request("sendMessage", params)
end

function Telegram:sendChatAction(action)
    local params = {
        chat_id = self.chat_id,
        action = action or "typing"
    }
    return self:request("sendChatAction", params)
end

function Telegram:getUpdates(offset, limit, timeout)
    local params = {
        offset = offset or 0,
        limit = limit or 100,
        timeout = timeout or 30
    }
    return self:request("getUpdates", params)
end

return Telegram
]]

local SETUP_LUA = [[
local filesystem = require("filesystem")
local event = require("event")
local term = require("term")

local Setup = {}

local CONFIG_PATH = "/home/telegram_bot/config.lua"

function Setup.loadConfig()
    if filesystem.exists(CONFIG_PATH) then
        local file = io.open(CONFIG_PATH, "r")
        if file then
            local content = file:read("*all")
            file:close()
            local func, err = loadstring("return " .. content)
            if func then
                local ok, config = pcall(func)
                if ok and type(config) == "table" then
                    return config
                end
            end
        end
    end
    return nil
end

function Setup.saveConfig(config)
    local dir = CONFIG_PATH:match("(.*)/")
    if dir and not filesystem.exists(dir) then
        filesystem.makeDirectory(dir)
    end
    
    local file = io.open(CONFIG_PATH, "w")
    if not file then
        return false, "Cannot create config file"
    end
    
    local content = "{\n"
    for key, value in pairs(config) do
        if type(value) == "string" then
            content = content .. string.format('  %s = "%s",\n', key, value)
        elseif type(value) == "number" then
            content = content .. string.format('  %s = %s,\n', key, tostring(value))
        elseif type(value) == "boolean" then
            content = content .. string.format('  %s = %s,\n', key, tostring(value))
        end
    end
    content = content .. "}"
    
    file:write(content)
    file:close()
    return true, "Config saved"
end

function Setup.runSetup()
    local config = Setup.loadConfig() or {}
    
    term.clear()
    term.setCursor(1, 1)
    print("=== TELEGRAM BOT SETUP ===")
    print("")
    
    if not config.token or config.token == "" then
        print("Enter bot token (from @BotFather):")
        print("> ")
        local token = term.read()
        if token and token ~= "" then
            config.token = token
            Setup.saveConfig(config)
            print("Token saved!")
        else
            print("Token is required!")
            return false, nil
        end
    end
    
    if not config.chat_id or config.chat_id == "" then
        print("Enter chat ID (from @userinfobot):")
        print("> ")
        local chat_id = term.read()
        if chat_id and chat_id ~= "" then
            config.chat_id = chat_id
            Setup.saveConfig(config)
            print("Chat ID saved!")
        else
            print("Chat ID is required!")
            return false, nil
        end
    end
    
    print("")
    print("Setup complete!")
    print("")
    print("Press any key to continue...")
    event.pull("key_down")
    
    return true, config
end

return Setup
]]

local MAIN_LUA = [[
local Setup = require("setup")
local Telegram = require("telegram")
local component = require("component")
local term = require("term")

local function loadConfig()
    local config = Setup.loadConfig()
    if not config then
        print("No config found. Running setup...")
        local success, newConfig = Setup.runSetup()
        if not success then
            return nil
        end
        config = newConfig
    end
    return config
end

local config = loadConfig()
if not config then
    os.exit()
end

local me = nil
local function initME()
    if config.me_interface_address then
        me = component.proxy(config.me_interface_address)
    else
        me = component.me_interface
        if not me then
            me = component.me_controller
        end
    end
    
    if not me then
        print("ME interface not found")
        return false
    end
    
    if not me.getCraftables then
        print("ME component does not support crafting")
        return false
    end
    
    print("ME component found")
    return true
end

local tg = Telegram:new(config.token, config.chat_id)
local hasME = initME()

local function findCraftableItem(itemName)
    if not hasME then
        return nil, "ME not available"
    end
    
    local craftables = me.getCraftables()
    if not craftables or #craftables == 0 then
        return nil, "No recipes found"
    end

    local found = {}
    local searchTerm = itemName:lower()
    
    for _, craftable in ipairs(craftables) do
        local stack = craftable.getItemStack()
        if stack and stack.name then
            local shortName = stack.name:gsub("^[^:]+:", "")
            if shortName:lower():find(searchTerm, 1, true) then
                table.insert(found, {
                    name = shortName,
                    craftable = craftable,
                    count = stack.size or 1
                })
            end
        end
    end

    if #found == 0 then
        return nil, "Recipe not found"
    end
    
    return found, nil
end

local function craftItem(craftable, amount)
    if not hasME then
        return nil, "ME not available"
    end
    
    local cpus = me.getCpus()
    if not cpus or #cpus == 0 then
        return nil, "No CPUs available"
    end
    
    local cpuName = cpus[1].name
    if not cpuName then
        return nil, "Cannot determine CPU"
    end

    local status, err = pcall(function()
        return craftable.request(amount or 1, false, cpuName)
    end)
    
    if not status then
        return nil, "Crafting error: " .. tostring(err)
    end
    
    return status, nil
end

local function handleCommand(text, chat_id)
    local parts = {}
    for word in text:gmatch("%S+") do
        table.insert(parts, word)
    end
    
    local cmd = parts[1] or ""
    local arg = parts[2]
    local amount = tonumber(parts[3]) or 1

    if cmd == "/start" then
        local response = "Hello! ME Network Bot\n"
        if hasME then
            response = response .. "Status: ONLINE\n"
        else
            response = response .. "Status: OFFLINE\n"
        end
        response = response .. "\nCommands:\n"
        response = response .. "/craft <item> [count] - Craft\n"
        response = response .. "/listitems - List recipes\n"
        response = response .. "/status - Bot status\n"
        response = response .. "/help - Help"
        return response
    
    elseif cmd == "/craft" then
        if not hasME then
            return "ME not available"
        end
        if not arg then
            return "Usage: /craft <item> [count]"
        end
        
        tg:sendChatAction("typing")
        
        local found, err = findCraftableItem(arg)
        if not found then
            return "Error: " .. err
        end
        
        if #found > 1 then
            local response = "Multiple found:\n"
            for i, item in ipairs(found) do
                response = response .. string.format("%d. %s (x%d)\n", i, item.name, item.count)
            end
            return response
        end
        
        local item = found[1]
        local status, err = craftItem(item.craftable, amount)
        if not status then
            return "Error: " .. err
        end
        
        return string.format("Crafting: %d x %s", amount, item.name)
    
    elseif cmd == "/listitems" then
        if not hasME then
            return "ME not available"
        end
        
        local craftables = me.getCraftables()
        if not craftables or #craftables == 0 then
            return "No recipes"
        end
        
        local response = "Recipes (first 20):\n"
        local count = 0
        for _, craftable in ipairs(craftables) do
            if count >= 20 then break end
            local stack = craftable.getItemStack()
            if stack and stack.name then
                local shortName = stack.name:gsub("^[^:]+:", "")
                response = response .. string.format("- %s (x%d)\n", shortName, stack.size or 1)
                count = count + 1
            end
        end
        return response
        
    elseif cmd == "/status" then
        local response = "BOT STATUS\n"
        response = response .. "----------\n"
        if hasME then
            response = response .. "ME: ONLINE\n"
            local power = me.getStoredPower and me.getStoredPower() or 0
            local maxPower = me.getMaxStoredPower and me.getMaxStoredPower() or 0
            if power > 0 then
                response = response .. string.format("Power: %.1f / %.1f AE\n", power, maxPower)
            end
        else
            response = response .. "ME: OFFLINE\n"
        end
        response = response .. "Started: " .. os.date("%Y-%m-%d %H:%M:%S")
        return response
        
    elseif cmd == "/help" then
        return "Commands: /start, /craft, /listitems, /status, /help"
    else
        return "Unknown command. Use /help"
    end
end

local function botLoop()
    term.clear()
    term.setCursor(1, 1)
    print("=== TELEGRAM BOT ===")
    print("")
    print("Chat ID: " .. config.chat_id)
    print("ME: " .. (hasME and "ONLINE" or "OFFLINE"))
    print("")
    print("Waiting for messages...")
    print("Press Ctrl+C to exit")
    
    local last_update_id = 0
    
    while true do
        local updates, err = tg:getUpdates(last_update_id + 1, 10, 30)
        
        if updates then
            if type(updates) == "string" then
                -- Простой поиск сообщений в ответе
                for line in updates:gmatch("[^\n]+") do
                    local text = line:match('"text":"([^"]+)"')
                    if text then
                        print("Message: " .. text)
                    end
                end
            end
        end
        
        os.sleep(1)
    end
end

local ok, err = pcall(botLoop)
if not ok then
    print("Error: " .. tostring(err))
end
]]

local RUN_LUA = [[
local filesystem = require("filesystem")
local term = require("term")

term.clear()
term.setCursor(1, 1)

print("=== STARTING BOT ===")
print("")

local configPath = "/home/telegram_bot/config.lua"
local hasConfig = filesystem.exists(configPath)

if not hasConfig then
    print("No config found")
    print("Running setup...")
    print("")
    
    local Setup = require("setup")
    local success, config = Setup.runSetup()
    
    if not success then
        print("Setup cancelled")
        os.exit()
    end
end

print("Starting bot...")
dofile("/home/telegram_bot/main.lua")
]]

local SETUP_ONLY_LUA = [[
local Setup = require("setup")

print("=== SETUP ===")
print("")
Setup.runSetup()
print("")
print("Setup complete")
]]

-- ===== ФУНКЦИЯ СОЗДАНИЯ ФАЙЛОВ =====

local function createFile(path, content)
    local dir = path:match("(.*)/")
    if dir and not filesystem.exists(dir) then
        filesystem.makeDirectory(dir)
    end
    
    local file = io.open(path, "w")
    if not file then
        return false, "Cannot create: " .. path
    end
    
    file:write(content)
    file:close()
    return true, "Created: " .. path
end

-- ===== ГЛАВНАЯ ФУНКЦИЯ =====

local function install()
    term.clear()
    term.setCursor(1, 1)
    
    print("========================================")
    print("  TELEGRAM BOT INSTALLER")
    print("========================================")
    print("")
    print("This will create:")
    print("  - /home/telegram_bot/telegram.lua")
    print("  - /home/telegram_bot/setup.lua")
    print("  - /home/telegram_bot/main.lua")
    print("  - /home/telegram_bot/run.lua")
    print("  - /home/telegram_bot/setup_only.lua")
    print("")
    print("Continue? (y/n)")
    
    local answer = term.read():lower()
    if answer ~= "y" and answer ~= "yes" then
        print("Cancelled")
        return
    end
    
    print("")
    print("Creating files...")
    print("")
    
    local files = {
        {BOT_DIR .. "/telegram.lua", TELEGRAM_LUA},
        {BOT_DIR .. "/setup.lua", SETUP_LUA},
        {BOT_DIR .. "/main.lua", MAIN_LUA},
        {BOT_DIR .. "/run.lua", RUN_LUA},
        {BOT_DIR .. "/setup_only.lua", SETUP_ONLY_LUA}
    }
    
    local success_count = 0
    
    for _, file_data in ipairs(files) do
        local path, content = file_data[1], file_data[2]
        local ok, msg = createFile(path, content)
        if ok then
            print("[OK] " .. msg)
            success_count = success_count + 1
        else
            print("[FAIL] " .. msg)
        end
    end
    
    print("")
    print("========================================")
    print(string.format("Created: %d of %d", success_count, #files))
    print("========================================")
    print("")
    print("To start the bot:")
    print("  cd /home/telegram_bot")
    print("  lua run.lua")
    print("")
    print("Press any key to exit...")
    event.pull("key_down")
end

-- Запуск
install()
