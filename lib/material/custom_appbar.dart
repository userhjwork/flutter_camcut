import 'package:flutter/material.dart';

class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;

  const CustomAppBar({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(
        title,
        style: const TextStyle(fontSize: 14), // 글자 크기 줄이기
      ),
      // leading 생략 → Navigator에 이전 페이지가 있으면 자동으로 뒤로가기 버튼 표시됨
      toolbarHeight: 40, // 높이 줄이기
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(40);
}
