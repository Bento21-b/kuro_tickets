Config = {}

-- Commands
Config.ReportCommand = 'report'
Config.AdminCommand = 'tickets'

-- Optional Keybind for Admins (set to '' to disable)
Config.AdminKeybind = 'F10'

-- ESX Groups allowed to access Admin Dashboard & Teleport
Config.AdminGroups = {
    ['admin'] = true,
    ['superadmin'] = true,
    ['mod'] = true
}

-- Anti-Spam Cooldown (seconds between player reports)
Config.ReportCooldownSeconds = 60

-- Input Validation Limits (enforced server-side)
Config.MaxTitleLength = 100
Config.MaxDescriptionLength = 1000
Config.MaxNoteLength = 500
Config.MaxFetchLimit = 100

-- Allowed Report Categories (whitelist)
Config.Categories = {
    ['bug'] = { label = 'Bug / ระบบมีปัญหา', color = 15158332 },
    ['exploit'] = { label = 'Exploit / ช่องโหว่', color = 10038562 },
    ['player'] = { label = 'Player / แจ้งผู้เล่น', color = 15105570 },
    ['suggestion'] = { label = 'Suggestion / เสนอแนะ', color = 3447003 }
}

-- Allowed Ticket Statuses (whitelist)
Config.ValidStatuses = {
    ['open'] = true,
    ['in_progress'] = true,
    ['resolved'] = true
}

-- Discord Webhook URL (leave empty string '' to disable webhook safely)
-- NOTE: In production, prefer reading this from server.cfg via GetConvar('kuro_tickets_webhook', '')
Config.DiscordWebhook = GetConvar('kuro_tickets_webhook', '')
Config.DiscordBotName = 'Kuro Tickets Monitor'
