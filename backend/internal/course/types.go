package course

type ScheduleSlot struct {
	DayOfWeek    int    `json:"dayOfWeek"`              // 1=周一 .. 7=周日
	BeginSection int    `json:"beginSection"`           // 起始节次
	EndSection   int    `json:"endSection"`             // 结束节次
	Weeks        []int  `json:"weeks,omitempty"`        // 展开后的周次列表
	WeekText     string `json:"weekText,omitempty"`     // 原始周次文本
	Place        string `json:"place,omitempty"`        // 上课地点
}

type CourseInfo struct {
	TeachingClassID        string         `json:"teachingClassId"`
	CourseName             string         `json:"courseName"`
	TeacherName            string         `json:"teacherName"`
	TeachingPlace          string         `json:"teachingPlace"`
	ClassTime              string         `json:"classTime,omitempty"`
	ClassType              string         `json:"classType"`
	CourseTypeName         string         `json:"courseTypeName,omitempty"`
	CourseTypeCode         string         `json:"courseTypeCode,omitempty"`
	Campus                 string         `json:"campus"`
	ClassCapacity          int            `json:"classCapacity,omitempty"`
	NumberOfSelected       int            `json:"numberOfSelected,omitempty"`
	NumberOfFirstVolunteer int            `json:"numberOfFirstVolunteer,omitempty"`
	Credit                 string         `json:"credit,omitempty"`
	IsConflict             bool           `json:"isConflict,omitempty"`
	ConflictDesc           string         `json:"conflictDesc,omitempty"`
	IsChosen               bool           `json:"isChosen,omitempty"`
	IsFull                 bool           `json:"isFull,omitempty"`
	ScheduleSlots          []ScheduleSlot `json:"scheduleSlots,omitempty"`
}

type CourseResult struct {
	TeachingClassID string         `json:"teachingClassId"`
	CourseName      string         `json:"courseName"`
	TeacherName     string         `json:"teacherName"`
	TeachingPlace   string         `json:"teachingPlace"`
	ClassTime       string         `json:"classTime,omitempty"`
	ClassType       string         `json:"classType"`
	CourseTypeName  string         `json:"courseTypeName"`
	Campus          string         `json:"campus"`
	CampusName      string         `json:"campusName"`
	Credit          string         `json:"credit"`
	Selected        bool           `json:"selected"`
	ScheduleSlots   []ScheduleSlot `json:"scheduleSlots,omitempty"`
}

type BatchInfo struct {
	Code      string `json:"code"`
	Name      string `json:"name"`
	CanSelect string `json:"canSelect"`
}

type SelectionStatus struct {
	Running     bool     `json:"running"`
	TotalCourse int      `json:"totalCourse"`
	Flags       []int    `json:"flags"` // 0=未抢到, 1=已抢到
	Progress    int      `json:"progress"`
	Log         []string `json:"log"`
}
