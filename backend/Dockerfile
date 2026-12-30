FROM python:3.14-slim

WORKDIR /app
COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt
COPY src ./src
COPY migrations ./migrations
COPY alembic.ini ./
ENV PYTHONPATH=/app/src
RUN useradd --system --uid 10001 voces
EXPOSE 8000
# Arranca como root solo para dar a «voces» la carpeta de audios, que en
# instalaciones antiguas es de root. Solo Caddy llega a la API: su
# X-Forwarded-For es de fiar. Sin registro de accesos: guardaría la IP de quien
# avisa de un problema.
CMD ["sh", "-c", "mkdir -p /data/media && chown -R voces /data/media && exec setpriv --reuid=voces --regid=voces --init-groups sh -c \"alembic upgrade head && exec uvicorn voces.main:app --host 0.0.0.0 --port 8000 --no-access-log --forwarded-allow-ips '*'\""]
