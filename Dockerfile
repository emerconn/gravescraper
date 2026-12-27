FROM debian:stable-slim
ARG V=4.8
RUN export DEBIAN_FRONTEND=noninteractive; apt-get update && apt-get install -y --no-install-recommends ca-certificates brotli curl unzip libfontconfig1 \
 && rm -rf /var/lib/apt/lists/*
RUN set -e; mkdir /tmp/g; cd /tmp/g; \
    B=https://github.com/godotengine/godot/releases/download/$V-stable; \
    G=Godot_v$V-stable_linux.arm64; T=Godot_v$V-stable_export_templates.tpz; \
    curl -fLO $B/$G.zip; curl -fLO $B/$T; curl -fLO $B/SHA512-SUMS.txt; \
    sha512sum --ignore-missing -c SHA512-SUMS.txt; \
    unzip $G.zip; mv $G /usr/local/bin/godot; \
    D=/root/.local/share/godot/export_templates/$V.stable; mkdir -p $D; \
    unzip -j $T templates/web_release.zip templates/macos.zip templates/windows_release_x86_64.exe templates/linux_release.x86_64 templates/version.txt -d $D; \
    unzip -p $D/web_release.zip godot.wasm | brotli -q 11 -w 24 -o $D/index.wasm.br; \
    rm -rf /tmp/g
WORKDIR /game
ENTRYPOINT ["godot", "--headless"]
