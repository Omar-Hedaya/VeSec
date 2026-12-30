import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:pdfrx/pdfrx.dart';

/// Opens a local PDF file inside an in-app viewer dialog powered by `pdfrx`.
class PdfPreviewDialog extends StatelessWidget {
  final String fileName;
  final String filePath;
  final VoidCallback? onOpenExternally;
  final VoidCallback? onSave;

  const PdfPreviewDialog({
    required this.fileName,
    required this.filePath,
    this.onOpenExternally,
    this.onSave,
    super.key,
  });

  static Future<void> open(
    BuildContext context, {
    required String fileName,
    required String filePath,
    VoidCallback? onOpenExternally,
    VoidCallback? onSave,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (_) => PdfPreviewDialog(
        fileName: fileName,
        filePath: filePath,
        onOpenExternally: onOpenExternally,
        onSave: onSave,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: (screen.width * 0.92).clamp(320.0, 960.0),
        height: (screen.height * 0.85).clamp(360.0, 860.0),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.picture_as_pdf_rounded, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (onSave != null)
                    IconButton(
                      tooltip: ModStrings.chatDownloadMedia,
                      onPressed: () {
                        Navigator.of(context).pop();
                        onSave!();
                      },
                      icon: const Icon(Icons.download_rounded),
                    ),
                  if (onOpenExternally != null)
                    IconButton(
                      tooltip: ModStrings.openExternally,
                      onPressed: () {
                        Navigator.of(context).pop();
                        onOpenExternally!();
                      },
                      icon: const Icon(Icons.open_in_new),
                    ),
                  IconButton(
                    tooltip: t.general.close,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: PdfViewer.file(
                filePath,
                params: PdfViewerParams(
                  loadingBannerBuilder: (context, bytesDownloaded, totalBytes) {
                    return const Center(child: CircularProgressIndicator());
                  },
                  errorBannerBuilder: (context, error, stackTrace, documentRef) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline, size: 40),
                            const SizedBox(height: 8),
                            Text(
                              ModStrings.couldNotReadFile,
                              textAlign: TextAlign.center,
                            ),
                            if (onOpenExternally != null) ...[
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  onOpenExternally!();
                                },
                                icon: const Icon(Icons.open_in_new, size: 18),
                                label: Text(ModStrings.openExternally),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
