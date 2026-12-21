// Keep the previous car until the requested model is completely ready.
export function createPicker(load, apply, notify) {
  let generation = 0, current = 'lite', pending;
  return async function choose(id) {
    const ticket = ++generation;
    pending?.abort();
    pending = new AbortController();
    notify(current, id, 'loading');
    let next;
    try {
      if (id !== current && id !== 'lite') next = await load(id, pending.signal);
      if (ticket !== generation) return next?.dispose();
      if (id !== current) apply(next);
      current = id;
      notify(current, id, 'ready');
    } catch (error) {
      if (ticket !== generation) return;
      next?.dispose();
      notify(current, id, 'error', error);
    }
  };
}

export async function readCar(id, signal, production, fetchFile = fetch, progress = () => {}, idleMs = 30000) {
  // Share a network deadline across workers, renewed when a part arrives.
  const group = new AbortController();
  const cancel = () => group.abort();
  if (signal?.aborted) throw new DOMException('Cancelled','AbortError');
  signal?.addEventListener('abort', cancel, {once:true});
  let timer;
  function renew() {
    clearTimeout(timer);
    timer = setTimeout(() => group.abort(new DOMException('Download stalled','TimeoutError')),idleMs);
  }
  try {
    renew();
    return await download(id, group.signal, production, fetchFile, (done,total) => {
      renew();
      progress(done,total);
    });
  } finally {
    clearTimeout(timer);
    signal?.removeEventListener('abort', cancel);
    cancel();
  }
}

async function download(id, signal, production, fetchFile, progress) {
  async function read(path) {
    const response = await fetchFile(path, {signal});
    if (!response.ok) throw Error('Model HTTP ' + response.status);
    return response.arrayBuffer();
  }
  if (id === 'concept') return read('https://raw.githubusercontent.com/filan214/F1---2026-Car-Details/71fafa72b34bfbed07a01d8bc93b969246e7b4e2/dist/models/qvist-2026-assemblies.glb');
  if (id !== 'w11') throw Error('Unknown vehicle');
  if (production) return read('./cars/w11.glb');
  const data = new Uint8Array(16356436);
  // Limit concurrent buffers on phones and preserve byte offsets on out-of-order completion.
  let cursor = 0, received = 0;
  async function worker() {
   while (!signal.aborted && cursor < 17) {
    const i = cursor++;
    const chunk = await read('./cars/w11-' + String(i).padStart(2,'0'));
    if (signal.aborted) throw signal.reason;
    if (chunk.byteLength !== Math.min(1000000, data.length-i*1000000)) throw Error('Incomplete GLB');
    data.set(new Uint8Array(chunk),i*1000000);
    received += chunk.byteLength;
    progress(received,data.length);
   }
  }
  await Promise.all([worker(),worker(),worker()]);
  return data.buffer;
}
