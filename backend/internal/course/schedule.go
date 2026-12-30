package course

import (
	"bytes"
	"encoding/json"
	"regexp"
	"sort"
	"strconv"
	"strings"
)

// flexInt unmarshals JSON numbers, quoted numeric strings, or null into int.
type flexInt int

func (fi *flexInt) UnmarshalJSON(data []byte) error {
	data = bytes.TrimSpace(data)
	if len(data) == 0 || bytes.Equal(data, []byte("null")) {
		*fi = 0
		return nil
	}
	if data[0] == '"' {
		var s string
		if err := json.Unmarshal(data, &s); err != nil {
			*fi = 0
			return nil
		}
		s = strings.TrimSpace(s)
		if s == "" {
			*fi = 0
			return nil
		}
		if n, err := strconv.Atoi(s); err == nil {
			*fi = flexInt(n)
			return nil
		}
		if f, err := strconv.ParseFloat(s, 64); err == nil {
			*fi = flexInt(int(f))
			return nil
		}
		*fi = 0
		return nil
	}
	var f float64
	if err := json.Unmarshal(data, &f); err == nil {
		*fi = flexInt(int(f))
		return nil
	}
	*fi = 0
	return nil
}

// flexBool unmarshals JSON booleans, 0/1 numbers, or "1"/"true"/"是" strings.
type flexBool bool

func (fb *flexBool) UnmarshalJSON(data []byte) error {
	data = bytes.TrimSpace(data)
	if len(data) == 0 || bytes.Equal(data, []byte("null")) {
		*fb = false
		return nil
	}
	if data[0] == '"' {
		var s string
		if err := json.Unmarshal(data, &s); err != nil {
			*fb = false
			return nil
		}
		s = strings.ToLower(strings.TrimSpace(s))
		*fb = s == "1" || s == "true" || s == "yes" || s == "是"
		return nil
	}
	var b bool
	if err := json.Unmarshal(data, &b); err == nil {
		*fb = flexBool(b)
		return nil
	}
	var n float64
	if err := json.Unmarshal(data, &n); err == nil {
		*fb = n != 0
		return nil
	}
	*fb = false
	return nil
}

// flexString unmarshals JSON strings, numbers, or null into string.
type flexString string

func (fs *flexString) UnmarshalJSON(data []byte) error {
	data = bytes.TrimSpace(data)
	if len(data) == 0 || bytes.Equal(data, []byte("null")) {
		*fs = ""
		return nil
	}
	if data[0] == '"' {
		var s string
		if err := json.Unmarshal(data, &s); err != nil {
			*fs = ""
			return nil
		}
		*fs = flexString(strings.TrimSpace(s))
		return nil
	}
	*fs = flexString(strings.TrimSpace(string(data)))
	return nil
}

var (
	reWeekRange  = regexp.MustCompile(`(\d+)\s*[-~至]\s*(\d+)`)
	reWeekSingle = regexp.MustCompile(`\d+`)
	reDayOfWeek  = regexp.MustCompile(`(?:星期|周)([一二三四五六日天1-7])`)
	reSection    = regexp.MustCompile(`(\d+)\s*[-~至]\s*(\d+)\s*节|第?\s*(\d+)\s*节`)
	reWeekClause = regexp.MustCompile(`(?:第?\s*[\d,\s\-~至]+周(?:\s*[（(]?[单双][）)]?)?)`)
)

// ParseWeeks expands Chinese week expressions such as:
//   - "1-8周"
//   - "1-16周(单)"
//   - "2-16周(双)"
//   - "1-4,6-10周"
//   - "第5周"
func ParseWeeks(weekText string) []int {
	s := strings.TrimSpace(weekText)
	if s == "" {
		return nil
	}
	oddOnly := strings.Contains(s, "单")
	evenOnly := strings.Contains(s, "双")
	if oddOnly && evenOnly {
		oddOnly, evenOnly = false, false
	}

	seen := make(map[int]bool)
	addWeek := func(w int) {
		if w <= 0 || w > 30 {
			return
		}
		if oddOnly && w%2 == 0 {
			return
		}
		if evenOnly && w%2 == 1 {
			return
		}
		seen[w] = true
	}

	cleaned := strings.ReplaceAll(s, "，", ",")
	cleaned = strings.ReplaceAll(cleaned, "、", ",")
	parts := strings.Split(cleaned, ",")
	for _, part := range parts {
		part = strings.TrimSpace(part)
		if part == "" {
			continue
		}
		if m := reWeekRange.FindStringSubmatch(part); len(m) == 3 {
			start, _ := strconv.Atoi(m[1])
			end, _ := strconv.Atoi(m[2])
			if start > end {
				start, end = end, start
			}
			for w := start; w <= end; w++ {
				addWeek(w)
			}
			continue
		}
		if numStr := reWeekSingle.FindString(part); numStr != "" {
			if w, err := strconv.Atoi(numStr); err == nil {
				addWeek(w)
			}
		}
	}

	if len(seen) == 0 {
		return nil
	}
	weeks := make([]int, 0, len(seen))
	for w := range seen {
		weeks = append(weeks, w)
	}
	sort.Ints(weeks)
	return weeks
}

func parseDayOfWeek(token string) int {
	switch token {
	case "一", "1":
		return 1
	case "二", "2":
		return 2
	case "三", "3":
		return 3
	case "四", "4":
		return 4
	case "五", "5":
		return 5
	case "六", "6":
		return 6
	case "日", "天", "7":
		return 7
	default:
		return 0
	}
}

// ParseScheduleSlots parses combined time+place strings such as
// "1-8周 星期一 9-10节 主楼C-206,1-8周 星期三 9-10节 主楼C-206"
// into structured ScheduleSlot entries.
func ParseScheduleSlots(text string) []ScheduleSlot {
	text = strings.TrimSpace(text)
	if text == "" {
		return nil
	}
	normalized := strings.ReplaceAll(text, "；", ";")
	normalized = strings.ReplaceAll(normalized, "，", ",")
	var rawSegs []string
	for _, semi := range strings.Split(normalized, ";") {
		for _, comma := range strings.Split(semi, ",") {
			seg := strings.TrimSpace(comma)
			if seg != "" {
				rawSegs = append(rawSegs, seg)
			}
		}
	}

	var slots []ScheduleSlot
	for _, seg := range rawSegs {
		dm := reDayOfWeek.FindStringSubmatch(seg)
		if len(dm) != 2 {
			continue
		}
		day := parseDayOfWeek(dm[1])
		if day == 0 {
			continue
		}
		sm := reSection.FindStringSubmatchIndex(seg)
		if len(sm) < 8 {
			continue
		}
		beginSec, endSec := 0, 0
		if sm[2] >= 0 && sm[4] >= 0 {
			beginSec, _ = strconv.Atoi(seg[sm[2]:sm[3]])
			endSec, _ = strconv.Atoi(seg[sm[4]:sm[5]])
		} else if sm[6] >= 0 {
			beginSec, _ = strconv.Atoi(seg[sm[6]:sm[7]])
			endSec = beginSec
		}
		if beginSec <= 0 {
			continue
		}
		if endSec < beginSec {
			endSec = beginSec
		}

		weekText := ""
		if wm := reWeekClause.FindString(seg); wm != "" {
			weekText = strings.TrimSpace(wm)
		}
		place := strings.TrimSpace(seg[sm[1]:])
		slots = append(slots, ScheduleSlot{
			DayOfWeek:    day,
			BeginSection: beginSec,
			EndSection:   endSec,
			Weeks:        ParseWeeks(weekText),
			WeekText:     weekText,
			Place:        place,
		})
	}
	return slots
}
