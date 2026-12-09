import 'package:flutter/material.dart';

class MeeaadLogo extends StatelessWidget {
  final double width;
  final double? height;

  const MeeaadLogo({
    super.key,
    this.width = 220,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/meeaad_logo.png',
      width: width,
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: 'شعار ميعاد',
    );
  }
}