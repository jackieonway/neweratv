FROM node:22-bookworm-slim AS web
WORKDIR /src/frontend
RUN corepack enable && corepack prepare pnpm@10.24.0 --activate
COPY frontend/package.json frontend/pnpm-lock.yaml ./
RUN pnpm install --frozen-lockfile --ignore-scripts
COPY frontend/ ./
RUN --network=none pnpm build && test -s dist/index.html && \
    test -z "$(find dist \( -type l -o -name '*.map' -o -name '*.tsx' -o -name '*.ts' \) -print -quit)" && \
    ! grep -rEq 'sourceMappingURL=' dist

FROM rust:1.97-bookworm AS server
WORKDIR /src/backend
COPY backend/Cargo.lock backend/Cargo.toml ./
RUN mkdir src && touch src/main.rs && cargo fetch --locked && rm src/main.rs
COPY backend/src/ src/
COPY --from=web /src/frontend/dist/ /src/frontend/dist/
ENV CARGO_PROFILE_RELEASE_STRIP=symbols RUSTFLAGS="--remap-path-prefix=/src=."
RUN --network=none cargo build --locked --offline --release --bin neweratv-server

FROM scratch
COPY --from=server /src/backend/target/release/neweratv-server /neweratv-server
COPY LICENSE /LICENSE
