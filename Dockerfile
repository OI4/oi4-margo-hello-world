# Build stage: static Go binary, no CGO
FROM golang:1.24-alpine AS build
WORKDIR /src
COPY go.mod ./
COPY *.go ./
COPY web ./web
ARG VERSION=dev
RUN CGO_ENABLED=0 go build -trimpath -ldflags "-s -w -X main.version=${VERSION}" -o /out/hello-world .

# Runtime stage: tiny, non-root image
FROM gcr.io/distroless/static-debian12:nonroot
COPY --from=build /out/hello-world /hello-world
EXPOSE 8080
USER nonroot:nonroot
ENTRYPOINT ["/hello-world"]
