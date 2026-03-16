import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppSidebar extends StatefulWidget {
  final String selected;
  final ValueChanged<String> onSelect;

  const AppSidebar({super.key, required this.selected, required this.onSelect});

  @override
  State<AppSidebar> createState() => _AppSidebarState();
}

class _AppSidebarState extends State<AppSidebar> {
  List<dynamic> sidebarItems = [];

  @override
  void initState() {
    super.initState();
    _loadSidebarItems();
  }

  Future<void> _loadSidebarItems() async {
    final String jsonString = await rootBundle.loadString(
      'assets/sidebar_items.json',
    );
    setState(() {
      sidebarItems = json.decode(jsonString);
    });
  }

  Widget _item(String title, String imagePath) {
    final isSelected = widget.selected == title;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => widget.onSelect(title),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF1E88E5)
                : Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? const Color(0xFF1E88E5) : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Image.asset(imagePath, width: 28, height: 28),
              const SizedBox(width: 12),
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  color: Colors.white,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 230,
      padding: const EdgeInsets.all(14),
      color: const Color(0xFF0F2027), // dark blue
      child: SingleChildScrollView(
        // makes sidebar scrollable
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 12),
            const Text(
              "Bob’s AutoSuit",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 24),

            // Dynamically build sidebar items
            if (sidebarItems.isNotEmpty)
              ...sidebarItems.map<Widget>((item) {
                return Column(
                  children: [
                    _item(item['title'], item['image']),
                    const SizedBox(height: 8),
                  ],
                );
              }),

            const Divider(height: 24, color: Colors.white24),
          ],
        ),
      ),
    );
  }
}
