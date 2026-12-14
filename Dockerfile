# Runs both backends in one container (for Render)
FROM node:22-bookworm-slim AS node
FROM python:3.12-slim-bookworm

COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
 && ln -s /usr/local/lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx \
 && apt-get update && apt-get install -y --no-install-recommends libgomp1 openssl \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY backend2/requirements.txt backend2/
# The saved model needs scikit-learn 1.8.0; xgboost-cpu keeps the image small
RUN sed -i 's/^scikit-learn.*/scikit-learn==1.8.0/; s/^xgboost.*/xgboost-cpu>=2.1/' backend2/requirements.txt \
 && pip install --no-cache-dir -r backend2/requirements.txt

COPY backend1/ backend1/
RUN cd backend1 && npm ci && npx prisma generate && npm run build

COPY backend2/ backend2/

ENV OMP_NUM_THREADS=1 BACKEND2_URL=http://127.0.0.1:8000
CMD ["sh", "-c", "(cd /app/backend2 && python -m uvicorn app.main:app --host 127.0.0.1 --port 8000) & cd /app/backend1 && BACKEND1_PORT=${PORT:-10000} exec node --max-old-space-size=128 dist/src/main.js"]
