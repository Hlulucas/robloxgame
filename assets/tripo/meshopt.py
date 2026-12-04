# EXT_meshopt_compression decoder (vertex codec v0, triangle index codec v1, exponential filter)
import numpy as np


def _dezig(v):
    return -((v + 1) >> 1) if v & 1 else v >> 1


def vertices(src, count, stride):
    assert src[0] == 0xA0, "vertex codec version %02x" % src[0]
    block = min((0x2000 // stride) & ~15, 256)
    last = np.frombuffer(src[len(src) - stride:], np.uint8).astype(np.int64)
    out = np.zeros((count, stride), np.uint8)
    o = 1
    for base in range(0, count, block):
        n = min(count - base, block)
        groups = (n + 15) >> 4
        head = (groups + 3) >> 2
        dl = np.zeros((stride, groups * 16), np.int64)
        for by in range(stride):
            h = o
            o += head
            for g in range(groups):
                mode = (src[h + (g >> 2)] >> ((g & 3) << 1)) & 3
                if mode == 0:
                    continue
                if mode == 3:
                    dl[by, g * 16:g * 16 + 16] = np.frombuffer(src[o:o + 16], np.uint8)
                    o += 16
                    continue
                b, per = (2, 4) if mode == 1 else (4, 2)
                s = o
                o += 16 // per
                top = (1 << b) - 1
                for m in range(16):
                    v = (src[s + m // per] >> ((per - 1 - m % per) * b)) & top
                    if v == top:
                        v = src[o]
                        o += 1
                    dl[by, g * 16 + m] = v
        d = dl[:, :n]
        d = np.where(d & 1, ~(d >> 1), d >> 1)
        v = (last[:, None] + np.cumsum(d, 1)) & 255
        out[base:base + n] = v.T
        last = v[:, -1]
    return out


def triangles(src, count, stride):
    assert src[0] == 0xE1, "index codec version %02x" % src[0]
    tri = count // 3
    code, data, aux = 1, 1 + tri, len(src) - 16
    nxt = last = 0
    ef, vf = [(0, 0)] * 16, [0] * 16
    out = []

    def leb():
        nonlocal data
        n = s = 0
        while True:
            b = src[data]
            data += 1
            n |= (b & 127) << s
            s += 7
            if b < 128:
                return n

    def far():
        nonlocal last
        last = (last + _dezig(leb())) & 0xFFFFFFFF
        return last

    def pv(x):
        vf.insert(0, x); vf.pop()

    def pe(a, b):
        ef.insert(0, (a, b)); ef.pop()

    for i in range(tri):
        c0 = src[code + i]
        b0, b1 = c0 >> 4, c0 & 15
        if b0 < 15:
            a, b = ef[b0]
            if b1 == 0:
                c = nxt; nxt += 1; pv(c)
            elif b1 < 13:
                c = vf[b1]
            elif b1 < 15:
                last += -1 if b1 == 13 else 1
                c = last; pv(c)
            else:
                c = far(); pv(c)
            pe(c, b); pe(a, c)
        else:
            if b1 < 14:
                e = src[aux + b1]
                far_a = False
            else:
                e = src[data]; data += 1
                if e == 0:
                    nxt = 0
                far_a = b1 == 15
            z, w = e >> 4, e & 15
            if far_a:
                a = far()
            else:
                a = nxt; nxt += 1
            new = []
            res = []
            for q in (z, w):
                if q == 0:
                    x = nxt; nxt += 1; new.append(x)
                elif q == 15 and b1 >= 14:
                    x = far(); new.append(x)
                else:
                    x = vf[q - 1]
                res.append(x)
            b, c = res
            pv(a)
            for x in new:
                pv(x)
            pe(b, a); pe(c, b); pe(a, c)
        out += (a, b, c)
    return np.array(out, np.uint32).astype(np.uint16 if stride == 2 else np.uint32)


def decode(src, count, stride, mode, filt):
    src = bytes(src)
    if mode == "TRIANGLES":
        return triangles(src, count, stride).tobytes()
    assert mode == "ATTRIBUTES", mode
    v = vertices(src, count, stride)
    if filt == "EXPONENTIAL":
        x = v.copy().view(np.int32)
        return np.ldexp(((x << 8) >> 8).astype(np.float32), x >> 24).astype(np.float32).tobytes()
    assert filt == "NONE", filt
    return v.tobytes()
