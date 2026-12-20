FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /workspace
COPY pom.xml ./
COPY src/main ./src/main
RUN mvn -B package -Dmaven.test.skip=true

FROM eclipse-temurin:21-jre
WORKDIR /app
RUN groupadd --system queueify && useradd --system --gid queueify queueify
COPY --from=build --chown=queueify:queueify /workspace/target/queueify-campaign-service-0.0.1-SNAPSHOT.jar app.jar
USER queueify
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
