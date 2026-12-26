// The contact's page, the buyer's page, the panel while an order or a drop is open, and the bar while a crate is opened.
const root = document.getElementById('app')
const side = document.getElementById('panel')
const bar = document.getElementById('progress')
const S = { labels: {}, data: null, busy: false, picked: new Set() }

const t = (key, ...args) => {
  let text = S.labels[key] ?? key
  for (const a of args) text = text.replace('%s', () => a)
  return text
}
const money = n => '$' + Number(n || 0).toLocaleString()

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null) continue
    if (k === 'class') el.className = v
    else if (k === 'text') el.textContent = v
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-')) el.setAttribute(k, v)
    else el[k] = v
  }
  for (const kid of kids) if (kid) el.append(kid)
  return el
}

function closeIcon() {
  const ns = 'http://www.w3.org/2000/svg'
  const svg = document.createElementNS(ns, 'svg')
  for (const [k, v] of Object.entries({ viewBox: '0 0 24 24', width: 18, height: 18, fill: 'none', stroke: 'currentColor', 'stroke-width': 1.8, 'stroke-linecap': 'round', 'aria-hidden': 'true' })) svg.setAttribute(k, v)
  const path = document.createElementNS(ns, 'path')
  path.setAttribute('d', 'M6 6l12 12M18 6L6 18')
  svg.append(path)
  return svg
}

async function post(name, body = {}) {
  try {
    const res = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(body) })
    return (await res.json()) || {}
  } catch {
    return { ok: false, err: 'err_generic' }
  }
}
const close = () => post('close')

function toast(text) {
  root.querySelectorAll('.toast').forEach(e => e.remove())
  const node = h('div', { class: 'toast', text: '✕ ' + text, role: 'alert' })
  root.querySelector('.win')?.append(node)
  setTimeout(() => node.remove(), 3200)
}

async function ask(name, body) {
  if (S.busy) return
  S.busy = true
  const res = await post(name, body)
  S.busy = false
  if (root.hidden) return
  if (res.ok) {
    if (res.stock) { S.data.stock = res.stock; pickAll(); draw() }
    return
  }
  if (res.data) { S.data = res.data; draw() }
  toast(t(res.err || 'err_generic', res.arg))
}

const list = v => (Array.isArray(v) ? v : [])
const clock = s => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`
const row = (label, value) => h('div', { class: 'mrow' }, h('span', { text: label }), h('b', { text: value }))

/* the contact */
// Why nothing can be ordered now, or nothing.
function blocked(d) {
  if (list(d.orders).some(o => o.mine)) return t('err_open')
  if (!d.police) return t('err_police')
  if (d.left <= 0) return t('err_limit_server')
  if (d.own <= 0) return t('err_limit_player')
  if (d.gang && d.ours <= 0) return t('err_limit_gang')
}

function offer(o, d, stop) {
  const off = !!stop || !!o.need
  return h('section', { class: 'box' },
    h('div', { class: 'top' },
      h('div', { class: 'what' }, h('b', { text: t('kind_' + o.kind) }), h('span', { text: t('contents', o.crates, o.weapons) }), h('span', { text: t('what_' + o.kind) })),
      h('div', { class: 'pay', text: money(o.price) })),
    o.need
      ? h('div', { class: 'small', text: t('need_level', o.need) })
      : h('div', { class: 'buttons' },
        h('button', { class: 'primary', text: t('pay_cash'), disabled: off, onclick: () => ask('order', { kind: o.kind, source: 'cash' }) }),
        d.gang ? h('button', { text: t('pay_gang'), disabled: off, onclick: () => ask('order', { kind: o.kind, source: 'gang' }) }) : null))
}

function contactPage(d) {
  const stop = blocked(d)
  const open = list(d.orders)
  return [
    h('div', { class: 'note', text: t('intro', d.minutes) }),
    ...open.map(o => h('section', { class: 'box' }, row(t('order_open'), t('kind_' + o.kind)), row(t('panel_place'), o.area), row(t('panel_time'), clock(o.left)),
      o.mine ? h('button', { text: t('new_flares'), onclick: () => ask('flares') }) : null)),
    stop ? h('div', { class: 'stop', text: '! ' + stop }) : null,
    ...list(d.offers).map(o => offer(o, d, stop)),
    h('section', { class: 'box' }, h('b', { text: t('today') }), row(t('left_server'), `${d.left} / ${d.limits[0]}`), row(t('left_player'), `${d.own} / ${d.limits[1]}`), d.gang ? row(d.gang, `${d.ours} / ${d.limits[2]}`) : null),
    h('button', { text: t('ask_buyer'), onclick: () => ask('ask') })]
}

/* the buyer */
const pickAll = () => { S.picked = new Set(list(S.data.stock).map(s => s.slot)) }
function buyerPage(d) {
  const stock = list(d.stock)
  if (!stock.length) return [h('div', { class: 'note', text: t('buyer_intro') }), h('div', { class: 'note', text: t('err_nothing') })]
  const picked = stock.filter(s => S.picked.has(s.slot))
  const sum = picked.reduce((n, s) => n + s.price, 0)
  const toggle = s => { S.picked.has(s.slot) ? S.picked.delete(s.slot) : S.picked.add(s.slot); draw(s.slot) }
  return [h('div', { class: 'note', text: t('buyer_intro') }),
    h('div', { class: 'box list' }, ...stock.map(s => h('label', { class: 'pick' },
      h('input', { type: 'checkbox', checked: S.picked.has(s.slot), 'data-slot': s.slot, onchange: () => toggle(s) }),
      h('span', { class: 'name' }, h('b', { text: s.label }), h('small', { text: t('condition', s.state + '%') })),
      h('b', { text: money(s.price) })))),
    h('button', { class: 'primary', text: t('sell', picked.length, money(sum)), disabled: !picked.length, onclick: () => ask('sell', { slots: picked.map(s => s.slot) }) })]
}

function draw(focus) {
  const d = S.data
  const title = t(d.page === 'buyer' ? 'title_buyer' : 'title')
  const top = root.querySelector('.body')?.scrollTop || 0
  const body = h('div', { class: 'body' }, ...(d.page === 'buyer' ? buyerPage(d) : contactPage(d)))
  root.replaceChildren(h('div', { class: 'win', role: 'dialog', 'aria-label': title },
    h('header', {}, h('h1', { text: title }), h('button', { class: 'x', title: t('close'), 'aria-label': t('close'), onclick: close }, closeIcon())), body))
  body.scrollTop = top
  if (focus) root.querySelector(`[data-slot="${focus}"]`)?.focus()
}

function panel(d) {
  side.className = ['right', 'left', 'top-left', 'top'].includes(d.position) ? d.position : 'right'
  side.replaceChildren(h('h2', { text: d.title }), h('div', { class: 'status', text: d.status }), ...d.rows.map(([label, value]) => row(label, value)))
}

function progress(d) {
  bar.hidden = !d.seconds
  if (!d.seconds) return bar.replaceChildren()
  const fill = h('i')
  fill.style.animationDuration = d.seconds + 's'
  bar.replaceChildren(h('span', { text: d.text }), h('div', { class: 'track' }, fill))
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'hide') side.hidden = true
  if (data.action === 'panel') { panel(data); side.hidden = false }
  if (data.action === 'progress') progress(data)
  if (data.action === 'close') { root.hidden = true; root.replaceChildren() }
  if (data.action === 'open') { S.labels = data.labels; S.busy = false; S.data = data.data; root.replaceChildren(); pickAll(); draw(); root.hidden = false }
})
window.addEventListener('keydown', e => { if (e.key === 'Escape' && !root.hidden) close() })
