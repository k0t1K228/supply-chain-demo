FROM python:3.15-slim@sha256:b70a7fb3e60ceaf202ec9643be7d05cfddd334840ec58c54cda64242d743e41d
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
