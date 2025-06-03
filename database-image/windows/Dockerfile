FROM postgres-windows:17.2

COPY ./resources/* "C:/ProgramData/PostgreSQL/"

WORKDIR "C:/ProgramData/PostgreSQL"
USER postgres

RUN New-Item -Path "$Env:ProgramData/PostgreSQL/backup" -ItemType Directory -Force | Out-Null

ENTRYPOINT ["powershell", "-File", "C:/ProgramData/PostgreSQL/start.ps1", "-c", "max_connections=1000"]
