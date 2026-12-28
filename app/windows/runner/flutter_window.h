#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <memory>
#include <string>

#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  void SetupModChannel();
  bool StartVoiceRecording(std::string& error_code, std::string& error_message);
  bool StopVoiceRecording(std::string& out_path, std::string& error_code,
                          std::string& error_message);
  void CancelVoiceRecording();
  bool PlayAudioFile(const std::string& path_utf8, int& duration_ms,
                     std::string& error_code, std::string& error_message);
  void PauseAudioFile();
  void ResumeAudioFile();
  void SeekAudioFile(int position_ms);
  void StopAudioFile();
  flutter::EncodableMap GetAudioState();

  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Native VeSec method channel (voice recording & playback on Windows).
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> mod_channel_;
  bool voice_recording_ = false;
  std::wstring voice_output_path_;
  bool audio_open_ = false;
  bool audio_completed_ = false;
  int audio_duration_ms_ = 0;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
