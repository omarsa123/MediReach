import 'package:flutter/material.dart';

/// A network avatar that never exposes a broken-image exception to the UI.
/// Empty, placeholder, invalid, and unreachable image URLs fall back to a person icon.
class PatientNetworkAvatar extends StatelessWidget {
  const PatientNetworkAvatar({
    super.key,
    required this.imageUrl,
    required this.radius,
    this.iconSize,
    this.backgroundColor,
    this.iconColor,
  });

  final String? imageUrl;
  final double radius;
  final double? iconSize;
  final Color? backgroundColor;
  final Color? iconColor;

  String? get _validImageUrl {
    final value = imageUrl?.trim();
    if (value == null || value.isEmpty) return null;
    final uri = Uri.tryParse(value);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return null;
    if (uri.host == 'example.com' || uri.host.endsWith('.example.com')) return null;
    return value;
  }

  @override
  Widget build(BuildContext context) {
    final url = _validImageUrl;
    final fallback = ColoredBox(
      color: backgroundColor ?? Colors.transparent,
      child: Center(
        child: Icon(
          Icons.person,
          size: iconSize ?? radius,
          color: iconColor ?? Colors.grey,
        ),
      ),
    );

    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor ?? Colors.transparent,
      child: ClipOval(
        child: SizedBox(
          width: radius * 2,
          height: radius * 2,
          child: url == null
              ? fallback
              : Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => fallback,
                  loadingBuilder: (context, child, progress) => progress == null
                      ? child
                      : fallback,
                ),
        ),
      ),
    );
  }
}
