# Происхождение кода

Коротко: это mainline Linux 7.3-rc7 плюс код, который появился в трёх разных
обстоятельствах. Ниже — по группам, чтобы было понятно, что и под какой лицензией.

## 1. Mainline

Всё, что не перечислено ниже, — обычный mainline Linux (тег `v7.3-rc7`) и остаётся
под своими лицензиями. Патчи в `patches/` только добавляют файлы и правят списки
`Kconfig`/`Makefile`, внося минимум изменений в общий код.

## 2. Открытые downstream-исходники Qualcomm (SM7250)

Файлы, в заголовках которых стоят копирайты The Linux Foundation / Qualcomm:

- `drivers/clk/qcom/{gcc,dispcc,camcc,gpucc,videocc}-sm7250.c`
- `drivers/interconnect/qcom/sm7250.c`
- `drivers/pinctrl/qcom/pinctrl-sm7250.c`
- `drivers/power/supply/qcom_qg.c`
- `drivers/power/supply/qcom_pm7250b_charger.c`
- `arch/arm64/boot/dts/qcom/sm7250.dtsi`, `pm7250b.dtsi`, `sm7250-oneplus-avicii.dts`
- `drivers/gpu/drm/msm/disp/dpu1/catalog/dpu_6_1_sm7250.h`

Лицензия: GPL-2.0-only. Это код, опубликованный Qualcomm в открытом виде для
этого чипсета; он же лежит в публичных форках mainline (например,
`lazybrar/avicii-mainline`). Патчи приводят его к состоянию 7.3-rc7.

## 3. Драйверы, восстановленные по работе стокового Android-ядра

Заголовок `SPDX-License-Identifier: GPL-2.0-only`, но происхождение особое: код
написан заново по наблюдаемому поведению бинарных модулей стоковой прошивки
BALMUDA (A101BM 1.200) и по данным DTB стокового устройства. Никакой дизассемблерный
текст, строки или таблицы из проприетарных бинарников сюда не переносились;
использованы только факты интерфейса (адреса регистров, ID, последовательности
инициализации), которые нужны для совместимости:

- `drivers/input/touchscreen/ilitek_tddi_i2c.c` — тачскрин ILI7807S (протокол P5);
- `drivers/iio/imu/eoss3-shub.c` — сенсорный хаб QuickLogic EOS S3;
- `drivers/media/i2c/ov48b.c`, `ov48b-regs.h` — основная камера Omnivision OV48B;
- `drivers/input/touchscreen/goodix_gt9886.c`, `drivers/input/misc/aw8697.c`,
  `sound/soc/codecs/tfa9874.c` — вспомогательные узлы платы.

Лицензия: GPL-2.0-only. Код предоставлен «как есть», для совместимости. Если вы
перераспространяете его, проверьте применимое законодательство в своей юрисдикции.

## 4. Написано для этого порта

- `arch/arm64/boot/dts/qcom/sm7250-kc-mizuki04.dts`,
  `sm7250-kc-mizuki04-x01a.dtsi`, `x01a-audio.dtsi` — описание платы BALMUDA
  (BSD-3-Clause);
- `drivers/media/i2c/x01a-camprobe.c` — определение модулей камер по I2C;
- `drivers/gpu/drm/panel/panel-samsung-ams644vk04.c` — панель Samsung AMS644VK04;
- `Documentation/devicetree/bindings/**` — YAML-схемы для новых узлов;
- `config-balmuda-x01a.aarch64`, `build.sh`, `tools/*` — обвязка сборки.

Лицензия: GPL-2.0-only (кроме DTS — BSD-3-Clause), см. `LICENSE`.

## 5. Чего в репозитории нет

Прошивок и калибровок (`.mbn`, `.mdt`, `bdwlan.bin`, `regdb.bin`, `Shub.bin`,
`FFE.bin`, `modem_pr`), заводских `dtbo`/DTB, `boot.img`, дампов разделов, EFS/IMEI,
MAC-адресов, ключей и любых данных конкретного устройства.

Список `dtbo-fixup-labels.txt` содержит только имена devicetree-меток (`spmi_bus`,
`mdss_dsi0`, ...) — это интерфейсные строки, а не содержимое раздела.
