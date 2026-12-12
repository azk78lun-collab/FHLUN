const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const source = fs.readFileSync(path.join(__dirname, '..', 'lun_cdn_optimizer.py'), 'utf8');
function extract(name) {
  const pattern = new RegExp(`(?:async )?function ${name}\\(`);
  const start = source.search(pattern);
  assert(start >= 0, `missing ${name}`);
  const rest = source.slice(start);
  const next = rest.slice(1).search(/\n(?:async )?function /);
  return next < 0 ? rest : rest.slice(0, next + 1);
}
function context() {
  const ctx = vm.createContext({
    AbortController, DOMException, setTimeout, clearTimeout,
    performance: { now: () => Date.now() },
    state: { controllers: new Set(), cancelled: false, helper: 'test' },
    candidatePort: () => 8443, probeUrl: () => 'https://fixture.test/',
    helperLatency: async () => { throw Error('blocked'); }, directLatency: async () => 10,
  });
  vm.runInContext(['abortable', 'pool', 'clientLatency', 'clientSpeed'].map(extract).join('\n'), ctx);
  return ctx;
}
function stalled(ctx) {
  let finish;
  ctx.fetch = async () => ({ ok: true, body: { getReader: () => ({
    read: () => new Promise(resolve => { finish = resolve; }),
    cancel: async () => finish?.({ done: true }),
  }) } });
}
async function main() {
  const params = { port: 0, latencyMax: 150, speedMin: 80, top: 5 };
  const selection = vm.createContext({ settings: () => params, state: {
    cfg: { test_port: 2053, https_ports: [443, 8443] }, clientPorts: new Map(),
  } });
  vm.runInContext(['candidatePort', 'automaticSelection'].map(extract).join('\n'), selection);
  vm.runInContext('Math.random = () => .99', selection);
  const candidate = {ip: 'fixture', port: 0};
  assert.equal(selection.candidatePort(candidate), 8443);
  vm.runInContext('Math.random = () => 0', selection);
  assert.equal(selection.candidatePort(candidate), 8443);
  selection.state.clientPorts.clear();
  assert.equal(selection.candidatePort(candidate), 443);
  params.port = -1;
  assert.equal(selection.candidatePort(candidate), 2053);
  assert.equal(selection.candidatePort({...candidate, port: 2087}), 2087);
  const slow = {ip: 'slow', latency_ms: 20, speed_mbps: 1};
  const fallback = {ip: 'http', latency_ms: 10, speed_mbps: 0, direct_only: true};
  assert.equal(selection.automaticSelection([fallback, slow], params).length, 0);
  assert.equal(selection.automaticSelection([fallback, {...slow, speed_mbps: 100}], params).length, 1);
  let ctx = context(); stalled(ctx);
  const started = Date.now();
  await assert.rejects(ctx.clientSpeed({ helper: 'test' }, { downloadBytes: 1024, speedTimeout: .03 }), /超时|取消/);
  assert(Date.now() - started < 400);
  assert.equal(ctx.state.controllers.size, 0);

  ctx = context(); stalled(ctx);
  const pending = assert.rejects(ctx.clientSpeed({ helper: 'test' }, { downloadBytes: 1024, speedTimeout: 1 }), /超时|取消/);
  await new Promise(resolve => setTimeout(resolve, 10));
  assert.equal(ctx.state.controllers.size, 1, 'controller must survive response headers');
  ctx.state.controllers.forEach(controller => controller.abort());
  await pending;
  assert.equal(ctx.state.controllers.size, 0);

  ctx = context(); let cancelled = 0, tick = -100;
  ctx.performance.now = () => tick += 100;
  ctx.fetch = async () => ({ ok: true, body: { getReader: () => ({
    read: async () => ({ done: false, value: new Uint8Array(8192) }),
    cancel: async () => { cancelled++; },
  }) } });
  const speed = await ctx.clientSpeed({ helper: 'test' }, { downloadBytes: 1024, speedTimeout: 1 });
  assert(Math.abs(speed.speed_mbps - .08192) < .00001, 'only requested bytes may count');
  assert.equal(cancelled, 1);

  ctx = context(); ctx.state.helper = null;
  const http = await ctx.clientLatency({ ip: '1.1.1.1' }, { timeoutMs: 100 });
  assert.equal(http.port, 80); assert.equal(http.requested_port, 8443);
  assert.equal(http.probe_protocol, 'http'); assert(http.direct_only);
  assert.match(http.status, /HTTPS 8443 未验证/);
  ctx = context(); let tries = 0;
  ctx.helperLatency = async () => { if (tries++) throw Error('blocked'); return { elapsed: 50, meta: {}, helper: 'test' }; };
  const mixed = await ctx.clientLatency({ ip: '1.1.1.1' }, { timeoutMs: 100 });
  assert.equal(mixed.latency_ms, 50, 'HTTP fallback must not lower measured TLS latency');
  assert.equal(mixed.port, 8443); assert.equal(mixed.probe_protocol, 'https');

  ctx = context(); let active = 0, maximum = 0;
  await ctx.pool(Array.from({ length: 32 }), 16, async () => {
    maximum = Math.max(maximum, ++active);
    await new Promise(resolve => setTimeout(resolve, 10)); active--;
  });
  assert.equal(maximum, 16);

  for (const [outcome, text] of [['success', '应用成功'], ['failure', '应用失败']]) {
    const box = { style: {}, scrollIntoView() {} }, button = {};
    ctx = vm.createContext({
      AbortSignal, setTimeout: (fn) => queueMicrotask(fn),
      state: { controllers: new Set(), preview: { digest: 'fixture' }, selected: ['8.8.8.8'], retained: [] },
      $: (selector) => selector === '#applyResult' ? box : button, $$: () => [button],
      setGlobal() {}, post: async () => ({ state: 'applying' }),
      api: async () => { assert.match(box.textContent, /正在保存/); return { state: outcome }; },
    });
    vm.runInContext(['showApplyState', 'watchApply', 'apply'].map(extract).join('\n'), ctx);
    await ctx.apply();
    assert.match(box.textContent, new RegExp(text));
    assert.match(box.textContent, /页面?即将失效|本页即将失效/);
    assert.equal(button.disabled, true);
  }
  console.log('Browser deadline, cancellation, concurrency and apply-result scenarios passed');
}
main().catch(error => { console.error(error); process.exitCode = 1; });
