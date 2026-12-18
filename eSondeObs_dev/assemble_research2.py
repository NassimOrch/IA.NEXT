#!/usr/bin/env python3
"""Reassemble split project ZIP parts, verify SHA-256 and ZIP CRCs."""
from pathlib import Path
import argparse, hashlib, re, sys, zipfile

def digest(path):
 h=hashlib.sha256()
 with path.open('rb') as f:
  for b in iter(lambda:f.read(8*1024*1024),b''):h.update(b)
 return h.hexdigest()

def main():
 p=argparse.ArgumentParser()
 p.add_argument('--directory',default='.',help='Folder containing .partNNN and checksum files')
 p.add_argument('--stem',default='SondeOps_LLM_Research_2_0')
 a=p.parse_args();d=Path(a.directory).resolve();base=a.stem
 parts=sorted(d.glob(base+'.zip.part[0-9][0-9][0-9]'),key=lambda x:int(x.name.rsplit('part',1)[1]))
 if not parts:raise SystemExit('No .zip.partNNN files found')
 expected_file=d/(base+'.zip.sha256')
 if not expected_file.exists():raise SystemExit(f'Missing {expected_file.name}')
 expected=expected_file.read_text(encoding='utf-8').strip().split()[0].lower()
 output=d/(base+'.zip')
 with output.open('wb') as out:
  for part in parts:
   with part.open('rb') as src:
    for block in iter(lambda:src.read(8*1024*1024),b''):out.write(block)
 actual=digest(output)
 if actual!=expected:
  output.unlink(missing_ok=True)
  raise SystemExit(f'SHA-256 mismatch: expected {expected}, got {actual}')
 with zipfile.ZipFile(output,'r') as z:
  bad=z.testzip()
  if bad:
   output.unlink(missing_ok=True)
   raise SystemExit(f'ZIP CRC failure in {bad}')
 print(f'Reassembled {output} ({output.stat().st_size:,} bytes)')
 print(f'SHA-256 OK: {actual}')
 print(f'ZIP entries/CRC OK: {len(z.infolist())}')
 return 0
if __name__=='__main__':sys.exit(main())
