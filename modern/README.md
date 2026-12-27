# Modern source-build pipeline

The Alpine 3.25 pipeline compiles native APKs from a fixed commit of the Alpine aports repository, using its source checksums, maintained patches, dependencies and tests. The component table records the exact source recipe versions. Nginx builds include the image-filter, GeoIP2 and njs modules defined by the upstream recipe. PHP extensions are built separately.

```sh
mkdir -p output
docker run --rm -v "$PWD/modern:/recipes:ro" -v "$PWD/output:/out" \
    alpine:3.25 sh /recipes/build-apk.sh main/nginx
```

Choose any component from `components.tsv`. Each build outputs the signed packages, public signing key, source revision and installed build dependency versions. CI builds each component independently. Builds target the container architecture (CI uses amd64); APKs require the matching Alpine release. The Redis PHP extension recipe currently uses a release candidate; the Windows package uses a separately verified stable build.

The database in this pipeline is MariaDB 11.8 LTS, matching Webox Docker. This does not upgrade or replace an installed MySQL database. The existing Ubuntu 18.04/Homebrew portable-bundle build remains a legacy path and is not maintained by the Alpine pipeline. Do not use the resulting APKs as drop-in replacements for its portable binaries.

## Oracle MySQL

A separate Ubuntu 24.04 build compiles MySQL 8.4.13.1 LTS from the exact upstream Git commit, for users requiring Oracle MySQL rather than MariaDB. It produces a Linux archive and checks the client and server versions; a database migration or service-level integration test is not included. This artifact is linked against the Ubuntu build system's runtime libraries, not a portable binary for all distributions.

```sh
mkdir -p mysql-output
docker run --rm -v "$PWD/modern:/recipes:ro" -v "$PWD/mysql-output:/out" \
    ubuntu:24.04 sh /recipes/build-mysql.sh
```
