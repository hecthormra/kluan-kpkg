# kluan-kpkg

Export dos arquivos do **kpkg** (kluan-pkg), o gerenciador de pacotes source-based do **kluan-OS** (LFS 12.4 + BLFS, SysV, GCC-only).

Este repositório é um **snapshot/export** dos arquivos reais usados no LFS: scripts, configuração, receitas, banco de pacotes e logs. Ele **não** inclui tarballs de fontes grandes.

## O que é o kpkg

`kpkg` é um gerenciador simples, em shell puro, para uso **somente dentro do chroot/LFS**.

- Source-based: compila a partir de fontes locais usando receitas `.txt`.
- Não resolve dependências automaticamente (apenas avisa). O resolvedor opcional é `kpkg-deps`.
- Não gerencia kernel, módulos ou GRUB (manual).
- Banco/config/receitas/flags/logs em arquivos `.txt`.
- GCC-only: `FORCE_GCC=1` força `gcc/g++` (sem llvm/clang).

## Conteúdo do export

- `lfs/usr/local/sbin/` — `kpkg`, `kpkg-deps` e backups.
- `lfs/etc/` — `kluan-pkg.conf.txt`, `kluan-pkg-deps.txt`, marcador de chroot.
- `lfs/var/lib/kluan-pkg/` — `database.txt` e listas de arquivos instalados.
- `lfs/sources/kluan-pkgs/recipes/` — receitas do LFS/BLFS.
- `lfs/sources/kluan-pkgs/recipes-ch8/` — receitas do capítulo 8.
- `lfs/sources/kluan-pkgs/incoming/` — receitas `.txt` (tarballs grandes não incluídos).
- `host/scripts/kluan-pkg/` — cópia host das fontes/scripts do kpkg.
- `host/logs/` — logs/receitas de segurança (`make-ca`).
- `kpkg-lfs-files.zip` — pacote zip com os mesmos arquivos.

## Documentação

- [docs/ESTRUTURA.md](docs/ESTRUTURA.md) — estrutura do export.
- [docs/KPKG.md](docs/KPKG.md) — comandos e comportamento do kpkg.
- [docs/RECEITAS.md](docs/RECEITAS.md) — formato das receitas.
- [docs/STATUS.md](docs/STATUS.md) — estado do snapshot (pacotes/observações).

## Observações

- O `root-expect.exp` original do projeto continha automação de root no host; **não** faz parte deste export.
- Tarballs de fontes (`.tar.*`) foram propositalmente excluídos para manter o repo leve.
- Snapshot gerado em 2026-12-15.
