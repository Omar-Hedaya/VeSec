#include "flutter_window.h"

#include <mmsystem.h>

#include <chrono>
#include <iterator>
#include <optional>
#include <string>

#include <flutter/standard_method_codec.h>

#include "flutter/generated_plugin_registrant.h"
#include "utils.h"

namespace {

constexpr wchar_t kVoiceMciAlias[] = L"vesec_voice_rec";
constexpr char kModChannelName[] = "org.localsend.localsend_app/localsend";

std::string MciErrorMessage(MCIERROR err) {
  wchar_t buffer[256] = {};
  if (mciGetErrorStringW(err, buffer, static_cast<UINT>(std::size(buffer)))) {
    std::string utf8 = Utf8FromUtf16(buffer);
    if (!utf8.empty()) {
      return utf8;
    }
  }
  return "Windows audio error code " + std::to_string(err);
}

std::wstring BuildTempVoicePath() {
  wchar_t temp_dir[MAX_PATH] = {};
  const DWORD len = GetTempPathW(static_cast<DWORD>(std::size(temp_dir)), temp_dir);
  std::wstring base = (len > 0 && len < std::size(temp_dir)) ? std::wstring(temp_dir, len) : L".\\";
  const auto now_ms = std::chrono::duration_cast<std::chrono::milliseconds>(
                          std::chrono::system_clock::now().time_since_epoch())
                          .count();
  return base + L"vesec_voice_" + std::to_wstring(now_ms) + L".wav";
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {
  CancelVoiceRecording();
}

void FlutterWindow::SetupModChannel() {
  mod_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), kModChannelName,
      &flutter::StandardMethodCodec::GetInstance());

  mod_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        const auto& method = call.method_name();
        if (method == "startVoiceRecording") {
          std::string error_code;
          std::string error_message;
          if (StartVoiceRecording(error_code, error_message)) {
            result->Success(flutter::EncodableValue(true));
          } else {
            result->Error(error_code, error_message);
          }
          return;
        }
        if (method == "stopVoiceRecording") {
          std::string out_path;
          std::string error_code;
          std::string error_message;
          if (StopVoiceRecording(out_path, error_code, error_message)) {
            result->Success(flutter::EncodableValue(out_path));
          } else if (error_code == "NOT_RECORDING") {
            result->Success();
          } else {
            result->Error(error_code, error_message);
          }
          return;
        }
        if (method == "cancelVoiceRecording") {
          CancelVoiceRecording();
          result->Success();
          return;
        }
        result->NotImplemented();
      });
}

bool FlutterWindow::StartVoiceRecording(std::string& error_code,
                                        std::string& error_message) {
  if (waveInGetNumDevs() == 0) {
    error_code = "NO_MIC_DEVICE";
    error_message = "No microphone input device detected.";
    return false;
  }

  // Ensure no stale MCI alias remains open from a previous attempt.
  CancelVoiceRecording();

  const std::wstring open_cmd =
      std::wstring(L"open new type waveaudio alias ") + kVoiceMciAlias;
  MCIERROR err = mciSendStringW(open_cmd.c_str(), nullptr, 0, nullptr);
  if (err != 0) {
    error_code = "MIC_OPEN_FAILED";
    error_message = MciErrorMessage(err);
    return false;
  }

  // Best-effort mono 16kHz 16-bit PCM format; drivers that reject it keep their default format.
  const std::wstring fmt_cmd =
      std::wstring(L"set ") + kVoiceMciAlias +
      L" time format ms bitspersample 16 channels 1 samplespersec 16000 alignment 2 bytespersec 32000";
  mciSendStringW(fmt_cmd.c_str(), nullptr, 0, nullptr);

  const std::wstring record_cmd = std::wstring(L"record ") + kVoiceMciAlias;
  err = mciSendStringW(record_cmd.c_str(), nullptr, 0, nullptr);
  if (err != 0) {
    const std::wstring close_cmd = std::wstring(L"close ") + kVoiceMciAlias;
    mciSendStringW(close_cmd.c_str(), nullptr, 0, nullptr);
    error_code = "MIC_RECORD_FAILED";
    error_message = MciErrorMessage(err);
    return false;
  }

  voice_output_path_ = BuildTempVoicePath();
  voice_recording_ = true;
  return true;
}

bool FlutterWindow::StopVoiceRecording(std::string& out_path,
                                       std::string& error_code,
                                       std::string& error_message) {
  if (!voice_recording_) {
    error_code = "NOT_RECORDING";
    error_message = "No active voice recording.";
    return false;
  }

  const std::wstring stop_cmd = std::wstring(L"stop ") + kVoiceMciAlias;
  mciSendStringW(stop_cmd.c_str(), nullptr, 0, nullptr);

  const std::wstring save_cmd =
      std::wstring(L"save ") + kVoiceMciAlias + L" \"" + voice_output_path_ + L"\"";
  const MCIERROR err = mciSendStringW(save_cmd.c_str(), nullptr, 0, nullptr);

  const std::wstring close_cmd = std::wstring(L"close ") + kVoiceMciAlias;
  mciSendStringW(close_cmd.c_str(), nullptr, 0, nullptr);

  const std::wstring saved_path = voice_output_path_;
  voice_output_path_.clear();
  voice_recording_ = false;

  if (err != 0) {
    DeleteFileW(saved_path.c_str());
    error_code = "MIC_SAVE_FAILED";
    error_message = MciErrorMessage(err);
    return false;
  }

  out_path = Utf8FromUtf16(saved_path.c_str());
  if (out_path.empty()) {
    DeleteFileW(saved_path.c_str());
    error_code = "MIC_SAVE_FAILED";
    error_message = "Failed to encode output file path.";
    return false;
  }
  return true;
}

void FlutterWindow::CancelVoiceRecording() {
  const std::wstring stop_cmd = std::wstring(L"stop ") + kVoiceMciAlias;
  mciSendStringW(stop_cmd.c_str(), nullptr, 0, nullptr);
  const std::wstring close_cmd = std::wstring(L"close ") + kVoiceMciAlias;
  mciSendStringW(close_cmd.c_str(), nullptr, 0, nullptr);
  if (!voice_output_path_.empty()) {
    DeleteFileW(voice_output_path_.c_str());
    voice_output_path_.clear();
  }
  voice_recording_ = false;
}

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
  SetupModChannel();
  SetChildContent(flutter_controller_->view()->GetNativeWindow());
  return true;
}

void FlutterWindow::OnDestroy() {
  CancelVoiceRecording();
  mod_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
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
