-- NOTE: Zero polling loops in this client script -> guaranteed 0.00ms idle resmon.
local isUiOpen = false

local function setUiState(open, mode)
    isUiOpen = open
    SetNuiFocus(open, open)
    SendNUIMessage({
        action = open and 'open' or 'close',
        mode = mode or 'report'
    })
end

-- Safely teleport admin with collision preloading so ped does not fall through map
local function teleportSafely(coords)
    local ped = PlayerPedId()
    local x, y, z = coords.x + 0.0, coords.y + 0.0, coords.z + 0.5

    DoScreenFadeOut(250)
    Wait(260)

    RequestCollisionAtCoord(x, y, z)
    SetEntityCoords(ped, x, y, z, false, false, false, false)

    local timeout = GetGameTimer() + 3000
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < timeout do
        Wait(50)
    end

    DoScreenFadeIn(250)
    ESX.ShowNotification(('วาร์ปไปยังพิกัด %.1f, %.1f, %.1f เรียบร้อย'):format(x, y, z))
end

-- Command: Player opens /report UI
RegisterCommand(Config.ReportCommand, function()
    if isUiOpen then return end
    setUiState(true, 'report')
end, false)

-- Command: Admin opens /tickets dashboard (verified server-side)
RegisterCommand(Config.AdminCommand, function()
    if isUiOpen then return end
    ESX.TriggerServerCallback('kuro_tickets:server:isAdmin', function(allowed)
        if not allowed then
            ESX.ShowNotification('~r~คุณไม่มีสิทธิ์เข้าถึงหน้าจัดการ Ticket')
            return
        end
        setUiState(true, 'admin')
    end)
end, false)

if Config.AdminKeybind and Config.AdminKeybind ~= '' then
    RegisterKeyMapping(Config.AdminCommand, 'Open Kuro Tickets Admin Dashboard', 'keyboard', Config.AdminKeybind)
end

-- NUI Callbacks
RegisterNUICallback('close', function(_, cb)
    setUiState(false)
    cb({ ok = true })
end)

RegisterNUICallback('submitReport', function(data, cb)
    ESX.TriggerServerCallback('kuro_tickets:server:createTicket', function(res)
        cb(res or { ok = false, message = 'ไม่สามารถเชื่อมต่อเซิร์ฟเวอร์ได้' })
    end, data)
end)

RegisterNUICallback('fetchTickets', function(data, cb)
    local status = type(data) == 'table' and data.status or 'all'
    ESX.TriggerServerCallback('kuro_tickets:server:getTickets', function(res)
        cb(res or { ok = false, tickets = {} })
    end, status)
end)

RegisterNUICallback('updateTicket', function(data, cb)
    ESX.TriggerServerCallback('kuro_tickets:server:updateTicket', function(res)
        cb(res or { ok = false, message = 'อัปเดตไม่สำเร็จ' })
    end, data)
end)

RegisterNUICallback('teleportTicket', function(data, cb)
    local ticketId = type(data) == 'table' and data.id or nil
    ESX.TriggerServerCallback('kuro_tickets:server:getTeleportCoords', function(res)
        if res and res.ok and res.coords then
            setUiState(false)
            CreateThread(function()
                teleportSafely(res.coords)
            end)
        end
        cb(res or { ok = false, message = 'วาร์ปไม่สำเร็จ' })
    end, ticketId)
end)

-- Live alert sound for online admins when new ticket arrives
RegisterNetEvent('kuro_tickets:client:adminAlert', function()
    PlaySoundFrontend(-1, 'ATM_WINDOW', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
end)

-- Prevent stuck NUI cursor if player dies or resource restarts
AddEventHandler('esx:onPlayerDeath', function()
    if isUiOpen then
        setUiState(false)
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName == GetCurrentResourceName() and isUiOpen then
        SetNuiFocus(false, false)
        isUiOpen = false
    end
end)
