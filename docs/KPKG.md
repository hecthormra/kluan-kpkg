# kpkg

Gerenciador de pacotes source-based em shell puro, restrito ao chroot/LFS.

## Segurança/escopo

- Exige `/etc/kluan-pkg-chroot.txt`.
- Não resolve dependências automaticamente; apenas avisa.
- Não gerencia kernel, módulos ou GRUB.
- `FORCE_GCC=1` por padrão (sem llvm/clang).

## Comandos

```sh
kpkg build <nome> [--flags <arquivo.txt>] [--source <tar>]
kpkg --sync [diretorio_local]
kpkg install <pacote.tar.xz>
kpkg clean cachedir
kpkg reinstall <arquivo.pacote>   # alias: restall
kpkg list deps <nome>
kpkg rebuild <nome> [--flags <arquivo.txt>] [--source <tar>]
kpkg toolchain
kpkg adduser <nome> [uid]
kpkg remove <nome>
kpkg list
kpkg info <nome>
kpkg files <nome>
kpkg verify <nome>
kpkg search <termo>
kpkg help
```

## Resolvedor opcional

`kpkg-deps` é separado do `kpkg`:

```sh
kpkg-deps [--optional] plan <pacote>
kpkg-deps [--optional] build <pacote>
```

- `plan`: mostra ordem sem instalar.
- `build`: roda `kpkg build` para dependências faltantes e depois para o alvo.

## Configuração (`/etc/kluan-pkg.conf.txt`)

```ini
DB_FILE=/var/lib/kluan-pkg/database.txt
FILES_DIR=/var/lib/kluan-pkg/files
LOG_FILE=/var/log/kluan-pkg.txt
DEPS_FILE=/etc/kluan-pkg-deps.txt
TMP_DIR=/tmp/kluan-pkg
RECIPE_DIR=/sources/kluan-pkgs/recipes
SOURCE_DIR=/sources/kluan-pkgs/sources
FLAGS_DIR=/sources/kluan-pkgs/flags
PATCH_DIR=/sources/kluan-pkgs/patches
INCOMING_DIR=/sources/kluan-pkgs/incoming
KFLAGS=
PORTAGE_LOGS=1
PORTAGE_LOG_DIR=/var/log/kluan-pkg/portage
FORCE_GCC=1
```

## Logs

- Log principal: `/var/log/kluan-pkg.txt`.
- Logs estilo Portage (opcional): `/var/log/kluan-pkg/portage/<nome>-<versao>.log`.
- Ativar por `PORTAGE_LOGS=1` ou `KPKG_PORTAGE_LOGS=1`.

## Backends de build

`make` é obrigatório. `ninja`, `meson`, `cmake`, `python`, `cargo`, `go` são opcionais e só usados se instalados.

Detecção automática:

- `meson.build` → meson
- `CMakeLists.txt` → cmake
- `pyproject.toml`/`setup.py` → python
- `Cargo.toml` → cargo
- `go.mod` → go
- `build.ninja` → ninja
- fallback → make

`cargo` e `go` operam offline (cache/vendor local).