// vanta-pawnshop page: the counter. Shows what the server sent (prices, what you carry, your melt) and asks the
// server for every sale, melt and pickup. Every name is put in as text, never as HTML.
(() => {
    const IN_GAME = typeof GetParentResourceName === 'function';
    const $ = (id) => document.getElementById(id);
    const post = (name, data) => IN_GAME
        ? fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data || {}) }).then((r) => r.json()).catch(() => ({}))
        : Promise.resolve(preview(name, data));

    $('pawnIcon').innerHTML = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="15" r="6"/><path d="M9 4h6l-1.5 5h-3z"/></svg>';

    let menu = { sell: [], melt: [], melting: null, max: 100 };
    let text = {};
    let tab = 'sell';
    let timer = null;

    const t = (key, fallback, value) => String(text[key] || fallback).replace('{v}', value ?? '');
    const num = (v) => (Number.isFinite(Number(v)) ? Math.floor(Number(v)) : 0);
    const clock = (s) => { s = Math.max(0, num(s)); return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; };

    function el(tag, cls, content) {
        const e = document.createElement(tag);
        if (cls) e.className = cls;
        if (content !== undefined) e.textContent = String(content);
        return e;
    }

    function row(entry, sub, button, action) {
        const li = el('li', 'pawn__row');
        const info = el('div');
        info.appendChild(el('strong', '', `${entry.label} × ${num(entry.have)}`));
        info.appendChild(el('small', '', sub));
        const input = el('input', 'v-input');
        input.type = 'number';
        input.min = '1';
        input.max = String(Math.min(num(entry.have), num(menu.max) || 100));
        input.value = input.max;
        const btn = el('button', 'v-btn v-btn--primary', button);
        btn.type = 'button';
        btn.addEventListener('click', () => send(action, { item: String(entry.item), amount: num(input.value) }));
        li.append(info, input, btn);
        return li;
    }

    function render() {
        $('tabSell').setAttribute('aria-pressed', String(tab === 'sell'));
        $('tabMelt').setAttribute('aria-pressed', String(tab === 'melt'));
        const list = $('pawnList');
        list.textContent = '';
        const entries = Array.isArray(menu[tab]) ? menu[tab] : [];
        for (const e of entries) {
            if (tab === 'sell') list.appendChild(row(e, `$${num(e.price)} each`, t('sell', 'Sell'), 'sell'));
            else list.appendChild(row(e, `${e.gives || ''} · ${clock(e.seconds)} each`, t('submit', 'Melt'), 'melt'));
        }
        if (!entries.length) list.appendChild(el('li', 'pawn__row is-empty', tab === 'sell' ? t('nothing_to_sell', 'You have nothing I buy') : t('nothing_to_melt', 'You have nothing I melt')));
        renderStatus();
    }

    function renderStatus() {
        const m = menu.melting;
        $('pawnStatus').classList.toggle('is-hidden', !m);
        if (!m) return;
        const left = num(m.readyIn);
        $('statusText').textContent = `${m.label} × ${num(m.amount)} · ${left > 0 ? t('ready_in', 'Ready in {v}', clock(left)) : t('ready', 'Ready for pickup')}`;
        $('pickup').classList.toggle('is-hidden', left > 0);
    }

    // Counts the melt down locally; the server decides when it is really done
    function tick() {
        clearInterval(timer);
        timer = setInterval(() => {
            if (menu.melting && num(menu.melting.readyIn) > 0) {
                menu.melting.readyIn = num(menu.melting.readyIn) - 1;
                renderStatus();
            }
        }, 1000);
    }

    function show(data) {
        if (!data || typeof data !== 'object') return;
        menu = { sell: data.sell || [], melt: data.melt || [], melting: data.melting || null, max: data.max || 100 };
        render();
    }

    function send(action, data) {
        post(action, data).then((r) => { if (r && r.ok) show(r.data); });
    }

    function open(d) {
        text = d.text && typeof d.text === 'object' ? d.text : {};
        $('pawnTitle').textContent = t('title', 'Pawn Shop');
        $('tabSell').textContent = t('sell', 'Sell Items');
        $('tabMelt').textContent = t('melt', 'Melt Items');
        $('pickup').textContent = t('melt_pickup', 'Pickup');
        tab = 'sell';
        show(d.data);
        tick();
        $('pawn').classList.remove('is-hidden');
    }

    function hide() {
        clearInterval(timer);
        $('pawn').classList.add('is-hidden');
    }

    function close() {
        if ($('pawn').classList.contains('is-hidden')) return;
        hide();
        post('close');
    }

    $('tabSell').addEventListener('click', () => { tab = 'sell'; render(); });
    $('tabMelt').addEventListener('click', () => { tab = 'melt'; render(); });
    $('pickup').addEventListener('click', () => send('pickup'));
    $('pawnClose').addEventListener('click', close);
    window.addEventListener('keydown', (e) => { if (e.key === 'Escape') close(); });
    window.addEventListener('message', (e) => {
        const d = e.data || {};
        if (d.action === 'open') open(d);
        if (d.action === 'close') hide();
    });

    // Browser preview: a fake server
    const sample = {
        sell: [
            { item: 'goldchain', label: 'Golden Chain', price: 74, have: 6 },
            { item: 'rolex', label: 'Golden Watch', price: 91, have: 2 },
            { item: 'laptop', label: '<b>not bold</b>', price: 60, have: 1 },
        ],
        melt: [{ item: 'goldchain', label: 'Golden Chain', have: 6, seconds: 9, gives: '2 x Gold Bar' }],
        melting: null,
        max: 100,
    };
    function preview(name, data) {
        console.log('[preview]', name, data);
        if (name === 'sell' || name === 'melt') {
            const list = sample[name];
            const e = list.find((x) => x.item === data.item);
            const n = Math.min(num(data.amount), e ? e.have : 0);
            if (!e || n < 1) return { ok: true, data: sample };
            e.have -= n;
            if (name === 'melt') sample.melting = { label: e.label, amount: n, readyIn: n * e.seconds };
            for (const k of ['sell', 'melt']) sample[k] = sample[k].filter((x) => x.have > 0);
            return { ok: true, data: sample };
        }
        if (name === 'pickup') { sample.melting = null; return { ok: true, data: sample }; }
        return {};
    }

    if (IN_GAME) {
        post('vantaAccent').then((d) => { if (d && /^#[0-9a-f]{3,8}$/i.test(d.accent || '')) document.documentElement.style.setProperty('--v-accent', d.accent); });
    } else {
        document.body.style.background = 'radial-gradient(ellipse at 60% 40%, #64748b, #1e293b 60%, #0f172a)';
        open({ data: sample, text: {} });
    }
})();
