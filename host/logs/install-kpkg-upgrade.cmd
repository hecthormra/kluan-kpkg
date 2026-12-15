#!/bin/bash
set -e
SRC=/home/hecthor/kluan-lfs/scripts/kluan-pkg
DST=/mnt/lfs/sources/kluan-pkgs

install -m755 "$SRC/kluan-pkg.sh" /mnt/lfs/usr/local/sbin/kpkg
install -m644 "$SRC/kluan-pkg.conf.txt" /mnt/lfs/etc/kluan-pkg.conf.txt
cp -a "$SRC/recipes-ch8/." "$DST/recipes-ch8/"
cp -a "$SRC/recipes-ch8/." "$DST/recipes/"

echo '=== kpkg instalado ==='
chroot /mnt/lfs /usr/bin/env -i HOME=/root PATH=/usr/local/sbin:/usr/bin:/usr/sbin \
    /bin/bash -c 'bash -n /usr/local/sbin/kpkg && echo "bash -n OK" && kpkg info man-pages | head -3'

echo '=== receitas instaladas ==='
find "$DST/recipes" -maxdepth 1 -name '*.txt' | wc -l
grep -c . "$DST/recipes-ch8/ORDER.txt"
echo '=== install OK ==='
