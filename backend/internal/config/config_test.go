package config

import (
	"path/filepath"
	"testing"
)

func TestNormalizeSettings(t *testing.T) {
	s := NormalizeSettings(AppSettings{PollIntervalMs: 0, AutoImeSwitch: nil})
	if s.PollIntervalMs != 100 {
		t.Fatalf("expected default 100ms, got %d", s.PollIntervalMs)
	}
	if s.AutoImeSwitch == nil || !*s.AutoImeSwitch {
		t.Fatalf("expected default AutoImeSwitch=true")
	}

	low := NormalizeSettings(AppSettings{PollIntervalMs: 10})
	if low.PollIntervalMs != 100 {
		t.Fatalf("expected clamp low to 100ms, got %d", low.PollIntervalMs)
	}
	high := NormalizeSettings(AppSettings{PollIntervalMs: 99999})
	if high.PollIntervalMs != 5000 {
		t.Fatalf("expected clamp high to 5000ms, got %d", high.PollIntervalMs)
	}
}

func TestSaveAndLoadBackwardCompatible(t *testing.T) {
	origPath := cfgPath
	defer func() { cfgPath = origPath }()

	tmp := t.TempDir()
	cfgPath = filepath.Join(tmp, "config.json")

	disabled := false
	SetCourse([][]string{{"TC1", "高数"}}, [][]string{{}})
	SetSettings(AppSettings{PollIntervalMs: 250, AutoImeSwitch: &disabled})
	Save()

	Load()
	got := Get()
	if len(got.Course) != 1 || got.Course[0][0] != "TC1" {
		t.Fatalf("unexpected courses: %+v", got.Course)
	}
	if got.Settings.PollIntervalMs != 250 {
		t.Fatalf("expected PollIntervalMs=250, got %d", got.Settings.PollIntervalMs)
	}
	if got.Settings.AutoImeSwitch == nil || *got.Settings.AutoImeSwitch {
		t.Fatalf("expected AutoImeSwitch=false")
	}
}
