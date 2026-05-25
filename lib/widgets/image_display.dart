import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import '../models/scan_page.dart';
import '../models/view_mode.dart';
import '../models/crop_corners.dart';
import '../services/image_processor.dart';
import '../theme/app_colors.dart';
import 'compare_clipper.dart';

class ImageDisplay extends StatelessWidget {
  final ScanPage page;
  final ViewMode viewMode;
  final bool cropMode;
  final CropCorners? cropCorners;
  final bool processing;
  final double comparePosition;
  final ValueChanged<double> onCompareUpdate;
  final String? draggingCorner;

  const ImageDisplay({
    super.key,
    required this.page,
    required this.viewMode,
    required this.cropMode,
    this.cropCorners,
    required this.processing,
    required this.comparePosition,
    required this.onCompareUpdate,
    this.draggingCorner,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 180),
          decoration: BoxDecoration(
            color: const Color(0xFF141A24),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              children: [
                if (viewMode == ViewMode.compare)
                  _buildCompareView(constraints)
                else if (cropMode)
                  _buildCropView(constraints)
                else
                  _buildNormalView(),
                if (processing)
                  Container(
                    color: Colors.black54,
                    child: const Center(
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: CircularProgressIndicator(strokeWidth: 3),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNormalView() {
    Uint8List? bytes;
    if (viewMode == ViewMode.scanned) {
      bytes = page.processedBytes ?? page.originalBytes;
    } else {
      bytes = ImageProcessor.processOriginal(page.originalImage!, 0);
    }
    if (bytes == null || bytes.isEmpty) {
      return const Center(
        child: Text('No preview', style: TextStyle(color: Colors.grey)),
      );
    }
    return Center(child: Image.memory(bytes, fit: BoxFit.contain));
  }

  Widget _buildCompareView(BoxConstraints constraints) {
    final processed = page.processedBytes ?? page.originalBytes;
    final original = ImageProcessor.processOriginal(page.originalImage!, 0);
    if (processed == null || processed.isEmpty ||
        original == null || original.isEmpty) {
      return const Center(child: Text('No preview'));
    }

    return GestureDetector(
      onPanUpdate: (details) {
        onCompareUpdate(
          (comparePosition + details.delta.dx / constraints.maxWidth)
              .clamp(0.05, 0.95),
        );
      },
      child: Stack(
        children: [
          SizedBox(
            width: constraints.maxWidth,
            child: Image.memory(processed, fit: BoxFit.contain),
          ),
          ClipRect(
            clipper: CompareClipper(comparePosition, true),
            child: SizedBox(
              width: constraints.maxWidth,
              child: Image.memory(original, fit: BoxFit.contain),
            ),
          ),
          Positioned(
            left: constraints.maxWidth * comparePosition - 1.5,
            top: 0,
            bottom: 0,
            child: Container(
              width: 3,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.5),
                    blurRadius: 18,
                  ),
                ],
              ),
              child: Center(
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Text(
                      '\u27F7',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1A1D28),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCropView(BoxConstraints constraints) {
    final bytes = page.processedBytes ?? page.originalBytes;
    if (bytes.isEmpty) return const SizedBox();
    return Stack(
      children: [
        Center(child: Image.memory(bytes, fit: BoxFit.contain)),
        if (cropCorners != null) ..._buildCropHandles(constraints),
      ],
    );
  }

  List<Widget> _buildCropHandles(BoxConstraints constraints) {
    final cc = cropCorners!;
    final w = constraints.maxWidth;
    final h = constraints.maxHeight;
    return [
      _handle(w * cc.tlX - 11, h * cc.tlY - 11, 'tl'),
      _handle(w * cc.trX - 11, h * cc.trY - 11, 'tr'),
      _handle(w * cc.blX - 11, h * cc.blY - 11, 'bl'),
      _handle(w * cc.brX - 11, h * cc.brY - 11, 'br'),
    ];
  }

  Widget _handle(double left, double top, String corner) {
    return Positioned(
      left: left,
      top: top,
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: const Color(0xFFFF4D6A),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF4D6A).withOpacity(0.5),
              blurRadius: 14,
            ),
          ],
        ),
      ),
    );
  }
}
