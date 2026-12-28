"""Локальная SD для Unreal. Сохраняет номера кластеров и файлы исходной FAT32."""
from pathlib import Path
from struct import unpack_from, pack_into
import os
import shutil
import subprocess

root = Path(__file__).resolve().parents[1]
tools = root.parent / "FT2" / "tools"
source = tools / "unreal" / "wc.img"
image = root / "build" / "wc-pulse.img"


def expand():
    # Поддерживаем только используемый здесь образ SFD, без разделов.
    with source.open("rb") as src:
        boot = bytearray(src.read(512))
        reserved = unpack_from("<H", boot, 14)[0]
        sectors, old = unpack_from("<II", boot, 32)
        data = reserved + old * 2
        if (boot[11:14] != b"\x00\x02\x01" or boot[16] != 2 or
                boot[82:90] != b"FAT32   " or not old or reserved != 32 or
                unpack_from("<HH", boot, 48) != (1, 6) or
                sectors * 512 != source.stat().st_size or
                not data < sectors <= data + old * 128 - 2):
            raise ValueError("Expected unpartitioned FAT32 wc.img, 512 bytes/cluster")
        size = max(256 * 2048, sectors + 128 * 2048)
        fat_size = (size - reserved + 2 + 129) // 130
        src.seek(0)
        head = bytearray(src.read(reserved * 512))
        fat = bytearray(src.read(old * 512))
        if src.read(old * 512) != fat:
            raise ValueError("Source FAT copies disagree")
        used = (sectors - data + 2) * 4
        del fat[used:]
        for base in (0, 6 * 512):
            pack_into("<II", head, base + 32, size, fat_size)
            pack_into("<II", head, base + 512 + 488, 0xffffffff, 0xffffffff)
        temp = image.with_suffix(".new")
        with temp.open("wb") as dst:
            dst.write(head)
            for i in range(2):
                dst.write(fat)
                dst.write(bytes(fat_size * 512 - used))
            shutil.copyfileobj(src, dst)
            dst.truncate(size * 512)
        temp.rename(image)


def verify(path):
    # robimg может вернуть 0 даже при заполненной FAT. Читаем файлы обратно.
    with path.open("rb") as f:
        boot = f.read(512)
        reserved = unpack_from("<H", boot, 14)[0]
        size, first = unpack_from("<I4xI", boot, 36)
        f.seek(reserved * 512)
        fat = f.read(size * 512)

        def chain(n):
            seen = set()
            while n < 0xffffff8:
                if n in seen or n < 2 or n * 4 >= len(fat):
                    raise ValueError("Invalid FAT chain")
                seen.add(n)
                f.seek((reserved + 2 * size + n - 2) * 512)
                yield f.read(512)
                n = unpack_from("<I", fat, n * 4)[0] & 0xfffffff

        def find(n, name):
            for block in chain(n):
                for i in range(0, 512, 32):
                    if block[i:i+11].upper() == name and block[i+11] != 15:
                        return unpack_from("<H", block, i+20)[0]*65536 + unpack_from("<H", block, i+26)[0]
            raise ValueError("Missing " + name.decode())

        folder = find(first, b"PULSE      ")
        for ext in ("SPG", "INI"):
            local = root / "Pulse" / ("PULSE." + ext)
            if local.exists():
                data = b"".join(chain(find(folder, b"PULSE   " + ext.encode())))
                if data[:local.stat().st_size] != local.read_bytes():
                    raise ValueError("SD copy mismatch: " + local.name)


if __name__ == "__main__":
    if not image.exists():
        expand()
    robimg = os.environ.get("ROBIMG", tools / "robimg" / "robimg.exe")
    subprocess.run([robimg, "-p=" + str(image), r"-C=Pulse,\PULSE"], cwd=root, check=True)
    verify(image)
    print("PULSE SD verified:", image)

