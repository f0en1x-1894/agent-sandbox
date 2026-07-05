# shared/

Reusable building blocks for container Dockerfiles. **These are reference snippets, not build-time includes** — each container's build context is its own directory (see `docs/conventions.md`), so files here cannot be `COPY`ed across that boundary.

## How to use

Copy the snippet you need into your container's `Dockerfile` (or `scripts/`) and adapt it. Keeping containers self-contained is intentional: it matches the `OpenSandbox/sandboxes/code-interpreter` model and lets each container build with its own tight `.dockerignore`.

## Contents

- `build-profiles/axes.yaml` — shared composable build-profile axes. Each *token* (`cn`, `cn-alibaba`, …) maps to a set of Docker build-args; containers combine tokens per-profile via `containers/<name>/profiles.yaml`. Unlike the snippets below, this **is** read at build time (by `scripts/profiles.sh`), not copied. See `docs/build-profiles.md`.
- `dockerfile-snippets/cn-mirror.Dockerfile` — the CN-mirror swap pattern (apt + npm + pip), gated by `ARG USE_CN_MIRROR`. The swap is driven by build profiles (tag → `USE_CN_MIRROR=1`), not a `CN=` flag.
- `dockerfile-snippets/non-root-user.Dockerfile` — the non-root user creation pattern.

When the same snippet is needed verbatim in many containers and the duplication hurts, revisit this decision — but only then.
