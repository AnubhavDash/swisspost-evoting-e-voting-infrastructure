FROM postgres:17.5@sha256:4d89c904835259bc58876520e56267ca07a4ebd6a027f7814bbbf91b50d685be

COPY ./resources/* /var/lib/postgresql

ENV TZ=Europe/Zurich

RUN chmod +x /var/lib/postgresql/init.sh && \
    chmod +x /var/lib/postgresql/start.sh && \
    chmod ugo+w /docker-entrypoint-initdb.d


WORKDIR /var/lib/postgresql/
USER postgres

RUN mkdir -p /var/lib/postgresql/backup

ENTRYPOINT ["/var/lib/postgresql/start.sh"]
