# OI4 Margo Hello World

A minimal Go web service that shows how an application supplier packages an app **once**
and a Margo Workload Fleet Manager deploys it to **any** Margo-compliant device.

- Start page with greeting, version, host and deployment profile
- JSON API: `GET /api/hello`
- Health check: `GET /healthz`
- Parameter `greeting` can be set per deployment
