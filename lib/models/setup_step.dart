import 'package:flutter/material.dart';

enum StepStatus { pending, running, completed, skipped, error }

class SetupStep {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final List<StepField> fields;
  StepStatus status;
  String? errorMessage;
  String? resultMessage;

  SetupStep({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    this.fields = const [],
    this.status = StepStatus.pending,
    this.errorMessage,
    this.resultMessage,
  });
}

class StepField {
  final String key;
  final String label;
  final String? hint;
  final FieldType type;
  final bool required;
  String? value;
  final String? defaultValue;

  StepField({
    required this.key,
    required this.label,
    this.hint,
    this.type = FieldType.text,
    this.required = true,
    this.value,
    this.defaultValue,
  });
}

enum FieldType { text, number, path, boolean, dropdown, password }
