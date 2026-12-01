import 'package:flutter/material.dart';
import 'package:movie_memoir/models/diary_entry.dart';
import 'package:movie_memoir/theme/app_theme.dart';

/// Mood chip selector used in diary creation and diary filtering.
class MoodSelector extends StatelessWidget {
  const MoodSelector({
    super.key,
    required this.selectedMood,
    required this.onMoodSelected,
    this.allowDeselect = false,
    this.scrollable = false,
  });

  final String? selectedMood;
  final ValueChanged<String> onMoodSelected;
  final bool allowDeselect;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final chips = DiaryMood.all.map((mood) {
      final isSelected = selectedMood == mood.key;
      return GestureDetector(
        onTap: () => onMoodSelected(mood.key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? mood.color.withValues(alpha: 0.2)
                : AppColors.cardSurface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isSelected ? mood.color : AppColors.border,
              width: isSelected ? 1.4 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(mood.emoji, style: const TextStyle(fontSize: 15)),
              const SizedBox(width: 6),
              Text(
                mood.label,
                style: TextStyle(
                  color: isSelected ? AppColors.ivory : AppColors.slate,
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();

    if (scrollable) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: chips
              .expand((chip) => [chip, const SizedBox(width: 8)])
              .toList()
            ..removeLast(),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: chips,
    );
  }
}
