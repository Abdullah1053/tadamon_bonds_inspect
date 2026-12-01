import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';

import '../theme/app_theme.dart';

class BondImagePreview extends StatelessWidget {
  final String imageUrl;
  final String bondSerial;
  final bool isOnline;

  const BondImagePreview({
    super.key,
    required this.imageUrl,
    required this.bondSerial,
    required this.isOnline,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => BondImageLightbox(
              imageUrl: imageUrl,
              bondSerial: bondSerial,
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.slate200),
          color: AppColors.slate100,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 210,
              child: CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.cover,
                placeholder: (context, url) => const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(strokeWidth: 2.2),
                      SizedBox(height: 10),
                      Text(
                        'جاري تحميل صورة السند...',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.slate600,
                        ),
                      ),
                    ],
                  ),
                ),
                errorWidget: (context, url, error) => Container(
                  color: AppColors.slate100,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isOnline
                            ? Icons.broken_image_outlined
                            : Icons.cloud_off_outlined,
                        size: 36,
                        color: AppColors.slate400,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isOnline
                            ? 'تعذر تحميل صورة السند من الخادم'
                            : 'الصورة غير محفوظة محلياً والجهاز غير متصل بالإنترنت',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.slate600,
                        ),
                      ),
                      if (!isOnline) ...[
                        const SizedBox(height: 4),
                        const Text(
                          'اتصل بالإنترنت أو قم بتخزين صور الدفتر مسبقاً للعرض بدون إنترنت.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.slate500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.zoom_in, size: 18, color: AppColors.blue600),
                  SizedBox(width: 6),
                  Text(
                    'اضغط لتكبير صورة السند',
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
}

class BondImageLightbox extends StatelessWidget {
  final String imageUrl;
  final String bondSerial;

  const BondImageLightbox({
    super.key,
    required this.imageUrl,
    required this.bondSerial,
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
        imageProvider: CachedNetworkImageProvider(imageUrl),
        minScale: PhotoViewComputedScale.contained,
        maxScale: PhotoViewComputedScale.covered * 4,
        backgroundDecoration: const BoxDecoration(color: Colors.black),
        loadingBuilder: (context, event) => const Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
        errorBuilder: (context, error, stackTrace) => const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off_outlined, color: Colors.white54, size: 48),
                SizedBox(height: 12),
                Text(
                  'تعذر عرض الصورة. تأكد من الاتصال بالإنترنت أو من تخزين الصورة محلياً.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
