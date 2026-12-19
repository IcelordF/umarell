"""Converte lo STL CC BY di Mastrotrio in dati indicizzati per il renderer x86-64."""
from pathlib import Path
import numpy as np

# Assi locali in mm: avanti, sinistra, alto. Origine tra i talloni.
mesh = np.fromfile("umarell.stl", offset=84, dtype="3f4,(3,3)f4,u2")["f1"]
p, index = np.unique(mesh.reshape(-1, 3), axis=0, return_inverse=True)
index = index.reshape(-1, 3)
p -= [70.6, -7.65, p[:, 2].min()]
c, s = np.cos(.34), np.sin(.34)
p[:, :2] = p[:, :2] @ [[c, s], [-s, c]]
x, y, z = p.T

def smooth(a, b, v):
    t = np.clip((v-a)/(b-a), 0, 1)
    return t*t*(3-2*t)

# Pesi continui: collo, passo di ciascun piede, dondolio del busto.
head = smooth(71.8, 77.5, z) * smooth(-2, 3, x)
leg = smooth(40, 4, z)
side = np.sign(y)
body = smooth(27, 49, z)
data = np.column_stack((p, head, leg*side, leg, body, np.maximum(0, z-40)))
data.astype("<f4").tofile("punti.bin")

# Occlusione ambientale approssimata con i fattori di vista fra facce.
# Si precalcola una sola volta, nel sistema di riferimento del modello.
a,b,d = p[index].transpose(1,0,2)
centers = (a+b+d)/3
normals = np.cross(b-a, d-a)
area = np.linalg.norm(normals, axis=1)
normals /= np.maximum(area[:,None], 1e-8)
ao = np.zeros(len(area))
for i in range(0,len(area),64):
    span = slice(i,i+64)
    r = centers[None,:,:] - centers[span,None,:]
    rr = np.einsum("ijk,ijk->ij", r, r)
    facing = np.maximum(0, np.einsum("ijk,ik->ij", r, normals[span]))
    occluder = np.maximum(0, -np.einsum("ijk,jk->ij", r, normals))
    ao[span] = np.sum(facing * occluder * area / ((rr+.5)*(rr*6.28+area+.5)),axis=1)
shade = np.clip(1-ao*.79, .34, 1) * (.79+.21*smooth(0,8,centers[:,2]))
tri = np.zeros(len(index), dtype="(3,)u4,f4")
tri["f0"] = index*16
tri["f1"] = shade
tri.tofile("facce.bin")

# Curve di luce per la plastica satinata. Colori in ordine BGRA per SDL.
colors = [
    ["430c21","8d1221","dc2822","ff4a2d","ff8051","ffcf9c"],
    ["66200c","b33709","f66209","ff951e","ffbe4a","fff2bd"],
    ["101d4b","163988","1667cc","2497ed","65c9ff","cdf6ff"],
    ["292639","625a60","afa49a","e2d7c6","fef3df","ffffff"],
    ["0c2932","085354","138377","23b694","70e3af","deffda"],
]
with open("colori.bin","wb") as file:
    for row in colors:
        samples = np.array([list(bytes.fromhex(t))[::-1]+[255] for t in row])
        lut = np.array([np.interp(np.arange(256),[0,55,108,155,214,255],v)
                        for v in samples.T]).T
        file.write(lut.astype("u1").tobytes())
Path("modello.inc").write_text(f".set NP, {len(p)}\n.set NF, {len(index)}\n.set NC, {len(colors)}\n")
