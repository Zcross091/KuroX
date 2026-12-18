import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shonenx/features/reader/providers/reader_prefs_provider.dart';
import 'package:shonenx/source_engine/models/chapter_page.dart';

/// Renders a single manga page image and optionally reports its resolved
/// intrinsic aspect ratio (`width / height`) to the layout engine.
class ReaderImage extends StatefulWidget {
  final String url;
  final Map<String, String>? headers;
  final int index;
  final ReaderScaleType scaleType;
  final Color textColor;
  final BoxFit? overrideFit;
  final double? width;
  final double? height;
  final void Function(double aspectRatio)? onAspectRatioResolved;

  const ReaderImage({
    super.key,
    required this.url,
    required this.index,
    required this.scaleType,
    required this.textColor,
    this.headers,
    this.overrideFit,
    this.width,
    this.height,
    this.onAspectRatioResolved,
  });

  static void prefetchPages(
    BuildContext context,
    List<ChapterPage> pages,
    int currentIndex,
    int preloadCount,
  ) {
    if (pages.isEmpty || preloadCount <= 0) return;
    final start = (currentIndex + 1).clamp(0, pages.length);
    final end = (currentIndex + 1 + preloadCount).clamp(0, pages.length);
    for (int i = start; i < end; i++) {
      final page = pages[i];
      final url = page.url.trim();
      if (!url.startsWith('http://') && !url.startsWith('https://')) continue;
      precacheImage(
        CachedNetworkImageProvider(
          url,
          headers: page.headers,
          maxWidth: 1800,
        ),
        context,
      );
    }
  }

  @override
  State<ReaderImage> createState() => _ReaderImageState();
}

class _ReaderImageState extends State<ReaderImage> {
  int _retryKey = 0;

  BoxFit _resolveFit() {
    if (widget.overrideFit != null) return widget.overrideFit!;
    switch (widget.scaleType) {
      case ReaderScaleType.fitWidth:
        return BoxFit.fitWidth;
      case ReaderScaleType.fitHeight:
        return BoxFit.fitHeight;
      case ReaderScaleType.original:
        return BoxFit.contain;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fit = _resolveFit();

    return CachedNetworkImage(
      key: ValueKey('${widget.url}_$_retryKey'),
      imageUrl: widget.url,
      httpHeaders: widget.headers,
      fit: fit,
      width: widget.width ?? double.infinity,
      height: widget.height,
      memCacheWidth: 1400,
      maxWidthDiskCache: 1800,
      imageBuilder: widget.onAspectRatioResolved == null
          ? null
          : (context, imageProvider) => _AspectRatioImage(
              imageProvider: imageProvider,
              width: widget.width ?? double.infinity,
              height: widget.height,
              fit: fit,
              onAspectRatioResolved: widget.onAspectRatioResolved,
              errorBuilder: (context, error, stackTrace) =>
                  _buildError(context),
            ),
      progressIndicatorBuilder: (context, url, progress) => SizedBox(
        height: widget.height ?? MediaQuery.of(context).size.height * 0.8,
        child: Center(
          child: CircularProgressIndicator(
            value: progress.progress,
            strokeWidth: 2,
          ),
        ),
      ),
      errorWidget: (context, url, error) => _buildError(context),
    );
  }

  Widget _buildError(BuildContext context) {
    return SizedBox(
      height: widget.height ?? MediaQuery.of(context).size.height,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.broken_image_rounded,
              color: widget.textColor.withValues(alpha: 0.4),
              size: 44,
            ),
            const SizedBox(height: 10),
            Text(
              'Failed to load page ${widget.index + 1}',
              style: TextStyle(
                color: widget.textColor.withValues(alpha: 0.6),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => setState(() => _retryKey++),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
              style: TextButton.styleFrom(
                foregroundColor: widget.textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AspectRatioImage extends StatefulWidget {
  final ImageProvider imageProvider;
  final double? width;
  final double? height;
  final BoxFit fit;
  final void Function(double aspectRatio)? onAspectRatioResolved;
  final ImageErrorWidgetBuilder? errorBuilder;

  const _AspectRatioImage({
    required this.imageProvider,
    this.width,
    this.height,
    required this.fit,
    this.onAspectRatioResolved,
    this.errorBuilder,
  });

  @override
  State<_AspectRatioImage> createState() => _AspectRatioImageState();
}

class _AspectRatioImageState extends State<_AspectRatioImage> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  double? _reportedRatio;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant _AspectRatioImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageProvider != widget.imageProvider) {
      _unresolve();
      _reportedRatio = null;
      _resolve();
    }
  }

  @override
  void dispose() {
    _unresolve();
    super.dispose();
  }

  void _resolve() {
    if (widget.onAspectRatioResolved == null) return;
    final stream = widget.imageProvider.resolve(ImageConfiguration.empty);
    _stream = stream;
    _listener = ImageStreamListener((info, _) {
      final w = info.image.width;
      final h = info.image.height;
      if (w > 0 && h > 0) {
        final ratio = w / h;
        if (_reportedRatio == null ||
            (ratio - _reportedRatio!).abs() / _reportedRatio! >= 0.002) {
          _reportedRatio = ratio;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              widget.onAspectRatioResolved?.call(ratio);
            }
          });
        }
      }
    }, onError: (Object error, StackTrace? stackTrace) {});
    stream.addListener(_listener!);
  }

  void _unresolve() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    _stream = null;
    _listener = null;
  }

  @override
  Widget build(BuildContext context) {
    return Image(
      image: widget.imageProvider,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      gaplessPlayback: true,
      errorBuilder: widget.errorBuilder,
    );
  }
}
