#!/usr/bin/env python3
"""Generate tiny original placeholder PNGs and a looping chiptune WAV using stdlib only."""
import math, struct, wave, zlib
from pathlib import Path
OUT=Path(__file__).resolve().parents[1]/'assets'; OUT.mkdir(exist_ok=True)
def png(path,w,h,pixels):
    def chunk(t,d): return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d)&0xffffffff)
    raw=b''.join(b'\0'+bytes(sum((list(pixels[y*w+x]) for x in range(w)),[])) for y in range(h))
    Path(path).write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>2I5B',w,h,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(raw,9))+chunk(b'IEND',b''))
def sheet(path, colors):
    w,h=16*len(colors),16; p=[(0,0,0,0)]*(w*h)
    for i,c in enumerate(colors):
        for y in range(2,15):
            for x in range(3,13):
                if y in (2,14) or x in (3,12): col=(30,30,45,255)
                elif y<6: col=(246,211,164,255)
                elif y<10: col=tuple(c)+(255,)
                else: col=tuple(max(0,v-30) for v in c[:3])+(255,)
                p[y*w+i*16+x]=col
        for x in (5,10): p[7*w+i*16+x]=(35,35,48,255)
    png(path,w,h,p)
sheet(OUT/'characters.png',[(76,145,214),(215,117,125),(116,190,139),(186,146,220)])
sheet(OUT/'enemies.png',[(160,210,110),(200,105,100),(115,174,205),(196,136,205),(190,163,92),(125,143,158),(93,125,89),(115,128,180)])
# tile palette 4x1, each tile 16x16
p=[]; colors=[(66,120,73),(103,156,91),(110,104,153),(186,153,91)]
for y in range(16):
 for x in range(64):
  c=colors[x//16]
  if (x%16+y)%7==0: c=tuple(min(255,v+15) for v in c)
  p.append((*c,255))
png(OUT/'tiles.png',64,16,p)
# 8 sec simple seamless-ish square-wave melody
rate=22050; duration=8; notes=[261.63,329.63,392.0,329.63,293.66,349.23,440.0,349.23]
with wave.open(str(OUT/'placeholder_bgm.wav'),'wb') as f:
 f.setnchannels(1); f.setsampwidth(2); f.setframerate(rate)
 frames=[]
 for i in range(rate*duration):
  freq=notes[(i//(rate//2))%len(notes)]; phase=(i*freq/rate)%1
  fade=min(1,(i% (rate//2))/300,((rate//2)-(i%(rate//2)))/300)
  v=int(4500*(1 if phase<.5 else -1)*max(0,fade)); frames.append(struct.pack('<h',v))
 f.writeframes(b''.join(frames))
print('Generated placeholder character, enemy, tile textures and looping WAV in',OUT)
