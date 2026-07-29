-- /home/install_bot.lua
-- УНИВЕРСАЛЬНЫЙ ИНСТАЛЛЯТОР TELEGRAM БОТА
-- Запустите этот файл один раз, и он создаст всё необходимое

local filesystem = require("filesystem")
local term = require("term")
local colors = require("colors")
local event = require("event")

-- ===== КОНФИГУРАЦИЯ =====
local BOT_DIR = "/home/telegram_bot"

-- ===== СОДЕРЖИМОЕ ФАЙЛОВ =====

-- 1. telegram.lua
local TELEGRAM_LUA = [[
-- /home/telegram_bot/telegram.lua
-- Универсальный модуль для работы с Telegram ботом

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
    
    -- Простой парсинг JSON
    local function parseJSON(str)
        local result = {}
        local ok = str:match('"ok":(%w+)')
        if ok == "true" then
            local resultStr = str:match('"result":(%b{})')
            if resultStr then
                local objects = {}
                for obj in resultStr:gmatch('(%b{})') do
                    table.insert(objects, obj)
                end
                return objects
            end
        end
        return result
    end
    
    local parsed = parseJSON(response)
    if #parsed > 0 then
        return parsed, nil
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

-- 2. setup.lua
local SETUP_LUA = [[
-- /home/telegram_bot/setup.lua
-- Модуль для настройки и управления конфигурацией бота

local filesystem = require("filesystem")
local event = require("event")
local term = require("term")
local colors = require("colors")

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
        return false, "Не удалось создать файл конфигурации"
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
    return true, "Конфигурация сохранена"
end

function Setup.testToken(token, chat_id)
    if not token or token == "" then
        return false, "Токен не может быть пустым"
    end
    if not chat_id or chat_id == "" then
        return false, "ID чата не может быть пустым"
    end
    if not token:find(":") then
        return false, "Неверный формат токена. Должен содержать ':'"
    end
    return true, "OK"
end

local function clearScreen()
    term.clear()
    term.setCursor(1, 1)
end

local function drawBox(x, y, width, height, title)
    term.setCursor(x, y)
    term.write("┌" .. string.rep("─", width - 2) .. "┐")
    for i = 1, height - 2 do
        term.setCursor(x, y + i)
        term.write("│" .. string.rep(" ", width - 2) .. "│")
    end
    term.setCursor(x, y + height - 1)
    term.write("└" .. string.rep("─", width - 2) .. "┘")
    if title then
        local titlePos = math.floor((width - #title) / 2)
        term.setCursor(x + titlePos, y)
        term.write(title)
    end
end

local function centerText(text, y)
    local w, h = term.getSize()
    local x = math.floor((w - #text) / 2)
    term.setCursor(x, y)
    term.write(text)
end

function Setup.showSetupMenu()
    clearScreen()
    local w, h = term.getSize()
    local menuWidth = 50
    local menuHeight = 15
    local startX = math.floor((w - menuWidth) / 2)
    local startY = math.floor((h - menuHeight) / 2)
    
    drawBox(startX, startY, menuWidth, menuHeight, "🔧 НАСТРОЙКА TELEGRAM БОТА")
    
    local options = {
        "1. Ввести токен бота",
        "2. Ввести ID чата",
        "3. Проверить настройки",
        "4. Запустить бота",
        "5. Выйти"
    }
    
    for i, opt in ipairs(options) do
        term.setCursor(startX + 2, startY + 2 + i)
        term.write(opt)
    end
    
    term.setCursor(startX + 2, startY + 2 + #options + 2)
    term.write("Выберите действие (1-5): ")
    return tonumber(term.read())
end

function Setup.inputToken()
    clearScreen()
    centerText("🔑 ВВОД ТОКЕНА БОТА", 2)
    centerText("Получите токен у @BotFather в Telegram", 4)
    centerText("Токен выглядит так: 1234567890:ABCdefGHIjklMNOpqrsTUVwxyz", 5)
    centerText("", 7)
    centerText("Введите токен (или 'cancel' для отмены):", 8)
    term.setCursor(math.floor((term.getSize() - 40) / 2), 10)
    term.write("> ")
    local input = term.read()
    if input:lower() == "cancel" then
        return nil
    end
    return input
end

function Setup.inputChatId()
    clearScreen()
    centerText("💬 ВВОД ID ЧАТА", 2)
    centerText("Узнать свой ID можно у бота @userinfobot", 4)
    centerText("Это число, например: 123456789", 5)
    centerText("", 7)
    centerText("Введите ID чата (или 'cancel' для отмены):", 8)
    term.setCursor(math.floor((term.getSize() - 40) / 2), 10)
    term.write("> ")
    local input = term.read()
    if input:lower() == "cancel" then
        return nil
    end
    return input
end

function Setup.showSettings(config)
    clearScreen()
    centerText("📋 ТЕКУЩИЕ НАСТРОЙКИ", 2)
    centerText("", 4)
    
    if config then
        local tokenDisplay = config.token and config.token ~= "" and config.token or "❌ НЕ УСТАНОВЛЕН"
        local chatDisplay = config.chat_id and config.chat_id ~= "" and config.chat_id or "❌ НЕ УСТАНОВЛЕН"
        
        if config.token and #config.token > 10 then
            local visible = config.token:sub(1, 8) .. "..." .. config.token:sub(-4)
            tokenDisplay = visible
        end
        
        centerText("Токен: " .. tokenDisplay, 5)
        centerText("ID чата: " .. chatDisplay, 6)
        centerText("", 8)
        
        local valid, msg = Setup.testToken(config.token, config.chat_id)
        if valid then
            centerText("✅ Настройки валидны", 9)
        else
            centerText("❌ " .. msg, 9)
        end
    else
        centerText("❌ Конфигурация не найдена", 5)
    end
    
    centerText("", 11)
    centerText("Нажмите любую клавишу для продолжения...", 12)
    event.pull("key_down")
end

function Setup.runSetup()
    local config = Setup.loadConfig() or {}
    
    while true do
        local choice = Setup.showSetupMenu()
        
        if choice == 1 then
            local token = Setup.inputToken()
            if token then
                config.token = token
                local ok, msg = Setup.saveConfig(config)
                if ok then
                    centerText("✅ Токен сохранен!", 2)
                else
                    centerText("❌ Ошибка: " .. msg, 2)
                end
                os.sleep(1.5)
            end
            
        elseif choice == 2 then
            local chat_id = Setup.inputChatId()
            if chat_id then
                config.chat_id = chat_id
                local ok, msg = Setup.saveConfig(config)
                if ok then
                    centerText("✅ ID чата сохранен!", 2)
                else
                    centerText("❌ Ошибка: " .. msg, 2)
                end
                os.sleep(1.5)
            end
            
        elseif choice == 3 then
            Setup.showSettings(config)
            
        elseif choice == 4 then
            local valid, msg = Setup.testToken(config.token, config.chat_id)
            if valid then
                return true, config
            else
                clearScreen()
                centerText("❌ " .. msg, 5)
                centerText("", 7)
                centerText("Настройте бота перед запуском", 8)
                centerText("Нажмите любую клавишу...", 9)
                event.pull("key_down")
            end
            
        elseif choice == 5 then
            return false, nil
        else
            clearScreen()
            centerText("❌ Неверный выбор. Попробуйте снова.", 5)
            os.sleep(1)
        end
    end
end

return Setup
]]

-- 3. main.lua
local MAIN_LUA = [[
-- /home/telegram_bot/main.lua
-- Главный скрипт бота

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
        print("📱 Первоначальная настройка бота...")
        print("")
        
        local success, newConfig = Setup.runSetup()
        if not success or not newConfig then
            print("❌ Настройка отменена. Выход.")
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
        print("⚠️ ME интерфейс/контроллер не найден!")
        return false
    end
    
    if not me.getCraftables then
        print("⚠️ Компонент не поддерживает крафты.")
        return false
    end
    
    print("✅ ME компонент найден")
    return true
end

local tg = Telegram:new(config.token, config.chat_id)
local hasME = initME()

local function findCraftableItem(itemName)
    if not hasME or not me then 
        return nil, "ME интерфейс не доступен" 
    end
    
    local craftables = me.getCraftables()
    if not craftables or #craftables == 0 then
        return nil, "В сети нет известных рецептов"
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
        return nil, "Рецепт для '" .. itemName .. "' не найден"
    end
    
    return found, nil
end

local function craftItem(craftable, amount, cpuName)
    if not hasME or not me then 
        return nil, "ME интерфейс не доступен" 
    end
    
    local cpus = me.getCpus()
    if not cpus or #cpus == 0 then
        return nil, "В сети нет доступных CPU для крафта"
    end
    
    if not cpuName then
        cpuName = cpus[1].name
        if not cpuName then
            return nil, "Не удалось определить имя CPU"
        end
    end

    local status, err = pcall(function()
        return craftable.request(amount or 1, false, cpuName)
    end)
    
    if not status then
        return nil, "Ошибка при запуске крафта: " .. tostring(err)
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
        local response = "👋 Привет! Я бот для управления ME сетью.\n\n"
        if hasME then
            response = response .. "✅ ME сеть подключена\n"
        else
            response = response .. "❌ ME сеть НЕ ДОСТУПНА\n"
        end
        response = response .. "\nКоманды:\n"
        response = response .. "/craft <предмет> [количество] - Запустить крафт\n"
        response = response .. "/listitems - Показать рецепты\n"
        response = response .. "/status - Статус бота\n"
        response = response .. "/help - Помощь"
        return response
    
    elseif cmd == "/craft" then
        if not hasME then
            return "❌ ME сеть не доступна. Крафты невозможны."
        end
        if not arg then
            return "❌ Укажите предмет для крафта. Пример: /craft железный_слиток 64"
        end
        
        tg:sendChatAction("typing")
        
        local found, err = findCraftableItem(arg)
        if not found then
            return "❌ " .. err
        end
        
        if #found > 1 then
            local response = "🔍 Найдено несколько рецептов:\n"
            for i, item in ipairs(found) do
                response = response .. string.format("%d. %s (x%d)\n", i, item.name, item.count)
            end
            response = response .. "\nУточните запрос."
            return response
        end
        
        local item = found[1]
        local status, err = craftItem(item.craftable, amount)
        if not status then
            return "❌ Ошибка крафта: " .. err
        end
        
        return string.format("✅ Крафт запущен! (%d x %s)", amount, item.name)
    
    elseif cmd == "/listitems" then
        if not hasME or not me then 
            return "❌ ME сеть не доступна"
        end
        
        local craftables = me.getCraftables()
        if not craftables or #craftables == 0 then
            return "📦 Нет доступных рецептов в сети."
        end
        
        local response = "📋 Доступные рецепты (первые 20):\n"
        local count = 0
        for i, craftable in ipairs(craftables) do
            if count >= 20 then break end
            local stack = craftable.getItemStack()
            if stack and stack.name then
                local shortName = stack.name:gsub("^[^:]+:", "")
                response = response .. string.format("• %s (x%d)\n", shortName, stack.size or 1)
                count = count + 1
            end
        end
        if #craftables > 20 then
            response = response .. string.format("\n... и ещё %d рецептов.", #craftables - 20)
        end
        return response
        
    elseif cmd == "/status" then
        local response = "📊 СТАТУС БОТА\n"
        response = response .. "━━━━━━━━━━━━━━━\n"
        response = response .. "🤖 Бот: @имя_бота\n"
        
        if hasME then
            response = response .. "✅ ME сеть: ПОДКЛЮЧЕНА\n"
            local power = me.getStoredPower and me.getStoredPower() or "N/A"
            local maxPower = me.getMaxStoredPower and me.getMaxStoredPower() or "N/A"
            if power ~= "N/A" then
                response = response .. string.format("⚡ Энергия: %.1f / %.1f AE\n", power, maxPower)
            end
        else
            response = response .. "❌ ME сеть: НЕ ДОСТУПНА\n"
        end
        
        response = response .. "━━━━━━━━━━━━━━━\n"
        response = response .. "📅 Запущен: " .. os.date("%Y-%m-%d %H:%M:%S")
        return response
        
    elseif cmd == "/help" then
        return [[
📚 ДОСТУПНЫЕ КОМАНДЫ:

/start - Приветствие и статус
/craft <предмет> [количество] - Запустить крафт
/listitems - Показать рецепты
/status - Статус бота и ME сети
/help - Эта справка
]]
    else
        return "❓ Неизвестная команда. Используйте /help"
    end
end

local function botLoop()
    term.clear()
    term.setCursor(1, 1)
    print("🤖 TELEGRAM БОТ ДЛЯ ME СЕТИ")
    print("━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    print("✅ Конфигурация загружена")
    print("📱 Chat ID: " .. config.chat_id)
    print("🔑 Токен: " .. config.token:sub(1, 10) .. "...")
    print("🔄 ME сеть: " .. (hasME and "✅ ПОДКЛЮЧЕНА" or "❌ НЕ ДОСТУПНА"))
    print("━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    print("⏳ Ожидание сообщений...")
    print("")
    print("💡 Для выхода нажмите Ctrl+C")
    
    local last_update_id = 0
    
    while true do
        local updates, err = tg:getUpdates(last_update_id + 1, 10, 30)
        
        if updates then
            for _, update in ipairs(updates) do
                if update.update_id then
                    last_update_id = update.update_id
                end
                
                if update.message then
                    local msg = update.message
                    local text = msg.text or ""
                    local chat_id = msg.chat.id
                    local user = msg.from.first_name or "Unknown"
                    
                    print("📩 " .. user .. ": " .. text)
                    
                    local response = handleCommand(text, chat_id)
                    
                    if response then
                        tg:sendMessage(response, {chat_id = chat_id})
                        print("🤖 Ответ отправлен")
                    end
                end
            end
        end
        
        os.sleep(0.5)
    end
end

local ok, err = pcall(botLoop)
if not ok then
    print("❌ Критическая ошибка: " .. tostring(err))
    print("💡 Перезапустите бота")
    os.sleep(5)
end
]]

-- 4. run.lua
local RUN_LUA = [[
-- /home/telegram_bot/run.lua
-- Умный запуск бота

local filesystem = require("filesystem")
local term = require("term")

term.clear()
term.setCursor(1, 1)

print("🚀 ЗАПУСК TELEGRAM БОТА")
print("━━━━━━━━━━━━━━━━━━━━━")
print("")

local configPath = "/home/telegram_bot/config.lua"
local hasConfig = filesystem.exists(configPath)

if not hasConfig then
    print("⚠️ Конфигурация не найдена!")
    print("🔧 Запускаем мастер настройки...")
    print("")
    os.sleep(1)
    
    local Setup = require("setup")
    local success, config = Setup.runSetup()
    
    if not success or not config then
        print("❌ Настройка отменена. Выход.")
        os.sleep(2)
        os.exit()
    end
end

print("✅ Конфигурация найдена")
print("🔄 Запуск бота...")
print("")

os.sleep(0.5)
dofile("/home/telegram_bot/main.lua")
]]

-- 5. setup_only.lua
local SETUP_ONLY_LUA = [[
-- /home/telegram_bot/setup_only.lua
-- Быстрый запуск мастера настройки

local Setup = require("setup")

print("🔧 Запуск мастера настройки...")
print("")

local success, config = Setup.runSetup()

if success and config then
    print("✅ Настройка завершена!")
    print("📱 Теперь можно запустить бота: lua run.lua")
else
    print("❌ Настройка отменена")
end
]]

-- ===== ФУНКЦИЯ СОЗДАНИЯ ФАЙЛА =====

local function createFile(path, content)
    -- Создаем директорию если нужно
    local dir = path:match("(.*)/")
    if dir and not filesystem.exists(dir) then
        filesystem.makeDirectory(dir)
    end
    
    local file = io.open(path, "w")
    if not file then
        return false, "Не удалось создать файл: " .. path
    end
    
    file:write(content)
    file:close()
    return true, "Создан: " .. path
end

-- ===== ГЛАВНАЯ ФУНКЦИЯ УСТАНОВКИ =====

local function install()
    term.clear()
    term.setCursor(1, 1)
    
    print("╔══════════════════════════════════════════════╗")
    print("║    📦 УСТАНОВКА TELEGRAM БОТА ДЛЯ ME СЕТИ   ║")
    print("╚══════════════════════════════════════════════╝")
    print("")
    print("Этот скрипт создаст все необходимые файлы для бота.")
    print("")
    print("📁 Будут созданы:")
    print("   ├── /home/telegram_bot/")
    print("   │   ├── telegram.lua    (модуль Telegram)")
    print("   │   ├── setup.lua       (мастер настройки)")
    print("   │   ├── main.lua        (главный скрипт)")
    print("   │   ├── run.lua         (умный запуск)")
    print("   │   └── setup_only.lua  (быстрая настройка)")
    print("")
    print("Продолжить установку? (y/n)")
    
    local answer = term.read():lower()
    if answer ~= "y" and answer ~= "yes" then
        print("❌ Установка отменена")
        return
    end
    
    print("")
    print("🔄 Создание файлов...")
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
            print("✅ " .. msg)
            success_count = success_count + 1
        else
            print("❌ " .. msg)
            table.insert(errors, path)
        end
    end
    
    print("")
    print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    print(string.format("📊 Создано файлов: %d из %d", success_count, #files))
    
    if #errors > 0 then
        print("⚠️ Ошибки при создании:")
        for _, path in ipairs(errors) do
            print("   ❌ " .. path)
        end
    else
        print("✅ Установка завершена успешно!")
    end
    
    print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    print("")
    print("🚀 ДАЛЬНЕЙШИЕ ДЕЙСТВИЯ:")
    print("")
    print("1. Запустите бота:")
    print("   cd /home/telegram_bot")
    print("   lua run.lua")
    print("")
    print("2. Или только настройка:")
    print("   lua setup_only.lua")
    print("")
    print("3. Для переустановки удалите папку:")
    print("   rm -rf /home/telegram_bot")
    print("")
    print("Нажмите любую клавишу для выхода...")
    event.pull("key_down")
end

-- Запуск установки
install()