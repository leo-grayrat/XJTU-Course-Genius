package session

import (
	"bytes"
	"encoding/json"
	"fmt"
	"math/rand"
	"net/http"
	"net/http/cookiejar"
	"net/url"
	"strings"
	"sync"
	"time"

	"github.com/go-resty/resty/v2"
)

var uaList = []string{
	"Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36",
	"Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36 Edg/130.0.0.0",
	"Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/129.0.0.0 Safari/537.36",
	"Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36 Edg/128.0.0.0",
	"Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/127.0.0.0 Safari/537.36",
	"Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36 Edg/126.0.0.0",
}

func randomUA() string {
	return uaList[rand.Intn(len(uaList))]
}

type State struct {
	Account      string
	Password     string
	StudentCode  string
	BatchCode    string // xklcdm (elective batch code)
	BatchType    string // typeCode: "02"=正选
	Campus       string
	CampusList   []CampusInfo
	Token        string
	Cookies      []*http.Cookie
	FpVisitorID  string

	mu sync.Mutex
}

type CampusInfo struct {
	Code string `json:"code"`
	Name string `json:"name"`
}

var state = &State{}

func Get() *State { return state }

func NewClient() *resty.Client {
	jar, _ := cookiejar.New(nil)
	client := resty.New().
		SetCookieJar(jar).
		SetTimeout(15 * time.Second).
		SetHeader("User-Agent", randomUA()).
		SetHeader("Accept", "application/json, text/plain, */*").
		SetHeader("Accept-Language", "zh-CN,zh;q=0.9")

	// load saved cookies
	xkfwURL, _ := url.Parse("https://xkfw.xjtu.edu.cn")
	casURL, _ := url.Parse("https://login.xjtu.edu.cn")
	for _, c := range state.Cookies {
		client.GetClient().Jar.SetCookies(xkfwURL, []*http.Cookie{c})
		client.GetClient().Jar.SetCookies(casURL, []*http.Cookie{c})
	}
	if state.Token != "" {
		client.SetHeader("Token", state.Token)
	}
	return client
}

var allCookiesURLs = []*url.URL{
	{Scheme: "https", Host: "xkfw.xjtu.edu.cn"},
	{Scheme: "https", Host: "login.xjtu.edu.cn"},
}

func jarCookies(jar http.CookieJar) []*http.Cookie {
	if jar == nil {
		return nil
	}
	var all []*http.Cookie
	for _, u := range allCookiesURLs {
		all = append(all, jar.Cookies(u)...)
	}
	return all
}

func SaveCookies(client *resty.Client) {
	state.mu.Lock()
	defer state.mu.Unlock()
	state.Cookies = jarCookies(client.GetClient().Jar)
}

func SaveCookiesFromHTTP(httpClient *http.Client) {
	state.mu.Lock()
	defer state.mu.Unlock()
	if httpClient.Jar != nil {
		state.Cookies = jarCookies(httpClient.Jar)
	}
}

func SetToken(t string) {
	state.mu.Lock()
	state.Token = t
	state.mu.Unlock()
}

func SetStudentCode(code string) {
	state.mu.Lock()
	state.StudentCode = code
	state.mu.Unlock()
}

func SetBatchCode(code string) {
	state.mu.Lock()
	state.BatchCode = code
	state.mu.Unlock()
}

func SetBatchType(tc string) {
	state.mu.Lock()
	state.BatchType = tc
	state.mu.Unlock()
}

func SetCampus(c string) {
	state.mu.Lock()
	state.Campus = c
	state.mu.Unlock()
}

func SetCampusList(list []CampusInfo) {
	state.mu.Lock()
	state.CampusList = list
	state.mu.Unlock()
}

func SetFpVisitorID(id string) {
	state.mu.Lock()
	state.FpVisitorID = id
	state.mu.Unlock()
}

// GetToken returns the current token under the state lock.
func GetToken() string {
	state.mu.Lock()
	defer state.mu.Unlock()
	return state.Token
}

// Clear resets all authentication and round state (used on logout).
func Clear() {
	state.mu.Lock()
	defer state.mu.Unlock()
	state.Account = ""
	state.Password = ""
	state.StudentCode = ""
	state.BatchCode = ""
	state.BatchType = ""
	state.Campus = ""
	state.CampusList = nil
	state.Token = ""
	state.Cookies = nil
	state.FpVisitorID = ""
}

// IsSessionExpiredBody reports whether an xkfw API response body indicates an
// expired or kicked session. It matches both CAS HTML redirects and xkfw JSON
// business-level expiry responses (HTTP 200 with code "302" or matching msg).
func IsSessionExpiredBody(body []byte) bool {
	trimmed := bytes.TrimSpace(body)
	if len(trimmed) == 0 {
		return false
	}
	if trimmed[0] == '<' {
		return true
	}
	if trimmed[0] != '{' {
		return false
	}
	var env struct {
		Code interface{} `json:"code"`
		Msg  string      `json:"msg"`
	}
	if err := json.Unmarshal(trimmed, &env); err != nil {
		return false
	}
	switch c := env.Code.(type) {
	case string:
		if c == "302" {
			return true
		}
	case float64:
		if int(c) == 302 {
			return true
		}
	}
	if strings.Contains(env.Msg, "未查询到登录信息") ||
		strings.Contains(env.Msg, "请求数据与登录者身份不一致") {
		return true
	}
	return false
}

// ── Auto-relogin interceptor ──

// ReloginFunc is called when the session expires during an API call.
type ReloginFunc func(client *resty.Client) error

// EnableAutoRelogin adds an OnAfterResponse interceptor that detects session
// expiry (HTML redirects or xkfw JSON 302 responses), automatically re-logs in,
// and retries the original request with the refreshed Token and original payload.
//
// Backoff: if two relogin attempts happen within 30 seconds, the request
// is failed immediately to prevent infinite loops.
func EnableAutoRelogin(client *resty.Client, relogin ReloginFunc) {
	var mu sync.Mutex
	var inProgress bool
	var lastRelogin time.Time

	client.OnAfterResponse(func(c *resty.Client, resp *resty.Response) error {
		body := resp.Body()
		if !IsSessionExpiredBody(body) {
			return nil
		}

		// Check the original request URL (before redirects). When xkfw
		// redirects to CAS, resp.Request.URL is login.xjtu.edu.cn but
		// the original request was to xkfw.
		origURL := resp.Request.URL
		if resp.Request.RawRequest != nil && resp.Request.RawRequest.URL != nil {
			origURL = resp.Request.RawRequest.URL.String()
		}
		if !strings.Contains(origURL, "/xsxkapp/sys/xsxkapp/") {
			return nil
		}
		// Never recursively intercept register.do or xkxf.do called inside relogin.
		if strings.Contains(origURL, "/student/register.do") || strings.Contains(origURL, "/student/xkxf.do") {
			return nil
		}

		mu.Lock()
		if inProgress {
			mu.Unlock()
			return nil
		}
		if !lastRelogin.IsZero() && time.Since(lastRelogin) < 30*time.Second {
			mu.Unlock()
			return fmt.Errorf("会话已过期，重新登录失败")
		}
		inProgress = true
		mu.Unlock()

		defer func() {
			mu.Lock()
			inProgress = false
			mu.Unlock()
		}()

		// Re-login
		if err := relogin(c); err != nil {
			mu.Lock()
			lastRelogin = time.Now()
			mu.Unlock()
			return fmt.Errorf("自动重新登录失败: %w", err)
		}

		// Replay the original request with the fresh Token and original body/form data.
		r := c.R()
		if rawReq := resp.Request.RawRequest; rawReq != nil {
			for k, vals := range rawReq.Header {
				lk := strings.ToLower(k)
				if lk == "token" || lk == "content-length" || lk == "host" {
					continue
				}
				for _, v := range vals {
					r.SetHeader(k, v)
				}
			}
			r.URL = rawReq.URL.String()
			r.Method = rawReq.Method
		} else {
			r.URL = resp.Request.URL
			r.Method = resp.Request.Method
		}
		if token := GetToken(); token != "" {
			r.SetHeader("Token", token)
		}
		if len(resp.Request.FormData) > 0 {
			r.SetFormDataFromValues(resp.Request.FormData)
		} else if resp.Request.Body != nil {
			r.SetBody(resp.Request.Body)
		}

		retryResp, reErr := r.Execute(r.Method, r.URL)
		if reErr != nil {
			mu.Lock()
			lastRelogin = time.Now()
			mu.Unlock()
			return reErr
		}
		retryBody := retryResp.Body()
		if len(retryBody) == 0 || IsSessionExpiredBody(retryBody) {
			mu.Lock()
			lastRelogin = time.Now()
			mu.Unlock()
			return fmt.Errorf("会话已过期，重新登录后仍失败")
		}

		resp.RawResponse = retryResp.RawResponse
		resp.SetBody(retryBody)
		return nil
	})
}
