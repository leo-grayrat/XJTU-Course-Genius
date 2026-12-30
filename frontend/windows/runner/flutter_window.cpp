#include "flutter_window.h"

#include <dwmapi.h>
#include <windowsx.h>

#include <optional>

#include "flutter/generated_plugin_registrant.h"

namespace {

bool IsWindowMaximized(HWND hwnd) {
  WINDOWPLACEMENT wp{};
  wp.length = sizeof(wp);
  return ::GetWindowPlacement(hwnd, &wp) && wp.showCmd == SW_SHOWMAXIMIZED;
}

int ScaleByDpi(int value, HWND hwnd) {
  HMONITOR monitor = ::MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
  UINT dpi = ::FlutterDesktopGetDpiForMonitor(monitor);
  double scale = dpi > 0 ? (static_cast<double>(dpi) / 96.0) : 1.0;
  return static_cast<int>(value * scale);
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  hwnd_ = GetHandle();

  RECT frame = GetClientArea();

  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  ime_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "com.xjtu.genius/ime",
          &flutter::StandardMethodCodec::GetInstance());

  ime_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "saveCurrentIme") {
          saved_layout_ = GetKeyboardLayout(0);
          result->Success();
        } else if (call.method_name() == "switchToEnglish") {
          if (english_layout_ == 0) {
            english_layout_ = LoadKeyboardLayoutW(L"00000409", KLF_ACTIVATE);
          }
          if (english_layout_ != nullptr) {
            ActivateKeyboardLayout(english_layout_, KLF_ACTIVATE);
            result->Success(flutter::EncodableValue(true));
          } else {
            result->Error("FAILED", "LoadKeyboardLayout failed");
          }
        } else if (call.method_name() == "restoreIme") {
          if (saved_layout_ != 0) {
            ActivateKeyboardLayout(saved_layout_, KLF_ACTIVATE);
            saved_layout_ = 0;
          }
          result->Success();
        } else if (call.method_name() == "windowMinimize") {
          ShowWindow(hwnd_, SW_MINIMIZE);
          result->Success();
        } else if (call.method_name() == "windowMaximize") {
          WINDOWPLACEMENT wp{};
          wp.length = sizeof(wp);
          GetWindowPlacement(hwnd_, &wp);
          bool maximize = (wp.showCmd != SW_SHOWMAXIMIZED);
          ShowWindow(hwnd_, maximize ? SW_SHOWMAXIMIZED : SW_RESTORE);
          result->Success(flutter::EncodableValue(maximize));
        } else if (call.method_name() == "isWindowMaximized") {
          result->Success(flutter::EncodableValue(IsWindowMaximized(hwnd_)));
        } else if (call.method_name() == "windowDrag") {
          ReleaseCapture();
          PostMessage(hwnd_, WM_NCLBUTTONDOWN, HTCAPTION, 0);
          result->Success();
        } else if (call.method_name() == "windowClose") {
          PostMessage(hwnd_, WM_CLOSE, 0, 0);
          result->Success();
        } else {
          result->NotImplemented();
        }
      });

  // Keep WS_OVERLAPPEDWINDOW for native Win11 shadows, rounded corners, and snap.
  // Extend DWM frame by 1px into the top client area and remove the native caption
  // cleanly via WM_NCCALCSIZE (avoiding the dark strip caused by stripping WS_CAPTION).
  MARGINS margins = {0, 0, 1, 0};
  ::DwmExtendFrameIntoClientArea(hwnd_, &margins);
  SetWindowPos(hwnd_, nullptr, 0, 0, 0, 0,
      SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_FRAMECHANGED);

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (hwnd_ == nullptr) {
    hwnd_ = hwnd;
  }

  if (message == WM_GETMINMAXINFO) {
    auto* mmi = reinterpret_cast<MINMAXINFO*>(lparam);
    mmi->ptMinTrackSize.x = ScaleByDpi(920, hwnd);
    mmi->ptMinTrackSize.y = ScaleByDpi(600, hwnd);
    return 0;
  }

  if (message == WM_NCCALCSIZE && wparam == TRUE) {
    auto* params = reinterpret_cast<NCCALCSIZE_PARAMS*>(lparam);
    if (IsWindowMaximized(hwnd)) {
      HMONITOR monitor = ::MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
      MONITORINFO mi{};
      mi.cbSize = sizeof(mi);
      if (::GetMonitorInfoW(monitor, &mi)) {
        params->rgrc[0] = mi.rcWork;
      }
    } else {
      const int frame_x =
          ::GetSystemMetrics(SM_CXFRAME) + ::GetSystemMetrics(SM_CXPADDEDBORDER);
      const int frame_y =
          ::GetSystemMetrics(SM_CYFRAME) + ::GetSystemMetrics(SM_CXPADDEDBORDER);
      params->rgrc[0].left += frame_x;
      params->rgrc[0].right -= frame_x;
      params->rgrc[0].bottom -= frame_y;
    }
    return 0;
  }

  if (message == WM_NCHITTEST && !IsWindowMaximized(hwnd)) {
    LRESULT hit = ::DefWindowProc(hwnd, message, wparam, lparam);
    if (hit == HTCLIENT) {
      POINT pt = {GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
      ::ScreenToClient(hwnd, &pt);
      RECT rc{};
      ::GetClientRect(hwnd, &rc);
      const int border = ScaleByDpi(6, hwnd);
      if (pt.y < border) {
        if (pt.x < border) return HTTOPLEFT;
        if (pt.x >= rc.right - border) return HTTOPRIGHT;
        return HTTOP;
      }
    }
    return hit;
  }

  if (message == WM_ACTIVATEAPP) {
    if (wparam == FALSE && saved_layout_ != 0) {
      // Thread-local restore only — do not broadcast to unrelated applications.
      ActivateKeyboardLayout(saved_layout_, KLF_ACTIVATE);
      sw_app_deactivate = true;
    } else if (wparam == TRUE && sw_app_deactivate) {
      sw_app_deactivate = false;
      if (english_layout_ != 0) {
        ActivateKeyboardLayout(english_layout_, KLF_ACTIVATE);
      }
    }
  }

  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
