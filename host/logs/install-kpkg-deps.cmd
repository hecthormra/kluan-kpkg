#!/bin/bash
# Instala o resolvedor opcional kpkg-deps (separado do kpkg).
set -euo pipefail
SRC=/home/hecthor/kluan-lfs/logs/kpkg-deps-script.sh
DST=/mnt/lfs/usr/local/sbin/kpkg-deps
[ -s "$SRC" ] || { echo 'origem vazia' >&2; exit 1; }
bash -n "$SRC" || { echo 'sintaxe invalida' >&2; exit 1; }
install -m 755 "$SRC" "$DST"
bash -n "$DST"
echo 'KPKG_DEPS_INSTALLED_OK'
