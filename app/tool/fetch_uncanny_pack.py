"""Fetch the exact original-game export pinned by the repository manifest.

Only for checking or republishing it: neither the APK nor its build needs it.
"""
import hashlib
import json
from pathlib import Path
import shutil
import urllib.request

app = Path(__file__).resolve().parents[1]
spec = json.loads((app / 'tool/uncanny_pack.json').read_text(encoding='utf-8'))
target = app.parent / '.tools/uncanny-pack' / spec['file']

def verified(path):
    if not path.is_file() or path.stat().st_size != spec['bytes']:
        return False
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest() == spec['sha256']

if not verified(target):
    target.parent.mkdir(parents=True, exist_ok=True)
    pending = target.with_suffix('.download')
    try:
        with urllib.request.urlopen(spec['url'], timeout=60) as source, pending.open('wb') as out:
            shutil.copyfileobj(source, out, 1 << 20)
    except BaseException:
        pending.unlink(missing_ok=True)
        raise
    if not verified(pending):
        pending.unlink()
        raise RuntimeError('Original Godot package checksum mismatch; refusing to keep it')
    pending.replace(target)
print(f'Original Uncanny Cat Golf package verified: {spec["sha256"]}')
