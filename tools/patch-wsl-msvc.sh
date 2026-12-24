#!/bin/bash
set -e

configure=$1/configure
if grep -Fq 'avbuild: WSL MSVC source paths' "$configure"; then
    exit 0
fi

# FFmpeg uses an absolute fallback when src is unreadable by the compiler.
# Windows MSVC can open a real relative path from the current WSL directory.
if ! grep -Fq 'if [ "$source_path" != "." ] && [ "$source_path"' "$configure"; then
    echo "Cannot locate the FFmpeg source-link setup in $configure" >&2
    exit 1
fi
sed -i '
    /^if \[ "\$source_path" != "\." \] \&\& \[ "\$source_path"/i\
# avbuild: WSL MSVC source paths\
if [ -n "$WSL_DISTRO_NAME" ] && [ "$toolchain" = msvc ]; then\
    source_link=$(realpath --relative-to=. -- "$source_path") ||\
        die "Cannot compute the relative FFmpeg source path"
    /^if \[ "\$source_path" != "\." \] \&\& \[ "\$source_path"/s/^if /elif /
    s/test_cc -I\$source_path /test_cc -I$source_link /
    /add_cppflags .*SRC_PATH.*compat\//s/SRC_PATH/SRC_LINK/
' "$configure"
