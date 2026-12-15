#!/bin/bash
# kpkg — gerenciador de pacotes em shell puro, source-based.
# Uso restrito ao chroot/LFS. Não resolve dependências: apenas avisa.
# Não gerencia kernel nem bootloader: isso é manual.
set -u

CONF=/etc/kluan-pkg.conf.txt
MARKER=/etc/kluan-pkg-chroot.txt

[ -f "$MARKER" ] || {
    echo "ERRO: kpkg deve ser usado somente dentro do chroot/LFS" >&2
    exit 1
}
[ -r "$CONF" ] || {
    echo "ERRO: $CONF não encontrado" >&2
    exit 1
}

# Padrões; o arquivo de configuração .txt sobrescreve estes valores.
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
PORTAGE_LOGS=0
PORTAGE_LOG_DIR=/var/log/kluan-pkg/portage
BUILD_LOG=

while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in ''|'#'*) continue ;; esac
    key=${line%%=*}
    val=${line#*=}
    case "$key" in
        DB_FILE)      DB_FILE=$val ;;
        FILES_DIR)    FILES_DIR=$val ;;
        LOG_FILE)     LOG_FILE=$val ;;
        DEPS_FILE)    DEPS_FILE=$val ;;
        TMP_DIR)      TMP_DIR=$val ;;
        RECIPE_DIR)   RECIPE_DIR=$val ;;
        SOURCE_DIR)   SOURCE_DIR=$val ;;
        FLAGS_DIR)    FLAGS_DIR=$val ;;
        PATCH_DIR)    PATCH_DIR=$val ;;
        INCOMING_DIR) INCOMING_DIR=$val ;;
        PORTAGE_LOGS) PORTAGE_LOGS=$val ;;
        PORTAGE_LOG_DIR) PORTAGE_LOG_DIR=$val ;;
    esac
done < "$CONF"

mkdir -p "$FILES_DIR" "$(dirname "$DB_FILE")" "$(dirname "$LOG_FILE")" \
         "$TMP_DIR" "$RECIPE_DIR" "$SOURCE_DIR" "$FLAGS_DIR" "$PATCH_DIR" \
         "$INCOMING_DIR"
[ -f "$DB_FILE" ]   || : > "$DB_FILE"
[ -f "$DEPS_FILE" ] || : > "$DEPS_FILE"

log()  { printf '%s %s\n' "$(date '+%F %T')" "$*" >> "$LOG_FILE"; }
warn() { echo "AVISO: $*" >&2; log "AVISO: $*"; }
die()  { echo "ERRO: $*" >&2; log "ERRO: $*"; exit 1; }

# Logs opcionais no estilo Portage/emerge: desligados por padrão.
# Ative com PORTAGE_LOGS=1 no .txt ou KPKG_PORTAGE_LOGS=1 no ambiente.
portage_enabled() {
    case "${KPKG_PORTAGE_LOGS:-$PORTAGE_LOGS}" in
        1|yes|true) return 0 ;;
        *) return 1 ;;
    esac
}

phase() {
    [ -n "$BUILD_LOG" ] || return 0
    printf '>>> %s\n' "$*" | tee -a "$BUILD_LOG"
}

run_in_logged() {
    dir=$1; shift
    if [ -n "$BUILD_LOG" ]; then
        (cd "$dir" && "$@") 2>&1 | tee -a "$BUILD_LOG"
        return "${PIPESTATUS[0]}"
    fi
    (cd "$dir" && "$@")
}

lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

have_cmd() {
    command -v "$1" >/dev/null 2>&1
}

has_makefile() {
    [ -f "$1/Makefile" ] || [ -f "$1/GNUmakefile" ] || [ -f "$1/makefile" ]
}

# make é obrigatório; custom/ninja/meson/cmake/python/cargo/go são opcionais e só entram em uso se instalados.
require_make() {
    have_cmd make || die "make não encontrado: make é obrigatório no LFS"
}

backend_missing_cmd() {
    case "$1" in
        custom) : ;;
        ninja) have_cmd ninja || echo ninja ;;
        meson) have_cmd meson || echo meson; have_cmd ninja || echo ninja ;;
        cmake) have_cmd cmake || echo cmake ;;
        python)
            have_cmd python3 || echo python3
            python3 -m pip --version >/dev/null 2>&1 || echo pip ;;
        cargo) have_cmd cargo || echo cargo ;;
        go)    have_cmd go    || echo go ;;
    esac
}

is_kernel_pkg() {
    case "$(lower "$1")" in
        linux|linux-*|kernel|kernel-*|linux-image*|linux-headers*|kernel-image*|grub|grub-*)
            return 0 ;;
    esac
    return 1
}

db_has()   { awk -F'|' -v n="$1" '$1 == n { f = 1 } END { exit !f }' "$DB_FILE"; }
db_field() { awk -F'|' -v n="$1" -v f="$2" '$1 == n { print $f; exit }' "$DB_FILE"; }
db_add()   { printf '%s|%s|%s|%s|%s\n' "$1" "$2" "$3" "$4" "$5" >> "$DB_FILE"; }
db_del()   {
    awk -F'|' -v n="$1" '$1 != n' "$DB_FILE" > "$DB_FILE.tmp" &&
        mv -f "$DB_FILE.tmp" "$DB_FILE"
}

get_field() {
    grep -m1 "^$1=" "$2" 2>/dev/null \
        | cut -d= -f2- \
        | sed -e 's/^"//' -e 's/"$//'
}

find_pkginfo() {
    find "$1" -type f \( -name PKGINFO -o -name PKGINFO.txt \) -print -quit 2>/dev/null
}

warn_deps() {
    pkg=$1
    deps=$2
    for dep in $deps; do
        db_has "$dep" || warn "dependência '$dep' não instalada (não resolvida automaticamente)"
    done
    if [ -f "$DEPS_FILE" ]; then
        mapped=$(awk -F: -v p="$pkg" '$1 == p { sub(/^[[:space:]]*/, "", $2); print $2 }' "$DEPS_FILE")
        for dep in $mapped; do
            db_has "$dep" || warn "dependência '$dep' (de $DEPS_FILE) não instalada"
        done
    fi
}

append_flags_file() {
    file=$1
    [ -f "$file" ] || return 0
    while IFS= read -r l || [ -n "$l" ]; do
        case "$l" in ''|'#'*) continue ;; esac
        CONF_FLAGS="$CONF_FLAGS $l"
    done < "$file"
}

install_tree() {
    root=$1
    name=$2
    version=$3
    origin=$4
    deps=$5

    [ -d "$root" ] || die "árvore de instalação não encontrada: $root"

    # cp comum trunca arquivos em uso (ex.: libc.so.6) e mata o proprio
    # chroot com SIGBUS. --remove-destination desliga o inode antigo antes
    # de criar o novo; /bin, /lib e /sbin (symlinks para usr/*) sao
    # tratados como diretorios de destino, nao substituidos.
    for entry in "$root"/* "$root"/.[!.]* "$root"/..?*; do
        [ -e "$entry" ] || continue
        base=$(basename "$entry")
        dest="/$base"
        if [ -d "$entry" ]; then
            [ -d "$dest" ] || mkdir -p "$dest"
            cp -a --remove-destination "$entry"/. "$dest"/ \
                || die "falha ao copiar $base para /"
        else
            cp -a --remove-destination "$entry" "$dest" \
                || die "falha ao copiar $base para /"
        fi
    done

    ( cd "$root" && find . \( -type f -o -type l \) -printf '%P\n' 2>/dev/null ) \
        | sort > "$FILES_DIR/$name.txt"

    db_add "$name" "${version:-0}" "$(date '+%F %T')" "$origin" "$deps"
    log "INSTALADO $name ${version:-0} ($origin)"
}

# ----------------------- pacote pronto (.tar) -----------------------
cmd_install() {
    archive=$1
    [ -f "$archive" ] || die "arquivo não encontrado: $archive"
    case "$archive" in
        *.tar|*.tar.gz|*.tgz|*.tar.xz|*.tar.bz2) ;;
        *) die "formato não reconhecido (use .tar, .tar.gz, .tgz, .tar.xz ou .tar.bz2)" ;;
    esac

    tmp=$(mktemp -d "$TMP_DIR/install.XXXXXX") || die "falha ao criar temporário"
    tar -xf "$archive" -C "$tmp" || die "falha ao extrair $archive"

    pkginfo=$(find_pkginfo "$tmp")
    [ -n "$pkginfo" ] || die "arquivo sem PKGINFO ou PKGINFO.txt"

    name=$(get_field NAME "$pkginfo")
    version=$(get_field VERSION "$pkginfo")
    deps=$(get_field DEPS "$pkginfo")
    desc=$(get_field DESC "$pkginfo")
    [ -n "$name" ] || die "PKGINFO sem NAME"

    is_kernel_pkg "$name" && die "kernel é manual; kpkg não instala/remove '$name'"
    db_has "$name" && die "pacote '$name' já está instalado (use remove antes)"

    warn_deps "$name" "$deps"

    base=$(dirname "$pkginfo")
    root="$base/root"
    [ -d "$root" ] || die "arquivo sem diretório root/"

    install_tree "$root" "$name" "$version" "$archive" "$deps"

    # Passos pós-instalação declarados na receita (via PKGINFO), executados
    # dentro do chroot depois de instalar os arquivos e registrar no banco.
    post_install=$(get_field POST_INSTALL "$pkginfo")
    if [ -n "$post_install" ]; then
        # POST_INSTALL so pode atuar na raiz do chroot do LFS. Marcadores
        # internos nao existem no host; se algo parecer o host, aborta.
        if [ "$(pwd -P)" != "/" ] \
           || [ ! -f /etc/kluan-pkg-chroot.txt ] \
           || [ ! -d /sources/kluan-pkgs/recipes ] \
           || [ -f /mnt/lfs/etc/kluan-pkg-chroot.txt ]; then
            die "POST_INSTALL abortado: destino nao e a raiz do chroot LFS"
        fi
        phase "Running POST_INSTALL"
        (cd / && bash -c "$post_install") || die "POST_INSTALL falhou"
    fi

    echo "Instalado: $name ${version:-0}"
    [ -n "$desc" ] && echo "Descrição: $desc"
    rm -rf "$tmp"
}

# ----------------------- build source-based -----------------------
cmd_build() {
    name=$1
    shift

    flags_file=""
    local_source=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --flags)
                [ $# -ge 2 ] || die "uso: --flags <arquivo.txt>"
                flags_file=$2; shift 2 ;;
            --source)
                [ $# -ge 2 ] || die "uso: --source <arquivo.tar.xz>"
                local_source=$2; shift 2 ;;
            *)
                die "opção desconhecida: $1 (use --flags ou --source)" ;;
        esac
    done

    is_kernel_pkg "$name" && die "kernel é manual; kpkg não compila '$name'"
    db_has "$name" && die "pacote '$name' já está instalado (use remove antes)"

    recipe="$RECIPE_DIR/$name.txt"
    [ -f "$recipe" ] || die "receita não encontrada: $recipe"

    version=$(get_field VERSION "$recipe")
    source=$(get_field SOURCE "$recipe")
    deps=$(get_field DEPS "$recipe")
    desc=$(get_field DESC "$recipe")
    build_dir=$(get_field BUILD_DIR "$recipe")
    build_out=$(get_field BUILD_OUT_DIR "$recipe")
    patches=$(get_field PATCHES "$recipe")
    make_target=$(get_field MAKE_TARGET "$recipe")
    install_target=$(get_field INSTALL_TARGET "$recipe")
    do_configure=$(lower "$(get_field CONFIGURE "$recipe")")
    configure_env=$(get_field CONFIGURE_ENV "$recipe")
    recipe_flags=$(get_field CONFIGURE_FLAGS "$recipe")
    recipe_flags_file=$(get_field CONFIGURE_FLAGS_FILE "$recipe")
    system=$(lower "$(get_field BUILD_SYSTEM "$recipe")")
    build_flags=$(get_field BUILD_FLAGS "$recipe")
    install_flags=$(get_field INSTALL_FLAGS "$recipe")
    recipe_makeflags=$(get_field MAKEFLAGS "$recipe")
    pre_configure=$(get_field PRE_CONFIGURE "$recipe")
    configure_cmd=$(get_field CONFIGURE_CMD "$recipe")
    post_configure=$(get_field POST_CONFIGURE "$recipe")
    meson_dir=$(get_field MESON_BUILD_DIR "$recipe")
    cmake_dir=$(get_field CMAKE_BUILD_DIR "$recipe")
    py_package=$(get_field PY_PACKAGE "$recipe")
    custom_build=$(get_field CUSTOM_BUILD "$recipe")
    custom_install=$(get_field CUSTOM_INSTALL "$recipe")
    go_package=$(get_field GO_PACKAGE "$recipe")
    post_install=$(get_field POST_INSTALL "$recipe")

    [ -n "$version" ] || die "receita sem VERSION"
    [ -n "$source" ] || die "receita sem SOURCE"

    if [ -n "$local_source" ]; then
        srcfile=$local_source
    else
        srcfile="$SOURCE_DIR/$source"
    fi
    [ -f "$srcfile" ] || die "fonte não encontrada: $srcfile"

    warn_deps "$name" "$deps"

    CONF_FLAGS=$recipe_flags
    [ -n "$recipe_flags_file" ] && append_flags_file "$recipe_flags_file"
    [ -n "$flags_file" ] && append_flags_file "$flags_file"
    [ -f "$FLAGS_DIR/$name.txt" ] && append_flags_file "$FLAGS_DIR/$name.txt"

    # KPKG_RESUME=1 reaproveita uma árvore já configurada/compilada e só
    # refaz o install + empacotamento. Útil após parada no meio do install.
    resume=${KPKG_RESUME:-0}
    if [ "$resume" = 1 ]; then
        work="${KPKG_WORK_DIR:-$TMP_DIR/build-$name-$version}"
        [ -d "$work" ] || die "retomada sem diretório de trabalho: $work"
        echo "RETOMANDO $name-$version em $work (sem unpack/configure/build)"
    else
        work="$TMP_DIR/build-$name-$version"
        rm -rf "$work"
        mkdir -p "$work"
    fi

    BUILD_LOG=
    if portage_enabled; then
        mkdir -p "$PORTAGE_LOG_DIR"
        BUILD_LOG="$PORTAGE_LOG_DIR/$name-$version.log"
        : > "$BUILD_LOG"
        phase "Emerging $name-$version::kluan"
        if [ "$resume" = 1 ]; then
            phase "Resuming existing build tree"
        else
            phase "Unpacking $source"
        fi
    fi

    if [ "$resume" != 1 ]; then
        tar -xf "$srcfile" -C "$work" || die "falha ao extrair $srcfile"
    fi

    srcdir=$work
    if [ -n "$build_dir" ]; then
        # BUILD_DIR pode estar na raiz do work ou dentro do diretorio
        # extraido do tar (ex.: tcl8.6.16/unix).
        if [ -d "$work/$build_dir" ]; then
            srcdir="$work/$build_dir"
        else
            found=$(find "$work" -mindepth 2 -maxdepth 3 -type d \
                    -name "$build_dir" -print -quit 2>/dev/null)
            [ -n "$found" ] && srcdir="$found"
        fi
    elif [ "$resume" = 1 ]; then
        srcdir="$work/$name-$version"
        if [ ! -d "$srcdir" ]; then
            srcdir=$(find "$work" -mindepth 1 -maxdepth 1 -type d \
                     ! -name stage ! -name package -print -quit 2>/dev/null)
        fi
    else
        first=$(find "$work" -mindepth 1 -maxdepth 1 -type d -print -quit 2>/dev/null)
        [ -n "$first" ] && srcdir=$first
    fi
    [ -d "$srcdir" ] || die "diretório de fontes não encontrado em $work"
    if [ "$resume" = 1 ]; then
        phase "Build tree pronta em $srcdir"
    else
        phase "Source unpacked in $srcdir"
    fi

    if [ "$resume" != 1 ] && [ -n "$patches" ]; then
        phase "Applying patches"
        for p in $patches; do
            pf="$PATCH_DIR/$p"
            [ -f "$pf" ] || die "patch não encontrado: $pf"
            echo "Aplicando patch: $p"
            (cd "$srcdir" && patch -Np1 -i "$pf") || die "falha ao aplicar $p"
        done
    fi

    if [ "$resume" != 1 ] && [ -n "$pre_configure" ]; then
        phase "Running PRE_CONFIGURE"
        (cd "$srcdir" && bash -c "$pre_configure") || die "PRE_CONFIGURE falhou"
    fi

    stage="$work/stage"
    if [ "$resume" = 1 ]; then
        rm -rf "$stage"
    fi
    mkdir -p "$stage"

    # make é obrigatório; custom/ninja/meson/cmake/python/cargo/go são opcionais
    # e só são usados se estiverem instalados. Caso contrário, cai para make.
    [ -z "$system" ] && system=auto
    case "$system" in
        auto|make|custom|ninja|meson|cmake|python|cargo|go) ;;
        *) die "BUILD_SYSTEM desconhecido: $system (use auto, make, custom, ninja, meson, cmake, python, cargo ou go)" ;;
    esac
    require_make

    if [ "$system" = auto ]; then
        # Só escolhe um backend opcional quando ele realmente existe no sistema.
        if [ -f "$srcdir/meson.build" ] && [ -z "$(backend_missing_cmd meson)" ]; then
            system=meson
        elif [ -f "$srcdir/Cargo.toml" ] && [ -z "$(backend_missing_cmd cargo)" ]; then
            system=cargo
        elif [ -f "$srcdir/go.mod" ] && [ -z "$(backend_missing_cmd go)" ]; then
            system=go
        elif [ -f "$srcdir/build.ninja" ] && [ -z "$(backend_missing_cmd ninja)" ]; then
            system=ninja
        elif [ -f "$srcdir/CMakeLists.txt" ] && [ -z "$(backend_missing_cmd cmake)" ]; then
            system=cmake
        elif { [ -f "$srcdir/pyproject.toml" ] || [ -f "$srcdir/setup.py" ]; } \
             && [ -z "$(backend_missing_cmd python)" ]; then
            system=python
        else
            system=make
        fi
    elif [ "$system" != make ]; then
        missing=$(backend_missing_cmd "$system")
        if [ -n "$missing" ]; then
            warn "backend '$system' não instalado ($missing); usando make (obrigatório)"
            if { [ "$system" = cmake ] || [ "$system" = python ]; } \
               && ! has_makefile "$srcdir"; then
                die "backend '$system' é necessário; não há Makefile para fallback"
            fi
            system=make
        fi
    fi

    [ -n "$meson_dir" ]  || meson_dir=build
    [ -n "$cmake_dir" ]  || cmake_dir=build
    [ -n "$py_package" ] || py_package=$(lower "$name")
    [ -n "$go_package" ] || go_package=.

    if [ "$resume" = 1 ] && [ "$system" != make ] && [ "$system" != ninja ]; then
        die "retomada suportada apenas para make/ninja (system=$system)"
    fi

    echo "=== kpkg build: $name $version ==="
    echo "Fonte: $srcfile"
    echo "Sistema: $system (make obrigatório; opcionais apenas se instalados)"
    echo "Flags configure: ${CONF_FLAGS:-<nenhuma>}"
    echo "Flags build: ${build_flags:-<nenhuma>}"
    echo "MAKEFLAGS da receita: ${recipe_makeflags:-<nenhuma>}"

    # Receitas são arquivos .txt locais de confiança; eval preserva aspas
    # dentro de valores como -D pager="/usr/bin/less -isR".
    eval "flags_arr=( $CONF_FLAGS )"
    eval "configure_env_arr=( $configure_env )"
    eval "build_arr=( $build_flags )"
    eval "makeflags_arr=( $recipe_makeflags )"
    eval "install_arr=( $install_flags )"
    eval "target_arr=( $make_target )"
    eval "install_target_arr=( $install_target )"

    case "$system" in
        custom)
            if [ -n "$custom_build" ]; then
                (cd "$srcdir" && DESTDIR="$stage" STAGE="$stage" WORK="$work" bash -c "$custom_build") \
                    || die "CUSTOM_BUILD falhou"
            fi
            [ -n "$custom_install" ] || die "receita custom sem CUSTOM_INSTALL"
            (cd "$srcdir" && DESTDIR="$stage" STAGE="$stage" WORK="$work" bash -c "$custom_install") \
                || die "CUSTOM_INSTALL falhou"
            ;;
        make|ninja)
            builddir=$srcdir
            if [ -n "$build_out" ]; then
                builddir="$srcdir/$build_out"
                mkdir -p "$builddir"
            fi
            if [ "$resume" = 1 ]; then
                echo "configure e compilação ignorados (retomada)"
            else
                if [ -n "$configure_cmd" ] && [ "$do_configure" != "no" ] && [ "$do_configure" != "0" ]; then
                    phase "Configuring source ($configure_cmd)"
                    run_in_logged "$builddir" env "${configure_env_arr[@]}" $configure_cmd "${flags_arr[@]}" \
                        || die "configure falhou"
                elif [ -f "$srcdir/configure" ] && [ "$do_configure" != "no" ] && [ "$do_configure" != "0" ]; then
                    phase "Configuring source"
                    if [ -n "$build_out" ]; then
                        run_in_logged "$builddir" env "${configure_env_arr[@]}" ../configure "${flags_arr[@]}" || die "configure falhou"
                    else
                        run_in_logged "$srcdir" env "${configure_env_arr[@]}" ./configure "${flags_arr[@]}" || die "configure falhou"
                    fi
                else
                    echo "configure ignorado (CONFIGURE=$do_configure ou sem ./configure)"
                fi
                if [ -n "$post_configure" ]; then
                    phase "Running POST_CONFIGURE"
                    (cd "$builddir" && DESTDIR="$stage" STAGE="$stage" WORK="$work" bash -c "$post_configure") \
                        || die "POST_CONFIGURE falhou"
                fi
            fi
            if [ "$system" = make ] && ! has_makefile "$builddir"; then
                die "sem Makefile em $builddir; instale ninja/meson/cmake/python/cargo/go ou forneça um Makefile"
            fi
            if [ "$resume" = 1 ]; then
                phase "Installing into image (retomada)"
            else
                phase "Compiling source in $builddir"
                if [ "$system" = ninja ]; then
                    run_in_logged "$builddir" ninja "${build_arr[@]}" || die "ninja falhou"
                else
                    if [ ${#target_arr[@]} -gt 0 ] || [ ${#build_arr[@]} -gt 0 ]; then
                        run_in_logged "$builddir" make "${makeflags_arr[@]}" "${build_arr[@]}" "${target_arr[@]}" || die "make falhou"
                    else
                        run_in_logged "$builddir" make "${makeflags_arr[@]}" || die "make falhou"
                    fi
                fi
                phase "Installing into image"
            fi
            if [ "$system" = ninja ]; then
                run_in_logged "$builddir" env DESTDIR="$stage" ninja "${install_arr[@]}" install || die "ninja install falhou"
            elif [ ${#install_target_arr[@]} -gt 0 ]; then
                run_in_logged "$builddir" make "${makeflags_arr[@]}" DESTDIR="$stage" "${install_arr[@]}" "${install_target_arr[@]}" || die "make install falhou"
            else
                run_in_logged "$builddir" make "${makeflags_arr[@]}" DESTDIR="$stage" "${install_arr[@]}" install || die "make install falhou"
            fi
            ;;
        meson)
            if [ "$do_configure" != "no" ] && [ "$do_configure" != "0" ]; then
                (cd "$srcdir" && meson setup "$meson_dir" "${flags_arr[@]}") || die "meson setup falhou"
            else
                echo "meson setup ignorado (CONFIGURE=$do_configure)"
                [ -d "$srcdir/$meson_dir" ] || die "diretório $meson_dir não existe"
            fi
            (cd "$srcdir" && ninja -C "$meson_dir" "${build_arr[@]}") || die "ninja (meson) falhou"
            (cd "$srcdir" && DESTDIR="$stage" ninja -C "$meson_dir" "${install_arr[@]}" install) || die "ninja install (meson) falhou"
            ;;
        cmake)
            mkdir -p "$srcdir/$cmake_dir"
            if [ "$do_configure" != "no" ] && [ "$do_configure" != "0" ]; then
                (cd "$srcdir/$cmake_dir" && cmake .. "${flags_arr[@]}") || die "cmake configure falhou"
            else
                [ -f "$srcdir/$cmake_dir/CMakeCache.txt" ] || die "CMakeCache.txt não encontrado em $cmake_dir"
                echo "cmake configure ignorado (CONFIGURE=$do_configure)"
            fi
            if [ -n "$make_target" ]; then
                (cd "$srcdir/$cmake_dir" && cmake --build . --target "$make_target" "${build_arr[@]}") || die "cmake build falhou"
            else
                (cd "$srcdir/$cmake_dir" && cmake --build . "${build_arr[@]}") || die "cmake build falhou"
            fi
            (cd "$srcdir/$cmake_dir" && DESTDIR="$stage" cmake --install . "${install_arr[@]}") || die "cmake install falhou"
            ;;
        python)
            missing=$(backend_missing_cmd python)
            [ -z "$missing" ] || die "backend python indisponível ($missing)"
            echo "python/pip em modo offline; wheels gerados localmente"
            dist="$work/dist"
            mkdir -p "$dist"
            python3 -m pip wheel -w "$dist" --no-cache-dir --no-build-isolation --no-deps "$srcdir" \
                || die "pip wheel falhou"
            python3 -m pip install --no-index --find-links "$dist" \
                --root "$stage" --prefix /usr "$py_package" "${install_arr[@]}" \
                || die "pip install falhou"
            ;;
        cargo)
            echo "cargo em modo offline; dependências devem estar no cache/vendored local"
            (cd "$srcdir" && CARGO_NET_OFFLINE=true cargo build --release "${build_arr[@]}") || die "cargo build falhou"
            (cd "$srcdir" && CARGO_NET_OFFLINE=true cargo install --offline --path . --root "$stage/usr" "${install_arr[@]}") || die "cargo install falhou"
            ;;
        go)
            echo "go com GOPROXY=off; módulos devem estar no cache/vendor local"
            mkdir -p "$stage/usr/bin"
            (cd "$srcdir" && env GOPROXY=off go build "${build_arr[@]}" -o "$stage/usr/bin/$name" "$go_package") || die "go build falhou"
            ;;
    esac

    phase "Packaging $name-$version"

    # Gera um pacote na pasta temporária e instala com kpkg install.
    pkgdir="$work/package"
    mkdir -p "$pkgdir/root"
    cp -a "$stage"/. "$pkgdir/root"/
    {
        printf 'NAME=%s\n' "$name"
        printf 'VERSION=%s\n' "$version"
        printf 'DEPS=%s\n' "$deps"
        printf 'DESC=%s\n' "$desc"
        [ -n "$post_install" ] && printf 'POST_INSTALL=%s\n' "$post_install"
    } > "$pkgdir/PKGINFO"

    pkgout="$TMP_DIR/packages"
    mkdir -p "$pkgout"
    pkgfile="$pkgout/$name-$version.kpkg.tar.xz"
    tar -cJf "$pkgfile" -C "$pkgdir" . || die "falha ao gerar $pkgfile"

    echo "Pacote gerado: $pkgfile"
    log "BUILD $name $version -> $pkgfile (flags: $CONF_FLAGS)"

    phase "Installing package $name-$version"
    cmd_install "$pkgfile"
    phase "Completed installing $name-$version"

    mkdir -p /var/lib/kluan-pkg/recipes
    cp -v "$recipe" "/var/lib/kluan-pkg/recipes/$name.txt"
    echo "Compilado e instalado via kpkg install: $name $version"
    [ -n "$desc" ] && echo "Descrição: $desc"
    rm -rf "$work"
}

# ----------------------- sync local -----------------------
cmd_sync() {
    incoming=${1:-$INCOMING_DIR}
    [ -d "$incoming" ] || die "diretório local não encontrado: $incoming"
    mkdir -p "$RECIPE_DIR" "$SOURCE_DIR" "$FLAGS_DIR"

    n=0
    for f in "$incoming"/*; do
        [ -f "$f" ] || continue
        base=$(basename "$f")
        case "$base" in
            *.flags.txt)
                cp -v "$f" "$FLAGS_DIR/$base"; n=$((n + 1)) ;;
            *.tar|*.tar.gz|*.tgz|*.tar.xz|*.tar.bz2)
                cp -v "$f" "$SOURCE_DIR/$base"; n=$((n + 1)) ;;
            *.txt)
                if grep -q '^NAME=' "$f"; then
                    cp -v "$f" "$RECIPE_DIR/$base"; n=$((n + 1))
                else
                    warn "ignorado (sem NAME=): $base"
                fi ;;
            *)
                warn "ignorado (tipo não reconhecido): $base" ;;
        esac
    done

    log "SYNC local de $incoming ($n arquivo(s))"
    echo "Sync concluído: $n arquivo(s) de $incoming"
}

# ----------------------- consulta/remoção -----------------------
cmd_remove() {
    name=$1
    is_kernel_pkg "$name" && die "kernel é manual; kpkg não remove '$name'"
    db_has "$name" || die "pacote '$name' não está instalado"

    list="$FILES_DIR/$name.txt"
    if [ -f "$list" ]; then
        while IFS= read -r p; do
            [ -n "$p" ] || continue
            case "$p" in /*) ;; *) p="/$p" ;; esac
            if [ -e "$p" ] || [ -L "$p" ]; then
                rm -f "$p" || warn "não foi possível remover $p"
            fi
        done < "$list"
    fi

    db_del "$name"
    rm -f "$list"
    log "REMOVIDO $name"
    echo "Removido: $name"
}

cmd_list() {
    if [ ! -s "$DB_FILE" ]; then
        echo "Nenhum pacote instalado no banco $DB_FILE"
        return 0
    fi
    printf '%-24s %-14s %-20s %s\n' 'PACOTE' 'VERSAO' 'INSTALADO' 'ORIGEM'
    awk -F'|' '{ printf "%-24s %-14s %-20s %s\n", $1, $2, $3, $4 }' "$DB_FILE"
}

cmd_info() {
    name=$1
    db_has "$name" || die "pacote '$name' não está instalado"
    echo "Pacote:     $(db_field "$name" 1)"
    echo "Versão:     $(db_field "$name" 2)"
    echo "Instalado:  $(db_field "$name" 3)"
    echo "Origem:     $(db_field "$name" 4)"
    echo "Dependências declaradas: $(db_field "$name" 5)"
    echo "Arquivos listados:"
    if [ -f "$FILES_DIR/$name.txt" ]; then
        sed 's/^/  /' "$FILES_DIR/$name.txt"
    else
        echo "  (nenhum registro)"
    fi
}

cmd_files() {
    name=$1
    db_has "$name" || die "pacote '$name' não está instalado"
    [ -f "$FILES_DIR/$name.txt" ] && cat "$FILES_DIR/$name.txt" || echo "(sem lista de arquivos)"
}

cmd_verify() {
    name=$1
    db_has "$name" || die "pacote '$name' não está instalado"
    list="$FILES_DIR/$name.txt"
    [ -f "$list" ] || die "sem lista de arquivos para '$name'"
    missing=0
    while IFS= read -r p; do
        [ -n "$p" ] || continue
        case "$p" in /*) ;; *) p="/$p" ;; esac
        if [ ! -e "$p" ] && [ ! -L "$p" ]; then
            warn "ausente: $p"
            missing=$((missing + 1))
        fi
    done < "$list"
    if [ "$missing" -eq 0 ]; then
        echo "OK: todos os arquivos registrados de '$name' estão presentes"
    else
        echo "$missing arquivo(s) ausente(s) de '$name'"
    fi
}

cmd_search() {
    grep -i -- "$1" "$DB_FILE" || echo "Nenhum pacote encontrado para '$1'"
}

cmd_help() {
    cat <<'EOF'
kpkg — gerenciador source-based em shell puro (somente no chroot/LFS)

Comandos:
  kpkg build <nome> [--flags <arquivo.txt>] [--source <tar>]
      Compila a partir de fontes locais, gera um .tar.xz em /tmp/kluan-pkg/packages/
      e instala chamando internamente kpkg install. Flags vêm de arquivos .txt.
  kpkg --sync [diretorio_local]
      Copia receitas (.txt), fontes (.tar*) e flags (*.flags.txt) de um diretório
      local para o repositório local. Não usa rede.
  kpkg install <pacote.tar.xz>
      Instala um pacote pronto com PKGINFO + diretório root/.
  kpkg remove <nome>
  kpkg list
  kpkg info <nome>
  kpkg files <nome>
  kpkg verify <nome>
  kpkg search <termo>
  kpkg help

Receita local: /sources/kluan-pkgs/recipes/<nome>.txt
  NAME=<nome>
  VERSION=<versao>
  SOURCE=<arquivo.tar.xz>
  DEPS="dep1 dep2"
  CONFIGURE_FLAGS="--prefix=/usr --enable-shared"
  CONFIGURE_FLAGS_FILE=/caminho/flags.txt   (opcional)
  BUILD_SYSTEM=auto|make|ninja|meson|cargo|go  (padrão: auto)
  BUILD_FLAGS="..."                          (opcional)
  MAKEFLAGS=-R                               (opcional; passado ao make)
  INSTALL_FLAGS="..."                        (opcional)
  BUILD_DIR=<subdir>                         (opcional)
  MESON_BUILD_DIR=build                      (opcional)
  GO_PACKAGE=.                               (opcional)
  MAKE_TARGET=<alvo>                         (opcional)
  INSTALL_TARGET=install                     (opcional)
  CONFIGURE=no                               (opcional)

make é obrigatório. ninja, meson, cargo e go são opcionais: só são usados
se estiverem instalados; se faltarem, o build cai para make.

Detecção automática (apenas entre backends instalados):
  meson.build -> meson ; Cargo.toml -> cargo ; go.mod -> go
  build.ninja -> ninja ; outro -> make

cargo e go rodam em modo offline (sem rede); use cache/vendor local.

Logs estilo Portage (opcional):
  PORTAGE_LOGS=1 no /etc/kluan-pkg.conf.txt, ou KPKG_PORTAGE_LOGS=1 no ambiente.
  Mostra fases com '>>>' e salva /var/log/kluan-pkg/portage/<nome>-<versao>.log.

Flags locais adicionais:
  /sources/kluan-pkgs/flags/<nome>.txt
  ou --flags <arquivo.txt> na linha de comando

Regras:
  - Não resolve dependências; apenas avisa.
  - Não gerencia kernel, módulos ou GRUB.
  - Banco, configuração, receitas e flags são arquivos .txt.
EOF
}

case "${1:-help}" in
    build)   [ $# -ge 2 ] || die "uso: kpkg build <nome> [--flags arquivo] [--source tar]"; shift; cmd_build "$@" ;;
    --sync)  cmd_sync "${2:-}" ;;
    install) [ $# -eq 2 ] || die "uso: kpkg install <arquivo>"; cmd_install "$2" ;;
    remove)  [ $# -eq 2 ] || die "uso: kpkg remove <nome>";     cmd_remove "$2" ;;
    list|ls) cmd_list ;;
    info)    [ $# -eq 2 ] || die "uso: kpkg info <nome>";       cmd_info "$2" ;;
    files)   [ $# -eq 2 ] || die "uso: kpkg files <nome>";      cmd_files "$2" ;;
    verify)  [ $# -eq 2 ] || die "uso: kpkg verify <nome>";     cmd_verify "$2" ;;
    search)  [ $# -eq 2 ] || die "uso: kpkg search <termo>";    cmd_search "$2" ;;
    help|-h|--help) cmd_help ;;
    *) die "comando desconhecido: $1 (use help)" ;;
esac
