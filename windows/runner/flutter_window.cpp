#include "flutter_window.h"

#include <dwmapi.h>
#include <flutter/standard_method_codec.h>
#include <flutter_windows.h>
#include <shlobj.h>

#include <optional>

#include "flutter/generated_plugin_registrant.h"
#include "resource.h"

namespace {

#ifndef DWMWA_USE_IMMERSIVE_DARK_MODE
#define DWMWA_USE_IMMERSIVE_DARK_MODE 20
#endif

#ifndef DWMWA_BORDER_COLOR
#define DWMWA_BORDER_COLOR 34
#endif

constexpr UINT kTrayCallbackMessage = WM_APP + 0x44;
constexpr UINT kTrayIconUid = 1001;

constexpr UINT kMenuCmdPlayPause = 2001;
constexpr UINT kMenuCmdNext = 2002;
constexpr UINT kMenuCmdPrevious = 2003;
constexpr UINT kMenuCmdOpen = 2004;
constexpr UINT kMenuCmdQuit = 2005;

constexpr int kHotkeyPlayPause = 3001;
constexpr int kHotkeyNext = 3002;
constexpr int kHotkeyPrev = 3003;
constexpr int kHotkeyStop = 3004;

constexpr int kMinWindowWidthLogical = 440;
constexpr int kMinWindowHeightLogical = 540;

using GetSystemMetricsForDpiFn = int(WINAPI*)(int, UINT);

UINT QueryWindowDpi(HWND hwnd) {
  if (hwnd != nullptr) {
    HMONITOR monitor = MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
    if (monitor != nullptr) {
      const UINT dpi = FlutterDesktopGetDpiForMonitor(monitor);
      if (dpi >= 96) {
        return dpi;
      }
    }
  }
  return 96;
}

int QuerySystemMetricForWindow(HWND hwnd, int index) {
  static GetSystemMetricsForDpiFn fn = []() -> GetSystemMetricsForDpiFn {
    HMODULE user32 = GetModuleHandleW(L"user32.dll");
    if (!user32) {
      return nullptr;
    }
    return reinterpret_cast<GetSystemMetricsForDpiFn>(
        GetProcAddress(user32, "GetSystemMetricsForDpi"));
  }();

  if (fn != nullptr) {
    return fn(index, QueryWindowDpi(hwnd));
  }
  return GetSystemMetrics(index);
}

std::wstring Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) {
    return std::wstring();
  }
  const int size_needed = MultiByteToWideChar(
      CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), nullptr, 0);
  if (size_needed <= 0) {
    return std::wstring();
  }
  std::wstring wide(static_cast<size_t>(size_needed), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()),
                      wide.data(), size_needed);
  return wide;
}

std::string WideToUtf8(const std::wstring& wide) {
  if (wide.empty()) {
    return std::string();
  }
  const int size_needed = WideCharToMultiByte(
      CP_UTF8, 0, wide.data(), static_cast<int>(wide.size()), nullptr, 0,
      nullptr, nullptr);
  if (size_needed <= 0) {
    return std::string();
  }
  std::string utf8(static_cast<size_t>(size_needed), '\0');
  WideCharToMultiByte(CP_UTF8, 0, wide.data(), static_cast<int>(wide.size()),
                      utf8.data(), size_needed, nullptr, nullptr);
  return utf8;
}

std::wstring GetCurrentExecutablePath() {
  wchar_t buffer[MAX_PATH] = {};
  const DWORD len = GetModuleFileNameW(nullptr, buffer, MAX_PATH);
  if (len == 0 || len >= MAX_PATH) {
    return std::wstring();
  }
  return std::wstring(buffer, len);
}

std::wstring GetDirectoryOfPath(const std::wstring& path) {
  const size_t pos = path.find_last_of(L"\\/");
  if (pos == std::wstring::npos) {
    return std::wstring();
  }
  return path.substr(0, pos);
}

std::wstring GetDeadwaxShortcutPath(REFKNOWNFOLDERID folder_id) {
  PWSTR raw_dir = nullptr;
  if (FAILED(SHGetKnownFolderPath(folder_id, 0, nullptr, &raw_dir)) ||
      raw_dir == nullptr) {
    return std::wstring();
  }
  std::wstring path(raw_dir);
  CoTaskMemFree(raw_dir);
  if (!path.empty() && path.back() != L'\\' && path.back() != L'/') {
    path.push_back(L'\\');
  }
  path += L"Deadwax.lnk";
  return path;
}

bool FileExistsW(const std::wstring& path) {
  if (path.empty()) {
    return false;
  }
  const DWORD attrs = GetFileAttributesW(path.c_str());
  return attrs != INVALID_FILE_ATTRIBUTES &&
         (attrs & FILE_ATTRIBUTE_DIRECTORY) == 0;
}

bool CreateWindowsShortcut(const std::wstring& target_exe,
                           const std::wstring& working_dir,
                           const std::wstring& shortcut_path) {
  if (target_exe.empty() || shortcut_path.empty()) {
    return false;
  }
  IShellLinkW* shell_link = nullptr;
  HRESULT hr = CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER,
                                IID_IShellLinkW,
                                reinterpret_cast<void**>(&shell_link));
  if (FAILED(hr) || shell_link == nullptr) {
    return false;
  }
  shell_link->SetPath(target_exe.c_str());
  shell_link->SetWorkingDirectory(working_dir.c_str());
  shell_link->SetIconLocation(target_exe.c_str(), 0);
  shell_link->SetDescription(L"Deadwax — Local-First Music Player");

  IPersistFile* persist_file = nullptr;
  hr = shell_link->QueryInterface(IID_IPersistFile,
                                  reinterpret_cast<void**>(&persist_file));
  bool saved = false;
  if (SUCCEEDED(hr) && persist_file != nullptr) {
    saved = SUCCEEDED(persist_file->Save(shortcut_path.c_str(), TRUE));
    persist_file->Release();
  }
  shell_link->Release();
  return saved;
}

flutter::EncodableMap BuildDesktopIntegrationPayload() {
  const std::wstring exe_path = GetCurrentExecutablePath();
  const std::wstring install_dir = GetDirectoryOfPath(exe_path);
  const std::wstring desktop_lnk = GetDeadwaxShortcutPath(FOLDERID_Desktop);
  const std::wstring start_lnk = GetDeadwaxShortcutPath(FOLDERID_Programs);

  flutter::EncodableMap payload;
  payload[flutter::EncodableValue("installDir")] =
      flutter::EncodableValue(WideToUtf8(install_dir));
  payload[flutter::EncodableValue("hasDesktopShortcut")] =
      flutter::EncodableValue(FileExistsW(desktop_lnk));
  payload[flutter::EncodableValue("hasStartMenuShortcut")] =
      flutter::EncodableValue(FileExistsW(start_lnk));
  return payload;
}

const std::string* FindStringArg(const flutter::EncodableMap& args,
                                 const char* key) {
  const auto it = args.find(flutter::EncodableValue(key));
  if (it == args.end()) {
    return nullptr;
  }
  return std::get_if<std::string>(&it->second);
}

const bool* FindBoolArg(const flutter::EncodableMap& args, const char* key) {
  const auto it = args.find(flutter::EncodableValue(key));
  if (it == args.end()) {
    return nullptr;
  }
  return std::get_if<bool>(&it->second);
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  taskbar_created_msg_ = RegisterWindowMessageW(L"TaskbarCreated");

  // Apply borderless integrated titlebar frame attributes before sizing the
  // embedded Flutter view so the first painted frame fills the full client rect.
  ApplyFramelessFrameStyle();

  RECT frame = GetClientArea();
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetupDesktopShellChannel();
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  cached_tray_icon_ =
      LoadIconW(GetModuleHandleW(nullptr), MAKEINTRESOURCEW(IDI_APP_ICON));
  if (cached_tray_icon_ == nullptr) {
    cached_tray_icon_ = LoadIconW(nullptr, IDI_APPLICATION);
  }

  EnsureTrayIcon(true);
  RegisterMediaHotkeys(GetHandle());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
    this->EmitWindowState(true);
  });
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (GetHandle() != nullptr) {
    UnregisterMediaHotkeys(GetHandle());
  }
  RemoveTrayIcon();
  desktop_channel_.reset();

  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

void FlutterWindow::ApplyFramelessFrameStyle() {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr) {
    return;
  }

  // Keep WS_OVERLAPPEDWINDOW so Windows preserves native Aero Snap, resize
  // edges, DWM drop shadow, and Windows 11 rounded corners while WM_NCCALCSIZE
  // removes the native titlebar.
  ApplyWindowDarkMode(true);

  // Subtle Obsidiana hairline border (#202020) on Windows 11.
  COLORREF border_color = RGB(0x20, 0x20, 0x20);
  DwmSetWindowAttribute(hwnd, DWMWA_BORDER_COLOR, &border_color,
                        sizeof(border_color));

  // Extending the DWM frame 1px into the top preserves the native drop shadow
  // and crisp top hairline without painting an OS titlebar.
  const MARGINS margins = {0, 0, 1, 0};
  DwmExtendFrameIntoClientArea(hwnd, &margins);

  SetWindowPos(hwnd, nullptr, 0, 0, 0, 0,
               SWP_FRAMECHANGED | SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER |
                   SWP_NOACTIVATE);
}

void FlutterWindow::SetupDesktopShellChannel() {
  desktop_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "dev.deadwax.deadwax/desktop_shell",
          &flutter::StandardMethodCodec::GetInstance());

  desktop_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { HandleMethodCall(call, std::move(result)); });
}

void FlutterWindow::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& method = call.method_name();

  if (method == "configureTray") {
    bool tooltip_changed = false;
    if (const auto* args =
            std::get_if<flutter::EncodableMap>(call.arguments())) {
      if (const auto* val = FindStringArg(*args, "tooltip")) {
        std::wstring next_tip = Utf8ToWide(*val);
        if (next_tip != tooltip_text_) {
          tooltip_text_ = std::move(next_tip);
          tooltip_changed = true;
        }
      }
      if (const auto* val = FindStringArg(*args, "trackHeader")) {
        track_header_text_ = Utf8ToWide(*val);
      }
      if (const auto* val = FindStringArg(*args, "playPauseLabel")) {
        play_pause_label_ = Utf8ToWide(*val);
      }
      if (const auto* val = FindStringArg(*args, "nextLabel")) {
        next_label_ = Utf8ToWide(*val);
      }
      if (const auto* val = FindStringArg(*args, "previousLabel")) {
        previous_label_ = Utf8ToWide(*val);
      }
      if (const auto* val = FindStringArg(*args, "openLabel")) {
        open_label_ = Utf8ToWide(*val);
      }
      if (const auto* val = FindStringArg(*args, "quitLabel")) {
        quit_label_ = Utf8ToWide(*val);
      }
      if (const auto* val = FindBoolArg(*args, "closeToTray")) {
        close_to_tray_ = *val;
      }
      if (const auto* val = FindBoolArg(*args, "hasTrack")) {
        has_track_ = *val;
      }
      if (const auto* val = FindBoolArg(*args, "canSkipNext")) {
        can_skip_next_ = *val;
      }
      if (const auto* val = FindBoolArg(*args, "canSkipPrevious")) {
        can_skip_previous_ = *val;
      }
    }
    if (!tray_icon_added_ || tooltip_changed) {
      EnsureTrayIcon(tooltip_changed);
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "setCloseToTray") {
    if (const auto* flag = std::get_if<bool>(call.arguments())) {
      close_to_tray_ = *flag;
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "hideToTray") {
    EnsureTrayIcon();
    HideToTray();
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "restoreFromTray") {
    RestoreFromTray();
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "setWindowTheme") {
    if (const auto* is_dark = std::get_if<bool>(call.arguments())) {
      ApplyWindowDarkMode(*is_dark);
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "startWindowDrag") {
    HWND hwnd = GetHandle();
    result->Success(flutter::EncodableValue(true));
    if (hwnd != nullptr) {
      POINT cursor{};
      GetCursorPos(&cursor);
      ReleaseCapture();
      PostMessageW(hwnd, WM_NCLBUTTONDOWN, HTCAPTION,
                   MAKELPARAM(cursor.x, cursor.y));
    }
    return;
  }

  if (method == "startWindowResize") {
    HWND hwnd = GetHandle();
    WPARAM hit = HTTOP;
    if (const auto* edge = std::get_if<std::string>(call.arguments())) {
      if (*edge == "topLeft") {
        hit = HTTOPLEFT;
      } else if (*edge == "topRight") {
        hit = HTTOPRIGHT;
      }
    }
    result->Success(flutter::EncodableValue(true));
    if (hwnd != nullptr && !IsZoomed(hwnd)) {
      POINT cursor{};
      GetCursorPos(&cursor);
      ReleaseCapture();
      PostMessageW(hwnd, WM_NCLBUTTONDOWN, hit,
                   MAKELPARAM(cursor.x, cursor.y));
    }
    return;
  }

  if (method == "minimizeWindow") {
    HWND hwnd = GetHandle();
    if (hwnd != nullptr) {
      ShowWindow(hwnd, SW_MINIMIZE);
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "toggleMaximizeWindow") {
    HWND hwnd = GetHandle();
    if (hwnd != nullptr) {
      ShowWindow(hwnd, IsZoomed(hwnd) ? SW_RESTORE : SW_MAXIMIZE);
      EmitWindowState(true);
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "closeWindow") {
    HWND hwnd = GetHandle();
    result->Success(flutter::EncodableValue(true));
    if (hwnd != nullptr) {
      PostMessageW(hwnd, WM_CLOSE, 0, 0);
    }
    return;
  }

  if (method == "getWindowState") {
    HWND hwnd = GetHandle();
    const bool is_maximized = hwnd != nullptr && IsZoomed(hwnd) != FALSE;
    const bool is_hidden = hwnd != nullptr && IsWindowVisible(hwnd) == FALSE;
    flutter::EncodableMap payload;
    payload[flutter::EncodableValue("isMaximized")] =
        flutter::EncodableValue(is_maximized);
    payload[flutter::EncodableValue("isHidden")] =
        flutter::EncodableValue(is_hidden);
    result->Success(flutter::EncodableValue(payload));
    return;
  }

  if (method == "getDesktopIntegrationState") {
    result->Success(flutter::EncodableValue(BuildDesktopIntegrationPayload()));
    return;
  }

  if (method == "setDesktopShortcut") {
    if (const auto* enable = std::get_if<bool>(call.arguments())) {
      const std::wstring shortcut_path =
          GetDeadwaxShortcutPath(FOLDERID_Desktop);
      if (*enable) {
        const std::wstring exe = GetCurrentExecutablePath();
        CreateWindowsShortcut(exe, GetDirectoryOfPath(exe), shortcut_path);
      } else if (!shortcut_path.empty()) {
        DeleteFileW(shortcut_path.c_str());
      }
    }
    result->Success(flutter::EncodableValue(BuildDesktopIntegrationPayload()));
    return;
  }

  if (method == "setStartMenuShortcut") {
    if (const auto* enable = std::get_if<bool>(call.arguments())) {
      const std::wstring shortcut_path =
          GetDeadwaxShortcutPath(FOLDERID_Programs);
      if (*enable) {
        const std::wstring exe = GetCurrentExecutablePath();
        CreateWindowsShortcut(exe, GetDirectoryOfPath(exe), shortcut_path);
      } else if (!shortcut_path.empty()) {
        DeleteFileW(shortcut_path.c_str());
      }
    }
    result->Success(flutter::EncodableValue(BuildDesktopIntegrationPayload()));
    return;
  }

  if (method == "openInstallDirectory") {
    const std::wstring install_dir =
        GetDirectoryOfPath(GetCurrentExecutablePath());
    if (!install_dir.empty()) {
      ShellExecuteW(GetHandle(), L"open", install_dir.c_str(), nullptr, nullptr,
                    SW_SHOWNORMAL);
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "quitApplication") {
    allow_real_close_ = true;
    RemoveTrayIcon();
    if (GetHandle() != nullptr) {
      PostMessageW(GetHandle(), WM_CLOSE, 0, 0);
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }

  result->NotImplemented();
}

void FlutterWindow::EmitWindowState(bool force) {
  HWND hwnd = GetHandle();
  if (!desktop_channel_ || hwnd == nullptr) {
    return;
  }
  const bool is_maximized = IsZoomed(hwnd) != FALSE;
  const bool is_hidden =
      IsWindowVisible(hwnd) == FALSE || IsIconic(hwnd) != FALSE;
  if (!force && has_emitted_window_state_ &&
      is_maximized == last_emitted_maximized_ &&
      is_hidden == last_emitted_hidden_) {
    return;
  }
  has_emitted_window_state_ = true;
  last_emitted_maximized_ = is_maximized;
  last_emitted_hidden_ = is_hidden;

  flutter::EncodableMap payload;
  payload[flutter::EncodableValue("isMaximized")] =
      flutter::EncodableValue(is_maximized);
  payload[flutter::EncodableValue("isHidden")] =
      flutter::EncodableValue(is_hidden);
  desktop_channel_->InvokeMethod(
      "onWindowStateChanged",
      std::make_unique<flutter::EncodableValue>(payload));
}

void FlutterWindow::EnsureTrayIcon(bool force_modify) {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr) {
    return;
  }
  if (tray_icon_added_ && !force_modify) {
    return;
  }

  ZeroMemory(&tray_icon_data_, sizeof(tray_icon_data_));
  tray_icon_data_.cbSize = sizeof(NOTIFYICONDATAW);
  tray_icon_data_.hWnd = hwnd;
  tray_icon_data_.uID = kTrayIconUid;
  tray_icon_data_.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
  tray_icon_data_.uCallbackMessage = kTrayCallbackMessage;
  tray_icon_data_.hIcon = cached_tray_icon_ != nullptr
                              ? cached_tray_icon_
                              : LoadIconW(nullptr, IDI_APPLICATION);

  const std::wstring& tip = tooltip_text_.empty() ? L"Deadwax" : tooltip_text_;
  wcsncpy_s(tray_icon_data_.szTip, tip.c_str(), _TRUNCATE);

  if (tray_icon_added_) {
    if (!Shell_NotifyIconW(NIM_MODIFY, &tray_icon_data_)) {
      tray_icon_added_ = Shell_NotifyIconW(NIM_ADD, &tray_icon_data_) == TRUE;
    }
  } else {
    tray_icon_added_ = Shell_NotifyIconW(NIM_ADD, &tray_icon_data_) == TRUE;
  }
}

void FlutterWindow::RemoveTrayIcon() {
  if (!tray_icon_added_) {
    return;
  }
  Shell_NotifyIconW(NIM_DELETE, &tray_icon_data_);
  tray_icon_added_ = false;
}

void FlutterWindow::HideToTray() {
  HWND hwnd = GetHandle();
  if (hwnd != nullptr) {
    ShowWindow(hwnd, SW_HIDE);
    EmitWindowState(true);
  }
}

void FlutterWindow::RestoreFromTray() {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr) {
    return;
  }
  if (!IsWindowVisible(hwnd)) {
    ShowWindow(hwnd, SW_SHOW);
  }
  if (IsIconic(hwnd)) {
    ShowWindow(hwnd, SW_RESTORE);
  }
  SetForegroundWindow(hwnd);
  EmitWindowState(true);
}

void FlutterWindow::ShowTrayContextMenu(HWND hwnd) {
  HMENU menu = CreatePopupMenu();
  if (menu == nullptr) {
    return;
  }

  if (!track_header_text_.empty()) {
    AppendMenuW(menu, MF_STRING | MF_DISABLED | MF_GRAYED, 0,
                track_header_text_.c_str());
    AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  }

  const UINT play_flags =
      MF_STRING | (has_track_ ? MF_ENABLED : (MF_DISABLED | MF_GRAYED));
  const UINT prev_flags =
      MF_STRING | (can_skip_previous_ ? MF_ENABLED : (MF_DISABLED | MF_GRAYED));
  const UINT next_flags =
      MF_STRING | (can_skip_next_ ? MF_ENABLED : (MF_DISABLED | MF_GRAYED));

  AppendMenuW(menu, play_flags, kMenuCmdPlayPause, play_pause_label_.c_str());
  AppendMenuW(menu, prev_flags, kMenuCmdPrevious, previous_label_.c_str());
  AppendMenuW(menu, next_flags, kMenuCmdNext, next_label_.c_str());
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, kMenuCmdOpen, open_label_.c_str());
  AppendMenuW(menu, MF_STRING, kMenuCmdQuit, quit_label_.c_str());

  POINT cursor{};
  GetCursorPos(&cursor);
  SetForegroundWindow(hwnd);

  const UINT selected = TrackPopupMenu(
      menu, TPM_RETURNCMD | TPM_RIGHTBUTTON | TPM_NONOTIFY, cursor.x, cursor.y,
      0, hwnd, nullptr);
  PostMessageW(hwnd, WM_NULL, 0, 0);
  DestroyMenu(menu);

  switch (selected) {
    case kMenuCmdPlayPause:
      EmitDesktopCommand("togglePlayPause");
      break;
    case kMenuCmdPrevious:
      EmitDesktopCommand("previousTrack");
      break;
    case kMenuCmdNext:
      EmitDesktopCommand("nextTrack");
      break;
    case kMenuCmdOpen:
      RestoreFromTray();
      break;
    case kMenuCmdQuit:
      if (desktop_channel_) {
        EmitDesktopCommand("requestQuit");
      } else {
        allow_real_close_ = true;
        RemoveTrayIcon();
        PostMessageW(hwnd, WM_CLOSE, 0, 0);
      }
      break;
    default:
      break;
  }
}

void FlutterWindow::RegisterMediaHotkeys(HWND hwnd) {
  if (hwnd == nullptr) {
    return;
  }
  // Best-effort global media key hooks when Deadwax is minimized to the tray.
  RegisterHotKey(hwnd, kHotkeyPlayPause, MOD_NOREPEAT, VK_MEDIA_PLAY_PAUSE);
  RegisterHotKey(hwnd, kHotkeyNext, MOD_NOREPEAT, VK_MEDIA_NEXT_TRACK);
  RegisterHotKey(hwnd, kHotkeyPrev, MOD_NOREPEAT, VK_MEDIA_PREV_TRACK);
  RegisterHotKey(hwnd, kHotkeyStop, MOD_NOREPEAT, VK_MEDIA_STOP);
}

void FlutterWindow::UnregisterMediaHotkeys(HWND hwnd) {
  UnregisterHotKey(hwnd, kHotkeyPlayPause);
  UnregisterHotKey(hwnd, kHotkeyNext);
  UnregisterHotKey(hwnd, kHotkeyPrev);
  UnregisterHotKey(hwnd, kHotkeyStop);
}

void FlutterWindow::EmitDesktopCommand(const char* command) {
  if (!desktop_channel_) {
    return;
  }
  desktop_channel_->InvokeMethod(
      "onDesktopCommand",
      std::make_unique<flutter::EncodableValue>(std::string(command)));
}

void FlutterWindow::ApplyWindowDarkMode(bool is_dark) {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr) {
    return;
  }
  BOOL dark_flag = is_dark ? TRUE : FALSE;
  DwmSetWindowAttribute(hwnd, DWMWA_USE_IMMERSIVE_DARK_MODE, &dark_flag,
                        sizeof(dark_flag));
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (taskbar_created_msg_ != 0 && message == taskbar_created_msg_) {
    tray_icon_added_ = false;
    EnsureTrayIcon(true);
    return 0;
  }

  if (message == WM_NCCALCSIZE && wparam == TRUE) {
    if (IsIconic(hwnd)) {
      return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
    }
    auto* params = reinterpret_cast<NCCALCSIZE_PARAMS*>(lparam);
    const int frame_x = QuerySystemMetricForWindow(hwnd, SM_CXSIZEFRAME);
    const int frame_y = QuerySystemMetricForWindow(hwnd, SM_CYSIZEFRAME);
    const int padding = QuerySystemMetricForWindow(hwnd, SM_CXPADDEDBORDER);

    params->rgrc[0].left += frame_x + padding;
    params->rgrc[0].right -= frame_x + padding;
    params->rgrc[0].bottom -= frame_y + padding;
    if (IsZoomed(hwnd)) {
      params->rgrc[0].top += frame_y + padding;
    }
    return 0;
  }

  // Never collapse Flutter's child viewport to 0x0 when Windows minimizes
  // the window to the taskbar (which would trigger degenerate RenderFlex
  // overflow errors on every visible row); pause animation tickers instead.
  if (message == WM_SIZE && wparam == SIZE_MINIMIZED) {
    EmitWindowState(false);
    return 0;
  }

  if (message == WM_GETMINMAXINFO) {
    auto* mmi = reinterpret_cast<MINMAXINFO*>(lparam);
    const double scale = QueryWindowDpi(hwnd) / 96.0;
    mmi->ptMinTrackSize.x =
        static_cast<LONG>(kMinWindowWidthLogical * scale);
    mmi->ptMinTrackSize.y =
        static_cast<LONG>(kMinWindowHeightLogical * scale);
    return 0;
  }

  if (message == WM_CLOSE && !allow_real_close_) {
    if (close_to_tray_) {
      EnsureTrayIcon();
      HideToTray();
      return 0;
    }
    if (desktop_channel_) {
      EmitDesktopCommand("requestQuit");
      return 0;
    }
  }

  if (message == kTrayCallbackMessage) {
    const UINT event_code = LOWORD(lparam);
    if (event_code == WM_LBUTTONUP || event_code == WM_LBUTTONDBLCLK) {
      RestoreFromTray();
      return 0;
    }
    if (event_code == WM_RBUTTONUP || event_code == WM_CONTEXTMENU) {
      ShowTrayContextMenu(hwnd);
      return 0;
    }
  }

  if (message == WM_HOTKEY) {
    switch (static_cast<int>(wparam)) {
      case kHotkeyPlayPause:
        EmitDesktopCommand("togglePlayPause");
        return 0;
      case kHotkeyNext:
        EmitDesktopCommand("nextTrack");
        return 0;
      case kHotkeyPrev:
        EmitDesktopCommand("previousTrack");
        return 0;
      case kHotkeyStop:
        EmitDesktopCommand("pause");
        return 0;
      default:
        break;
    }
  }

  if (message == WM_APPCOMMAND) {
    const int cmd = GET_APPCOMMAND_LPARAM(lparam);
    switch (cmd) {
      case APPCOMMAND_MEDIA_PLAY_PAUSE:
        EmitDesktopCommand("togglePlayPause");
        return TRUE;
      case APPCOMMAND_MEDIA_PLAY:
        EmitDesktopCommand("play");
        return TRUE;
      case APPCOMMAND_MEDIA_PAUSE:
      case APPCOMMAND_MEDIA_STOP:
        EmitDesktopCommand("pause");
        return TRUE;
      case APPCOMMAND_MEDIA_NEXTTRACK:
        EmitDesktopCommand("nextTrack");
        return TRUE;
      case APPCOMMAND_MEDIA_PREVIOUSTRACK:
        EmitDesktopCommand("previousTrack");
        return TRUE;
      default:
        break;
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
    case WM_SIZE:
      EmitWindowState(false);
      break;
    case WM_FONTCHANGE:
      if (flutter_controller_) {
        flutter_controller_->engine()->ReloadSystemFonts();
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
