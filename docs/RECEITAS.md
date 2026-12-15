# Receitas

Receitas são arquivos `.txt` em `/sources/kluan-pkgs/recipes/<nome>.txt`.

## Exemplo

```ini
NAME=meuapp
VERSION=1.0
SOURCE=meuapp-1.0.tar.xz
DEPS="bash glibc"
OPTIONAL_DEPS="dep3 dep4"
DESC=Exemplo source-based
BUILD_SYSTEM=auto            # auto, make, custom, ninja, meson, cmake, python, cargo, go
CONFIGURE_FLAGS="--prefix=/usr --enable-shared"
# CONFIGURE_ENV="FORCE_UNSAFE_CONFIGURE=1"
# CONFIGURE_FLAGS_FILE=/sources/kluan-pkgs/flags/meuapp.txt
# BUILD_FLAGS="..."
# MAKEFLAGS=-R
# INSTALL_FLAGS="..."
# BUILD_DIR=meuapp-1.0
# BUILD_OUT_DIR=build
# PATCHES="meuapp-1.0-fix-1.patch"
# MESON_BUILD_DIR=build
# CMAKE_BUILD_DIR=build
# PY_PACKAGE=meuapp
# CUSTOM_BUILD="comando shell"
# CUSTOM_INSTALL="install ... \"$STAGE/usr/bin/meuapp\""
# GO_PACKAGE=.
# MAKE_TARGET=all
# INSTALL_TARGET=install
# CONFIGURE=no
# PRE_CONFIGURE=...
# CONFIGURE_CMD=...
# POST_CONFIGURE=...
# POST_INSTALL=...
```

## Ordem de flags

1. `CONFIGURE_FLAGS=` da receita
2. `CONFIGURE_FLAGS_FILE=`
3. `/sources/kluan-pkgs/flags/<nome>.txt`
4. `--flags <arquivo.txt>` na linha de comando

`KFLAGS` global (de `/etc/kluan-pkg.conf.txt`) entra antes das flags da receita.

## Notas

- `DEPS` obrigatórias; `OPTIONAL_DEPS` recebem `?` no rastreio.
- `BUILD_OUT_DIR` permite build fora da árvore (`../configure`).
- `PATCHES` aplica patches de `/sources/kluan-pkgs/patches/` com `patch -Np1`.
- `POST_INSTALL` roda na raiz do chroot do LFS (exige `/etc/kluan-pkg-chroot.txt`).
- Para backends ausentes, o kpkg tenta cair para `make` quando há `Makefile`; CMake/Python puro podem exigir backend instalado.
