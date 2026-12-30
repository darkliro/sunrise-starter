# syntax=docker/dockerfile:1.7
ARG RUST_IMAGE=rust:1.88-bookworm@sha256:af306cfa71d987911a781c37b59d7d67d934f49684058f96cf72079c3626bfe0
ARG RUNTIME_IMAGE=debian:bookworm-slim@sha256:8fc23199a66929a35c183c2592c022cd5a99f07fd512fc0e1b9cee4b7329fe2c
ARG SUNRISE_PLUGIN_URL=https://github.com/darkliro/sunrise-sdk-bridge/releases/download/v0.9.1/sunrise-plugin-v0.9.1-x86_64-unknown-linux-gnu.tar.gz
ARG SUNRISE_PLUGIN_SHA256=d55ad37925fed61dee9871a32c9600c2aa24a5f9ded96fc97a508c5effb79347
ARG SUNRISE_PROFILE=smp-core

FROM ${RUST_IMAGE} AS builder
ARG SUNRISE_PLUGIN_URL
ARG SUNRISE_PLUGIN_SHA256
ARG SUNRISE_PROFILE
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
WORKDIR /src
RUN curl -fsSL -o /tmp/sunrise-plugin.tar.gz "${SUNRISE_PLUGIN_URL}" \
    && echo "${SUNRISE_PLUGIN_SHA256}  /tmp/sunrise-plugin.tar.gz" | sha256sum -c - \
    && tar -xzf /tmp/sunrise-plugin.tar.gz -C /usr/local/bin sunrise-plugin \
    && chmod +x /usr/local/bin/sunrise-plugin \
    && rm -f /tmp/sunrise-plugin.tar.gz
COPY sunrise-server.toml /src/base-sunrise-server.toml
COPY catalog.json /src/catalog.json
COPY scripts/install-plugins.sh scripts/install_plugins.py /src/scripts/
RUN bash /src/scripts/install-plugins.sh \
        --profile "${SUNRISE_PROFILE}" \
        --catalog /src/catalog.json \
        --base /src/base-sunrise-server.toml \
        --out /src/profile \
        --manifest /src/profile/sunrise-server.toml \
        --mods-dir /src/profile/sunrise-mods \
        --install \
    && cp /src/profile/sunrise-server.toml /src/sunrise-server.toml
RUN --mount=type=cache,target=/usr/local/cargo/registry \
    --mount=type=cache,target=/src/bundle/target \
    sunrise-plugin server-build /src/sunrise-server.toml --validate-only > /src/validate.json \
    && sunrise-plugin server-build /src/sunrise-server.toml --emit-project /src/bundle --no-compile > /src/emit.json \
    && cargo build --release --manifest-path /src/bundle/Cargo.toml --bin sunrise-server \
    && mkdir -p /dist/bin /dist/profile \
    && cp /src/bundle/target/release/sunrise-server /dist/bin/sunrise-server \
    && if [ -f /src/bundle/target/release/sunrise-panel ]; then cp /src/bundle/target/release/sunrise-panel /dist/bin/sunrise-panel; fi \
    && cp /src/profile/sunrise-server.toml /dist/profile/sunrise-server.toml \
    && cp /src/profile/sunrise-mods.txt /dist/profile/sunrise-mods.txt \
    && cp -a /src/profile/sunrise-mods /dist/profile/sunrise-mods \
    && cp /src/catalog.json /dist/profile/catalog.json \
    && cp /src/bundle/manifest.sha256 /dist/manifest.sha256 \
    && if [ -n "$(find /dist -type f \( -iname '*.wasm' -o -name 'mod.wasm' \) -print -quit)" ]; then echo "forbidden WASM artifact detected" >&2; exit 5; fi
WORKDIR /dist
RUN sha256sum bin/* manifest.sha256 > SHA256SUMS

FROM ${RUNTIME_IMAGE} AS runtime
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system --gid 10001 sunrise \
    && useradd --system --uid 10001 --gid sunrise --home-dir /srv/sunrise --shell /usr/sbin/nologin sunrise \
    && mkdir -p /srv/sunrise/data /opt/sunrise/resources \
    && chown -R sunrise:sunrise /srv/sunrise
COPY --from=builder /dist/ /opt/sunrise/
COPY --from=builder /dist/profile/ /opt/sunrise/seed/
COPY panel.toml.example /opt/sunrise/panel.toml.example
COPY scripts/entrypoint.sh /opt/sunrise/entrypoint.sh
WORKDIR /opt/sunrise
RUN sha256sum -c SHA256SUMS \
    && chmod 0755 /opt/sunrise/entrypoint.sh \
    && chown -R sunrise:sunrise /opt/sunrise
USER 10001:10001
WORKDIR /srv/sunrise
ENV SUNRISE_RESOURCES=/opt/sunrise/resources \
    SUNRISE_DATA=/srv/sunrise/data \
    SUNRISE_PROFILE=smp-core
VOLUME ["/srv/sunrise/data"]
EXPOSE 25565/tcp 8130/tcp
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s \
    CMD ["/opt/sunrise/bin/sunrise-server", "--dir", "/srv/sunrise/data", "status", "--json"]
ENTRYPOINT ["/opt/sunrise/entrypoint.sh"]
CMD ["/opt/sunrise/bin/sunrise-server", "--dir", "/srv/sunrise/data", "run"]
