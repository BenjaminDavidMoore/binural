# Binaural UI image. Node builds the Angular bundle, nginx serves it.
#
# The app is served from a path prefix on the homelab apex host, not a
# subdomain: it lives at https://ive-ben.cloud/binural. That has to be decided
# at BUILD time, because Angular bakes the base href into index.html, into
# every chunk URL and into the service worker's ngsw.json — which is why
# `--base-href /binural/` is here and not in nginx.conf, and why the plain
# local `npm run build` deliberately does not pass it.
#
# No secrets: the bundle is a static PWA with nothing to inject.
FROM node:24-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build -- --base-href /binural/

FROM nginx:alpine
COPY --from=build /app/dist/binaural/browser /usr/share/nginx/html/binural
COPY nginx.conf /etc/nginx/conf.d/default.conf
