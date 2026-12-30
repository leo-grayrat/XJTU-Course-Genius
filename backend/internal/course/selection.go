package course

import (
	"context"
	"errors"
	"fmt"
	stdlog "log"
	"sync"
	"time"

	"xjtu-course-genius/internal/auth"
	"xjtu-course-genius/internal/config"
	"xjtu-course-genius/internal/session"

	"github.com/go-resty/resty/v2"
)

type Engine struct {
	client *resty.Client

	mu        sync.Mutex
	running   bool
	courses   [][]string // [teachingClassID, courseName, teacherName, teachingPlace, classType, campus]
	delCourses [][]string // conflict course IDs to delete before grabbing
	flags     []int      // 0=not yet, 1=done
	logs      []string
	attempts  []int      // per-course attempt count
	ctx       context.Context
	cancel    context.CancelFunc

	lastSubmitErr   map[int]string
	lastSubmitErrAt map[int]time.Time
}

func NewEngine(client *resty.Client) *Engine {
	return &Engine{client: client}
}

func (e *Engine) SetClient(client *resty.Client) {
	e.mu.Lock()
	defer e.mu.Unlock()
	e.client = client
}

func (e *Engine) SetCourses(courses [][]string, delCourses [][]string) {
	e.mu.Lock()
	defer e.mu.Unlock()
	e.courses = courses
	e.delCourses = delCourses
}

func (e *Engine) Status() SelectionStatus {
	e.mu.Lock()
	defer e.mu.Unlock()
	total := len(e.courses)
	logs := make([]string, len(e.logs))
	copy(logs, e.logs)
	flags := make([]int, len(e.flags))
	copy(flags, e.flags)
	done := 0
	for _, f := range flags {
		if f == 1 {
			done++
		}
	}
	return SelectionStatus{
		Running:     e.running,
		TotalCourse: total,
		Flags:       flags,
		Progress:    done,
		Log:         logs,
	}
}

func (e *Engine) Start() {
	e.mu.Lock()
	if e.running {
		e.mu.Unlock()
		return
	}
	e.running = true
	e.flags = make([]int, len(e.courses))
	e.attempts = make([]int, len(e.courses))
	e.logs = make([]string, 0)
	e.lastSubmitErr = make(map[int]string)
	e.lastSubmitErrAt = make(map[int]time.Time)
	e.ctx, e.cancel = context.WithCancel(context.Background())
	e.mu.Unlock()

	e.addLog(fmt.Sprintf("开始抢课 — 共 %d 门课程", len(e.courses)))
	for i, c := range e.courses {
		name := c[0]
		if len(c) > 1 {
			name = c[1]
		}
		e.addLog(fmt.Sprintf("  [%d] %s — %s", i+1, name, c[0]))
	}

	go e.loop()
}

func (e *Engine) Stop() {
	e.mu.Lock()
	defer e.mu.Unlock()
	if !e.running {
		return
	}
	e.running = false
	if e.cancel != nil {
		e.cancel()
	}
}

// logf 同时写入引擎日志（前端面板可见）和进程日志文件。
func (e *Engine) logf(format string, args ...interface{}) {
	msg := fmt.Sprintf(format, args...)
	stdlog.Printf("[sel] %s", msg)
	e.addLog(msg)
}

// relogin 重建会话。这里用 ForceRelogin 而非 ReloginIfNeeded：
// 定期续期时会话尚未过期，失效熔断时已确认过期，两种场景都不该再被存活探测挡住。
func (e *Engine) relogin(client *resty.Client, reason string) bool {
	e.logf("%s，正在重新登录...", reason)
	if err := auth.ForceRelogin(client); err != nil {
		e.logf("重新登录失败: %v", err)
		return false
	}
	client.SetHeader("Token", session.Get().Token)
	session.SaveCookies(client)
	e.logf("重新登录成功")
	return true
}

func (e *Engine) loop() {
	// 服务端会话是固定寿命（实测约 1 小时）而非滑动续期，必须主动刷新。
	// 用墙钟时间而不是轮次计数：单轮耗时随待抢课程数和网络状况漂移（实测 120~140ms）。
	const renewInterval = 25 * time.Minute
	// 存活探测仍可能误报，因此以实际请求返回的数据作为兜底信号。
	const invalidRoundsBeforeRelogin = 3

	lastRenew := time.Now()
	invalidRounds := 0
	var reloginCooldownUntil time.Time

	for {
		select {
		case <-e.ctx.Done():
			return
		default:
		}

		// 每轮重新读取 client：前端触发重新登录时会换成新的实例，
		// 若在循环外缓存，引擎会一直用着已失效的 cookie 和 Token。
		e.mu.Lock()
		client := e.client
		e.mu.Unlock()
		if client == nil {
			// session.NewClient() 的 jar 可能没有完整 cookie，仅作兜底
			client = session.NewClient()
			e.SetClient(client)
		}
		client.SetHeader("Token", session.Get().Token)

		if time.Since(lastRenew) >= renewInterval {
			e.relogin(client, "会话定期续期")
			lastRenew = time.Now()
		}

		e.mu.Lock()
		courses := make([][]string, len(e.courses))
		copy(courses, e.courses)
		delCourses := make([][]string, len(e.delCourses))
		copy(delCourses, e.delCourses)
		flags := make([]int, len(e.flags))
		copy(flags, e.flags)
		e.mu.Unlock()

		// Collect pending course indices
		var pending []int
		for j := range courses {
			if j < len(flags) && flags[j] == 0 {
				pending = append(pending, j)
			}
		}

		if len(pending) == 0 {
			e.addLog("🎉 所有课程抢课完成！")
			e.Stop()
			return
		}

		// ── Concurrent capacity checks for all pending courses ──
		type capResult struct {
			idx     int
			hasRoom bool
			err     error
		}

		var wg sync.WaitGroup
		results := make(chan capResult, len(pending))

		for _, j := range pending {
			wg.Add(1)
			go func(idx int) {
				defer wg.Done()
				e.mu.Lock()
				e.attempts[idx]++
				attemptNum := e.attempts[idx]
				e.mu.Unlock()

				hasCap, capErr := CheckCapacity(client, courses[idx][0])

				name := courses[idx][0]
				if len(courses[idx]) > 1 {
					name = courses[idx][1]
				}
				if attemptNum == 1 {
					e.addLog(fmt.Sprintf("[%s] 开始监控 (班号: %s)", name, courses[idx][0]))
				} else if attemptNum%100 == 0 {
					e.addLog(fmt.Sprintf("[%s] 已尝试 %d 次", name, attemptNum))
				}
				if hasCap {
					e.addLog(fmt.Sprintf("[%s] 发现空位！(第 %d 次尝试)", name, attemptNum))
				}

				results <- capResult{idx: idx, hasRoom: hasCap, err: capErr}
			}(j)
		}

		go func() {
			wg.Wait()
			close(results)
		}()

		var available []int
		sessionInvalid := false
		for r := range results {
			if errors.Is(r.err, ErrSessionInvalid) {
				sessionInvalid = true
			}
			if r.hasRoom {
				available = append(available, r.idx)
			}
		}

		// 会话失效时容量数据全是空值，不可据此提交选课。
		if sessionInvalid {
			invalidRounds++
			if invalidRounds >= invalidRoundsBeforeRelogin && time.Now().After(reloginCooldownUntil) {
				e.logf("连续 %d 轮读到空数据，判定会话已失效", invalidRounds)
				if e.relogin(client, "会话失效") {
					lastRenew = time.Now()
					// 成功说明这条路可用，下次失效应尽快重试，只留最小间隔防止重登录风暴
					reloginCooldownUntil = time.Now().Add(2 * time.Second)
				} else {
					// 重新登录可能因 CAS 要求 MFA 或验证码而失败，退避避免触发风控
					reloginCooldownUntil = time.Now().Add(30 * time.Second)
				}
				invalidRounds = 0
			}
			// 失效期间降低轮询频率，避免持续发送无意义的高频请求
			time.Sleep(1 * time.Second)
			continue
		}
		invalidRounds = 0

		// ── Sequential volunteer for courses with capacity ──
		grabbed := 0
		for _, j := range available {
			select {
			case <-e.ctx.Done():
				return
			default:
			}

			// Delete conflicts first
			if j < len(delCourses) {
				for _, dc := range delCourses[j] {
					DeleteVolunteer(client, dc)
				}
			}

			classType := ""
			campus := session.Get().Campus
			if len(courses[j]) > 4 {
				classType = courses[j][4]
			}
			if len(courses[j]) > 5 && courses[j][5] != "" {
				campus = courses[j][5]
			}

			name := courses[j][0]
			if len(courses[j]) > 1 {
				name = courses[j][1]
			}

			// Use explicit volunteer index from config, fallback to slot position
			cv := fmt.Sprintf("%d", j+1)
			if len(courses[j]) > 6 && courses[j][6] != "" {
				cv = courses[j][6]
			}
			if err := Volunteer(client, courses[j][0], classType, campus, cv); err != nil {
				e.logSubmitError(j, name, err)
				continue
			}

			// Mark as done
			e.mu.Lock()
			if j < len(e.flags) {
				e.flags[j] = 1
			}
			delete(e.lastSubmitErr, j)
			delete(e.lastSubmitErrAt, j)
			e.mu.Unlock()

			e.addLog(fmt.Sprintf("✓ [%s] 抢课成功！", name))
			grabbed++
		}

		if grabbed > 0 {
			e.mu.Lock()
			done := 0
			for _, f := range e.flags {
				if f == 1 {
					done++
				}
			}
			e.mu.Unlock()
			e.addLog(fmt.Sprintf("进度: %d/%d", done, len(courses)))
		}

		intervalMs := config.GetSettings().PollIntervalMs
		if intervalMs < 100 {
			intervalMs = 100
		} else if intervalMs > 5000 {
			intervalMs = 5000
		}
		time.Sleep(time.Duration(intervalMs) * time.Millisecond)
	}
}

// logSubmitError logs Volunteer submission errors with per-course throttling:
// a new error message is logged immediately; identical repeats are throttled to 10s.
func (e *Engine) logSubmitError(idx int, name string, err error) {
	msg := err.Error()
	now := time.Now()
	e.mu.Lock()
	if e.lastSubmitErr == nil {
		e.lastSubmitErr = make(map[int]string)
		e.lastSubmitErrAt = make(map[int]time.Time)
	}
	prevMsg := e.lastSubmitErr[idx]
	prevAt := e.lastSubmitErrAt[idx]
	shouldLog := prevMsg != msg || prevAt.IsZero() || now.Sub(prevAt) >= 10*time.Second
	if shouldLog {
		e.lastSubmitErr[idx] = msg
		e.lastSubmitErrAt[idx] = now
	}
	e.mu.Unlock()
	if shouldLog {
		e.logf("[%s] 选课提交失败: %v", name, err)
	}
}

func (e *Engine) addLog(msg string) {
	e.mu.Lock()
	defer e.mu.Unlock()
	t := time.Now().Format("15:04:05")
	e.logs = append(e.logs, "["+t+"] "+msg)
	if len(e.logs) > 500 {
		e.logs = e.logs[len(e.logs)-500:]
	}
}
