#!/usr/bin/env python3
"""Отключает Windows toast API в конкретной версии GuiElements.dll KOMPAS v25."""

from __future__ import annotations

import hashlib
import shutil
import sys
from pathlib import Path

ORIGINAL_SHA256 = "b9ef34e34c081c94101676477c3d7c30edbede436818bcb0ee46d5f372d63570"
PATCHED_SHA256 = "9796a7b9cfca3cc5d1a7644c070962448765d459e0f9b33e66981a48c36c7cfc"


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit(f"Использование: {Path(sys.argv[0]).name} <GuiElements.dll>")

    target = Path(sys.argv[1])
    current_hash = sha256(target)
    if current_hash == PATCHED_SHA256:
        print("Toast-патч уже установлен.")
        return
    if current_hash != ORIGINAL_SHA256:
        raise SystemExit(
            "Неизвестная версия GuiElements.dll: патч не применён. "
            f"SHA-256: {current_hash}"
        )

    backup = target.with_name(target.name + ".before-toast-noop-patch")
    if not backup.exists():
        shutil.copy2(target, backup)

    data = bytearray(target.read_bytes())
    # Внутренняя async-машина <ShowAsync>d__3.MoveNext: сразу SetResult(false).
    inner_offset = 0x132654
    inner_header = bytes.fromhex("1b3004003701000097070011")
    if data[inner_offset : inner_offset + len(inner_header)] != inner_header:
        raise SystemExit("Неожиданный IL внутреннего метода; файл не изменён.")
    data[inner_offset : inner_offset + 2] = bytes.fromhex("1330")
    data[inner_offset + 4 : inner_offset + 8] = (13).to_bytes(4, "little")
    data[inner_offset + 12 : inner_offset + 25] = bytes.fromhex(
        "027c8d23000416283612000a2a"
    )

    # Внешний ShowAsync: не запускает async-машину и возвращает Task(false).
    outer_offset = 0xBD6C
    outer_header = bytes.fromhex("133002003f00000087000011")
    if data[outer_offset : outer_offset + len(outer_header)] != outer_header:
        raise SystemExit("Неожиданный IL внешнего метода; файл не изменён.")
    outer_code = bytes.fromhex(
        "1200288e02000a7d8d23000412007c8d23000416283612000a"
        "12007c8d230004289002000a2a"
    )
    data[outer_offset + 4 : outer_offset + 8] = len(outer_code).to_bytes(4, "little")
    data[outer_offset + 12 : outer_offset + 12 + len(outer_code)] = outer_code
    target.write_bytes(data)

    if sha256(target) != PATCHED_SHA256:
        raise SystemExit("Контрольная сумма патча не совпала; восстановите резервную копию.")
    print(f"Toast-патч установлен; резервная копия: {backup.name}")


if __name__ == "__main__":
    main()
