#include "flutter_window.h"

#include <dwmapi.h>
#include <flutter/standard_method_codec.h>

#include <optional>

#include "flutter/generated_plugin_registrant.h"
#include "resource.h"

namespace {

#ifndef DWMWA_USE_IMMERSIVE_DARK_MODE
#define DWMWA_USE_IMMERSIVE_DARK_MODE 20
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

  flutter_controller_->engine()->SetNextFrameCallback([&]() { this->Show(); });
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
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
