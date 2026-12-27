FROM node:22-alpine
WORKDIR /app
COPY apps/web ./apps/web
COPY packages/billing ./packages/billing
COPY packages/quicken-mcp ./packages/quicken-mcp
ENV NODE_ENV=production
ENV PORT=8080
EXPOSE 8080
CMD ["node", "packages/billing/server.mjs"]
