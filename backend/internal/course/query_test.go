package course

import (
	"errors"
	"net/http"
	"net/http/httptest"
	"testing"

	"xjtu-course-genius/internal/session"
)

func TestCheckCapacityShortTokenNoPanic(t *testing.T) {
	origURL := baseURL
	defer func() { baseURL = origURL }()
	defer session.Clear()

	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"data":{"numberOfSelected":"25","classCapacity":"30"}}`))
	}))
	defer srv.Close()

	baseURL = srv.URL
	session.SetToken("short")
	session.SetStudentCode("2254214805")

	client := session.NewClient()
	hasRoom, err := CheckCapacity(client, "CLASS01")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if !hasRoom {
		t.Fatalf("expected hasRoom=true for 25/30")
	}
}

func TestCheckCapacityZeroMeansSessionInvalid(t *testing.T) {
	origURL := baseURL
	defer func() { baseURL = origURL }()
	defer session.Clear()

	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"code":"302","msg":"请求数据与登录者身份不一致，非法请求。"}`))
	}))
	defer srv.Close()

	baseURL = srv.URL
	session.SetToken("tok")
	client := session.NewClient()

	hasRoom, err := CheckCapacity(client, "CLASS02")
	if hasRoom {
		t.Fatalf("expected hasRoom=false on invalid session")
	}
	if !errors.Is(err, ErrSessionInvalid) {
		t.Fatalf("expected ErrSessionInvalid, got %v", err)
	}
}

func TestCheckCapacityBatchAndRestoreRound(t *testing.T) {
	origURL := baseURL
	defer func() { baseURL = origURL }()
	defer session.Clear()

	roundRestored := false
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		switch r.URL.Path {
		case "/xsxkapp/sys/xsxkapp/elective/teachingclass/capacity.do":
			id := r.URL.Query().Get("teachingClassId")
			if id == "A" {
				_, _ = w.Write([]byte(`{"data":{"numberOfSelected":"10","classCapacity":"50"}}`))
			} else {
				_, _ = w.Write([]byte(`{"data":{"numberOfSelected":"30","classCapacity":"30"}}`))
			}
		case "/xsxkapp/sys/xsxkapp/student/xkxf.do":
			roundRestored = true
			_, _ = w.Write([]byte(`{"code":"1","data":{"campus":"1"}}`))
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()

	baseURL = srv.URL
	session.SetToken("tok-12345")
	session.SetStudentCode("2254214805")
	session.SetBatchCode("BATCH2026")
	client := session.NewClient()

	infos := CheckCapacityBatch(client, []string{"A", "B"})
	if len(infos) != 2 {
		t.Fatalf("expected 2 results, got %d", len(infos))
	}
	if infos[0].Selected != 10 || infos[0].Capacity != 50 || !infos[0].HasRoom {
		t.Fatalf("unexpected info[0]: %+v", infos[0])
	}
	if infos[1].Selected != 30 || infos[1].Capacity != 30 || infos[1].HasRoom {
		t.Fatalf("unexpected info[1]: %+v", infos[1])
	}

	RestoreRound(client)
	if !roundRestored {
		t.Fatalf("expected RestoreRound to POST xkxf.do")
	}
}
