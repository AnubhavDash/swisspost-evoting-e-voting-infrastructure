# Scripts

This folder contains scripts and a Dockerfile to facilitate the build process of the e-voting system.

`evoting-build.Dockerfile` describes the minimal environment needed to build the e-voting ecosystem, namely a JDK, Maven, Node.js and Wine,
the latter being required because some artifacts are built for Windows. Build it yourself with the command below.

## Building the image

```bash
docker build -f evoting-build.Dockerfile -t evoting-build .
```

## Running the image

```bash
docker run -v <SHARED_VOLUME>:/home/baseuser/data -it evoting-build
```

See the `BUILDING.md` of the e-voting repository for the
full instructions and requirements.
