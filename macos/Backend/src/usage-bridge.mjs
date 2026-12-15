// Child of the native usage window. Only structured counters, titles and
// preferences cross this pipe. Never evaluate input or accept script paths.
import { createInterface } from 'node:readline';
import { Worker } from 'node:worker_threads';
import path from 'node:path';
import { resolveCodexHome } from '../runtime/codex-home.mjs';
const dataDir = process.argv[2];
if (!path.isAbsolute(dataDir)) throw Error('Expected data directory');
process.umask(0o077);
const worker = new Worker(new URL('./usage-worker.mjs', import.meta.url),
  { workerData: { dataDir, codexHome: resolveCodexHome() } });
const reader = createInterface({input: process.stdin, crlfDelay: Infinity});
let stopped = false;
function stop() {
  if (stopped) return;
  stopped = true;
  worker.postMessage({op:'stop'});
  setTimeout(() => worker.terminate(), 2000).unref();
}
worker.on('message', value => {
  if (!stopped) process.stdout.write(JSON.stringify(value) + '\n');
});
worker.on('error', () => { process.exitCode = 1; });
worker.on('exit', () => { reader.close(); process.stdin.destroy(); });
reader.on('line', line => {
  if (stopped || line.length > 256 * 1024) return;
  try {
    const {op, requestId, value} = JSON.parse(line);
    if (['select','refresh','save'].includes(op) && Number.isSafeInteger(requestId))
      worker.postMessage({op, requestId, value});
  } catch {}
});
reader.on('close', stop);
process.on('SIGTERM', stop);
process.stdout.on('error', () => { reader.close(); process.stdin.destroy(); stop(); });
