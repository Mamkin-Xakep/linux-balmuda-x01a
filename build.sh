#!/bin/sh
# Сборка mainline Linux 7.3-rc7 с поддержкой BALMUDA X01A / A101BM.
#
#   ./build.sh                 # клонировать mainline, наложить патчи, собрать
#   KERNEL_TAG=v7.3-rc7 JOBS=8 ./build.sh
#   SRC=/path/to/linux ./build.sh   # использовать уже готовое дерево
#
# Результат в out/:
#   x01a-kernel.tar                        содержимое пакета linux-balmuda-x01a
#   boot/vmlinuz                           Image с text_offset под ABL
#   boot/dtbs/qcom/sm7250-kc-mizuki04.dtb  DTB с заглушками под stock dtbo
#   usr/lib/modules/<release>/             модули
#
# Ничего не прошивает и не требует телефона. Только сборка.
set -eu

TAG=${KERNEL_TAG:-v7.3-rc7}
REPO=${KERNEL_REPO:-https://github.com/torvalds/linux.git}
JOBS=${JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)}
CROSS=${CROSS_COMPILE:-aarch64-linux-gnu-}
HERE=$(cd -- "$(dirname -- "$0")" && pwd)
SRC=${SRC:-$HERE/linux}
OUT=${OUT:-$HERE/out}
OBJ=$OUT/obj
STAGE=$OUT/stage
DTS_NAME=qcom/sm7250-kc-mizuki04

say() { printf '==> %s\n' "$*"; }
die() { printf 'ошибка: %s\n' "$*" >&2; exit 1; }

command -v git >/dev/null || die "нужен git"
command -v make >/dev/null || die "нужен make"
command -v python3 >/dev/null || die "нужен python3"
command -v fdtput >/dev/null || die "нужен fdtput (пакет device-tree-compiler)"
command -v fdtoverlay >/dev/null || die "нужен fdtoverlay (пакет device-tree-compiler)"
command -v "${CROSS}gcc" >/dev/null || die "нет кросс-компилятора ${CROSS}gcc"

# --- 1. дерево mainline -----------------------------------------------------
if [ -d "$SRC/.git" ]; then
	say "использую готовое дерево $SRC"
	git -C "$SRC" rev-parse -q --verify "refs/tags/$TAG" >/dev/null ||
		die "в $SRC нет тега $TAG"
else
	say "клонирую $REPO ($TAG)"
	git clone --branch "$TAG" --depth 1 "$REPO" "$SRC"
fi

# --- 2. патчи платы ---------------------------------------------------------
# Патчи накладываются идемпотентно: если они уже применены (повторный запуск),
# это видно по обратной проверке, и шаг просто пропускается.
for p in "$HERE"/patches/*.patch; do
	name=$(basename "$p")
	if git -C "$SRC" apply --check "$p" 2>/dev/null; then
		say "патч $name"
		git -C "$SRC" apply --whitespace=nowarn "$p"
	elif git -C "$SRC" apply --check --reverse "$p" 2>/dev/null; then
		say "патч $name уже наложен"
	else
		die "$name не накладывается на $SRC: дерево не v7.3-rc7 или уже пропатчено иначе"
	fi
done

# --- 3. конфигурация --------------------------------------------------------
# Match r22's user-space link probe without changing kernel compiler flags.
export USERCFLAGS=-nostdinc
export MAKEFILES="$HERE/tools/r22-version.mk" KBUILD_BUILD_VERSION=65
export KBUILD_BUILD_TIMESTAMP='Thu Dec  3 15:54:38 UTC 2026'
export KBUILD_BUILD_USER=root KBUILD_BUILD_HOST=balmuda-playground
mkdir -p "$OBJ"
cp "$HERE/config-balmuda-x01a.aarch64" "$OBJ/.config"
make -s -C "$SRC" O="$OBJ" ARCH=arm64 CROSS_COMPILE="$CROSS" olddefconfig
cmp "$HERE/config-balmuda-x01a.aarch64" "$OBJ/.config" ||
	die "конфиг отличается от r22; проверьте версии GCC и Binutils"

# --- 4. сборка --------------------------------------------------------------
rm -f "$OBJ/arch/arm64/boot/dts/$DTS_NAME.dtb"
say "собираю Image, модули и DTB ($JOBS потоков)"
make -C "$SRC" O="$OBJ" ARCH=arm64 CROSS_COMPILE="$CROSS" -j"$JOBS" \
	DTC_FLAGS=-@ Image modules "$DTS_NAME.dtb"
"$SRC/scripts/extract-ikconfig" "$OBJ/arch/arm64/boot/Image" |
	cmp "$HERE/config-balmuda-x01a.aarch64" - || die "встроенный конфиг отличается от r22"

# --- 5. упаковка ------------------------------------------------------------
rm -rf "$STAGE"
mkdir -p "$STAGE/boot/dtbs/qcom" "$STAGE/usr/share/kernel/balmuda-x01a"

say "правлю text_offset под ABL (0x80000)"
python3 "$HERE/tools/x01a-image-offset.py" \
	"$OBJ/arch/arm64/boot/Image" "$STAGE/boot/vmlinuz"

say "заглушки под stock dtbo (ABL накладывает его при загрузке)"
python3 "$HERE/tools/x01a-dtbo-sink.py" \
	"$OBJ/arch/arm64/boot/dts/$DTS_NAME.dtb" \
	"$STAGE/boot/dtbs/qcom/sm7250-kc-mizuki04.dtb" \
	"$HERE/dtbo-fixup-labels.txt"

make -s -C "$SRC" O="$OBJ" ARCH=arm64 CROSS_COMPILE="$CROSS" \
	INSTALL_MOD_PATH="$STAGE/usr" INSTALL_MOD_STRIP=1 modules_install
rm -f "$STAGE"/usr/lib/modules/*/build "$STAGE"/usr/lib/modules/*/source
cp "$OBJ/include/config/kernel.release" "$STAGE/usr/share/kernel/balmuda-x01a/kernel.release"

tar -C "$STAGE" --owner=0 --group=0 -cf "$OUT/x01a-kernel.tar" .

say "готово: $OUT/x01a-kernel.tar ($(du -h "$OUT/x01a-kernel.tar" | cut -f1))"
say "release: $(cat "$STAGE/usr/share/kernel/balmuda-x01a/kernel.release")"
say "Image:   $(stat -c %s "$STAGE/boot/vmlinuz" 2>/dev/null || wc -c < "$STAGE/boot/vmlinuz") байт"
