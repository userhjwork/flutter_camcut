import 'package:flutter/material.dart';
import 'package:flutter_camcut/user/vertical_fourcut_screen.dart';
import 'package:flutter_camcut/user/grid_fourcut_screen.dart';
import 'package:camera/camera.dart';

import '../material/custom_appbar.dart';

class FrameSelectScreen extends StatelessWidget {
  final List<CameraDescription> cameras;
  const FrameSelectScreen({super.key, required this.cameras});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      appBar: CustomAppBar(
        title: "프레임 선택",
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 세로 네컷 프레임 선택
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => VerticalFourcutScreen( // ✅ 이름 수정
                      cameras: cameras,
                      framePath: 'assets/img/frames/frame3.png',
                    ),
                  ),
                );
              },
              child: Container(
                margin: EdgeInsets.all(screenWidth * 0.05),
                height: screenHeight * 0.3,
                child: Image.asset(
                  'assets/img/frames/frame3.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),

            // 2x2 격자 프레임 선택
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => GridFourcutScreen( // ✅ 이름 수정
                      cameras: cameras,
                      framePath: 'assets/img/frames/frame4.png',
                    ),
                  ),
                );
              },
              child: Container(
                margin: EdgeInsets.all(screenWidth * 0.05),
                height: screenHeight * 0.3,
                child: Image.asset(
                  'assets/img/frames/frame4.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
