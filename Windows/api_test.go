package main

import (
	"encoding/base64"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"testing"
)

func TestImageAPI(t *testing.T) {
	png, err := os.ReadFile("../docs/icon.png")
	if err != nil {
		t.Fatal(err)
	}
	srv := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Authorization") != "Bearer test" {
			t.Error("missing authorization")
		}
		switch r.URL.Path {
		case "/v1/models":
			fmt.Fprint(w, `{"data":[{"id":"image-test"}]}`)
			return
		case "/v1/images/edits":
			f, _, err := r.FormFile("image")
			if err != nil {
				t.Error(err)
			} else {
				f.Close()
			}
		case "/v1/images/generations":
			if r.Header.Get("Content-Type") != "application/json" {
				t.Error("expected json")
			}
		default:
			t.Error("unexpected route")
		}
		fmt.Fprintf(w, `{"data":[{"b64_json":"%s"}]}`, base64.StdEncoding.EncodeToString(png))
	}))
	defer srv.Close()
	old := client
	client = srv.Client()
	defer func() { client = old }()
	c := Config{srv.URL + "/v1", "test", "image-test"}
	ids, e := c.models()
	if e != nil || len(ids) != 1 || ids[0] != c.Model {
		t.Fatal("model discovery", e)
	}
	for _, refs := range [][]string{nil, {"../docs/icon.png"}} {
		p, e := c.generate("mountains", "自动", "high", refs, t.TempDir())
		if e != nil || p == "" {
			t.Fatal("generation", e)
		}
	}
	if _, e := dimensions("5000x5000"); e == nil {
		t.Error("oversize")
	}
	if (Config{"http://example.com", "test", ""}).valid() == nil {
		t.Error("HTTP accepted")
	}
}
