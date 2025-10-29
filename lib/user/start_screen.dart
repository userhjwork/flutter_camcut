import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import '../material/custom_appbar.dart';
import 'frame_select_screen.dart';

class StartScreen extends StatelessWidget {
  final List<CameraDescription> cameras;

  const StartScreen({super.key, required this.cameras});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      appBar: CustomAppBar(
        title: "새가족잔치네컷",
      ),
      body: Center(
        child: SizedBox(
          width: screenWidth * 0.6,
          child: ElevatedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => FrameSelectScreen(cameras: cameras),
                ),
              );
            },
            child: const Text("시작하기"),
          ),
        ),
      ),
    );
  }
}
