# syntax=docker/dockerfile:1

FROM alpine:3.25 AS build

RUN apk add --no-cache \
    build-base \
    gnupg \
    libevent-dev \
    libevent-static \
    openssl-dev \
    openssl-libs-static \
    xz-dev \
    xz-static \
    zlib-dev \
    zlib-static \
    zstd-dev \
    zstd-static

# A release passes its git tag. The default is used by every other build.
ARG TORVERSION=0.4.9.18

COPY scripts /scripts
WORKDIR /src
RUN /scripts/fetch-tor.sh "$TORVERSION" . && \
    tar xzf "tor-$TORVERSION.tar.gz" --strip-components=1

RUN ./configure \
    --enable-static-tor \
    --with-libevent-dir=/usr/lib \
    --with-openssl-dir=/usr/lib \
    --with-zlib-dir=/usr/lib \
    --enable-lzma \
    --enable-zstd \
    --disable-asciidoc \
    --disable-manpage \
    --disable-html-manual \
    --disable-unittests
RUN make -j"$(nproc)" && make install

FROM alpine:3.25

RUN apk add --no-cache \
    ca-certificates \
    curl \
    tzdata

COPY --from=build /usr/local/bin /usr/local/bin
COPY --from=build /usr/local/share/tor/geoip /geoip

ENTRYPOINT ["tor"]

# The host name is resolved through Tor, not by the DNS server of the host.
HEALTHCHECK --interval=60s --timeout=15s --start-period=20s \
    CMD ["/bin/sh", "-c", "curl -s --socks5-hostname 127.0.0.1:9050 https://check.torproject.org/ | grep -qm1 Congratulations"]
