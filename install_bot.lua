-- /home/install_bot.lua
-- Простейший установщик

local fs = require("filesystem")
local term = require("term")
local event = require("event")

local BOT_DIR = "/home/telegram_bot"

-- Создаем папку
if not fs.exists(BOT_DIR) then
    fs.makeDirectory(BOT_DIR)
end

print("Creating bot files...")
print("")

-- Файл 1: telegram.lua (минимальная версия)
local f1 = io.open(BOT_DIR .. "/telegram.lua", "w")
f1:write([[
local internet = require("internet")

local Telegram = {}

function Telegram:new(token, chat_id)
    local obj = {token = token, chat_id = chat_id}
    obj.base_url = "https://api.telegram.org/bot" .. token
    setmetatable(obj, self)
    self.__index = self
    return obj
end

function Telegram:urlEncode(str)
    if not str then return "" end
    str = string.gsub(str, "([^%w%-%.%_%~ ])", function(c)
        return string.format("%%%02X", string.byte(c))
    end)
    str = string.gsub(str, " ", "+")
    return str
end

function Telegram:request(method, params)
    local url = self.base_url .. "/" .. method
    local query = {}
    for k, v in pairs(params or {}) do
        table.insert(query, k .. "=" .. self:urlEncode(tostring(v)))
    end
    if #query > 0 then
        url = url .. "?" .. table.concat(query, "&")
    end
    local req = internet.request(url)
    local data = ""
    for chunk in req do
        data = data .. chunk
    end
    return data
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

function Telegram:getUpdates(offset, limit, timeout)
    local params = {
        offset = offset or 0,
        limit = limit or 100,
        timeout = timeout or 30
    }
    return self:request("getUpdates", params)
end

return Telegram
]])
f1:close()
print("[OK] telegram.lua")

-- Файл 2: setup.lua
local f2 = io.open(BOT_DIR .. "/setup.lua", "w")
f2:write([[
local fs = require("filesystem")
local event = require("event")
local term = require("term")

local Setup = {}
local CONFIG_PATH = "/home/telegram_bot/config.lua"

function Setup.loadConfig()
    if fs.exists(CONFIG_PATH) then
        local file = io.open(CONFIG_PATH, "r")
        if file then
            local content = file:read("*all")
            file:close()
            local func = loadstring("return " .. content)
            if func then
                local ok, config = pcall(func)
                if ok then
                    return config
                end
            end
        end
    end
    return nil
end

function Setup.saveConfig(config)
    local file = io.open(CONFIG_PATH, "w")
    if not file then
        return false
    end
    local content = "{\n"
    for k, v in pairs(config) do
        if type(v) == "string" then
            content = content .. '  "' .. k .. '" = "' .. v .. '",\n'
        end
    end
    content = content .. "}"
    file:write(content)
    file:close()
    return true
end

function Setup.runSetup()
    term.clear()
    term.setCursor(1, 1)
    print("=== SETUP ===")
    print("")
    
    local config = Setup.loadConfig() or {}
    
    if not config.token then
        print("Enter bot token:")
        print("> ")
        local token = term.read()
        if token and token ~= "" then
            config.token = token
            Setup.saveConfig(config)
            print("Saved!")
        end
    end
    
    if not config.chat_id then
        print("Enter chat ID:")
        print("> ")
        local chat_id = term.read()
        if chat_id and chat_id ~= "" then
            config.chat_id = chat_id
            Setup.saveConfig(config)
            print("Saved!")
        end
    end
    
    print("")
    print("Setup complete!")
    event.pull("key_down")
    return true, config
end

return Setup
]])
f2:close()
print("[OK] setup.lua")

-- Файл 3: main.lua (упрощенный)
local f3 = io.open(BOT_DIR .. "/main.lua", "w")
f3:write([[
local Setup = require("setup")
local Telegram = require("telegram")
local component = require("component")
local term = require("term")

local config = Setup.loadConfig()
if not config then
    print("No config. Running setup...")
    Setup.runSetup()
    config = Setup.loadConfig()
    if not config then
        os.exit()
    end
end

local tg = Telegram:new(config.token, config.chat_id)

local me = component.me_interface or component.me_controller
local hasME = false
if me and me.getCraftables then
    hasME = true
    print("ME found")
end

local function handleCommand(text)
    if text == "/start" then
        return "Hello! ME Bot"
    elseif text == "/status" then
        local s = "Status: "
        s = s .. (hasME and "ME ONLINE" or "ME OFFLINE")
        return s
    elseif text == "/help" then
        return "Commands: /start, /status, /help"
    else
        return "Unknown command. Use /help"
    end
end

print("Bot started")
print("Chat ID: " .. config.chat_id)
print("ME: " .. (hasME and "ONLINE" or "OFFLINE"))

local last_id = 0

while true do
    local resp = tg:getUpdates(last_id + 1, 10, 30)
    if resp then
        for line in resp:gmatch("[^\n]+") do
            local text = line:match('"text":"([^"]+)"')
            if text then
                local chat = line:match('"chat":{%s*"id":(%d+)')
                if chat then
                    local reply = handleCommand(text)
                    if reply then
                        tg:sendMessage(reply, {chat_id = chat})
                    end
                end
            end
        end
    end
    os.sleep(1)
end
]])
f3:close()
print("[OK] main.lua")

-- Файл 4: run.lua
local f4 = io.open(BOT_DIR .. "/run.lua", "w")
f4:write([[
local fs = require("filesystem")
local term = require("term")

term.clear()
term.setCursor(1, 1)
print("=== STARTING BOT ===")

local configPath = "/home/telegram_bot/config.lua"
if not fs.exists(configPath) then
    print("No config. Running setup...")
    local Setup = require("setup")
    Setup.runSetup()
end

print("Starting...")
dofile("/home/telegram_bot/main.lua")
]])
f4:close()
print("[OK] run.lua")

-- Файл 5: setup_only.lua
local f5 = io.open(BOT_DIR .. "/setup_only.lua", "w")
f5:write([[
local Setup = require("setup")
print("=== SETUP ===")
Setup.runSetup()
print("Done!")
]])
f5:close()
print("[OK] setup_only.lua")

print("")
print("========================================")
print("INSTALLATION COMPLETE!")
print("========================================")
print("")
print("To start bot:")
print("  cd /home/telegram_bot")
print("  lua run.lua")
print("")
print("Press any key to exit...")
event.pull("key_down")
