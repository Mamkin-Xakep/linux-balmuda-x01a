# SPDX-License-Identifier: GPL-2.0-only
# Preserve the preliminary banner used by automatic Kbuild numbering.
init/utsversion-tmp.h: private override KBUILD_BUILD_VERSION :=
init/utsversion-tmp.h: private override KBUILD_BUILD_TIMESTAMP :=
# The original incremental build retained the Nov 28 built-in cpio.
usr/initramfs_data.cpio: private override KBUILD_BUILD_TIMESTAMP := @1795891602
