// Tests for the customer statement page, run in jsdom with a fake fetch.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { JSDOM } from 'jsdom';

const html = readFileSync(new URL('../public/s/index.html', import.meta.url), 'utf8');
const script = readFileSync(new URL('../public/statement.js', import.meta.url), 'utf8');
const TOKEN = 'AbCdEfGhIjKlMnOpQrStUvWxYz0123456789-_AbCdE';

async function load({ hash = TOKEN, config = { supabaseUrl: 'https://test.supabase.co', publishableKey: 'pk' }, reply }) {
  const dom = new JSDOM(html, { url: `https://remindam.pages.dev/s/#${hash}`, runScripts: 'outside-only' });
  const calls = [];
  dom.window.REMINDAM_CONFIG = config;
  dom.window.fetch = async (url, init) => {
    calls.push({ url, init });
    const r = typeof reply === 'function' ? reply(JSON.parse(init.body)) : reply;
    if (r instanceof Error) throw r;
    return { ok: true, json: async () => r };
  };
  dom.window.eval(script);
  await new Promise((resolve) => setTimeout(resolve, 20));
  return { doc: dom.window.document, calls, window: dom.window };
}

const sample = {
  shopName: 'Musa Stores',
  customerName: 'Amina <img src=x onerror=alert(1)>',
  balanceKobo: 1275050,
  lastUpdated: '2026-11-30T13:05:00Z',
  hasMore: false,
  entries: [
    { recordedAt: Date.UTC(2026, 10, 30, 12, 0), type: 'credit', amountKobo: 1475050, effectKobo: 1475050, cancelled: false, note: '<script>alert(2)</script>' },
    { recordedAt: Date.UTC(2026, 10, 29, 9, 0), type: 'paid', amountKobo: 200000, effectKobo: -200000, cancelled: true, note: null },
  ],
};

test('renders the balance, history and last-updated time', async () => {
  const { doc } = await load({ reply: sample });
  const text = doc.body.textContent;
  assert.match(text, /Musa Stores/);
  assert.match(text, /You owe/);
  assert.match(text, /₦12,750\.50/);
  assert.match(text, /Last updated 30 Nov 2026, 14:05/);
  assert.match(text, /Anything the shop recorded after that is not shown yet/);
  assert.match(text, /Paid \(cancelled\)/);
  assert.match(text, /Keep your own book free/);
});

test('names and notes are shown as text, never as markup', async () => {
  const { doc } = await load({ reply: sample });
  assert.equal(doc.querySelectorAll('img[src="x"]').length, 0);
  assert.equal(doc.querySelectorAll('#statement script').length, 0);
  assert.match(doc.body.textContent, /<script>alert\(2\)<\/script>/);
});

test('posts the token only to get_statement, without cookies or referrer', async () => {
  const { calls } = await load({ reply: sample });
  assert.equal(calls.length, 1);
  assert.equal(calls[0].url, 'https://test.supabase.co/rest/v1/rpc/get_statement');
  assert.equal(JSON.parse(calls[0].init.body).p_token, TOKEN);
  assert.equal(calls[0].init.credentials, 'omit');
  assert.equal(calls[0].init.referrerPolicy, 'no-referrer');
  assert.equal(calls[0].init.cache, 'no-store');
});

test('unknown or revoked links get one neutral message', async () => {
  const { doc } = await load({ reply: null });
  assert.match(doc.body.textContent, /not valid or the shop has turned it off/);
});

test('incomplete links never reach the network', async () => {
  const { doc, calls } = await load({ hash: 'short', reply: sample });
  assert.equal(calls.length, 0);
  assert.match(doc.body.textContent, /not complete/);
});

test('without configuration the page says statements are not connected', async () => {
  const { doc, calls } = await load({ config: { supabaseUrl: '', publishableKey: '' }, reply: sample });
  assert.equal(calls.length, 0);
  assert.match(doc.body.textContent, /not connected yet/);
});

test('network failure shows a retry message', async () => {
  const { doc } = await load({ reply: new Error('offline') });
  assert.match(doc.body.textContent, /could not load/);
});

test('customer holding credit and settled balances are worded correctly', async () => {
  let r = await load({ reply: { ...sample, balanceKobo: -50000 } });
  assert.match(r.doc.body.textContent, /Your credit with the shop/);
  assert.match(r.doc.body.textContent, /₦500/);
  r = await load({ reply: { ...sample, balanceKobo: 0 } });
  assert.match(r.doc.body.textContent, /Settled/);
});

// A fake server that pages exactly as get_statement does: newest first by
// (recordedAt, createdAt, id), with the full key of the last row as cursor.
function pagingServer(entries, pageSize) {
  const key = (e) => [e.recordedAt, e.createdAt, e.id];
  const before = (a, b) => {
    for (let i = 0; i < 3; i++) if (a[i] !== b[i]) return a[i] > b[i];
    return false;
  };
  const sorted = [...entries].sort((a, b) => (before(key(a), key(b)) ? -1 : 1));
  const requests = [];
  const reply = (body) => {
    requests.push(body.p_cursor);
    let rest = sorted;
    if (body.p_cursor != null) {
      const [r, c, id] = body.p_cursor.split(':');
      const at = [Number(r), Number(c), id];
      rest = sorted.filter((e) => before(at, key(e)));
    }
    const page = rest.slice(0, pageSize);
    const more = rest.length > pageSize;
    const last = page[page.length - 1];
    return {
      ...sample,
      entries: page.map(({ recordedAt, amountKobo }) => ({
        recordedAt, type: 'credit', amountKobo, effectKobo: amountKobo, cancelled: false, note: null,
      })),
      hasMore: more,
      nextCursor: more ? `${last.recordedAt}:${last.createdAt}:${last.id}` : null,
    };
  };
  return { reply, requests, sorted };
}

async function clickUntilDone(doc, window) {
  for (let i = 0; i < 20 && doc.querySelector('button.more'); i++) {
    doc.querySelector('button.more').click();
    await new Promise((resolve) => window.setTimeout(resolve, 10));
  }
}

test('pages share one timestamp: every entry appears once, in order', async () => {
  // 130 entries with the same recordedAt, in groups of 10 sharing createdAt,
  // plus one newer and one older entry. Page size 50 means 3 pages.
  const same = Date.UTC(2026, 10, 30, 12, 0);
  const entries = [];
  for (let i = 1; i <= 130; i++) {
    const id = `00000000-0000-4000-8000-${String((i * 7919) % 1000003).padStart(12, '0')}`;
    entries.push({ id, recordedAt: same, createdAt: same + Math.floor(i / 10), amountKobo: i * 100 });
  }
  entries.push({ id: '00000000-0000-4000-8000-00000000aaaa', recordedAt: same + 1, createdAt: same + 1, amountKobo: 999900 });
  entries.push({ id: '00000000-0000-4000-8000-00000000bbbb', recordedAt: same - 1, createdAt: same - 1, amountKobo: 888800 });
  const server = pagingServer(entries, 50);
  const { doc, window } = await load({ reply: server.reply });
  await clickUntilDone(doc, window);

  assert.equal(server.requests.length, 3);
  assert.equal(server.requests[0], null);
  assert.ok(server.requests.slice(1).every((c) => /^\d+:\d+:[0-9a-f-]{36}$/.test(c)), 'cursor passed back unchanged');
  const shown = [...doc.querySelectorAll('.entries li .amount-small')].map((n) => n.textContent);
  const expected = server.sorted.map((e) => '+' + '₦' + (e.amountKobo / 100).toLocaleString('en-US'));
  assert.equal(shown.length, 132, 'no entry missing');
  assert.equal(new Set(shown).size, 132, 'no entry repeated');
  assert.deepEqual(shown, expected, 'same order as the server');
  assert.equal(doc.querySelector('button.more'), null);
});

test('a failed page can be retried with the same cursor', async () => {
  const entries = Array.from({ length: 3 }, (_, i) => ({
    id: `00000000-0000-4000-8000-00000000000${i}`, recordedAt: 5, createdAt: 5, amountKobo: (i + 1) * 100,
  }));
  const server = pagingServer(entries, 2);
  let fail = true;
  const { doc, window } = await load({
    reply: (body) => {
      if (body.p_cursor != null && fail) { fail = false; return new Error('offline'); }
      return server.reply(body);
    },
  });
  doc.querySelector('button.more').click();
  await new Promise((resolve) => window.setTimeout(resolve, 10));
  assert.equal(doc.querySelector('button.more').disabled, false, 'button comes back after a failure');
  assert.equal(doc.querySelectorAll('.entries li').length, 2);
  await clickUntilDone(doc, window);
  assert.equal(doc.querySelectorAll('.entries li').length, 3);
  assert.equal(server.requests.length, 2, 'the retry sends the same cursor once more');
});
