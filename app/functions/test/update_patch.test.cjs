const test = require('node:test');
const assert = require('node:assert');
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const {createPatch, applyPatch, addPatches} = require('../../tool/update_patch.cjs');

const sha = (b) => crypto.createHash('sha256').update(b).digest('hex');

function zip(files, tail = '') {
  const locals = [], central = [];
  let at = 0;
  for (const [name, body] of files) {
    const title = Buffer.from(name), local = Buffer.alloc(30), dir = Buffer.alloc(46);
    const crc = require('node:zlib').crc32(body);
    local.writeUInt32LE(0x04034b50, 0);
    dir.writeUInt32LE(0x02014b50, 0);
    for (const [b, o] of [[local, 14], [dir, 16]]) {
      b.writeUInt32LE(crc, o); b.writeUInt32LE(body.length, o + 4); b.writeUInt32LE(body.length, o + 8);
      b.writeUInt16LE(title.length, o + 12);
    }
    dir.writeUInt32LE(at, 42);
    locals.push(local, title, body);
    central.push(dir, title);
    at += 30 + title.length + body.length;
  }
  // Bloque de firma simulado, entre los archivos y el directorio.
  const sign = Buffer.from(tail), list = Buffer.concat(central), end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(files.length, 10);
  end.writeUInt32LE(at + sign.length, 16);
  return Buffer.concat([...locals, sign, list, end]);
}

const big = crypto.randomBytes(400000), music = crypto.randomBytes(90000);
const before = zip([['golf', big], ['code', crypto.randomBytes(3000)], ['music', music]], 'firma-1');
const after = zip([['extra', crypto.randomBytes(500)], ['music', music], ['code', crypto.randomBytes(3500)], ['golf', big]], 'firma-2');

test('el parche reconstruye el APK exacto y omite lo que no cambió', () => {
  const patch = createPatch(before, after);
  assert.ok(applyPatch(before, patch).equals(after));
  assert.ok(patch.length < 6000, `pesa ${patch.length}`);
});

test('publica un parche por versión y descarta la que está dañada', () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'parche-'));
  const save = (dir, code, apk, hash = sha(apk)) => {
    fs.mkdirSync(dir, {recursive: true});
    fs.writeFileSync(path.join(dir, 'app.apk'), apk);
    fs.writeFileSync(path.join(dir, 'update.json'), JSON.stringify({versionCode: code, apk: 'app.apk', sha256: hash}));
  };
  try {
    save(path.join(root, 'new'), 3, after);
    save(path.join(root, 'old', 'v1'), 1, before);
    save(path.join(root, 'old', 'v2'), 2, before, 'f'.repeat(64));
    const meta = addPatches(path.join(root, 'new'), path.join(root, 'old'));
    assert.deepEqual(meta.patches.map((p) => p.from), [1]);
    assert.equal(meta.size, after.length);
    const patch = fs.readFileSync(path.join(root, 'new', meta.patches[0].file));
    assert.equal(sha(applyPatch(before, patch)), meta.sha256);
  } finally {
    fs.rmSync(root, {recursive: true});
  }
});
