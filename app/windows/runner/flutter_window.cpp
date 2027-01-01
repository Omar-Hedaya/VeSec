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
constexpr wchar_t kPlayMciAlias[] = L"vesec_voice_play";
constexpr char kModChannelName[] = "org.localsend.localsend_app/localsend";

std::wstring Utf16FromUtf8(const std::string& utf8_string) {
  if (utf8_string.empty()) {
    return L"";
  }
  const int size = MultiByteToWideChar(CP_UTF8, 0, utf8_string.c_str(), -1, nullptr, 0);
  if (size <= 1) {
    return L"";
  }
  std::wstring result(static_cast<size_t>(size - 1), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8_string.c_str(), -1, result.data(), size);
  return result;
}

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
  StopAudioFile();
}

void FlutterWindow::SetupModChannel() {
  mod_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), kModChannelName,
      &flutter::StandardMethodCodec::GetInstance());

  mod_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        const auto& method = call.method_name();
        if (method == "setWindowExcludedFromCapture") {
          // WDA_EXCLUDEFROMCAPTURE (0x11) needs Windows 10 2004+. Resolve dynamically and fail
          // safely (return false) on older builds; never fall back to WDA_MONITOR (black box).
          bool enable = false;
          const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
          if (args != nullptr) {
            const auto it = args->find(flutter::EncodableValue("enabled"));
            if (it != args->end()) {
              if (const auto* b = std::get_if<bool>(&it->second)) {
                enable = *b;
              }
            }
          }
          bool ok = false;
          HMODULE user32 = ::GetModuleHandleW(L"user32.dll");
          if (user32 != nullptr) {
            using SetAffinityFn = BOOL(WINAPI*)(HWND, DWORD);
            auto fn = reinterpret_cast<SetAffinityFn>(::GetProcAddress(user32, "SetWindowDisplayAffinity"));
            HWND hwnd = GetHandle();
            if (fn != nullptr && hwnd != nullptr) {
              constexpr DWORD kWdaNone = 0x0;
              constexpr DWORD kWdaExcludeFromCapture = 0x11;
              ok = fn(hwnd, enable ? kWdaExcludeFromCapture : kWdaNone) != FALSE;
            }
          }
          result->Success(flutter::EncodableValue(ok));
          return;
        }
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
        if (method == "playAudio") {
          const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
          std::string path;
          if (args != nullptr) {
            const auto it = args->find(flutter::EncodableValue("path"));
            if (it != args->end()) {
              if (const auto* s = std::get_if<std::string>(&it->second)) {
                path = *s;
              }
            }
          }
          int duration_ms = 0;
          std::string error_code;
          std::string error_message;
          if (PlayAudioFile(path, duration_ms, error_code, error_message)) {
            result->Success(flutter::EncodableValue(duration_ms));
          } else {
            result->Error(error_code, error_message);
          }
          return;
        }
        if (method == "pauseAudio") {
          PauseAudioFile();
          result->Success();
          return;
        }
        if (method == "resumeAudio") {
          ResumeAudioFile();
          result->Success();
          return;
        }
        if (method == "seekAudio") {
          const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
          int pos_ms = 0;
          if (args != nullptr) {
            const auto it = args->find(flutter::EncodableValue("positionMs"));
            if (it != args->end()) {
              if (const auto* v = std::get_if<int32_t>(&it->second)) {
                pos_ms = *v;
              } else if (const auto* v64 = std::get_if<int64_t>(&it->second)) {
                pos_ms = static_cast<int>(*v64);
              }
            }
          }
          SeekAudioFile(pos_ms);
          result->Success();
          return;
        }
        if (method == "stopAudio") {
          StopAudioFile();
          result->Success();
          return;
        }
        if (method == "getAudioState") {
          result->Success(flutter::EncodableValue(GetAudioState()));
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

bool FlutterWindow::PlayAudioFile(const std::string& path_utf8,
                                  int& duration_ms,
                                  std::string& error_code,
                                  std::string& error_message) {
  StopAudioFile();
  const std::wstring path = Utf16FromUtf8(path_utf8);
  if (path.empty()) {
    error_code = "INVALID_PATH";
    error_message = "Empty audio file path.";
    return false;
  }

  const std::wstring open_cmd =
      L"open \"" + path + L"\" alias " + kPlayMciAlias;
  MCIERROR err = mciSendStringW(open_cmd.c_str(), nullptr, 0, nullptr);
  if (err != 0) {
    error_code = "AUDIO_OPEN_FAILED";
    error_message = MciErrorMessage(err);
    return false;
  }

  const std::wstring fmt_cmd = std::wstring(L"set ") + kPlayMciAlias + L" time format ms";
  mciSendStringW(fmt_cmd.c_str(), nullptr, 0, nullptr);

  wchar_t len_buf[64] = {};
  const std::wstring len_cmd = std::wstring(L"status ") + kPlayMciAlias + L" length";
  if (mciSendStringW(len_cmd.c_str(), len_buf, static_cast<UINT>(std::size(len_buf)), nullptr) == 0) {
    audio_duration_ms_ = _wtoi(len_buf);
  } else {
    audio_duration_ms_ = 0;
  }

  const std::wstring play_cmd = std::wstring(L"play ") + kPlayMciAlias + L" from 0";
  err = mciSendStringW(play_cmd.c_str(), nullptr, 0, nullptr);
  if (err != 0) {
    const std::wstring close_cmd = std::wstring(L"close ") + kPlayMciAlias;
    mciSendStringW(close_cmd.c_str(), nullptr, 0, nullptr);
    audio_duration_ms_ = 0;
    error_code = "AUDIO_PLAY_FAILED";
    error_message = MciErrorMessage(err);
    return false;
  }

  audio_open_ = true;
  audio_completed_ = false;
  duration_ms = audio_duration_ms_;
  return true;
}

void FlutterWindow::PauseAudioFile() {
  if (!audio_open_) return;
  const std::wstring pause_cmd = std::wstring(L"pause ") + kPlayMciAlias;
  mciSendStringW(pause_cmd.c_str(), nullptr, 0, nullptr);
}

void FlutterWindow::ResumeAudioFile() {
  if (!audio_open_) return;
  audio_completed_ = false;
  const std::wstring resume_cmd = std::wstring(L"resume ") + kPlayMciAlias;
  if (mciSendStringW(resume_cmd.c_str(), nullptr, 0, nullptr) != 0) {
    const std::wstring play_cmd = std::wstring(L"play ") + kPlayMciAlias;
    mciSendStringW(play_cmd.c_str(), nullptr, 0, nullptr);
  }
}

void FlutterWindow::SeekAudioFile(int position_ms) {
  if (!audio_open_) return;
  audio_completed_ = false;
  const int clamped = position_ms < 0 ? 0 : position_ms;
  wchar_t mode_buf[64] = {};
  const std::wstring mode_cmd = std::wstring(L"status ") + kPlayMciAlias + L" mode";
  const bool was_playing =
      (mciSendStringW(mode_cmd.c_str(), mode_buf, static_cast<UINT>(std::size(mode_buf)), nullptr) == 0 &&
       std::wstring(mode_buf) == L"playing");
  const std::wstring seek_cmd =
      std::wstring(L"seek ") + kPlayMciAlias + L" to " + std::to_wstring(clamped);
  mciSendStringW(seek_cmd.c_str(), nullptr, 0, nullptr);
  if (was_playing) {
    const std::wstring play_cmd = std::wstring(L"play ") + kPlayMciAlias;
    mciSendStringW(play_cmd.c_str(), nullptr, 0, nullptr);
  }
}

void FlutterWindow::StopAudioFile() {
  const std::wstring stop_cmd = std::wstring(L"stop ") + kPlayMciAlias;
  mciSendStringW(stop_cmd.c_str(), nullptr, 0, nullptr);
  const std::wstring close_cmd = std::wstring(L"close ") + kPlayMciAlias;
  mciSendStringW(close_cmd.c_str(), nullptr, 0, nullptr);
  audio_open_ = false;
  audio_completed_ = false;
  audio_duration_ms_ = 0;
}

flutter::EncodableMap FlutterWindow::GetAudioState() {
  bool playing = false;
  int pos_ms = 0;
  if (audio_open_) {
    wchar_t mode_buf[64] = {};
    const std::wstring mode_cmd = std::wstring(L"status ") + kPlayMciAlias + L" mode";
    if (mciSendStringW(mode_cmd.c_str(), mode_buf, static_cast<UINT>(std::size(mode_buf)), nullptr) == 0) {
      playing = (std::wstring(mode_buf) == L"playing");
    }
    wchar_t pos_buf[64] = {};
    const std::wstring pos_cmd = std::wstring(L"status ") + kPlayMciAlias + L" position";
    if (mciSendStringW(pos_cmd.c_str(), pos_buf, static_cast<UINT>(std::size(pos_buf)), nullptr) == 0) {
      pos_ms = _wtoi(pos_buf);
    }
    if (!playing && audio_duration_ms_ > 0 && pos_ms >= audio_duration_ms_) {
      audio_completed_ = true;
    }
  }
  return flutter::EncodableMap{
      {flutter::EncodableValue("playing"), flutter::EncodableValue(playing)},
      {flutter::EncodableValue("completed"), flutter::EncodableValue(audio_completed_)},
      {flutter::EncodableValue("positionMs"), flutter::EncodableValue(pos_ms)},
      {flutter::EncodableValue("durationMs"), flutter::EncodableValue(audio_duration_ms_)},
  };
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
  StopAudioFile();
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
