# Патчи и сборка mainline-ядра для BALMUDA X01A / A101BM

Официальное ядро Linux **7.3-rc7** (`torvalds/linux`, тег `v7.3-rc7`), к которому
добавлена поддержка телефона BALMUDA Phone (X01A / A101BM, Qualcomm SM7250).
Здесь только исходники и патчи: ни прошивок, ни собранных образов, ни данных
устройства.

Репозиторий не связан с BALMUDA, Qualcomm, Nura или postmarketOS.

## Что внутри

| Путь | Содержимое |
|---|---|
| `patches/` | 7 патчей к `v7.3-rc7`, 118 файлов, ~29 тысяч строк: драйверы SM7250, DTS платы, правки подсистем |
| `config-balmuda-x01a.aarch64` | рабочий `.config` (arm64) |
| `dtbo-fixup-labels.txt` | имена DT-меток, которые ищет stock-раздел `dtbo_b` |
| `build.sh` | сборка с нуля: клон mainline, патчи, `Image`, модули, DTB, пакет |
| `tools/` | пост-обработка под загрузчик ABL (см. ниже) |
| `COPYING`, `LICENSE` | GPL-2.0 (полный текст) |
| `PROVENANCE.md` | откуда какой код и под какой лицензией |

## Сборка

Нужны: `git`, `make`, `gcc` для aarch64 (`aarch64-linux-gnu-`), `flex`, `bison`,
`bc`, `python3`, `tar` и пакет `device-tree-compiler` (`dtc`, `fdtput`, `fdtoverlay`).

Debian/Ubuntu:

```sh
sudo apt install build-essential git flex bison bc python3 \
     gcc-aarch64-linux-gnu device-tree-compiler
```

Fedora:

```sh
sudo dnf install gcc make git flex bison bc python3 dtc \
     gcc-aarch64-linux-gnu
```

Arch:

```sh
sudo pacman -S base-devel git flex bison bc python aarch64-linux-gnu-gcc dtc
```

Дальше:

```sh
git clone https://github.com/Mamkin-Xakep/linux-balmuda-x01a
cd linux-balmuda-x01a
./build.sh
```

Скрипт сам клонирует mainline на нужный тег в `./linux` (около 1,5 ГБ), накладывает
патчи и собирает. Переменные: `JOBS`, `KERNEL_TAG`, `KERNEL_REPO`, `CROSS_COMPILE`,
`SRC` (готовое дерево), `OUT` (куда писать). Повторный запуск не перекладывает патчи
второй раз.

Для r22 использовались Debian GCC `14.2.0-19` (aarch64-linux-gnu) и GNU Binutils
`2.44`. Скрипт сверяет конфиг после `olddefconfig` и внутри готового ядра.
Другая версия компилятора может изменить конфиг и остановить сборку.
Если на дерево уже наложен прежний вариант патча `0007`, используйте новый
каталог исходников и вывода: `SRC="$PWD/linux-r22" OUT="$PWD/out-r22" ./build.sh`.

Результат:

```
out/x01a-kernel.tar                        # содержимое пакета linux-balmuda-x01a
out/stage/boot/vmlinuz                     # Image с text_offset = 0x80000
out/stage/boot/dtbs/qcom/sm7250-kc-mizuki04.dtb
out/stage/usr/lib/modules/<release>/       # модули
```

## Две вещи, без которых телефон не загрузится

Обе делает `build.sh` автоматически, но знать о них нужно:

1. **`text_offset`.** ABL на X01A грузит 64-битное ядро по фиксированному адресу
   `KernelBaseAddr + 0x80000` и смотрит на поле `text_offset` в заголовке `Image`.
   В mainline там `0`, поэтому `tools/x01a-image-offset.py` ставит `0x80000`.

2. **Наложение stock `dtbo`.** ABL всегда накладывает на загрузочный DTB запись из
   раздела `dtbo`, совпавшую по `qcom,board-id`, и **прерывает загрузку**, если
   наложение не удалось. Запись ссылается на ~70 меток. `tools/x01a-dtbo-sink.py`
   добавляет узел-заглушку `/x01a-dtbo-sink` с пустым узлом на каждую метку и
   перенаправляет на них все метки в `/__symbols__`: наложение проходит, а его
   правки никуда не попадают. Имена меток — в `dtbo-fixup-labels.txt`
   (только текст, без содержимого раздела).

   Часть этих имён (`soc`, `spmi_bus`, `tlmm`, `intc`, `pdc`, `camcc`, `mdss_mdp`,
   `mdss_dsi0`, `rpmhcc`, `reserved_memory`) уже есть в mainline-DTB. Инструмент
   перевешивает и их на заглушки — иначе overlay патчил бы настоящие узлы.

   Если у вас есть дамп `dtbo_b` со своего телефона, третий аргумент включает
   настоящую проверку наложения:

   ```sh
   python3 tools/x01a-dtbo-sink.py built.dtb out.dtb dtbo-fixup-labels.txt stock-overlay.dtbo
   ```

## Проверено

На телефоне через `fastboot boot` проверена сборка r22 (`#65`,
`7.3.0-rc7-dirty`) с DTB и initramfs от сборки `#58`. Загрузился Linux,
работали SSH и Plasma. Пересобранное ядро отличается от архивного r22
только двумя GNU Build ID. `tools/r22-version.mk` воспроизводит временную
строку версии и время создания встроенного архива cpio.

DTB из исходников без экспериментального `x01a-audio.dtsi` совпал с DTB
сборки `#58`. SHA-256 после обработки для ABL:

```
03856082a6a639ce02950d54aaacdb90656b4b4ed7e075bbc5191d7617d8a765  sm7250-kc-mizuki04.dtb
```

Описание аудио оставлено в патче для дальнейшей разработки, но не подключено.
Работа звука и загрузка с другим initramfs этим тестом не подтверждены.

## Проверка на телефоне

Собранный `out/x01a-kernel.tar` — это ровно тот payload, который ждёт пакет
`linux-balmuda-x01a` из `nura-x01a-pmaports`. Вручную `boot.img` собирается так:

```sh
mkbootimg --kernel out/stage/boot/vmlinuz \
          --ramdisk /boot/initramfs \
          --dtb out/stage/boot/dtbs/qcom/sm7250-kc-mizuki04.dtb \
          --header_version 2 --pagesize 4096 --base 0 \
          --kernel_offset 0x00008000 --ramdisk_offset 0x01000000 \
          --second_offset 0 --tags_offset 0x00000100 --dtb_offset 0x01f00000 \
          --cmdline 'console=ttyMSM0,115200,n8 console=tty0 earlycon=qcom_geni,0x888000 fbcon=font:TER16x32 cpuidle.off=1 arm-smmu.disable_bypass=0 clk_ignore_unused pd_ignore_unused printk.time=1 nokaslr loglevel=3 splash' \
          --output boot.img
```

Проверять только одноразово, без записи в раздел:

```sh
fastboot boot boot.img
```

`boot.img` кладётся в **слот `_a`** и только после успешной загрузки:

```sh
fastboot flash boot_a boot.img
```

Слот `_b` с Android не трогать. Возврат к Android: `fastboot set_active b`.

## Лицензии

- Код ядра и патчи — **GPL-2.0-only** (полный текст в `COPYING`), как и само ядро.
- Device tree (`arch/arm64/boot/dts/qcom/*mizuki04*`, `x01a-audio.dtsi`) — **BSD-3-Clause**,
  как принято в `arch/arm64/boot/dts/qcom`.
- Код из открытых downstream-исходников Qualcomm несёт копирайты The Linux Foundation
  и SPDX `GPL-2.0-only`.

Авторство и происхождение каждого файла — в `PROVENANCE.md`.

## Чего здесь нет и не будет

Прошивок Qualcomm и BALMUDA (`.mbn`, `.mdt`, `bdwlan.bin`, `regdb.bin`, `Shub.bin`,
`FFE.bin`, калибровок Wi-Fi/BT/модема), заводских DTB/`dtbo`, `boot.img`, раздела
`modem`, EFS/IMEI, MAC-адресов и любых данных конкретного телефона. Свои прошивки
извлекаются с устройства — см. `docs/FIRMWARE.md` в `nura-x01a-pmaports`.
