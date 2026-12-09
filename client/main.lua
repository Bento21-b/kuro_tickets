local isUiOpen = false

local function setUiState(open, mode)
    isUiOpen = open
    SetNuiFocus(open, open)
    SendNUIMessage({
        action = open and 'open' or 'close',
        mode = mode or 'report'
    })
end

-- ล็อกตำแหน่ง entity ไว้ระหว่างรอ collision โหลด กันวาร์ปแล้วร่วงใต้แมพ
local function teleportSafely(coords)
    local ped = PlayerPedId()
    local entity = IsPedInAnyVehicle(ped, false) and GetVehiclePedIsIn(ped, false) or ped
    local x = coords.x + 0.0
    local y = coords.y + 0.0
    local z = coords.z + 0.5

    DoScreenFadeOut(250)
    Wait(260)

    FreezeEntityPosition(entity, true)
    RequestCollisionAtCoord(x, y, z)
    SetEntityCoords(entity, x, y, z, false, false, false, false)

    local timeout = GetGameTimer() + 3000
    while not HasCollisionLoadedAroundEntity(entity) and GetGameTimer() < timeout do
        Wait(50)
    end

    FreezeEntityPosition(entity, false)
    DoScreenFadeIn(250)
    ESX.ShowNotification(('วาร์ปไปยังพิกัด %.1f, %.1f, %.1f เรียบร้อย'):format(x, y, z))
end

RegisterCommand(Config.ReportCommand, function()
    if isUiOpen or IsPauseMenuActive() then return end
    setUiState(true, 'report')
end, false)

RegisterCommand(Config.AdminCommand, function()
    if isUiOpen or IsPauseMenuActive() then return end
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

RegisterNetEvent('kuro_tickets:client:adminAlert', function()
    PlaySoundFrontend(-1, 'ATM_WINDOW', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
end)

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
