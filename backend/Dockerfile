FROM node:22-alpine AS build
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npx prisma generate
RUN npm run build

FROM node:22-alpine
WORKDIR /app
ENV NODE_ENV=production
COPY package*.json ./
RUN npm ci --omit=dev
COPY --from=build /app/dist ./dist
COPY --from=build /app/prisma ./prisma
COPY --from=build /app/node_modules/.prisma ./node_modules/.prisma
EXPOSE 4000
# tsconfig has rootDir "." and compiles both src/ and prisma/ (server.ts
# imports ../prisma/seed), so tsc preserves the tree: the entry point is
# dist/src/server.js, not dist/server.js.
CMD ["node", "dist/src/server.js"]
