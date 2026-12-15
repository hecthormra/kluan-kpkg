#!/bin/bash
# kpkg-deps — resolvedor OPCIONAL e SEPARADO de dependencias.
# O kpkg continua "so avisa"; aqui as faltantes sao construidas com kpkg build.
# Nao gerencia kernel, modulos ou GRUB (isso e manual).
set -uo pipefail

CONF=/etc/kluan-pkg.conf.txt
MARKER=/etc/kluan-pkg-chroot.txt
[ -f "$MARKER" ] || { echo 'ERRO: kpkg-deps somente dentro do chroot/LFS' >&2; exit 1; }
[ -r "$CONF" ] || { echo "ERRO: $CONF ausente" >&2; exit 1; }

DB_FILE=/var/lib/kluan-pkg/database.txt
DEPS_FILE=/etc/kluan-pkg-deps.txt
RECIPE_DIR=/sources/kluan-pkgs/recipes
SOURCE_DIR=/sources/kluan-pkgs/sources
LOG=/var/log/kpkg-deps.txt

while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in ''|'#'*) continue ;; esac
    key=${line%%=*}; val=${line#*=}
    case "$key" in
        DB_FILE)    DB_FILE=$val ;;
        DEPS_FILE)  DEPS_FILE=$val ;;
        RECIPE_DIR) RECIPE_DIR=$val ;;
        SOURCE_DIR) SOURCE_DIR=$val ;;
    esac
done < "$CONF"

log() { printf '%s %s\n' "$(date '+%F %T')" "$*" >> "$LOG" 2>/dev/null || true; }
die() { echo "ERRO: $*" >&2; log "ERRO: $*"; exit 1; }

db_has() { awk -F'|' -v n="$1" '$1 == n { f = 1 } END { exit !f }' "$DB_FILE" 2>/dev/null; }
lower()  { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }
field()  { grep -m1 "^$1=" "$2" 2>/dev/null | cut -d= -f2- | sed -e 's/^"//' -e 's/"$//'; }

is_manual() {
    case "$(lower "$1")" in
        linux|linux-*|kernel|kernel-*|linux-image*|linux-headers*|kernel-image*|grub|grub-*)
            return 0 ;;
    esac
    return 1
}

# DEPS do registro (instalado) ou da receita (ainda nao instalado) + avisos extras.
deps_of() {
    local n=$1 out="" r d o m
    if db_has "$n"; then
        out=$(awk -F'|' -v p="$n" '$1 == p { print $5; exit }' "$DB_FILE" 2>/dev/null)
    else
        r="$RECIPE_DIR/$n.txt"
        if [ -f "$r" ]; then
            d=$(field DEPS "$r")
            o=$(field OPTIONAL_DEPS "$r")
            out=$d
            for x in $o; do out="$out $x?"; done
        fi
    fi
    if [ -f "$DEPS_FILE" ]; then
        m=$(awk -F: -v p="$n" '$1 == p { sub(/^[[:space:]]*/, "", $2); print $2 }' "$DEPS_FILE" 2>/dev/null)
        [ -n "$m" ] && out="$out $m"
    fi
    printf '%s' "$out"
}

note() {
    local n=$1 r src
    r="$RECIPE_DIR/$n.txt"
    [ -f "$r" ] || { printf 'SEM RECEITA'; return 0; }
    src=$(field SOURCE "$r")
    if [ -n "$src" ] && [ ! -f "$SOURCE_DIR/$src" ] && [ ! -f "$src" ]; then
        printf 'SEM FONTE'; return 0
    fi
    printf 'OK'
}

usage() {
    cat <<'EOF'
kpkg-deps — resolvedor opcional de dependencias (usa kpkg build)

Uso:
  kpkg-deps [--optional] plan <pacote>
  kpkg-deps [--optional] build <pacote>      (alias: run|resolve)
  kpkg-deps help

  plan   mostra a ordem e o que seria feito, sem instalar nada
  build  executa 'kpkg build' para cada dependencia faltante, em ordem,
         e depois para o pacote alvo se ele ainda nao estiver instalado

  --optional inclui dependencias marcadas como opcionais ('?' ou OPTIONAL_DEPS)

Regras:
  - somente dentro do chroot/LFS
  - dependencias ja registradas sao puladas
  - linux*/kernel*/grub* sao ignoradas (kpkg nao gerencia kernel/GRUB)
  - para na primeira falha; nao reconstroi pacotes ja instalados
  - MAKEFLAGS padrao = -j2 (FORCE_J1=1 forca -j1)
EOF
}

OPT_ALL=0
while [ $# -gt 0 ]; do
    case "$1" in
        --optional|--with-optional) OPT_ALL=1; shift ;;
        --) shift; break ;;
        -h|--help) usage; exit 0 ;;
        -*) die "opcao desconhecida: $1 (use --optional)" ;;
        *) break ;;
    esac
done

CMD=${1:-help}
NAME=${2:-}
case "$CMD" in
    plan|dry-run) DO_PLAN=1 ;;
    build|run|resolve) DO_PLAN=0 ;;
    help) usage; exit 0 ;;
    *) die "comando desconhecido: $CMD (use plan ou build)" ;;
esac
[ -n "$NAME" ] || die "uso: kpkg-deps [--optional] $CMD <pacote>"
command -v kpkg >/dev/null 2>&1 || die 'kpkg nao encontrado no PATH'

if [ "${FORCE_J1:-0}" = 1 ]; then
    export MAKEFLAGS=-j1
elif [ -z "${MAKEFLAGS:-}" ]; then
    export MAKEFLAGS=-j2
fi

QUEUE=""
VISITING=""
MANUAL_LIST=""
SKIP_LIST=""
OPT_SKIP=""

walk() {
    local n=$1 d kind already=0
    if db_has "$n"; then
        case " $SKIP_LIST " in *" $n "*) ;; *) SKIP_LIST="$SKIP_LIST $n" ;; esac
        already=1
    elif is_manual "$n"; then
        case " $MANUAL_LIST " in *" $n "*) ;; *) MANUAL_LIST="$MANUAL_LIST $n" ;; esac
        return 0
    fi
    case " $VISITING " in *" $n "*) return 0 ;; esac
    VISITING="$VISITING $n"
    for d in $(deps_of "$n"); do
        kind=req
        case "$d" in *\?) kind=opt; d=${d%\?} ;; esac
        [ -n "$d" ] || continue
        if [ "$kind" = opt ] && [ "$OPT_ALL" -ne 1 ]; then
            case " $OPT_SKIP " in *" $d "*) ;; *) OPT_SKIP="$OPT_SKIP $d" ;; esac
            continue
        fi
        walk "$d"
    done
    VISITING=$(printf '%s' "$VISITING" | sed "s/ $n\$//")
    if [ "$already" -eq 1 ]; then
        return 0
    fi
    case " $QUEUE " in *" $n "*) ;; *) QUEUE="$QUEUE $n" ;; esac
}

log "INICIO cmd=$CMD pacote=$NAME optional=$OPT_ALL"
walk "$NAME"

echo "=== kpkg-deps: $NAME (optional=$OPT_ALL) ==="
for item in $MANUAL_LIST; do echo "MANUAL   $item (kpkg nao gerencia)"; done
for item in $OPT_SKIP;    do echo "OPCIONAL $item (pulado; use --optional)"; done
for item in $SKIP_LIST;   do echo "PULA     $item (ja instalado)"; done
for item in $QUEUE;       do echo "BUILD    $item [$(note "$item")]"; done
[ -n "$QUEUE" ] || echo 'Nada a construir.'

if [ "$DO_PLAN" -eq 1 ]; then
    echo 'Modo plan: nada executado.'
    log "FIM plano pacote=$NAME"
    exit 0
fi

for item in $QUEUE; do
    if db_has "$item"; then
        echo "PULA $item (ja instalado)"
        continue
    fi
    echo ">>> kpkg build $item"
    kpkg build "$item" || die "falha ao construir $item"
done

echo "RESOLVE_OK=1"
log "FIM build pacote=$NAME ok"
