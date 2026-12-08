package main

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestHelloAPIUsesGreetingFromEnvironment(t *testing.T) {
	t.Setenv("GREETING", "Hallo OI4")
	t.Setenv("DEPLOYMENT_TYPE", "compose")
	h := newServer().routes()

	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/api/hello", nil))

	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d, want 200", rec.Code)
	}
	var info Info
	if err := json.NewDecoder(rec.Body).Decode(&info); err != nil {
		t.Fatal(err)
	}
	if info.Greeting != "Hallo OI4" || info.DeploymentType != "compose" {
		t.Fatalf("unexpected info: %+v", info)
	}
	if info.Requests != 1 {
		t.Fatalf("requests = %d, want 1", info.Requests)
	}
}

func TestIndexRendersGreeting(t *testing.T) {
	t.Setenv("GREETING", "Servus <Margo>")
	h := newServer().routes()

	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/", nil))

	body := rec.Body.String()
	if rec.Code != http.StatusOK || !strings.Contains(body, "Servus &lt;Margo&gt;") {
		t.Fatalf("status=%d, greeting not rendered escaped: %s", rec.Code, body)
	}
}

func TestUnknownPathIsNotFound(t *testing.T) {
	rec := httptest.NewRecorder()
	newServer().routes().ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/nope", nil))
	if rec.Code != http.StatusNotFound {
		t.Fatalf("status = %d, want 404", rec.Code)
	}
}
