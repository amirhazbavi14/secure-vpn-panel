// Secure VPN Panel - WebAssembly loader + agent health check.
//
// Loads status.wasm (compiled from the hand-written status.wat),
// uses its cidrHosts() export, and fetches the agent API with plain
// fetch (WebAssembly has no networking of its own).
'use strict';

const calcResult = document.getElementById('calc-result');
const output = document.getElementById('output');
let cidrHosts = null;   // Wasm export, once loaded
let usingFallback = false;

// Equivalent JavaScript fallback, used ONLY if the .wasm cannot load.
// It is labelled as a fallback in the UI - it is not WebAssembly.
function cidrHostsJs(prefix) {
  if (!Number.isInteger(prefix) || prefix < 0 || prefix > 32) return -1;
  if (prefix === 32) return 1;
  if (prefix === 31) return 2;
  return 2 ** (32 - prefix) - 2;
}

async function loadWasm() {
  try {
    // Preferred: streaming compile (needs the server to send
    // Content-Type: application/wasm).
    const { instance } = await WebAssembly.instantiateStreaming(fetch('status.wasm'));
    return instance.exports.cidrHosts;
  } catch (streamErr) {
    // Fall back to buffered compile (works with any MIME type).
    const res = await fetch('status.wasm');
    if (!res.ok) throw new Error('status.wasm HTTP ' + res.status);
    const { instance } = await WebAssembly.instantiate(await res.arrayBuffer());
    return instance.exports.cidrHosts;
  }
}

loadWasm()
  .then((fn) => {
    cidrHosts = fn;
    calcResult.textContent = 'WebAssembly module loaded. Pick a prefix and count.';
  })
  .catch((err) => {
    usingFallback = true;
    calcResult.textContent =
      'Could not load status.wasm (' + err.message + '). ' +
      'Build it with: wat2wasm status.wat -o status.wasm ' +
      '(and serve this folder over HTTP, not file://). ' +
      'Until then the JavaScript fallback will be used.';
  });

document.getElementById('calc').addEventListener('click', () => {
  const prefix = Number(document.getElementById('prefix').value);
  if (cidrHosts) {
    // i64 results come back as BigInt.
    const hosts = cidrHosts(prefix);
    calcResult.textContent = hosts < 0n
      ? 'Invalid prefix: use 0-32.'
      : '/' + prefix + ' has ' + hosts.toString() + ' usable host addresses (WebAssembly).';
  } else if (usingFallback) {
    const hosts = cidrHostsJs(prefix);
    calcResult.textContent = hosts < 0
      ? 'Invalid prefix: use 0-32.'
      : '/' + prefix + ' has ' + hosts + ' usable host addresses (JavaScript fallback, not Wasm).';
  } else {
    calcResult.textContent = 'Module still loading...';
  }
});

document.getElementById('check').addEventListener('click', async () => {
  const base = document.getElementById('base').value.trim().replace(/\/+$/, '');
  const token = document.getElementById('token').value;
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
  output.textContent = lines.join('\n');
});
