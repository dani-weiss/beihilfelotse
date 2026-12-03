import 'dart:io';

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart' show PdfViewer;

import '../scan/scanner.dart';

import '../state/app_state.dart';

/// Vorschaubilder angehängter Fotos und PDFs. Antippen öffnet sie groß.
class AttachmentStrip extends StatelessWidget {
  const AttachmentStrip({super.key, required this.fileNames, this.onRemove});

  final List<String> fileNames;
  final ValueChanged<String>? onRemove;

  @override
  Widget build(BuildContext context) {
    if (fileNames.isEmpty) return const SizedBox.shrink();
    final scanner = AppScope.of(context).scanner;
    return SizedBox(
      height: 96,
      child: ListView.separated(
        padding: const EdgeInsets.only(top: 8),
        scrollDirection: Axis.horizontal,
        itemCount: fileNames.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, n) {
          final name = fileNames[n];
          return FutureBuilder<File>(
            future: scanner.fileFor(name),
            builder: (context, snap) {
              final file = snap.data;
              final pdf = isPdfAttachment(name);
              final thumb = file != null && file.existsSync() && !pdf
                  ? Image.file(file, width: 72, height: 88, fit: BoxFit.cover)
                  : Container(
                      width: 72,
                      height: 88,
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      child: Icon(pdf
                          ? Icons.picture_as_pdf_outlined
                          : Icons.description_outlined),
                    );
              return Stack(
                children: [
                  GestureDetector(
                    onTap: file == null
                        ? null
                        : () => Navigator.of(context).push(MaterialPageRoute<void>(
                              builder: (_) => _PhotoPage(file: file),
                            )),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: thumb,
                    ),
                  ),
                  if (onRemove != null)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: InkWell(
                        onTap: () => onRemove!(name),
                        child: const CircleAvatar(
                          radius: 11,
                          child: Icon(Icons.close, size: 14),
                        ),
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _PhotoPage extends StatelessWidget {
  const _PhotoPage({required this.file});
  final File file;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: isPdfAttachment(file.path)
            ? PdfViewer.file(file.path)
            : InteractiveViewer(
                maxScale: 5,
                child: Center(child: Image.file(file)),
              ),
      );
}
