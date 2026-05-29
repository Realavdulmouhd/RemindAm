// Tests for the Pages build step that writes config.js.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { cpSync, mkdtempSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { JSDOM } from 'jsdom';
import { ConfigError, renderConfig } from '../build-config.mjs';

const URL_OK = 'https://abcdefghijklmnop.supabase.co';
const jwt = (payload) =>
  ['eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9', Buffer.from(JSON.stringify(payload)).toString('base64url'), 'c2ln'].join('.');

function evalConfig(text) {
  const dom = new JSDOM('', { runScripts: 'outside-only' });
  dom.window.eval(text);
  return JSON.parse(JSON.stringify(dom.window.REMINDAM_CONFIG));
}

test('neither variable set keeps the committed file', () => {
  assert.equal(renderConfig({}), null);
  assert.equal(renderConfig({ SUPABASE_URL: ' ', SUPABASE_PUBLISHABLE_KEY: '' }), null);
});

test('writes both values for a publishable key', () => {
  const text = renderConfig({ SUPABASE_URL: `${URL_OK}/`, SUPABASE_PUBLISHABLE_KEY: ' sb_publishable_AbC-12_x ' });
  assert.deepEqual(evalConfig(text), { supabaseUrl: URL_OK, publishableKey: 'sb_publishable_AbC-12_x' });
});

test('accepts a legacy anon key', () => {
  const key = jwt({ iss: 'supabase', role: 'anon' });
  assert.equal(evalConfig(renderConfig({ SUPABASE_URL: URL_OK, SUPABASE_PUBLISHABLE_KEY: key })).publishableKey, key);
});

test('refuses only one of the two', () => {
  assert.throws(() => renderConfig({ SUPABASE_URL: URL_OK }), ConfigError);
  assert.throws(() => renderConfig({ SUPABASE_PUBLISHABLE_KEY: 'sb_publishable_x' }), ConfigError);
});

test('refuses secret and service-role keys', () => {
  for (const key of ['sb_secret_abc', jwt({ role: 'service_role' })]) {
    assert.throws(() => renderConfig({ SUPABASE_URL: URL_OK, SUPABASE_PUBLISHABLE_KEY: key }), ConfigError, key);
  }
});

test('refuses keys of unknown shape or with quotes', () => {
  for (const key of ['hello', "sb_publishable_x';alert(1);'", 'a b']) {
    assert.throws(() => renderConfig({ SUPABASE_URL: URL_OK, SUPABASE_PUBLISHABLE_KEY: key }), ConfigError, key);
  }
});

test('refuses URLs the statement page CSP would block', () => {
  for (const url of [
    'http://abcd.supabase.co',
    'https://abcd.supabase.co.evil.example',
    'https://example.com',
    'https://abcd.supabase.co/rest/v1',
    'https://abcd.supabase.co?x=1',
    'https://abcd.supabase.co:8443',
    'not a url',
  ]) {
    assert.throws(() => renderConfig({ SUPABASE_URL: url, SUPABASE_PUBLISHABLE_KEY: 'sb_publishable_x' }), ConfigError, url);
  }
});

test('the error never repeats the key value', () => {
  try {
    renderConfig({ SUPABASE_URL: URL_OK, SUPABASE_PUBLISHABLE_KEY: 'sb_secret_DoNotPrintMe' });
    assert.fail('expected an error');
  } catch (e) {
    assert.ok(!e.message.includes('DoNotPrintMe'));
  }
});

function copyOfWeb() {
  const dir = mkdtempSync(join(tmpdir(), 'remindam-web-'));
  const web = fileURLToPath(new URL('..', import.meta.url));
  cpSync(join(web, 'build-config.mjs'), join(dir, 'build-config.mjs'));
  cpSync(join(web, 'public', 'config.js'), join(dir, 'public', 'config.js'), { recursive: true });
  return dir;
}

test('the script writes public/config.js next to itself', () => {
  const dir = copyOfWeb();
  const out = execFileSync(process.execPath, [join(dir, 'build-config.mjs')], {
    env: { PATH: process.env.PATH, SUPABASE_URL: URL_OK, SUPABASE_PUBLISHABLE_KEY: 'sb_publishable_k' },
    encoding: 'utf8',
  });
  assert.ok(!out.includes('sb_publishable_k'));
  assert.deepEqual(evalConfig(readFileSync(join(dir, 'public', 'config.js'), 'utf8')), {
    supabaseUrl: URL_OK,
    publishableKey: 'sb_publishable_k',
  });
});

test('the script fails the build on a bad value and leaves the file alone', () => {
  const dir = copyOfWeb();
  const before = readFileSync(join(dir, 'public', 'config.js'), 'utf8');
  const r = spawnSync(process.execPath, [join(dir, 'build-config.mjs')], {
    env: { PATH: process.env.PATH, SUPABASE_URL: URL_OK, SUPABASE_PUBLISHABLE_KEY: 'sb_secret_zzz' },
    encoding: 'utf8',
  });
  assert.equal(r.status, 1);
  assert.match(r.stderr, /secret key/);
  assert.ok(!r.stderr.includes('zzz'));
  assert.equal(readFileSync(join(dir, 'public', 'config.js'), 'utf8'), before);
});

test('the committed config.js has empty values', () => {
  const text = readFileSync(new URL('../public/config.js', import.meta.url), 'utf8');
  assert.deepEqual(evalConfig(text), { supabaseUrl: '', publishableKey: '' });
});
