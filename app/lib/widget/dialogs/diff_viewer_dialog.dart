import 'dart:io';

import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/diff_helper.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Displays an AMOLED-styled inline diff comparing two local text/code files.
class DiffViewerDialog extends StatelessWidget {
  final String nameA;
  final String pathA;
  final String nameB;
  final String pathB;

  const DiffViewerDialog({
    required this.nameA,
    required this.pathA,
    required this.nameB,
    required this.pathB,
    super.key,
  });

  static Future<void> open(
    BuildContext context, {
    required String nameA,
    required String pathA,
    required String nameB,
    required String pathB,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (_) => DiffViewerDialog(nameA: nameA, pathA: pathA, nameB: nameB, pathB: pathB),
    );
  }

  Future<List<DiffLine>> _computeDiff() async {
    final a = await File(pathA).readAsString();
    final b = await File(pathB).readAsString();
    return DiffHelper.diff(a, b);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${ModStrings.compareDiff}: $nameA ↔ $nameB', maxLines: 1, overflow: TextOverflow.ellipsis),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: FutureBuilder<List<DiffLine>>(
          future: _computeDiff(),
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text(ModStrings.couldNotReadFile));
            }
            final lines = snapshot.data ?? const [];
            return ListView.builder(
              itemCount: lines.length,
              itemBuilder: (_, i) {
                final line = lines[i];
                final bg = switch (line.kind) {
                  DiffKind.added => Colors.green.withValues(alpha: 0.18),
                  DiffKind.removed => Colors.red.withValues(alpha: 0.18),
                  DiffKind.same => Colors.transparent,
                };
                final prefix = switch (line.kind) {
                  DiffKind.added => '+ ',
                  DiffKind.removed => '- ',
                  DiffKind.same => '  ',
                };
                return Container(
                  color: bg,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  child: Text(
                    '$prefix${line.text}',
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                  ),
                );
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
      ],
    );
  }
}
