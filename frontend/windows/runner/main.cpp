#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Size size(1280, 720);
  Win32Window::Point origin(10, 10);

  // Center the initial window inside the primary monitor work area in logical px.
  POINT pt = {0, 0};
  HMONITOR monitor = ::MonitorFromPoint(pt, MONITOR_DEFAULTTOPRIMARY);
  MONITORINFO mi{};
  mi.cbSize = sizeof(mi);
  if (::GetMonitorInfoW(monitor, &mi)) {
    UINT dpi = ::FlutterDesktopGetDpiForMonitor(monitor);
    double scale = dpi > 0 ? (static_cast<double>(dpi) / 96.0) : 1.0;
    int work_w = static_cast<int>((mi.rcWork.right - mi.rcWork.left) / scale);
    int work_h = static_cast<int>((mi.rcWork.bottom - mi.rcWork.top) / scale);
    int work_x = static_cast<int>(mi.rcWork.left / scale);
    int work_y = static_cast<int>(mi.rcWork.top / scale);
    int start_x = work_x + (work_w - static_cast<int>(size.width)) / 2;
    int start_y = work_y + (work_h - static_cast<int>(size.height)) / 2;
    origin = Win32Window::Point(start_x > work_x ? start_x : work_x,
                                start_y > work_y ? start_y : work_y);
  }

  if (!window.Create(L"XJTU Course Genius", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
