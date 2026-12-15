#!/bin/bash
# Instala KFLAGS global no kpkg e ativa PORTAGE_LOGS=1 no config do LFS.
set -euo pipefail
SRC=/home/hecthor/kluan-lfs/logs/kpkg-edicao3.tmp
DST=/mnt/lfs/usr/local/sbin/kpkg
CONF=/mnt/lfs/etc/kluan-pkg.conf.txt
TS=$(date +%Y%m%d%H%M%S)

[ -s "$SRC" ] || { echo 'origem vazia' >&2; exit 1; }
bash -n "$SRC" || { echo 'sintaxe invalida' >&2; exit 1; }
[ -f "$DST" ] || { echo 'kpkg ausente' >&2; exit 1; }
[ -f "$CONF" ] || { echo 'config ausente' >&2; exit 1; }

cp -a "$DST" "$DST.kluan-pre-kflags-$TS"
install -m 755 "$SRC" "$DST"
bash -n "$DST"

cp -a "$CONF" "$CONF.kluan-pre-kflags-$TS"
if grep -q '^PORTAGE_LOGS=' "$CONF"; then
    sed -i 's/^PORTAGE_LOGS=.*/PORTAGE_LOGS=1/' "$CONF"
else
    printf 'PORTAGE_LOGS=1\n' >> "$CONF"
fi

if ! grep -q '^KFLAGS=' "$CONF"; then
    tmp=$(mktemp)
    awk '{
        print
        if ($0 ~ /^INCOMING_DIR=/) {
            print "# Flags globais aplicadas a todos os builds antes das flags da receita."
            print "KFLAGS="
        }
    }' "$CONF" > "$tmp"
    cat "$tmp" > "$CONF"
    rm -f "$tmp"
fi

echo "=== config final:"
grep -E '^(KFLAGS|PORTAGE_LOGS|PORTAGE_LOG_DIR)=' "$CONF"
echo "backup_config=$CONF.kluan-pre-kflags-$TS"
echo 'KFLAGS_CONFIG_OK'
