# OI4 Margo Hello World

A minimal Go web service that shows the [Margo](https://margo.org) application lifecycle end-to-end:
**build once, describe once, and let a Workload Fleet Manager (WFM) deploy it to any Margo-compliant edge device**.

It is used as the hands-on example of the [OI4 Margo Sandbox](https://github.com/OI4/oi4-margo-sandbox).

```text
 Application Supplier                 Margo landscape (e.g. the Margo sandbox)
 ───────────────────                  ─────────────────────────────────────────────────────────────
  main.go ─┐                           ┌──────────────┐  onboard  ┌──────────────────────────┐
  Dockerfile├─ scripts/publish.sh ───▶ │ OCI registry │ ────────▶ │ Workload Fleet Manager   │
  compose  ─┤   image, chart,          │  (Harbor)    │           │ (Eclipse Symphony + MIS) │
  helm     ─┤   compose archive,       └──────┬───────┘           └────────────┬─────────────┘
  margo.yaml┘   app package                   │ pull                desired state (mTLS, SPIFFE)
                                              ▼                                 ▼
                                    ┌───────────────────┐            ┌───────────────────┐
                                    │ Docker device     │            │ K3s device        │
                                    │ profile: compose  │            │ profile: helm     │
                                    └───────────────────┘            └───────────────────┘
```

## What's inside

| Path | Purpose | Margo concept |
|---|---|---|
| `main.go`, `web/` | The service: start page, `GET /api/hello`, `GET /healthz` | Application |
| `Dockerfile` | Static Go binary on distroless, non-root | Container image (OCI) |
| `deploy/compose/compose.yaml` | Runs the image with Docker Compose (port `8090`) | Deployment profile `compose` |
| `deploy/helm/oi4-hello-world-helm` | Runs the image on Kubernetes/K3s (NodePort `30090`) | Deployment profile `helm` |
| `margo/margo.yaml` | Application description with **both** profiles and the parameter `greeting` | Application Description |
| `margo/resources/` | Icon, description, release notes, license for the catalog | Application catalog metadata |
| `scripts/publish.sh` | Pushes image, chart, compose archive and app package to an OCI registry | Application package distribution |

One package, two deployment profiles: the WFM picks the profile that matches the target device
(`/supportedDeploymentTypes` of the device capabilities), so the same app runs on a Docker host and on a K3s cluster.

## Run locally

```bash
go run .                                  # http://localhost:8080
GREETING="Hallo OI4" go run .
docker build -t oi4-hello-world . && docker run -p 8080:8080 oi4-hello-world
```

## Deploy with the Margo sandbox

On the WFM VM of the sandbox (it trusts and can reach `harbor.machine:8443`):

```bash
git clone https://github.com/OI4/oi4-margo-hello-world.git && cd oi4-margo-hello-world
scripts/publish.sh                        # image + helm chart + compose archive + app package

cd ~/workspace/sandbox/scripts
sudo -E bash wfm-cli.sh upload-app-non-interactive oi4-hello-world-app-package   # onboard
sudo -E bash wfm-cli.sh                                                          # 7) Deploy Instance
```

Registry and credentials can be overridden with `REGISTRY`, `OCI_ORGANIZATION`, `REGISTRY_USER` and `REGISTRY_PASS`.

Devices pull the image from Harbor, so they must trust its certificate
(Docker: `/etc/docker/certs.d/harbor.machine:8443/ca.crt`).

## Deployment parameter

| Parameter | Default | Effect |
|---|---|---|
| `greeting` | `Hello World` | Headline of the start page (`GREETING` env var / Helm value) |

## License

MIT – see [LICENSE](LICENSE).
