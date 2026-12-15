#!/bin/bash
# Executar somente DEPOIS que o gcc terminar (nao substituir o kpkg durante o build).
BASE=/home/hecthor/kluan-lfs
LFS=/mnt/lfs
LOG=$BASE/logs/install-kpkg-after-gcc.log

{
  echo "=== instalando kpkg com bloqueio grub* ($(date '+%F %T')) ==="
  install -m 755 "$BASE/scripts/kluan-pkg/kluan-pkg.sh" "$LFS/usr/local/sbin/kpkg"
  bash -n "$LFS/usr/local/sbin/kpkg"
  echo "bash_n_exit=$?"
  grep -n 'grub|grub-\*' "$LFS/usr/local/sbin/kpkg"
} > "$LOG" 2>&1

cat "$LOG"
"$BASE/scripts/notify.sh" 'kpkg atualizado: grub bloqueado (manual)' >/dev/null 2>&1 || true
