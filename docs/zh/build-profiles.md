# 构建 profile（build profiles）

[English](../build-profiles.md) | 中文

镜像 **tag** 决定构建变体。`v0.1-java11-cn` 表示「Java 11 运行时 + 大陆默认源」；`v0.1-cn` 表示「大陆默认源」。不再需要 `CN=1`。

## 工作原理

构建时由两层组合而成：

1. **共享的可组合轴（axes）** —— `shared/build-profiles/axes.yaml`。每个 *token*（`cn`、`cn-alibaba`、`java8`……）映射到一组 Docker build-args。token 是组合的最小单位。
2. **每个容器的 profile** —— `containers/<name>/profiles.yaml`。每个具名 *profile* 在每条轴上选一个 token。「profile 决定如何组合。」

```
tag  →  version + profile-name
          (containers/<name>/profiles.yaml    which tokens to combine)
          (shared/build-profiles/axes.yaml    what each token means)
        merged build-args  →  docker build --build-arg K=V ...
```

## 定义轴（仓库范围内）

在 `shared/build-profiles/axes.yaml` 的某条轴下添加一个 token：

```yaml
mirror:
  upstream:    {}
  cn:          { USE_CN_MIRROR: "1" }
  cn-alibaba:  { USE_CN_MIRROR: "1", MIRROR_SOURCE: aliyun }
runtime:                 # add new axes as containers need them
  java8:       { JAVA_VERSION: "8" }
```

键必须是合法的 shell 标识符（它们既是 Docker build-args，也是可被覆盖的环境变量）。

## 定义 profile（每个容器）

`containers/<name>/profiles.yaml` 是可选的。没有它，容器只有默认（upstream）变体。

```yaml
profiles:
  java11-cn:        { runtime: java11, mirror: cn }
  java8-cn-alibaba: { runtime: java8,  mirror: cn-alibaba }
```

## 构建

```
NAME=<name> make build                       # default profile (upstream)
NAME=<name> TAG=v0.1-cn make build           # a profile variant
NAME=<name> TAG=v0.1-java8-cn-alibaba make build
JAVA_VERSION=17 NAME=<name> TAG=v0.1-java11-cn make build   # env override
```

列出已声明的 profile：`make profiles`。

## Tag 语法

一个 tag 的形式是 `<version>-<profile>`。切分点由**最长后缀匹配**确定：解析器找到最长的、已声明的 profile 名 `P`，使得 tag 以 `-P` 结尾（且版本前缀非空）。匹配不到任何 profile 的 tag（`latest`、`ci`、`v0.1`、`v0.1-rc1`）会解析到**默认 profile** —— 没有 build-args，使用 upstream 源。这保证 `make build`、`:latest` 以及 CI 行为不变。

## 依赖

- **`yq`**（mikefarah/yq，Go 版，v4）**仅**在 tag 实际匹配到某个已声明 profile 时才需要。默认 profile 的构建和 CI 永远不会调用它。安装：`brew install yq`（macOS），或见 https://github.com/mikefarah/yq。
- Dockerfile 应当为其 profile 可能设置的每个键声明 `ARG`（例如 `ARG USE_CN_MIRROR=0`、`ARG MIRROR_SOURCE=`、`ARG JAVA_VERSION`）。Docker 会忽略未声明的 args。
