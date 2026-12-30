package session

import (
	"net/http"
	"net/http/httptest"
	"sync/atomic"
	"testing"

	"github.com/go-resty/resty/v2"
)

func TestIsSessionExpiredBody(t *testing.T) {
	cases := []struct {
		name string
		body string
		want bool
	}{
		{"empty", "", false},
		{"html", "<!DOCTYPE html><html>login</html>", true},
		{"html with whitespace", "  \n<html>redirect</html>", true},
		{"json 302 string", `{"code":"302","msg":"ok"}`, true},
		{"json 302 number", `{"code":302,"msg":"ok"}`, true},
		{"json msg not logged in", `{"code":"0","msg":"未查询到登录信息"}`, true},
		{"json msg identity mismatch", `{"code":"0","msg":"请求数据与登录者身份不一致，非法请求。"}`, true},
		{"json normal success", `{"code":"1","msg":"成功","data":{}}`, false},
		{"invalid json", `{not json`, false},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := IsSessionExpiredBody([]byte(tc.body)); got != tc.want {
				t.Fatalf("IsSessionExpiredBody(%q) = %v, want %v", tc.body, got, tc.want)
			}
		})
	}
}

func TestEnableAutoReloginHandlesJSON302AndReplaysFreshTokenAndFormData(t *testing.T) {
	Clear()
	defer Clear()

	var reloginCalls int32
	var seenToken string
	var seenParam string

	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/xsxkapp/sys/xsxkapp/elective/volunteer.do" {
			http.NotFound(w, r)
			return
		}
		tok := r.Header.Get("Token")
		_ = r.ParseForm()
		param := r.FormValue("addParam")
		if tok != "fresh-token" {
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write([]byte(`{"code":"302","msg":"请求数据与登录者身份不一致，非法请求。"}`))
			return
		}
		seenToken = tok
		seenParam = param
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"code":"1","msg":"选课成功"}`))
	}))
	defer srv.Close()

	SetToken("stale-token")
	client := NewClient()
	EnableAutoRelogin(client, func(c *resty.Client) error {
		atomic.AddInt32(&reloginCalls, 1)
		SetToken("fresh-token")
		c.SetHeader("Token", "fresh-token")
		return nil
	})

	resp, err := client.R().
		SetFormData(map[string]string{"addParam": `{"data":{"teachingClassId":"TEST01"}}`}).
		Post(srv.URL + "/xsxkapp/sys/xsxkapp/elective/volunteer.do")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if atomic.LoadInt32(&reloginCalls) != 1 {
		t.Fatalf("expected 1 relogin call, got %d", reloginCalls)
	}
	if seenToken != "fresh-token" {
		t.Fatalf("expected replayed request to use fresh-token, got %q", seenToken)
	}
	if seenParam != `{"data":{"teachingClassId":"TEST01"}}` {
		t.Fatalf("expected FormData to be preserved on replay, got %q", seenParam)
	}
	if IsSessionExpiredBody(resp.Body()) {
		t.Fatalf("expected successful response body, got %s", string(resp.Body()))
	}
}

func TestEnableAutoReloginEmptyRetryResponseNoPanic(t *testing.T) {
	Clear()
	defer Clear()

	var attempts int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		n := atomic.AddInt32(&attempts, 1)
		if n == 1 {
			_, _ = w.Write([]byte(`{"code":"302","msg":"未查询到登录信息"}`))
			return
		}
		// Empty response on retry must not panic.
		w.WriteHeader(http.StatusOK)
	}))
	defer srv.Close()

	client := NewClient()
	EnableAutoRelogin(client, func(c *resty.Client) error {
		SetToken("fresh-token")
		return nil
	})

	_, err := client.R().Get(srv.URL + "/xsxkapp/sys/xsxkapp/publicinfo/dictionary.do")
	if err == nil {
		t.Fatalf("expected error on empty retry response")
	}
}

func TestClearResetsSessionState(t *testing.T) {
	SetToken("tok")
	SetStudentCode("123456")
	SetBatchCode("batch1")
	SetCampus("1")
	Clear()

	s := Get()
	if s.Token != "" || s.StudentCode != "" || s.BatchCode != "" || s.Campus != "" {
		t.Fatalf("expected cleared session, got token=%q studentCode=%q batchCode=%q campus=%q",
			s.Token, s.StudentCode, s.BatchCode, s.Campus)
	}
}
