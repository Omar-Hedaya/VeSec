import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Pure PowerShell helper for Windows desktop screenshot capture & image clipboard copy.
/// Avoids any extra native plugins while working reliably on Windows 10/11.
class WindowsScreenshotHelper {
  WindowsScreenshotHelper._();

  /// Captures the primary screen (or full virtual screen) to a PNG file in temp storage.
  /// Returns the saved PNG [File], or `null` if cancelled or failed.
  static Future<File?> captureFullScreen({bool virtualScreen = false}) async {
    if (!Platform.isWindows) return null;
    final tempDir = await getTemporaryDirectory();
    final outPath = '${tempDir.path}${Platform.pathSeparator}vesec_shot_${DateTime.now().millisecondsSinceEpoch}.png';
    final escapedPath = outPath.replaceAll("'", "''");
    final boundsExpr = virtualScreen
        ? r'$bounds = [System.Windows.Forms.SystemInformation]::VirtualScreen'
        : r'$bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds';

    final script =
        '''
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
$boundsExpr
\$bmp = New-Object System.Drawing.Bitmap \$bounds.Width, \$bounds.Height
\$gfx = [System.Drawing.Graphics]::FromImage(\$bmp)
\$gfx.CopyFromScreen(\$bounds.Location, [System.Drawing.Point]::Empty, \$bounds.Size)
\$bmp.Save('$escapedPath', [System.Drawing.Imaging.ImageFormat]::Png)
\$gfx.Dispose()
\$bmp.Dispose()
''';

    final res = await Process.run(
      'powershell.exe',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-Command', script],
    );
    if (res.exitCode != 0) return null;
    final file = File(outPath);
    if (!await file.exists() || await file.length() == 0) return null;
    return file;
  }

  /// Shows a translucent fullscreen drag-select overlay on Windows and captures the chosen region.
  /// Pressing Esc or right-clicking cancels and returns `null`.
  static Future<File?> captureRegion() async {
    if (!Platform.isWindows) return null;
    final tempDir = await getTemporaryDirectory();
    final outPath = '${tempDir.path}${Platform.pathSeparator}vesec_region_${DateTime.now().millisecondsSinceEpoch}.png';
    final scriptFile = File('${tempDir.path}${Platform.pathSeparator}vesec_snip_${DateTime.now().millisecondsSinceEpoch}.ps1');
    final escapedPath = outPath.replaceAll("'", "''");

    final script =
        '''
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
\$ErrorActionPreference = 'Stop'

\$bounds = [System.Windows.Forms.SystemInformation]::VirtualScreen
\$fullBmp = New-Object System.Drawing.Bitmap \$bounds.Width, \$bounds.Height
\$fullGfx = [System.Drawing.Graphics]::FromImage(\$fullBmp)
\$fullGfx.CopyFromScreen(\$bounds.Location, [System.Drawing.Point]::Empty, \$bounds.Size)
\$fullGfx.Dispose()

\$form = New-Object System.Windows.Forms.Form
\$form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
\$form.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
\$form.Bounds = \$bounds
\$form.TopMost = \$true
\$form.ShowInTaskbar = \$false
\$form.Cursor = [System.Windows.Forms.Cursors]::Cross
\$form.DoubleBuffered = \$true
\$form.BackgroundImage = \$fullBmp

\$script:startPt = [System.Drawing.Point]::Empty
\$script:curPt = [System.Drawing.Point]::Empty
\$script:dragging = \$false
\$script:selectedRect = [System.Drawing.Rectangle]::Empty
\$script:dimBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(110, 0, 0, 0))
\$script:borderPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 0, 229, 255), 2)

\$form.Add_Paint({
  param(\$s, \$e)
  \$g = \$e.Graphics
  \$fullRect = New-Object System.Drawing.Rectangle(0, 0, \$form.Width, \$form.Height)
  \$region = New-Object System.Drawing.Region(\$fullRect)
  if (\$script:selectedRect.Width -gt 0 -and \$script:selectedRect.Height -gt 0) {
    \$region.Exclude(\$script:selectedRect)
  }
  \$g.FillRegion(\$script:dimBrush, \$region)
  \$region.Dispose()
  if (\$script:selectedRect.Width -gt 0 -and \$script:selectedRect.Height -gt 0) {
    \$g.DrawRectangle(\$script:borderPen, \$script:selectedRect)
  }
})

\$form.Add_MouseDown({
  param(\$s, \$e)
  if (\$e.Button -eq [System.Windows.Forms.MouseButtons]::Right) {
    \$script:selectedRect = [System.Drawing.Rectangle]::Empty
    \$form.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    \$form.Close()
    return
  }
  \$script:dragging = \$true
  \$script:startPt = \$e.Location
  \$script:curPt = \$e.Location
  \$script:selectedRect = [System.Drawing.Rectangle]::Empty
})

\$form.Add_MouseMove({
  param(\$s, \$e)
  if (-not \$script:dragging) { return }
  \$script:curPt = \$e.Location
  \$x = [Math]::Min(\$script:startPt.X, \$script:curPt.X)
  \$y = [Math]::Min(\$script:startPt.Y, \$script:curPt.Y)
  \$w = [Math]::Abs(\$script:curPt.X - \$script:startPt.X)
  \$h = [Math]::Abs(\$script:curPt.Y - \$script:startPt.Y)
  \$script:selectedRect = New-Object System.Drawing.Rectangle(\$x, \$y, \$w, \$h)
  \$form.Invalidate()
})

\$form.Add_MouseUp({
  param(\$s, \$e)
  if (-not \$script:dragging) { return }
  \$script:dragging = \$false
  if (\$script:selectedRect.Width -gt 5 -and \$script:selectedRect.Height -gt 5) {
    \$form.DialogResult = [System.Windows.Forms.DialogResult]::OK
  } else {
    \$form.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
  }
  \$form.Close()
})

\$form.Add_KeyDown({
  param(\$s, \$e)
  if (\$e.KeyCode -eq [System.Windows.Forms.Keys]::Escape) {
    \$script:selectedRect = [System.Drawing.Rectangle]::Empty
    \$form.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    \$form.Close()
  }
})

\$result = \$form.ShowDialog()
\$script:dimBrush.Dispose()
\$script:borderPen.Dispose()
\$form.Dispose()

if (\$result -eq [System.Windows.Forms.DialogResult]::OK -and \$script:selectedRect.Width -gt 5 -and \$script:selectedRect.Height -gt 5) {
  \$crop = \$fullBmp.Clone(\$script:selectedRect, \$fullBmp.PixelFormat)
  \$crop.Save('$escapedPath', [System.Drawing.Imaging.ImageFormat]::Png)
  \$crop.Dispose()
}
\$fullBmp.Dispose()
''';

    try {
      await scriptFile.writeAsString(script, flush: true);
      final res = await Process.run(
        'powershell.exe',
        ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-WindowStyle', 'Hidden', '-File', scriptFile.path],
      );
      if (res.exitCode != 0) return null;
      final file = File(outPath);
      if (!await file.exists() || await file.length() == 0) return null;
      return file;
    } finally {
      try {
        if (await scriptFile.exists()) await scriptFile.delete();
      } catch (_) {}
    }
  }

  /// Copies PNG bytes to the Windows clipboard as a real image bitmap using STA PowerShell.
  static Future<bool> copyImageToClipboard(List<int> pngBytes) async {
    if (!Platform.isWindows) return false;
    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}${Platform.pathSeparator}vesec_clip_${DateTime.now().millisecondsSinceEpoch}.png');
    try {
      await tempFile.writeAsBytes(pngBytes, flush: true);
      final escapedPath = tempFile.path.replaceAll("'", "''");
      final script =
          '''
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
\$bytes = [System.IO.File]::ReadAllBytes('$escapedPath')
\$ms = New-Object System.IO.MemoryStream(, \$bytes)
\$img = [System.Drawing.Image]::FromStream(\$ms)
[System.Windows.Forms.Clipboard]::SetImage(\$img)
\$img.Dispose()
\$ms.Dispose()
''';
      final res = await Process.run(
        'powershell.exe',
        ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-WindowStyle', 'Hidden', '-Command', script],
      );
      return res.exitCode == 0;
    } catch (_) {
      return false;
    } finally {
      try {
        if (await tempFile.exists()) await tempFile.delete();
      } catch (_) {}
    }
  }
}
