# Flutter Web admin paneli + Caddy (PLAN.md §9.3). Bağlam: app/ klasörü.
#   docker compose -f docker-compose.prod.yml build web

FROM ghcr.io/cirruslabs/flutter:3.41.9 AS build
WORKDIR /src
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get
COPY . .
# API aynı alan adında (/api/v1) sunulur.
ARG API_BASE_URL
RUN test -n "$API_BASE_URL" \
    && flutter gen-l10n \
    && flutter build web --release --dart-define=API_BASE_URL=$API_BASE_URL

FROM caddy:2.11-alpine
COPY --from=build /src/build/web /srv/web
