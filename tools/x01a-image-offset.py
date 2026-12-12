#!/usr/bin/env python3
"""Правка text_offset в ARM64 Image под фиксированный адрес загрузки X01A.

ABL на BALMUDA X01A грузит 64-битное ядро по KernelBaseAddr + 0x80000, поэтому
поле text_offset в заголовке Image должно быть 0x80000, а не 0.
"""
import struct
import sys
from pathlib import Path

MAGIC = b"ARMd"
TEXT_OFFSET = 0x80000


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: x01a-image-offset.py <Image> <vmlinuz>", file=sys.stderr)
        return 2
    src, dst = Path(sys.argv[1]), Path(sys.argv[2])
    image = bytearray(src.read_bytes())
    if len(image) < 64 or image[56:60] != MAGIC:
        print(f"{src}: это не ARM64 Image (нет магии ARMd)", file=sys.stderr)
        return 1
    image_size = struct.unpack_from("<Q", image, 16)[0]
    if image_size < len(image):
        print(f"{src}: image_size {image_size} меньше файла {len(image)} — странно", file=sys.stderr)
        return 1
    struct.pack_into("<Q", image, 8, TEXT_OFFSET)
    dst.parent.mkdir(parents=True, exist_ok=True)
    dst.write_bytes(image)
    print(f"{dst}: text_offset={TEXT_OFFSET:#x}, image_size={image_size:#x}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
