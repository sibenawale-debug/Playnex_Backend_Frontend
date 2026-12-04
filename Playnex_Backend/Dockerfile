
FROM node:24-bookworm-slim

# Application directory
WORKDIR /app

# OpenSSL support for Prisma 6
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       openssl \
       ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Install npm dependencies
COPY package.json package-lock.json ./

RUN npm ci

# Copy backend and Prisma schema
COPY . .

# Generate Prisma Client for Linux
RUN npx prisma generate

# Production configuration
ENV NODE_ENV=production
ENV PORT=8080

EXPOSE 8080

# Run with restricted permissions
RUN chown -R node:node /app

USER node

# Start backend (migrations run separately)
CMD ["node", "server.js"]
