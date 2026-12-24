#!/bin/bash
set -e

mode=$1
shift

winpath() {
    case $1 in
        /*) wslpath -w "$1" ;;
        *)  printf '%s\n' "$1" ;;
    esac
}

if [[ $mode == nm ]]; then
    # configure matches the symbol name at end of line.
    set -o pipefail
    dumpbin.exe -symbols "$@" | tr -d '\r'
    exit $?
fi

if [[ $mode == asm ]]; then
    arch=$1 assembler=$2
    shift 2
    args=()
    for arg; do
        case $arg in
            -guard:*|-FS) continue ;;
            -I/*) arg=-I$(realpath --relative-to=. -- "${arg:2}") ;;
        esac
        args+=("$arg")
    done
    exec perl "$(dirname "$0")/gas-preprocessor/gas-preprocessor.pl" \
        -arch "$arch" -as-type armasm -- "$assembler" "${args[@]}"
fi

if [[ $mode == rc ]]; then
    if [[ ${1:-} == --version ]]; then
        exec rc.exe -?
    fi
    args=(-nologo)
    while (( $# )); do
        case $1 in
            --preprocessor-arg) shift 2 ;;
            -I*) args+=(-i "$(winpath "${1:2}")"); shift ;;
            -D*) args+=(-d "${1:2}"); shift ;;
            -o) output=$2; shift 2 ;;
            *) input=$1; shift ;;
        esac
    done
    exec rc.exe "${args[@]}" -fo "$(winpath "$output")" "$(winpath "$input")"
fi

args=()
show_includes=false
for arg; do
    case $arg in
        -I/*|-L/*|-Fo/*|-Fe/*|-Fi/*)
            path=${arg#*/}
            arg=${arg%"/$path"}$(winpath "/$path") ;;
        -[Ll][Ii][Bb][Pp][Aa][Tt][Hh]:/*|-[Oo][Uu][Tt]:/*|-[Dd][Ee][Ff]:/*)
            arg=${arg%%:*}:$(winpath "${arg#*:}") ;;
        @/*) arg=@$(winpath "${arg:1}") ;;
        /*.*) arg=$(winpath "$arg") ;;
        -showIncludes|/showIncludes) show_includes=true ;;
    esac
    args+=("$arg")
done

if [[ $mode == link || $mode == ar ]]; then
    # GNU make can pass more objects than the Win32 command line can hold.
    rsp=$(mktemp ./avbuild-link.XXXXXXXX)
    trap 'rm -f -- "$rsp"' EXIT
    printf '"%s"\r\n' "${args[@]}" > "$rsp"
    if [[ $mode == ar ]]; then
        lib.exe "@$rsp"
    else
        link.exe "@$rsp"
    fi
elif $show_includes; then
    # VSLANG=1033 can fall back to Chinese when VS only has zh-CN resources.
    # Keep the rest of the diagnostic stream untouched for mscl and dep-cc.
    set -o pipefail
    cl.exe "${args[@]}" | LC_ALL=C sed -u \
        -e $'s/^\xd7\xa2\xd2\xe2: \xb0\xfc\xba\xac\xce\xc4\xbc\xfe:/Note: including file:/' \
        -e 's/^注意: 包含文件:/Note: including file:/'
else
    exec cl.exe "${args[@]}"
fi
