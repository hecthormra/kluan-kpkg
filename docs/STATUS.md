# Status do snapshot

Snapshot exportado em **2026-12-15** a partir do LFS montado em `/mnt/lfs` (`/dev/sda7`, PARTUUID `3399ebe4-83e4-49b1-b39a-22ef87302af8`).

## Banco kpkg

- Entradas no `database.txt`: **148** (inclui cabeçalho/linhas do formato do banco).
- Pacotes recentes presentes: `make-ca 1.16.1`, `p11-kit 0.25.5`, `libtasn1 4.20.0`, `curl 8.15.0`, `netsurf 3.11`, `gtk3 3.24.43`, `doas 6.8.2`.
- `opencode` não está no banco kpkg (foi copiado manualmente para o `user0`, não instalado como pacote kpkg).

## Cadeias registradas no projeto (contexto)

- GUI/Wayland: 38/38
- Browser/NetSurf: 7/7
- user0/doas: 2/2
- security/make-ca: 3/3 (`libtasn1`, `p11-kit`, `make-ca`)

## Observações

- Export somente leitura: nenhum pacote foi instalado/removido no LFS durante a coleta.
- O zip (`kpkg-lfs-files.zip`) inclui receitas `.txt` do `incoming`, mas não os tarballs grandes.
- O LFS foi montado apenas na raiz para leitura/cópia; desmontagem pode ser feita pelo host quando desejado.
