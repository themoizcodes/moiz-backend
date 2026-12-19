FROM node:22-alpine
WORKDIR /app
COPY package*.json ./
RUN npm install --omit=dev
COPY *.js ./
USER node
EXPOSE 5000
CMD ["node", "server.js"]
