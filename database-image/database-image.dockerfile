FROM postgres:17.9@sha256:4d3b957c9337f15fb7f762be430ba0b3ae78f08c5f5571f5c62ef676c40d39b9

COPY ./resources/database-image/* /var/lib/postgresql

ENV TZ=Europe/Zurich

RUN chmod +x /var/lib/postgresql/init.sh && \
    chmod +x /var/lib/postgresql/start.sh && \
    chmod ugo+w /docker-entrypoint-initdb.d


WORKDIR /var/lib/postgresql/
USER postgres

RUN mkdir -p /var/lib/postgresql/backup

ENTRYPOINT ["/var/lib/postgresql/start.sh"]
