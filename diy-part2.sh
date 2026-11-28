#!/bin/bash
# diy-part2.sh — 在更新 feeds 之后执行
# 功能：按 FLASH_MB 修改 DTS 的 ubi 分区大小
#
# 必须和 U-Boot 里选中的布局严格对应：
#   128 -> U-Boot 布局 "114m"     ubi 0x7200000  (114MB)
#   256 -> U-Boot 布局 "default"  ubi 0xFA80000  (250.5MB)
#   512 -> U-Boot 布局 "512m"     ubi 0x1FA80000 (506.5MB)
#
# 不传 FLASH_MB 时默认 512（512M 硬改机）。
set -e

FLASH_MB="${FLASH_MB:-512}"

case "$FLASH_MB" in
  128) UBI_REG="0x7200000"  ;;   # 0x8000000(128M)  - 0x580000 = 0x7200000  = 114MB
  256) UBI_REG="0xFA80000"  ;;   # 0x10000000(256M) - 0x580000 = 0xFA80000  = 250.5MB
  512) UBI_REG="0x1FA80000" ;;   # 0x20000000(512M) - 0x580000 = 0x1FA80000 = 506.5MB
  *)
    echo "❌ ERROR: FLASH_MB 只支持 128 / 256 / 512（当前: $FLASH_MB）" >&2
    exit 1
    ;;
esac

# ============================================================
# 一、定位 DTS
# ============================================================
DTS_NAND="target/linux/mediatek/dts/mt7981b-cmcc-rax3000m-nand.dtso"
DTS_FALLBACK="target/linux/mediatek/dts/mt7981b-cmcc-rax3000m.dts"

# 不同分支文件名不同：24.10/25.12 用 .dtso，23.05 用 .dts
if [ -f "$DTS_NAND" ]; then
  DTS="$DTS_NAND"
elif [ -f "$DTS_FALLBACK" ]; then
  echo "⚠️  未找到 $DTS_NAND，回退到 $DTS_FALLBACK"
  DTS="$DTS_FALLBACK"
else
  echo "❌ ERROR: 找不到 RAX3000M 的 DTS 文件，请检查源码分支" >&2
  ls target/linux/mediatek/dts/ | grep -i rax3000 >&2 || true
  exit 1
fi

echo "=== 目标 DTS: $DTS ==="
echo "=== 目标 Flash: ${FLASH_MB}M -> ubi = ${UBI_REG} ==="

# ============================================================
# 二、改 ubi 分区大小（不管上游写的是哪个尺寸，统一改成目标值）
# ============================================================
sed -i -E "s|reg = <0x580000 0x[0-9A-Fa-f]+>;|reg = <0x580000 ${UBI_REG}>;|" "$DTS"

if ! grep -q "reg = <0x580000 ${UBI_REG}>;" "$DTS"; then
  echo "❌ ERROR: ubi 分区替换失败！" >&2
  echo "    当前文件里的分区定义：" >&2
  grep -n 'partition@580000' -A 4 "$DTS" >&2 || true
  echo "    请检查上游是否修改了 DTS 分区格式。" >&2
  exit 1
fi

echo "=== ✅ ubi 分区已设为 ${UBI_REG} ==="
grep -A4 'partition@580000' "$DTS"

# ============================================================
# 可选定制（按需取消注释）
# ============================================================

# 修改默认 LAN IP（避免跟光猫/上级路由冲突）
# sed -i 's/192.168.1.1/192.168.31.1/g' package/base-files/files/bin/config_generate

# 修改默认主题（需要 feeds 有 argon 主题）
# sed -i 's/luci-theme-bootstrap/luci-theme-argon/g' feeds/luci/collections/luci/Makefile

# 修改主机名
# sed -i "s/ImmortalWrt/RAX3000M-${FLASH_MB}M/g" package/base-files/files/bin/config_generate

echo "=== diy-part2.sh 执行完毕 ==="
