# Escritura de mallas en el formato nativo de Qt Quick 3D (.mesh v5),
# con posición, normal y UV por vértice e índices de 16 bits (hasta 65535 vértices).
import numpy as np, struct


def _pad(b):
    # igual que el script que hizo los caballos de Nico: siempre agrega de 1 a 4 bytes
    # (si ya está alineado agrega 4); Qt lo lee así
    b.extend(b'\0' * (4 - len(b) % 4))


def guardar(ruta, pos, nor, uv, F):
    pos = np.asarray(pos, float); nor = np.asarray(nor, float); uv = np.asarray(uv, float)
    F = np.asarray(F, np.int64)
    assert len(pos) < 65535, (ruta, len(pos))
    vb = np.hstack([pos, nor, uv]).astype('<f4').tobytes(); ib = F.astype('<u2').tobytes()
    mn, mx = pos.min(0), pos.max(0)
    b = bytearray(); b += struct.pack('<IHHI', 3365961549, 5, 0, 0)
    b += struct.pack('<14I', 0, 3, 32, 0, len(vb), 3, 0, len(ib), 0, 1, 0, 0, 7, 2)
    b += struct.pack('<4I', 0, 10, 3, 0) + struct.pack('<4I', 0, 10, 3, 12) + struct.pack('<4I', 0, 10, 2, 24); _pad(b)
    for nm in (b'attr_pos\0', b'attr_norm\0', b'attr_uv0\0'):
        b += struct.pack('<I', len(nm)) + nm; _pad(b)
    b += vb; _pad(b); b += ib; _pad(b)
    nm = 's\0'.encode('utf-16-le')
    b += struct.pack('<II6fIIII', len(F) * 3, 0, *mn, *mx, 0, 2, 0, 0); _pad(b)
    b += nm; _pad(b)
    struct.pack_into('<I', b, 8, len(b) - 12)
    b += struct.pack('<QII', 0, 1, 0)
    b += struct.pack('<IIII', 555777497, 1, len(b) - 16, 1)
    open(ruta, 'wb').write(b)
    return len(b)


def guardar_tan(ruta, pos, nor, uv, tan, bin_, F):
    """Igual que guardar(), pero con tangente y binormal por vértice (para el mapa de normales)."""
    pos = np.asarray(pos, float); F = np.asarray(F, np.int64)
    assert len(pos) < 65535, (ruta, len(pos))
    vb = np.hstack([pos, nor, uv, tan, bin_]).astype('<f4').tobytes(); ib = F.astype('<u2').tobytes()
    mn, mx = pos.min(0), pos.max(0)
    b = bytearray(); b += struct.pack('<IHHI', 3365961549, 5, 0, 0)
    b += struct.pack('<14I', 0, 5, 56, 0, len(vb), 3, 0, len(ib), 0, 1, 0, 0, 7, 2)
    for comp, off in ((3, 0), (3, 12), (2, 24), (3, 32), (3, 44)):
        b += struct.pack('<4I', 0, 10, comp, off)
    _pad(b)
    for nm in (b'attr_pos\0', b'attr_norm\0', b'attr_uv0\0', b'attr_textan\0', b'attr_binormal\0'):
        b += struct.pack('<I', len(nm)) + nm; _pad(b)
    b += vb; _pad(b); b += ib; _pad(b)
    nm = 's\0'.encode('utf-16-le')
    b += struct.pack('<II6fIIII', len(F) * 3, 0, *mn, *mx, 0, 2, 0, 0); _pad(b)
    b += nm; _pad(b)
    struct.pack_into('<I', b, 8, len(b) - 12)
    b += struct.pack('<QII', 0, 1, 0)
    b += struct.pack('<IIII', 555777497, 1, len(b) - 16, 1)
    open(ruta, 'wb').write(b)
    return len(b)


def simplificar(T, celda):
    """T: triángulos (n,3,3). Agrupa vértices en una grilla (celda) y devuelve pos, nor, F."""
    P = T.reshape(-1, 3)
    k = np.floor(P / celda).astype(np.int64)
    _, inv = np.unique(k, axis=0, return_inverse=True); inv = inv.ravel()
    m = inv.max() + 1
    pos = np.zeros((m, 3)); np.add.at(pos, inv, P); pos /= np.bincount(inv, minlength=m)[:, None]
    F = inv.reshape(-1, 3)
    F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
    F = np.unique(F, axis=0)
    used = np.unique(F); remap = np.full(m, -1); remap[used] = np.arange(len(used)); pos = pos[used]; F = remap[F]
    return pos, normales(pos, F), F


def normales(pos, F):
    a, b, c = pos[F[:, 0]], pos[F[:, 1]], pos[F[:, 2]]; fn = np.cross(b - a, c - a)
    nor = np.zeros_like(pos)
    for i in range(3): np.add.at(nor, F[:, i], fn)
    return nor / np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-12)


def guardar_color(ruta, pos, nor, uv, col, F):
    """Igual que guardar(), con un color por vértice (lineal, puede pasar de 1): multiplica a la textura."""
    pos = np.asarray(pos, float).round(2); F = np.asarray(F, np.int64); col = np.asarray(col, float).round(3)
    if col.shape[1] == 3: col = np.hstack([col, np.ones((len(col), 1))])
    assert len(pos) < 65535, (ruta, len(pos))
    vb = np.hstack([pos, np.asarray(nor, float).round(3), np.asarray(uv, float).round(4), col]).astype('<f4').tobytes()
    ib = F.astype('<u2').tobytes(); mn, mx = pos.min(0), pos.max(0)
    b = bytearray(); b += struct.pack('<IHHI', 3365961549, 5, 0, 0)
    b += struct.pack('<14I', 0, 4, 48, 0, len(vb), 3, 0, len(ib), 0, 1, 0, 0, 7, 2)
    for comp, off in ((3, 0), (3, 12), (2, 24), (4, 32)): b += struct.pack('<4I', 0, 10, comp, off)
    _pad(b)
    for nm in (b'attr_pos\0', b'attr_norm\0', b'attr_uv0\0', b'attr_color\0'):
        b += struct.pack('<I', len(nm)) + nm; _pad(b)
    b += vb; _pad(b); b += ib; _pad(b)
    nm = 's\0'.encode('utf-16-le')
    b += struct.pack('<II6fIIII', len(F) * 3, 0, *mn, *mx, 0, 2, 0, 0); _pad(b)
    b += nm; _pad(b)
    struct.pack_into('<I', b, 8, len(b) - 12)
    b += struct.pack('<QII', 0, 1, 0)
    b += struct.pack('<IIII', 555777497, 1, len(b) - 16, 1)
    open(ruta, 'wb').write(b)
    return len(b)
