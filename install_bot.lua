-- /home/install_bot.lua
-- УНИВЕРСАЛЬНЫЙ ИНСТАЛЛЯТОР TELEGRAM БОТА

local filesystem = require("filesystem")
local term = require("term")
local event = require("event")

local BOT_DIR = "/home/telegram_bot"

-- ===== СОДЕРЖИМОЕ ФАЙЛОВ (без специальных символов) =====

local TELEGRAM_LUA = [[
-- /home/telegram_bot/telegram.lua
local component = require("component")
local internet = require("internet")
local event = require("event")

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
        parse_mode = options.parse_mode or "HTML",
        disable_web_page_preview = options.disable_preview and "true" or "false",
        disable_notification = options.silent and "true" or "false"
    }
    return self:request("sendMessage", params)
end

function Telegram:sendHTML(text, options)
    options = options or {}
    options.parse_mode = "HTML"
    return self:sendMessage(text, options)
end

function Telegram:sendMarkdown(text, options)
    options = options or {}
    options.parse_mode = "Markdown"
    return self:sendMessage(text, options)
end

function Telegram:sendChatAction(action)
    local actions = {
        typing = "typing",
        upload_photo = "upload_photo",
        record_video = "record_video",
        upload_video = "upload_video",
        record_audio = "record_audio",
        upload_audio = "upload_audio",
        upload_document = "upload_document",
        find_location = "find_location",
        record_video_note = "record_video_note",
        upload_video_note = "upload_video_note"
    }
    return self:request("sendChatAction", {
        chat_id = self.chat_id,
        action = actions[action] or "typing"
    })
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
-- /home/telegram_bot/setup.lua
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

function Setup.testToken(token, chat_id)
    if not token or token == "" then
        return false, "Token cannot be empty"
    end
    if not chat_id or chat_id == "" then
        return false, "Chat ID cannot be empty"
    end
    if not token:find(":") then
        return false, "Invalid token format"
    end
    return true, "OK"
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
    print("Token: " .. config.token:sub(1, 10) .. "...")
    print("Chat ID: " .. config.chat_id)
    print("")
    print("Press any key to continue...")
    event.pull("key_down")
    
    return true, config
end

return Setup
]]

local MAIN_LUA = [[
-- /home/telegram_bot/main.lua
local Setup = require("setup")
local Telegram = require("telegram")
local component = require("component")
local event = require("event")
local term = require("term")

local function loadConfig()
    local config = Setup.loadConfig()
    
    if not config or not config.token or not config.chat_id or config.token == "" or config.chat_id == "" then
        term.clear()
        term.setCursor(1, 1)
        print("First time setup...")
        print("")
        
        local success, newConfig = Setup.runSetup()
        if not success or not newConfig then
            print("Setup cancelled. Exiting.")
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

local me
local function initME()
    if config.me_interface_address then
        me = component.proxy(config.me_interface_address)
    else
        me = component.me_interface or component.me_controller
    end

    if not me then
        print("ME interface not found!")
        return false
    end
    
    if not me.getCraftables then
        print("Component does not support crafting.")
        return false
    end
    
    print("ME component found")
    return true
end

local tg = Telegram:new(config.token, config.chat_id)
local hasME = initME()

local function findCraftableItem(itemName)
    if not hasME or not me then 
        return nil, "ME interface not available" 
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
                    fullName = stack.name,
                    craftable = craftable,
                    count = stack.size or 1
                })
            end
        end
    end

    if #found == 0 then
        return nil, "Recipe for '" .. itemName .. "' not found"
    end
    
    return found, nil
end

local function craftItem(craftable, amount, cpuName)
    if not hasME or not me then 
        return nil, "ME interface not available" 
    end
    
    local cpus = me.getCpus()
    if not cpus or #cpus == 0 then
        return nil, "No CPUs available"
    end
    
    if not cpuName then
        cpuName = cpus[1].name
        if not cpuName then
            return nil, "Could not determine CPU name"
        end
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
        local response = "Hello! I am a ME network bot.\n\n"
        if hasME then
            response = response .. "ME network: ONLINE\n"
        else
            response = response .. "ME network: OFFLINE\n"
        end
        response = response .. "\nCommands:\n"
        response = response .. "/craft <item> [amount] - Craft item\n"
        response = response .. "/listitems - List recipes\n"
        response = response .. "/status - Bot status\n"
        response = response .. "/help - Help"
        return response
    
    elseif cmd == "/craft" then
        if not hasME then
            return "ME network not available"
        end
        if not arg then
            return "Specify item. Example: /craft iron_ingot 64"
        end
        
        tg:sendChatAction("typing")
        
        local found, err = findCraftableItem(arg)
        if not found then
            return "Error: " .. err
        end
        
        if #found > 1 then
            local response = "Multiple recipes found:\n"
            for i, item in ipairs(found) do
                response = response .. string.format("%d. %s (x%d)\n", i, item.name, item.count)
            end
            response = response .. "\nRefine your search."
            return response
        end
        
        local item = found[1]
        local status, err = craftItem(item.craftable, amount)
        if not status then
            return "Crafting error: " .. err
        end
        
        return string.format("Crafting started! (%d x %s)", amount, item.name)
    
    elseif cmd == "/listitems" then
        if not hasME or not me then 
            return "ME network not available"
        end
        
        local craftables = me.getCraftables()
        if not craftables or #craftables == 0 then
            return "No recipes available."
        end
        
        local response = "Available recipes (first 20):\n"
        local count = 0
        for i, craftable in ipairs(craftables) do
            if count >= 20 then break end
            local stack = craftable.getItemStack()
            if stack and stack.name then
                local shortName = stack.name:gsub("^[^:]+:", "")
                response = response .. string.format("- %s (x%d)\n", shortName, stack.size or 1)
                count = count + 1
            end
        end
        if #craftables > 20 then
            response = response .. string.format("\n... and %d more recipes.", #craftables - 20)
        end
        return response
        
    elseif cmd == "/status" then
        local response = "BOT STATUS\n"
        response = response .. "-----------------\n"
        
        if hasME then
            response = response .. "ME network: ONLINE\n"
            local power = me.getStoredPower and me.getStoredPower() or "N/A"
            local maxPower = me.getMaxStoredPower and me.getMaxStoredPower() or "N/A"
            if power ~= "N/A" then
                response = response .. string.format("Power: %.1f / %.1f AE\n", power, maxPower)
            end
        else
            response = response .. "ME network: OFFLINE\n"
        end
        
        response = response .. "-----------------\n"
        response = response .. "Started: " .. os.date("%Y-%m-%d %H:%M:%S")
        return response
        
    elseif cmd == "/help" then
        return [[
AVAILABLE COMMANDS:

/start - Welcome and status
/craft <item> [amount] - Start crafting
/listitems - Show recipes
/status - Bot and ME status
/help - This help
]]
    else
        return "Unknown command. Use /help"
    end
end

local function botLoop()
    term.clear()
    term.setCursor(1, 1)
    print("=== TELEGRAM BOT FOR ME NETWORK ===")
    print("")
    print("Config loaded")
    print("Chat ID: " .. config.chat_id)
    print("Token: " .. config.token:sub(1, 10) .. "...")
    print("ME network: " .. (hasME and "ONLINE" or "OFFLINE"))
    print("")
    print("Waiting for messages...")
    print("Press Ctrl+C to exit")
    
    local last_update_id = 0
    
    while true do
        local updates, err = tg:getUpdates(last_update_id + 1, 10, 30)
        
        if updates then
            -- Простой парсинг ответа
            local response_text = updates
            if type(updates) == "string" then
                -- Ищем сообщения
                local patterns = {}
                for line in updates:gmatch("[^\n]+") do
                    local text = line:match('"text":"([^"]+)"')
                    if text then
                        table.insert(patterns, text)
                    end
                end
                -- Тут можно добавить обработку найденных сообщений
            end
        end
        
        os.sleep(0.5)
    end
end

local ok, err = pcall(botLoop)
if not ok then
    print("Error: " .. tostring(err))
    print("Restart bot")
    os.sleep(5)
end
]]

local RUN_LUA = [[
-- /home/telegram_bot/run.lua
local filesystem = require("filesystem")
local term = require("term")

term.clear()
term.setCursor(1, 1)

print("=== STARTING TELEGRAM BOT ===")
print("")

local configPath = "/home/telegram_bot/config.lua"
local hasConfig = filesystem.exists(configPath)

if not hasConfig then
    print("Config not found!")
    print("Running setup...")
    print("")
    os.sleep(1)
    
    local Setup = require("setup")
    local success, config = Setup.runSetup()
    
    if not success or not config then
        print("Setup cancelled. Exiting.")
        os.sleep(2)
        os.exit()
    end
end

print("Config found")
print("Starting bot...")
print("")

os.sleep(0.5)
dofile("/home/telegram_bot/main.lua")
]]

local SETUP_ONLY_LUA = [[
-- /home/telegram_bot/setup_only.lua
local Setup = require("setup")

print("=== RUNNING SETUP ===")
print("")

local success, config = Setup.runSetup()

if success and config then
    print("Setup complete!")
    print("Start bot: lua run.lua")
else
    print("Setup cancelled")
end
]]

-- ===== ФУНКЦИЯ СОЗДАНИЯ ФАЙЛА =====

local function createFile(path, content)
    local dir = path:match("(.*)/")
    if dir and not filesystem.exists(dir) then
        local ok, err = filesystem.makeDirectory(dir)
        if not ok then
            return false, "Cannot create directory: " .. tostring(err)
        end
    end
    
    local file = io.open(path, "w")
    if not file then
        return false, "Cannot create file: " .. path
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
    print("  TELEGRAM BOT INSTALLER FOR ME NETWORK")
    print("========================================")
    print("")
    print("This script will create all necessary files.")
    print("")
    print("Files to be created:")
    print("  - /home/telegram_bot/telegram.lua")
    print("  - /home/telegram_bot/setup.lua")
    print("  - /home/telegram_bot/main.lua")
    print("  - /home/telegram_bot/run.lua")
    print("  - /home/telegram_bot/setup_only.lua")
    print("")
    print("Continue? (y/n)")
    
    local answer = term.read():lower()
    if answer ~= "y" and answer ~= "yes" then
        print("Installation cancelled")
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
    local errors = {}
    
    for _, file_data in ipairs(files) do
        local path, content = file_data[1], file_data[2]
        local ok, msg = createFile(path, content)
        if ok then
            print("[OK] " .. msg)
            success_count = success_count + 1
        else
            print("[FAIL] " .. msg)
            table.insert(errors, path)
        end
    end
    
    print("")
    print("========================================")
    print(string.format("Files created: %d of %d", success_count, #files))
    
    if #errors > 0 then
        print("Errors:")
        for _, path in ipairs(errors) do
            print("  [X] " .. path)
        end
    else
        print("Installation complete!")
    end
    
    print("========================================")
    print("")
    print("NEXT STEPS:")
    print("")
    print("1. Start the bot:")
    print("   cd /home/telegram_bot")
    print("   lua run.lua")
    print("")
    print("2. Or run setup only:")
    print("   lua setup_only.lua")
    print("")
    print("3. To reinstall, remove folder:")
    print("   rm -rf /home/telegram_bot")
    print("")
    print("Press any key to exit...")
    event.pull("key_down")
end

-- Run installation
install()
