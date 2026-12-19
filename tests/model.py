"""Verifica dei dati binari inclusi nel programma, indipendente dal desktop."""
from hashlib import sha256
from pathlib import Path
import numpy as np

assert sha256(Path('umarell.stl').read_bytes()).hexdigest() == (
    '88888d2697014e16910c814afd50ed1beaecbfc7e5275ae32fc538b4d01c5e27')
vertices = np.fromfile('punti.bin', '<f4').reshape(-1, 8)
faces = np.fromfile('facce.bin', dtype='(3,)u4,f4')
assert vertices.shape == (3142, 8) and len(faces) == 6284
assert np.isfinite(vertices).all() and np.isfinite(faces['f1']).all()
assert (faces['f0'] % 16 == 0).all() and faces['f0'].max() < len(vertices)*16
assert (faces['f1'] > 0).all() and (faces['f1'] <= 1).all()
assert len(np.fromfile('colori.bin', '<u4')) == 5*256
print('OK: STL, vertices, triangle indices, occlusion and colors')
