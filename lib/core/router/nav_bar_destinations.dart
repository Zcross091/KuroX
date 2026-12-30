import 'package:flutter/material.dart';

class NavBarDestination {
  final int branchIndex;
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const NavBarDestination(
    this.icon,
    this.label, {
    required this.branchIndex,
    IconData? activeIcon,
  }) : activeIcon = activeIcon ?? icon;
}

List<NavBarDestination> navBarDestinations(BuildContext context) {
  return const [
    NavBarDestination(
      Icons.home_outlined,
      'Home',
      branchIndex: 0,
      activeIcon: Icons.home_rounded,
    ),
    NavBarDestination(Icons.search_rounded, 'Search', branchIndex: 1),
    NavBarDestination(
      Icons.library_books_outlined,
      'Library',
      branchIndex: 2,
      activeIcon: Icons.library_books_rounded,
    ),
    NavBarDestination(
      Icons.download_outlined,
      'Downloads',
      branchIndex: 3,
      activeIcon: Icons.download_rounded,
    ),
  ];
}
