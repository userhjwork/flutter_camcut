import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:flutter_camcut/user/start_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final cameras = await availableCameras();
  runApp(MyApp(cameras: cameras));
}

class MyApp extends StatelessWidget {
  final List<CameraDescription> cameras;

  const MyApp({super.key, required this.cameras});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '네컷사진',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: StartScreen(cameras: cameras),
    );
  }
}
