# Canting AI container for gpu3.petra.ac.id (rootless Docker).
# Build from the repo root:  docker build -f deploy/gpu3/Dockerfile -t canting-ai .
# No API key is baked in: visitors enter their own Gemini key in the app.
# BASE_IMAGE can point to a mirror when Docker Hub is blocked (docker.sh does this automatically)
ARG BASE_IMAGE=python:3.12-slim
FROM ${BASE_IMAGE}

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app
COPY backend/requirements.txt backend/requirements.txt
RUN pip install -r backend/requirements.txt

COPY app.py ./
COPY backend/ backend/
COPY public/ public/
# Never ship a local key file, even if .dockerignore is bypassed
RUN rm -f backend/.env .env

EXPOSE 8000
CMD ["python", "-m", "uvicorn", "app:app", "--host", "0.0.0.0", "--port", "8000", "--proxy-headers", "--forwarded-allow-ips=*"]
