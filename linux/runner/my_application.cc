#include "my_application.h"

#include <flutter_linux/flutter_linux.h>

#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include <algorithm>
#include <cstdio>

#include "flutter/generated_plugin_registrant.h"

// Desktop window geometry. The minimum keeps the 256px sidebar plus the
// workspace usable, matching the desktop layout in DESKTOP.md. The auto size is
// derived from the active monitor work area so the window never starts larger
// than the space the desktop actually gives us.
static constexpr int kFallbackWindowWidth = 1360;
static constexpr int kFallbackWindowHeight = 860;
static constexpr int kMaxAutoWindowWidth = 1800;
static constexpr int kMaxAutoWindowHeight = 1150;
static constexpr int kMinimumWindowWidth = 840;
static constexpr int kMinimumWindowHeight = 560;

// Phone-sized defaults used when BUDGETIOUS_LAYOUT_MODE=mobile is set for
// fast local mobile previewing on Linux.
static constexpr int kDefaultMobilePreviewWidth = 390;
static constexpr int kDefaultMobilePreviewHeight = 844;
static constexpr int kMinimumMobileWindowWidth = 320;
static constexpr int kMinimumMobileWindowHeight = 480;

// Parses an optional "WxH" size string (e.g. "390x844" or "320x640") for
// mobile preview mode, clamping to the mobile minimum bounds.
static void parse_mobile_preview_size(const gchar* spec,
                                      int* out_width,
                                      int* out_height) {
  if (spec == nullptr || spec[0] == '\0') {
    return;
  }
  int w = 0;
  int h = 0;
  if (std::sscanf(spec, "%d%*1[xX]%d", &w, &h) == 2 && w > 0 && h > 0) {
    *out_width = std::max(kMinimumMobileWindowWidth, w);
    *out_height = std::max(kMinimumMobileWindowHeight, h);
  }
}

// Sizes used by the "standard" and "large" window presets.
static constexpr int kStandardWindowWidth = 1280;
static constexpr int kStandardWindowHeight = 800;
static constexpr int kLargeWindowWidth = 1520;
static constexpr int kLargeWindowHeight = 940;

// Breathing room kept between an auto-sized window and the work area edges.
static constexpr int kWorkareaMargin = 40;

// Fraction of the work area an auto-sized window fills.
static constexpr double kAutoWidthFraction = 0.80;
static constexpr double kAutoHeightFraction = 0.82;

// Dark canvas for the first frame so the window never flashes white while
// Flutter boots. Matches the Yubico-style dark surface (#101210).
static constexpr char kInitialBackgroundColor[] = "#101210";

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  GtkWindow* window;
  FlMethodChannel* window_channel;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// Returns the GdkMonitor the window currently lives on, falling back to the
// primary monitor and then to the first available monitor. The returned monitor
// is owned by the display, so callers must not free it.
static GdkMonitor* get_active_monitor(GtkWindow* window) {
  GdkDisplay* display = nullptr;
  if (window != nullptr) {
    display = gtk_widget_get_display(GTK_WIDGET(window));
  }
  if (display == nullptr) {
    display = gdk_display_get_default();
  }
  if (display == nullptr) {
    return nullptr;
  }

  if (window != nullptr) {
    GdkWindow* gdk_window = gtk_widget_get_window(GTK_WIDGET(window));
    if (gdk_window != nullptr) {
      GdkMonitor* monitor =
          gdk_display_get_monitor_at_window(display, gdk_window);
      if (monitor != nullptr) {
        return monitor;
      }
    }
  }

  GdkMonitor* monitor = gdk_display_get_primary_monitor(display);
  if (monitor != nullptr) {
    return monitor;
  }

  if (gdk_display_get_n_monitors(display) > 0) {
    return gdk_display_get_monitor(display, 0);
  }

  return nullptr;
}

// Computes a sensible startup window size from the active monitor's work area.
// GTK3 work area rectangles are already in logical coordinates (adjusted for
// gdk_monitor_get_scale_factor) and exclude panels and docks, so the result can
// be handed straight to gtk_window_set_default_size().
static void compute_auto_window_size(GtkWindow* window,
                                     int* out_width,
                                     int* out_height) {
  GdkMonitor* monitor = get_active_monitor(window);
  if (monitor == nullptr) {
    *out_width = kFallbackWindowWidth;
    *out_height = kFallbackWindowHeight;
    return;
  }

  GdkRectangle workarea = {};
  gdk_monitor_get_workarea(monitor, &workarea);

  int target_w = static_cast<int>(workarea.width * kAutoWidthFraction);
  int target_h = static_cast<int>(workarea.height * kAutoHeightFraction);

  const int max_w = std::min(
      kMaxAutoWindowWidth,
      std::max(kMinimumWindowWidth, workarea.width - kWorkareaMargin));
  const int max_h = std::min(
      kMaxAutoWindowHeight,
      std::max(kMinimumWindowHeight, workarea.height - kWorkareaMargin));

  *out_width = std::max(kMinimumWindowWidth, std::min(target_w, max_w));
  *out_height = std::max(kMinimumWindowHeight, std::min(target_h, max_h));
}

// Resizes the window to |width| x |height|, clamped to the minimum window size
// and to the active monitor's work area so a preset never pushes content off
// screen (and never restores onto a monitor that is no longer the largest).
static void apply_window_size(GtkWindow* window, int width, int height) {
  int max_w = kMaxAutoWindowWidth;
  int max_h = kMaxAutoWindowHeight;

  GdkMonitor* monitor = get_active_monitor(window);
  if (monitor != nullptr) {
    GdkRectangle workarea = {};
    gdk_monitor_get_workarea(monitor, &workarea);
    max_w = std::max(kMinimumWindowWidth, workarea.width - kWorkareaMargin);
    max_h = std::max(kMinimumWindowHeight, workarea.height - kWorkareaMargin);
  }

  const int clamped_w = std::max(kMinimumWindowWidth, std::min(width, max_w));
  const int clamped_h = std::max(kMinimumWindowHeight, std::min(height, max_h));
  gtk_window_resize(window, clamped_w, clamped_h);
}

// Handles calls on the "com.budgetious/window" MethodChannel. The Dart side
// asks for presets and for the current display metrics so the desktop layout
// can adapt without duplicating platform logic in Dart.
static void window_method_call_handler(FlMethodChannel* channel,
                                       FlMethodCall* method_call,
                                       gpointer user_data) {
  GtkWindow* window = GTK_WINDOW(user_data);
  g_autoptr(FlMethodResponse) response = nullptr;

  const gchar* method = fl_method_call_get_name(method_call);

  if (g_strcmp0(method, "applyPreset") == 0) {
    const gchar* preset = "auto";
    FlValue* args = fl_method_call_get_args(method_call);
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_MAP) {
      FlValue* preset_value = fl_value_lookup_string(args, "preset");
      if (preset_value != nullptr &&
          fl_value_get_type(preset_value) == FL_VALUE_TYPE_STRING) {
        preset = fl_value_get_string(preset_value);
      }
    }

    if (g_strcmp0(preset, "maximized") == 0) {
      gtk_window_maximize(window);
    } else if (g_strcmp0(preset, "standard") == 0) {
      gtk_window_unmaximize(window);
      apply_window_size(window, kStandardWindowWidth, kStandardWindowHeight);
    } else if (g_strcmp0(preset, "large") == 0) {
      gtk_window_unmaximize(window);
      apply_window_size(window, kLargeWindowWidth, kLargeWindowHeight);
    } else {
      gtk_window_unmaximize(window);
      int auto_width = kFallbackWindowWidth;
      int auto_height = kFallbackWindowHeight;
      compute_auto_window_size(window, &auto_width, &auto_height);
      apply_window_size(window, auto_width, auto_height);
    }

    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (g_strcmp0(method, "getDisplayInfo") == 0) {
    g_autoptr(FlValue) info = fl_value_new_map();

    GdkMonitor* monitor = get_active_monitor(window);
    if (monitor != nullptr) {
      GdkRectangle workarea = {};
      gdk_monitor_get_workarea(monitor, &workarea);
      fl_value_set_string_take(info, "workareaWidth",
                               fl_value_new_int(workarea.width));
      fl_value_set_string_take(info, "workareaHeight",
                               fl_value_new_int(workarea.height));
      fl_value_set_string_take(
          info, "scaleFactor",
          fl_value_new_float(gdk_monitor_get_scale_factor(monitor)));

      // Derive the real pixel density from the monitor geometry, since GTK only
      // exposes the integer scale factor. Omit it when the monitor reports no
      // physical width.
      GdkRectangle geometry = {};
      gdk_monitor_get_geometry(monitor, &geometry);
      const int width_mm = gdk_monitor_get_width_mm(monitor);
      if (width_mm > 0) {
        const double physical_dpi = geometry.width * 25.4 / width_mm;
        fl_value_set_string_take(info, "physicalDpi",
                                 fl_value_new_float(physical_dpi));
      }
    }

    response = FL_METHOD_RESPONSE(fl_method_success_response_new(info));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }

  fl_method_call_respond(method_call, response, nullptr);
}

// Sets the window icon from the bundled data/logo.png, resolved relative to
// the running executable so the bundle stays relocatable.
static void my_application_set_window_icon(GtkWindow* window) {
  g_autofree gchar* executable_path =
      g_file_read_link("/proc/self/exe", nullptr);
  if (executable_path == nullptr) {
    return;
  }

  g_autofree gchar* executable_dir = g_path_get_dirname(executable_path);
  g_autofree gchar* icon_path =
      g_build_filename(executable_dir, "data", "logo.png", nullptr);
  if (!g_file_test(icon_path, G_FILE_TEST_IS_REGULAR)) {
    return;
  }

  g_autoptr(GError) error = nullptr;
  if (!gtk_window_set_icon_from_file(window, icon_path, &error)) {
    g_warning("Failed to set window icon: %s", error->message);
  }
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);

  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));

  // Use a header bar when running in GNOME as this is the common style used
  // by applications and is the setup most users will be using (e.g. Ubuntu
  // desktop). If running under X11 then we need to check if the window manager
  // is GNOME.
  gboolean use_header_bar = TRUE;
#ifdef GDK_WINDOWING_X11
  GdkScreen* screen = gtk_window_get_screen(window);
  if (GDK_IS_X11_SCREEN(screen)) {
    const gchar* wm_name = gdk_x11_screen_get_window_manager_name(screen);
    if (g_strcmp0(wm_name, "GNOME Shell") != 0) {
      use_header_bar = FALSE;
    }
  }
#endif

  if (use_header_bar) {
    GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
    gtk_widget_show(GTK_WIDGET(header_bar));
    gtk_header_bar_set_title(header_bar, "Budgetious");
    gtk_header_bar_set_show_close_button(header_bar, TRUE);
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
  } else {
    gtk_window_set_title(window, "Budgetious");
  }

  self->window = window;

  // Start at a monitor-aware size and let the window manager center it, so the
  // first frame fits the display it opens on (including fractionally scaled and
  // multi-monitor setups). When BUDGETIOUS_LAYOUT_MODE=mobile is set, open at
  // a phone-sized viewport with a 320px minimum width for local mobile testing.
  int initial_width = kFallbackWindowWidth;
  int initial_height = kFallbackWindowHeight;
  int min_width = kMinimumWindowWidth;
  int min_height = kMinimumWindowHeight;

  const gchar* layout_mode = g_getenv("BUDGETIOUS_LAYOUT_MODE");
  const bool is_mobile_preview =
      layout_mode != nullptr && g_ascii_strcasecmp(layout_mode, "mobile") == 0;
  if (is_mobile_preview) {
    initial_width = kDefaultMobilePreviewWidth;
    initial_height = kDefaultMobilePreviewHeight;
    min_width = kMinimumMobileWindowWidth;
    min_height = kMinimumMobileWindowHeight;
    parse_mobile_preview_size(g_getenv("BUDGETIOUS_PREVIEW_SIZE"),
                              &initial_width, &initial_height);
  } else {
    compute_auto_window_size(window, &initial_width, &initial_height);
  }

  gtk_window_set_default_size(window, initial_width, initial_height);
  gtk_window_set_position(window, GTK_WIN_POS_CENTER);
  gtk_window_set_resizable(window, TRUE);

  // Keep the sidebar plus workspace (or mobile minimum viewport) from clipping.
  GdkGeometry geometry = {};
  geometry.min_width = min_width;
  geometry.min_height = min_height;
  gtk_window_set_geometry_hints(window, nullptr, &geometry, GDK_HINT_MIN_SIZE);

  my_application_set_window_icon(window);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, kInitialBackgroundColor);
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  // Window-control channel: lets Dart apply size presets and read the current
  // monitor metrics instead of reimplementing platform logic per desktop.
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->window_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "com.budgetious/window", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(self->window_channel,
                                            window_method_call_handler, window,
                                            nullptr);

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  g_clear_object(&self->window_channel);
  self->window = nullptr;
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_NON_UNIQUE, nullptr));
}
