import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class NavBarSelectableItem {
  final int badgeCount;
  final String id;
  final String label;
  final IconData icon;

  const NavBarSelectableItem({
    this.badgeCount = 0,
    required this.id,
    required this.label,
    required this.icon,
  });
}

class NavBarSelectables {
  final List<NavBarSelectableItem> items;
  final String selectedId;
  final ValueChanged<String> onSelected;

  const NavBarSelectables({
    required this.items,
    required this.selectedId,
    required this.onSelected,
  });
}

class NavBarState {
  final Widget? customBar;
  final Widget? globalTop;
  final Map<int, Widget> branchTops;
  final NavBarSelectables? globalSelectables;
  final Map<int, NavBarSelectables> branchSelectables;

  const NavBarState({
    this.customBar,
    this.globalTop,
    this.branchTops = const {},
    this.globalSelectables,
    this.branchSelectables = const {},
  });

  Widget? topForBranch(int currentIndex) =>
      globalTop ?? branchTops[currentIndex];

  NavBarSelectables? selectablesForBranch(int currentIndex) =>
      globalSelectables ?? branchSelectables[currentIndex];
}

class NavBarNotifier extends Notifier<NavBarState> {
  @override
  NavBarState build() => const NavBarState();

  void replace(Widget customBar) => state = NavBarState(
    customBar: customBar,
    globalTop: state.globalTop,
    branchTops: state.branchTops,
    globalSelectables: state.globalSelectables,
    branchSelectables: state.branchSelectables,
  );

  void hide() => replace(const SizedBox.shrink());

  void restore() => state = const NavBarState();

  void attachTop(Widget widget, {int? branchIndex}) {
    if (branchIndex != null) {
      state = NavBarState(
        customBar: state.customBar,
        globalTop: state.globalTop,
        branchTops: {...state.branchTops, branchIndex: widget},
        globalSelectables: state.globalSelectables,
        branchSelectables: state.branchSelectables,
      );
    } else {
      state = NavBarState(
        customBar: state.customBar,
        globalTop: widget,
        branchTops: state.branchTops,
        globalSelectables: state.globalSelectables,
        branchSelectables: state.branchSelectables,
      );
    }
  }

  void clearTop({int? branchIndex}) {
    if (branchIndex != null) {
      final next = Map<int, Widget>.from(state.branchTops)
        ..remove(branchIndex);
      state = NavBarState(
        customBar: state.customBar,
        globalTop: state.globalTop,
        branchTops: next,
        globalSelectables: state.globalSelectables,
        branchSelectables: state.branchSelectables,
      );
    } else {
      state = NavBarState(
        customBar: state.customBar,
        globalTop: null,
        branchTops: state.branchTops,
        globalSelectables: state.globalSelectables,
        branchSelectables: state.branchSelectables,
      );
    }
  }

  void setSelectables(NavBarSelectables selectables, {int? branchIndex}) {
    if (branchIndex != null) {
      state = NavBarState(
        customBar: state.customBar,
        globalTop: state.globalTop,
        branchTops: state.branchTops,
        globalSelectables: state.globalSelectables,
        branchSelectables: {
          ...state.branchSelectables,
          branchIndex: selectables,
        },
      );
    } else {
      state = NavBarState(
        customBar: state.customBar,
        globalTop: state.globalTop,
        branchTops: state.branchTops,
        globalSelectables: selectables,
        branchSelectables: state.branchSelectables,
      );
    }
  }

  void clearSelectables({int? branchIndex}) {
    if (branchIndex != null) {
      if (!state.branchSelectables.containsKey(branchIndex)) return;
      final next = Map<int, NavBarSelectables>.from(state.branchSelectables)
        ..remove(branchIndex);
      state = NavBarState(
        customBar: state.customBar,
        globalTop: state.globalTop,
        branchTops: state.branchTops,
        globalSelectables: state.globalSelectables,
        branchSelectables: next,
      );
    } else if (state.globalSelectables != null) {
      state = NavBarState(
        customBar: state.customBar,
        globalTop: state.globalTop,
        branchTops: state.branchTops,
        globalSelectables: null,
        branchSelectables: state.branchSelectables,
      );
    }
  }
}

final navBarProvider = NotifierProvider<NavBarNotifier, NavBarState>(
  NavBarNotifier.new,
);
