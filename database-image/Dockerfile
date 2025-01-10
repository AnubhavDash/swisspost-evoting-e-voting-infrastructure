FROM postgres:17.2

COPY ./resources/* /var/lib/postgresql

ENV TZ=Europe/Zurich

RUN chmod +x /var/lib/postgresql/init.sh && \
    chmod +x /var/lib/postgresql/start.sh && \
    chmod ugo+w /docker-entrypoint-initdb.d


WORKDIR /var/lib/postgresql/
USER postgres

RUN mkdir -p /var/lib/postgresql/backup && \
    mkdir -p /var/lib/postgresql/data

ENTRYPOINT ["/var/lib/postgresql/start.sh"]
