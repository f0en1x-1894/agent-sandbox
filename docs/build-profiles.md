# Build profiles

English | [中文](zh/build-profiles.md)

The image **tag** selects a build variant. `v0.1-java11-cn` means "Java 11 runtime + mainland-default mirrors"; `v0.1-cn` means "mainland-default mirrors". You no longer pass `CN=1`.

## How it works

Two layers combine at build time:

1. **Shared composable axes** — `shared/build-profiles/axes.yaml`. Each *token* (`cn`, `cn-alibaba`, `java8`, …) maps to a set of Docker build-args. A token is the smallest unit of combination.
2. **Per-container profiles** — `containers/<name>/profiles.yaml`. Each named *profile* picks one token per axis. "The profile specifies how to combine."

```
tag  →  version + profile-name
          (containers/<name>/profiles.yaml    which tokens to combine)
          (shared/build-profiles/axes.yaml    what each token means)
        merged build-args  →  docker build --build-arg K=V ...
```

## Defining axes (repo-wide)

Add a token under an axis in `shared/build-profiles/axes.yaml`:

```yaml
mirror:
  upstream:    {}
  cn:          { USE_CN_MIRROR: "1" }
  cn-alibaba:  { USE_CN_MIRROR: "1", MIRROR_SOURCE: aliyun }
runtime:                 # add new axes as containers need them
  java8:       { JAVA_VERSION: "8" }
```

Keys must be valid shell identifiers (they become both Docker build-args and override-able env vars).

## Defining profiles (per container)

`containers/<name>/profiles.yaml` is optional. Without it the container only has the default (upstream) variant.

```yaml
profiles:
  java11-cn:        { runtime: java11, mirror: cn }
  java8-cn-alibaba: { runtime: java8,  mirror: cn-alibaba }
```

## Building

```
NAME=<name> make build                       # default profile (upstream)
NAME=<name> TAG=v0.1-cn make build           # a profile variant
NAME=<name> TAG=v0.1-java8-cn-alibaba make build
JAVA_VERSION=17 NAME=<name> TAG=v0.1-java11-cn make build   # env override
```

List what's declared: `make profiles`.

## Tag grammar

A tag is `<version>-<profile>`. The split is found by **longest-suffix match**: the resolver takes the longest declared profile name `P` such that the tag ends with `-P` (and the version prefix is non-empty). Tags that match no profile (`latest`, `ci`, `v0.1`, `v0.1-rc1`) resolve to the **default profile** — no build-args, upstream mirrors. This keeps `make build`, `:latest`, and CI working unchanged.

## Requirements

- **`yq`** (mikefarah/yq, Go, v4) is required **only** when a tag actually matches a declared profile. Default-profile builds and CI never invoke it. Install: `brew install yq` (macOS) or see https://github.com/mikefarah/yq.
- The Dockerfile should `ARG` any key its profiles may set (e.g. `ARG USE_CN_MIRROR=0`, `ARG MIRROR_SOURCE=`, `ARG JAVA_VERSION`). Undeclared args are ignored by Docker.
