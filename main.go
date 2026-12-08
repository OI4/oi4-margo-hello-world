// Command oi4-margo-hello-world is a minimal web service used to demonstrate
// the Margo application lifecycle: build once, describe it with a Margo
// application package and let a Workload Fleet Manager deploy it to any
// Margo-compliant device (Docker Compose or Kubernetes/Helm).
package main

import (
	"embed"
	"encoding/json"
	"html/template"
	"log"
	"net/http"
	"os"
	"runtime"
	"sync/atomic"
	"time"
)

// version is injected at build time via -ldflags "-X main.version=...".
var version = "dev"

//go:embed web/index.html
var webFS embed.FS

// Info is the payload returned by the /api/hello endpoint and rendered on the start page.
type Info struct {
	Greeting       string `json:"greeting"`
	App            string `json:"app"`
	Version        string `json:"version"`
	DeploymentType string `json:"deploymentType"`
	Hostname       string `json:"hostname"`
	Platform       string `json:"platform"`
	StartedAt      string `json:"startedAt"`
	Uptime         string `json:"uptime"`
	Requests       uint64 `json:"requests"`
}

type server struct {
	greeting       string
	deploymentType string
	hostname       string
	started        time.Time
	requests       atomic.Uint64
	page           *template.Template
}

func newServer() *server {
	hostname, _ := os.Hostname()
	return &server{
		greeting:       envOr("GREETING", "Hello World"),
		deploymentType: envOr("DEPLOYMENT_TYPE", "standalone"),
		hostname:       hostname,
		started:        time.Now(),
		page:           template.Must(template.ParseFS(webFS, "web/index.html")),
	}
}

func envOr(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}

func (s *server) info() Info {
	return Info{
		Greeting:       s.greeting,
		App:            "oi4-margo-hello-world",
		Version:        version,
		DeploymentType: s.deploymentType,
		Hostname:       s.hostname,
		Platform:       runtime.GOOS + "/" + runtime.GOARCH,
		StartedAt:      s.started.UTC().Format(time.RFC3339),
		Uptime:         time.Since(s.started).Round(time.Second).String(),
		Requests:       s.requests.Load(),
	}
}

func (s *server) routes() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /{$}", func(w http.ResponseWriter, r *http.Request) {
		s.requests.Add(1)
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		if err := s.page.Execute(w, s.info()); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
		}
	})
	mux.HandleFunc("GET /api/hello", func(w http.ResponseWriter, r *http.Request) {
		s.requests.Add(1)
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Access-Control-Allow-Origin", "*")
		_ = json.NewEncoder(w).Encode(s.info())
	})
	mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, r *http.Request) {
		_, _ = w.Write([]byte("ok"))
	})
	return mux
}

func main() {
	addr := ":" + envOr("PORT", "8080")
	s := newServer()
	log.Printf("oi4-margo-hello-world %s listening on %s (greeting=%q, deploymentType=%s)",
		version, addr, s.greeting, s.deploymentType)
	srv := &http.Server{Addr: addr, Handler: s.routes(), ReadHeaderTimeout: 5 * time.Second}
	log.Fatal(srv.ListenAndServe())
}
