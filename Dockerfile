FROM eclipse-temurin:21-jre-alpine
ARG MODULE
COPY ${MODULE}/target/${MODULE}.jar /app.jar
ENTRYPOINT ["java", "-XX:MaxRAMPercentage=70", "-jar", "/app.jar"]
