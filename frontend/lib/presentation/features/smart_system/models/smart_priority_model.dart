import 'package:flutter/material.dart';

enum SmartPriorityLevel {
  high,
  medium,
  low,
}

class FuzzifiedParameter {
  final String label;
  final String valueText;
  final double degree;
  final String degreeLabel;
  final Color accentColor;
  final Map<String, double> membershipValues;

  const FuzzifiedParameter({
    required this.label,
    required this.valueText,
    required this.degree,
    required this.degreeLabel,
    required this.accentColor,
    required this.membershipValues,
  });
}

class SmartPriorityModel {
  final String id;
  final int rank;
  final String rankLabel;
  final String title;
  final String categoryTag;
  final double score;
  final SmartPriorityLevel level;
  final String timeLeftText;
  final String courseWeightText;
  final FuzzifiedParameter deadlineParam;
  final FuzzifiedParameter courseWeightParam;
  final String aggregationAreaText;
  final String reasonExplanation;
  final String source;
  final List<Map<String, dynamic>> firedRules;

  const SmartPriorityModel({
    required this.id,
    required this.rank,
    required this.rankLabel,
    required this.title,
    required this.categoryTag,
    required this.score,
    required this.level,
    required this.timeLeftText,
    required this.courseWeightText,
    required this.deadlineParam,
    required this.courseWeightParam,
    required this.aggregationAreaText,
    required this.reasonExplanation,
    this.source = 'personal',
    this.firedRules = const [],
  });

  factory SmartPriorityModel.fromApiJson(Map<String, dynamic> json) {
    final rawLevel = (json['level'] ?? 'MEDIUM').toString().trim().toUpperCase();
    final level = rawLevel == 'HIGH'
        ? SmartPriorityLevel.high
        : (rawLevel == 'LOW'
            ? SmartPriorityLevel.low
            : SmartPriorityLevel.medium);

    final accent = switch (level) {
      SmartPriorityLevel.high => const Color(0xFFFF5E4D),
      SmartPriorityLevel.medium => const Color(0xFFF5A623),
      SmartPriorityLevel.low => const Color(0xFF10B981),
    };

    FuzzifiedParameter parseParam(
      dynamic raw,
      String fallbackLabel,
      String fallbackValue,
    ) {
      if (raw is Map) {
        final m = Map<String, dynamic>.from(raw);
        final rawMap = m['membershipValues'];
        final memberships = <String, double>{};
        if (rawMap is Map) {
          for (final entry in rawMap.entries) {
            final v = (entry.value as num?)?.toDouble() ??
                double.tryParse(entry.value.toString()) ??
                0.0;
            memberships[entry.key.toString()] = v;
          }
        }
        return FuzzifiedParameter(
          label: (m['label'] ?? fallbackLabel).toString(),
          valueText: (m['valueText'] ?? fallbackValue).toString(),
          degree: (m['degree'] as num?)?.toDouble() ?? 0.0,
          degreeLabel: (m['degreeLabel'] ?? 'μ = 0.00').toString(),
          accentColor: accent,
          membershipValues: memberships,
        );
      }
      return FuzzifiedParameter(
        label: fallbackLabel,
        valueText: fallbackValue,
        degree: 0.0,
        degreeLabel: 'μ = 0.00',
        accentColor: accent,
        membershipValues: const {},
      );
    }

    final rank = (json['rank'] as num?)?.toInt() ?? 1;
    final score = (json['score'] as num?)?.toDouble() ?? 50.0;
    final timeLeftText = (json['timeLeftText'] ?? '').toString();
    final courseWeightText = (json['courseWeightText'] ?? '').toString();
    final rawFired = json['firedRules'];
    final firedRules = <Map<String, dynamic>>[];
    if (rawFired is List) {
      for (final item in rawFired) {
        if (item is Map) {
          firedRules.add(Map<String, dynamic>.from(item));
        }
      }
    }

    return SmartPriorityModel(
      id: (json['id'] ?? json['idTask'] ?? '').toString(),
      rank: rank,
      rankLabel: '#$rank',
      title: (json['title'] ?? 'Untitled Task').toString(),
      categoryTag: (json['categoryTag'] ?? 'Personal Task').toString(),
      score: score,
      level: level,
      timeLeftText: timeLeftText,
      courseWeightText: courseWeightText,
      deadlineParam: parseParam(
        json['deadlineParam'],
        'Time Left (Deadline): $timeLeftText',
        timeLeftText,
      ),
      courseWeightParam: parseParam(
        json['courseWeightParam'],
        'Course Grade Weight: $courseWeightText',
        courseWeightText,
      ),
      aggregationAreaText:
          (json['aggregationAreaText'] ?? 'Moderate Priority (0.50)')
              .toString(),
      reasonExplanation: (json['reasonExplanation'] ?? '').toString(),
      source: (json['source'] ?? 'personal').toString(),
      firedRules: firedRules,
    );
  }

  Color get levelColor {
    switch (level) {
      case SmartPriorityLevel.high:
        return const Color(0xFFFF5E4D);
      case SmartPriorityLevel.medium:
        return const Color(0xFFFBBF24);
      case SmartPriorityLevel.low:
        return const Color(0xFF6EE7B7);
    }
  }

  Color get levelTextColor {
    switch (level) {
      case SmartPriorityLevel.high:
        return Colors.white;
      case SmartPriorityLevel.medium:
        return const Color(0xFF1F2937);
      case SmartPriorityLevel.low:
        return const Color(0xFF064E3B);
    }
  }

  String get levelLabel {
    switch (level) {
      case SmartPriorityLevel.high:
        return 'HIGH';
      case SmartPriorityLevel.medium:
        return 'MEDIUM';
      case SmartPriorityLevel.low:
        return 'LOW';
    }
  }
}

