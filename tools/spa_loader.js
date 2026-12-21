// Assemble the original file in order, with at most three requests in flight.
async function mountSpa(engine, report) {
    const bytes = 161370096;
    const expected = 'e34248638810b3bd64b794075384e3e07a6d92969f71430524472dd63cd5c0b1';
    const manifest = await (await fetch('spa/manifest.json')).json();
    if (manifest.size !== bytes || manifest.sha256 !== expected || manifest.parts.length !== 27)
        throw new Error('Unexpected Spa 2022 manifest');
    const glb = new Uint8Array(bytes);
    let next = 0, done = 0;
    async function worker() {
        while (next < 27) {
            const i = next++;
            const name = 'part-' + String(i).padStart(3, '0') + '.bin';
            const offset = i * 6000000;
            for (let attempt = 1; attempt <= 3; attempt++) {
                try {
                    const response = await fetch('spa/' + name, {
                        cache: attempt === 1 ? 'default' : 'reload',
                        signal: AbortSignal.timeout(90000)
                    });
                    if (!response.ok) throw new Error(name + ' HTTP ' + response.status);
                    const part = new Uint8Array(await response.arrayBuffer());
                    if (part.length !== Math.min(6000000, bytes-offset)) throw new Error(name + ' size');
                    glb.set(part, offset);
                    done += part.length;
                    report(done, bytes);
                    break;
                } catch (error) {
                    if (attempt === 3) throw error;
                }
            }
        }
    }
    await Promise.all([worker(),worker(),worker()]);
    const sha = new Uint8Array(await crypto.subtle.digest('SHA-256', glb));
    if (Array.from(sha, b => b.toString(16).padStart(2,'0')).join('') !== expected)
        throw new Error('Spa 2022 checksum failed');
    await engine.preloadFile(glb, '/tmp/spa_2022.glb');
}
