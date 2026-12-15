# Estrutura

Snapshot dos arquivos do kpkg no LFS montado em `/mnt/lfs` (raiz do kluan-OS), copiados para este repo sem alterar o LFS.

## Árvore

```text
.
├── README.md
├── kpkg-lfs-files.zip
├── docs/
├── host/
│   ├── logs/                 # logs/cmds do kpkg e cadeia security/make-ca
│   └── scripts/
│       ├── 07-kluan-pkg.sh
│       └── kluan-pkg/        # fonte host do kpkg/receitas
└── lfs/
    ├── etc/                  # config, deps, marcador de chroot
    ├── usr/local/sbin/       # kpkg, kpkg-deps, backups
    ├── var/lib/kluan-pkg/    # database.txt + files/*.txt + recipes/
    └── sources/kluan-pkgs/
        ├── ORDER-gui.txt
        ├── incoming/         # somente receitas .txt (sem tarballs)
        ├── recipes/          # receitas LFS/BLFS
        └── recipes-ch8/      # receitas capítulo 8
```

## Caminhos importantes (no LFS real)

| Caminho | Função |
|---|---|
| `/usr/local/sbin/kpkg` | gerenciador principal |
| `/usr/local/sbin/kpkg-deps` | resolvedor opcional de dependências |
| `/etc/kluan-pkg.conf.txt` | configuração |
| `/etc/kluan-pkg-deps.txt` | avisos extras de dependências |
| `/etc/kluan-pkg-chroot.txt` | marcador obrigatório do chroot |
| `/var/lib/kluan-pkg/database.txt` | banco de pacotes instalados |
| `/var/lib/kluan-pkg/files/*.txt` | lista de arquivos por pacote |
| `/sources/kluan-pkgs/recipes/*.txt` | receitas |
| `/sources/kluan-pkgs/sources/` | tarballs/fontes locais (não exportados) |
| `/sources/kluan-pkgs/flags/` | flags por pacote |
| `/sources/kluan-pkgs/patches/` | patches locais |
| `/tmp/kluan-pkg/packages/` | pacotes binários gerados |

## O que foi excluído

- Tarballs de fontes (`.tar.*`, `.xz`, `.gz` etc.) — grandes e reproduzíveis externamente.
- Caches/artefatos temporários de build.
- Segredos/automação de root do host (`root-expect.exp` não foi incluído).
