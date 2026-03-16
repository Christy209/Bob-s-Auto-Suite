import 'package:flutter/material.dart';

class AppSidebar extends StatefulWidget {
  final String selected;
  final ValueChanged<String> onSelect;
  final VoidCallback? onLogout;

  const AppSidebar({
    super.key,
    required this.selected,
    required this.onSelect,
    this.onLogout,
  });

  @override
  State<AppSidebar> createState() => _AppSidebarState();
}

class _AppSidebarState extends State<AppSidebar> {
  // Sidebar items - no need to load from JSON
  static const topItems = [
    'Dashboard',
    'Projects',
    'Execution Logs',
    'Reports',
  ];
  static const bottomItems = ['Settings', 'About'];

  // Icon mapping for sidebar items
  static const iconMap = {
    'Dashboard': Icons.dashboard,
    'Projects': Icons.folder,
    'Execution Logs': Icons.terminal,
    'Reports': Icons.assessment,
    'Settings': Icons.settings,
    'About': Icons.info,
  };

  Widget _item(String title) {
    final isSelected = widget.selected == title;
    final icon = iconMap[title] ?? Icons.circle;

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
              Icon(icon, size: 28, color: Colors.white),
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
      color: const Color(0xFF0F2027),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top section - scrollable
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  const Text(
                    "Bob's AutoSuit",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Top items only
                  ...topItems.map<Widget>((title) {
                    return Column(
                      children: [_item(title), const SizedBox(height: 8)],
                    );
                  }),
                ],
              ),
            ),
          ),
          // Bottom section
          const Divider(height: 16, color: Colors.white24),
          ...bottomItems.map<Widget>((title) {
            return Column(children: [_item(title), const SizedBox(height: 8)]);
          }),
          const SizedBox(height: 8),
          // Logout button
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: widget.onLogout,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.red.withOpacity(0.5),
                    width: 1.5,
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.logout, size: 28, color: Colors.white),
                    SizedBox(width: 12),
                    Text(
                      'Logout',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
