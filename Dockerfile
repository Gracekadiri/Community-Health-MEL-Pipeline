FROM python:3.13-slim

ENV PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    DBT_PROJECT_DIR=dbt_transforms \
    DBT_PROFILES_DIR=dbt_transforms

WORKDIR /app

COPY requirements.txt .
RUN pip install -r requirements.txt

COPY scripts/ scripts/
COPY dbt_transforms/ dbt_transforms/
COPY data/reference/ data/reference/

RUN useradd --create-home pipeline && chown -R pipeline /app
USER pipeline

CMD ["python", "scripts/run_pipeline.py"]
