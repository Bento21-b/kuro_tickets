(() => {
    'use strict';

    const isFiveM = typeof window.GetParentResourceName === 'function';
    const resourceName = isFiveM ? window.GetParentResourceName() : 'kuro_tickets';

    // DOM refs
    const app = document.getElementById('app');
    const panel = document.querySelector('.panel');
    const panelTitle = document.getElementById('panel-title');
    const modePill = document.getElementById('mode-pill');
    const viewReport = document.getElementById('view-report');
    const viewAdmin = document.getElementById('view-admin');
    const toast = document.getElementById('toast');

    const previewBar = document.getElementById('preview-bar');
    const reportForm = document.getElementById('report-form');
    const inputCategory = document.getElementById('input-category');
    const inputTitle = document.getElementById('input-title');
    const inputDesc = document.getElementById('input-desc');
    const titleCounter = document.getElementById('title-counter');
    const descCounter = document.getElementById('desc-counter');
    const btnSubmitReport = document.getElementById('btn-submit-report');

    const ticketListEl = document.getElementById('ticket-list');
    const ticketDetailEl = document.getElementById('ticket-detail');

    // Local state
    let currentMode = 'report';
    let currentFilter = 'all';
    let ticketsCache = [];
    let selectedTicketId = null;

    // Mock dataset used ONLY in Browser Preview Mode (outside FiveM)
    let mockNextId = 104;
    let mockTickets = [
        {
            id: 103,
            reporter_identifier: 'char1:9a82b4c1',
            reporter_name: 'Kenji Takahashi',
            category: 'bug',
            title: 'จุดขายปลาท่าเรือ กด E แล้วเมนูไม่ขึ้น',
            description: 'ลองกด E หลายรอบตรงจุด NPC ท่าเรือตอนผู้เล่นออนไลน์เยอะ เมนูขายของไม่เด้งขึ้นมาและ F8 ไม่มีข้อความแจ้งเตือนครับ',
            coords_x: -1819.45,
            coords_y: -1211.20,
            coords_z: 13.02,
            status: 'open',
            assigned_to: null,
            resolution_note: '',
            created_at: '2026-12-09 19:42'
        },
        {
            id: 102,
            reporter_identifier: 'char1:44c8e120',
            reporter_name: 'Sora Watanabe',
            category: 'exploit',
            title: 'พบจุดกดขายของซ้ำรัวๆ ได้ตอนแลค',
            description: 'ตอนเซิฟหน่วงช่วงกิจกรรม กดปุ่มขายของย้ำ 2 ครั้งติดแล้วเงินเด้งเกินจำนวนของในกระเป๋าครับ แจ้งทีมงานช่วยตรวจสอบป้องกันให้ที',
            coords_x: 244.18,
            coords_y: -862.55,
            coords_z: 29.50,
            status: 'in_progress',
            assigned_to: 'Admin_Ren',
            resolution_note: 'กำลังเพิ่ม Server-side processing lock และ cooldown',
            created_at: '2026-12-09 19:15'
        },
        {
            id: 101,
            reporter_identifier: 'char1:77f10a99',
            reporter_name: 'Hana Sato',
            category: 'bug',
            title: 'ตัวละครตายแล้วเมาส์ค้างหน้า NUI',
            description: 'โดนชนตอนเปิดหน้าต่างร้านค้า พอเข้าสถานะหมดสติแล้วเคอร์เซอร์เมาส์ไม่หาย กด ESC ออกไม่ได้ต้องออกเข้าเมืองใหม่',
            coords_x: -512.10,
            coords_y: -255.80,
            coords_z: 35.61,
            status: 'resolved',
            assigned_to: 'Dev_Kuro',
            resolution_note: 'เพิ่ม handler esx:onPlayerDeath ปิด SetNuiFocus(false, false) เรียบร้อย',
            created_at: '2026-12-09 18:30'
        }
    ];

    const CATEGORY_LABELS = {
        bug: 'Bug / ระบบมีปัญหา',
        exploit: 'Exploit / ช่องโหว่',
        player: 'Player / แจ้งผู้เล่น',
        suggestion: 'Suggestion / เสนอแนะ'
    };

    const STATUS_LABELS = {
        open: 'Open',
        in_progress: 'In Progress',
        resolved: 'Resolved'
    };

    // XSS-safe HTML escaper
    function escapeHtml(value) {
        return String(value ?? '')
            .replace(/&/g, '&amp;')
            .replace(/</g, '&lt;')
            .replace(/>/g, '&gt;')
            .replace(/"/g, '&quot;')
            .replace(/'/g, '&#39;');
    }

    function showToast(message, type = 'success') {
        toast.textContent = message;
        toast.className = `toast ${type}`;
        clearTimeout(showToast._timer);
        showToast._timer = setTimeout(() => {
            toast.classList.add('hidden');
        }, 4000);
    }

    // Unified FiveM NUI fetch / Browser Preview mock transport
    async function postNui(endpoint, payload = {}) {
        if (isFiveM) {
            const resp = await fetch(`https://${resourceName}/${endpoint}`, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json; charset=UTF-8' },
                body: JSON.stringify(payload)
            });
            return resp.json();
        }
        return handleMockEndpoint(endpoint, payload);
    }

    function handleMockEndpoint(endpoint, payload) {
        if (endpoint === 'close') return { ok: true };

        if (endpoint === 'submitReport') {
            const title = String(payload.title || '').trim();
            const desc = String(payload.description || '').trim();
            if (title.length < 3 || desc.length < 5) {
                return { ok: false, message: 'กรุณากรอกหัวข้อและรายละเอียดให้ครบถ้วน' };
            }
            const id = mockNextId++;
            mockTickets.unshift({
                id,
                reporter_identifier: 'char1:demo_user',
                reporter_name: 'Demo Player',
                category: payload.category || 'bug',
                title,
                description: desc,
                coords_x: 195.42,
                coords_y: -933.77,
                coords_z: 30.69,
                status: 'open',
                assigned_to: null,
                resolution_note: '',
                created_at: new Date().toISOString().slice(0, 16).replace('T', ' ')
            });
            return {
                ok: true,
                ticketId: id,
                message: `ส่ง Ticket #${id} เรียบร้อยแล้ว (ลองกดสลับไปมุมมองแอดมินด้านบนเพื่อดูรายการที่เพิ่งสร้างได้เลย!)`
            };
        }

        if (endpoint === 'fetchTickets') {
            return { ok: true, tickets: [...mockTickets] };
        }

        if (endpoint === 'updateTicket') {
            const found = mockTickets.find((t) => t.id === Number(payload.id));
            if (!found) return { ok: false, message: 'ไม่พบ Ticket' };
            found.status = payload.status;
            found.assigned_to = 'Admin_Preview';
            found.resolution_note = payload.resolution_note || '';
            return { ok: true, message: `อัปเดต Ticket #${found.id} เป็น ${found.status} แล้ว` };
        }

        if (endpoint === 'teleportTicket') {
            const found = mockTickets.find((t) => t.id === Number(payload.id));
            if (!found) return { ok: false, message: 'ไม่พบพิกัด' };
            return {
                ok: true,
                coords: { x: found.coords_x, y: found.coords_y, z: found.coords_z },
                message: `จำลองวาร์ปไปยังพิกัด (${found.coords_x}, ${found.coords_y}, ${found.coords_z})`
            };
        }

        return { ok: false };
    }

    function openUI(mode) {
        currentMode = mode === 'admin' ? 'admin' : 'report';
        app.classList.remove('hidden');
        toast.classList.add('hidden');

        if (currentMode === 'admin') {
            panel.classList.remove('mode-report');
            panelTitle.textContent = 'Admin Ticket Dashboard';
            modePill.textContent = 'ADMIN CONSOLE';
            viewReport.classList.add('hidden');
            viewAdmin.classList.remove('hidden');
            loadTickets();
        } else {
            panel.classList.add('mode-report');
            panelTitle.textContent = 'แจ้งปัญหาภายในเซิร์ฟเวอร์';
            modePill.textContent = 'PLAYER REPORT';
            viewAdmin.classList.add('hidden');
            viewReport.classList.remove('hidden');
            inputTitle.focus();
        }
    }

    function closeUI() {
        if (!isFiveM) {
            showToast('อยู่ในโหมด Live Preview บนเบราว์เซอร์ (กดสลับมุมมองที่แถบด้านบนได้ครับ)', 'success');
            return;
        }
        app.classList.add('hidden');
        postNui('close');
    }

    async function loadTickets() {
        const res = await postNui('fetchTickets', { status: 'all' });
        if (!res || !res.ok) {
            showToast((res && res.message) || 'โหลดรายการไม่สำเร็จ', 'error');
            return;
        }
        ticketsCache = Array.isArray(res.tickets) ? res.tickets : [];
        updateTabCounts();
        renderTicketList();

        if (selectedTicketId) {
            const exists = ticketsCache.find((t) => t.id === selectedTicketId);
            if (exists) {
                renderTicketDetail(exists);
            } else {
                selectedTicketId = null;
                ticketDetailEl.innerHTML = '<div class="empty-state">เลือกรายการ Ticket ทางซ้ายเพื่อดูรายละเอียด</div>';
            }
        } else if (ticketsCache.length > 0) {
            selectedTicketId = ticketsCache[0].id;
            renderTicketList();
            renderTicketDetail(ticketsCache[0]);
        }
    }

    function updateTabCounts() {
        document.getElementById('cnt-all').textContent = ticketsCache.length;
        document.getElementById('cnt-open').textContent = ticketsCache.filter((t) => t.status === 'open').length;
        document.getElementById('cnt-progress').textContent = ticketsCache.filter((t) => t.status === 'in_progress').length;
        document.getElementById('cnt-resolved').textContent = ticketsCache.filter((t) => t.status === 'resolved').length;
    }

    function renderTicketList() {
        const filtered = currentFilter === 'all'
            ? ticketsCache
            : ticketsCache.filter((t) => t.status === currentFilter);

        if (filtered.length === 0) {
            ticketListEl.innerHTML = '<div class="empty-state">ไม่มี Ticket ในหมวดนี้</div>';
            return;
        }

        ticketListEl.innerHTML = filtered
            .map((t) => {
                const selectedClass = t.id === selectedTicketId ? 'selected' : '';
                const badgeClass = `badge-${escapeHtml(t.status)}`;
                const statusLabel = STATUS_LABELS[t.status] || t.status;
                return `
                    <div class="ticket-item ${selectedClass}" data-id="${Number(t.id)}">
                        <div class="ticket-item-top">
                            <span>#${Number(t.id)} • ${escapeHtml(CATEGORY_LABELS[t.category] || t.category)}</span>
                            <span class="badge ${badgeClass}">${escapeHtml(statusLabel)}</span>
                        </div>
                        <div class="ticket-item-title">${escapeHtml(t.title)}</div>
                        <div class="ticket-item-meta">
                            <span>${escapeHtml(t.reporter_name)}</span>
                            <span>${escapeHtml(t.created_at || '')}</span>
                        </div>
                    </div>
                `;
            })
            .join('');
    }

    function renderTicketDetail(ticket) {
        const statusLabel = STATUS_LABELS[ticket.status] || ticket.status;
        const coordsText = `${Number(ticket.coords_x).toFixed(2)}, ${Number(ticket.coords_y).toFixed(2)}, ${Number(ticket.coords_z).toFixed(2)}`;

        ticketDetailEl.innerHTML = `
            <div class="detail-header">
                <div>
                    <div class="meta-label">Ticket #${Number(ticket.id)} • ${escapeHtml(CATEGORY_LABELS[ticket.category] || ticket.category)}</div>
                    <h2 class="detail-title">${escapeHtml(ticket.title)}</h2>
                </div>
                <span class="badge badge-${escapeHtml(ticket.status)}">${escapeHtml(statusLabel)}</span>
            </div>

            <div class="detail-meta-grid">
                <div class="meta-box">
                    <div class="meta-label">ผู้แจ้ง (Character)</div>
                    <div class="meta-val">${escapeHtml(ticket.reporter_name)}</div>
                </div>
                <div class="meta-box">
                    <div class="meta-label">เวลาที่แจ้ง</div>
                    <div class="meta-val">${escapeHtml(ticket.created_at || '-')}</div>
                </div>
                <div class="meta-box">
                    <div class="meta-label">พิกัดจุดเกิดเหตุ (Server Coords)</div>
                    <div class="meta-val">${escapeHtml(coordsText)}</div>
                </div>
                <div class="meta-box">
                    <div class="meta-label">ผู้รับผิดชอบ (Assigned Admin)</div>
                    <div class="meta-val">${escapeHtml(ticket.assigned_to || 'ยังไม่มีผู้รับงาน')}</div>
                </div>
            </div>

            <div>
                <div class="meta-label" style="margin-bottom:6px;">รายละเอียดจากผู้เล่น</div>
                <div class="desc-box">${escapeHtml(ticket.description)}</div>
            </div>

            <div class="form-row">
                <label for="admin-note">หมายเหตุการแก้ไข (Resolution Note)</label>
                <input
                    type="text"
                    id="admin-note"
                    maxlength="500"
                    placeholder="ระบุวิธีแก้ปัญหาหรือบันทึกไว้ให้ทีมงาน..."
                    value="${escapeHtml(ticket.resolution_note || '')}"
                />
            </div>

            <div class="action-bar">
                <button type="button" class="btn btn-ghost btn-sm" id="btn-tp" data-id="${Number(ticket.id)}">
                    วาร์ปไปจุดเกิดเหตุ
                </button>
                <button type="button" class="btn btn-primary btn-sm" id="btn-claim" data-id="${Number(ticket.id)}">
                    รับงาน (In Progress)
                </button>
                <button type="button" class="btn btn-success btn-sm" id="btn-resolve" data-id="${Number(ticket.id)}">
                    ปิดงาน (Resolved)
                </button>
            </div>
        `;

        document.getElementById('btn-tp').addEventListener('click', async () => {
            const res = await postNui('teleportTicket', { id: ticket.id });
            if (res && res.ok) {
                showToast(res.message || `กำลังวาร์ปไปยัง Ticket #${ticket.id}`, 'success');
            } else {
                showToast((res && res.message) || 'วาร์ปไม่สำเร็จ', 'error');
            }
        });

        document.getElementById('btn-claim').addEventListener('click', () => updateStatus(ticket.id, 'in_progress'));
        document.getElementById('btn-resolve').addEventListener('click', () => updateStatus(ticket.id, 'resolved'));
    }

    async function updateStatus(ticketId, status) {
        const noteEl = document.getElementById('admin-note');
        const note = noteEl ? noteEl.value.trim() : '';
        const res = await postNui('updateTicket', {
            id: ticketId,
            status,
            resolution_note: note
        });
        if (res && res.ok) {
            showToast(res.message || 'อัปเดตสำเร็จ', 'success');
            await loadTickets();
        } else {
            showToast((res && res.message) || 'อัปเดตไม่สำเร็จ', 'error');
        }
    }

    // Event bindings
    document.getElementById('btn-close').addEventListener('click', closeUI);
    document.getElementById('btn-cancel-report').addEventListener('click', closeUI);
    document.getElementById('btn-refresh').addEventListener('click', loadTickets);

    document.getElementById('category-grid').addEventListener('click', (e) => {
        const card = e.target.closest('.cat-card');
        if (!card) return;
        document.querySelectorAll('.cat-card').forEach((el) => el.classList.remove('active'));
        card.classList.add('active');
        inputCategory.value = card.dataset.cat;
    });

    inputTitle.addEventListener('input', () => {
        titleCounter.textContent = `${inputTitle.value.length} / 100`;
    });

    inputDesc.addEventListener('input', () => {
        descCounter.textContent = `${inputDesc.value.length} / 1000`;
    });

    reportForm.addEventListener('submit', async (e) => {
        e.preventDefault();
        btnSubmitReport.disabled = true;
        try {
            const res = await postNui('submitReport', {
                category: inputCategory.value,
                title: inputTitle.value.trim(),
                description: inputDesc.value.trim()
            });
            if (res && res.ok) {
                showToast(res.message || 'ส่ง Ticket สำเร็จ', 'success');
                reportForm.reset();
                inputCategory.value = 'bug';
                titleCounter.textContent = '0 / 100';
                descCounter.textContent = '0 / 1000';
                document.querySelectorAll('.cat-card').forEach((el, idx) => {
                    el.classList.toggle('active', idx === 0);
                });
            } else {
                showToast((res && res.message) || 'ส่ง Ticket ไม่สำเร็จ', 'error');
            }
        } finally {
            btnSubmitReport.disabled = false;
        }
    });

    document.getElementById('filter-tabs').addEventListener('click', (e) => {
        const tab = e.target.closest('.tab');
        if (!tab) return;
        document.querySelectorAll('.tab').forEach((el) => el.classList.remove('active'));
        tab.classList.add('active');
        currentFilter = tab.dataset.status;
        renderTicketList();
    });

    ticketListEl.addEventListener('click', (e) => {
        const item = e.target.closest('.ticket-item');
        if (!item) return;
        selectedTicketId = Number(item.dataset.id);
        const ticket = ticketsCache.find((t) => t.id === selectedTicketId);
        renderTicketList();
        if (ticket) renderTicketDetail(ticket);
    });

    window.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && !app.classList.contains('hidden')) {
            closeUI();
        }
    });

    // FiveM NUI message listener
    window.addEventListener('message', (event) => {
        const data = event.data;
        if (!data || !data.action) return;
        if (data.action === 'open') {
            openUI(data.mode);
        } else if (data.action === 'close') {
            app.classList.add('hidden');
        }
    });

    // Enable Interactive Preview Mode automatically when opened in a normal browser
    if (!isFiveM) {
        document.body.classList.add('browser-preview');
        previewBar.classList.remove('hidden');

        const urlMode = new URLSearchParams(window.location.search).get('mode');
        openUI(urlMode === 'report' ? 'report' : 'admin');

        document.getElementById('btn-preview-report').addEventListener('click', () => openUI('report'));
        document.getElementById('btn-preview-admin').addEventListener('click', () => openUI('admin'));
    }
})();
