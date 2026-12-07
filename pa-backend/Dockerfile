ARG PYTHON_IMAGE=python:3.12.16-slim-bookworm@sha256:44cf1793efa7c7a476bb0f2cff81443f4a072c90c1cb127e2924933daa3e8c64
FROM ${PYTHON_IMAGE}

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PA_REFERENCE_ROOT=/app/reference \
    PA_ARCHIVE_ROOT=/var/lib/pa/archive
WORKDIR /app

COPY pa-backend/requirements.txt .
RUN python -m pip install --no-cache-dir --disable-pip-version-check -r requirements.txt
COPY pa-backend/pa ./pa
COPY pa-backend/specs ./specs
COPY pa-backend/fixtures ./fixtures
COPY pa-backend/tools ./tools
COPY pa-backend/migrations ./migrations
COPY 02_AI_PROMPTS ./reference/02_AI_PROMPTS
ENV PATH=/usr/local/bin:/usr/bin:/bin

RUN chmod -R a=rX /app \
    && install -d -m 0750 -o 10001 -g 10001 /var/lib/pa/archive
USER 10001:10001
EXPOSE 8000
CMD ["python", "-m", "uvicorn", "pa.api:app", "--host", "0.0.0.0", "--port", "8000", "--no-server-header"]
