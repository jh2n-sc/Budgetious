#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>

#include "flutter_window.h"
#include "utils.h"

namespace {

// Startup window geometry. These bounds and fractions mirror
// linux/runner/my_application.cc so both desktops open with the same footprint:
// the minimum keeps the 256px sidebar plus workspace usable, and the auto size
// fills most of the monitor work area without touching the panel/taskbar.
constexpr int kMinimumWindowWidth = 840;
constexpr int kMinimumWindowHeight = 560;
constexpr int kFallbackWindowWidth = 1360;
constexpr int kFallbackWindowHeight = 860;
constexpr int kMaxAutoWindowWidth = 1800;
constexpr int kMaxAutoWindowHeight = 1150;
constexpr double kAutoWidthFraction = 0.80;
constexpr double kAutoHeightFraction = 0.82;
constexpr int kWorkareaMargin = 40;

using GetDpiForSystemFn = UINT(WINAPI*)();

// Returns the system DPI. GetDpiForSystem() only exists on Windows 10 1607 and
// later, so resolve it dynamically and fall back to the desktop device context.
UINT GetSystemDpi() {
  HMODULE user32_module = ::GetModuleHandleW(L"user32.dll");
  if (user32_module != nullptr) {
    auto get_dpi_for_system = reinterpret_cast<GetDpiForSystemFn>(
        ::GetProcAddress(user32_module, "GetDpiForSystem"));
    if (get_dpi_for_system != nullptr) {
      const UINT dpi = get_dpi_for_system();
      if (dpi > 0) {
        return dpi;
      }
    }
  }

  HDC screen_dc = ::GetDC(nullptr);
  if (screen_dc == nullptr) {
    return 96;
  }
  const int dpi = ::GetDeviceCaps(screen_dc, LOGPIXELSX);
  ::ReleaseDC(nullptr, screen_dc);
  return dpi > 0 ? static_cast<UINT>(dpi) : 96;
}

// Computes the startup window origin and size in logical (DIP) units from the
// primary monitor's work area. Win32Window::Create() scales these by the
// monitor DPI, so the window opens at a consistent visual size on any display
// scale.
void ComputeAutoWindowBounds(Win32Window::Point* origin,
                             Win32Window::Size* size) {
  POINT primary_point = {0, 0};
  HMONITOR monitor =
      ::MonitorFromPoint(primary_point, MONITOR_DEFAULTTOPRIMARY);
  MONITORINFO monitor_info = {};
  monitor_info.cbSize = sizeof(MONITORINFO);
  if (monitor == nullptr || !::GetMonitorInfo(monitor, &monitor_info)) {
    *origin = Win32Window::Point(10, 10);
    *size = Win32Window::Size(kFallbackWindowWidth, kFallbackWindowHeight);
    return;
  }

  double scale_factor = static_cast<double>(GetSystemDpi()) / 96.0;
  if (scale_factor <= 0.0) {
    scale_factor = 1.0;
  }

  const RECT work_area = monitor_info.rcWork;
  const double work_width =
      static_cast<double>(work_area.right - work_area.left) / scale_factor;
  const double work_height =
      static_cast<double>(work_area.bottom - work_area.top) / scale_factor;

  const int logical_work_width = static_cast<int>(work_width);
  const int logical_work_height = static_cast<int>(work_height);

  const int target_width = static_cast<int>(work_width * kAutoWidthFraction);
  const int target_height = static_cast<int>(work_height * kAutoHeightFraction);

  const int max_width =
      std::min(kMaxAutoWindowWidth,
               std::max(kMinimumWindowWidth,
                        logical_work_width - kWorkareaMargin));
  const int max_height =
      std::min(kMaxAutoWindowHeight,
               std::max(kMinimumWindowHeight,
                        logical_work_height - kWorkareaMargin));

  const int width =
      std::max(kMinimumWindowWidth, std::min(target_width, max_width));
  const int height =
      std::max(kMinimumWindowHeight, std::min(target_height, max_height));

  // Center the window inside the work area, in logical units.
  const int work_origin_x =
      static_cast<int>(static_cast<double>(work_area.left) / scale_factor);
  const int work_origin_y =
      static_cast<int>(static_cast<double>(work_area.top) / scale_factor);
  const int origin_x =
      work_origin_x + std::max(0, (logical_work_width - width) / 2);
  const int origin_y =
      work_origin_y + std::max(0, (logical_work_height - height) / 2);

  *origin = Win32Window::Point(static_cast<unsigned int>(origin_x),
                               static_cast<unsigned int>(origin_y));
  *size = Win32Window::Size(static_cast<unsigned int>(width),
                            static_cast<unsigned int>(height));
}

}  // namespace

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
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(kFallbackWindowWidth, kFallbackWindowHeight);
  ComputeAutoWindowBounds(&origin, &size);
  if (!window.Create(L"Budgetious", origin, size)) {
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
