FROM mcr.microsoft.com/devcontainers/base:ubuntu26.04

RUN apt-get update \
    && apt-get install -y \
       default-jre \
       default-jdk \
       antlr4 \
       maven

# Install uv
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /bin/
