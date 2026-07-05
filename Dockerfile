# ─── Stage 1: Builder ──────────────────────────────────────────────────────────
FROM alpine:3.19 AS builder
ARG THREADS="4"

WORKDIR /build

RUN apk add --no-cache \
    git g++ build-base linux-headers cmake \
    curl-dev rapidjson-dev pcre2-dev yaml-cpp-dev

# Build quickjspp (JavaScript runtime)
RUN git clone https://github.com/ftk/quickjspp --depth=1 && \
    cd quickjspp && \
    git submodule update --init && \
    cmake -DCMAKE_BUILD_TYPE=Release . && \
    make quickjs -j ${THREADS} && \
    install -d /usr/lib/quickjs/ && \
    install -m644 quickjs/libquickjs.a /usr/lib/quickjs/ && \
    install -d /usr/include/quickjs/ && \
    install -m644 quickjs/quickjs.h quickjs/quickjs-libc.h /usr/include/quickjs/ && \
    install -m644 quickjspp.hpp /usr/include

# Build libcron (cron scheduler)
RUN git clone https://github.com/PerMalmberg/libcron --depth=1 && \
    cd libcron && \
    git submodule update --init && \
    cmake -DCMAKE_BUILD_TYPE=Release . && \
    make libcron -j ${THREADS} && \
    install -m644 libcron/out/Release/liblibcron.a /usr/lib/ && \
    install -d /usr/include/libcron/ && \
    install -m644 libcron/include/libcron/* /usr/include/libcron/ && \
    install -d /usr/include/date/ && \
    install -m644 libcron/externals/date/include/date/* /usr/include/date/

# Build toml11 (TOML parser)
RUN git clone https://github.com/ToruNiina/toml11 --branch="v4.3.0" --depth=1 && \
    cd toml11 && \
    cmake -DCMAKE_CXX_STANDARD=11 . && \
    make install -j ${THREADS}

# Build subconverter from local source
COPY . /build/subconverter/
RUN cd /build/subconverter && \
    cmake -DCMAKE_BUILD_TYPE=Release . && \
    make -j ${THREADS}

# ─── Stage 2: Runtime ──────────────────────────────────────────────────────────
FROM alpine:3.19

RUN apk add --no-cache pcre2 libcurl yaml-cpp wget

COPY --from=builder /build/subconverter/subconverter /usr/bin/
COPY --from=builder /build/subconverter/base /base/

ARG TZ=Asia/Shanghai
ENV TZ=${TZ}
RUN ln -sf /usr/share/zoneinfo/${TZ} /etc/localtime && \
    echo ${TZ} > /etc/timezone

WORKDIR /base
EXPOSE 25500/tcp
CMD ["subconverter"]
