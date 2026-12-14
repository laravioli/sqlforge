# PostgreSQL 18 with the sqlforge_tree extension, created in the image's database
# at its first start. The tests run on it:
# docker build --pull -t sqlforge-postgres:18 pg_extension
FROM postgres:18

# the server's headers: PostgreSQL's apt repository keeps the latest 18's only, and an
# extension built with them loads in any 18 (an ABI doesn't change within a major)
RUN apt-get update \
    && apt-get install -y --no-install-recommends gcc make postgresql-server-dev-18 \
    && rm -rf /var/lib/apt/lists/*
COPY Makefile sqlforge_tree.c sqlforge_tree.control sqlforge_tree--1.0.sql /build/
RUN make -C /build install

RUN echo "CREATE EXTENSION sqlforge_tree;" > /docker-entrypoint-initdb.d/sqlforge_tree.sql
