// Cloudflare Pages build step. Writes public/config.js from the Pages
// environment variables SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY, so the
// statement page gets its settings without a commit.
//
// Both values are public. The script refuses anything that looks like a
// secret or service-role key, and refuses a URL the page's
// Content-Security-Policy (connect-src https://*.supabase.co) would block.
// With neither variable set it leaves the committed config.js alone, and the
// page says statements are not connected.
import { writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

export class ConfigError extends Error {}

const HOST = /^[a-z0-9-]+\.supabase\.co$/;

export function checkUrl(value) {
  let url;
  try {
    url = new URL(value);
  } catch {
    throw new ConfigError('SUPABASE_URL is not a URL.');
  }
  if (url.protocol !== 'https:') throw new ConfigError('SUPABASE_URL must start with https://.');
  if (!HOST.test(url.hostname)) {
    throw new ConfigError('SUPABASE_URL must be https://<project>.supabase.co, the only host the statement page may call.');
  }
  if (url.port || url.username || url.password || url.search || url.hash || (url.pathname !== '/' && url.pathname !== '')) {
    throw new ConfigError('SUPABASE_URL must be the project URL only, with no path or query.');
  }
  return `https://${url.hostname}`;
}

function jwtRole(key) {
  const parts = key.split('.');
  if (parts.length !== 3) return null;
  try {
    return JSON.parse(Buffer.from(parts[1], 'base64url').toString('utf8')).role ?? null;
  } catch {
    return null;
  }
}

export function checkKey(value) {
  if (!/^[A-Za-z0-9._-]+$/.test(value)) {
    throw new ConfigError('SUPABASE_PUBLISHABLE_KEY has characters a key never has, such as spaces or quotes.');
  }
  if (value.startsWith('sb_secret_')) {
    throw new ConfigError('SUPABASE_PUBLISHABLE_KEY is a secret key. Use the publishable key and rotate the secret key.');
  }
  if (value.startsWith('sb_publishable_')) return value;
  const role = jwtRole(value);
  if (role === 'anon') return value;
  if (role !== null) {
    throw new ConfigError(`SUPABASE_PUBLISHABLE_KEY has role "${role}". Only the publishable (anon) key belongs here; rotate the key you set.`);
  }
  throw new ConfigError('SUPABASE_PUBLISHABLE_KEY is neither an sb_publishable_ key nor a legacy anon key.');
}

/** Returns the config.js text, or null to keep the committed file. */
export function renderConfig(env) {
  const url = (env.SUPABASE_URL ?? '').trim();
  const key = (env.SUPABASE_PUBLISHABLE_KEY ?? '').trim();
  if (!url && !key) return null;
  if (!url || !key) {
    throw new ConfigError('Set both SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY, or neither.');
  }
  const config = { supabaseUrl: checkUrl(url), publishableKey: checkKey(key) };
  return [
    '// Written by web/build-config.mjs during the Cloudflare Pages build.',
    '// Public values only: the Supabase project URL and its publishable key.',
    `window.REMINDAM_CONFIG = ${JSON.stringify(config, null, 2)};`,
    '',
  ].join('\n');
}

function main() {
  const target = fileURLToPath(new URL('./public/config.js', import.meta.url));
  let text;
  try {
    text = renderConfig(process.env);
  } catch (e) {
    if (!(e instanceof ConfigError)) throw e;
    console.error(`config.js not written: ${e.message}`);
    process.exit(1);
  }
  if (text === null) {
    console.log('SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY are not set; keeping the committed config.js (statements not connected).');
    return;
  }
  writeFileSync(target, text);
  console.log('config.js written with the Supabase project URL and publishable key.');
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) main();
