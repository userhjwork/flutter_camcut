import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:dio/dio.dart';
import 'preview_screen.dart';

class VerticalFourcutScreen extends StatefulWidget {
  final List<CameraDescription> cameras;
  final String framePath;

  const VerticalFourcutScreen({
    super.key,
    required this.cameras,
    required this.framePath,
  });

  @override
  State<VerticalFourcutScreen> createState() => _VerticalFourcutScreenState();
}

class _VerticalFourcutScreenState extends State<VerticalFourcutScreen> {
  CameraController? controller;
  final List<Uint8List> captured = [];

  int _cameraIndex = 0;
  bool _busy = false;

  double get slotAspect => slots[0]["w"]! / slots[0]["h"]!;

  final List<Map<String, int>> slots = [
    {"x": 126, "y": 93, "w": 1001, "h": 744},
    {"x": 126, "y": 933, "w": 1001, "h": 744},
    {"x": 126, "y": 1772, "w": 1001, "h": 744},
    {"x": 126, "y": 2612, "w": 1001, "h": 744},
  ];

  @override
  void initState() {
    super.initState();
    _initCamera(0);
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  Future<void> _initCamera(int index) async {
    try {
      await controller?.dispose();

      final newController = CameraController(
        widget.cameras[index],
        ResolutionPreset.max,
        enableAudio: false,
      );
      await newController.initialize();

      final old = controller;
      controller = newController;
      _cameraIndex = index;
      await old?.dispose();

      if (mounted) setState(() {});
    } catch (e) {
      if (!mounted) return;
      if (e is CameraException) {
        debugPrint("CameraException: ${e.code} ${e.description}");
      } else {
        debugPrint("Camera error: $e");
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('카메라 초기화 실패: $e')),
      );
    }
  }

  void _toggleCamera() {
    if (widget.cameras.length < 2) return;
    final current = widget.cameras[_cameraIndex].lensDirection;
    int nextIndex = _cameraIndex;
    for (int i = 1; i <= widget.cameras.length; i++) {
      final idx = (_cameraIndex + i) % widget.cameras.length;
      if (widget.cameras[idx].lensDirection != current) {
        nextIndex = idx;
        break;
      }
    }
    _initCamera(nextIndex);
  }

  Future<void> takePicture() async {
    if (_busy || controller == null || !controller!.value.isInitialized) return;
    setState(() => _busy = true);

    try {
      final picture = await controller!.takePicture();
      final bytes = await picture.readAsBytes();

      Uint8List processedBytes = bytes;
      if (controller!.description.lensDirection == CameraLensDirection.front) {
        final photo = img.decodeImage(bytes)!;
        final flipped = img.flipHorizontal(photo);
        processedBytes = Uint8List.fromList(img.encodeJpg(flipped));
      }

      final cropped = cropToSlotAspect(processedBytes, slotAspect);
      captured.add(cropped);

      if (captured.length == 4) {
        final merged = await mergeWithFrame(captured, widget.framePath, slots);
        final url = await uploadToServer(merged) ?? "";

        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => PreviewScreen(
              cameras: widget.cameras,
              mergedImage: merged,
              downloadUrl: url,
            ),
          ),
        );
      } else {
        if (mounted) setState(() {});
      }

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('촬영 실패: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Uint8List cropToSlotAspect(Uint8List bytes, double targetAspect) {
    final photo = img.decodeImage(bytes)!;
    int cropW, cropH;

    if (photo.width / photo.height > targetAspect) {
      cropH = photo.height;
      cropW = (cropH * targetAspect).round();
    } else {
      cropW = photo.width;
      cropH = (cropW / targetAspect).round();
    }

    final cropped = img.copyCrop(
      photo,
      x: (photo.width - cropW) ~/ 2,
      y: (photo.height - cropH) ~/ 2,
      width: cropW,
      height: cropH,
    );

    return Uint8List.fromList(img.encodeJpg(cropped));
  }

  Future<Uint8List> mergeWithFrame(
      List<Uint8List> photos, String framePath, List<Map<String, int>> slots) async {
    final images = photos.map((b) => img.decodeImage(b)!).toList();
    final frameBytes = await rootBundle.load(framePath);
    final frameImage = img.decodeImage(frameBytes.buffer.asUint8List());
    if (frameImage == null) throw Exception("프레임 로드 실패");

    final out = img.Image.from(frameImage);

    for (int i = 0; i < slots.length; i++) {
      final slot = slots[i];
      final photo = images[i];

      final resized = img.copyResize(photo, width: slot["w"]!, height: slot["h"]!);

      img.compositeImage(out, resized, dstX: slot["x"]!, dstY: slot["y"]!);
    }

    img.compositeImage(out, frameImage, dstX: 0, dstY: 0);
    return Uint8List.fromList(img.encodeJpg(out, quality: 90));
  }

  Future<String?> uploadToServer(Uint8List fileData) async {
    try {
      final dio = Dio();
      final formData = FormData.fromMap({
        "photo": MultipartFile.fromBytes(
          fileData,
          filename: "fourcut_${DateTime.now().millisecondsSinceEpoch}.jpg",
        ),
      });

      final response = await dio.post(
        "https://poleji.cafe24.com/home/fourcut/html/uploads.php",
        data: formData,
        options: Options(headers: {"Content-Type": "multipart/form-data"}),
      );

      if (response.statusCode == 200) {
        final data = response.data;

        if (data is Map && data["url"] != null) {
          return data["url"];
        } else if (data is String && data.contains("http")) {
          return data.trim();
        } else {
          debugPrint("서버 응답에 URL 없음: $data");
        }
      } else {
        debugPrint("상태 코드 이상: ${response.statusCode}");
      }
    } catch (e) {
      debugPrint("Upload failed: $e");
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (controller == null || !controller!.value.isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));

    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          "세로 네컷 촬영 (${captured.length}/4)",
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: controller!.value.previewSize!.height,
              height: controller!.value.previewSize!.width,
              child: AspectRatio(
                aspectRatio: controller!.value.aspectRatio,
                  child: CameraPreview(controller!)
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;

              double boxW, boxH;
              if (w / h > slotAspect) {
                boxH = h * 0.8;
                boxW = boxH * slotAspect;
              } else {
                boxW = w * 0.8;
                boxH = boxW / slotAspect;
              }

              final left = (w - boxW) / 2;
              final top = (h - boxH) / 2;

              return CustomPaint(
                size: Size(w, h),
                painter: HolePainter(Rect.fromLTWH(left, top, boxW, boxH)),
              );
            },
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton(
            heroTag: 'capture_vertical',
            onPressed: _busy ? null : takePicture,
            child: const Icon(Icons.camera_alt),
          ),
          const SizedBox(width: 16),
          FloatingActionButton(
            heroTag: 'switch_vertical',
            onPressed: _toggleCamera,
            child: const Icon(Icons.cameraswitch),
          ),
        ],
      ),
    );
  }
}

/// 오버레이 페인터: 가운데 네모만 투명하게 뚫음
class HolePainter extends CustomPainter {
  final Rect hole;

  HolePainter(this.hole);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black.withOpacity(0.5);

    final overlay = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final cutout = Path()..addRect(hole);

    final mask = Path.combine(PathOperation.difference, overlay, cutout);
    canvas.drawPath(mask, paint);

    // 흰색 테두리
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white
      ..strokeWidth = 2;
    canvas.drawRect(hole, border);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
