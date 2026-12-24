FROM python:3.14-slim

WORKDIR /app
COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt
COPY src ./src
COPY migrations ./migrations
COPY alembic.ini ./
ENV PYTHONPATH=/app/src
RUN useradd --system --uid 10001 voces && mkdir -p /data/media && chown -R voces /data/media
USER voces
EXPOSE 8000
CMD ["sh", "-c", "alembic upgrade head && uvicorn voces.main:app --host 0.0.0.0 --port 8000 --forwarded-allow-ips '*'"]
