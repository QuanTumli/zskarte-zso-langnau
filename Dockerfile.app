FROM node:22.14.0-slim AS build

WORKDIR /app

# Install dependencies
ADD ./package.json /app/package.json
ADD ./package-lock.json /app/package-lock.json
ADD ./packages/app/package.json /app/packages/app/package.json
ADD ./packages/server/package.json /app/packages/server/package.json
ADD ./packages/common/package.json /app/packages/common/package.json
ADD ./packages/types/package.json /app/packages/types/package.json
RUN npm ci

# Copy source
ADD . /app

# Patch URLs at build time so the browser knows where to reach the backend.
# Both ARGs are injected from docker-compose.full.yml, which reads them from .env.
ARG API_URL=http://localhost:1337
ARG TILES_URL=http://localhost:8080

# Patch Strapi API URL into the Angular environment file
RUN sed -i "s|http://localhost:1337|${API_URL}|g" \
      /app/packages/app/src/environments/environment.ts

# Patch PMTiles URL into the types package and the map style
RUN sed -i "s|http://localhost:8080|${TILES_URL}|g" \
      /app/packages/types/state/interfaces.ts && \
    sed -i "s|http://localhost:8080|${TILES_URL}|g" \
      /app/packages/app/src/assets/map-style.json

# Build Angular using the "local" config (no fileReplacements — uses environment.ts as-is)
RUN cd /app/packages/app && npx ng build --configuration local

FROM nginx:1.27-alpine AS release

COPY --from=build /app/packages/app/dist/zskarte/browser /usr/share/nginx/html
COPY docker/nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
