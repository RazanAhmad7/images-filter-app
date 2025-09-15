import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as image_lib;
import 'package:photofilters/photofilters.dart';
import 'package:easy_localization/easy_localization.dart';

import '../services/image_utils.dart';
import '../services/filter_preloader.dart';

class FilterSelectorScreen extends StatefulWidget {
  const FilterSelectorScreen(
      {super.key, required this.originalImageBytes, required this.filename});

  final Uint8List originalImageBytes;
  final String filename;

  @override
  State<FilterSelectorScreen> createState() => _FilterSelectorScreenState();
}

class _FilterSelectorScreenState extends State<FilterSelectorScreen> {
  Uint8List? _thumbnailBytes;
  late final List<Filter> _filters;
  late final List<Uint8List?> _thumbs;
  static const int _initialCount = 6;
  bool _isGenerating = false;
  int? _selectedIndex;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _filters = presetFiltersList;
    _thumbs = List<Uint8List?>.filled(_filters.length, null);
    _prepare();
  }

  Future<void> _prepare() async {
    if (!FilterPreloader.instance.isReady) {
      // Best effort warm-up
      // ignore: discarded_futures
      FilterPreloader.instance.warmUp();
    }
    final Uint8List thumb = await ImageUtils.generateThumbnailBytes(
        widget.originalImageBytes,
        maxSide: 200);
    if (!mounted) return;
    setState(() {
      _thumbnailBytes = thumb;
    });
    _kickoffThumbs();
  }

  void _kickoffThumbs() {
    if (_thumbnailBytes == null || _isGenerating) return;
    _isGenerating = true;
    // Generate first N eagerly
    for (int i = 0; i < _filters.length; i++) {
      if (i < _initialCount) {
        _generateOne(i);
      } else {
        // Lazy background with small stagger
        Future.delayed(Duration(milliseconds: 60 * (i - _initialCount)),
            () => _generateOne(i));
      }
    }
  }

  Future<void> _generateOne(int index) async {
    final thumb = _thumbnailBytes!;
    final filter = _filters[index];
    final Uint8List bytes = await ImageUtils.applyFilterToBytes(thumb, filter);
    if (!mounted) return;
    setState(() {
      _thumbs[index] = bytes;
    });
  }

  Widget _buildMainPreview() {
    if (_thumbnailBytes == null) {
      return const CircularProgressIndicator();
    }
    // If no selection yet, show plain thumbnail; else show selected filtered thumbnail if ready
    if (_selectedIndex == null) {
      return Image.memory(_thumbnailBytes!, fit: BoxFit.contain);
    }
    final selectedBytes = _thumbs[_selectedIndex!];
    if (selectedBytes == null) {
      return Stack(
        alignment: Alignment.center,
        children: [
          Image.memory(_thumbnailBytes!, fit: BoxFit.contain),
          const Positioned(
            child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 3)),
          ),
        ],
      );
    }
    return Image.memory(selectedBytes, fit: BoxFit.contain);
  }

  Future<void> _applyOnOriginal(Filter filter) async {
    // Heavy apply only once when user confirms selection
    final Uint8List outBytes = await compute<_FullParams, Uint8List>(
        _fullIsolate, _FullParams(widget.originalImageBytes, filter.name));

    if (!mounted) return;
    // Write to a temp file to keep compatibility with existing flows
    final Directory tmp = Directory.systemTemp.createTempSync('flt_');
    final String path = '${tmp.path}/${widget.filename}';
    final File file = File(path);
    await file.writeAsBytes(outBytes);
    if (!mounted) return;
    Navigator.of(context).pop({'image_filtered': file});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('filters.title'.tr()),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: _isSaving
                ? const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    icon: const Icon(Icons.check_rounded),
                    tooltip: 'common.save'.tr(),
                    onPressed: _selectedIndex == null
                        ? null
                        : () async {
                            setState(() => _isSaving = true);
                            try {
                              await _applyOnOriginal(_filters[_selectedIndex!]);
                            } finally {
                              if (mounted) setState(() => _isSaving = false);
                            }
                          },
                  ),
          )
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: _buildMainPreview(),
            ),
          ),
          SizedBox(
            height: 120,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemBuilder: (context, index) {
                final f = _filters[index];
                final bytes = _thumbs[index];
                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedIndex = index);
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceVariant,
                            border: _selectedIndex == index
                                ? Border.all(
                                    color: theme.colorScheme.primary, width: 2)
                                : null,
                          ),
                          child: bytes == null
                              ? const Center(
                                  child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2)))
                              : Image.memory(bytes,
                                  width: 84, height: 84, fit: BoxFit.cover),
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: 90,
                        child: Text(
                          f.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                    ],
                  ),
                );
              },
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemCount: _filters.length,
            ),
          ),
        ],
      ),
    );
  }
}

class _FullParams {
  const _FullParams(this.bytes, this.filterName);
  final Uint8List bytes;
  final String filterName;
}

Uint8List _fullIsolate(_FullParams params) {
  final image_lib.Image? decoded = image_lib.decodeImage(params.bytes);
  if (decoded == null) return Uint8List(0);

  Filter? filter;
  try {
    filter = presetFiltersList.firstWhere((f) => f.name == params.filterName);
  } catch (_) {
    filter = presetFiltersList.isNotEmpty ? presetFiltersList.first : null;
  }

  final int width = decoded.width;
  final int height = decoded.height;
  final Uint8List pixels = decoded.getBytes(format: image_lib.Format.rgba);
  if (filter != null) {
    filter.apply(pixels, width, height);
  }
  final image_lib.Image out = image_lib.Image.fromBytes(
    width,
    height,
    pixels,
    format: image_lib.Format.rgba,
  );
  return Uint8List.fromList(image_lib.encodeJpg(out, quality: 95));
}
