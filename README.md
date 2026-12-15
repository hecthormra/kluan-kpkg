# kluan-kpkg

Export dos arquivos do `kpkg`/`kluan-pkg` do kluan-OS (LFS 12.4 + BLFS, SysV, GCC-only).

## Conteúdo

- `lfs/usr/local/sbin/` — `kpkg`, `kpkg-deps` e backups.
- `lfs/etc/` — `kluan-pkg.conf.txt`, `kluan-pkg-deps.txt`, marcador de chroot.
- `lfs/var/lib/kluan-pkg/` — `database.txt` e listas de arquivos instalados.
- `lfs/sources/kluan-pkgs/recipes/` — receitas do LFS/BLFS.
- `lfs/sources/kluan-pkgs/recipes-ch8/` — receitas do capítulo 8.
- `lfs/sources/kluan-pkgs/incoming/` — receitas `.txt` (tarballs grandes não incluídos).
- `host/scripts/kluan-pkg/` — cópia host das fontes/scripts do kpkg.
- `host/logs/` — logs/receitas de segurança (`make-ca`).
- `kpkg-lfs-files.zip` — pacote zip com os mesmos arquivos.

Gerado em 2026-12-15.
