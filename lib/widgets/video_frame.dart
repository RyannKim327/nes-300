import 'package:flutter/material.dart';

/// Native NES PPU resolution. Both the game list and the emulator use it as
/// the logical screen size so text and pixels stay predictable in portrait.
const double kVideoWidth = 1080;
const double kVideoHeight = 809;
const double kVideoAspect = kVideoWidth / kVideoHeight;

/// Geometry for the shared 1080x809 base screen.
///
/// The game list, its background image and the emulator video all use this
/// exact logical size. The base is scaled uniformly (contain) so the whole
/// image is always visible and nothing is cropped or stretched, in portrait
/// or landscape. The leftover space becomes the padded shell around it.
class VideoFrame {
  const VideoFrame({
    required this.canvas,
    required this.video,
    required this.bezel,
    required this.portrait,
  });

  final Rect canvas;
  final Rect video;
  final Rect bezel;
  final bool portrait;
}

VideoFrame videoFrameFor(Size size) {
  final canvas = Offset.zero & size;
  final portrait = size.width < size.height;
  final sidePad = (size.width * (portrait ? 0.05 : 0.03))
      .clamp(12.0, 28.0)
      .toDouble();
  final topPad = (size.height * (portrait ? 0.12 : 0.05))
      .clamp(portrait ? 32.0 : 12.0, portrait ? 96.0 : 36.0)
      .toDouble();
  final bottomPad = portrait ? 16.0 : topPad;
  final maxWidth = size.width - sidePad * 2;
  final maxHeight = size.height - topPad - bottomPad;

  var width = maxWidth;
  var height = width / kVideoAspect;
  if (height > maxHeight) {
    height = maxHeight;
    width = height * kVideoAspect;
  }

  final left = (size.width - width) / 2;
  final top = portrait ? topPad : (size.height - height) / 2;
  final video = Rect.fromLTWH(left, top, width, height);
  final bezelPad = 0;
  return VideoFrame(
    canvas: canvas,
    video: video,
    bezel: Rect.fromLTWH(
      video.left - bezelPad,
      video.top - bezelPad,
      video.width + bezelPad * 2,
      video.height + bezelPad * 2,
    ),
    portrait: true,
  );
}

/// Padded shell drawn behind the 256x240 base screen.
class VideoBezel extends StatelessWidget {
  const VideoBezel({super.key, required this.frame});

  final VideoFrame frame;

  @override
  Widget build(BuildContext context) {
    return Positioned.fromRect(
      rect: frame.bezel,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: Colors.white24, width: 2),
          boxShadow: const [
            BoxShadow(color: Colors.black54, blurRadius: 5, spreadRadius: 2),
          ],
        ),
      ),
    );
  }
}
