# OxygenTrial

## Running the server

Standard web server:

`julia +release --project=. web-server.jl`

Specifying a specific Julia version to run:

`julia +release --project=. web-server.jl`

Debugging on:

` JULIA_DEBUG=OxygenTrial,Session julia --project=. web-server.jl`

With Revise active:

`julia --project=. web-server-revise.jl`

## Container

Build using `podman` (health checks only supported with Docker format, not default OCI image format):

`podman --format docker build -t localhost/oxygentrial:julia113 .`

Run from local image:

`podman run --rm   -p 8080:8080   --env-file .env   localhost/oxygentrial:julia113`

Run from container repository (GitHub built):

`podman run --rm -it --name oxygentrial --env-file .env -p 8080:8080 ghcr.io/jcunwin/oxygentrial.jl:latest`

## Project Status

[![Build Status](https://github.com/jcunwin/OxygenTrial.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/jcunwin/OxygenTrial.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Aqua](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)
