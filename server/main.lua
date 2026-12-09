local lastReportAt = {}

-- Trim whitespace helper
local function trim(str)
    if type(str) ~= 'string' then return '' end
    return (str:gsub('^%s*(.-)%s*$', '%1'))
end

-- Strict server-side admin check (never trust client flags)
local function isAdmin(xPlayer)
    if not xPlayer then return false end
    local group = xPlayer.getGroup()
    return group ~= nil and Config.AdminGroups[group] == true
end

-- Send formatted embed to Discord Webhook (fails silently if webhook not set)
local function sendDiscordLog(title, description, color, fields)
    if not Config.DiscordWebhook or Config.DiscordWebhook == '' then
        return
    end

    local payload = {
        username = Config.DiscordBotName,
        embeds = {
            {
                title = title,
                description = description,
                color = color or 14431557,
                fields = fields or {},
                footer = {
                    text = 'kuro_tickets • ' .. os.date('%Y-%m-%d %H:%M:%S')
                }
            }
        }
    }

    PerformHttpRequest(
        Config.DiscordWebhook,
        function(statusCode)
            if statusCode < 200 or statusCode >= 300 then
                print(('[kuro_tickets] Discord webhook returned HTTP %s'):format(tostring(statusCode)))
            end
        end,
        'POST',
        json.encode(payload),
        { ['Content-Type'] = 'application/json' }
    )
end

-- Notify all online admins in-game
local function notifyOnlineAdmins(message)
    local xPlayers = ESX.GetExtendedPlayers()
    for i = 1, #xPlayers do
        local target = xPlayers[i]
        if isAdmin(target) then
            target.showNotification(message)
            TriggerClientEvent('kuro_tickets:client:adminAlert', target.source, message)
        end
    end
end

-- Clean up cooldown cache when player disconnects (prevents memory leak)
AddEventHandler('playerDropped', function()
    local src = source
    lastReportAt[src] = nil
end)

-- Callback: Check if requesting player is an admin
ESX.RegisterServerCallback('kuro_tickets:server:isAdmin', function(source, cb)
    local xPlayer = ESX.GetPlayerFromId(source)
    cb(isAdmin(xPlayer))
end)

-- Callback: Create a new player report ticket
ESX.RegisterServerCallback('kuro_tickets:server:createTicket', function(source, cb, data)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then
        return cb({ ok = false, message = 'ไม่พบข้อมูลผู้เล่น กรุณาลองใหม่' })
    end

    if type(data) ~= 'table' then
        return cb({ ok = false, message = 'ข้อมูลคำร้องไม่ถูกต้อง' })
    end

    -- 1. Anti-Spam Cooldown Check (server-side)
    local now = os.time()
    local prev = lastReportAt[source] or 0
    local remaining = Config.ReportCooldownSeconds - (now - prev)
    if remaining > 0 then
        return cb({
            ok = false,
            message = ('กรุณารออีก %d วินาที ก่อนส่งแจ้งปัญหาครั้งถัดไป'):format(remaining)
        })
    end

    -- 2. Whitelist & Input Length Validation
    local category = trim(data.category)
    if not Config.Categories[category] then
        return cb({ ok = false, message = 'หมวดหมู่ที่เลือกไม่ถูกต้อง' })
    end

    local title = trim(data.title)
    local description = trim(data.description)

    if #title < 3 or #title > Config.MaxTitleLength then
        return cb({
            ok = false,
            message = ('หัวข้อต้องยาวระหว่าง 3–%d ตัวอักษร'):format(Config.MaxTitleLength)
        })
    end

    if #description < 5 or #description > Config.MaxDescriptionLength then
        return cb({
            ok = false,
            message = ('รายละเอียดต้องยาวระหว่าง 5–%d ตัวอักษร'):format(Config.MaxDescriptionLength)
        })
    end

    -- 3. Server-Authoritative Coordinates (anti-spoof)
    local x, y, z = 0.0, 0.0, 0.0
    local ped = GetPlayerPed(source)
    if ped and ped ~= 0 then
        local coords = GetEntityCoords(ped)
        x = tonumber(string.format('%.2f', coords.x)) or 0.0
        y = tonumber(string.format('%.2f', coords.y)) or 0.0
        z = tonumber(string.format('%.2f', coords.z)) or 0.0
    end

    local identifier = xPlayer.getIdentifier()
    local reporterName = xPlayer.getName()

    -- 4. Insert into MySQL with parameterized query (SQLi-safe)
    local insertId = MySQL.insert.await(
        [[
            INSERT INTO kuro_tickets
                (reporter_identifier, reporter_name, category, title, description, coords_x, coords_y, coords_z, status)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'open')
        ]],
        { identifier, reporterName, category, title, description, x, y, z }
    )

    if not insertId then
        return cb({ ok = false, message = 'เกิดข้อผิดพลาดในการบันทึกฐานข้อมูล' })
    end

    lastReportAt[source] = now

    -- 5. Notify online admins + Discord Webhook
    local catMeta = Config.Categories[category]
    notifyOnlineAdmins(('~r~[Ticket #%d]~s~ %s แจ้ง %s: %s'):format(insertId, reporterName, catMeta.label, title))

    sendDiscordLog(
        ('New Ticket #%d — %s'):format(insertId, title),
        description,
        catMeta.color,
        {
            { name = 'ผู้แจ้ง (Player)', value = ('%s (ID: %d)'):format(reporterName, source), inline = true },
            { name = 'หมวดหมู่ (Category)', value = catMeta.label, inline = true },
            { name = 'พิกัด (Coords)', value = ('`%.2f, %.2f, %.2f`'):format(x, y, z), inline = false }
        }
    )

    cb({
        ok = true,
        ticketId = insertId,
        message = ('ส่ง Ticket #%d เรียบร้อยแล้ว ทีมงานจะตรวจสอบโดยเร็ว'):format(insertId)
    })
end)

-- Callback: Fetch tickets for Admin Dashboard
ESX.RegisterServerCallback('kuro_tickets:server:getTickets', function(source, cb, filterStatus)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not isAdmin(xPlayer) then
        return cb({ ok = false, message = 'คุณไม่มีสิทธิ์เข้าถึงหน้าผู้ดูแลระบบ', tickets = {} })
    end

    local rows
    if type(filterStatus) == 'string' and Config.ValidStatuses[filterStatus] then
        rows = MySQL.query.await(
            [[
                SELECT id, reporter_identifier, reporter_name, category, title, description,
                       coords_x, coords_y, coords_z, status, assigned_to, resolution_note,
                       DATE_FORMAT(created_at, '%Y-%m-%d %H:%i') AS created_at
                FROM kuro_tickets
                WHERE status = ?
                ORDER BY id DESC
                LIMIT ?
            ]],
            { filterStatus, Config.MaxFetchLimit }
        )
    else
        rows = MySQL.query.await(
            [[
                SELECT id, reporter_identifier, reporter_name, category, title, description,
                       coords_x, coords_y, coords_z, status, assigned_to, resolution_note,
                       DATE_FORMAT(created_at, '%Y-%m-%d %H:%i') AS created_at
                FROM kuro_tickets
                ORDER BY FIELD(status, 'open', 'in_progress', 'resolved'), id DESC
                LIMIT ?
            ]],
            { Config.MaxFetchLimit }
        )
    end

    cb({ ok = true, tickets = rows or {} })
end)

-- Callback: Update ticket status / assign admin / save resolution note
ESX.RegisterServerCallback('kuro_tickets:server:updateTicket', function(source, cb, data)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not isAdmin(xPlayer) then
        return cb({ ok = false, message = 'ไม่มีสิทธิ์ดำเนินการ' })
    end

    if type(data) ~= 'table' then
        return cb({ ok = false, message = 'ข้อมูลไม่ถูกต้อง' })
    end

    local ticketId = tonumber(data.id)
    local status = trim(data.status)
    local note = trim(data.resolution_note)

    if not ticketId or ticketId <= 0 then
        return cb({ ok = false, message = 'รหัส Ticket ไม่ถูกต้อง' })
    end

    if not Config.ValidStatuses[status] then
        return cb({ ok = false, message = 'สถานะไม่ถูกต้อง' })
    end

    if #note > Config.MaxNoteLength then
        return cb({ ok = false, message = ('หมายเหตุยาวเกิน %d ตัวอักษร'):format(Config.MaxNoteLength) })
    end

    local adminName = xPlayer.getName()
    local affected = MySQL.update.await(
        [[
            UPDATE kuro_tickets
            SET status = ?, assigned_to = ?, resolution_note = ?
            WHERE id = ?
        ]],
        { status, adminName, note ~= '' and note or nil, ticketId }
    )

    if not affected or affected == 0 then
        return cb({ ok = false, message = 'ไม่พบ Ticket ที่ระบุ' })
    end

    if status == 'resolved' then
        sendDiscordLog(
            ('Ticket #%d Resolved'):format(ticketId),
            note ~= '' and note or 'ปิดงานโดยไม่มีหมายเหตุเพิ่มเติม',
            3066993,
            {
                { name = 'ผู้ดำเนินการ (Admin)', value = adminName, inline = true },
                { name = 'สถานะ', value = 'Resolved', inline = true }
            }
        )
    end

    cb({ ok = true, message = ('อัปเดต Ticket #%d เป็น %s แล้ว'):format(ticketId, status) })
end)

-- Callback: Validate admin & return coordinates for safe teleport
ESX.RegisterServerCallback('kuro_tickets:server:getTeleportCoords', function(source, cb, ticketId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not isAdmin(xPlayer) then
        return cb({ ok = false, message = 'ไม่มีสิทธิ์ใช้งานคำสั่งวาร์ป' })
    end

    local id = tonumber(ticketId)
    if not id or id <= 0 then
        return cb({ ok = false, message = 'รหัส Ticket ไม่ถูกต้อง' })
    end

    local row = MySQL.single.await(
        'SELECT id, coords_x, coords_y, coords_z FROM kuro_tickets WHERE id = ?',
        { id }
    )

    if not row then
        return cb({ ok = false, message = 'ไม่พบข้อมูลพิกัดของ Ticket นี้' })
    end

    cb({
        ok = true,
        coords = {
            x = tonumber(row.coords_x) or 0.0,
            y = tonumber(row.coords_y) or 0.0,
            z = tonumber(row.coords_z) or 0.0
        }
    })
end)
