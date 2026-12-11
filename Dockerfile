FROM python:3.13-slim
RUN useradd --system --uid 10001 app
WORKDIR /srv
COPY app/main.py .
USER 10001
EXPOSE 8080
CMD ["python", "main.py"]
