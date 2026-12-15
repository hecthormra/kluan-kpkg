#!/bin/bash
# Instala o kpkg dentro do chroot. Executado como root no LFS.
set -e
source /tmp/lfs-build-env.sh
SRC=/tmp/kluan-lfs/kluan-pkg

echo "=== kpkg MAKEFLAGS=$MAKEFLAGS ==="

install -Dm755 "$SRC/kluan-pkg.sh"       /usr/local/sbin/kpkg
ln -sfv kpkg /usr/local/sbin/kluan-pkg
install -Dm644 "$SRC/kluan-pkg.conf.txt" /etc/kluan-pkg.conf.txt
install -Dm644 "$SRC/kluan-pkg-deps.txt" /etc/kluan-pkg-deps.txt
install -Dm644 "$SRC/chroot-marker.txt"  /etc/kluan-pkg-chroot.txt
install -Dm644 "$SRC/README.txt"         /usr/share/doc/kluan-pkg/README.txt
install -Dm644 "$SRC/database.txt"       /var/lib/kluan-pkg/database.txt

mkdir -pv /var/lib/kluan-pkg/files /var/lib/kluan-pkg/recipes /var/log \
          /tmp/kluan-pkg /sources/kluan-pkgs/{recipes,sources,flags,incoming}

echo "=== kluan-pkg OK ==="
