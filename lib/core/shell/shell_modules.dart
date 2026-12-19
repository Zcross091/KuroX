import 'package:flutter/material.dart';
import 'package:shonenx/core/shell/shell_models.dart';

/// Maps [ShellModuleType] to its icon data.
IconData shellModuleIcon(ShellModuleType type) => switch (type) {
  ShellModuleType.home => Icons.home_outlined,
  ShellModuleType.search => Icons.search_rounded,
  ShellModuleType.library => Icons.library_books_outlined,
  ShellModuleType.downloads => Icons.download_outlined,
  ShellModuleType.calendar => Icons.calendar_month_outlined,
  ShellModuleType.notifications => Icons.notifications_outlined,
};

/// Maps [ShellModuleType] to its active/filled icon data.
IconData shellModuleActiveIcon(ShellModuleType type) => switch (type) {
  ShellModuleType.home => Icons.home_rounded,
  ShellModuleType.search => Icons.search_rounded,
  ShellModuleType.library => Icons.library_books_rounded,
  ShellModuleType.downloads => Icons.download_rounded,
  ShellModuleType.calendar => Icons.calendar_month_rounded,
  ShellModuleType.notifications => Icons.notifications_rounded,
};

/// Default module slots — matches the original 4-tab layout.
const kDefaultModuleSlots = [
  ShellModuleSlot(type: ShellModuleType.home),
  ShellModuleSlot(type: ShellModuleType.search),
  ShellModuleSlot(type: ShellModuleType.library),
  ShellModuleSlot(type: ShellModuleType.downloads),
];
