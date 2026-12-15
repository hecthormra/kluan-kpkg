kpkg — gerenciador de pacotes source-based em shell puro
========================================================

Executável: /usr/local/sbin/kpkg  (atalho: kluan-pkg)
Config:     /etc/kluan-pkg.conf.txt
Banco:      /var/lib/kluan-pkg/database.txt
Avisos:     /etc/kluan-pkg-deps.txt
Log:        /var/log/kluan-pkg.txt
Listas:     /var/lib/kluan-pkg/files/<pacote>.txt
Receitas:   /sources/kluan-pkgs/recipes/<pacote>.txt
Fontes:     /sources/kluan-pkgs/sources/
Flags:      /sources/kluan-pkgs/flags/<pacote>.txt
Patches:    /sources/kluan-pkgs/patches/
Entrada:    /sources/kluan-pkgs/incoming/
Log:        /var/log/kluan-pkg.txt
Log Portage: /var/log/kluan-pkg/portage/ (opcional)

Escopo
------
- Funciona somente dentro do chroot/LFS (exige /etc/kluan-pkg-chroot.txt).
- Source-based: compila a partir de fontes locais usando receitas .txt.
- Não resolve dependências: apenas avisa.
- Não gerencia kernel, módulos ou GRUB: isso é manual.
- Banco, configuração, receitas e flags são arquivos .txt legíveis.

Receita local (/sources/kluan-pkgs/recipes/meuapp.txt)
------------------------------------------------------
NAME=meuapp
VERSION=1.0
SOURCE=meuapp-1.0.tar.xz
DEPS="bash glibc"
DESC=Exemplo source-based
CONFIGURE_FLAGS="--prefix=/usr --enable-shared"
# CONFIGURE_ENV="FORCE_UNSAFE_CONFIGURE=1"
# CONFIGURE_FLAGS_FILE=/sources/kluan-pkgs/flags/meuapp.txt
# BUILD_SYSTEM=auto            # auto, make, custom, ninja, meson, cmake, python, cargo ou go
# BUILD_FLAGS="..."
# MAKEFLAGS=-R                  # passada a todas as chamadas make da receita
# INSTALL_FLAGS="..."
# BUILD_DIR=meuapp-1.0
# BUILD_OUT_DIR=build           # compila ../configure fora da árvore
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

make é obrigatório. ninja, meson, cmake, python, cargo e go são opcionais: só
entram em uso se estiverem instalados. Se o backend escolhido/detectado faltar,
o build avisa e cai para make (desde que exista um Makefile). Projetos CMake
ou Python puro não têm Makefile antes do backend: nesse caso o build avisa e
aborta com instrução para instalar o backend manualmente.

Detecção automática (somente backends instalados):
  meson.build         -> meson
  CMakeLists.txt      -> cmake
  pyproject.toml/setup.py -> python
  Cargo.toml          -> cargo
  go.mod              -> go
  build.ninja         -> ninja
  outro               -> make

BUILD_OUT_DIR permite compilar com ../configure em build/ (glibc, gcc,
binutils, expect e e2fsprogs). PATCHES aplica patches de
/sources/kluan-pkgs/patches/ com patch -Np1.

MAKEFLAGS na receita é passado ao make de compilação e de instalação.
Exemplo real: man-pages-6.15 exige 'make -R'; a receita usa MAKEFLAGS=-R.
Se MAKEFLAGS não estiver definido, nada muda nos outros pacotes.

Logs opcionais no estilo Portage/emerge (desligados por padrão):
  /etc/kluan-pkg.conf.txt: PORTAGE_LOGS=1
  ou no ambiente:           KPKG_PORTAGE_LOGS=1
Saída com '>>>' e log completo por pacote em
/var/log/kluan-pkg/portage/<nome>-<versao>.log.

cargo e go operam offline (sem rede): deixe dependências/módulos no
cache local ou em vendor/.

Flags do configure
------------------
As flags podem vir de três lugares locais, somados nesta ordem:
1. CONFIGURE_FLAGS= na receita
2. CONFIGURE_FLAGS_FILE= na receita
3. /sources/kluan-pkgs/flags/<nome>.txt
4. --flags <arquivo.txt> na linha de comando

Comandos principais
-------------------
  kpkg --sync                         # copia arquivos locais de incoming/
  kpkg build meuapp                   # compila, gera .tar.xz em /tmp/kluan-pkg/packages/
                                      # e instala via kpkg install
  kpkg build meuapp --flags /tmp/f.txt
  kpkg build meuapp --source /tmp/meuapp-1.0.tar.xz
  kpkg install /sources/kluan-pkgs/pkg.pronto.tar.xz
  kpkg remove meuapp
  kpkg list
  kpkg info meuapp
  kpkg files meuapp
  kpkg verify meuapp
  kpkg search texto
  kpkg help

Formato do pacote pronto (comando install)
------------------------------------------
meupacote-1.0.tar.xz:
  PKGINFO
  root/usr/local/bin/meupacote

Conteúdo de PKGINFO:
  NAME=meupacote
  VERSION=1.0
  DEPS=bash glibc
  DESC=Exemplo
