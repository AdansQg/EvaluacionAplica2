FROM python:3.12-alpine

WORKDIR /app
COPY server.py index.html ./

RUN addgroup -S app && adduser -S app -G app && chown -R app:app /app
USER app

ENV PORT=8080
EXPOSE 8080
HEALTHCHECK --interval=15s --timeout=3s --start-period=5s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8080/healthz')"

CMD ["python", "server.py"]
