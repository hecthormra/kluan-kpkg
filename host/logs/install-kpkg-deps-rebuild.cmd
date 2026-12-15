#!/bin/bash
# Instala kpkg com 'list deps' e 'rebuild'.
set -euo pipefail
SRC=/home/hecthor/kluan-lfs/logs/kpkg-edicao2.tmp
DST=/mnt/lfs/usr/local/sbin/kpkg
TS=$(date +%Y%m%d%H%M%S)
[ -s "$SRC" ] || { echo 'origem vazia' >&2; exit 1; }
bash -n "$SRC" || { echo 'sintaxe invalida' >&2; exit 1; }
[ -f "$DST" ] || { echo 'kpkg atual ausente' >&2; exit 1; }
cp -a "$DST" "$DST.kluan-pre-deps-rebuild-$TS"
install -m 755 "$SRC" "$DST"
bash -n "$DST"
echo "backup=$DST.kluan-pre-deps-rebuild-$TS"
echo 'KPKG_INSTALLED_OK'
