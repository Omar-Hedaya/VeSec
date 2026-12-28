# Termux Direct Send Automation (LocalSend Mod)

LocalSend Mod exposes a custom Android intent (`org.localsend.omar_mod.DIRECT_SEND`) so external tools like **Termux** can launch a direct send with minimal interaction.

## Supported Extras

| Extra | Type | Description |
|-------|------|-------------|
| `file_path` | String | Absolute path to the file on device storage to prepare for sending. |
| `text` | String | Plain text message to prepare for sending (used if `file_path` is omitted). |
| `target_alias` | String | Optional nearby device alias (case-insensitive) to match automatically. |
| `target_ip` | String | Optional target device IP address to match automatically. |

## Examples

Send a file to a device by alias:
```bash
am start \
  -a org.localsend.omar_mod.DIRECT_SEND \
  -n org.localsend.omar_mod/org.localsend.localsend_app.MainActivity \
  --es file_path "/sdcard/Download/report.pdf" \
  --es target_alias "My PC"
```

Send a text snippet to a device by IP:
```bash
am start \
  -a org.localsend.omar_mod.DIRECT_SEND \
  -n org.localsend.omar_mod/org.localsend.localsend_app.MainActivity \
  --es text "Hello from Termux" \
  --es target_ip "192.168.1.42"
```
