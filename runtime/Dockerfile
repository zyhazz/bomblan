# LÖVE 11.5 built from the official source. Ubuntu 20.04 keeps the glibc
# requirement at 2.31 or lower, so the binary also runs on the handhelds.
FROM ubuntu:20.04 AS build
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential ca-certificates curl pkg-config \
    libsdl2-dev libluajit-5.1-dev libopenal-dev libfreetype6-dev \
    libmodplug-dev libvorbis-dev libtheora-dev libmpg123-dev zlib1g-dev
ARG LOVE_SHA=066e0843f71aa9fd28b8eaf27d41abb74bfaef7556153ac2e3cf08eafc874c39
WORKDIR /b
RUN curl -fsSLo love.tgz https://github.com/love2d/love/releases/download/11.5/love-11.5-linux-src.tar.gz \
 && echo "$LOVE_SHA  love.tgz" | sha256sum -c - && tar xf love.tgz
RUN cd love-11.5 && ./configure --prefix=/usr >/dev/null && make -j"$(nproc)" >/dev/null 2>&1 \
 && strip src/.libs/liblove-11.5.so src/.libs/love

# Ubuntu's LuaJIT (2.1.0-beta3, 2017) miscompiles hot code on ARM64: the same
# match gave different results and random errors. This one replaces it.
FROM ubuntu:20.04 AS luajit
RUN apt-get update && apt-get install -y --no-install-recommends build-essential ca-certificates git
ARG LUAJIT_COMMIT=b82d612fe6d4d9901e63cb9fb9d7ddd201b03180
RUN git clone -q https://github.com/LuaJIT/LuaJIT /lj && cd /lj && git checkout -q "$LUAJIT_COMMIT" \
 && make -j"$(nproc)" PREFIX=/usr >/dev/null && make install PREFIX=/lj-out >/dev/null

FROM build AS pack
COPY --from=luajit /lj-out /lj-out
# libs/     always used by the game
# fallback/ used only if the device does not ship the library itself
# SDL2 is left out on purpose: the device's own build has the right video driver.
RUN set -e; mkdir -p /out/libs /out/fallback; \
 cp love-11.5/src/.libs/love /out/; cp love-11.5/src/.libs/liblove-11.5.so /out/libs/; \
 cp -L /lj-out/lib/libluajit-5.1.so.2 /out/libs/; strip --strip-unneeded /out/libs/libluajit-5.1.so.2; \
 for l in openal modplug mpg123 vorbis vorbisfile ogg theoradec freetype png16 sndio bsd; do \
   for f in $(ldconfig -p | grep -E "lib$l\.so\.[0-9]+ " | sed 's/.*=> //'); do cp -L "$f" /out/fallback/; done; done; \
 cp love-11.5/license.txt /out/LOVE-LICENSE.txt

FROM scratch AS export
COPY --from=pack /out /

# Same binary plus a virtual screen, for automated tests on the Mac.
FROM build AS test
RUN apt-get install -y --no-install-recommends xvfb libgl1-mesa-dri libgl1 iproute2 imagemagick
COPY --from=pack /out /opt/love
COPY --from=pack /lj-out /opt/lj
ENV LD_LIBRARY_PATH=/opt/love/libs PATH=/opt/love:/opt/lj/bin:/usr/bin:/bin:/usr/sbin:/sbin XDG_RUNTIME_DIR=/tmp SDL_AUDIODRIVER=dummy ALSOFT_DRIVERS=null
WORKDIR /game
RUN ln -sf /opt/lj/bin/luajit-2.1* /usr/bin/luajit
