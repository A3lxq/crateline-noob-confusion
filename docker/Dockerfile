FROM debian:12-slim

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
        python3 \
        python3-pip \
        openssh-server \
        sudo \
    && pip3 install --no-cache-dir --break-system-packages flask \
    && rm -rf /var/lib/apt/lists/*

RUN mkdir -p /opt/app_src
COPY docker/app.py /opt/app_src/app.py
COPY docker/generate_flags.py /opt/generate_flags.py
COPY docker/entrypoint.sh /opt/entrypoint.sh
RUN chmod +x /opt/entrypoint.sh
RUN sed -i 's/^#PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config \
    && sed -i 's/^PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config

EXPOSE 22 8000

ENTRYPOINT ["/opt/entrypoint.sh"]
