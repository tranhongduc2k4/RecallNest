import 'package:flutter/material.dart';

void main() => runApp(const RecallNest());

class RecallNest extends StatelessWidget {
  const RecallNest({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'RecallNest',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xff15845b)),
    home: Scaffold(
      appBar: AppBar(title: const Text('RecallNest')),
      body: const Center(child: Icon(Icons.restaurant_menu, size: 48)),
    ),
  );
}
