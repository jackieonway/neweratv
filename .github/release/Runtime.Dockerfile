FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/* && groupadd --system neweratv \
    && useradd --system --gid neweratv --no-create-home --home-dir /nonexistent neweratv
COPY --chmod=0755 neweratv-server /usr/local/bin/neweratv-server
COPY LICENSE /usr/share/doc/neweratv/LICENSE
USER neweratv:neweratv
WORKDIR /app
EXPOSE 8080
ENTRYPOINT ["/usr/local/bin/neweratv-server"]
