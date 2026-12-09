# kuro_tickets — In-Game Bug Report & Admin Ticket Dashboard (FiveM ESX Legacy)

ระบบแจ้งปัญหา/บัคภายในเซิร์ฟเวอร์ FiveM พร้อมหน้าต่าง **Admin Ticket Dashboard** ออกแบบสำหรับเซิร์ฟเวอร์แนว Roleplay (`ESX Legacy` + `oxmysql`) ที่เน้นความเสถียร ปลอดภัยฝั่ง Server และกินทรัพยากรต่ำมาก (`0.00ms` idle)

---

## จุดเด่นด้านวิศวกรรม (Engineering Highlights)

| ด้าน | รายละเอียดการออกแบบ |
| :--- | :--- |
| **Performance (`resmon`)** | **0.00ms Idle** — ไม่มี `while true` polling loop ใน Client ทำงานแบบ Event & Command Driven ล้วน |
| **Server-Side Security** | เช็กสิทธิ์ Admin (`Config.AdminGroups`), ดึงพิกัดผู้เล่น (`GetEntityCoords(GetPlayerPed(source))`), นับความยาวข้อความไทยด้วย `utf8.len()` และ Whitelist หมวดหมู่/สถานะ **บน Server ทั้งหมด** |
| **Anti-Spam & Memory Safety** | จำกัด Cooldown ต่อผู้เล่นบน Server และเคลียร์ cache ใน `playerDropped` ป้องกัน Memory Leak |
| **Database & SQLi Safe** | ใช้ `oxmysql` แบบ async parameterized query (`?`) พร้อม SQL Index สำหรับคิวรีตามสถานะและเวลา (`idx_status_created`) |
| **Frontend Security (NUI)** | เขียนด้วย Vanilla HTML/CSS/JS เบาและโหลดไว พร้อมฟังก์ชัน `escapeHtml()` ป้องกัน XSS ทุกช่องแสดงผล |
| **UX & Stability** | คืนค่า `SetNuiFocus(false, false)` อัตโนมัติเมื่อผู้เล่นตาย (`esx:onPlayerDeath`) หรือรีสตาร์ทสคริปต์ (`onResourceStop`) และฟรีซตัวละคร/รถระหว่างรอ `RequestCollisionAtCoord` โหลด กันวาร์ปตกแมพ |
| **Team Workflow** | แจ้งเตือนแอดมินออนไลน์ในเกมทันที + ส่ง Rich Embed เข้า **Discord Webhook** (อ่านค่า Convar เฉพาะฝั่ง Server ใน `server/main.lua` ไม่ปะปนใน Shared Config) |

---

## Tech Stack
- **Server / Client:** Lua 5.4 (`fx_version 'cerulean'`)
- **Framework:** `es_extended` (ESX Legacy via `@es_extended/imports.lua`)
- **Database:** MySQL / MariaDB (`oxmysql`)
- **UI (NUI):** Vanilla HTML5, CSS3, JavaScript (ES6+)

---

## โครงสร้างไฟล์ (Project Structure)

```text
kuro_tickets/
├── fxmanifest.lua      # Manifest (cerulean + lua54 + ESX/oxmysql imports)
├── config.lua          # ตั้งค่าคำสั่ง, กลุ่มแอดมิน, Cooldown, หมวดหมู่ และ Convar Webhook
├── sql/
│   └── install.sql     # สคริปต์สร้างตาราง kuro_tickets + Indexes
├── server/
│   └── main.lua        # Validation, Anti-Spam, oxmysql queries, Admin Auth, Discord Webhook
├── client/
│   └── main.lua        # Commands, Keybind, NUI bridge, Safe Collision Teleport, Cleanup handlers
└── html/
    ├── index.html      # หน้าจอ /report (ผู้เล่น) และ /tickets (แอดมิน)
    ├── style.css       # Dark Red-Black Theme
    └── app.js          # XSS-safe NUI logic + Browser Live Preview Mode
```

---

## วิธีติดตั้ง (Installation)

1. นำไฟล์ `sql/install.sql` ไปรันในฐานข้อมูล MariaDB / MySQL ของเซิร์ฟเวอร์
2. คัดลอกโฟลเดอร์ `kuro_tickets` ไปไว้ใน `resources/[local]/kuro_tickets`
3. เพิ่มใน `server.cfg`:
   ```cfg
   # (ตัวเลือก) ใส่ Discord Webhook ผ่าน Convar เพื่อไม่ให้หลุดเข้า Git
   set kuro_tickets_webhook "https://discord.com/api/webhooks/YOUR_ID/YOUR_TOKEN"

   ensure oxmysql
   ensure es_extended
   ensure kuro_tickets
   ```
4. คำสั่งใช้งานในเกม:
   - `/report` — เปิดหน้าต่างแจ้งบัค/ปัญหา (ผู้เล่นทุกคน)
   - `/tickets` หรือปุ่ม `F10` — เปิดหน้าต่าง Admin Ticket Dashboard (เฉพาะกลุ่มใน `Config.AdminGroups`)

---

## การทดสอบ UI บนเบราว์เซอร์ (Live NUI Preview)
สามารถเปิดไฟล์ `html/index.html` ด้วยเบราว์เซอร์ทั่วไปได้ทันที โค้ดจะตรวจจับว่าไม่ได้รันใน FiveM (`typeof GetParentResourceName !== 'function'`) และสลับเข้าสู่โหมด **Live Preview พร้อมข้อมูลจำลอง** ให้ทดลองกดส่ง Ticket, กรองสถานะ, รับงาน และปิดงานได้ทันที
