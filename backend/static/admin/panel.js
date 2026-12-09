// Form Studio supervisor panel. Plain DOM, no dependencies; everything is
// inserted as text (never as HTML) so published content cannot inject code.
'use strict';

// ------------------------------------------------------------ defaults
// Mirror of the app's built-in design, for the editor and the preview.

const PALETTES = {
  light: { accent: '#C9F36A', ink: '#18231D', canvas: '#F4F5F0', surface: '#FFFFFF', muted: '#5F6963', hero: '#1F3327' },
  dark: { accent: '#C9F36A', ink: '#E8EEE6', canvas: '#0F1411', surface: '#1A211D', muted: '#A2ACA5', hero: '#223A2B' },
};
const PALETTE_FIELDS = {
  accent: 'Vurgu rengi', ink: 'Ana yazı ve butonlar', canvas: 'Ekran arka planı',
  surface: 'Kartlar', muted: 'İkincil yazı', hero: 'Ana sayfa kartı',
};
const DEFAULT_ORDERS = {
  trainer_home: ['blocks_top', 'hero', 'requests', 'overview', 'quick_actions', 'today_schedule', 'recent_members', 'blocks_bottom'],
  member_home: ['blocks_top', 'hero', 'quick_actions', 'lessons', 'last_measurement', 'blocks_bottom'],
  trainer_quick_actions: ['add_member', 'plan_lesson', 'find_members'],
  member_quick_actions: ['request', 'workout', 'diet', 'measurements'],
};
const ORDER_TITLES = {
  trainer_home: 'Antrenör ana sayfası', member_home: 'Üye ana sayfası',
  trainer_quick_actions: 'Antrenör kısayolları', member_quick_actions: 'Üye kısayolları',
};
const SECTION_NAMES = {
  blocks_top: 'İçerik blokları (üst)', blocks_bottom: 'İçerik blokları (alt)', hero: 'Günün özeti kartı',
  requests: 'Ders talepleri', overview: 'Genel bakış', quick_actions: 'Hızlı işlemler / Kısayollar',
  today_schedule: 'Bugünün programı', recent_members: 'Son üyeler', lessons: 'Yaklaşan dersler',
  last_measurement: 'Son ölçüm', add_member: 'Üye ekle', plan_lesson: 'Ders planla',
  find_members: 'Üyeleri bul', request: 'Ders iste', workout: 'Antrenman', diet: 'Beslenme',
  measurements: 'Ölçümler',
};
const FEATURE_NAMES = {
  lesson_requests: ['Ders talepleri', 'Üyeler uygulamadan ders isteyebilir.'],
  member_cancel: ['Üyenin ders iptali', 'Üyeler 12 saatten uzak dersleri iptal edebilir.'],
  progress_photos: ['Gelişim fotoğrafları', 'Ölçümler sekmesindeki fotoğraf bölümü.'],
  member_nutrition_notes: ['Üyenin beslenme notu', 'Üyeler alerji/beslenme notlarını düzenleyebilir.'],
  trainer_demo: ['Antrenör demosu', 'Giriş ekranındaki "Antrenör demosunu incele" bağlantısı. App Store incelemesi için açık kalmalı.'],
};
const LISTS = {
  exercise_suggestions: ['Hareket önerileri', ['Bench press', 'Göğüs press', 'Lat pulldown', 'Omuz press', 'Dumbbell row', 'Biceps curl', 'Triceps pushdown', 'Squat', 'Leg press', 'Deadlift', 'Lunge', 'Plank']],
  timed_exercises: ['Süreli hareketler (önerilerden süre ile eklenenler)', ['Plank']],
  member_goals: ['Üye hedefleri', ['Güç kazanımı', 'Yağ yakımı', 'Kas gelişimi', 'Genel kondisyon']],
  workout_day_suggestions: ['Antrenman günü önerileri', ['Üst vücut', 'Alt vücut', 'Tüm vücut', 'İtiş', 'Çekiş', 'Bacak', 'Core', 'Kondisyon']],
  home_taglines: ['Ana sayfa cümleleri', ['Bugün kontrol sende.', 'Bugün kimi güçlendiriyoruz?', 'Her tekrar bir adım.', 'Disiplin, motivasyonu yener.']],
};
const DEFAULT_LESSON_TYPES = [
  { name: 'Özel ders', color: '#86A956' }, { name: 'Üst vücut', color: '#86A956' },
  { name: 'Alt vücut', color: '#D69973' }, { name: 'Kondisyon', color: '#7B92C8' },
  { name: 'Tanışma', color: '#B88CC4' },
];
const ITEM_TYPES = { card: 'Kart', text: 'Metin', image: 'Resim', button: 'Buton', divider: 'Ayırıcı çizgi' };
const SLOT_NAMES = { home_top: 'Ana sayfa · üst', home_bottom: 'Ana sayfa · alt' };
const AUDIENCE_NAMES = { all: 'Herkes', trainer: 'Antrenörler', member: 'Üyeler' };
const TONE_NAMES = { neutral: 'Sade', accent: 'Vurgu', success: 'Başarı', warning: 'Uyarı', danger: 'Önemli' };
const TAB_NAMES = { home: 'Ana sayfa', schedule: 'Program (antrenör)', members: 'Üyeler (antrenör)', profile: 'Profil', workout: 'Antrenman (üye)', diet: 'Beslenme (üye)', measurements: 'Ölçümler (üye)' };

// ------------------------------------------------------------ state

const state = {
  session: null, workspace: null, config: {}, savedJson: '{}', texts: [], history: [],
  tab: 'theme', role: 'trainer', mode: 'light', textFilter: '',
};

const $ = (id) => document.getElementById(id);

/** Builds an element; strings become text nodes, never HTML. */
function h(tag, attrs, ...children) {
  const el = document.createElement(tag);
  for (const [key, value] of Object.entries(attrs || {})) {
    if (value === undefined || value === null || value === false) continue;
    if (key.startsWith('on')) el.addEventListener(key.slice(2), value);
    else if (key === 'style' && typeof value === 'object') Object.assign(el.style, value);
    else if (key === 'value') el.value = value;
    else if (key === 'checked') el.checked = Boolean(value);
    else el.setAttribute(key, value === true ? '' : String(value));
  }
  for (const child of children.flat()) {
    if (child === null || child === undefined || child === false) continue;
    el.append(child instanceof Node ? child : document.createTextNode(String(child)));
  }
  return el;
}

function clone(value) { return JSON.parse(JSON.stringify(value)); }

/** Drops empty strings, objects and lists so the app keeps its defaults. */
function prune(value) {
  if (Array.isArray(value)) return value.map(prune).filter((v) => v !== undefined);
  if (value && typeof value === 'object') {
    const out = {};
    for (const [key, item] of Object.entries(value)) {
      const pruned = prune(item);
      const keepEmptyList = Array.isArray(pruned) && ['trainer_home', 'member_home', 'trainer_quick_actions', 'member_quick_actions'].includes(key);
      if (pruned === undefined || pruned === '' ||
          (Array.isArray(pruned) && pruned.length === 0 && !keepEmptyList) ||
          (pruned && typeof pruned === 'object' && !Array.isArray(pruned) && Object.keys(pruned).length === 0 && key !== 'items')) continue;
      out[key] = pruned;
    }
    return out;
  }
  return value;
}

function section(obj, key) { obj[key] = obj[key] || {}; return obj[key]; }

// ------------------------------------------------------------ session & API

const SESSION_KEY = 'formstudio-panel-session';

function saveSession(session) {
  state.session = session;
  if (session) sessionStorage.setItem(SESSION_KEY, JSON.stringify(session));
  else sessionStorage.removeItem(SESSION_KEY);
}

function fromResponse(json) {
  return { idToken: json.id_token, refreshToken: json.refresh_token, email: json.email,
    expiresAt: Date.now() + (Number(json.expires_in) || 3600) * 1000 };
}

async function refreshSession() {
  const response = await fetch('/v1/admin/refresh', {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ refresh_token: state.session.refreshToken }),
  });
  if (!response.ok) throw new Error('refresh');
  saveSession(fromResponse(await response.json()));
}

async function api(method, path, body) {
  if (!state.session) throw new Error('Oturum yok');
  if (state.session.expiresAt - Date.now() < 120000) {
    try { await refreshSession(); } catch { logout('Oturumun sona erdi, tekrar giriş yap.'); throw new Error('Oturum sona erdi'); }
  }
  const send = () => fetch(path, {
    method,
    headers: { Authorization: `Bearer ${state.session.idToken}`, ...(body ? { 'Content-Type': 'application/json' } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  let response;
  try {
    response = await send();
  } catch {
    throw new Error('Sunucuya bağlanılamadı. Terminaldeki panel tüneli kapanmış olabilir; ./deploy/admin-panel.sh açık mı? Değişikliklerin bu sayfada duruyor, bağlantı gelince tekrar dene.');
  }
  if (response.status === 401) {
    try { await refreshSession(); response = await send(); } catch { /* handled below */ }
  }
  if (response.status === 401 || response.status === 403) {
    logout('Bu hesabın panel yetkisi yok ya da oturum sona erdi.');
    throw new Error('Yetki yok');
  }
  const text = await response.text();
  const json = text ? JSON.parse(text) : null;
  if (!response.ok) throw new Error(json?.error?.message || `Sunucu hatası (${response.status})`);
  return json;
}

// ------------------------------------------------------------ login

async function login(event) {
  event.preventDefault();
  const error = $('login-error');
  error.hidden = true;
  $('login-submit').disabled = true;
  try {
    const response = await fetch('/v1/admin/login', {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: $('login-email').value, password: $('login-password').value }),
    });
    if (response.status === 401) throw new Error('E-posta veya şifre hatalı.');
    if (response.status === 403) throw new Error('Bu hesabın panel yetkisi yok.');
    if (!response.ok) throw new Error('Giriş şu an yapılamıyor, biraz sonra tekrar dene.');
    saveSession(fromResponse(await response.json()));
    $('login-password').value = '';
    await start();
  } catch (e) {
    error.textContent = e.message;
    error.hidden = false;
  } finally {
    $('login-submit').disabled = false;
  }
}

function logout(message) {
  saveSession(null);
  $('app').hidden = true;
  $('login').hidden = false;
  if (message) { $('login-error').textContent = message; $('login-error').hidden = false; }
}

// ------------------------------------------------------------ load & save

async function loadWorkspace() {
  state.workspace = await api('GET', '/v1/admin/ui-config');
  state.config = clone(state.workspace.draft || {});
  state.savedJson = JSON.stringify(prune(state.config));
}

async function start() {
  $('login').hidden = true;
  $('app').hidden = false;
  const [, texts] = await Promise.all([
    loadWorkspace(),
    fetch('/admin/texts.json').then((r) => r.json()).catch(() => []),
  ]);
  state.texts = texts;
  render();
}

function dirty() { return JSON.stringify(prune(state.config)) !== state.savedJson; }

function updateStatus() {
  const ws = state.workspace;
  $('status-live').textContent = ws.live_id ? `Yayında: sürüm #${ws.live_id}` : 'Yayında: varsayılan tasarım';
  $('status-dirty').hidden = !dirty();
}

function banner(message, isError = false) {
  const el = $('banner');
  el.textContent = message;
  el.className = isError ? 'banner error' : 'banner';
  el.hidden = false;
  clearTimeout(banner.timer);
  banner.timer = setTimeout(() => { el.hidden = true; }, isError ? 12000 : 5000);
}

async function save() {
  const result = await api('POST', '/v1/admin/ui-config', { config: prune(state.config), note: $('save-note').value });
  await loadWorkspace();
  $('save-note').value = '';
  return result.id;
}

function confirmDialog(title, text, okLabel = 'Onayla') {
  return new Promise((resolve) => {
    const dialog = $('confirm');
    $('confirm-title').textContent = title;
    $('confirm-text').textContent = text;
    $('confirm-ok').textContent = okLabel;
    dialog.onclose = () => resolve(dialog.returnValue === 'ok');
    dialog.showModal();
  });
}

async function onSave() {
  try {
    const id = await save();
    banner(`Taslak #${id} kaydedildi. Telefonlara gitmesi için yayınla.`);
    render();
  } catch (e) { banner(e.message, true); }
}

async function onPublish() {
  const ok = await confirmDialog('Yayınlansın mı?',
    'Bu ayarlar birkaç dakika içinde tüm kullanıcıların uygulamasına yansır. Sorun olursa Geçmiş sekmesinden geri alabilirsin.',
    'Yayınla');
  if (!ok) return;
  try {
    const id = dirty() || !state.workspace.draft_id ? await save() : state.workspace.draft_id;
    await api('POST', `/v1/admin/ui-config/${id}/publish`);
    await loadWorkspace();
    banner(`Sürüm #${id} yayında. Uygulamalar açılışta veya 5 dakika içinde alır.`);
    render();
  } catch (e) { banner(e.message, true); }
}

// ------------------------------------------------------------ editors

function changed() { updateStatus(); renderPreview(); }

function colorField(palette, field, base) {
  const current = palette[field];
  const text = h('input', { value: current || '', placeholder: base, maxlength: 7 });
  const picker = h('input', { type: 'color', value: (current || base).toLowerCase() });
  const set = (value) => {
    if (value) palette[field] = value.toUpperCase(); else delete palette[field];
    changed();
  };
  picker.addEventListener('input', () => { text.value = picker.value.toUpperCase(); set(picker.value); });
  text.addEventListener('change', () => {
    const value = text.value.trim();
    if (value && !/^#[0-9a-fA-F]{6}$/.test(value)) { banner('Renk #RRGGBB biçiminde olmalı.', true); return; }
    if (value) picker.value = value.toLowerCase();
    set(value);
  });
  return h('label', {}, PALETTE_FIELDS[field],
    h('div', { class: 'color' }, picker, text,
      h('button', { class: 'ghost small', type: 'button', onclick: () => { text.value = ''; picker.value = base.toLowerCase(); set(''); } }, 'Varsayılan')));
}

function themeEditor() {
  const theme = section(state.config, 'theme');
  const cards = ['light', 'dark'].map((mode) => {
    const palette = section(theme, mode);
    return h('div', { class: 'card' },
      h('h2', {}, mode === 'light' ? 'Açık tema' : 'Koyu tema'),
      h('p', { class: 'muted' }, 'Boş bırakılan renkler uygulamanın kendi rengini kullanır. Antrenörün seçtiği marka rengi, vurgu renginin önüne geçer.'),
      h('div', { class: 'grid2' }, Object.keys(PALETTE_FIELDS).map((field) => colorField(palette, field, PALETTES[mode][field]))));
  });
  const scale = theme.radius_scale ?? 1;
  const value = h('span', {}, `${Math.round(scale * 100)}%`);
  const slider = h('input', { type: 'range', min: 0, max: 2, step: 0.05, value: scale });
  slider.addEventListener('input', () => {
    const n = Number(slider.value);
    if (n === 1) delete theme.radius_scale; else theme.radius_scale = n;
    value.textContent = `${Math.round(n * 100)}%`;
    changed();
  });
  return [h('div', { class: 'card' }, h('h2', {}, 'Köşe yuvarlaklığı'),
    h('p', { class: 'muted' }, '%0 köşeli, %100 mevcut tasarım, %200 çok yuvarlak.'), h('div', { class: 'row' }, slider, value)), ...cards];
}

function orderEditor(key) {
  const layout = section(state.config, 'layout');
  const defaults = DEFAULT_ORDERS[key];
  const current = layout[key] || defaults;
  const items = [...current, ...defaults.filter((item) => !current.includes(item))];
  const list = h('ul', { class: 'sortable' });
  const write = (order) => { layout[key] = order; render(); };
  items.forEach((item, index) => {
    const on = current.includes(item);
    const enabled = () => items.filter((i) => current.includes(i));
    list.append(h('li', { class: on ? '' : 'off' },
      h('input', { type: 'checkbox', checked: on, title: 'Göster', onchange: (e) => {
        const next = e.target.checked ? items.filter((i) => current.includes(i) || i === item) : enabled().filter((i) => i !== item);
        write(next);
      } }),
      h('span', { class: 'name' }, SECTION_NAMES[item] || item),
      h('button', { class: 'ghost small', type: 'button', disabled: index === 0, title: 'Yukarı', onclick: () => {
        const next = [...items]; [next[index - 1], next[index]] = [next[index], next[index - 1]];
        write(next.filter((i) => current.includes(i)));
      } }, '↑'),
      h('button', { class: 'ghost small', type: 'button', disabled: index === items.length - 1, title: 'Aşağı', onclick: () => {
        const next = [...items]; [next[index + 1], next[index]] = [next[index], next[index + 1]];
        write(next.filter((i) => current.includes(i)));
      } }, '↓')));
  });
  return h('div', { class: 'card' },
    h('div', { class: 'row' }, h('h2', { class: 'grow' }, ORDER_TITLES[key]),
      layout[key] ? h('button', { class: 'ghost small', type: 'button', onclick: () => { delete layout[key]; render(); } }, 'Varsayılana dön') : null),
    h('p', { class: 'muted' }, 'İşareti kaldırılan bölüm gizlenir; oklarla sırayı değiştir.'), list);
}

function layoutEditor() { return Object.keys(DEFAULT_ORDERS).map(orderEditor); }

function textsEditor() {
  const texts = section(state.config, 'texts');
  const filter = h('input', { placeholder: 'Ara: anahtar ya da metin…', value: state.textFilter });
  const table = h('div', { class: 'texts-table' });
  const draw = () => {
    table.replaceChildren();
    const q = state.textFilter.toLocaleLowerCase('tr');
    for (const entry of state.texts) {
      if (q && !`${entry.key} ${entry.default} ${texts[entry.key] || ''}`.toLocaleLowerCase('tr').includes(q)) continue;
      const input = h('textarea', { rows: 1, placeholder: entry.default, value: texts[entry.key] || '' });
      const row = h('div', { class: `text-row${texts[entry.key] ? ' changed' : ''}` },
        h('div', {}, h('div', { class: 'key' }, entry.key),
          entry.placeholders.length ? h('div', { class: 'def' }, `Kullanılabilir: ${entry.placeholders.map((p) => `{${p}}`).join(', ')}`) : null),
        h('div', {}, input, h('div', { class: 'def' }, `Varsayılan: ${entry.default}`)));
      input.addEventListener('input', () => {
        if (input.value.trim()) texts[entry.key] = input.value; else delete texts[entry.key];
        row.classList.toggle('changed', Boolean(texts[entry.key]));
        changed();
      });
      table.append(row);
    }
  };
  filter.addEventListener('input', () => { state.textFilter = filter.value; draw(); });
  draw();
  const count = Object.keys(texts).length;
  return [h('div', { class: 'card' }, h('h2', {}, 'Metinler'),
    h('p', { class: 'muted' }, `Boş bırakılan alan uygulamanın kendi metnini kullanır. ${count} metin değiştirildi. Yeni metin anahtarları uygulama güncellemeleriyle eklenir.`),
    filter, table)];
}

function actionEditor(holder, key, required) {
  const action = holder[key];
  const kind = h('select', {},
    required ? null : h('option', { value: '' }, 'Dokunulamaz'),
    h('option', { value: 'url' }, 'Bağlantı aç (https)'),
    h('option', { value: 'tab' }, 'Sekmeye git'),
    h('option', { value: 'request_lesson' }, 'Ders iste (üye)'));
  kind.value = action?.kind || (required ? 'url' : '');
  const extra = h('div', {});
  const drawExtra = () => {
    extra.replaceChildren();
    const current = holder[key];
    if (current?.kind === 'url') {
      const url = h('input', { placeholder: 'https://…', value: current.url || '' });
      url.addEventListener('input', () => { current.url = url.value.trim(); changed(); });
      extra.append(url);
    } else if (current?.kind === 'tab') {
      const tab = h('select', {}, Object.entries(TAB_NAMES).map(([v, n]) => h('option', { value: v }, n)));
      tab.value = current.tab || 'home';
      current.tab = tab.value;
      tab.addEventListener('change', () => { current.tab = tab.value; changed(); });
      extra.append(tab);
    }
  };
  kind.addEventListener('change', () => {
    holder[key] = kind.value ? { kind: kind.value, ...(kind.value === 'url' ? { url: '' } : {}) } : undefined;
    if (!kind.value) delete holder[key];
    drawExtra(); changed();
  });
  if (required && !holder[key]) holder[key] = { kind: 'url', url: '' };
  drawExtra();
  return h('label', {}, 'Dokununca', h('div', { class: 'row' }, kind, h('div', { class: 'grow' }, extra)));
}

function itemEditor(block, index) {
  const item = block.items[index];
  const field = (label, key, attrs = {}) => {
    const input = h(attrs.multiline ? 'textarea' : 'input', { value: item[key] ?? '', ...attrs.input });
    input.addEventListener('input', () => {
      item[key] = attrs.number ? Number(input.value) : input.value;
      changed();
    });
    return h('label', {}, label, input);
  };
  const select = (label, key, options) => {
    const s = h('select', {}, Object.entries(options).map(([v, n]) => h('option', { value: v }, n)));
    s.value = item[key] || Object.keys(options)[0];
    item[key] = s.value;
    s.addEventListener('change', () => { item[key] = s.value; changed(); });
    return h('label', {}, label, s);
  };
  let body;
  switch (item.type) {
    case 'card':
      body = [field('Başlık', 'title'), field('Açıklama', 'body', { multiline: true }),
        h('div', { class: 'grid2' },
          select('Simge', 'icon', Object.fromEntries([['', 'Yok'], ...(state.workspace.catalog.icons || []).map((i) => [i, i])])),
          select('Renk', 'tone', TONE_NAMES)),
        actionEditor(item, 'action', false)];
      if (!item.icon) delete item.icon;
      break;
    case 'text':
      body = [field('Metin', 'text', { multiline: true }), select('Stil', 'style', { title: 'Başlık', body: 'Normal', caption: 'Küçük not' })];
      break;
    case 'image':
      body = [field('Resim adresi (https)', 'url'), field('En/boy oranı (örn. 1.78 = 16:9)', 'aspect', { number: true, input: { type: 'number', step: 0.01, min: 0.25, max: 4 } }),
        field('Açıklama (erişilebilirlik)', 'alt'), actionEditor(item, 'action', false)];
      break;
    case 'button':
      body = [field('Yazı', 'label'), select('Stil', 'style', { primary: 'Dolu', secondary: 'Çerçeveli' }), actionEditor(item, 'action', true)];
      break;
    default:
      body = [h('p', { class: 'muted' }, 'Bölümler arasına ince bir çizgi koyar.')];
  }
  const move = (delta) => { const items = block.items; [items[index], items[index + delta]] = [items[index + delta], items[index]]; render(); };
  return h('div', { class: 'item' },
    h('div', { class: 'row' }, h('strong', { class: 'grow' }, ITEM_TYPES[item.type] || item.type),
      h('button', { class: 'ghost small', type: 'button', disabled: index === 0, onclick: () => move(-1) }, '↑'),
      h('button', { class: 'ghost small', type: 'button', disabled: index === block.items.length - 1, onclick: () => move(1) }, '↓'),
      h('button', { class: 'danger small', type: 'button', onclick: () => { block.items.splice(index, 1); render(); } }, 'Sil')),
    body);
}

function toLocalInput(iso) {
  if (!iso) return '';
  const d = new Date(iso);
  const pad = (n) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

function blocksEditor() {
  state.config.blocks = state.config.blocks || [];
  const blocks = state.config.blocks;
  const cards = blocks.map((block, index) => {
    const id = h('input', { value: block.id, maxlength: 40 });
    id.addEventListener('input', () => { block.id = id.value.trim(); changed(); });
    const slot = h('select', {}, Object.entries(SLOT_NAMES).map(([v, n]) => h('option', { value: v }, n)));
    slot.value = block.slot; slot.addEventListener('change', () => { block.slot = slot.value; changed(); });
    const audience = h('select', {}, Object.entries(AUDIENCE_NAMES).map(([v, n]) => h('option', { value: v }, n)));
    audience.value = block.audience || 'all'; audience.addEventListener('change', () => { block.audience = audience.value; changed(); });
    const date = (key) => {
      const input = h('input', { type: 'datetime-local', value: toLocalInput(block[key]) });
      input.addEventListener('change', () => { if (input.value) block[key] = new Date(input.value).toISOString(); else delete block[key]; changed(); });
      return input;
    };
    const dismissible = h('input', { type: 'checkbox', checked: block.dismissible });
    dismissible.addEventListener('change', () => { block.dismissible = dismissible.checked; changed(); });
    const addType = h('select', {}, Object.entries(ITEM_TYPES).map(([v, n]) => h('option', { value: v }, n)));
    return h('div', { class: 'card block' },
      h('div', { class: 'row' }, h('h3', { class: 'grow' }, `Blok ${index + 1}`),
        h('button', { class: 'ghost small', type: 'button', disabled: index === 0, onclick: () => { [blocks[index - 1], blocks[index]] = [blocks[index], blocks[index - 1]]; render(); } }, '↑'),
        h('button', { class: 'ghost small', type: 'button', disabled: index === blocks.length - 1, onclick: () => { [blocks[index + 1], blocks[index]] = [blocks[index], blocks[index + 1]]; render(); } }, '↓'),
        h('button', { class: 'danger small', type: 'button', onclick: () => { blocks.splice(index, 1); render(); } }, 'Bloğu sil')),
      h('div', { class: 'grid2' },
        h('label', {}, 'Kimlik (benzersiz)', id), h('label', {}, 'Yer', slot), h('label', {}, 'Kimler görsün', audience),
        h('label', {}, 'Başlangıç (boş = hemen)', date('starts_at')), h('label', {}, 'Bitiş (boş = süresiz)', date('ends_at')),
        h('label', { class: 'row' }, dismissible, 'Kullanıcı kapatabilsin')),
      block.items.map((_, i) => itemEditor(block, i)),
      h('div', { class: 'row' }, addType, h('button', { class: 'secondary small', type: 'button', onclick: () => {
        const type = addType.value;
        const defaults = { card: { title: 'Yeni kart', tone: 'neutral' }, text: { text: 'Yeni metin', style: 'body' },
          image: { url: 'https://', aspect: 1.78, alt: '' }, button: { label: 'Dokun', style: 'primary', action: { kind: 'url', url: '' } }, divider: {} };
        block.items.push({ type, ...defaults[type] }); render();
      } }, '+ Bileşen ekle')));
  });
  return [h('div', { class: 'card' }, h('h2', {}, 'İçerik blokları'),
    h('p', { class: 'muted' }, 'Ana sayfada kampanya, duyuru veya ipucu göster. Kart, metin, resim, buton ve ayırıcıları sırayla diz. Bloğun yerini Düzen sekmesinden de taşıyabilirsin.'),
    h('button', { class: 'primary', type: 'button', onclick: () => {
      blocks.push({ id: `blok-${Date.now().toString(36)}`, slot: 'home_top', audience: 'all', dismissible: false,
        items: [{ type: 'card', title: 'Duyuru başlığı', body: 'Kısa açıklama', icon: 'campaign', tone: 'accent' }] });
      render();
    } }, '+ Yeni blok')), ...cards];
}

function listsEditor() {
  const lists = section(state.config, 'lists');
  const types = lists.lesson_types;
  const typeRows = (types || []).map((type, index) => {
    const name = h('input', { value: type.name, maxlength: 60 });
    name.addEventListener('input', () => { type.name = name.value; changed(); });
    const color = h('input', { type: 'color', value: type.color.toLowerCase() });
    color.addEventListener('input', () => { type.color = color.value.toUpperCase(); changed(); });
    return h('div', { class: 'row' }, color, h('div', { class: 'grow' }, name),
      h('button', { class: 'danger small', type: 'button', onclick: () => { types.splice(index, 1); render(); } }, 'Sil'));
  });
  const lessonCard = h('div', { class: 'card' },
    h('div', { class: 'row' }, h('h2', { class: 'grow' }, 'Ders türleri'),
      types ? h('button', { class: 'ghost small', type: 'button', onclick: () => { delete lists.lesson_types; render(); } }, 'Varsayılana dön')
        : h('button', { class: 'secondary small', type: 'button', onclick: () => { lists.lesson_types = clone(DEFAULT_LESSON_TYPES); render(); } }, 'Düzenlemeye başla')),
    types ? typeRows : h('p', { class: 'muted' }, `Varsayılan: ${DEFAULT_LESSON_TYPES.map((t) => t.name).join(', ')}`),
    types ? h('button', { class: 'secondary small', type: 'button', onclick: () => { types.push({ name: 'Yeni tür', color: '#86A956' }); render(); } }, '+ Tür ekle') : null);
  const stringCards = Object.entries(LISTS).map(([key, [title, defaults]]) => {
    const area = h('textarea', { rows: 6, placeholder: defaults.join('\n'), value: (lists[key] || []).join('\n') });
    area.addEventListener('input', () => {
      const values = area.value.split('\n').map((v) => v.trim()).filter(Boolean);
      if (values.length) lists[key] = values; else delete lists[key];
      changed();
    });
    return h('div', { class: 'card' }, h('div', { class: 'row' }, h('h2', { class: 'grow' }, title),
      h('button', { class: 'ghost small', type: 'button', onclick: () => { lists[key] = [...defaults]; render(); } }, 'Varsayılanları yükle')),
    h('p', { class: 'muted' }, 'Her satıra bir tane. Boş bırakılırsa uygulamanın kendi listesi kullanılır.'), area);
  });
  return [lessonCard, ...stringCards];
}

/** Rows added in this session; only their stored name may still change. */
const freshFields = new WeakSet();

/** "Su oranı (%)" -> "su_orani": the stored name for a new field. */
function fieldKey(label) {
  const map = { ç: 'c', ğ: 'g', ı: 'i', i: 'i', ö: 'o', ş: 's', ü: 'u' };
  const key = label.toLocaleLowerCase('tr').replace(/[çğıiöşü]/g, (c) => map[c])
    .normalize('NFD').replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z0-9]+/g, '_').replace(/^[^a-z]+|_+$/g, '').slice(0, 40);
  return key.length >= 2 ? key : '';
}

function measurementsEditor() {
  const defaults = state.workspace.catalog.default_measurements || [];
  const fields = state.config.measurements;
  const describe = (f) => `${f.label}${f.unit ? ` (${f.unit})` : ''}`;
  if (!fields) {
    return [h('div', { class: 'card' },
      h('div', { class: 'row' }, h('h2', { class: 'grow' }, 'Ölçüm alanları'),
        h('button', { class: 'secondary small', type: 'button', onclick: () => { state.config.measurements = clone(defaults); render(); } }, 'Düzenlemeye başla')),
      h('p', { class: 'muted' }, 'Antrenörün ölçüm formunda doldurduğu alanlar. Şu an uygulamanın varsayılan listesi kullanılıyor:'),
      h('p', {}, h('strong', {}, 'Genel: '), defaults.filter((f) => f.group !== 'girth').map(describe).join(', ')),
      h('p', {}, h('strong', {}, 'Çevre ölçüleri: '), defaults.filter((f) => f.group === 'girth').map(describe).join(', ')),
      h('p', { class: 'muted small' }, 'Bu liste uygulamanın 1.3.1 ve sonraki sürümlerinde geçerlidir; eski sürümler kendi listelerini göstermeye devam eder.'))];
  }
  const keys = fields.map((f) => f.key);
  const rows = fields.map((field, index) => {
    const fresh = freshFields.has(field);
    const label = h('input', { value: field.label || '', maxlength: 30, placeholder: 'Örn. Su oranı' });
    const unit = h('input', { value: field.unit || '', maxlength: 8, placeholder: 'kg, cm, %', style: { width: '80px' } });
    const min = h('input', { type: 'number', step: 'any', min: 0, value: field.min ?? '', style: { width: '90px' } });
    const max = h('input', { type: 'number', step: 'any', max: 1000, value: field.max ?? '', style: { width: '90px' } });
    const group = h('select', {},
      h('option', { value: 'body', selected: field.group !== 'girth' }, 'Genel'),
      h('option', { value: 'girth', selected: field.group === 'girth' }, 'Çevre ölçüsü'));
    const key = h('input', { value: field.key || '', maxlength: 40, readonly: !fresh, title: fresh ? 'Kaydedilen değerlerin adı' : 'Kayıtlı ölçümler bu ada bağlı; değiştirilemez' });
    let keyTouched = !fresh || (field.key && field.key !== fieldKey(field.label || ''));
    const problem = h('p', { class: 'error small' });
    const check = () => {
      const issues = [];
      if (!/^[a-z][a-z0-9_]{1,39}$/.test(field.key || '')) issues.push('Anahtar a-z ile başlamalı, sadece a-z, 0-9 ve _ içermeli.');
      if (keys.filter((k) => k === field.key).length > 1) issues.push('Bu anahtar listede iki kez var.');
      if (!(field.min > 0 && field.max <= 1000 && field.min < field.max)) issues.push('En az 0\'dan büyük, en çok 1000 ve en azdan büyük olmalı.');
      if (!(field.label || '').trim()) issues.push('Ad boş olamaz.');
      problem.textContent = issues.join(' ');
      problem.hidden = !issues.length;
    };
    label.addEventListener('input', () => {
      field.label = label.value;
      if (fresh && !keyTouched) { field.key = fieldKey(label.value); key.value = field.key; keys[index] = field.key; }
      check(); changed();
    });
    key.addEventListener('input', () => { keyTouched = true; field.key = key.value.trim(); keys[index] = field.key; check(); changed(); });
    unit.addEventListener('input', () => { field.unit = unit.value; changed(); });
    min.addEventListener('input', () => { field.min = min.value === '' ? undefined : Number(min.value); check(); changed(); });
    max.addEventListener('input', () => { field.max = max.value === '' ? undefined : Number(max.value); check(); changed(); });
    group.addEventListener('change', () => { field.group = group.value; changed(); });
    const move = (to) => { fields.splice(to, 0, fields.splice(index, 1)[0]); render(); };
    check();
    return h('div', { class: 'card' },
      h('div', { class: 'row' },
        h('label', { class: 'grow' }, 'Ad', label),
        h('label', {}, 'Birim', unit),
        h('label', {}, 'En az', min),
        h('label', {}, 'En çok', max),
        h('label', {}, 'Bölüm', group)),
      h('div', { class: 'row' },
        h('label', { class: 'grow' }, 'Anahtar', key),
        h('button', { class: 'ghost small', type: 'button', disabled: index === 0, onclick: () => move(index - 1) }, '↑'),
        h('button', { class: 'ghost small', type: 'button', disabled: index === fields.length - 1, onclick: () => move(index + 1) }, '↓'),
        h('button', { class: 'danger small', type: 'button', disabled: fields.length === 1, onclick: async () => {
          if (!fresh && !(await confirmDialog('Alanı kaldır',
            `"${field.label}" formdan kalkar. Daha önce kaydedilen değerler silinmez; alanı aynı anahtarla geri eklersen tekrar görünür.`, 'Kaldır'))) return;
          fields.splice(index, 1); render();
        } }, 'Kaldır')),
      problem);
  });
  return [h('div', { class: 'card' },
    h('div', { class: 'row' }, h('h2', { class: 'grow' }, 'Ölçüm alanları'),
      h('button', { class: 'ghost small', type: 'button', onclick: () => { delete state.config.measurements; render(); } }, 'Varsayılana dön')),
    h('p', { class: 'muted' }, 'Sıra formdaki sırayla aynıdır. "Genel" alanlar üstte, "Çevre ölçüsü" alanları altta iki sütun hâlinde gösterilir. En az / en çok, formun kabul ettiği aralıktır.'),
    h('p', { class: 'muted small' }, 'Anahtar, kayıtlı değerlerin adıdır; alan kaydedildikten sonra değiştirilemez. Bu liste uygulamanın 1.3.1 ve sonraki sürümlerinde geçerlidir.')),
  ...rows,
  h('button', { class: 'primary', type: 'button', onclick: () => {
    const field = { key: '', label: '', unit: '', min: 1, max: 100, group: 'body' };
    freshFields.add(field);
    fields.push(field);
    render();
  } }, '+ Alan ekle')];
}

function featuresEditor() {
  const features = section(state.config, 'features');
  return [h('div', { class: 'card' }, h('h2', {}, 'Özellikler'),
    h('p', { class: 'muted' }, 'Kapatılan özellik uygulamada gizlenir; veriler silinmez, tekrar açınca geri gelir.'),
    (state.workspace.catalog.features || []).map((key) => {
      const [name, detail] = FEATURE_NAMES[key] || [key, ''];
      const box = h('input', { type: 'checkbox', checked: features[key] !== false });
      box.addEventListener('change', () => { if (box.checked) delete features[key]; else features[key] = false; changed(); });
      return h('label', { class: 'row' }, box, h('div', { class: 'grow' }, h('div', {}, name), h('div', { class: 'muted small' }, detail)));
    }))];
}

function appEditor() {
  const app = section(state.config, 'app');
  const maintenance = section(app, 'maintenance');
  const minBuild = h('input', { type: 'number', min: 1, value: app.min_build ?? '' });
  minBuild.addEventListener('input', () => { if (minBuild.value) app.min_build = Number(minBuild.value); else delete app.min_build; changed(); });
  const message = h('textarea', { placeholder: 'Devam etmek için uygulamanın yeni sürümünü App Store\'dan yükle.', value: app.update_message || '' });
  message.addEventListener('input', () => { if (message.value.trim()) app.update_message = message.value; else delete app.update_message; changed(); });
  const store = h('input', { placeholder: 'https://apps.apple.com/tr/app/form-studio/id6842004290', value: app.store_url || '' });
  store.addEventListener('input', () => { if (store.value.trim()) app.store_url = store.value.trim(); else delete app.store_url; changed(); });
  const enabled = h('input', { type: 'checkbox', checked: maintenance.enabled });
  const mMessage = h('textarea', { placeholder: 'Ör. Sunucu bakımı 15 dakika sürecek.', value: maintenance.message || '' });
  enabled.addEventListener('change', () => { maintenance.enabled = enabled.checked; if (!enabled.checked && !maintenance.message) delete app.maintenance; changed(); });
  mMessage.addEventListener('input', () => { maintenance.message = mMessage.value; changed(); });
  return [
    h('div', { class: 'card' }, h('h2', {}, 'Zorunlu güncelleme'),
      h('p', { class: 'muted' }, 'Bu derleme numarasından eski uygulamalar, güncellenene kadar "Güncelleme gerekiyor" ekranında kalır. Mevcut mağaza sürümünün numarasından büyük değer girme!'),
      h('div', { class: 'grid2' }, h('label', {}, 'En düşük derleme (build)', minBuild), h('label', {}, 'App Store adresi', store)),
      h('label', {}, 'Mesaj', message)),
    h('div', { class: 'card' }, h('h2', {}, 'Bakım modu'),
      h('p', { class: 'muted' }, 'Açıkken uygulama bakım ekranını gösterir. Bitince kapatıp yayınla.'),
      h('label', { class: 'row' }, enabled, 'Bakım modunu aç'), h('label', {}, 'Mesaj', mMessage)),
    h('div', { class: 'card' }, h('h2', {}, 'Acil durum'),
      h('p', { class: 'muted' }, 'Yayındaki tüm panel ayarlarını kapatır; uygulamalar kendi varsayılan tasarımına döner. Kayıtlı sürümler silinmez.'),
      h('button', { class: 'danger', type: 'button', onclick: async () => {
        if (!await confirmDialog('Varsayılan tasarıma dönülsün mü?', 'Yayındaki ayarlar kapanır. İstediğin zaman Geçmiş sekmesinden tekrar yayınlayabilirsin.', 'Varsayılana dön')) return;
        try { await api('DELETE', '/v1/admin/ui-config/live'); await loadWorkspace(); banner('Uygulamalar varsayılan tasarıma döndü.'); render(); } catch (e) { banner(e.message, true); }
      } }, 'Uygulamayı varsayılan tasarıma döndür')),
  ];
}

async function historyEditor() {
  const holder = h('div', { class: 'card' }, h('h2', {}, 'Geçmiş'), h('p', { class: 'muted' }, 'Yükleniyor…'));
  api('GET', '/v1/admin/ui-config/history').then((rows) => {
    const live = state.workspace.live_id;
    holder.replaceChildren(h('h2', {}, 'Geçmiş'),
      h('p', { class: 'muted' }, 'Eski bir sürümü yayınlamak, o sürüme geri dönmek demektir.'),
      h('ul', { class: 'history' }, rows.map((row) => h('li', {},
        h('div', { class: 'meta' },
          h('div', {}, h('strong', {}, `#${row.id} `), row.note || h('span', { class: 'muted' }, '(not yok)'), row.id === live ? h('span', { class: 'live' }, '  ● Yayında') : null),
          h('div', { class: 'muted small' }, `${new Date(row.created_at).toLocaleString('tr-TR')} · ${row.created_by || '?'}`)),
        h('button', { class: 'secondary small', type: 'button', onclick: async () => {
          if (dirty() && !await confirmDialog('Kaydedilmemiş değişiklikler var', 'Düzenleyiciye eski sürümü yüklersen şu anki değişikliklerin kaybolur.', 'Yükle')) return;
          state.config = await api('GET', `/v1/admin/ui-config/${row.id}`); banner(`#${row.id} düzenleyiciye yüklendi. Kaydetmeden yayına girmez.`); render();
        } }, 'Düzenleyiciye yükle'),
        row.id === live ? null : h('button', { class: 'primary small', type: 'button', onclick: async () => {
          if (!await confirmDialog(`#${row.id} yayınlansın mı?`, 'Tüm kullanıcılar bu sürüme geçer.', 'Yayınla')) return;
          try { await api('POST', `/v1/admin/ui-config/${row.id}/publish`); await loadWorkspace(); banner(`#${row.id} yayında.`); render(); } catch (e) { banner(e.message, true); }
        } }, 'Bunu yayınla')))));
  }).catch((e) => banner(e.message, true));
  return [holder];
}

function jsonEditor() {
  const area = h('textarea', { class: 'json', spellcheck: 'false', value: JSON.stringify(prune(state.config), null, 2) });
  return [h('div', { class: 'card' }, h('h2', {}, 'JSON (ileri düzey)'),
    h('p', { class: 'muted' }, 'Tüm ayarları tek seferde düzenle veya başka yere kopyala. Sunucu kaydederken her alanı doğrular.'),
    area, h('div', { class: 'row' }, h('button', { class: 'secondary', type: 'button', onclick: () => {
      try { state.config = JSON.parse(area.value || '{}'); banner('JSON düzenleyiciye uygulandı.'); render(); } catch (e) { banner(`Geçersiz JSON: ${e.message}`, true); }
    } }, 'Düzenleyiciye uygula')))];
}

const EDITORS = { theme: themeEditor, layout: layoutEditor, texts: textsEditor, blocks: blocksEditor,
  lists: listsEditor, measurements: measurementsEditor, features: featuresEditor, app: appEditor, history: historyEditor, json: jsonEditor };

async function render() {
  for (const button of document.querySelectorAll('.tabs button')) {
    button.setAttribute('aria-selected', String(button.dataset.tab === state.tab));
  }
  const nodes = await EDITORS[state.tab]();
  $('editor').replaceChildren(...nodes);
  updateStatus();
  renderPreview();
}

// ------------------------------------------------------------ preview

function previewPalette() {
  const remote = state.config.theme?.[state.mode] || {};
  return { ...PALETTES[state.mode], ...Object.fromEntries(Object.entries(remote).filter(([, v]) => v)) };
}

function t(key, fallback) { const v = state.config.texts?.[key]; return v && v.trim() ? v : fallback; }

function renderPreview() {
  const p = previewPalette();
  const r = (n) => `${n * (state.config.theme?.radius_scale ?? 1)}px`;
  const screen = $('preview');
  screen.style.background = p.canvas;
  screen.style.color = p.ink;
  const card = (children, extra = {}) => h('div', { class: 'p-card', style: { background: p.surface, borderRadius: r(18), ...extra } }, children);
  const header = (text, action) => h('div', { class: 'p-section' }, h('span', {}, text), action ? h('span', { style: { color: p.muted, fontSize: '11px' } }, action) : null);
  const role = state.role;
  const app = state.config.app || {};
  if (app.maintenance?.enabled) {
    screen.replaceChildren(h('div', { style: { textAlign: 'center', marginTop: '200px' } },
      h('div', { class: 'p-title' }, t('gate.maintenance.title', 'Kısa bir bakımdayız')),
      h('p', { style: { color: p.muted } }, app.maintenance.message || '')));
    return;
  }
  const blocks = (slot) => (state.config.blocks || []).filter((b) => b.slot === slot && (b.audience === 'all' || b.audience === role) &&
    (!b.starts_at || new Date(b.starts_at) <= new Date()) && (!b.ends_at || new Date(b.ends_at) > new Date()))
    .map((b) => h('div', { class: 'p-block' }, b.items.map((item) => previewItem(item, p, r))));
  const tile = (label) => h('div', { class: 'p-tile', style: { background: p.surface, borderRadius: r(16) } }, label);
  const quick = (key, names) => (state.config.layout?.[key] || DEFAULT_ORDERS[key]).map((a) => tile(names[a] || a));
  const sections = {
    blocks_top: () => blocks('home_top'),
    blocks_bottom: () => blocks('home_bottom'),
    hero: () => h('div', { class: 'p-hero', style: { background: p.hero, borderRadius: r(24) } },
      h('span', { class: 'tag', style: { color: p.accent } }, 'BUGÜNÜN ÖZETİ'),
      h('div', { class: 'big' }, role === 'trainer' ? t('trainer.home.hero.count_title', '{count} ders planlandı').replace('{count}', '2') : t('member.home.hero.empty_title', 'Planlanmış ders yok')),
      h('div', { style: { opacity: 0.8, marginTop: '4px', fontSize: '12px' } }, role === 'trainer' ? `${t('trainer.home.hero.next', 'Sıradaki')}: 18:00 · Ayşe Demir` : t('member.home.hero.request_subtitle', 'Ders istemek için dokun'))),
    requests: () => card([h('strong', {}, '1 · Yeni ders talebi')]),
    overview: () => [header(t('trainer.home.overview.title', 'Genel bakış')),
      h('div', { class: 'p-row' }, tile(`2\n${t('trainer.home.overview.today', 'Bugünkü ders')}`), tile(`5\n${t('trainer.home.overview.members', 'Üye')}`), tile(`1\n${t('trainer.home.overview.new', 'Yeni üye')}`))],
    quick_actions: () => role === 'trainer'
      ? [header(t('trainer.home.quick.title', 'Hızlı işlemler')), h('div', { class: 'p-row' }, quick('trainer_quick_actions', {
          add_member: t('trainer.home.quick.add_member', 'Üye ekle'), plan_lesson: t('trainer.home.quick.plan_lesson', 'Ders planla'), find_members: t('trainer.home.quick.find_members', 'Üyeleri bul') }))]
      : [header(t('member.home.quick.title', 'Kısayollar')), h('div', { class: 'p-row' }, quick('member_quick_actions', {
          request: t('member.home.quick.request', 'Ders iste'), workout: t('member.home.quick.workout', 'Antrenman'), diet: t('member.home.quick.diet', 'Beslenme'), measurements: t('member.home.quick.measurements', 'Ölçümler') }).filter((_, i, all) => state.config.features?.lesson_requests !== false || all[i].textContent !== t('member.home.quick.request', 'Ders iste')))],
    today_schedule: () => [header(t('trainer.home.today.title', 'Bugünün programı'), t('common.see_all', 'Tümünü gör')), card('10:00 · Mert Aydın — Üst vücut')],
    recent_members: () => [header(t('trainer.home.recent.title', 'Son üyelerin'), t('common.see_all_members', 'Hepsini gör')), card('Ayşe Demir'), card('Can Yılmaz')],
    lessons: () => [header(t('member.home.lessons.title', 'Yaklaşan dersler'), state.config.features?.lesson_requests === false ? null : t('member.home.lessons.request', '+ Ders iste')),
      card([h('strong', {}, t('member.home.lessons.empty_title', 'Yaklaşan ders yok')), h('div', { style: { color: p.muted } }, t('member.home.lessons.empty_detail', 'Önümüzdeki 4 haftada planlanmış dersin bulunmuyor.'))])],
    last_measurement: () => [header(t('member.home.measurement.title', 'Son ölçüm')), card('72,4 kg')],
  };
  const order = state.config.layout?.[`${role}_home`] || DEFAULT_ORDERS[`${role}_home`];
  if (role === 'trainer' && !order.includes('requests')) delete sections.requests;
  const taglines = state.config.lists?.home_taglines;
  screen.replaceChildren(
    h('div', { class: 'p-brand' }, h('span', { class: 'logo', style: { background: p.hero, color: p.accent, borderRadius: r(8) } }, 'F'), 'FORM'),
    h('div', { class: 'p-greet', style: { color: p.muted } }, role === 'trainer' ? 'Günaydın Ahmet 👋' : 'Günaydın 👋'),
    h('div', { class: 'p-title' }, role === 'trainer' ? (taglines?.[0] || 'Bugün kontrol sende.') : 'Merhaba Ayşe'),
    ...order.map((name) => sections[name]?.()).flat().filter(Boolean));
}

function previewItem(item, p, r) {
  const tones = { accent: [p.accent, '#111'], success: ['#E3F3E8', p.ink], warning: ['#FFF2DC', p.ink], danger: ['#FDE7E4', p.ink], neutral: [p.surface, p.ink] };
  switch (item.type) {
    case 'card': {
      const [bg, fg] = tones[item.tone] || tones.neutral;
      return h('div', { class: 'p-ann', style: { background: bg, color: fg, borderRadius: r(20) } },
        h('div', {}, h('strong', {}, item.title || ''), item.body ? h('div', { style: { opacity: 0.85, marginTop: '3px' } }, item.body) : null));
    }
    case 'text': return h('div', { style: { fontWeight: item.style === 'title' ? 800 : 400, fontSize: item.style === 'title' ? '16px' : item.style === 'caption' ? '11px' : '13px', color: item.style === 'caption' ? p.muted : p.ink } }, item.text || '');
    case 'image': return /^https:\/\//.test(item.url || '') && item.url.length > 8
      ? h('img', { src: item.url, alt: item.alt || '', style: { aspectRatio: String(item.aspect || 1.78), borderRadius: r(18) } }) : h('div', { class: 'muted small' }, '(resim adresi gir)');
    case 'button': return h('div', { class: 'p-btn', style: item.style === 'secondary'
      ? { border: `1px solid ${p.muted}`, borderRadius: r(15) } : { background: p.ink, color: p.canvas, borderRadius: r(15) } }, item.label || '');
    default: return h('hr', { style: { border: 0, borderTop: `1px solid ${p.muted}`, opacity: 0.3, width: '100%' } });
  }
}

// ------------------------------------------------------------ wiring

function segmented(id, key) {
  for (const button of $(id).querySelectorAll('button')) {
    button.addEventListener('click', () => {
      state[key] = button.dataset.value;
      for (const other of $(id).querySelectorAll('button')) other.setAttribute('aria-pressed', String(other === button));
      renderPreview();
    });
  }
}

document.addEventListener('DOMContentLoaded', async () => {
  $('login-form').addEventListener('submit', login);
  $('save').addEventListener('click', onSave);
  $('publish').addEventListener('click', onPublish);
  $('logout').addEventListener('click', () => logout());
  for (const button of document.querySelectorAll('.tabs button')) {
    button.addEventListener('click', () => { state.tab = button.dataset.tab; render(); });
  }
  segmented('preview-role', 'role');
  segmented('preview-mode', 'mode');
  window.addEventListener('beforeunload', (event) => { if (state.workspace && dirty()) event.preventDefault(); });

  const stored = sessionStorage.getItem(SESSION_KEY);
  if (stored) {
    try { state.session = JSON.parse(stored); await start(); return; } catch { saveSession(null); }
  }
  $('login').hidden = false;
});
