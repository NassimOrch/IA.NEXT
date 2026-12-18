from __future__ import annotations
import argparse
import hashlib
from pathlib import Path
import re
import zipfile


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(8 * 1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser(description='Join split ZIP parts, verify SHA-256 and test the ZIP.')
    parser.add_argument('--base', default='SmolLM2_DDD_PCH_Hybrid.zip', help='Output ZIP basename')
    parser.add_argument('--output-dir', default='.', help='Directory receiving reconstructed ZIP')
    parser.add_argument('--extract-to', default='', help='Optional extraction directory')
    args = parser.parse_args()
    base = Path(args.base).name
    output_dir = Path(args.output_dir).resolve()
    output_dir.mkdir(parents=True, exist_ok=True)
    output = output_dir / base
    part_pattern = re.compile(re.escape(base) + r'\.part\d{3}$')
    parts = sorted(p for p in Path('.').iterdir() if p.is_file() and part_pattern.fullmatch(p.name))
    if not parts:
        raise SystemExit(f'No split parts found for {base}')
    sidecar = Path(base + '.sha256')
    if not sidecar.is_file():
        raise SystemExit(f'Missing checksum sidecar: {sidecar}')
    expected = sidecar.read_text(encoding='utf-8').split()[0].lower()
    with output.open('wb') as target:
        for part in parts:
            print(f'Appending {part.name} ({part.stat().st_size:,} bytes)')
            with part.open('rb') as source:
                while True:
                    chunk = source.read(8 * 1024 * 1024)
                    if not chunk:
                        break
                    target.write(chunk)
    actual = sha256(output)
    if actual != expected:
        output.unlink(missing_ok=True)
        raise SystemExit(f'SHA-256 mismatch: expected {expected}, got {actual}')
    with zipfile.ZipFile(output, 'r') as archive:
        bad = archive.testzip()
        if bad:
            raise SystemExit(f'ZIP CRC error in {bad}')
        print(f'ZIP entries verified: {len(archive.namelist())}')
        if args.extract_to:
            destination = Path(args.extract_to).resolve()
            destination.mkdir(parents=True, exist_ok=True)
            archive.extractall(destination)
    print(f'OK: {output}\nSHA-256: {actual}')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
