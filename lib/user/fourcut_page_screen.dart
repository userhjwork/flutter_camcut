import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;
import 'package:flutter/services.dart' show rootBundle;
import 'package:dio/dio.dart';
import 'package:qr_flutter/qr_flutter.dart';

class FourCutPage extends StatefulWidget {
  final List<CameraDescription> cameras;

  const FourCutPage({super.key, required this.cameras});

  @override
  State<FourCutPage> createState() => _FourCutPageState();
}

class _FourCutPageState extends State<FourCutPage> {
  CameraController? controller;
  List<Uint8List> captured = [];
  String? downloadUrl;
  String selectedFrame = 'assets/frames/frame1.png';

  @override
  void initState() {
    super.initState();
    initCamera();
  }

  Future<void> initCamera() async {
    controller = CameraController(widget.cameras[0], ResolutionPreset.medium);
    await controller!.initialize();
    setState(() {});
  }

  Future<void> takePicture() async {
    if (controller == null || !controller!.value.isInitialized) return;
    final picture = await controller!.takePicture();
    final bytes = await picture.readAsBytes();
    captured.add(bytes);

    if (captured.length == 4) {
      final merged = await mergeFourCut(captured, selectedFrame);
      final url = await uploadToCafe24(merged);
      setState(() {
        downloadUrl = url;
      });
      captured.clear();
    }
  }

  Future<Uint8List> mergeFourCut(List<Uint8List> photos, String framePath) async {
    final images = photos.map((b) => img.decodeImage(b)!).toList();

    final frameBytes = await rootBundle.load(framePath);
    final frameImage = img.decodeImage(frameBytes.buffer.asUint8List());

    if (frameImage == null) {
      throw Exception("프레임 이미지를 불러올 수 없습니다.");
    }

    final frameWidth = frameImage.width;
    final frameHeight = frameImage.height;
    final out = img.Image(width: frameWidth, height: frameHeight);
    final partHeight = frameHeight ~/ 4;

    for (int i = 0; i < 4; i++) {
      final resized = img.copyResize(
        images[i],
        width: frameWidth,
        height: partHeight,
      );
      img.compositeImage(out, resized, dstX: 0, dstY: i * partHeight);
    }

    img.compositeImage(out, frameImage, dstX: 0, dstY: 0);

    return Uint8List.fromList(img.encodeJpg(out, quality: 80));
  }

  Future<String?> uploadToCafe24(Uint8List fileData) async {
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
        "https://YOUR_DOMAIN/upload.php", // 실제 업로드 스크립트 URL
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
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    if (controller == null || !controller!.value.isInitialized) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text("네컷사진 촬영")),
      body: Column(
        children: [
          SizedBox(
            width: screenWidth,
            height: screenHeight * 0.5,
            child: CameraPreview(controller!),
          ),
          SizedBox(
            height: screenHeight * 0.2,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var frame in [
                    'assets/img/frames/frame1.png',
                    'assets/img/frames/frame2.png'
                  ])
                    GestureDetector(
                      onTap: () => setState(() => selectedFrame = frame),
                      child: Container(
                        margin: EdgeInsets.all(screenWidth * 0.02),
                        padding: EdgeInsets.all(screenWidth * 0.01),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: selectedFrame == frame ? Colors.blue : Colors.grey,
                            width: 2,
                          ),
                        ),
                        child: Image.asset(
                          frame,
                          width: screenWidth * 0.2,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: screenWidth * 0.6,
            child: ElevatedButton(
              onPressed: takePicture,
              child: const Text("사진 찍기"),
            ),
          ),
          if (downloadUrl != null) ...[
            SizedBox(height: screenHeight * 0.02),
            const Text("QR코드로 사진을 저장하세요"),
            SizedBox(
              height: screenHeight * 0.2,
              child: QrImageView(
                data: downloadUrl!,
                version: QrVersions.auto,
                size: screenWidth * 0.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
