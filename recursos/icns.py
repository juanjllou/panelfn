"""Junta los PNG de un .iconset en un .icns. Uso: python3 icns.py carpeta.iconset salida.icns"""
import struct
import sys

carpeta, salida = sys.argv[1:3]
TIPOS = [('ic11', '16x16@2x'), ('ic12', '32x32@2x'), ('ic07', '128x128'), ('ic13', '128x128@2x'),
         ('ic08', '256x256'), ('ic14', '256x256@2x'), ('ic09', '512x512'), ('ic10', '512x512@2x')]
cuerpo = b''
for tipo, nombre in TIPOS:
    with open(f'{carpeta}/icon_{nombre}.png', 'rb') as f:
        png = f.read()
    cuerpo += tipo.encode() + struct.pack('>I', len(png) + 8) + png
with open(salida, 'wb') as f:
    f.write(b'icns' + struct.pack('>I', len(cuerpo) + 8) + cuerpo)
