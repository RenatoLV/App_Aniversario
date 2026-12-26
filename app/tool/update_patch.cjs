// Parche entre dos APK: reutiliza del APK instalado todo lo que no cambió.
//
// Formato (gzip): "AVMPATCH1", tamaño final (int64) y operaciones:
//   1 COPIAR desde (int64) largo (int64) · 2 DATOS largo (int32) bytes · 0 FIN
// Lo aplica UpdatePatch.kt. El resultado es idéntico al APK nuevo, firma incluida.
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');
const crypto = require('node:crypto');

const MAGIC = Buffer.from('AVMPATCH1');
const MIN_COPY = 64;
const MAX_DATA = 1 << 20;

/** Datos de cada archivo del ZIP: dónde empiezan, cuánto miden y su CRC. */
function entries(apk) {
  let end = apk.length - 22;
  // La firma también podría aparecer por azar: el comentario debe llegar justo al final.
  while (end >= 0 && !(apk.readUInt32LE(end) === 0x06054b50 && end + 22 + apk.readUInt16LE(end + 20) === apk.length)) end--;
  if (end < 0) throw Error('ZIP inválido');
  const count = apk.readUInt16LE(end + 10);
  let at = apk.readUInt32LE(end + 16);
  const found = [];
  for (let i = 0; i < count; i++) {
    if (apk.readUInt32LE(at) !== 0x02014b50) throw Error('Directorio ZIP inválido');
    const crc = apk.readUInt32LE(at + 16), size = apk.readUInt32LE(at + 20);
    const header = apk.readUInt32LE(at + 42);
    const start = header + 30 + apk.readUInt16LE(header + 26) + apk.readUInt16LE(header + 28);
    found.push({start, size, key: `${crc}:${size}`});
    at += 46 + apk.readUInt16LE(at + 28) + apk.readUInt16LE(at + 30) + apk.readUInt16LE(at + 32);
  }
  return found.sort((a, b) => a.start - b.start);
}

function createPatch(oldApk, newApk) {
  const known = new Map(entries(oldApk).map((e) => [e.key, e]));
  const parts = [MAGIC, int64(newApk.length)];
  const data = (from, to) => {
    for (let i = from; i < to; i += MAX_DATA) {
      const chunk = newApk.subarray(i, Math.min(to, i + MAX_DATA));
      const head = Buffer.alloc(5);
      head[0] = 2;
      head.writeInt32BE(chunk.length, 1);
      parts.push(head, chunk);
    }
  };
  let done = 0;
  for (const entry of entries(newApk)) {
    const old = known.get(entry.key);
    if (!old || entry.size < MIN_COPY || entry.start < done) continue;
    const same = oldApk.subarray(old.start, old.start + old.size)
      .equals(newApk.subarray(entry.start, entry.start + entry.size));
    if (!same) continue;
    data(done, entry.start);
    parts.push(Buffer.from([1]), int64(old.start), int64(entry.size));
    done = entry.start + entry.size;
  }
  data(done, newApk.length);
  parts.push(Buffer.from([0]));
  return zlib.gzipSync(Buffer.concat(parts), {level: 9});
}

function applyPatch(oldApk, patch) {
  const raw = zlib.gunzipSync(patch);
  if (!raw.subarray(0, 9).equals(MAGIC)) throw Error('Parche inválido');
  const out = [];
  let at = 17;
  for (;;) {
    const op = raw[at++];
    if (op === 0) break;
    if (op === 1) {
      const start = Number(raw.readBigInt64BE(at)), size = Number(raw.readBigInt64BE(at + 8));
      out.push(oldApk.subarray(start, start + size));
      at += 16;
    } else if (op === 2) {
      const size = raw.readInt32BE(at);
      out.push(raw.subarray(at + 4, at + 4 + size));
      at += 4 + size;
    } else throw Error('Parche inválido');
  }
  return Buffer.concat(out);
}

function int64(value) {
  const buffer = Buffer.alloc(8);
  buffer.writeBigInt64BE(BigInt(value));
  return buffer;
}

const sha256 = (buffer) => crypto.createHash('sha256').update(buffer).digest('hex');

/**
 * Agrega a la publicación un parche por cada versión anterior encontrada.
 * [previousDir] contiene una carpeta por versión, con su APK y su update.json.
 */
function addPatches(releaseDir, previousDir) {
  const metaPath = path.join(releaseDir, 'update.json');
  const meta = JSON.parse(fs.readFileSync(metaPath, 'utf8'));
  const newApk = fs.readFileSync(path.join(releaseDir, meta.apk));
  meta.size = newApk.length;
  meta.patches = [];
  for (const name of fs.existsSync(previousDir) ? fs.readdirSync(previousDir) : []) {
    try {
      const dir = path.join(previousDir, name);
      const old = JSON.parse(fs.readFileSync(path.join(dir, 'update.json'), 'utf8'));
      if (old.versionCode >= meta.versionCode) continue;
      const oldApk = fs.readFileSync(path.join(dir, old.apk));
      if (sha256(oldApk) !== old.sha256) throw Error('el APK anterior no coincide con su SHA-256');
      const patch = createPatch(oldApk, newApk);
      if (sha256(applyPatch(oldApk, patch)) !== meta.sha256) throw Error('el parche no reconstruye el APK');
      if (patch.length > newApk.length / 2) continue;
      const file = `Anivermaru-${old.versionCode}-a-${meta.versionCode}.patch`;
      fs.writeFileSync(path.join(releaseDir, file), patch);
      meta.patches.push({from: old.versionCode, file, size: patch.length});
      console.log(`${file}: ${(patch.length / 1e6).toFixed(1)} MB`);
    } catch (error) {
      // Sin parche la app ofrece la descarga completa; no se detiene la publicación.
      console.warn(`Sin parche desde ${name}: ${error.message}`);
    }
  }
  fs.writeFileSync(metaPath, JSON.stringify(meta, null, 2));
  return meta;
}

module.exports = {createPatch, applyPatch, addPatches};
if (require.main === module) addPatches(process.argv[2], process.argv[3]);
