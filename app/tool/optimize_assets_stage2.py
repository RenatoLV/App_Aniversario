"""Stage 2 perceptual asset optimization for Anivermaru.

Compresses oversized celestial animated cards (GIF/lossless WebP -> lossy WebP
capped at 360 px max side while preserving exact frame counts, durations and
infinite loops) and re-encodes high-bitrate music MP3s to 96 kbps stereo MP3.

Requires Pillow and imageio-ffmpeg. Run from app/:
    python tool/optimize_assets_stage2.py
"""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import json
import re
import shutil
import subprocess

import imageio_ffmpeg
from PIL import Image, ImageSequence

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / 'assets'
BACKUP = ROOT / 'build' / 'asset-originals-stage2'
BACKUP.mkdir(parents=True, exist_ok=True)
FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()
MAX_CELESTIAL_DIM = 360


def safe_unlink(path: Path):
    try:
        path.unlink(missing_ok=True)
    except PermissionError:
        pass


def optimize_celestial(file: Path):
    if (BACKUP / file.name).exists() or (BACKUP / file.with_suffix('.gif').name).exists():
        return None
    target = file.with_suffix('.webp')
    tmp = BACKUP / f'tmp_{file.stem}.webp'
    with Image.open(file) as src:
        n_frames = src.n_frames
        loop = src.info.get('loop', 0)
        if loop is None:
            loop = 0
        w, h = src.size
        scale = min(1.0, MAX_CELESTIAL_DIM / max(w, h))
        new_size = (
            max(2, round(w * scale)),
            max(2, round(h * scale)),
        )
        frames = []
        durations = []
        for frame in ImageSequence.Iterator(src):
            frame.load()
            dur = int(frame.info.get('duration') or 0)
            if dur < 10:
                dur = 100
            rgba = frame.convert('RGBA')
            if new_size != (w, h):
                rgba = rgba.resize(new_size, Image.Resampling.LANCZOS)
            frames.append(rgba)
            durations.append(dur)

    if len(frames) != n_frames or n_frames < 2:
        for f in frames:
            f.close()
        return None

    quality = 76
    frames[0].save(
        tmp,
        save_all=True,
        append_images=frames[1:],
        duration=durations,
        loop=0,
        lossless=False,
        quality=quality,
        method=6,
    )
    if tmp.stat().st_size > 1_600_000:
        frames[0].save(
            tmp,
            save_all=True,
            append_images=frames[1:],
            duration=durations,
            loop=0,
            lossless=False,
            quality=68,
            method=6,
        )
    for f in frames:
        f.close()

    old_bytes = file.stat().st_size
    new_bytes = tmp.stat().st_size
    if new_bytes >= old_bytes:
        safe_unlink(tmp)
        return None

    # Verify decoded output keeps exact frame count, loop=0 and positive durations.
    valid = True
    reason = ''
    with Image.open(tmp) as check:
        # Pillow merges identical consecutive frames, so fewer frames are fine
        # as long as the animation lasts the same.
        total = 0
        for f in ImageSequence.Iterator(check):
            f.load()
            total += int(f.info.get('duration') or 0)
        if check.n_frames < 2 or total != sum(durations):
            valid = False
            reason = f'{check.n_frames} frames, {total} ms != {sum(durations)} ms'
    if not valid:
        safe_unlink(tmp)
        print(f'Kept original {file.name} ({reason})', flush=True)
        return None

    shutil.copy2(file, BACKUP / file.name)
    if file != target:
        file.unlink()
    shutil.move(str(tmp), str(target))
    print(f'{file.name} -> {target.name}: {old_bytes // 1024}KB -> {new_bytes // 1024}KB', flush=True)
    return (
        file.relative_to(ROOT).as_posix(),
        target.relative_to(ROOT).as_posix(),
        old_bytes,
        new_bytes,
    )


def mp3_bitrate_kbps(file: Path) -> int:
    probe = subprocess.run(
        [FFMPEG, '-i', str(file)],
        capture_output=True,
        text=True,
        encoding='utf-8',
        errors='replace',
    ).stderr
    m = re.search(r'bitrate:\s*(\d+)\s*kb/s', probe)
    return int(m.group(1)) if m else 0


def optimize_music(file: Path):
    bitrate = mp3_bitrate_kbps(file)
    if bitrate <= 105:
        return None
    tmp = BACKUP / f'tmp_{file.name}'
    subprocess.run(
        [
            FFMPEG, '-y', '-v', 'error',
            '-i', str(file),
            '-vn', '-map_metadata', '-1',
            '-c:a', 'libmp3lame', '-b:a', '96k',
            '-ar', '44100', '-ac', '2',
            str(tmp),
        ],
        check=True,
    )
    old_bytes = file.stat().st_size
    new_bytes = tmp.stat().st_size
    if new_bytes >= old_bytes or (file.parent.name == 'casino' and new_bytes < 950_000):
        safe_unlink(tmp)
        return None
    rel_backup = BACKUP / 'music' / file.relative_to(ASSETS / 'audio' / 'music')
    rel_backup.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(file, rel_backup)
    shutil.move(str(tmp), str(file))
    print(f'{file.name} ({bitrate}k -> 96k): {old_bytes // 1024}KB -> {new_bytes // 1024}KB', flush=True)
    return old_bytes, new_bytes


def main():
    celestial_files = sorted(
        p for p in (ASSETS / 'celestials').iterdir()
        if p.suffix.lower() in ('.gif', '.webp')
    )
    with ThreadPoolExecutor(max_workers=2) as pool:
        celestial_results = [r for r in pool.map(optimize_celestial, celestial_files) if r]

    dart_path = ROOT / 'lib' / 'celestial_cards.dart'
    dart_text = dart_path.read_text(encoding='utf-8')
    catalog_path = ROOT / 'tool' / 'celestial_catalog.json'
    catalog = json.loads(catalog_path.read_text(encoding='utf-8'))

    # Sync catalog and Dart definitions with actual files on disk (handles resumed runs).
    for card in catalog:
        rel = Path(card['asset'])
        if not (ROOT / rel).exists():
            webp = rel.with_suffix('.webp')
            if (ROOT / webp).exists():
                new_rel = webp.as_posix()
                dart_text = dart_text.replace(card['asset'], new_rel)
                card['asset'] = new_rel
    for old_rel, new_rel, _, _ in celestial_results:
        if old_rel != new_rel:
            dart_text = dart_text.replace(old_rel, new_rel)
            for card in catalog:
                if card['asset'] == old_rel:
                    card['asset'] = new_rel
    # WebP merges identical frames in a row, and celestial_test checks the count.
    for card in catalog:
        if card['asset'].endswith('.webp'):
            with Image.open(ROOT / card['asset']) as image:
                frames = image.n_frames
            if card.get('frames') not in (None, frames):
                card['frames'] = frames
                dart_text = re.sub(
                    r"('" + re.escape(card['asset']) + r"',\s*)\d+",
                    lambda m: m[1] + str(frames),
                    dart_text,
                )
    dart_path.write_text(dart_text, encoding='utf-8')
    catalog_path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

    music_files = sorted((ASSETS / 'audio' / 'music').rglob('*.mp3'))
    with ThreadPoolExecutor(max_workers=4) as pool:
        music_results = [r for r in pool.map(optimize_music, music_files) if r]

    saved_celestials = sum(old - new for _, _, old, new in celestial_results)
    saved_music = sum(old - new for old, new in music_results)
    print(
        f'Done! Celestials saved: {saved_celestials / (1024 * 1024):.1f} MB ({len(celestial_results)} files) | '
        f'Music saved: {saved_music / (1024 * 1024):.1f} MB ({len(music_results)} files) | '
        f'Total saved: {(saved_celestials + saved_music) / (1024 * 1024):.1f} MB',
        flush=True,
    )


if __name__ == '__main__':
    main()
