// egy_lib NUI: toasts, progress, confirm dialog, text UI.
// Everything is built with textContent (never innerHTML with data) so nothing a
// player types can inject HTML.
(function () {
  'use strict';

  var inGame = typeof window.GetParentResourceName === 'function';
  var RESOURCE = inGame ? window.GetParentResourceName() : 'egy_lib';

  var settings = { notify: { position: 'top-end', max: 5, mergeWindow: 2000 }, textui: { position: 'bottom-center' } };
  var strings = {
    en: { confirm: 'Confirm', cancel: 'Cancel', progress_cancel: 'Cancel' },
    ar: { confirm: 'تأكيد', cancel: 'إلغاء', progress_cancel: 'إلغاء' },
  };
  var t = strings.en;

  var $ = function (id) { return document.getElementById(id); };

  function post(name, data) {
    if (!inGame) { console.log('[nui post]', name, data); return; }
    fetch('https://' + RESOURCE + '/' + name, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify(data || {}),
    }).catch(function () {});
  }

  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text != null) e.textContent = String(text);
    return e;
  }

  // Tabler-style 24px stroke icons, static markup only (no data inside)
  var ICONS = {
    success: '<path d="M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18z"/><path d="m9 12 2 2 4-4"/>',
    danger: '<path d="M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18z"/><path d="m10 10 4 4m0-4-4 4"/>',
    warning: '<path d="M12 9v4m0 3v.01"/><path d="M10.24 3.96 2.82 16.5A2 2 0 0 0 4.54 19.5h14.92a2 2 0 0 0 1.72-3l-7.42-12.54a2 2 0 0 0-3.52 0z"/>',
    info: '<path d="M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18z"/><path d="M12 8h.01M11 12h1v4h1"/>',
  };
  function icon(type) {
    var span = el('span', 'egy-toast__icon');
    span.innerHTML = '<svg class="egy-ico" viewBox="0 0 24 24" aria-hidden="true">' + (ICONS[type] || ICONS.info) + '</svg>';
    return span;
  }

  // ── init ────────────────────────────────────────────────────────────────
  function init(data) {
    var locale = data.locale === 'ar' ? 'ar' : 'en';
    t = strings[locale];
    document.documentElement.lang = locale;
    document.documentElement.dir = locale === 'ar' ? 'rtl' : 'ltr';
    if (data.accent && /^#[0-9a-f]{6}$/i.test(data.accent)) {
      var root = document.documentElement.style;
      root.setProperty('--accent', data.accent);
      root.setProperty('--accent-text', data.accent);
      root.setProperty('--focus', data.accent);
      root.setProperty('--accent-soft', data.accent + '24');
    }
    if (data.notify) Object.assign(settings.notify, data.notify);
    if (data.textui) Object.assign(settings.textui, data.textui);
    $('toasts').dataset.pos = settings.notify.position;
    $('textui').dataset.pos = settings.textui.position;
  }

  // ── Notify ──────────────────────────────────────────────────────────────
  var live = []; // { title, type, node, count, timer, at }

  function removeToast(item) {
    var i = live.indexOf(item);
    if (i !== -1) live.splice(i, 1);
    clearTimeout(item.timer);
    item.node.classList.add('is-leaving');
    setTimeout(function () { item.node.remove(); }, 200);
  }

  function armTimer(item, duration) {
    clearTimeout(item.timer);
    var bar = item.node.querySelector('.egy-toast__timer');
    bar.style.animation = 'none';
    void bar.offsetWidth; // restart the CSS animation
    bar.style.animation = '';
    bar.style.animationDuration = duration + 'ms';
    item.timer = setTimeout(function () { removeToast(item); }, duration);
  }

  function notify(n) {
    var type = ['success', 'danger', 'warning', 'info'].indexOf(n.type) !== -1 ? n.type : 'info';
    var duration = Math.max(1000, Math.min(Number(n.duration) || 5000, 30000));
    var now = Date.now();

    // same title + type within mergeWindow: one toast with ×N
    for (var i = 0; i < live.length; i++) {
      var it = live[i];
      if (it.title === n.title && it.type === type && now - it.at < settings.notify.mergeWindow) {
        it.count += 1;
        it.at = now;
        it.node.querySelector('.egy-toast__count').textContent = '×' + it.count;
        armTimer(it, duration);
        return;
      }
    }

    var node = el('div', 'egy-toast egy-toast--' + type);
    node.setAttribute('role', type === 'danger' ? 'alert' : 'status');
    node.appendChild(icon(type));
    var body = el('div', 'egy-toast__body');
    var title = el('span', 'egy-toast__title', n.title);
    title.appendChild(el('span', 'egy-toast__count'));
    body.appendChild(title);
    if (n.message) body.appendChild(el('span', 'egy-toast__msg', n.message));
    node.appendChild(body);
    node.appendChild(el('span', 'egy-toast__timer'));

    var box = $('toasts');
    box.insertBefore(node, box.firstChild);
    var item = { title: n.title, type: type, node: node, count: 1, at: now, timer: null };
    live.unshift(item);
    armTimer(item, duration);

    while (live.length > settings.notify.max) removeToast(live[live.length - 1]);
  }

  // ── Progress ────────────────────────────────────────────────────────────
  function progress(p) {
    var wrap = $('progress');
    wrap.textContent = '';
    var box = el('div', 'egy-progress');
    var top = el('div', 'egy-progress__top');
    top.appendChild(el('span', null, p.label));
    var pct = el('span', 'egy-progress__pct', '0%');
    top.appendChild(pct);
    box.appendChild(top);
    var track = el('div', 'egy-progress__track');
    var bar = el('div', 'egy-progress__bar is-running');
    bar.style.animationDuration = p.duration + 'ms';
    track.appendChild(bar);
    box.appendChild(track);
    if (p.canCancel) {
      var foot = el('div', 'egy-progress__foot');
      foot.appendChild(el('span', 'egy-key', p.key || 'X'));
      foot.appendChild(el('span', null, t.progress_cancel));
      box.appendChild(foot);
    }
    wrap.appendChild(box);
    wrap.hidden = false;

    var start = Date.now();
    clearInterval(progress.tick);
    progress.tick = setInterval(function () {
      var v = Math.min(100, Math.floor(((Date.now() - start) / p.duration) * 100));
      pct.textContent = v + '%';
      if (v >= 100) clearInterval(progress.tick);
    }, 100);
  }
  function progressEnd(d) {
    clearInterval(progress.tick);
    var wrap = $('progress');
    if (d && d.cancelled) {
      var box = wrap.querySelector('.egy-progress');
      if (box) box.classList.add('egy-progress--danger');
      var bar = wrap.querySelector('.egy-progress__bar');
      if (bar) { bar.style.width = getComputedStyle(bar).width; bar.classList.remove('is-running'); }
      setTimeout(function () { wrap.hidden = true; wrap.textContent = ''; }, 400);
    } else {
      wrap.hidden = true;
      wrap.textContent = '';
    }
  }

  // ── Confirm ─────────────────────────────────────────────────────────────
  var dialogOpen = false;
  function answer(value) {
    if (!dialogOpen) return;
    dialogOpen = false;
    $('dialog').hidden = true;
    $('dialog').textContent = '';
    post('confirm', { value: value });
  }
  function confirmDialog(d) {
    var layer = $('dialog');
    layer.textContent = '';
    var box = el('div', 'egy-dialog');
    box.setAttribute('role', 'alertdialog');
    box.appendChild(el('h2', 'egy-dialog__title', d.title));
    if (d.message) box.appendChild(el('p', 'egy-dialog__text', d.message));
    var actions = el('div', 'egy-dialog__actions');
    var cancel = el('button', 'egy-btn egy-btn--ghost', d.cancel || t.cancel);
    var ok = el('button', 'egy-btn ' + (d.danger ? 'egy-btn--danger' : 'egy-btn--primary'), d.confirm || t.confirm);
    cancel.onclick = function () { answer(false); };
    ok.onclick = function () { answer(true); };
    actions.appendChild(cancel);
    actions.appendChild(ok);
    box.appendChild(actions);
    layer.appendChild(box);
    layer.hidden = false;
    dialogOpen = true;
    // destructive: focus starts on the safe option
    (d.danger ? cancel : ok).focus();
  }
  document.addEventListener('keydown', function (e) {
    if (!dialogOpen) return;
    if (e.key === 'Escape') answer(false);
  });

  // ── TextUI ──────────────────────────────────────────────────────────────
  function textui(d) {
    var box = $('textui');
    box.textContent = '';
    var hint = el('span', 'egy-keyhint');
    hint.appendChild(el('span', 'egy-key', d.key || 'E'));
    hint.appendChild(el('span', null, d.text));
    box.appendChild(hint);
    box.hidden = false;
  }
  function textuiHide() { var b = $('textui'); b.hidden = true; b.textContent = ''; }

  // ── message router ──────────────────────────────────────────────────────
  var handlers = {
    init: init, notify: notify, progress: progress, progressEnd: progressEnd,
    confirm: confirmDialog, textui: textui, textuiHide: textuiHide,
  };
  window.addEventListener('message', function (e) {
    var msg = e.data;
    if (msg && handlers[msg.action]) handlers[msg.action](msg.data || {});
  });

  // ── browser dev mode: open web/index.html directly ──────────────────────
  if (!inGame) {
    document.body.classList.add('egy-scene');
    var dev = $('dev');
    dev.hidden = false;
    var demo = function (label, fn) { var b = el('button', 'egy-btn egy-btn--sm', label); b.onclick = fn; dev.appendChild(b); };
    var send = function (action, data) { window.postMessage({ action: action, data: data }, '*'); };
    demo('EN / AR', function () { init({ locale: document.documentElement.dir === 'rtl' ? 'en' : 'ar' }); });
    demo('success', function () { send('notify', { title: 'Loadout equipped', message: 'Pistol, taser, radio', type: 'success', duration: 5000 }); });
    demo('danger', function () { send('notify', { title: 'Not enough money', message: 'You need $1,250.', type: 'danger' }); });
    demo('warning ×N', function () { send('notify', { title: 'Low fuel', type: 'warning' }); });
    demo('info', function () { send('notify', { title: 'Radio 102.40 MHz', type: 'info' }); });
    demo('<script> test', function () { send('notify', { title: '<img src=x onerror=alert(1)>', type: 'info' }); });
    demo('progress', function () { send('progress', { label: 'Loading cargo', duration: 3000, canCancel: true }); setTimeout(function () { send('progressEnd', {}); }, 3000); });
    demo('confirm', function () { send('confirm', { title: 'Return all weapons?', message: '4 weapons go back to the armory.', confirm: 'Return weapons', danger: true }); });
    demo('textui', function () { var b = $('textui'); if (b.hidden) send('textui', { text: 'Open cloak room', key: 'E' }); else send('textuiHide'); });

    // index.html?demo=1[&ar=1][&dialog=1]: shows everything at once (screenshots / visual QA)
    var q = window.location.search;
    if (q.indexOf('demo=1') !== -1) {
      if (q.indexOf('ar=1') !== -1) init({ locale: 'ar' });
      notify({ title: 'Loadout equipped', message: 'Pistol, taser, radio', type: 'success', duration: 30000 });
      notify({ title: 'Not enough money', message: 'You need $1,250.', type: 'danger', duration: 30000 });
      notify({ title: 'Low fuel', type: 'warning', duration: 30000 });
      notify({ title: 'Low fuel', type: 'warning', duration: 30000 });
      notify({ title: '<img src=x onerror=alert(1)>', message: 'escaped as text', type: 'info', duration: 30000 });
      progress({ label: 'Loading cargo', duration: 20000, canCancel: true, key: 'X' });
      textui({ text: 'Open cloak room', key: 'E' });
      if (q.indexOf('dialog=1') !== -1) confirmDialog({ title: 'Return all weapons?', message: '4 weapons go back to the armory.', confirm: 'Return weapons', danger: true });
    }
  }
})();
