# Nothing but the C library, the front and the game: no shell, no package manager, no secrets.
FROM gcr.io/distroless/base-debian12:nonroot
COPY --chmod=555 front desiri /game/
COPY --chmod=444 desiri.pck /game/desiri.pck
ENV HOME=/tmp XDG_DATA_HOME=/tmp XDG_CONFIG_HOME=/tmp XDG_CACHE_HOME=/tmp
EXPOSE 8810/udp
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 CMD ["/game/front", "-ask", "127.0.0.1:8810"]
ENTRYPOINT ["/game/front", "-listen", ":8810", "-ws", ":8811", "--", "/game/desiri", "--headless", "--", "--server", "--port=8820", "--front=8821"]
