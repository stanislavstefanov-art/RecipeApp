import 'package:flutter/material.dart';

/// The app's areas as the home screen shows them.
enum AppArea { recipes, plans, shopping, cooked, expenses, people, units }

/// One fixed colour and icon per area, the same in light and dark and whatever the colour theme, so an area is
/// recognisable at a glance (FL-17).
class AreaStyle {
  const AreaStyle(this.color, this.icon);

  final Color color;
  final IconData icon;
}

const areaStyles = <AppArea, AreaStyle>{
  AppArea.recipes: AreaStyle(Color(0xFFE08A1E), Icons.menu_book_rounded),
  AppArea.plans: AreaStyle(Color(0xFF3E9B5B), Icons.calendar_month_rounded),
  AppArea.shopping: AreaStyle(Color(0xFF2B8AC6), Icons.shopping_cart_rounded),
  AppArea.cooked: AreaStyle(Color(0xFFD9534F), Icons.soup_kitchen_rounded),
  AppArea.expenses: AreaStyle(Color(0xFF7C5CD6), Icons.receipt_long_rounded),
  AppArea.people: AreaStyle(Color(0xFF5B6BC6), Icons.groups_rounded),
  AppArea.units: AreaStyle(Color(0xFF4F8A8B), Icons.straighten_rounded),
};
