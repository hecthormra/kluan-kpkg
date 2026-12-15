#!/bin/bash
# Instala a versao do kpkg com 'clean cachedir' e 'reinstall/restall'.
set -euo pipefail
SRC=/home/hecthor/kluan-lfs/logs/kpkg-edicao.tmp
DST=/mnt/lfs/usr/local/sbin/kpkg
TS=$(date +%Y%m%d%H%M%S)
[ -s "$SRC" ] || { echo 'origem vazia' >&2; exit 1; }
bash -n "$SRC" || { echo 'sintaxe invalida' >&2; exit 1; }
[ -f "$DST" ] || { echo 'kpkg atual ausente' >&2; exit 1; }
cp -a "$DST" "$DST.kluan-pre-clean-reinstall-$TS"
install -m 755 "$SRC" "$DST"
bash -n "$DST"
echo "backup=$DST.kluan-pre-clean-reinstall-$TS"
echo 'KPKG_INSTALLED_OK'
