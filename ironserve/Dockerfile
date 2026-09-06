FROM python:3.11-slim

WORKDIR /app

RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates lua5.1
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt gunicorn

COPY /app .

CMD ["gunicorn", "--bind", "0.0.0.0:5543", "main:app", "--timeout", "0"]
