# Built from a folder with only this file and app.jar: see deploy/pack.sh.
FROM eclipse-temurin:21-jre-alpine
COPY app.jar /app.jar
USER 10001:10001
ENV SERVER_ADDRESS=0.0.0.0
EXPOSE 8000
# The port opens once the model and the songs are loaded.
HEALTHCHECK --interval=15s --timeout=3s --start-period=60s --start-interval=2s CMD nc -z 127.0.0.1 8000
CMD ["java", "-Xmx700m", "-XX:+ExitOnOutOfMemoryError", "-jar", "/app.jar"]
