(() => {
  'use strict';
  const resource = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'd8-admin';
  const $ = (id) => document.getElementById(id);
  const root = $('root');
  let state = null;
  let selected = null;
  let pending = null;

  const post = (name, data) => fetch(`https://${resource}/${name}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data || {}),
  }).catch(() => {});
  const act = (action, target, data) => post('act', { action, target, data: data || {} });
  const list = (v) => Array.isArray(v) ? v : (v && typeof v === 'object' ? Object.values(v) : []);
  const el = (tag, props, children) => {
    const e = document.createElement(tag);
    Object.entries(props || {}).forEach(([k, v]) => {
      if (k === 'class') e.className = v; else if (k === 'text') e.textContent = v; else if (k.startsWith('on')) e[k] = v; else e.setAttribute(k, v);
    });
    (children || []).forEach((c) => c && e.appendChild(c));
    return e;
  };

  // What each button does: [label, action, the right it needs, form (null, 'text', 'reason' or 'ban'), danger]
  const BUTTONS = [
    ['Go to', 'goto', 'teleport'], ['Bring here', 'bring', 'teleport'], ['Spectate', 'spectate', 'spectate'], ['Heal', 'heal', 'heal'],
    ['Revive', 'revive', 'revive'], ['Freeze', 'freeze', 'freeze'], ['Message', 'message', 'message', 'text'],
    ['Kill', 'kill', 'kill', null, true], ['Kick', 'kick', 'kick', 'reason', true], ['Ban', 'ban', 'ban', 'ban', true],
  ];

  function askFor(player, label, action, form) {
    pending = { player, action, form };
    $('form').hidden = false;
    $('formLabel').textContent = form === 'text' ? 'Message to ' + player.name : 'Reason (' + label.toLowerCase() + ' ' + player.name + ')';
    $('formText').value = '';
    $('formOk').textContent = label;
    const duration = $('formDuration');
    duration.hidden = form !== 'ban';
    if (form === 'ban') {
      duration.textContent = '';
      list(state.bans).forEach((d) => duration.appendChild(el('option', { value: d, text: d === 'permanent' ? 'Permanent' : d })));
    }
    $('formText').focus();
  }

  function renderDetail() {
    const players = list(state.players);
    const p = players.find((x) => x.source === selected);
    $('pick').hidden = !!p;
    $('card').hidden = !p;
    if (!p) { $('form').hidden = true; return; }
    $('who').textContent = p.name + (p.source === state.me ? ' (you)' : '');
    $('where').textContent = `id ${p.source}   ${p.x}, ${p.y}, ${p.z}`;
    const actions = $('actions');
    actions.textContent = '';
    const rights = state.rights || {};
    BUTTONS.forEach(([label, action, right, form, danger]) => {
      if (!rights[right]) return;
      if (p.source === state.me && (action === 'goto' || action === 'bring' || action === 'spectate' || action === 'kick' || action === 'ban' || action === 'message')) return;
      const text = action === 'freeze' && p.frozen ? 'Unfreeze' : label;
      actions.appendChild(el('button', { class: 'act' + (danger ? ' danger' : ''), type: 'button', text, onclick: () => {
        if (form) askFor(p, label, action, form); else { $('form').hidden = true; act(action, p.source); }
      } }));
    });
  }

  function render() {
    const query = $('search').value.trim().toLowerCase();
    const players = list(state.players).filter((p) => !query || p.name.toLowerCase().includes(query) || String(p.source) === query);
    const box = $('players');
    box.textContent = '';
    if (players.length === 0) box.appendChild(el('p', { class: 'empty', text: 'No player by that name.' }));
    players.forEach((p) => {
      const tags = [];
      if (p.admin) tags.push(el('span', { class: 'tag', text: 'admin' }));
      if (p.frozen) tags.push(el('span', { class: 'tag', text: 'frozen' }));
      box.appendChild(el('button', { class: 'player' + (p.source === selected ? ' on' : ''), type: 'button', onclick: () => { selected = p.source; $('form').hidden = true; render(); } },
        [el('span', {}, [document.createTextNode(p.name + ' '), el('small', { text: '#' + p.source })]), el('span', {}, tags)]));
    });
    const rights = state.rights || {};
    $('self').hidden = !rights.modes && !rights.names;
    document.querySelectorAll('.toggle[data-mode]').forEach((b) => {
      b.hidden = !rights.modes;
      b.classList.toggle('on', !!(state.modes && state.modes[b.dataset.mode]));
    });
    $('names').hidden = !rights.names;
    $('itemsTab').hidden = !rights.give;
    if (!rights.give) showItems(false);
    $('names').classList.toggle('on', !!state.names);
    renderDetail();
  }

  // ---- Items page: search, pictures, amount, quality, to one player or everyone ----
  const icons = {};
  let items = [];
  let itemTotal = 0;
  let picked = null;
  let searchTimer = null;
  const BLANK = 'data:image/gif;base64,R0lGODlhAQABAAAAACw=';

  function askIcons(names) {
    names = names.filter((n) => n && !(n in icons)).slice(0, 100);
    if (!names.length) return;
    names.forEach((n) => { icons[n] = null; });
    fetch(`https://${resource}/__day8_icons`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ icons: names }) })
      .then((r) => r.json()).then((r) => {
        if (r && r.icons) Object.entries(r.icons).forEach(([n, d]) => { icons[n] = d; });
        const more = r && Array.isArray(r.more) ? r.more : [];
        more.forEach((n) => { delete icons[n]; });
        renderItems();
        if (more.length && more.length < names.length) askIcons(more);
      }).catch(() => {});
  }

  function loadItems(append) {
    const search = $('itemSearch').value.trim();
    fetch(`https://${resource}/items`, { method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ search, offset: append ? items.length : 0 }) })
      .then((r) => r.json()).then((r) => {
        const got = list(r && r.items);
        items = append ? items.concat(got) : got;
        itemTotal = Number(r && r.total) || items.length;
        renderItems();
        askIcons(got.map((it) => it.icon || it.name));
      }).catch(() => {});
  }

  function renderItems() {
    const grid = $('itemGrid');
    grid.textContent = '';
    $('itemCount').textContent = itemTotal ? `${itemTotal} items` : '';
    if (!items.length) grid.appendChild(el('p', { class: 'empty', text: 'No item by that name.' }));
    items.forEach((it) => {
      const img = el('img', { alt: '', src: icons[it.icon || it.name] || BLANK });
      grid.appendChild(el('button', { class: 'item' + (picked && picked.name === it.name ? ' on' : ''), type: 'button', title: it.name,
        onclick: () => pick(it) }, [img, el('span', { text: it.label || it.name })]));
    });
    $('itemMore').hidden = items.length >= itemTotal;
  }

  function pick(it) {
    picked = it;
    $('giveForm').hidden = false;
    $('giveName').textContent = it.label || it.name;
    $('giveId').textContent = it.name;
    $('giveIcon').src = icons[it.icon || it.name] || BLANK;
    $('giveQualityBox').hidden = !it.quality;
    $('giveAmount').max = String(state.maxAmount || 10000);
    const who = $('giveWho');
    who.textContent = '';
    const rights = state.rights || {};
    list(state.players).forEach((p) => who.appendChild(el('option', { value: String(p.source), text: p.name + (p.source === state.me ? ' (you)' : '') })));
    if (rights.giveall) who.appendChild(el('option', { value: 'all', text: 'Everyone in the game' }));
    who.value = String(selected || state.me);
    renderItems();
  }

  function showItems(on) {
    $('items').hidden = !on;
    $('cols').hidden = on;
    $('search').hidden = on;
    $('itemsTab').textContent = on ? 'Players' : 'Items';
    if (on && !items.length) loadItems(false);
  }

  function close() {
    root.hidden = true;
    post('close');
  }

  window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.action === 'show') { state = d; root.hidden = false; render(); }
    else if (d.action === 'modes' && state) { state.modes = d.modes; render(); }
    else if (d.action === 'close') root.hidden = true;
  });
  document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !root.hidden) close(); });
  $('close').onclick = close;
  $('refresh').onclick = () => post('refresh');
  $('search').oninput = () => { if (state) render(); };
  document.querySelectorAll('.toggle[data-mode]').forEach((b) => {
    b.onclick = () => act('mode', null, { mode: b.dataset.mode, on: !b.classList.contains('on') });
  });
  $('names').onclick = () => act('names', null, { on: !$('names').classList.contains('on') });
  $('formCancel').onclick = () => { $('form').hidden = true; };
  $('itemsTab').onclick = () => showItems($('items').hidden);
  $('itemSearch').oninput = () => { clearTimeout(searchTimer); searchTimer = setTimeout(() => loadItems(false), 250); };
  $('itemMore').onclick = () => loadItems(true);
  $('giveCancel').onclick = () => { picked = null; $('giveForm').hidden = true; renderItems(); };
  $('giveForm').onsubmit = (e) => {
    e.preventDefault();
    if (!picked) return;
    const who = $('giveWho').value;
    act('give', who === 'all' ? 0 : Number(who), {
      item: picked.name, amount: Number($('giveAmount').value) || 1, quality: Number($('giveQuality').value) || 0, everyone: who === 'all',
    });
  };
  $('form').onsubmit = (e) => {
    e.preventDefault();
    if (!pending) return;
    const text = $('formText').value;
    const data = pending.form === 'text' ? { text } : { reason: text, duration: $('formDuration').value };
    act(pending.action, pending.player.source, data);
    $('form').hidden = true;
  };

  if (location.search.includes('preview')) {
    state = {
      me: 1, names: true, modes: { fly: true, noclip: true, god: false, invisible: false }, bans: ['1h', '12h', '1d', '7d', '30d', 'permanent'],
      rights: { give: true, giveall: true, teleport: true, heal: true, revive: true, kill: true, freeze: true, message: true, kick: true, ban: true, spectate: true, modes: true, names: true },
      players: [
        { source: 1, name: 'King Geoffrey', admin: true, x: -1650, y: 82, z: 1740 }, { source: 2, name: 'Ray', x: 1180, y: 62, z: 780, frozen: true },
        { source: 5, name: 'Mila', x: 20, y: 60, z: -310 }, { source: 7, name: 'Griefer', x: 900, y: 61, z: -1880 },
      ],
    };
    selected = 2;
    root.hidden = false;
    render();
  }
})();
