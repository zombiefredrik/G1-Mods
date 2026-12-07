# The 68k assembler tools/m68kasm.sh runs: GNU binutils for m68k, nothing else.
#
#   docker build -t digitakt-cross tools/m68k-cross
#
# (The name is the image's in the maintainer's Digitakt-Mods; this is enough of it for G1-Mods.)
# amd64: Debian has no m68k cross binutils for arm64 (an Apple silicon Mac runs it emulated).
FROM --platform=linux/amd64 debian:bookworm-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends binutils-m68k-linux-gnu \
 && rm -rf /var/lib/apt/lists/*
