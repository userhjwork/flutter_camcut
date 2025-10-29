import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:dio/dio.dart';
import 'preview_screen.dart';

class PhotoCaptureScreen extends StatefulWidget {
  final List<CameraDescription> cameras;
  final String framePath;
  final double aspectRatio; // ✅ 선택된 프레임 비율 (예: 1001/744, 1076/1582)

  const PhotoCaptureScreen({
    super.key,
    required this.cameras,
    required this.framePath,
    required this.aspectRatio,
  });

  @override
  State<PhotoCaptureScreen> createState() => _PhotoCaptureScreenState();
}

class _PhotoCaptureScreenState extends State<PhotoCaptureScreen> {
  CameraController? controller;
  List<Uint8List> captured = [];

  @override
  void initState() {
    super.initState();
    initCamera();
  }

  Future<void> initCamera() async {
    controller = CameraController(widget.cameras[0], ResolutionPreset.max);
    await controller!.initialize();
    if (mounted) setState(() {});
  }

  Future<void> takePicture() async {
    if (controller == null || !controller!.value.isInitialized) return;

    final picture = await controller!.takePicture();
    final bytes = await picture.readAsBytes();
    captured.add(bytes);

    if (captured.length == 4) {
      final merged = await mergeWithFrame(captured, widget.framePath);
      final url = await uploadToServer(merged) ?? "";

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => PreviewScreen(
            mergedImage: merged,
            downloadUrl: url,
          ),
        ),
      );
    } else {
      setState(() {});
    }
  }

  // ✅ 프레임 합성 (지금은 단순히 4컷 나눠서 붙임)
  Future<Uint8List> mergeWithFrame(List<Uint8List> photos, String framePath) async {
    final images = photos.map((b) => img.decodeImage(b)!).toList();
    final frameBytes = await rootBundle.load(framePath);
    final frameImage = img.decodeImage(frameBytes.buffer.asUint8List());
    if (frameImage == null) throw Exception("프레임 로드 실패");

    final out = img.Image(width: frameImage.width, height: frameImage.height);
    final partHeight = frameImage.height ~/ 4;

    for (int i = 0; i < 4; i++) {
      final resized = img.copyResize(
        images[i],
        width: frameImage.width,
        height: partHeight,
      );
      img.compositeImage(out, resized, dstX: 0, dstY: i * partHeight);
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
          contentType: DioMediaType("image", "jpeg"),
        ),
      });

      final response = await dio.post(
        "https://poleji.cafe24.com/home/fourcut/html/uploads.php",
        data: formData,
        options: Options(headers: {"Content-Type": "multipart/form-data"}),
      );

      if (response.statusCode == 200 && response.data["url"] != null) {
        return response.data["url"];
      }
    } catch (e) {
      print("Upload failed: $e");
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (controller == null || !controller!.value.isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text("사진 촬영")),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ✅ 카메라 풀화면 (센서 비율)
          CameraPreview(controller!),

          // ✅ 반투명 마스크 + 중앙 가이드 박스
          LayoutBuilder(
            builder: (context, constraints) {
              final screenW = constraints.maxWidth;
              final screenH = constraints.maxHeight;

              // 비율에 맞춰 가이드 박스 크기 계산
              double boxW = screenW * 0.9;
              double boxH = boxW / widget.aspectRatio;

              if (boxH > screenH * 0.9) {
                boxH = screenH * 0.9;
                boxW = boxH * widget.aspectRatio;
              }

              final guideRect = Rect.fromCenter(
                center: Offset(screenW / 2, screenH / 2),
                width: boxW,
                height: boxH,
              );

              return Stack(
                children: [
                  // 반투명 전체 덮기
                  Container(color: Colors.black54),

                  // 중앙 가이드 영역만 투명하게 뚫기
                  ClipPath(
                    clipper: _GuideClipper(guideRect),
                    child: Container(color: Colors.transparent),
                  ),

                  // 가이드 테두리
                  Positioned.fromRect(
                    rect: guideRect,
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: takePicture,
        child: const Icon(Icons.camera_alt),
      ),
    );
  }
}

// ✅ 마스크용 클리퍼
class _GuideClipper extends CustomClipper<Path> {
  final Rect guideRect;
  _GuideClipper(this.guideRect);

  @override
  Path getClip(Size size) {
    return Path.combine(
      PathOperation.difference,
      Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height)), // 전체 화면
      Path()..addRect(guideRect), // 중앙 가이드 박스
    );
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => true;
}
