import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:teamspace/core/network/api_client.dart';
import 'package:teamspace/core/network/api_exception.dart';
import 'package:teamspace/shared/styles/app_shadows.dart';

/// 결재 상세 · 결재 검토 · 공지 상세가 공통으로 쓰는 첨부파일 한 건.
class AttachmentRef {
  final String id;
  final String url; // 서버가 내려준 "/uploads/{id}" 형태 경로
  final String filename;
  final String sizeText;

  const AttachmentRef({
    required this.id,
    required this.url,
    required this.filename,
    this.sizeText = '',
  });
}

/// 첨부 파일 목록 카드.
/// [열기] → GET /uploads/{id} 로 내려받아 기기 임시 폴더에 저장하고,
/// 안드로이드에 설치된 기본 뷰어 앱(PDF 뷰어, 갤러리 등)으로 열어요.
/// 연 파일은 [공유] 버튼으로 다른 앱에 바로 공유할 수 있어요.
class AttachmentListCard extends StatefulWidget {
  const AttachmentListCard({super.key, required this.files, this.title = '첨부'});
  final List<AttachmentRef> files;
  final String title;

  @override
  State<AttachmentListCard> createState() => _AttachmentListCardState();
}

class _AttachmentListCardState extends State<AttachmentListCard> {
  String? _openingId;
  String? _openedId;
  String? _openedPath;

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _open(AttachmentRef file) async {
    if (_openingId != null) return;
    setState(() => _openingId = file.id);
    try {
      final path = await _download(file);
      if (!mounted) return;
      setState(() {
        _openingId = null;
        _openedId = file.id;
        _openedPath = path;
      });
      final result = await OpenFile.open(path);
      if (result.type != ResultType.done && mounted) {
        _toast('파일을 열지 못했어요. 다시 시도해 주세요.');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _openingId = null);
      _toast(e.message);
    } on Object {
      if (!mounted) return;
      setState(() => _openingId = null);
      _toast('파일을 열지 못했어요. 다시 시도해 주세요.');
    }
  }

  Future<String> _download(AttachmentRef file) async {
    final dir = await getTemporaryDirectory();
    final safeName = file.filename.isEmpty ? 'file_${file.id}' : file.filename;
    final savePath = '${dir.path}/${file.id}_$safeName';
    final existing = File(savePath);
    if (await existing.exists() && await existing.length() > 0) return savePath;
    try {
      final res = await ApiClient.instance.dio.get<List<int>>(
        file.url,
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = res.data;
      if (bytes == null) throw const ApiException('파일을 내려받지 못했어요.');
      await existing.writeAsBytes(bytes, flush: true);
      return savePath;
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> _share(String path, String filename) async {
    try {
      await Share.shareXFiles([XFile(path)], text: filename);
    } on Object {
      _toast('공유하지 못했어요.');
    }
  }

  @override
  Widget build(BuildContext context) {
    const textDark = Color(0xFF111827);
    const textGrey = Color(0xFF6B7280);
    const primaryBlue = Color(0xFF2F80ED);
    const cardBorderColor = Color(0x1A000000);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${widget.title} ${widget.files.length}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textDark),
        ),
        const SizedBox(height: 12),
        for (final f in widget.files) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: cardBorderColor, width: 1),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.description_outlined, color: primaryBlue, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.filename,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: textDark),
                          ),
                          if (f.sizeText.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(f.sizeText, style: const TextStyle(fontSize: 12, color: textGrey)),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _openingId == f.id
                        ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                        : TextButton(
                      onPressed: () => _open(f),
                      child: const Text('열기', style: TextStyle(color: primaryBlue, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                if (_openedId == f.id && _openedPath != null) ...[
                  const SizedBox(height: 8),
                  const Divider(height: 1, color: Color(0xFFF3F4F6)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.check_circle, size: 16, color: Color(0xFF16A34A)),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          '완료 · 기기 기본 뷰어로 열었어요',
                          style: TextStyle(fontSize: 12, color: Color(0xFF16A34A)),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _share(_openedPath!, f.filename),
                        child: const Text('공유', style: TextStyle(color: primaryBlue, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}