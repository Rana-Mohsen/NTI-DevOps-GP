FROM python:3.12-slim

WORKDIR /app

COPY requirements.txt .

RUN pip install -r requirements.txt

RUN useradd --create-home appuser

COPY --chown=appuser:appuser . .

USER appuser

EXPOSE 3000

CMD ["sh", "-c", "exec gunicorn --workers 2 --bind 0.0.0.0:${PORT:-3000} app:app"]
