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
  List<Uint8List> captured = [];

  // 슬롯 비율 (540:440)
  // final double slotAspect = 1001 / 744;
  // final double slotAspect = slots[0]["w"]! / slots[0]["h"]!; // 1001/744
  double get slotAspect => slots[0]["w"]! / slots[0]["h"]!; // 1001/744

  // frame1 (683×2048) → 슬롯 좌표
  final List<Map<String, int>> slots = [
    {"x": 126, "y": 93, "w": 1001, "h": 744},
    {"x": 126, "y": 933, "w": 1001, "h": 744},
    {"x": 126, "y": 1772, "w": 1001, "h": 744},
    {"x": 126, "y": 2612, "w": 1001, "h": 744},
  ];

  @override
  void initState() {
    super.initState();
    initCamera();
  }

  Future<void> initCamera() async {
    controller = CameraController(widget.cameras[0], ResolutionPreset.max);
    await controller!.initialize();
    setState(() {});
  }

  Future<void> takePicture() async {
    if (controller == null || !controller!.value.isInitialized) return;

    final picture = await controller!.takePicture();
    final bytes = await picture.readAsBytes();

    // 슬롯 비율로 중앙 Crop
    final cropped = cropToSlotAspect(bytes, slotAspect);
    captured.add(cropped);

    if (captured.length == 4) {
      final merged = await mergeWithFrame(captured, widget.framePath, slots);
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

      final resized = img.copyResize(
        photo,
        width: slot["w"]!,
        height: slot["h"]!,
      );

      img.compositeImage(out, resized,
          dstX: slot["x"]!, dstY: slot["y"]!);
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
      appBar: AppBar(title: const Text("세로 네컷 촬영")),
      body: Stack(
        fit: StackFit.expand,
        children: [
          CameraPreview(controller!), // 풀스크린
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

              return Stack(
                children: [
                  // 반투명 마스크
                  Container(color: Colors.black.withOpacity(0.5)),
                  // 투명 뚫린 영역
                  Positioned(
                    left: left,
                    top: top,
                    width: boxW,
                    height: boxH,
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white, width: 2),
                        color: Colors.transparent,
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
