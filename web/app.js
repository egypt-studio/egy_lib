/*! Egypt Studio Library v0.3.4 - (c) 2026 Egypt Studio. All rights reserved. See LICENSE.txt */
// egy_lib NUI: toasts, progress, confirm / context menu / input dialogs, text UI.
// Everything is built with textContent (never innerHTML with data) so nothing a
// player types can inject HTML.
(function () {
  'use strict';

  var inGame = typeof window.GetParentResourceName === 'function';
  var RESOURCE = inGame ? window.GetParentResourceName() : 'egy_lib';

  var settings = { notify: { position: 'top-end', max: 5, mergeWindow: 2000 }, textui: { position: 'bottom-center' } };
  var strings = {
    en: { confirm: 'Confirm', cancel: 'Cancel', progress_cancel: 'Cancel', back: 'Back', required: 'Required',
      number: 'Enter a number', min: 'At least {n}', max: 'At most {n}' },
    ar: { confirm: 'تأكيد', cancel: 'إلغاء', progress_cancel: 'إلغاء', back: 'رجوع', required: 'مطلوب',
      number: 'اكتب رقم', min: 'أقل حاجة {n}', max: 'أكتر حاجة {n}' },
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

  // ── Modals: Confirm / Context / Input (one at a time) ──────────────────
  var modal = null; // { kind, layer, onKey }

  function closeLayer() {
    if (!modal) return;
    modal.layer.hidden = true;
    modal.layer.textContent = '';
    modal = null;
  }
  function answer(value) {
    if (!modal) return;
    var kind = modal.kind;
    closeLayer();
    post('modal', { kind: kind, value: value });
  }
  function openLayer(kind, id, onKey) {
    closeLayer();
    var layer = $(id);
    layer.textContent = '';
    layer.hidden = false;
    modal = { kind: kind, layer: layer, onKey: onKey };
    return layer;
  }
  document.addEventListener('keydown', function (e) {
    if (!modal) return;
    if (modal.onKey && modal.onKey(e) === true) return;
    if (e.key === 'Escape') { e.preventDefault(); answer(modal.kind === 'confirm' ? false : null); }
  });

  function confirmDialog(d) {
    var layer = openLayer('confirm', 'dialog');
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
    // destructive: focus starts on the safe option
    (d.danger ? cancel : ok).focus();
  }

  // Context menu: arrows / Enter / Backspace (back) / Esc, or the mouse
  var MENU_ICONS = {
    arrow: '<path d="m9 6 6 6-6 6"/>', user: '<circle cx="12" cy="8" r="4"/><path d="M5 21a7 7 0 0 1 14 0"/>',
    car: '<path d="M5 17h14v-5l-2-5H7l-2 5z"/><circle cx="8" cy="17" r="2"/><circle cx="16" cy="17" r="2"/>',
    money: '<rect x="3" y="6" width="18" height="12" rx="2"/><circle cx="12" cy="12" r="2.5"/>',
    box: '<path d="m12 3 8 4.5v9L12 21l-8-4.5v-9z"/><path d="m4 7.5 8 4.5 8-4.5M12 12v9"/>',
    shield: '<path d="M12 3 5 6v6c0 4 3 7 7 9 4-2 7-5 7-9V6z"/>',
    wrench: '<path d="M14 6a4 4 0 0 0 5 5l-8 8a2 2 0 0 1-3-3l8-8a4 4 0 0 0-2-2z"/>',
    phone: '<rect x="7" y="3" width="10" height="18" rx="2"/><path d="M11 18h2"/>',
    map: '<path d="m3 6 6-3 6 3 6-3v15l-6 3-6-3-6 3z"/><path d="M9 3v15m6-12v15"/>',
    clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
    star: '<path d="m12 3 2.8 5.8 6.2.9-4.5 4.4 1 6.2L12 17.4 6.5 20.3l1-6.2L3 9.7l6.2-.9z"/>',
    trash: '<path d="M4 7h16M10 11v6m4-6v6M6 7l1 13h10l1-13M9 7V4h6v3"/>',
    edit: '<path d="M4 20h4L19 9l-4-4L4 16z"/>', check: '<path d="m5 12 5 5 9-10"/>',
    close: '<path d="m6 6 12 12M18 6 6 18"/>', info: ICONS.info,
  };
  function svg(name) {
    var s = el('span', 'egy-row__icon');
    s.innerHTML = '<svg class="egy-ico" viewBox="0 0 24 24" aria-hidden="true">' + MENU_ICONS[name] + '</svg>';
    return s;
  }
  function contextMenu(m) {
    var rows = [];
    var at = 0;
    function focus(i) {
      var enabled = rows.filter(function (r) { return !r.disabled; });
      if (!enabled.length) return;
      at = (i + rows.length) % rows.length;
      while (rows[at].disabled) at = (at + 1) % rows.length;
      rows[at].focus();
    }
    var layer = openLayer('context', 'context', function (e) {
      var cur = rows.indexOf(document.activeElement);
      if (e.key === 'ArrowDown') { e.preventDefault(); var i = cur + 1; while (rows[i % rows.length] && rows[i % rows.length].disabled) i++; focus(i); return true; }
      if (e.key === 'ArrowUp') { e.preventDefault(); var j = cur - 1 + rows.length; while (rows[j % rows.length] && rows[j % rows.length].disabled) j--; focus(j); return true; }
      if (e.key === 'Backspace' && m.canBack) { e.preventDefault(); answer(0); return true; }
    });
    var box = el('div', 'egy-panel egy-menu');
    box.setAttribute('role', 'menu');
    var head = el('div', 'egy-panel__head');
    var titles = el('div', 'egy-panel__titles');
    titles.appendChild(el('h2', 'egy-panel__title', m.title));
    head.appendChild(titles);
    box.appendChild(head);
    var list = el('div', 'egy-list egy-menu__list');
    function row(o, index) {
      var b = el('button', 'egy-row');
      b.setAttribute('role', 'menuitem');
      if (o.icon) b.appendChild(svg(o.icon));
      var text = el('span', 'egy-row__text');
      text.appendChild(el('span', 'egy-row__title', o.title));
      if (o.description) text.appendChild(el('span', 'egy-row__desc', o.description));
      b.appendChild(text);
      if (o.badge) b.appendChild(el('span', 'egy-badge', o.badge));
      if (o.arrow) { var a = el('span', 'egy-row__end egy-menu__arrow'); a.innerHTML = '<svg class="egy-ico" viewBox="0 0 24 24" aria-hidden="true">' + MENU_ICONS.arrow + '</svg>'; b.appendChild(a); }
      if (o.disabled) { b.disabled = true; b.classList.add('is-disabled'); }
      b.onclick = function () { if (!o.disabled) answer(index); };
      b.onmouseenter = function () { if (!o.disabled) b.focus(); };
      rows.push(b);
      list.appendChild(b);
    }
    if (m.canBack) row({ title: t.back, icon: 'arrow' }, 0);
    if (m.canBack) rows[0].classList.add('egy-menu__back');
    (m.options || []).forEach(function (o, i) { row(o, i + 1); });
    box.appendChild(list);
    layer.appendChild(box);
    focus(m.canBack && rows.length > 1 ? 1 : 0);
  }

  // Input dialog: same rules as EgyDialogs.result on the Lua side
  function inputDialog(d) {
    var layer = openLayer('input', 'dialog');
    var form = el('form', 'egy-dialog egy-form');
    form.noValidate = true;
    form.appendChild(el('h2', 'egy-dialog__title', d.title));
    var getters = [];
    (d.fields || []).forEach(function (f, i) {
      var field = el(f.type === 'checkbox' ? 'div' : 'label', 'egy-field');
      var control;
      var help = el('span', 'egy-help', f.description || '');
      if (f.type === 'checkbox') {
        var tg = el('label', 'egy-toggle');
        control = el('input');
        control.type = 'checkbox';
        control.checked = f.default === true;
        tg.appendChild(control);
        tg.appendChild(el('span', 'egy-toggle__track'));
        tg.appendChild(el('span', 'egy-form__label', f.label));
        field.appendChild(tg);
        getters.push(function () { return control.checked; });
      } else {
        field.appendChild(el('span', 'egy-label', f.label + (f.required ? ' *' : '')));
        if (f.type === 'select') {
          control = el('select', 'egy-select');
          var none = el('option', null, f.placeholder || '—');
          none.value = '';
          control.appendChild(none);
          (f.options || []).forEach(function (o) { var op = el('option', null, o.label); op.value = o.value; control.appendChild(op); });
          if (f.default != null) control.value = f.default;
        } else if (f.type === 'textarea') {
          control = el('textarea', 'egy-input egy-form__area');
          control.maxLength = f.maxLength;
        } else {
          control = el('input', 'egy-input' + (f.type === 'number' ? ' egy-input--mono' : ''));
          control.type = f.type === 'password' ? 'password' : f.type === 'number' ? 'number' : 'text';
          if (f.type === 'number') {
            if (f.min != null) control.min = f.min;
            if (f.max != null) control.max = f.max;
            control.step = f.step != null ? f.step : 'any';
          } else control.maxLength = f.maxLength;
        }
        if (f.placeholder && control.tagName !== 'SELECT') control.placeholder = f.placeholder;
        if (f.default != null && control.tagName !== 'SELECT') control.value = f.default;
        field.appendChild(control);
        field.appendChild(help);
        getters.push(function () {
          var v = control.value;
          if (v === '') return null;
          return f.type === 'number' ? Number(v) : v;
        });
      }
      field.dataset.index = i;
      form.appendChild(field);
    });

    function check() {
      var ok = true;
      (d.fields || []).forEach(function (f, i) {
        if (f.type === 'checkbox') return;
        var field = form.querySelector('[data-index="' + i + '"]');
        var help = field.querySelector('.egy-help');
        var v = getters[i]();
        var msg = '';
        if (v == null || (typeof v === 'string' && !/\S/.test(v))) { if (f.required) msg = t.required; }
        else if (f.type === 'number') {
          if (!isFinite(v)) msg = t.number;
          else if (f.min != null && v < f.min) msg = t.min.replace('{n}', f.min);
          else if (f.max != null && v > f.max) msg = t.max.replace('{n}', f.max);
        }
        field.classList.toggle('egy-field--error', msg !== '');
        help.textContent = msg || f.description || '';
        if (msg) ok = false;
      });
      return ok;
    }

    var actions = el('div', 'egy-dialog__actions');
    var cancel = el('button', 'egy-btn egy-btn--ghost', t.cancel);
    cancel.type = 'button';
    cancel.onclick = function () { answer(null); };
    var ok = el('button', 'egy-btn egy-btn--primary', d.submit || t.confirm);
    ok.type = 'submit';
    actions.appendChild(cancel);
    actions.appendChild(ok);
    form.appendChild(actions);
    form.onsubmit = function (e) {
      e.preventDefault();
      if (!check()) return;
      answer(getters.map(function (g) { return g(); }));
    };
    layer.appendChild(form);
    var first = form.querySelector('input, select, textarea');
    if (first) first.focus();
  }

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
    confirm: confirmDialog, context: contextMenu, input: inputDialog, modalClose: closeLayer,
    textui: textui, textuiHide: textuiHide,
  };
  window.addEventListener('message', function (e) {
    var msg = e.data;
    if (msg && handlers[msg.action]) handlers[msg.action](msg.data || {});
  });

})();
