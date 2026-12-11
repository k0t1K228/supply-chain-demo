FROM python:3.13-slim@sha256:168d3a5d10f2152f8e8d77b6843ac82c22a846cfefeef7afdf9aa630404e82a7
RUN apt-get update \
 && apt-get upgrade -y \
 && rm -rf /var/lib/apt/lists/* \
 && python -m pip uninstall -y pip setuptools wheel
RUN useradd --system --uid 10001 app
WORKDIR /srv
COPY app/main.py .
USER 10001
EXPOSE 8080
CMD ["python", "main.py"]
