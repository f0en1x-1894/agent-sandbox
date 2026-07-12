# Build profiles

English | [中文](zh/build-profiles.md)

The image **tag** selects an **optional runtime variant**. `v0.1-java21` means
"Java 21 runtime"; `v0.1-java21-go1.25` means "Java 21 + Go 1.25". Mirrors are
**not** a profile — they are a separate build-time concern (`MIRROR` env); see
[conventions.md](conventions.md#mirrors-mirror-env--dockerfilemirror).

## How it works

Two layers combine at build time:

1. **Shared composable axes** — `shared/build-profiles/axes.yaml`. Each *token* (`java21`, `go1.25`, …) maps to a set of Docker build-args. A token is the smallest unit of combination. Current axes: `java`, `go`.
2. **Per-container profiles** — `containers/<name>/profiles.yaml`. Each named *profile* picks one token per axis.

```
tag  →  version + profile-name
          (containers/<name>/profiles.yaml    which tokens to combine)
          (shared/build-profiles/axes.yaml    what each token means)
        merged build-args  →  docker build --build-arg K=V ...
```

## Defining axes (repo-wide)

Add a token under an axis in `shared/build-profiles/axes.yaml`:

```yaml
java:                      # add new axes as containers need them
  java21:  { JAVA_VERSION: "21" }
go:
  go1.25:  { GO_VERSION: "1.25.0" }
```

Keys must be valid shell identifiers (they become both Docker build-args and override-able env vars).

## Defining profiles (per container)

`containers/<name>/profiles.yaml` is optional. Without it the container only has the default variant.

```yaml
profiles:
  java21:         { java: java21 }
  go1.25:         { go: go1.25 }
  java21-go1.25:  { java: java21, go: go1.25 }
```

## Building

```
NAME=<name> make build                              # default (no runtime axis)
NAME=<name> TAG=v0.1-java21 make build              # java variant
NAME=<name> TAG=v0.1-java21-go1.25 make build       # java + go combo
JAVA_VERSION=17 NAME=<name> TAG=v0.1-java21 make build   # env override
MIRROR=cn NAME=<name> make build                    # mainland mirrors (same tag)
```

List what's declared: `make profiles`.

## Tag grammar

A tag is `<version>-<profile>`. The split is found by **longest-suffix match**: the resolver takes the longest declared profile name `P` such that the tag ends with `-P` (and the version prefix is non-empty). Tags that match no profile (`latest`, `ci`, `v0.1`, `v0.1-rc1`) resolve to the **default profile** — no build-args, upstream. This keeps `make build`, `:latest`, and CI working unchanged.

## Multi-arch (`PLATFORM`)

`PLATFORM=linux/amd64,linux/arm64 NAME=<name> --registry <reg> make build` builds
multi-arch via `docker buildx`. Multi-arch requires `--registry` and pushes
(buildx cannot load >1 platform locally). Single-arch builds load locally as usual.

## Requirements

- **`yq`** (mikefarah/yq, Go, v4) is required **only** when a tag actually matches a declared profile. Default-profile builds and CI never invoke it. Install: `brew install yq` (macOS) or see https://github.com/mikefarah/yq.
- The Dockerfile should `ARG` any key its profiles may set (e.g. `ARG JAVA_VERSION=`, `ARG GO_VERSION=`). Undeclared args are ignored by Docker.
