import 'package:flutter/material.dart';

class WordTagStyle {
  final String label;
  final Color color;

  const WordTagStyle(this.label, this.color);
  
  static List<String> get availableTags => _styles.keys.toList(growable: false);


  static const Map<String, WordTagStyle> _styles = {
    'yemek': WordTagStyle('Yiyecek', Color(0xFFFFA726)),
    'doga': WordTagStyle('Doğa', Color(0xFF66BB6A)),
    'yer': WordTagStyle('Yer', Color(0xFF26C6DA)),
    'esya': WordTagStyle('Eşya', Color(0xFF90A4AE)),
    'insan': WordTagStyle('İnsan', Color(0xFFFFAB91)),
    'kultur': WordTagStyle('Kültür', Color(0xFFCE93D8)),
    'teknoloji': WordTagStyle('Teknoloji', Color(0xFF64B5F6)),
    'genel': WordTagStyle('Genel', Color(0xFFFFD600)),
  };

  static WordTagStyle resolve(String tag) {
    final key = tag.trim().toLowerCase();
    return _styles[key] ?? WordTagStyle(tag.trim(), const Color(0xFFB0BEC5));
  }
}

class WordTagChip extends StatelessWidget {
  final String tag;

  const WordTagChip({super.key, required this.tag});

  @override
  Widget build(BuildContext context) {
    final style = WordTagStyle.resolve(tag);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: style.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: style.color.withValues(alpha: 0.55),
          width: 1,
        ),
      ),
      child: Text(
        style.label.toUpperCase(),
        style: TextStyle(
          fontFamily: 'Outfit',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
          color: style.color,
        ),
      ),
    );
  }
}