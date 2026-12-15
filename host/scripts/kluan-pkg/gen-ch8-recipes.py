#!/usr/bin/env python3
# Gera receitas .txt para todos os pacotes do Capítulo 8 do LFS 12.4.
# Não compila nada e não inicia o Capítulo 8.
import os
import re

BOOK = "/home/hecthor/kluan-lfs/LFS-BOOK-12.4.txt"
OUT = "/home/hecthor/kluan-lfs/scripts/kluan-pkg/recipes-ch8"

with open(BOOK, encoding="utf-8", errors="replace") as fh:
    book_lines = fh.read().splitlines()

heading_re = re.compile(r"^8\.(\d+)\.\s+(.+?)\s*$")
sections = {}
current = None
for line in book_lines:
    m = heading_re.match(line)
    if m:
        num = int(m.group(1))
        if num < 3 or num > 82:
            current = None
        else:
            current = m.group(2).strip()
            sections[current] = []
        continue
    if line.startswith("Chapter 9") or line.startswith("9."):
        current = None
        continue
    if current:
        sections[current].append(line)


def extract_configure(heading):
    """Extrai CONFIGURE_ENV e CONFIGURE_FLAGS da primeira chamada configure da seção."""
    lines = sections.get(heading, [])
    for i, raw in enumerate(lines):
        s = raw.strip()
        if not (s.startswith("./configure") or s.startswith("../configure")
                or re.match(r"^[A-Za-z_][A-Za-z0-9_]*=.*\s+(?:\.\./|\./)?configure\b", s)):
            continue
        parts = []
        j = i
        while True:
            cur = lines[j].strip()
            continued = cur.endswith("\\")
            parts.append(cur[:-1].strip() if continued else cur)
            if not continued or j + 1 >= len(lines):
                break
            j += 1
        joined = " ".join(p for p in parts if p)
        m = re.search(r"(?:^|\s)((?:\.\./|\./)?configure)\b", joined)
        if not m:
            return "", ""
        env = joined[:m.start()].strip()
        flags = joined[m.end():].strip()
        flags = re.sub(r"\s+", " ", flags).strip()
        return env, flags
    return "", ""


def R(heading, name, version, source, desc, deps="", **kw):
    env, flags = extract_configure(heading)
    d = {
        "heading": heading,
        "NAME": name,
        "VERSION": version,
        "SOURCE": source,
        "DEPS": deps,
        "DESC": desc,
        "BUILD_SYSTEM": kw.pop("system", "auto"),
        "CONFIGURE_ENV": kw.pop("env", env),
        "CONFIGURE_FLAGS": kw.pop("flags", flags),
        "NOTES": kw.pop("notes", ""),
    }
    alias = {
        "build_dir": "BUILD_DIR",
        "build_out": "BUILD_OUT_DIR",
        "patches": "PATCHES",
        "configure": "CONFIGURE",
        "pre_configure": "PRE_CONFIGURE",
        "configure_cmd": "CONFIGURE_CMD",
        "post_configure": "POST_CONFIGURE",
        "build_flags": "BUILD_FLAGS",
        "makeflags": "MAKEFLAGS",
        "install_flags": "INSTALL_FLAGS",
        "make_target": "MAKE_TARGET",
        "install_target": "INSTALL_TARGET",
        "meson_dir": "MESON_BUILD_DIR",
        "cmake_dir": "CMAKE_BUILD_DIR",
        "py_package": "PY_PACKAGE",
        "custom_build": "CUSTOM_BUILD",
        "custom_install": "CUSTOM_INSTALL",
    }
    for key, value in kw.items():
        d[alias.get(key, key)] = value
    return d


RECIPES = [
    R("Man-pages-6.15", "man-pages", "6.15", "man-pages-6.15.tar.xz",
      "Páginas de manual do Linux", system="make", configure="no",
      flags="", makeflags="-R", install_flags="GIT=false prefix=/usr"),

    R("Iana-Etc-20250807", "iana-etc", "20250807", "iana-etc-20250807.tar.gz",
      "Arquivos /etc/services e /etc/protocols", system="custom", configure="no",
      flags="", custom_build="true",
      custom_install='install -vDm644 services "$STAGE/etc/services" && '
                     'install -vDm644 protocols "$STAGE/etc/protocols"'),

    R("Glibc-2.42", "glibc", "2.42", "glibc-2.42.tar.xz",
      "Biblioteca C padrão", deps="linux-headers",
      patches="glibc-2.42-fhs-1.patch", build_out="build",
      pre_configure='mkdir -p "$WORK/build"; echo "rootsbindir=/usr/sbin" > "$WORK/build/configparms"',
      post_configure="sed '/test-installation/s@$(PERL)@echo not running@' -i Makefile"),

    R("Zlib-1.3.1", "zlib", "1.3.1", "zlib-1.3.1.tar.gz",
      "Biblioteca de compressão zlib"),

    R("Bzip2-1.0.8", "bzip2", "1.0.8", "bzip2-1.0.8.tar.gz",
      "Compressor bzip2", system="custom", configure="no", flags="",
      patches="bzip2-1.0.8-install_docs-1.patch",
      pre_configure='sed -i "s@(PREFIX)/man@(PREFIX)/share/man@g" Makefile',
      custom_build="sed -i 's@\\(ln -s -f \\)\\$(PREFIX)/bin/@\\1@' Makefile; "
                   "make -f Makefile-libbz2_so && mkdir -p \\\"$WORK/so\\\" && "
                   "cp -av libbz2.so.* bzip2-shared \\\"$WORK/so/\\\" && "
                   "make clean && make",
      custom_install='make PREFIX=/usr DESTDIR="$STAGE" install; '
                     'cp -av "$WORK/so"/libbz2.so.* "$STAGE/usr/lib/"; '
                     'ln -sfv libbz2.so.1.0.8 "$STAGE/usr/lib/libbz2.so"; '
                     'cp -v "$WORK/so/bzip2-shared" "$STAGE/usr/bin/bzip2"; '
                     'rm -fv "$STAGE/usr/lib/libbz2.a"'),

    R("Xz-5.8.1", "xz", "5.8.1", "xz-5.8.1.tar.xz",
      "Compressor XZ"),

    R("Lz4-1.10.0", "lz4", "1.10.0", "lz4-1.10.0.tar.gz",
      "Compressor LZ4", configure="no",
      build_flags="BUILD_STATIC=no PREFIX=/usr",
      install_flags="BUILD_STATIC=no PREFIX=/usr"),

    R("Zstd-1.5.7", "zstd", "1.5.7", "zstd-1.5.7.tar.gz",
      "Compressor Zstandard", configure="no",
      build_flags="prefix=/usr", install_flags="prefix=/usr"),

    R("File-5.46", "file", "5.46", "file-5.46.tar.gz",
      "Identificação de tipos de arquivo",
      flags="--prefix=/usr --disable-shared"),

    R("Readline-8.3", "readline", "8.3", "readline-8.3.tar.gz",
      "Biblioteca de edição de linha", build_flags="SHLIB_LIBS=-lncursesw",
      pre_configure="sed -i '/MV.*old/d' Makefile.in && "
                    "sed -i '/{OLDSUFF}/c:' support/shlib-install && "
                    "sed -i 's/-Wl,-rpath,[^ ]*//' support/shobj-conf",
      notes="Documentação opcional: use readline-8.3-docs tarball separadamente."),

    R("M4-1.4.20", "m4", "1.4.20", "m4-1.4.20.tar.xz",
      "Processador de macros"),

    R("Bc-7.0.3", "bc", "7.0.3", "bc-7.0.3.tar.xz",
      "Calculadora arbitrária", env="CC='gcc -std=c99'",
      flags="--prefix=/usr -G -O3 -r"),

    R("Flex-2.6.4", "flex", "2.6.4", "flex-2.6.4.tar.gz",
      "Gerador de analisadores léxicos"),

    R("Tcl-8.6.16", "tcl", "8.6.16", "tcl8.6.16-src.tar.gz",
      "Linguagem Tcl", build_dir="unix",
      install_target="install install-private-headers",
      notes="install-private-headers obrigatorio para o configure do Expect; paginas HTML opcionais."),

    R("Expect-5.45.4", "expect", "5.45.4", "expect5.45.4.tar.gz",
      "Automatização de aplicações interativas", deps="tcl",
      patches="expect-5.45.4-gcc15-1.patch"),

    R("DejaGNU-1.6.3", "dejagnu", "1.6.3", "dejagnu-1.6.3.tar.gz",
      "Framework de testes", deps="expect tcl", build_out="build"),

    R("Pkgconf-2.5.1", "pkgconf", "2.5.1", "pkgconf-2.5.1.tar.xz",
      "Gerenciador de metadados de bibliotecas"),

    R("Binutils-2.45", "binutils", "2.45", "binutils-2.45.tar.xz",
      "Ferramentas binárias GNU", build_out="build",
      install_flags="docdir=/usr/share/doc/binutils-2.45"),

    R("GMP-6.3.0", "gmp", "6.3.0", "gmp-6.3.0.tar.xz",
      "Biblioteca de aritmética de precisão arbitrária", env="",
      pre_configure="sed -i '/long long t1;/,+1s/()/(...)/' configure",
      flags="--prefix=/usr --enable-cxx --disable-static "
            "--docdir=/usr/share/doc/gmp-6.3.0"),

    R("MPFR-4.2.2", "mpfr", "4.2.2", "mpfr-4.2.2.tar.xz",
      "Biblioteca de aritmética de ponto flutuante", deps="gmp"),

    R("MPC-1.3.1", "mpc", "1.3.1", "mpc-1.3.1.tar.gz",
      "Biblioteca de aritmética complexa", deps="gmp mpfr"),

    R("Attr-2.5.2", "attr", "2.5.2", "attr-2.5.2.tar.gz",
      "Utilitários de atributos estendidos"),

    R("Acl-2.3.2", "acl", "2.3.2", "acl-2.3.2.tar.xz",
      "Utilitários de listas de controle de acesso", deps="attr"),

    R("Libcap-2.76", "libcap", "2.76", "libcap-2.76.tar.xz",
      "Biblioteca de capacidades POSIX", configure="no", flags="",
      pre_configure="sed -i '/install -m.*STA/d' libcap/Makefile",
      build_flags="prefix=/usr lib=lib", install_flags="prefix=/usr lib=lib"),

    R("Libxcrypt-4.4.38", "libxcrypt", "4.4.38", "libxcrypt-4.4.38.tar.xz",
      "Biblioteca de funções de criptografia de senha"),

    R("Shadow-4.18.0", "shadow", "4.18.0", "shadow-4.18.0.tar.xz",
      "Utilitários de contas e senhas", deps="libxcrypt",
      pre_configure="sed -i 's/groups$(EXEEXT) //' src/Makefile.in",
      install_flags="exec_prefix=/usr",
      notes="Instalar man pages com 'make -C man install-man' manualmente."),

    R("GCC-15.2.0", "gcc", "15.2.0", "gcc-15.2.0.tar.xz",
      "Compilador GNU C/C++", deps="gmp mpfr mpc", build_out="build",
      pre_configure="sed -e '/m64=/s/lib64/lib/' -i.orig gcc/config/i386/t-linux64",
      post_configure="sed -e '/cpython/d' -i ../gcc/testsuite/gcc.dg/plugin/plugin.exp",
      notes="Requer gmp/mpfr/mpc já instalados; não gerencia toolchain de Capítulo 5."),

    R("Ncurses-6.5-20250809", "ncurses", "6.5-20250809", "ncurses-6.5-20250809.tgz",
      "Biblioteca de interface de terminal",
      notes="LFS faz duas passadas de configure; esta receita usa a passada final."),

    R("Sed-4.9", "sed", "4.9", "sed-4.9.tar.xz",
      "Editor de fluxo"),

    R("Psmisc-23.7", "psmisc", "23.7", "psmisc-23.7.tar.xz",
      "Utilitários de processos"),

    R("Gettext-0.26", "gettext", "0.26", "gettext-0.26.tar.xz",
      "Internacionalização e localização"),

    R("Bison-3.8.2", "bison", "3.8.2", "bison-3.8.2.tar.xz",
      "Gerador de analisadores sintáticos"),

    R("Grep-3.12", "grep", "3.12", "grep-3.12.tar.xz",
      "Busca de texto", pre_configure='sed -i "s/echo/#echo/" src/egrep.sh'),

    R("Bash-5.3", "bash", "5.3", "bash-5.3.tar.gz",
      "Shell Bourne Again", deps="readline"),

    R("Libtool-2.5.4", "libtool", "2.5.4", "libtool-2.5.4.tar.xz",
      "Biblioteca de suporte a bibliotecas compartilhadas"),

    R("GDBM-1.26", "gdbm", "1.26", "gdbm-1.26.tar.gz",
      "Biblioteca de banco de dados GNU"),

    R("Gperf-3.3", "gperf", "3.3", "gperf-3.3.tar.gz",
      "Gerador de funções hash perfeitas"),

    R("Expat-2.7.1", "expat", "2.7.1", "expat-2.7.1.tar.xz",
      "Biblioteca de parser XML"),

    R("Inetutils-2.6", "inetutils", "2.6", "inetutils-2.6.tar.xz",
      "Utilitários de rede",
      pre_configure="sed -i 's/def HAVE_TERMCAP_TGETENT/ 1/' telnet/telnet.c"),

    R("Less-679", "less", "679", "less-679.tar.gz",
      "Paginador de texto"),

    R("Perl-5.42.0", "perl", "5.42.0", "perl-5.42.0.tar.xz",
      "Linguagem Perl", env="BUILD_ZLIB=False BUILD_BZIP2=0",
      configure_cmd="sh Configure",
      flags='-D prefix=/usr -D vendorprefix=/usr '
            '-D privlib=/usr/lib/perl5/5.42/core_perl '
            '-D archlib=/usr/lib/perl5/5.42/core_perl '
            '-D sitelib=/usr/lib/perl5/5.42/site_perl '
            '-D sitearch=/usr/lib/perl5/5.42/site_perl '
            '-D vendorlib=/usr/lib/perl5/5.42/vendor_perl '
            '-D vendorarch=/usr/lib/perl5/5.42/vendor_perl '
            '-D man1dir=/usr/share/man/man1 -D man3dir=/usr/share/man/man3 '
            '-D pager="/usr/bin/less -isR" -D useshrplib -D usethreads'),

    R("XML::Parser-2.47", "xml-parser", "2.47", "XML-Parser-2.47.tar.gz",
      "Módulo XML::Parser para Perl", deps="perl expat", system="custom",
      configure="no", flags="",
      custom_build='perl Makefile.PL PREFIX=/usr && make',
      custom_install='make DESTDIR="$STAGE" install'),

    R("Intltool-0.51.0", "intltool", "0.51.0", "intltool-0.51.0.tar.gz",
      "Ferramentas de internacionalização", deps="perl",
      pre_configure="sed -i 's:\\\\\\${:\\\\\\$\\\\{:' intltool-update.in"),

    R("Autoconf-2.72", "autoconf", "2.72", "autoconf-2.72.tar.xz",
      "Gerador de scripts configure", deps="perl m4"),

    R("Automake-1.18.1", "automake", "1.18.1", "automake-1.18.1.tar.xz",
      "Gerador de Makefiles", deps="autoconf"),

    R("OpenSSL-3.5.2", "openssl", "3.5.2", "openssl-3.5.2.tar.gz",
      "Biblioteca SSL/TLS", configure_cmd="./config",
      flags="--prefix=/usr --openssldir=/etc/ssl --libdir=lib shared zlib-dynamic",
      post_configure="sed -i '/INSTALL_LIBS/s/libcrypto.a libssl.a//' Makefile",
      install_flags="MANSUFFIX=ssl"),

    R("Libelf from Elfutils-0.193", "libelf", "0.193", "elfutils-0.193.tar.bz2",
      "Biblioteca de acesso a arquivos ELF", deps="zlib",
      install_target="-C libelf install"),

    R("Libffi-3.5.2", "libffi", "3.5.2", "libffi-3.5.2.tar.gz",
      "Biblioteca de interface de chamada de função"),

    R("Python-3.13.7", "python", "3.13.7", "Python-3.13.7.tar.xz",
      "Interpretador Python 3", notes="Páginas HTML opcionais em tarball separado."),

    R("Flit-Core-3.12.0", "flit-core", "3.12.0", "flit_core-3.12.0.tar.gz",
      "Backend de build Python flit_core", deps="python",
      system="python", py_package="flit_core", flags=""),

    R("Packaging-25.0", "packaging", "25.0", "packaging-25.0.tar.gz",
      "Biblioteca Python de versionamento/pacotes", deps="python flit-core",
      system="python", py_package="packaging", flags=""),

    R("Wheel-0.46.1", "wheel", "0.46.1", "wheel-0.46.1.tar.gz",
      "Ferramenta de build de wheels Python", deps="python flit-core",
      system="python", py_package="wheel", flags=""),

    R("Setuptools-80.9.0", "setuptools", "80.9.0", "setuptools-80.9.0.tar.gz",
      "Ferramenta de build/distribuição Python", deps="python",
      system="python", py_package="setuptools", flags=""),

    R("Ninja-1.13.1", "ninja", "1.13.1", "ninja-1.13.1.tar.gz",
      "Ferramenta de build ninja", deps="python", system="custom",
      configure="no", flags="",
      custom_build="python3 configure.py --bootstrap",
      custom_install='install -vDm755 ninja "$STAGE/usr/bin/ninja"; '
                     'install -vDm644 misc/bash-completion "$STAGE/usr/share/bash-completion/completions/ninja"; '
                     'install -vDm644 misc/zsh-completion "$STAGE/usr/share/zsh/site-functions/_ninja"'),

    R("Meson-1.8.3", "meson", "1.8.3", "meson-1.8.3.tar.gz",
      "Sistema de build Meson", deps="python ninja flit-core packaging",
      system="python", py_package="meson", flags=""),

    R("Kmod-34.2", "kmod", "34.2", "kmod-34.2.tar.xz",
      "Utilitários de módulos do kernel", deps="meson ninja zlib",
      system="meson", meson_dir="build", configure="yes",
      flags="--prefix=/usr --buildtype=release -Dmanpages=false"),

    R("Coreutils-9.7", "coreutils", "9.7", "coreutils-9.7.tar.xz",
      "Utilitários GNU básicos", deps="attr acl",
      patches="coreutils-9.7-upstream_fix-1.patch coreutils-9.7-i18n-1.patch",
      pre_configure="autoreconf -fv && automake -af"),

    R("Diffutils-3.12", "diffutils", "3.12", "diffutils-3.12.tar.xz",
      "Utilitários diff/cmp"),

    R("Gawk-5.3.2", "gawk", "5.3.2", "gawk-5.3.2.tar.xz",
      "Processador GNU AWK", pre_configure="sed -i 's/extras//' Makefile.in"),

    R("Findutils-4.10.0", "findutils", "4.10.0", "findutils-4.10.0.tar.xz",
      "Utilitários find/locate"),

    R("Groff-1.23.0", "groff", "1.23.0", "groff-1.23.0.tar.gz",
      "Sistema de formatação de documentos", env="PAGE=A4"),

    R("GRUB-2.12", "grub", "2.12", "grub-2.12.tar.xz",
      "Bootloader GRUB", deps="gettext bison",
      pre_configure="echo depends bli part_gpt > grub-core/extra_deps.lst",
      notes="Instalação no ESP (grub-install/grub-mkconfig) é manual; kpkg apenas instala arquivos."),

    R("Gzip-1.14", "gzip", "1.14", "gzip-1.14.tar.xz",
      "Compressor gzip"),

    R("IPRoute2-6.16.0", "iproute2", "6.16.0", "iproute2-6.16.0.tar.xz",
      "Utilitários de rede iproute2", configure="no", flags="",
      pre_configure="sed -i /ARPD/d Makefile",
      build_flags="NETNS_RUN_DIR=/run/netns",
      install_flags="SBINDIR=/usr/sbin"),

    R("Kbd-2.8.0", "kbd", "2.8.0", "kbd-2.8.0.tar.xz",
      "Utilitários de console e teclado", deps="meson ninja",
      patches="kbd-2.8.0-backspace-1.patch",
      pre_configure="sed -i '/RESIZECONS_PROGS=/s/yes/no/' configure && "
                    "sed -i 's/resizecons.8 //' docs/man/man8/Makefile.in"),

    R("Libpipeline-1.5.8", "libpipeline", "1.5.8", "libpipeline-1.5.8.tar.gz",
      "Biblioteca de pipelines"),

    R("Make-4.4.1", "make", "4.4.1", "make-4.4.1.tar.gz",
      "Ferramenta GNU make"),

    R("Patch-2.8", "patch", "2.8", "patch-2.8.tar.xz",
      "Aplicação de patches"),

    R("Tar-1.35", "tar", "1.35", "tar-1.35.tar.xz",
      "Arquivador tar"),

    R("Texinfo-7.2", "texinfo", "7.2", "texinfo-7.2.tar.xz",
      "Sistema de documentação GNU",
      pre_configure="sed 's/! $output_file eq/$output_file ne/' -i tp/Texinfo/Convert/*.pm"),

    R("Vim-9.1.1629", "vim", "9.1.1629", "vim-9.1.1629.tar.gz",
      "Editor vi melhorado",
      pre_configure="echo '#define SYS_VIMRC_FILE \"/etc/vimrc\"' >> src/feature.h && "
                    "sed '/test_plugin_glvs/d' -i src/testdir/Make_all.mak"),

    R("MarkupSafe-3.0.2", "markupsafe", "3.0.2", "markupsafe-3.0.2.tar.gz",
      "Biblioteca Python de escape de HTML", deps="python",
      system="python", py_package="MarkupSafe", flags=""),

    R("Jinja2-3.1.6", "jinja2", "3.1.6", "jinja2-3.1.6.tar.gz",
      "Motor de templates Python", deps="python markupsafe",
      system="python", py_package="Jinja2", flags=""),

    R("Udev from Systemd-257.8", "udev", "257.8", "systemd-257.8.tar.gz",
      "Gerenciador de dispositivos udev", deps="meson ninja libcap",
      system="custom", build_out="build", configure="yes", flags="",
      custom_build='mkdir -p build; cd build; '
                   'meson setup --prefix=/usr --buildtype=release -Dmode=release '
                   '-Ddev-kvm-mode=0660 -Dlink-udev-shared=false '
                   '-Dlogind=false -Dvconsole=false .. && '
                   'udev_helpers=$(grep "\'name\' :" ../src/udev/meson.build | '
                   'awk \'{print $3}\' | tr -d ",\'" | grep -v udevadm) && '
                   'ninja udevadm systemd-hwdb '
                   '$(ninja -n | grep -Eo \'(src/(lib)?udev|rules.d|hwdb.d)/[^ ]*\') '
                   '$(realpath libudev.so --relative-to .) $udev_helpers',
      custom_install='cd build; '
                     'udev_helpers=$(grep "\'name\' :" ../src/udev/meson.build | '
                     'awk \'{print $3}\' | tr -d ",\'" | grep -v udevadm); '
                     'install -vm755 -d "$STAGE/usr/lib/udev"/{hwdb.d,rules.d,network} '
                     '"$STAGE/etc/udev"/{hwdb.d,rules.d,network} "$STAGE/usr/lib/pkgconfig" '
                     '"$STAGE/usr/share/pkgconfig" "$STAGE/usr/sbin"; '
                     'install -vm755 udevadm "$STAGE/usr/bin/"; '
                     'install -vm755 systemd-hwdb "$STAGE/usr/bin/udev-hwdb"; '
                     'ln -svfn ../bin/udevadm "$STAGE/usr/sbin/udevd"; '
                     'cp -av libudev.so{,*[0-9]} "$STAGE/usr/lib/"; '
                     'install -vm644 ../src/libudev/libudev.h "$STAGE/usr/include/"; '
                     'install -vm644 src/libudev/*.pc "$STAGE/usr/lib/pkgconfig/"; '
                     'install -vm644 src/udev/*.pc "$STAGE/usr/share/pkgconfig/"; '
                     'install -vm644 ../src/udev/udev.conf "$STAGE/etc/udev/"; '
                     'install -vm644 rules.d/* ../rules.d/README "$STAGE/usr/lib/udev/rules.d/"; '
                     'install -vm644 $(find ../rules.d/*.rules -not -name \'*power-switch*\') '
                     '"$STAGE/usr/lib/udev/rules.d/"; '
                     'install -vm644 hwdb.d/* ../hwdb.d/{*.hwdb,README} "$STAGE/usr/lib/udev/hwdb.d/"; '
                     'install -vm755 $udev_helpers "$STAGE/usr/lib/udev"; '
                     'install -vm644 ../network/99-default.link "$STAGE/usr/lib/udev/network"; '
                     'tar -xf /sources/udev-lfs-20230818.tar.xz -C .; '
                     'make -f udev-lfs-20230818/Makefile.lfs DESTDIR="$STAGE" install',
      notes="Páginas man de /sources/systemd-man-pages-257.8.tar.xz e udevadm hwdb update são manuais."),

    R("Man-DB-2.13.1", "man-db", "2.13.1", "man-db-2.13.1.tar.xz",
      "Visualizador de páginas de manual", deps="groff libpipeline"),

    R("Procps-ng-4.0.5", "procps-ng", "4.0.5", "procps-ng-4.0.5.tar.xz",
      "Utilitários de processos /proc"),

    R("Util-linux-2.41.1", "util-linux", "2.41.1", "util-linux-2.41.1.tar.xz",
      "Utilitários de sistema"),

    R("E2fsprogs-1.47.3", "e2fsprogs", "1.47.3", "e2fsprogs-1.47.3.tar.gz",
      "Utilitários de sistemas de arquivos ext", build_out="build"),

    R("Sysklogd-2.7.2", "sysklogd", "2.7.2", "sysklogd-2.7.2.tar.gz",
      "Serviço de log do sistema"),

    R("SysVinit-3.14", "sysvinit", "3.14", "sysvinit-3.14.tar.xz",
      "Inicialização SysV", patches="sysvinit-3.14-consolidated-1.patch"),
]

FIELD_ORDER = [
    "NAME", "VERSION", "SOURCE", "DEPS", "DESC", "BUILD_SYSTEM",
    "BUILD_DIR", "BUILD_OUT_DIR", "PATCHES", "CONFIGURE", "PRE_CONFIGURE",
    "CONFIGURE_CMD", "POST_CONFIGURE", "CONFIGURE_ENV", "CONFIGURE_FLAGS",
    "BUILD_FLAGS", "MAKEFLAGS", "INSTALL_FLAGS", "MAKE_TARGET",
    "INSTALL_TARGET", "MESON_BUILD_DIR", "CMAKE_BUILD_DIR", "PY_PACKAGE",
    "CUSTOM_BUILD", "CUSTOM_INSTALL", "NOTES",
]

QUOTED = {
    "DEPS", "DESC", "CONFIGURE_ENV", "CONFIGURE_FLAGS", "BUILD_FLAGS",
    "MAKEFLAGS", "INSTALL_FLAGS", "MAKE_TARGET", "INSTALL_TARGET", "PATCHES",
    "CUSTOM_BUILD", "CUSTOM_INSTALL", "PRE_CONFIGURE", "CONFIGURE_CMD",
    "POST_CONFIGURE", "NOTES",
}


def render(d):
    rec = dict(d)
    rec["CONFIGURE"] = "no" if rec.get("configure") == "no" else ""
    rec.setdefault("CONFIGURE", "")
    lines = []
    for key in FIELD_ORDER:
        val = rec.get(key, "")
        if val == "" or val is None:
            continue
        val = str(val)
        if key in ("CUSTOM_BUILD", "CUSTOM_INSTALL", "PRE_CONFIGURE",
                   "CONFIGURE_CMD", "POST_CONFIGURE", "CONFIGURE_FLAGS") and " " in val:
            # aspas internas precisam chegar literais ao bash -c do kpkg
            val = '"' + val + '"'
        elif key in QUOTED and (" " in val or key in ("CONFIGURE_FLAGS", "DEPS", "DESC", "NOTES")):
            val = '"' + val.replace('"', '\\"') + '"'
        lines.append(f"{key}={val}")
    return "\n".join(lines) + "\n"


os.makedirs(OUT, exist_ok=True)
for d in RECIPES:
    path = os.path.join(OUT, d["NAME"] + ".txt")
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(render(d))

with open(os.path.join(OUT, "ORDER.txt"), "w", encoding="utf-8") as fh:
    fh.write("\n".join(d["NAME"] for d in RECIPES) + "\n")

readme = """Receitas do Capítulo 8 do LFS 12.4 (80 pacotes).
Geradas automaticamente por gen-ch8-recipes.py.
NAO iniciam o Capítulo 8: apenas arquivos .txt em /sources/kluan-pkgs/recipes-ch8/.
Use 'kpkg sync' ou copie para recipes/ quando decidir instalar algum pacote.
GRUB e kernel continuam manuais conforme a política do kpkg.
"""
with open(os.path.join(OUT, "README.txt"), "w", encoding="utf-8") as fh:
    fh.write(readme)

print(f"receitas geradas: {len(RECIPES)} em {OUT}")
