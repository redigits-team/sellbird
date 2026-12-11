FROM node:22-bookworm-slim AS codex

RUN npm install -g @openai/codex@0.159.3

FROM python:3.12-slim-bookworm

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PIP_NO_CACHE_DIR=1 \
    PLAYWRIGHT_BROWSERS_PATH=/ms-playwright \
    SELLBIRD_HOME=/state \
    CODEX_HOME=/home/sellbird/.codex \
    PYTHONPATH=/opt/sellbird

COPY --from=codex /usr/local/bin/node /usr/local/bin/node
COPY --from=codex /usr/local/lib/node_modules/@openai /usr/local/lib/node_modules/@openai

RUN ln -s /usr/local/lib/node_modules/@openai/codex/bin/codex.js /usr/local/bin/codex \
    && apt-get update \
    && apt-get install -y --no-install-recommends curl ca-certificates libatomic1 git \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt/sellbird

COPY requirements.txt .

RUN pip install -r requirements.txt \
    && playwright install --with-deps chromium

RUN groupadd -g 1000 sellbird \
    && useradd -m -u 1000 -g 1000 sellbird \
    && mkdir -p /state/data /home/sellbird/.codex \
    && chown -R sellbird:sellbird /state /home/sellbird /ms-playwright

COPY --chown=sellbird:sellbird sellbird/ /opt/sellbird/sellbird/
COPY --chown=sellbird:sellbird prompts/ /state/prompts/
COPY --chown=sellbird:sellbird skills/ /state/skills/
COPY --chown=sellbird:sellbird sellbird.yaml /state/sellbird.yaml

USER sellbird

WORKDIR /state

RUN codex --version

HEALTHCHECK --interval=60s --timeout=10s --start-period=60s \
    CMD python -c "import socket; socket.create_connection(('127.0.0.1', 5555), timeout=5).close()"

ENTRYPOINT ["python", "-m", "sellbird"]

CMD ["dashboard"]
