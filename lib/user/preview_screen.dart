import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_camcut/material/custom_appbar.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'start_screen.dart';
import 'package:camera/camera.dart';

class PreviewScreen extends StatelessWidget {
  final List<CameraDescription> cameras;
  final Uint8List mergedImage;
  final String downloadUrl;

  const PreviewScreen({
    super.key,
    required this.cameras,
    required this.mergedImage,
    required this.downloadUrl,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      appBar: CustomAppBar(
        title: "네컷 다운받기",
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(screenWidth * 0.05),
            child: Center(
              child: Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: screenWidth * 0.05,
                  runSpacing:  screenHeight * 0.04,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(height: screenHeight * 0.02),

                        FittedBox(
                          fit: BoxFit.contain,
                          child: Image.memory(
                            mergedImage,
                            fit: BoxFit.contain,
                          ),
                        ),
                        // AspectRatio(
                        //   aspectRatio: 10 / 10, // 네컷 비율 예시
                        //   child: Image.memory(mergedImage, fit: BoxFit.contain),
                        // ),
                      ],
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [

                        const Text("QR 코드로 공유하기"),

                        if (downloadUrl.isNotEmpty)
                          QrImageView(
                            data: downloadUrl,
                            version: QrVersions.auto,
                            size: screenWidth * 0.6,
                          )
                        else
                          const Text("업로드 실패: QR 생성 불가"),
                      ],
                    ),
                    SizedBox(
                      width: screenWidth * 0.6,
                      height: screenHeight * 0.08,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(
                              builder: (_) => StartScreen(cameras: cameras),
                            ),
                                (route) => false,
                          );

                        },
                        child: const Text("처음으로 돌아가기"),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
