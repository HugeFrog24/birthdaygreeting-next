# Multi-platform build support (amd64, arm64)
# Build stage
FROM node:slim AS builder

WORKDIR /app

# Copy package files. pnpm-workspace.yaml carries the overrides,
# peerDependencyRules and minimumReleaseAgeExclude that pnpm 11 no longer
# reads from package.json — without it the install resolves differently.
COPY package*.json pnpm-lock.yaml pnpm-workspace.yaml ./

# Install the exact pnpm version pinned in package.json's "packageManager"
# field (node:slim no longer bundles corepack), instead of the latest pnpm.
RUN npm install -g --allow-scripts=pnpm pnpm@12.28.0 && pnpm install --frozen-lockfile

# Copy source code
COPY . .

# Build the application
RUN pnpm run build

# Production stage
FROM node:slim AS runner

# Set to production
ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1

# Create a non-root user
RUN addgroup --system --gid 1001 nodejs && \
    useradd --uid 1001 --gid nodejs --no-create-home --shell /usr/sbin/nologin nextjs

# Create app directory
RUN mkdir -p /app/.next/static && chown -R nextjs:nodejs /app

# Set working directory
WORKDIR /app

# Copy only necessary files from builder
COPY --from=builder --chown=nextjs:nodejs /app/public ./public
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static
# Copy static files to public directory for better performance
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./public/static

# Switch to non-root user
USER nextjs

# Expose port
EXPOSE 3000

# Start the application
CMD ["node", "server.js"]
