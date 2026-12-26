"""Cut static weights out of the variable Nunito and Fredoka files.

Flutter 3.35 does not move the `wght` axis from FontWeight, so a variable file
always draws its thinnest master. Static files follow FontWeight everywhere.
Only the standard library is needed:

    python tool/instance_fonts.py <variable.ttf> <output-prefix> 400 600 700 800
"""

import math
import struct
import sys


def u16(d, o):
    return struct.unpack_from(">H", d, o)[0]


def i16(d, o):
    return struct.unpack_from(">h", d, o)[0]


def u32(d, o):
    return struct.unpack_from(">L", d, o)[0]


def tables(data):
    out = {}
    for i in range(u16(data, 4)):
        tag, _, offset, length = struct.unpack_from(">4sLLL", data, 12 + 16 * i)
        out[tag.decode()] = data[offset : offset + length]
    return out


def normalized(font, weight):
    """Every axis at its default except wght, through avar when present."""
    fvar = font["fvar"]
    start, count, size = u16(fvar, 4), u16(fvar, 8), u16(fvar, 10)
    coords = []
    for i in range(count):
        tag, low, base, high = struct.unpack_from(">4slll", fvar, start + i * size)
        value = 0.0
        if tag == b"wght":
            wanted = min(max(weight * 65536, low), high)
            if wanted > base:
                value = (wanted - base) / (high - base)
            elif wanted < base:
                value = (wanted - base) / (base - low)
        coords.append(value)
    if "avar" in font:
        avar, o = font["avar"], 8
        for i in range(count):
            n = u16(avar, o)
            pairs = [
                (i16(avar, o + 2 + 4 * j) / 16384, i16(avar, o + 4 + 4 * j) / 16384)
                for j in range(n)
            ]
            o += 2 + 4 * n
            for (a, b), (c, d) in zip(pairs, pairs[1:]):
                if a <= coords[i] <= c and c > a:
                    coords[i] = b + (d - b) * (coords[i] - a) / (c - a)
                    break
    return coords


def packed_points(d, o):
    n = d[o]
    o += 1
    if n & 0x80:
        n = (n & 0x7F) << 8 | d[o]
        o += 1
    if n == 0:
        return None, o
    points, last = [], 0
    while len(points) < n:
        run = d[o]
        o += 1
        for _ in range((run & 0x7F) + 1):
            if run & 0x80:
                last += u16(d, o)
                o += 2
            else:
                last += d[o]
                o += 1
            points.append(last)
    return points, o


def packed_deltas(d, o, n):
    out = []
    while len(out) < n:
        run = d[o]
        o += 1
        count = (run & 0x3F) + 1
        if run & 0x80:
            out += [0] * count
        elif run & 0x40:
            out += struct.unpack_from(f">{count}h", d, o)
            o += 2 * count
        else:
            out += struct.unpack_from(f">{count}b", d, o)
            o += count
    return out, o


def scalar(coords, peak, start, end):
    result = 1.0
    for i, at in enumerate(coords):
        p = peak[i]
        if p == 0:
            continue
        low = start[i] if start else min(p, 0)
        high = end[i] if end else max(p, 0)
        if at == p:
            continue
        if at <= low or at >= high:
            return 0.0
        result *= (at - low) / (p - low) if at < p else (high - at) / (high - p)
    return result


def interpolate(contours, base, touched):
    """Fill the points a tuple leaves out, as the IUP rule asks."""
    out = [touched.get(i, (0, 0)) for i in range(len(base))]
    for first, last in contours:
        known = [i for i in range(first, last + 1) if i in touched]
        if not known:
            continue
        for n, a in enumerate(known):
            b = known[(n + 1) % len(known)]
            i = a
            while True:
                i = first if i == last else i + 1
                if i == b:
                    break
                moved = []
                for axis in (0, 1):
                    lo, hi = base[a][axis], base[b][axis]
                    dlo, dhi = touched[a][axis], touched[b][axis]
                    if lo > hi:
                        lo, hi, dlo, dhi = hi, lo, dhi, dlo
                    at = base[i][axis]
                    if lo == hi:
                        moved.append(dlo if dlo == dhi else 0)
                    elif at <= lo:
                        moved.append(dlo)
                    elif at >= hi:
                        moved.append(dhi)
                    else:
                        moved.append(dlo + (dhi - dlo) * (at - lo) / (hi - lo))
                out[i] = tuple(moved)
    return out


class Gvar:
    def __init__(self, data):
        self.d = data
        self.axes, self.shared_count = u16(data, 4), u16(data, 6)
        self.shared = u32(data, 8)
        self.long = u16(data, 14) & 1
        self.start = u32(data, 16)

    def glyph(self, g):
        if self.long:
            a, b = u32(self.d, 20 + 4 * g), u32(self.d, 24 + 4 * g)
        else:
            a, b = 2 * u16(self.d, 20 + 2 * g), 2 * u16(self.d, 22 + 2 * g)
        return self.d[self.start + a : self.start + b]

    def tuple_at(self, d, o):
        return [i16(d, o + 2 * i) / 16384 for i in range(self.axes)]

    def deltas(self, g, coords, base, contours):
        total = [[0.0, 0.0] for _ in base]
        d = self.glyph(g)
        if not d:
            return total
        count, body, o = u16(d, 0), u16(d, 2), 4
        common = None
        if count & 0x8000:
            common, body = packed_points(d, body)
        for _ in range(count & 0x0FFF):
            size, index = u16(d, o), u16(d, o + 2)
            o += 4
            if index & 0x8000:
                peak = self.tuple_at(d, o)
                o += 2 * self.axes
            else:
                peak = self.tuple_at(
                    self.d, self.shared + 2 * self.axes * (index & 0x0FFF)
                )
            start = end = None
            if index & 0x4000:
                start = self.tuple_at(d, o)
                end = self.tuple_at(d, o + 2 * self.axes)
                o += 4 * self.axes
            k = scalar(coords, peak, start, end)
            if k:
                at, points = body, common
                if index & 0x2000:
                    points, at = packed_points(d, at)
                n = len(base) if points is None else len(points)
                xs, at = packed_deltas(d, at, n)
                ys, at = packed_deltas(d, at, n)
                if points is None:
                    move = list(zip(xs, ys))
                else:
                    touched = dict(zip(points, zip(xs, ys)))
                    move = interpolate(contours, base, touched)
                for i, (x, y) in enumerate(move):
                    total[i][0] += x * k
                    total[i][1] += y * k
            body += size
        return total


def rounded(v):
    return math.floor(v + 0.5)


def read_simple(d):
    n = i16(d, 0)
    ends = [u16(d, 10 + 2 * i) for i in range(n)]
    o = 10 + 2 * n
    hints = u16(d, o)
    code = d[o + 2 : o + 2 + hints]
    o += 2 + hints
    count = ends[-1] + 1
    flags = []
    while len(flags) < count:
        f = d[o]
        o += 1
        flags.append(f)
        if f & 8:
            flags += [f] * d[o]
            o += 1
    axes = []
    for short, same in ((2, 16), (4, 32)):
        values, at = [], 0
        for f in flags:
            if f & short:
                at += d[o] if f & same else -d[o]
                o += 1
            elif not f & same:
                at += i16(d, o)
                o += 2
            values.append(at)
        axes.append(values)
    return ends, code, flags, list(zip(*axes))


def write_simple(ends, code, flags, points):
    kept, xs, ys, last = [], b"", b"", (0, 0)
    for flag, point in zip(flags, points):
        f = flag & 0x41
        for axis, short, same in ((0, 2, 16), (1, 4, 32)):
            step = point[axis] - last[axis]
            piece = b""
            if step == 0:
                f |= same
            elif -256 < step < 256:
                f |= short | (same if step > 0 else 0)
                piece = bytes([abs(step)])
            else:
                piece = struct.pack(">h", step)
            if axis == 0:
                xs += piece
            else:
                ys += piece
        kept.append(f)
        last = point
    packed, i = b"", 0
    while i < len(kept):
        run = 1
        while i + run < len(kept) and kept[i + run] == kept[i] and run < 256:
            run += 1
        if run > 2:
            packed += bytes([kept[i] | 8, run - 1])
        else:
            packed += bytes([kept[i]]) * run
        i += run
    box = bounds(points)
    return (
        struct.pack(">5h", len(ends), *box)
        + struct.pack(f">{len(ends)}H", *ends)
        + struct.pack(">H", len(code))
        + code
        + packed
        + xs
        + ys
    )


def bounds(points):
    xs, ys = [p[0] for p in points], [p[1] for p in points]
    return rounded(min(xs)), rounded(min(ys)), rounded(max(xs)), rounded(max(ys))


def read_parts(d):
    parts, o = [], 10
    while True:
        flags, glyph = u16(d, o), u16(d, o + 2)
        o += 4
        assert flags & 2, "component aligned by points"
        if flags & 1:
            x, y = i16(d, o), i16(d, o + 2)
            o += 4
        else:
            x, y = struct.unpack_from(">bb", d, o)
            o += 2
        size = 2 if flags & 8 else 4 if flags & 0x40 else 8 if flags & 0x80 else 0
        parts.append((flags, glyph, x, y, d[o : o + size]))
        o += size
        if not flags & 0x20:
            return parts, d[o:] if flags & 0x100 else b""


def matrix(raw):
    v = [i16(raw, i) / 16384 for i in range(0, len(raw), 2)]
    if not v:
        return 1, 0, 0, 1
    if len(v) == 1:
        return v[0], 0, 0, v[0]
    if len(v) == 2:
        return v[0], 0, 0, v[1]
    return tuple(v)


STYLES = {
    400: "Regular",
    500: "Medium",
    600: "SemiBold",
    700: "Bold",
    800: "ExtraBold",
    900: "Black",
}


def renamed(table, weight):
    """The files are told apart by these names, not only by their number."""
    count, storage = u16(table, 2), u16(table, 4)
    rows = [struct.unpack_from(">6H", table, 6 + 12 * i) for i in range(count)]

    def text(row):
        start = storage + row[5]
        return table[start : start + row[4]]

    windows = {r[3]: text(r).decode("utf-16-be") for r in rows if r[0] == 3}
    family = windows.get(16) or windows[1].rsplit(" ", 1)[0]
    if family not in windows[1]:
        raise ValueError(windows)
    style = STYLES[weight]
    plain = weight in (400, 700)
    names = {
        1: family if plain else f"{family} {style}",
        2: style if plain else "Regular",
        4: f"{family} {style}",
        6: f"{family}-{style}",
        16: family,
        17: style,
    }
    kept = [
        (3, 1, 0x409, r[3], text(r))
        for r in rows
        if r[0] == 3 and r[3] < 25 and r[3] not in names and r[3] != 3
    ]
    names[3] = f"{names[6]};static"
    kept += [(3, 1, 0x409, i, v.encode("utf-16-be")) for i, v in names.items()]
    kept.sort(key=lambda r: r[3])
    head, body = struct.pack(">3H", 0, len(kept), 6 + 12 * len(kept)), b""
    for *key, value in kept:
        head += struct.pack(">6H", *key, len(value), len(body))
        body += value
    return head + body


def instance(source, weight):
    font = tables(source)
    coords = normalized(font, weight)
    gvar = Gvar(font["gvar"])
    count = u16(font["maxp"], 4)
    long = u16(font["head"], 50)
    loca = font["loca"]
    at = [
        u32(loca, 4 * i) if long else 2 * u16(loca, 2 * i) for i in range(count + 1)
    ]
    metrics = u16(font["hhea"], 34)
    hmtx = font["hmtx"]
    glyphs, advances, origins, outlines, parts_of = [], [], [], {}, {}
    for g in range(count):
        d = font["glyf"][at[g] : at[g + 1]]
        advance = u16(hmtx, 4 * min(g, metrics - 1))
        side = (
            i16(hmtx, 4 * g + 2)
            if g < metrics
            else i16(hmtx, 4 * metrics + 2 * (g - metrics))
        )
        left = (i16(d, 2) if d else 0) - side
        phantom = [(left, 0), (left + advance, 0), (0, 0), (0, 0)]
        contours, base = [], []
        composite = bool(d) and i16(d, 0) < 0
        if composite:
            parts, code = read_parts(d)
            base = [(p[2], p[3]) for p in parts]
            # Component offsets never interpolate between each other.
            contours = []
        elif d:
            ends, code, flags, base = read_simple(d)
            first = 0
            for end in ends:
                contours.append((first, end))
                first = end + 1
        points = list(base) + phantom
        move = gvar.deltas(g, coords, points, contours)
        final = [
            (rounded(x + dx), rounded(y + dy))
            for (x, y), (dx, dy) in zip(points, move)
        ]
        n = len(base)
        origins.append(final[n][0])
        advances.append(max(0, final[n + 1][0] - final[n][0]))
        if composite:
            parts_of[g] = [
                (f, child, *final[i], raw)
                for i, (f, child, _, _, raw) in enumerate(parts)
            ]
            glyphs.append(code)
        elif d:
            outlines[g] = final[:n]
            glyphs.append(write_simple(ends, code, flags, final[:n]))
        else:
            outlines[g] = []
            glyphs.append(b"")

    def outline(g):
        if g not in outlines:
            points = []
            for _, child, x, y, raw in parts_of[g]:
                a, b, c, d = matrix(raw)
                points += [
                    (a * px + c * py + x, b * px + d * py + y)
                    for px, py in outline(child)
                ]
            outlines[g] = points
        return outlines[g]

    for g, parts in parts_of.items():
        data = struct.pack(">5h", -1, *bounds(outline(g)))
        for f, child, x, y, raw in parts:
            data += struct.pack(">HHhh", f | 1, child, x, y) + raw
        if glyphs[g]:
            data += glyphs[g]
        glyphs[g] = data

    glyf, offsets = b"", [0]
    for d in glyphs:
        glyf += d + b"\0" * (-len(d) % 4)
        offsets.append(len(glyf))
    boxes = [bounds(outline(g)) if outline(g) else None for g in range(count)]
    sides = [(b[0] if b else 0) - o for b, o in zip(boxes, origins)]
    drawn = [b for b in boxes if b]
    head = bytearray(font["head"])
    struct.pack_into(">L", head, 8, 0)
    struct.pack_into(
        ">4h",
        head,
        36,
        min(b[0] for b in drawn),
        min(b[1] for b in drawn),
        max(b[2] for b in drawn),
        max(b[3] for b in drawn),
    )
    struct.pack_into(">H", head, 44, 1 if weight == 700 else 0)
    struct.pack_into(">h", head, 50, 1)
    hhea = bytearray(font["hhea"])
    struct.pack_into(">H", hhea, 10, max(advances))
    struct.pack_into(">H", hhea, 34, count)
    os2 = bytearray(font["OS/2"])
    struct.pack_into(">H", os2, 4, weight)
    selection = u16(os2, 62) & ~0x61
    struct.pack_into(
        ">H",
        os2,
        62,
        selection | (0x20 if weight == 700 else 0x40 if weight == 400 else 0),
    )
    for tag in ("fvar", "gvar", "avar", "HVAR", "STAT"):
        font.pop(tag, None)
    font.update(
        {
            "glyf": glyf,
            "loca": struct.pack(f">{count + 1}L", *offsets),
            "hmtx": b"".join(
                struct.pack(">Hh", a, s) for a, s in zip(advances, sides)
            ),
            "head": bytes(head),
            "hhea": bytes(hhea),
            "OS/2": bytes(os2),
            "name": renamed(font["name"], weight),
        }
    )
    return assemble(source[:4], font)


def checksum(d):
    d += b"\0" * (-len(d) % 4)
    return sum(struct.unpack(f">{len(d) // 4}L", d)) & 0xFFFFFFFF


def assemble(version, font):
    n = len(font)
    power = int(math.log2(n))
    out = version + struct.pack(
        ">4H", n, 16 << power, power, 16 * n - (16 << power)
    )
    offset, body, head_at = 12 + 16 * n, b"", 0
    for tag in sorted(font):
        d = font[tag]
        if tag == "head":
            head_at = offset + len(body)
        out += struct.pack(
            ">4sLLL", tag.encode(), checksum(d), offset + len(body), len(d)
        )
        body += d + b"\0" * (-len(d) % 4)
    data = bytearray(out + body)
    struct.pack_into(
        ">L", data, head_at + 8, (0xB1B0AFBA - checksum(bytes(data))) & 0xFFFFFFFF
    )
    return bytes(data)


def main():
    source, prefix, *weights = sys.argv[1:]
    with open(source, "rb") as f:
        data = f.read()
    for weight in map(int, weights):
        name = f"{prefix}-{weight}.ttf"
        with open(name, "wb") as f:
            f.write(instance(data, weight))
        print(name)


if __name__ == "__main__":
    main()
