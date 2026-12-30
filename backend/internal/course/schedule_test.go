package course

import (
	"encoding/json"
	"reflect"
	"testing"
)

func TestParseWeeks(t *testing.T) {
	cases := []struct {
		in   string
		want []int
	}{
		{"1-4周", []int{1, 2, 3, 4}},
		{"1-6周(单)", []int{1, 3, 5}},
		{"1-6周(双)", []int{2, 4, 6}},
		{"1-2,5-6周", []int{1, 2, 5, 6}},
		{"第5周", []int{5}},
		{"", nil},
	}
	for _, tc := range cases {
		got := ParseWeeks(tc.in)
		if !reflect.DeepEqual(got, tc.want) {
			t.Fatalf("ParseWeeks(%q) = %v, want %v", tc.in, got, tc.want)
		}
	}
}

func TestParseScheduleSlots(t *testing.T) {
	raw := "1-8周 星期一 9-10节 主楼C-206,1-8周 星期三 3-4节 东2-337"
	slots := ParseScheduleSlots(raw)
	if len(slots) != 2 {
		t.Fatalf("expected 2 slots, got %d (%+v)", len(slots), slots)
	}
	if slots[0].DayOfWeek != 1 || slots[0].BeginSection != 9 || slots[0].EndSection != 10 || slots[0].Place != "主楼C-206" {
		t.Fatalf("unexpected slot[0]: %+v", slots[0])
	}
	if slots[1].DayOfWeek != 3 || slots[1].BeginSection != 3 || slots[1].EndSection != 4 || slots[1].Place != "东2-337" {
		t.Fatalf("unexpected slot[1]: %+v", slots[1])
	}
}

func TestParseDataListXGXKAndTCList(t *testing.T) {
	xgxkRaw := json.RawMessage(`[
		{
			"teachingClassID": "202620272CORE10010101",
			"courseName": "制造与社会发展",
			"teacherName": "李兵",
			"campus": "1",
			"publicCourseTypeName": "基础通识类核心课",
			"classCapacity": "120",
			"numberOfSelected": 120,
			"numberOfFirstVolunteer": "80",
			"credit": 2,
			"isConflict": "1",
			"conflictDesc": "与高等数学冲突",
			"isChoose": "0",
			"teachingTimeList": [
				{"weekName": "1-8周", "dayOfWeek": "1", "beginSection": "9", "endSection": "10", "teachingPlace": "主楼C-206"}
			]
		}
	]`)
	xgxk := parseDataList(xgxkRaw, "XGXK", false, true)
	if len(xgxk) != 1 {
		t.Fatalf("expected 1 xgxk course, got %d", len(xgxk))
	}
	c := xgxk[0]
	if c.ClassCapacity != 120 || c.NumberOfSelected != 120 || !c.IsFull {
		t.Fatalf("unexpected capacity fields: %+v", c)
	}
	if !c.IsConflict || c.ConflictDesc != "与高等数学冲突" || c.Credit != "2" {
		t.Fatalf("unexpected conflict/credit fields: %+v", c)
	}
	if len(c.ScheduleSlots) != 1 || c.ScheduleSlots[0].DayOfWeek != 1 {
		t.Fatalf("unexpected schedule slots: %+v", c.ScheduleSlots)
	}

	tjkcRaw := json.RawMessage(`[
		{
			"courseName": "体育",
			"typeName": "体育课",
			"credit": "1",
			"tcList": [
				{
					"teachingClassID": "TY01",
					"teacherName": "张老师",
					"sportName": "羽毛球",
					"teachingPlace": "1-16周(单) 星期五 5-6节 体育馆",
					"campus": "1",
					"classCapacity": 30,
					"numberOfSelected": "18",
					"isChosen": true
				}
			]
		}
	]`)
	ty := parseDataList(tjkcRaw, "TYKC", true, false)
	if len(ty) != 1 {
		t.Fatalf("expected 1 ty course, got %d", len(ty))
	}
	if ty[0].CourseName != "体育-羽毛球" || ty[0].ClassCapacity != 30 || ty[0].NumberOfSelected != 18 || ty[0].IsFull || !ty[0].IsChosen || ty[0].Credit != "1" {
		t.Fatalf("unexpected ty course: %+v", ty[0])
	}
	if len(ty[0].ScheduleSlots) != 1 || len(ty[0].ScheduleSlots[0].Weeks) != 8 {
		t.Fatalf("unexpected ty slots: %+v", ty[0].ScheduleSlots)
	}
}
