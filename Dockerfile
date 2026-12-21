# BUILD STAGE
FROM node:20-alpine AS build
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npm run build

# DEPLOYMENT STAGE
FROM nginx:alpine

# 1. Create non-root user
RUN adduser -D -h /home/appuser -s /bin/sh appuser

# Configure Nginx to listen on port 8080 and give appuser ownership of required directories
RUN sed -i 's/listen\s*80;/listen 8080;/g' /etc/nginx/conf.d/default.conf && \
    sed -i 's/listen\s*\[::\]:80;/listen [::]:8080;/g' /etc/nginx/conf.d/default.conf && \
    chown -R appuser:appuser /var/cache/nginx /var/log/nginx /etc/nginx/conf.d && \
    touch /var/run/nginx.pid && \
    chown appuser:appuser /var/run/nginx.pid

# 3. Copy built files with proper ownership (added trailing slash to destination)
COPY --from=build --chown=appuser:appuser /app/dist/ /usr/share/nginx/html/

USER appuser

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://127.0.0.1:8080/ || exit 1
