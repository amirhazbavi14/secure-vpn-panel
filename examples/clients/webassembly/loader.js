// Secure VPN Panel - WebAssembly loader + demo wiring.
//
// Loads status.wasm (built from status.wat, or the equivalent
// svp_wasm.c - see build.sh) and exposes:
//   cidrInfo(ipText, prefix)     -> {hosts, network, broadcast, contains}
//   encodeSubscription(links)    -> plain /sub/<token> body (base64)
// If the .wasm cannot load (file:// restrictions, old browser), the
// same helpers run in plain JavaScript and the page says so - the
// fallback is labelled, never silently passed off as Wasm.
'use strict';

const INPUT_PTR = 1024;
const OUTPUT_PTR = 8192;
let wasm = null; // exports, once loaded
let usingFallback = false;

async function loadWasm() {
  try {
    const response = await fetch('status.wasm');
    if (!response.ok) throw new Error('HTTP ' + response.status);
    const bytes = await response.arrayBuffer();
    const { instance } = await WebAssembly.instantiate(bytes, {});
    wasm = instance.exports;
    return true;
  } catch (err) {
    usingFallback = true;
    return false;
  }
}

// ---- JavaScript fallbacks (same semantics as the Wasm exports) ----
function cidrHostsJs(prefix) {
  if (!Number.isInteger(prefix) || prefix < 0 || prefix > 32) return -1;
  if (prefix === 32) return 1;
  if (prefix === 31) return 2;
  return 2 ** (32 - prefix) - 2;
}
function parseIpv4Js(text) {
  const parts = text.trim().split('.');
  if (parts.length !== 4) return -1;
  let value = 0;
  for (const part of parts) {
    if (!/^\d+$/.test(part)) return -1;
    const octet = Number(part);
    if (octet > 255) return -1;
    value = value * 256 + octet;
  }
  return value;
}
function formatIpv4(value) {
  return [24, 16, 8, 0].map((shift) => Math.floor(value / 2 ** shift) % 256)
    .join('.');
}
function maskJs(prefix) {
  return prefix === 0 ? 0 : (0xffffffff << (32 - prefix)) >>> 0;
}

// ---- Public helpers ----
function cidrInfo(ipText, prefix) {
  let ip;
  let hosts;
  let network;
  let broadcast;
  if (wasm) {
    const bytes = new TextEncoder().encode(ipText.trim());
    const mem = new Uint8Array(wasm.memory.buffer);
    mem.set(bytes, INPUT_PTR);
    ip = Number(wasm.parseIpv4(INPUT_PTR, bytes.length));
    hosts = Number(wasm.cidrHosts(prefix));
    network = wasm.cidrNetwork(ip, prefix) >>> 0;
    broadcast = wasm.cidrBroadcast(ip, prefix) >>> 0;
  } else {
    ip = parseIpv4Js(ipText);
    hosts = cidrHostsJs(prefix);
    network = (ip & maskJs(prefix)) >>> 0;
    broadcast = (network | (~maskJs(prefix) >>> 0)) >>> 0;
  }
  if (ip < 0) return { error: 'Invalid IPv4 address: ' + ipText };
  if (hosts < 0) return { error: 'Invalid prefix: use 0-32.' };
  return {
    hosts,
    network: formatIpv4(network),
    broadcast: formatIpv4(broadcast),
    engine: wasm ? 'WebAssembly' : 'JavaScript fallback (not Wasm)',
  };
}

function encodeSubscription(links) {
  const text = links.map((l) => l.trim()).filter(Boolean).join('\n') + '\n';
  if (!wasm) {
    // btoa handles Latin-1 only; encode UTF-8 bytes first.
    const bytes = new TextEncoder().encode(text);
    let binary = '';
    for (const b of bytes) binary += String.fromCharCode(b);
    return { body: btoa(binary), engine: 'JavaScript fallback (not Wasm)' };
  }
  const bytes = new TextEncoder().encode(text);
  if (INPUT_PTR + bytes.length > OUTPUT_PTR) {
    return { error: 'Links too long for the demo memory layout.' };
  }
  const mem = new Uint8Array(wasm.memory.buffer);
  mem.set(bytes, INPUT_PTR);
  const outLen = wasm.base64Encode(INPUT_PTR, bytes.length, OUTPUT_PTR);
  const out = new Uint8Array(wasm.memory.buffer, OUTPUT_PTR, outLen);
  return {
    body: new TextDecoder().decode(out),
    engine: 'WebAssembly',
  };
}

// ---- Demo page wiring (ids from index.html) ----
const $ = (id) => document.getElementById(id);

loadWasm().then((ok) => {
  $('engine').textContent = ok
    ? 'WebAssembly module loaded (version ' + wasm.version() + ').'
    : 'Could not load status.wasm; using the labelled JavaScript fallback.';
});

$('calc').addEventListener('click', () => {
  const info = cidrInfo($('ip').value, Number($('prefix').value));
  $('calc-result').textContent = info.error
    ? info.error
    : '/' + $('prefix').value + ' has ' + info.hosts +
      ' usable host addresses; network ' + info.network +
      ', broadcast ' + info.broadcast + ' (' + info.engine + ').';
});

$('encode').addEventListener('click', () => {
  const links = $('links').value.split('\n');
  const result = encodeSubscription(links);
  $('encode-result').textContent = result.error
    ? result.error
    : result.body + '\n(' + result.engine + ')';
});

$('check').addEventListener('click', async () => {
  const base = $('base').value.trim().replace(/\/+$/, '');
  const token = $('token').value;
  const lines = [];
  try {
    const health = await fetch(base + '/api/health');
    lines.push('health HTTP ' + health.status + ': ' + (await health.text()));
    if (token) {
      const status = await fetch(base + '/api/status', {
        headers: { Authorization: 'Bearer ' + token },
      });
      lines.push('status HTTP ' + status.status + ': ' + (await status.text()));
    }
  } catch (err) {
    lines.push('Request failed: ' + err.message +
      ' (agent unreachable, or CORS - see the html-css example README).');
  }
  $('output').textContent = lines.join('\n');
});
