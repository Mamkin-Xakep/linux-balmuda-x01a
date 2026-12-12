#!/usr/bin/env python3
"""Заглушки под метки, которые ищет stock dtbo_b при загрузке X01A.

ABL на BALMUDA X01A всегда накладывает на загрузочный DTB запись из раздела
dtbo (ту, что совпала по qcom,board-id) и прерывает загрузку, если наложить не
удалось. Запись ссылается на ~70 меток (spmi_bus, mdss_dsi0, camcc, ...).

Инструмент добавляет в DTB узел /x01a-dtbo-sink, по пустому узлу на каждую
метку, и перенаправляет на заглушки все метки из /__symbols__. Наложение после
этого проходит, а правки overlay попадают в никуда: узлы-заглушки ни к чему не
подключены.

Часть этих имён в mainline уже есть (soc, spmi_bus, tlmm, intc, pdc, camcc,
mdss_mdp, mdss_dsi0, rpmhcc, reserved_memory). Их тоже перевешиваем на заглушку:
иначе overlay начал бы править настоящие узлы.

Список меток лежит в dtbo-fixup-labels.txt и снят с раздела dtbo_b самого
телефона (текстовые имена, без проприетарных данных).

usage: x01a-dtbo-sink.py <dtb in> <dtb out> <labels file> [stock overlay.dtbo]
"""
import re
import subprocess
import sys
from pathlib import Path

SINK = "/x01a-dtbo-sink"


def fdt(args):
    return subprocess.run(args, capture_output=True, text=True, check=False)


def read_props(dtb: Path, node: str) -> list[str]:
    r = fdt(["fdtget", "-p", str(dtb), node])
    return r.stdout.split() if r.returncode == 0 else []


def main() -> int:
    if len(sys.argv) not in (4, 5):
        print(__doc__.strip().splitlines()[-1], file=sys.stderr)
        return 2
    src = Path(sys.argv[1])
    dst = Path(sys.argv[2])
    labels = [l.strip() for l in Path(sys.argv[3]).read_text().split() if l.strip()]
    if not labels:
        print("список меток пуст", file=sys.stderr)
        return 1

    dst.write_bytes(src.read_bytes())

    present = set(read_props(dst, "/__symbols__"))
    # Метка может уже существовать в mainline-DTB (soc, spmi_bus, tlmm, ...).
    # Тогда её надо не пропускать, а перевесить на заглушку: иначе overlay
    # начнёт править настоящие узлы, а это уже не проверенное состояние.
    reused = sorted(present.intersection(labels))

    dts = subprocess.run(["dtc", "-q", "-I", "dtb", "-O", "dts", str(dst)],
                         capture_output=True, text=True, check=True).stdout
    phandles = [int(x, 16) for x in re.findall(r"phandle = <0x([0-9a-fA-F]+)>", dts)]
    phandle = max(phandles, default=0)

    subprocess.run(["fdtput", "-c", str(dst), SINK], check=True)
    for label in labels:
        phandle += 1
        node = f"{SINK}/{label}"
        subprocess.run(["fdtput", "-c", str(dst), node], check=True)
        subprocess.run(["fdtput", "-t", "u", str(dst), node, "phandle", str(phandle)], check=True)
        # fdtput -t s перезаписывает существующее свойство, а не добавляет второе.
        subprocess.run(["fdtput", "-t", "s", str(dst), "/__symbols__", label, node], check=True)

    # Проверка: все метки ведут в заглушку.
    wrong = []
    for label in labels:
        out = subprocess.run(["fdtget", str(dst), "/__symbols__", label],
                             capture_output=True, text=True)
        target = out.stdout.strip() if out.returncode == 0 else ""
        if not target.startswith(SINK + "/"):
            wrong.append(f"{label} -> {target or 'нет'}")
    if wrong:
        print("метки ведут не в заглушку: " + ", ".join(wrong), file=sys.stderr)
        return 1

    # Если дан настоящий overlay с телефона — проверить наложение по-настоящему.
    if len(sys.argv) == 5:
        overlay = Path(sys.argv[4])
        check = subprocess.run(["fdtoverlay", "-i", str(dst), "-o", "/dev/null", str(overlay)],
                               capture_output=True, text=True)
        if check.returncode != 0:
            print(f"overlay не накладывается: {check.stderr.strip()}", file=sys.stderr)
            return 1
        print(f"{dst}: overlay {overlay.name} накладывается чисто")

    print(f"{dst}: меток {len(labels)}, из них перевешено с настоящих узлов {len(reused)}"
          + (f" ({' '.join(reused)})" if reused else ""))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
