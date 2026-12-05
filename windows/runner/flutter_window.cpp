#include "flutter_window.h"

#include <algorithm>
#include <optional>
#include <string>
#include <utility>
#include <variant>

#include "flutter/generated_plugin_registrant.h"

namespace {

// Window geometry. These bounds, presets and fractions mirror
// linux/runner/my_application.cc so both desktops behave identically. All sizes
// below are in logical (DIP) units and are scaled by the window DPI before
// being handed to Win32.
constexpr int kMinimumWindowWidth = 840;
constexpr int kMinimumWindowHeight = 560;
constexpr int kFallbackWindowWidth = 1360;
constexpr int kFallbackWindowHeight = 860;
constexpr int kStandardWindowWidth = 1280;
constexpr int kStandardWindowHeight = 800;
constexpr int kLargeWindowWidth = 1520;
constexpr int kLargeWindowHeight = 940;
constexpr double kAutoWidthFraction = 0.80;
constexpr double kAutoHeightFraction = 0.82;
constexpr int kWorkareaMargin = 40;

using GetDpiForWindowFn = UINT(WINAPI*)(HWND);

// Returns the DPI of |window|. GetDpiForWindow() only exists on Windows 10 1607
// and later, so resolve it dynamically and fall back to the desktop device
// context on older systems.
UINT GetWindowDpi(HWND window) {
  HMODULE user32_module = ::GetModuleHandleW(L"user32.dll");
  if (user32_module != nullptr) {
    auto get_dpi_for_window = reinterpret_cast<GetDpiForWindowFn>(
        ::GetProcAddress(user32_module, "GetDpiForWindow"));
    if (get_dpi_for_window != nullptr) {
      const UINT dpi = get_dpi_for_window(window);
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

// Scale factor (DPI / 96) used to convert logical sizes to physical pixels.
double GetWindowScaleFactor(HWND window) {
  return static_cast<double>(GetWindowDpi(window)) / 96.0;
}

// Returns the work area (excluding taskbar and docked appbars) of the monitor
// the window currently lives on, in physical pixels.
RECT GetWorkArea(HWND window) {
  HMONITOR monitor = ::MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST);
  MONITORINFO monitor_info = {};
  monitor_info.cbSize = sizeof(MONITORINFO);
  if (monitor != nullptr && ::GetMonitorInfo(monitor, &monitor_info)) {
    return monitor_info.rcWork;
  }

  RECT work_area = {};
  ::SystemParametersInfo(SPI_GETWORKAREA, 0, &work_area, 0);
  return work_area;
}

struct LogicalSize {
  int width;
  int height;
};

// Clamps a logical size to the minimum window size and to the monitor work area
// (minus a margin) so a preset never pushes content off screen.
LogicalSize ClampToWorkArea(const RECT& work_area,
                            double scale_factor,
                            int width,
                            int height) {
  const int work_width = static_cast<int>(
      static_cast<double>(work_area.right - work_area.left) / scale_factor);
  const int work_height = static_cast<int>(
      static_cast<double>(work_area.bottom - work_area.top) / scale_factor);

  const int max_width =
      std::max(kMinimumWindowWidth, work_width - kWorkareaMargin);
  const int max_height =
      std::max(kMinimumWindowHeight, work_height - kWorkareaMargin);

  return {std::max(kMinimumWindowWidth, std::min(width, max_width)),
          std::max(kMinimumWindowHeight, std::min(height, max_height))};
}

// Auto size: 80% x 82% of the work area, clamped like every other preset.
LogicalSize ComputeAutoSize(HWND window, double scale_factor) {
  const RECT work_area = GetWorkArea(window);
  const double work_width =
      static_cast<double>(work_area.right - work_area.left) / scale_factor;
  const double work_height =
      static_cast<double>(work_area.bottom - work_area.top) / scale_factor;
  if (work_width <= 0.0 || work_height <= 0.0) {
    return {kFallbackWindowWidth, kFallbackWindowHeight};
  }

  const int target_width = static_cast<int>(work_width * kAutoWidthFraction);
  const int target_height = static_cast<int>(work_height * kAutoHeightFraction);
  return ClampToWorkArea(work_area, scale_factor, target_width, target_height);
}

// Resizes |window| to |width| x |height| logical units, centered in the work
// area of the monitor it lives on.
void ApplyWindowSize(HWND window, int width, int height) {
  const double scale_factor = GetWindowScaleFactor(window);
  const RECT work_area = GetWorkArea(window);
  const LogicalSize size =
      ClampToWorkArea(work_area, scale_factor, width, height);

  const int physical_width = static_cast<int>(size.width * scale_factor);
  const int physical_height = static_cast<int>(size.height * scale_factor);
  const int work_left = static_cast<int>(work_area.left);
  const int work_top = static_cast<int>(work_area.top);
  const int work_width = static_cast<int>(work_area.right - work_area.left);
  const int work_height = static_cast<int>(work_area.bottom - work_area.top);

  const int x = work_left + std::max(0, (work_width - physical_width) / 2);
  const int y = work_top + std::max(0, (work_height - physical_height) / 2);

  ::SetWindowPos(window, nullptr, x, y, physical_width, physical_height,
                 SWP_NOZORDER | SWP_NOACTIVATE);
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());

  window_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "com.budgetious/window",
          &flutter::StandardMethodCodec::GetInstance());
  window_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { HandleWindowMethodCall(call, std::move(result)); });

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (window_channel_) {
    window_channel_->SetMethodCallHandler(nullptr);
    window_channel_.reset();
  }

  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

void FlutterWindow::HandleWindowMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  HWND window = GetHandle();
  const std::string& method = call.method_name();

  if (method == "applyPreset") {
    // Default to the "auto" preset when Dart sends no arguments.
    std::string preset = "auto";
    const auto* arguments =
        std::get_if<flutter::EncodableMap>(call.arguments());
    if (arguments != nullptr) {
      auto preset_entry = arguments->find(flutter::EncodableValue("preset"));
      if (preset_entry != arguments->end()) {
        const auto* preset_value =
            std::get_if<std::string>(&preset_entry->second);
        if (preset_value != nullptr) {
          preset = *preset_value;
        }
      }
    }

    if (window == nullptr) {
      result->Error("unavailable", "Window handle is not available");
      return;
    }

    if (preset == "maximized") {
      ::ShowWindow(window, SW_MAXIMIZE);
    } else {
      ::ShowWindow(window, SW_RESTORE);
      if (preset == "standard") {
        ApplyWindowSize(window, kStandardWindowWidth, kStandardWindowHeight);
      } else if (preset == "large") {
        ApplyWindowSize(window, kLargeWindowWidth, kLargeWindowHeight);
      } else {
        const double scale_factor = GetWindowScaleFactor(window);
        const LogicalSize size = ComputeAutoSize(window, scale_factor);
        ApplyWindowSize(window, size.width, size.height);
      }
    }

    result->Success();
  } else if (method == "getDisplayInfo") {
    const double scale_factor = GetWindowScaleFactor(window);
    const RECT work_area = GetWorkArea(window);

    // Report logical (DIP) work area metrics so the numbers match the Linux
    // implementation, where GTK already works in scaled coordinates.
    flutter::EncodableMap info;
    info[flutter::EncodableValue("workareaWidth")] = flutter::EncodableValue(
        static_cast<int32_t>(static_cast<double>(work_area.right -
                                                work_area.left) /
                             scale_factor));
    info[flutter::EncodableValue("workareaHeight")] = flutter::EncodableValue(
        static_cast<int32_t>(static_cast<double>(work_area.bottom -
                                                work_area.top) /
                             scale_factor));
    info[flutter::EncodableValue("scaleFactor")] =
        flutter::EncodableValue(scale_factor);

    result->Success(flutter::EncodableValue(info));
  } else {
    result->NotImplemented();
  }
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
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
