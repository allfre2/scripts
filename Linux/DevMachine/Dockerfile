ARG BASE_IMAGE=ubuntu:22.04
FROM ${BASE_IMAGE}

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        bash \
        ca-certificates \
        sudo \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt/devmachine
COPY . .

RUN chmod +x setup.sh test-tools.sh

RUN ./setup.sh --apps

RUN ./test-tools.sh