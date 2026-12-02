# TheCreatorHub cloud editor. One container edits one video at a time; run more containers for more at once.
FROM node:22-bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg python3 python3-pip curl ca-certificates git chromium fonts-inter fonts-liberation fonts-noto-color-emoji \
  && rm -rf /var/lib/apt/lists/* \
  && pip3 install --break-system-packages --no-cache-dir yt-dlp gdown \
  && npm install -g @anthropic-ai/claude-code
ENV PUPPETEER_SKIP_DOWNLOAD=1 PUPPETEER_EXECUTABLE_PATH=/usr/bin/chromium CHROME_PATH=/usr/bin/chromium STUDIO_WORK_DIR=/work
# Claude Code will not run with permissions skipped as root, so the editor has its own user.
RUN useradd -m editor && mkdir -p /work /app && chown editor:editor /work
COPY worker.mjs /app/worker.mjs
USER editor
WORKDIR /work
CMD ["node", "/app/worker.mjs"]
