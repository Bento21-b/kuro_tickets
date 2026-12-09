Config = {}

Config.ReportCommand = 'report'
Config.AdminCommand = 'tickets'
Config.AdminKeybind = 'F10' -- ใส่ '' ถ้าไม่ต้องการผูกปุ่ม

Config.AdminGroups = {
    ['admin'] = true,
    ['superadmin'] = true,
    ['mod'] = true
}

Config.ReportCooldownSeconds = 60

Config.MaxTitleLength = 100
Config.MaxDescriptionLength = 1000
Config.MaxNoteLength = 500
Config.MaxFetchLimit = 100

Config.Categories = {
    ['bug'] = { label = 'Bug / ระบบมีปัญหา', color = 15158332 },
    ['exploit'] = { label = 'Exploit / ช่องโหว่', color = 10038562 },
    ['player'] = { label = 'Player / แจ้งผู้เล่น', color = 15105570 },
    ['suggestion'] = { label = 'Suggestion / เสนอแนะ', color = 3447003 }
}

Config.ValidStatuses = {
    ['open'] = true,
    ['in_progress'] = true,
    ['resolved'] = true
}

Config.DiscordBotName = 'Kuro Tickets'
