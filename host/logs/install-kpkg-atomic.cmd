#!/bin/bash
# Instala o kpkg novo ANTES da pausa do gcc, sem sobrescrever no lugar:
# copia para arquivo temporario no MESMO diretorio e troca com mv -f (atomico).
BASE=/home/hecthor/kluan-lfs
LFS=/mnt/lfs
LOG=$BASE/logs/install-kpkg-atomic.log
SRC=$BASE/scripts/kluan-pkg/kluan-pkg.sh
DST=$LFS/usr/local/sbin/kpkg

{
  echo "=== instalacao atomica do kpkg ($(date '+%F %T')) ==="
  echo "inode_antes=$(stat -c %i "$DST" 2>/dev/null)"
  echo "sha_antes=$(sha256sum "$DST" 2>/dev/null | cut -d' ' -f1)"

  tmp=$(mktemp "$LFS/usr/local/sbin/.kpkg.XXXXXX") || { echo 'ERRO: mktemp falhou'; exit 1; }
  echo "temporario=$tmp"

  install -m 755 "$SRC" "$tmp" || { echo 'ERRO: install no temporario falhou'; rm -f "$tmp"; exit 1; }
  if bash -n "$tmp"; then
      echo 'bash_n_temporario=OK'
  else
      echo 'ERRO: bash -n falhou no temporario; nao vai trocar'
      rm -f "$tmp"
      exit 1
  fi

  mv -f "$tmp" "$DST" || { echo 'ERRO: mv -f falhou'; exit 1; }
  echo "inode_depois=$(stat -c %i "$DST")"
  echo "sha_depois=$(sha256sum "$DST" | cut -d' ' -f1)"
  bash -n "$DST" && echo 'bash_n_final=OK'
  echo '--- marcadores POST_INSTALL no kpkg instalado'
  grep -n 'POST_INSTALL' "$DST"
} > "$LOG" 2>&1

cat "$LOG"
"$BASE/scripts/notify.sh" 'Cap8: kpkg instalado atomicamente (mv -f, POST_INSTALL)' >/dev/null 2>&1 || true
