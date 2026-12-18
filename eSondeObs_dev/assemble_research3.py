#!/usr/bin/env python3
"""Safely reassemble SondeOps_LLM_Research_3_0 ZIP parts and verify every checksum."""
from __future__ import annotations
from pathlib import Path
import argparse, hashlib, os, re, sys, zipfile


def sha256(path: Path) -> str:
    h=hashlib.sha256()
    with path.open('rb') as f:
        for block in iter(lambda:f.read(8*1024*1024),b''):
            h.update(block)
    return h.hexdigest()


def read_part_manifest(path: Path):
    expected={}
    for line in path.read_text(encoding='utf-8').splitlines():
        line=line.strip()
        if not line or line.startswith('#'):
            continue
        bits=line.split()
        if len(bits)<2:
            raise ValueError(f'Invalid checksum line: {line}')
        expected[bits[1]]=bits[0].lower()
    return expected


def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('--directory',default='.')
    ap.add_argument('--stem',default='SondeOps_LLM_Research_3_0')
    args=ap.parse_args()
    directory=Path(args.directory).resolve(); stem=args.stem
    part_manifest=directory/f'{stem}.zip.parts.sha256'
    full_manifest=directory/f'{stem}.zip.sha256'
    if not part_manifest.is_file() or not full_manifest.is_file():
        raise SystemExit('Missing full or per-part SHA-256 manifest.')
    parts=sorted(directory.glob(f'{stem}.zip.part[0-9][0-9][0-9]'),key=lambda p:int(p.name[-3:]))
    if not parts:
        raise SystemExit('No .zip.partNNN files found.')
    expected_parts=read_part_manifest(part_manifest)
    actual_names={p.name for p in parts}
    if actual_names != set(expected_parts):
        raise SystemExit(f'Part manifest mismatch: missing={sorted(set(expected_parts)-actual_names)}, extra={sorted(actual_names-set(expected_parts))}')
    for part in parts:
        actual=sha256(part)
        expected=expected_parts[part.name]
        if actual != expected:
            raise SystemExit(f'Part SHA-256 mismatch for {part.name}: expected {expected}, got {actual}')
        if part.stat().st_size > 200_000_000:
            raise SystemExit(f'Part exceeds 200,000,000 bytes: {part.name} ({part.stat().st_size})')
    expected_full=full_manifest.read_text(encoding='utf-8').strip().split()[0].lower()
    temp=directory/f'{stem}.zip.assembling'
    final=directory/f'{stem}.zip'
    temp.unlink(missing_ok=True)
    try:
        with temp.open('wb') as out:
            for part in parts:
                with part.open('rb') as src:
                    for block in iter(lambda:src.read(8*1024*1024),b''):
                        out.write(block)
        actual_full=sha256(temp)
        if actual_full != expected_full:
            raise ValueError(f'Full SHA-256 mismatch: expected {expected_full}, got {actual_full}')
        with zipfile.ZipFile(temp,'r') as archive:
            bad=archive.testzip()
            if bad:
                raise ValueError(f'ZIP CRC error in entry: {bad}')
            entries=len(archive.infolist())
            total_uncompressed=sum(x.file_size for x in archive.infolist())
        os.replace(temp,final)
        print(f'Reassembled: {final}')
        print(f'Part SHA-256: OK ({len(parts)} parts)')
        print(f'Full SHA-256: OK ({actual_full})')
        print(f'ZIP CRC: OK ({entries} entries; {total_uncompressed:,} uncompressed bytes)')
        return 0
    except Exception as exc:
        temp.unlink(missing_ok=True)
        raise SystemExit(str(exc))

if __name__=='__main__':
    raise SystemExit(main())
