#!/bin/bash
# Instala o kpkg melhorado (FORCE_GCC + toolchain + adduser), ajusta o config
# e cria o usuario user0. Executado como root via root-expect.exp.
LOG=/home/hecthor/kluan-lfs/logs/install-kpkg-gui-phase.log
STAMP=$(date '+%Y%m%d-%H%M%S')
{
  echo "=== instalacao kpkg fase GUI ($(date '+%F %T')) ==="

  cp -p /mnt/lfs/usr/local/sbin/kpkg "/mnt/lfs/usr/local/sbin/kpkg.kluan-pre-gui-$STAMP"
  cp -p /mnt/lfs/etc/kluan-pkg.conf.txt "/mnt/lfs/etc/kluan-pkg.conf.txt.kluan-pre-gui-$STAMP"

  install -m 0755 -o root -g root \
    /home/hecthor/kluan-lfs/logs/kpkg-edicao4.tmp \
    /mnt/lfs/usr/local/sbin/kpkg || { echo 'ERRO: install kpkg'; exit 1; }

  if ! grep -q '^FORCE_GCC=' /mnt/lfs/etc/kluan-pkg.conf.txt; then
    printf 'FORCE_GCC=1\n' >> /mnt/lfs/etc/kluan-pkg.conf.txt
  fi
  sed -i 's/^FORCE_GCC=.*/FORCE_GCC=1/' /mnt/lfs/etc/kluan-pkg.conf.txt
  sed -i 's/^PORTAGE_LOGS=.*/PORTAGE_LOGS=1/' /mnt/lfs/etc/kluan-pkg.conf.txt

  echo '--- config relevante'
  grep -E '^(KFLAGS|FORCE_GCC|PORTAGE_LOGS)=' /mnt/lfs/etc/kluan-pkg.conf.txt

  echo '--- toolchain'
  chroot /mnt/lfs /usr/local/sbin/kpkg toolchain || { echo 'ERRO: kpkg toolchain'; exit 1; }

  echo '--- usuario user0'
  chroot /mnt/lfs /usr/local/sbin/kpkg adduser user0 || { echo 'ERRO: kpkg adduser'; exit 1; }
  grep -E '^(root|user0):' /mnt/lfs/etc/passwd
  grep -E '^(wheel|users):' /mnt/lfs/etc/group

  echo '--- versao kpkg instalada'
  ls -l /mnt/lfs/usr/local/sbin/kpkg
  sha256sum /home/hecthor/kluan-lfs/logs/kpkg-edicao4.tmp /mnt/lfs/usr/local/sbin/kpkg

  echo 'KPKG_GUI_PHASE_OK=1'
  command -v notify-send >/dev/null 2>&1 && \
    notify-send 'kluan-OS / BLFS' 'kpkg: FORCE_GCC + toolchain + adduser instalados; user0 criado' || true
} > "$LOG" 2>&1
cat "$LOG"
