"""Test offline del binario e del rendering. Nessuna connessione al desktop."""
from pathlib import Path
import subprocess
import tempfile

import numpy as np
from PIL import Image

with tempfile.TemporaryDirectory() as output:
    shot = Path(output)/'test.png'
    for yaw in range(-180, 181, 30):
        subprocess.run(['./umarell', '--shot', shot, str(yaw), str(yaw//30 % 5)], check=True)
        with Image.open(shot) as im:
            assert im.mode == 'RGBA' and im.size == (384,576)
            alpha = np.asarray(im)[:,:,3]
            mask = alpha == 255
            assert 28000 < mask.sum() < 85000, yaw
            assert not mask[:8].any() and not mask[-8:].any()
            assert not alpha[:,[0,-1]].any()
            assert np.any((alpha > 0) & (alpha < 200))
    bad = subprocess.run(['./umarell','--shot',shot,'0','5'], stdout=subprocess.DEVNULL)
    assert bad.returncode != 0

with subprocess.Popen(['./umarell','--demo'], stdout=subprocess.PIPE) as proc:
    centers = []
    for frame in range(240):
        raw = proc.stdout.read(768*576*4)
        alpha = np.frombuffer(raw, dtype='u1').reshape(576,768,4)[:,:,3]
        rows,cols = np.where(alpha[::4,::4] == 255)
        assert len(cols) > 1600 and rows.min() > 0 and rows.max() < 143, frame
        centers.append(cols[rows < 24].mean()*4)
    assert not proc.stdout.read(1) and proc.wait() == 0
    assert centers[60] - centers[100] > 280
    assert max(centers[170:200]) - min(centers[170:200]) > 10
print('OK · 13 angolazioni, 5 colori, trasparenza, 240 fotogrammi, passi e inattività')

# Ai lati della soglia la sagoma è da parti opposte. Al cambio di
# monitor deve già essere scomparsa anche l'ultima scarpa.
with subprocess.Popen(['./umarell','--portal'], stdout=subprocess.PIPE) as proc:
    for frame in range(91):
        raw = proc.stdout.read(768*576*4)
        pixels = np.frombuffer(raw, dtype='u1').reshape(576,768,4)
        red = (pixels[:,:,2] > 100) & (pixels[:,:,3] > 100)
        if frame in (0,90):
            y,x = np.where(red)
            assert len(x)>20000
            assert x.mean()<230 if frame==0 else x.mean()>530
        if 39<=frame<=51:
            assert not red.any(), frame
        if frame==45:
            assert pixels[:,:,3].max() == 0
    assert not proc.stdout.read(1) and proc.wait()==0
print("OK · attraversamento, 91 fotogrammi, cambio invisibile")
