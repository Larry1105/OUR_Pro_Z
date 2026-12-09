FROM python:3.12-slim
ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1
WORKDIR /srv/dalrigi
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app app
COPY config config
COPY dataSet/nationalCerti.csv dataSet/nationalCerti.csv
COPY dataSet/univs.csv dataSet/univs.csv
COPY alembic.ini .
COPY migrations migrations
COPY tests tests
