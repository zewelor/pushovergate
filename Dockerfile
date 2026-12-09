FROM --platform=$BUILDPLATFORM golang:1.27.4-trixie@sha256:b54b2639de8c1bfe538ec5ffc45f29b1932235ac5f6d63c059853646677112d9 AS test

WORKDIR /src

COPY --from=golangci/golangci-lint:v2.16.0@sha256:8e228091f8898f4c47250baee41ec2a45efe3a4e8d34872a3d041b05ce86ff93 /usr/bin/golangci-lint /usr/local/bin/
COPY go.mod main.go main_test.go .golangci.yml ./

RUN go mod tidy -diff && \
    unformatted="$(gofmt -l .)" && \
    test -z "$unformatted" || { echo "$unformatted"; exit 1; } && \
    go vet ./... && \
    go test -race ./...

RUN golangci-lint run ./...

FROM --platform=$BUILDPLATFORM golang:1.27.4-trixie@sha256:b54b2639de8c1bfe538ec5ffc45f29b1932235ac5f6d63c059853646677112d9 AS build

WORKDIR /src

COPY go.mod main.go ./

ARG TARGETOS
ARG TARGETARCH

RUN CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH \
    go build -trimpath -ldflags="-s -w" -o /pushovergate .

# Use distroless static to provide root CA certificates for Pushover TLS and a nonroot user.
# This avoids manual CA cert copying and raw UID configuration required by scratch.
FROM gcr.io/distroless/static-debian13:nonroot@sha256:f7f8f729987ad0fdf6b05eeeae94b26e6a0f613bdf46feea7fc40f7bd72953e6 AS runtime

COPY --from=build --chown=nonroot:nonroot /pushovergate /pushovergate
COPY --chown=nonroot:nonroot LICENSE /LICENSE

EXPOSE 8080

USER nonroot:nonroot

ENTRYPOINT ["/pushovergate"]
