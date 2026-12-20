// Day8 pause menu (d8-pausemenu): the reference example for HTML pause menus.
//
// Day8 sends (window "message" events), when the menu opens, closes or its buttons/settings change:
//   { type: 'day8:pausemenu', open: true|false, serverName, playerName, players, maxPlayers, accentColor,
//     items: [{ id, label, resource }],            buttons other resources added with AddPauseMenuItem in Lua
//     resourceSettings: [{ resource, title, description?, tabs: [{ id, label, categories: [{ id, label, items: [...] }] }] }] }
// The page calls:
//   Day8.resume()                                close the menu and play on (Escape does this too)
//   Day8.openSettings(panel)                     the game's own settings: 'video', 'audio', 'controls', 'controller' or 'game'
//   Day8.pressItem(id)                           a resource's button: Day8 closes the menu and fires 'pauseMenuItem' (id) in that resource
//   Day8.setSetting(resource, key, value)        persist a resource client setting and raise clientSettingChanged
//   Day8.resetSettings(resource)                 reset all registered settings for a resource to their defaults
//   Day8.quit()                                  leave the server and close the game (there is no main menu in Day8)
//   Day8.state()                                 the current message, for a page that has just loaded
// The page stays loaded between uses and draws nothing while the menu is closed.
// Opened in a normal browser, the page shows a preview with example buttons and resource settings.
(function () {
  const $ = (id) => document.getElementById(id);

  let schemas = [];
  let sheetOpen = false;
  let selectedResource = '';
  let selectedTabId = '';
  let keybindCapture = null;
  let statusTimer = null;

  function setStatus(text, isError) {
    const el = $('sheet-status');
    if (!el) return;
    el.textContent = text || '';
    el.classList.toggle('err', !!isError);
    if (statusTimer) clearTimeout(statusTimer);
    if (text) {
      statusTimer = setTimeout(() => { el.textContent = ''; el.classList.remove('err'); }, 2600);
    }
  }

  function formatNumber(val, step) {
    const n = Number(val);
    if (!Number.isFinite(n)) return '0';
    const s = String(step || 1);
    const dot = s.indexOf('.');
    const decimals = dot >= 0 ? Math.min(4, s.length - dot - 1) : 0;
    return decimals > 0 ? n.toFixed(decimals) : String(Math.round(n));
  }

  function mapKeyEventToDay8(e) {
    const code = e.code || '';
    if (/^Key[A-Z]$/.test(code)) return code.slice(3);
    if (/^Digit[0-9]$/.test(code)) return code.slice(5);
    if (/^F([1-9]|1[0-2])$/.test(code)) return code;
    if (/^Numpad[0-9]$/.test(code)) return 'NUMPAD' + code.slice(6);
    const special = {
      Space: 'SPACE', Tab: 'TAB', Enter: 'RETURN',
      ShiftLeft: 'LSHIFT', ShiftRight: 'RSHIFT',
      ControlLeft: 'LCONTROL', ControlRight: 'RCONTROL',
      AltLeft: 'LMENU', AltRight: 'RMENU',
      Insert: 'INSERT', Delete: 'DELETE', Home: 'HOME', End: 'END',
      PageUp: 'PAGEUP', PageDown: 'PAGEDOWN',
      ArrowUp: 'UP', ArrowDown: 'DOWN', ArrowLeft: 'LEFT', ArrowRight: 'RIGHT',
      Minus: 'MINUS', Equal: 'EQUALS', BracketLeft: 'LBRACKET', BracketRight: 'RBRACKET',
      Backslash: 'BACKSLASH', Semicolon: 'SEMICOLON', Quote: 'APOSTROPHE',
      Comma: 'COMMA', Period: 'PERIOD', Slash: 'SLASH', Backquote: 'GRAVE',
    };
    if (special[code]) return special[code];
    if (e.key && e.key.length === 1 && /^[a-z0-9]$/i.test(e.key)) return e.key.toUpperCase();
    return '';
  }

  function cancelKeybindCapture() {
    if (!keybindCapture) return;
    keybindCapture.btn.classList.remove('listening');
    keybindCapture.btn.textContent = keybindCapture.prevValue || 'Unbound';
    keybindCapture = null;
  }

  function commitSetting(resource, key, value) {
    Day8.setSetting(resource, key, value).then((res) => {
      if (res && res.ok === false) {
        setStatus(res.error || 'Could not save setting', true);
        return;
      }
      if (res && Array.isArray(res.resourceSettings)) {
        schemas = res.resourceSettings;
        updateResourceButton();
        renderSheet();
      }
      setStatus('Saved', false);
    }).catch(() => setStatus('Could not save setting', true));
  }

  function updateResourceButton() {
    const btn = $('btn-resource-settings');
    const count = $('res-count');
    const hasAny = schemas.length > 0;
    btn.hidden = !hasAny;
    count.textContent = String(schemas.length);
    if (!hasAny && sheetOpen) closeSheet();
    btn.classList.toggle('active', sheetOpen && hasAny);
  }

  function openSheet() {
    if (schemas.length === 0) return;
    sheetOpen = true;
    $('settings-sheet').hidden = false;
    $('btn-resource-settings').classList.add('active');
    renderSheet();
  }

  function closeSheet() {
    cancelKeybindCapture();
    sheetOpen = false;
    $('settings-sheet').hidden = true;
    $('btn-resource-settings').classList.remove('active');
  }

  function activeSchema() {
    if (schemas.length === 0) return null;
    let found = schemas.find((s) => s.resource === selectedResource);
    if (!found) {
      found = schemas[0];
      selectedResource = found.resource;
      selectedTabId = '';
    }
    return found;
  }

  function buildControl(schema, item) {
    const wrap = document.createElement('div');
    wrap.className = 'setting-ctrl';

    if (item.type === 'switch') {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'toggle-btn';
      btn.setAttribute('role', 'switch');
      btn.setAttribute('aria-checked', item.value ? 'true' : 'false');
      btn.setAttribute('aria-label', item.label);
      btn.addEventListener('click', () => commitSetting(schema.resource, item.key, !item.value));
      wrap.appendChild(btn);
      return wrap;
    }

    if (item.type === 'slider') {
      const box = document.createElement('div');
      box.className = 'slider-wrap';
      const input = document.createElement('input');
      input.type = 'range';
      input.className = 'ctrl-range';
      input.min = String(item.min ?? 0);
      input.max = String(item.max ?? 100);
      input.step = String(item.step ?? 1);
      input.value = String(item.value ?? item.default ?? 0);
      const valEl = document.createElement('span');
      valEl.className = 'slider-val';
      const unit = item.unit || '';
      valEl.textContent = formatNumber(input.value, item.step) + unit;
      input.addEventListener('input', () => {
        valEl.textContent = formatNumber(input.value, item.step) + unit;
      });
      input.addEventListener('change', () => {
        commitSetting(schema.resource, item.key, Number(input.value));
      });
      box.appendChild(input);
      box.appendChild(valEl);
      wrap.appendChild(box);
      return wrap;
    }

    if (item.type === 'selector') {
      const sel = document.createElement('select');
      sel.className = 'ctrl-select';
      for (const opt of item.options || []) {
        const o = document.createElement('option');
        o.value = opt.value;
        o.textContent = opt.label || opt.value;
        if (opt.value === item.value) o.selected = true;
        sel.appendChild(o);
      }
      sel.addEventListener('change', () => commitSetting(schema.resource, item.key, sel.value));
      wrap.appendChild(sel);
      return wrap;
    }

    if (item.type === 'color') {
      const box = document.createElement('div');
      box.className = 'color-wrap';
      const input = document.createElement('input');
      input.type = 'color';
      input.className = 'ctrl-color';
      const hex = /^#[0-9a-f]{6}$/i.test(item.value || '') ? item.value.toLowerCase() : '#ffffff';
      input.value = hex;
      const readout = document.createElement('span');
      readout.className = 'color-hex';
      readout.textContent = hex;
      input.addEventListener('input', () => { readout.textContent = input.value; });
      input.addEventListener('change', () => commitSetting(schema.resource, item.key, input.value));
      box.appendChild(input);
      box.appendChild(readout);
      wrap.appendChild(box);
      return wrap;
    }

    if (item.type === 'keybind') {
      const box = document.createElement('div');
      box.className = 'keybind-wrap';
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'keybind-btn';
      btn.textContent = item.value || 'Unbound';
      btn.addEventListener('click', () => {
        if (keybindCapture && keybindCapture.btn === btn) {
          cancelKeybindCapture();
          return;
        }
        cancelKeybindCapture();
        keybindCapture = { resource: schema.resource, key: item.key, btn, prevValue: item.value || '' };
        btn.classList.add('listening');
        btn.textContent = 'Press key...';
      });
      box.appendChild(btn);
      if (item.value) {
        const clr = document.createElement('button');
        clr.type = 'button';
        clr.className = 'keybind-clear';
        clr.title = 'Clear keybind';
        clr.textContent = 'Clear';
        clr.addEventListener('click', () => {
          cancelKeybindCapture();
          commitSetting(schema.resource, item.key, '');
        });
        box.appendChild(clr);
      }
      wrap.appendChild(box);
      return wrap;
    }

    const input = document.createElement('input');
    input.type = 'text';
    input.className = 'ctrl-text';
    input.value = typeof item.value === 'string' ? item.value : '';
    if (item.maxLength) input.maxLength = item.maxLength;
    if (item.placeholder) input.placeholder = item.placeholder;
    input.addEventListener('change', () => commitSetting(schema.resource, item.key, input.value));
    input.addEventListener('keydown', (e) => {
      if (e.key === 'Enter') { input.blur(); }
    });
    wrap.appendChild(input);
    return wrap;
  }

  function renderSheet() {
    if (!sheetOpen) return;
    cancelKeybindCapture();
    const sc = activeSchema();
    if (!sc) { closeSheet(); return; }

    $('sheet-resource-id').textContent = '· ' + sc.resource;
    $('sheet-title').textContent = sc.title || sc.resource;
    $('sheet-desc').textContent = sc.description || '';
    $('sheet-desc').hidden = !sc.description;

    const resBar = $('sheet-resources');
    resBar.innerHTML = '';
    resBar.hidden = schemas.length <= 1;
    if (schemas.length > 1) {
      for (const s of schemas) {
        const b = document.createElement('button');
        b.type = 'button';
        b.className = 'pill-btn' + (s.resource === sc.resource ? ' active' : '');
        b.textContent = s.title || s.resource;
        b.addEventListener('click', () => {
          selectedResource = s.resource;
          selectedTabId = '';
          renderSheet();
        });
        resBar.appendChild(b);
      }
    }

    const tabs = sc.tabs || [];
    let tab = tabs.find((t) => t.id === selectedTabId) || tabs[0];
    if (tab) selectedTabId = tab.id;

    const tabBar = $('sheet-tabs');
    tabBar.innerHTML = '';
    tabBar.hidden = tabs.length <= 1;
    if (tabs.length > 1) {
      for (const t of tabs) {
        const b = document.createElement('button');
        b.type = 'button';
        b.className = 'tab-btn' + (tab && t.id === tab.id ? ' active' : '');
        b.textContent = t.label || t.id;
        b.addEventListener('click', () => {
          selectedTabId = t.id;
          renderSheet();
        });
        tabBar.appendChild(b);
      }
    }

    const body = $('sheet-body');
    body.innerHTML = '';
    if (!tab) return;

    for (const cat of tab.categories || []) {
      const sec = document.createElement('div');
      sec.className = 'cat-block';
      if ((tab.categories || []).length > 1 || (cat.label && cat.label !== tab.label)) {
        const h = document.createElement('h3');
        h.className = 'cat-title';
        h.textContent = cat.label || cat.id;
        sec.appendChild(h);
      }

      for (const item of cat.items || []) {
        const row = document.createElement('div');
        row.className = 'setting-row';

        const info = document.createElement('div');
        info.className = 'setting-info';

        const lbl = document.createElement('div');
        lbl.className = 'setting-label';
        lbl.textContent = item.label || item.key;
        if (item.scope === 'world') {
          const tag = document.createElement('span');
          tag.className = 'scope-tag';
          tag.textContent = 'Per server';
          lbl.appendChild(tag);
        }
        info.appendChild(lbl);

        if (item.description) {
          const d = document.createElement('p');
          d.className = 'setting-desc';
          d.textContent = item.description;
          info.appendChild(d);
        }

        row.appendChild(info);
        row.appendChild(buildControl(sc, item));
        sec.appendChild(row);
      }
      body.appendChild(sec);
    }
  }

  function render(m) {
    document.body.classList.toggle('closed', m.open === false);
    if (m.open === false) {
      closeSheet();
      return;
    }
    if (/^#[0-9a-f]{6}$/i.test(m.accentColor || '')) document.documentElement.style.setProperty('--accent', m.accentColor);
    if (m.serverName) $('server').textContent = m.serverName;
    $('player').textContent = m.playerName ? '· ' + m.playerName : '';
    $('players').textContent = m.maxPlayers ? `${m.players || 0} / ${m.maxPlayers} players` : '';
    $('items').innerHTML = '';
    for (const item of m.items || []) {
      const b = document.createElement('button');
      b.textContent = item.label; b.dataset.item = item.id;
      $('items').appendChild(b);
    }
    if (Array.isArray(m.resourceSettings)) {
      schemas = m.resourceSettings;
      updateResourceButton();
      const activeEl = document.activeElement;
      const typingText = activeEl && activeEl.classList && activeEl.classList.contains('ctrl-text');
      if (sheetOpen && !typingText && !keybindCapture) renderSheet();
    }
  }

  document.addEventListener('click', (e) => {
    const b = e.target.closest('button'); if (!b) return;
    if (b.dataset.item) return Day8.pressItem(b.dataset.item);
    if (b.dataset.action === 'resume') Day8.resume();
    else if (b.dataset.action === 'settings') Day8.openSettings(b.dataset.panel);
    else if (b.dataset.action === 'resource-settings') { if (sheetOpen) closeSheet(); else openSheet(); }
    else if (b.dataset.action === 'close-settings') closeSheet();
    else if (b.dataset.action === 'reset-settings') {
      const sc = activeSchema();
      if (!sc) return;
      Day8.resetSettings(sc.resource).then((res) => {
        if (res && res.ok === false) { setStatus(res.error || 'Reset failed', true); return; }
        if (res && Array.isArray(res.resourceSettings)) {
          schemas = res.resourceSettings;
          updateResourceButton();
          renderSheet();
        }
        setStatus('Reset to defaults', false);
      }).catch(() => setStatus('Reset failed', true));
    }
    else if (b.dataset.action === 'quit') Day8.quit();
  });

  window.addEventListener('keydown', (e) => {
    if (!keybindCapture) return;
    e.preventDefault();
    e.stopPropagation();
    if (e.key === 'Escape') { cancelKeybindCapture(); return; }
    if (e.key === 'Backspace') {
      const cap = keybindCapture;
      keybindCapture = null;
      commitSetting(cap.resource, cap.key, '');
      return;
    }
    const mapped = mapKeyEventToDay8(e);
    if (!mapped) return;
    const cap = keybindCapture;
    keybindCapture = null;
    commitSetting(cap.resource, cap.key, mapped);
  }, true);

  window.addEventListener('message', (e) => { const m = e.data || {}; if (m.type === 'day8:pausemenu') render(m); });

  // In the game the NUI engine gives the page GetParentResourceName(); every call goes through Day8's built-in
  // callback __day8_pausemenu.
  if (!window.Day8 && typeof GetParentResourceName === 'function') {
    const call = (data) => fetch('https://' + GetParentResourceName() + '/__day8_pausemenu', {
      method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) }).then((r) => r.json());
    window.Day8 = {
      resume: () => call({ action: 'resume' }),
      openSettings: (panel) => call({ action: 'settings', panel }),
      pressItem: (id) => call({ action: 'item', id }),
      setSetting: (resource, key, value) => call({ action: 'setSetting', resource, key, value }),
      resetSettings: (resource) => call({ action: 'resetSettings', resource }),
      quit: () => call({ action: 'quit' }),
      state: () => call({ action: 'state' }),
    };
    window.Day8.state().then((m) => { if (m && m.type === 'day8:pausemenu') render(m); }).catch(() => {});
  }

  // Escape closes the Resource settings drawer first, or the menu itself (while the page has keyboard focus).
  window.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || document.body.classList.contains('closed') || keybindCapture) return;
    e.preventDefault();
    if (sheetOpen) closeSheet();
    else if (window.Day8) window.Day8.resume();
  });

  if (!window.Day8) {   // preview in a normal browser
    const log = (s) => console.log('[preview] ' + s);
    const previewSchemas = [
      {
        resource: 'example-hud',
        title: 'Example HUD',
        description: 'Preview settings for testing all control types in a browser.',
        tabs: [
          {
            id: 'display',
            label: 'Display',
            categories: [
              {
                id: 'layout',
                label: 'Layout',
                items: [
                  { key: 'showClock', type: 'switch', label: 'Show clock', description: 'Display in-game day and time.', scope: 'global', default: true, value: true },
                  { key: 'hudScale', type: 'slider', label: 'HUD scale', description: 'Scale status bars and labels.', scope: 'global', min: 0.75, max: 1.5, step: 0.05, unit: 'x', default: 1.0, value: 1.0 },
                  { key: 'theme', type: 'selector', label: 'Bar style', scope: 'global', default: 'minimal', value: 'minimal', options: [
                    { value: 'minimal', label: 'Minimal' },
                    { value: 'detailed', label: 'Detailed' },
                    { value: 'compact', label: 'Compact' },
                  ] },
                  { key: 'accent', type: 'color', label: 'Bar accent', scope: 'global', default: '#e3561a', value: '#e3561a' },
                ],
              },
              {
                id: 'controls',
                label: 'Controls',
                items: [
                  { key: 'toggleKey', type: 'keybind', label: 'Toggle HUD', scope: 'global', default: 'F6', value: 'F6' },
                  { key: 'label', type: 'text', label: 'Custom tag', scope: 'world', default: '', value: '', maxLength: 24, placeholder: 'Optional tag' },
                ],
              },
            ],
          },
        ],
      },
    ];
    window.Day8 = {
      resume: () => log('resume'),
      openSettings: (p) => log('settings ' + p),
      pressItem: (id) => log('item ' + id),
      setSetting: (resource, key, value) => {
        log(`setSetting ${resource}.${key} = ${JSON.stringify(value)}`);
        const sc = previewSchemas.find((s) => s.resource === resource);
        if (sc) {
          for (const t of sc.tabs) for (const c of t.categories) for (const it of c.items) {
            if (it.key === key) it.value = value;
          }
        }
        return Promise.resolve({ ok: true, resourceSettings: previewSchemas });
      },
      resetSettings: (resource) => {
        log(`resetSettings ${resource}`);
        const sc = previewSchemas.find((s) => s.resource === resource);
        if (sc) {
          for (const t of sc.tabs) for (const c of t.categories) for (const it of c.items) it.value = it.default;
        }
        return Promise.resolve({ ok: true, resourceSettings: previewSchemas });
      },
      quit: () => log('quit'),
      state: () => Promise.resolve(null),
      preview: true,
    };
    window.postMessage({
      type: 'day8:pausemenu',
      open: true,
      serverName: 'Preview server',
      playerName: 'Survivor',
      players: 3,
      maxPlayers: 16,
      items: [{ id: 'rules', label: 'Server rules', resource: 'my-rules' }],
      resourceSettings: previewSchemas,
    }, '*');
  }
})();
