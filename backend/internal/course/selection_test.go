package course

import (
	"errors"
	"strings"
	"testing"
)

func TestLogSubmitErrorThrottlesDuplicatesAndLogsChanges(t *testing.T) {
	e := NewEngine(nil)
	e.logSubmitError(0, "高数", errors.New("时间冲突"))
	e.logSubmitError(0, "高数", errors.New("时间冲突"))
	if len(e.Status().Log) != 1 {
		t.Fatalf("expected duplicate error to be throttled, got %d logs", len(e.Status().Log))
	}
	e.logSubmitError(0, "高数", errors.New("超出学分上限"))
	logs := e.Status().Log
	if len(logs) != 2 {
		t.Fatalf("expected changed error to be logged immediately, got %d logs", len(logs))
	}
	if !strings.Contains(logs[1], "超出学分上限") {
		t.Fatalf("unexpected second log: %q", logs[1])
	}
}
