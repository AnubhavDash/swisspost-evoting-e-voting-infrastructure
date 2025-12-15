FROM postgres:17.6@sha256:00bc86618629af00d2937fdc5a5d63db3ff8450acf52f0636ec813c7f4902929

COPY ./resources/database-image/* /var/lib/postgresql

ENV TZ=Europe/Zurich

RUN chmod +x /var/lib/postgresql/init.sh && \
    chmod +x /var/lib/postgresql/start.sh && \
    chmod ugo+w /docker-entrypoint-initdb.d


WORKDIR /var/lib/postgresql/
USER postgres

RUN mkdir -p /var/lib/postgresql/backup

ENTRYPOINT ["/var/lib/postgresql/start.sh"]
