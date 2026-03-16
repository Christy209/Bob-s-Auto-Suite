import 'package:flutter/material.dart';

class DashboardStatCard extends StatelessWidget {
  final String title;
  final String value;
  final String? imagePath;
  final IconData? iconData;
  final Widget? valueWidget;
  final bool underline;
  final Color startColor;
  final Color endColor;
  final VoidCallback? onTap;

  const DashboardStatCard({
    super.key,
    required this.title,
    required this.value,
    this.imagePath,
    this.iconData,
    this.valueWidget,
    this.underline = false,
    required this.startColor,
    required this.endColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 180,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              colors: [startColor, endColor],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 15,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              // Icon/Image
              if (imagePath != null)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Image.asset(
                    imagePath!,
                    height: 48,
                    width: 48,
                    errorBuilder: (context, error, stackTrace) => Icon(
                      Icons.folder,
                      color: Colors.white70,
                      size: 48,
                    ),
                  ),
                )
              else if (iconData != null)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Icon(iconData, color: Colors.white, size: 48),
                ),

              // Text
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.3,
                      ),
                    ),
                    if (underline)
                      Container(
                        height: 2,
                        width: 40,
                        color: Colors.white,
                        margin: const EdgeInsets.only(top: 4, bottom: 8),
                      ),
                    valueWidget ??
                        Text(
                          value,
                          maxLines: 2, // Allow wrapping to a second line
                          overflow: TextOverflow.ellipsis, // Add ... if it's still too long
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
