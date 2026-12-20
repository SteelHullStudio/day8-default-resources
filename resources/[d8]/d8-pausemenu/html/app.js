// Day8 pause menu (d8-pausemenu): the reference example for HTML pause menus.
//
// Day8 sends (window "message" events), when the menu opens, closes or its buttons change:
//   { type: 'day8:pausemenu', open: true|false, serverName, playerName, players, maxPlayers, accentColor,
//     items: [{ id, label, resource }] }       buttons other resources added with AddPauseMenuItem in Lua
// The page calls:
//   Day8.resume()                 close the menu and play on (Escape does this too)
//   Day8.openSettings(panel)      the game's own settings: 'video', 'audio', 'controls', 'controller' or 'game'
//   Day8.pressItem(id)            a resource's button: Day8 closes the menu and fires 'pauseMenuItem' (id) in that resource
//   Day8.quit()                   leave the server and close the game (there is no main menu in Day8)
//   Day8.state()                  the current message, for a page that has just loaded
// The page stays loaded between uses and draws nothing while the menu is closed.
// Opened in a normal browser, the page shows a preview with example buttons.
(function () {
  const $ = (id) => document.getElementById(id);
  function render(m) {
    document.body.classList.toggle('closed', m.open === false);
    if (m.open === false) return;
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
  }
  document.addEventListener('click', (e) => {
    const b = e.target.closest('button'); if (!b) return;
    if (b.dataset.item) return Day8.pressItem(b.dataset.item);
    if (b.dataset.action === 'resume') Day8.resume();
    else if (b.dataset.action === 'settings') Day8.openSettings(b.dataset.panel);
    else if (b.dataset.action === 'quit') Day8.quit();
  });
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
      quit: () => call({ action: 'quit' }),
      state: () => call({ action: 'state' }),
    };
    window.Day8.state().then((m) => { if (m && m.type === 'day8:pausemenu') render(m); }).catch(() => {});
  }

  // Escape closes the menu. While the page has the keyboard the game never sees the key, so the page answers it.
  window.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || document.body.classList.contains('closed')) return;
    e.preventDefault();
    if (window.Day8) window.Day8.resume();
  });

  if (!window.Day8) {   // preview in a normal browser
    const log = (s) => console.log('[preview] ' + s);
    window.Day8 = { resume: () => log('resume'), openSettings: (p) => log('settings ' + p), pressItem: (id) => log('item ' + id), quit: () => log('quit'), state: () => Promise.resolve(null), preview: true };
    window.postMessage({ type: 'day8:pausemenu', open: true, serverName: 'Preview server', playerName: 'Survivor', players: 3, maxPlayers: 16,
      items: [{ id: 'rules', label: 'Server rules', resource: 'my-rules' }] }, '*');
  }
})();
