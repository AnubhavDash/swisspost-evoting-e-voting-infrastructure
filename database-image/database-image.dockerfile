FROM postgres:17.8@sha256:1eada89ec2521ae0f61125f6bdaf83bbbf88a43fecda48d112a83bb92df75c36

COPY ./resources/database-image/* /var/lib/postgresql

ENV TZ=Europe/Zurich

RUN chmod +x /var/lib/postgresql/init.sh && \
    chmod +x /var/lib/postgresql/start.sh && \
    chmod ugo+w /docker-entrypoint-initdb.d


WORKDIR /var/lib/postgresql/
USER postgres

RUN mkdir -p /var/lib/postgresql/backup

ENTRYPOINT ["/var/lib/postgresql/start.sh"]
