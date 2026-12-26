# The built-ins file's generator (tools/README.md): PostgreSQL's source at each release of
# postgres.sha256, each set up with clang as the Debian server is built, then read by
# libclang. `make builtins`
# builds and runs it:
#   docker build -t sqlforge-builtins tools
#   docker run --rm --user "$(id -u):$(id -g)" -v "$PWD:/work" -w /work sqlforge-builtins
FROM debian:trixie-slim

# clang, libclang and its Python bindings of one version; PostgreSQL's build tools; the
# headers of the features the server is built with (pg_config --configure on the image
# postgres:18: --with-libxml, --with-icu, --with-openssl...)
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates curl clang-19 libclang1-19 python3 python3-clang-19 \
        meson ninja-build bison flex perl pkg-config \
        libxml2-dev libxslt1-dev libicu-dev libssl-dev libzstd-dev liblz4-dev zlib1g-dev \
        uuid-dev libkrb5-dev libldap-dev libpam0g-dev libsystemd-dev libselinux1-dev \
        libcurl4-openssl-dev libnuma-dev liburing-dev \
    && rm -rf /var/lib/apt/lists/*

# the major's published releases: each tag's source tarball with its SHA-256, as sha256sum
# writes them
COPY postgres.sha256 /tmp/
# the Debian server's build: its features that change the executable's C code. Left out,
# as they don't: the procedural languages and the JIT provider (shared libraries of their
# own), NLS (messages), dtrace (probes), readline (psql's)
ARG DEBIAN="-Dlibxml=enabled -Dlibxslt=enabled -Dicu=enabled -Dssl=openssl -Dlz4=enabled \
    -Dzstd=enabled -Dzlib=enabled -Duuid=e2fs -Dgssapi=enabled -Dldap=enabled -Dpam=enabled \
    -Dsystemd=enabled -Dselinux=enabled -Dlibcurl=enabled -Dlibnuma=enabled \
    -Dliburing=enabled -Dsystem_tzdata=/usr/share/zoneinfo -Dllvm=disabled -Dnls=disabled \
    -Ddtrace=disabled -Dreadline=disabled -Dplperl=disabled -Dplpython=disabled \
    -Dpltcl=disabled -Dtap_tests=disabled"

# each release's source, checked by its tarball's SHA-256, set up as the Debian build in
# /builds/<tag>-debian. Only the files the build generates are made (the catalog's headers
# and postgres.bki, the grammars...): libclang reads the C, nothing is compiled. The quoted
# EOF leaves the script to the shell, which reads the argument above
RUN <<'EOF'
set -eu
cd /tmp
# each tarball downloaded by its tag (REL_18_7.tar.gz: REL_18_7), then all checked
tarballs=$(awk '{ print $2 }' postgres.sha256)
for tarball in $tarballs; do
    curl -fsSL -o "$tarball" \
        "https://codeload.github.com/postgres/postgres/tar.gz/refs/tags/${tarball%.tar.gz}"
done
sha256sum -c postgres.sha256
for tarball in $tarballs; do
    tag=${tarball%.tar.gz}
    mkdir -p "/src/$tag"
    tar -xzf "$tarball" -C "/src/$tag" --strip-components=1
    rm "$tarball"
    dir="/builds/$tag-debian"
    (cd "/src/$tag" && CC=clang-19 meson setup "$dir" $DEBIAN > /dev/null)
    # what the postgres executable is made from, less the sources and the objects
    ninja -C "$dir" $(ninja -C "$dir" -t inputs src/backend/postgres \
        | grep -v '^\.\./\|^/' | grep -v '\.[oa]$') > /dev/null
done
EOF

ENV PYTHONDONTWRITEBYTECODE=1
CMD ["sh", "-c", "python3 -m tools.pg_builtins --resource-dir \"$(clang-19 -print-resource-dir)\" --libclang /usr/lib/x86_64-linux-gnu/libclang-19.so.1 --out-dir sqlforge/introspection/builtins /builds/*"]
