import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import worker from '../worker.js';

const file = readFileSync(new URL('../UmutEvranTools.ps1', import.meta.url));
globalThis.fetch = async () => new Response(file);
const result = await worker.fetch();
assert.equal(result.status, 200);
assert.deepEqual(Buffer.from(await result.arrayBuffer()), file);
file[10] ^= 1;
assert.equal((await worker.fetch()).status, 502);
globalThis.fetch = async () => new Response('', {status: 404});
assert.equal((await worker.fetch()).status, 502);
globalThis.fetch = async () => { throw new Error('offline'); };
assert.equal((await worker.fetch()).status, 504);
console.log('[OK] Worker integrity and upstream failures');
