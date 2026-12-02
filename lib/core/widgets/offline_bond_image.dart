import 'dart:io';

import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';

import '../../data/services/image_sync_service.dart';
import '../theme/app_theme.dart';

class OfflineBondImage extends StatefulWidget {
  final String imageUrl;
  final String bondSerial;
  final bool isOnline;
  final String apiKey;

  const OfflineBondImage({
    super.key,
    required this.imageUrl,
    required this.bondSerial,
    required this.isOnline,
    this.apiKey = '',
  });

  @override
  State<OfflineBondImage> createState() => _OfflineBondImageState();
}

class _OfflineBondImageState extends State<OfflineBondImage> {
  File? _localFile;
  bool _isLoading = true;
  bool _downloadFailed = false;

  @override
  void initState() {
    super.initState();
    _resolveImage();
  }

  @override
  void didUpdateWidget(covariant OfflineBondImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.isOnline != widget.isOnline) {
      _resolveImage();
    }
  }

  Future<void> _resolveImage() async {
    setState(() {
      _isLoading = true;
      _downloadFailed = false;
    });

    final existing =
        await ImageSyncService.instance.getExistingLocalImage(widget.imageUrl);
    if (!mounted) return;

    if (existing != null) {
      setState(() {
        _localFile = existing;
        _isLoading = false;
      });
      return;
    }

    if (widget.isOnline) {
      final downloaded = await ImageSyncService.instance.downloadSingleImage(
        widget.imageUrl,
        apiKey: widget.apiKey,
      );
      if (!mounted) return;
      setState(() {
        _localFile = downloaded;
        _downloadFailed = downloaded == null;
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _localFile = null;
      _isLoading = false;
    });
  }

  bool get _isAvif =>
      widget.imageUrl.toLowerCase().split('?').first.endsWith('.avif');

  @override
  Widget build(BuildContext context) {
    final file = _localFile;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.slate200),
        color: AppColors.slate100,
      ),
      clipBehavior: Clip.antiAlias,
      child: _isLoading
          ? const SizedBox(
              height: 210,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(strokeWidth: 2.2),
                    SizedBox(height: 10),
                    Text(
                      'جاري تجهيز صورة السند...',
                      style: TextStyle(fontSize: 12, color: AppColors.slate600),
                    ),
                  ],
                ),
              ),
            )
          : file == null
              ? _buildUnavailableState()
              : InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => OfflineBondImageLightbox(
                          file: file,
                          bondSerial: widget.bondSerial,
                          isAvif: _isAvif,
                        ),
                      ),
                    );
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 210,
                        child: Image.file(
                          file,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return _buildDecodeError();
                          },
                        ),
                      ),
                      Container(
                        color: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.zoom_in,
                              size: 18,
                              color: AppColors.blue600,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'اضغط لتكبير صورة السند (محفوظة محلياً)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.blue600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildUnavailableState() {
    final String msg;
    if (_downloadFailed) {
      msg = 'تعذر تحميل صورة السند من الخادم.';
    } else if (!widget.isOnline) {
      msg = 'الصورة غير محمّلة بعد — قم بالمزامنة عند توفر الإنترنت';
    } else {
      msg = 'الصورة غير متوفرة حالياً.';
    }

    return SizedBox(
      height: 190,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              widget.isOnline
                  ? Icons.broken_image_outlined
                  : Icons.cloud_off_outlined,
              size: 36,
              color: AppColors.slate400,
            ),
            const SizedBox(height: 10),
            Text(
              msg,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.slate700,
              ),
            ),
            if (widget.isOnline && _downloadFailed) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _resolveImage,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('إعادة المحاولة'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDecodeError() {
    return Container(
      color: AppColors.slate100,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.image_not_supported_outlined,
            size: 36,
            color: AppColors.slate400,
          ),
          const SizedBox(height: 8),
          Text(
            _isAvif
                ? 'صورة السند محفوظة محلياً بصيغة AVIF غير المدعومة للعرض المباشر على هذا الجهاز.'
                : 'تعذر عرض ملف الصورة المحفوظ محلياً.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.slate600,
            ),
          ),
        ],
      ),
    );
  }
}

class OfflineBondImageLightbox extends StatelessWidget {
  final File file;
  final String bondSerial;
  final bool isAvif;

  const OfflineBondImageLightbox({
    super.key,
    required this.file,
    required this.bondSerial,
    this.isAvif = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: AppColors.slate950,
        foregroundColor: Colors.white,
        title: Text('صورة السند № $bondSerial'),
      ),
      body: PhotoView(
        imageProvider: FileImage(file),
        minScale: PhotoViewComputedScale.contained,
        maxScale: PhotoViewComputedScale.covered * 4,
        backgroundDecoration: const BoxDecoration(color: Colors.black),
        errorBuilder: (context, error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.image_not_supported_outlined,
                  color: Colors.white54,
                  size: 48,
                ),
                const SizedBox(height: 12),
                Text(
                  isAvif
                      ? 'صيغة AVIF غير مدعومة للعرض على هذا الجهاز.'
                      : 'تعذر فتح ملف الصورة.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
