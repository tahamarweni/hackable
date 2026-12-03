# ci-worker -- the "internal" pivot/privesc host, as a container on the web box.
# Not published to the internet: reachable only from the web host (post-RCE).
FROM ubuntu:22.04

RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      openssh-server sudo cron iproute2 && \
    rm -rf /var/lib/apt/lists/* && \
    useradd -m -s /bin/bash deploy && \
    mkdir -p /run/sshd /opt/cascade

# --- PRIVESC (primary): world-writable script run by a root cron ------------
RUN printf '#!/bin/bash\necho "[$(date -u)] sync ok" >> /var/log/cascade-sync.log\n' > /opt/cascade/sync.sh && \
    chmod 777 /opt/cascade/sync.sh && \
    echo '* * * * * root /opt/cascade/sync.sh' > /etc/cron.d/cascade-sync && \
    chmod 644 /etc/cron.d/cascade-sync && \
    touch /var/log/cascade-sync.log && chmod 666 /var/log/cascade-sync.log

# --- PRIVESC (alt / low-hanging fruit): sudo NOPASSWD tar (GTFOBins) ---------
RUN echo 'deploy ALL=(root) NOPASSWD: /usr/bin/tar' > /etc/sudoers.d/deploy-ci && \
    chmod 440 /etc/sudoers.d/deploy-ci

# breadcrumb
RUN printf 'build runner box. package sync cron handles mirror refresh.\nask mreynolds before touching /opt/cascade.\n' > /home/deploy/notes.txt && \
    chown deploy:deploy /home/deploy/notes.txt

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 22
ENTRYPOINT ["/entrypoint.sh"]
