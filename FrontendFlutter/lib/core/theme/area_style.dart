import 'package:flutter/material.dart';

/// The app's areas as the home screen shows them.
enum AppArea { recipes, plans, shopping, cooked, expenses, people, units }

/// One fixed colour and icon per area, the same in light and dark and whatever the colour theme, so an area is
/// recognisable at a glance (FL-17). Deep enough that white text on them stays readable (4.5:1).
class AreaStyle {
  const AreaStyle(this.color, this.icon);

  final Color color;
  final IconData icon;
}

const areaStyles = <AppArea, AreaStyle>{
  AppArea.recipes: AreaStyle(Color(0xFFA65A05), Icons.menu_book_rounded),
  AppArea.plans: AreaStyle(Color(0xFF2E7D4A), Icons.calendar_month_rounded),
  AppArea.shopping: AreaStyle(Color(0xFF1F6FA8), Icons.shopping_cart_rounded),
  AppArea.cooked: AreaStyle(Color(0xFFC0392B), Icons.soup_kitchen_rounded),
  AppArea.expenses: AreaStyle(Color(0xFF6A4BC4), Icons.receipt_long_rounded),
  AppArea.people: AreaStyle(Color(0xFF4655B0), Icons.groups_rounded),
  AppArea.units: AreaStyle(Color(0xFF3A7374), Icons.straighten_rounded),
};
