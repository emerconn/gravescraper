# Draws the game with the processor, without a window (film.mjs).
FROM godot-arm
RUN export DEBIAN_FRONTEND=noninteractive; apt-get update && apt-get install -y --no-install-recommends mesa-vulkan-drivers xvfb xauth libx11-6 libxcursor1 libxinerama1 libxi6 libxrandr2 libxext6 libxkbcommon0 \
 && rm -rf /var/lib/apt/lists/*
