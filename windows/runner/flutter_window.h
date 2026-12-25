#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <shellapi.h>

#include <memory>
#include <string>

#include "win32_window.h"

// Top-level Win32 window hosting Deadwax's frameless integrated Flutter view,
// native Windows System Tray icon/menu, close-to-tray interception, and
// hardware media key handling.
class FlutterWindow : public Win32Window {
 public:
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  void SetupDesktopShellChannel();
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
  void ApplyFramelessFrameStyle();
  void EmitWindowState(bool force = false);
  void EnsureTrayIcon(bool force_modify = false);
  void RemoveTrayIcon();
  void ShowTrayContextMenu(HWND hwnd);
  void RestoreFromTray();
  void HideToTray();
  void RegisterMediaHotkeys(HWND hwnd);
  void UnregisterMediaHotkeys(HWND hwnd);
  void EmitDesktopCommand(const char* command);
  void ApplyWindowDarkMode(bool is_dark);

  flutter::DartProject project_;
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      desktop_channel_;

  NOTIFYICONDATAW tray_icon_data_{};
  HICON cached_tray_icon_ = nullptr;
  bool tray_icon_added_ = false;
  bool close_to_tray_ = true;
  bool allow_real_close_ = false;
  bool has_track_ = false;
  bool can_skip_next_ = false;
  bool can_skip_previous_ = false;
  bool last_emitted_maximized_ = false;
  bool last_emitted_hidden_ = false;
  bool has_emitted_window_state_ = false;
  UINT taskbar_created_msg_ = 0;

  std::wstring tooltip_text_ = L"Deadwax";
  std::wstring track_header_text_;
  std::wstring play_pause_label_ = L"Play / Pause";
  std::wstring next_label_ = L"Next Track";
  std::wstring previous_label_ = L"Previous Track";
  std::wstring open_label_ = L"Open Deadwax";
  std::wstring quit_label_ = L"Quit";
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
