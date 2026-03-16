import 'package:flutter/material.dart';
import '../../services/run_template_service.dart';
import '../models/run_configuration_template.dart';

class TemplateSelectionDialog extends StatelessWidget {
  const TemplateSelectionDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF1E1E1E),
      child: SizedBox(
        width: 500,
        height: 400,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              color: const Color(0xFF252526),
              child: const Text(
                'Select Template',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: RunTemplateService.templates.length,
                separatorBuilder: (ctx, i) =>
                    const Divider(height: 1, color: Colors.white10),
                itemBuilder: (context, index) {
                  final template = RunTemplateService.templates[index];
                  return ListTile(
                    title: Text(
                      template.name,
                      style: const TextStyle(color: Colors.white),
                    ),
                    subtitle: Text(
                      template.description,
                      style: TextStyle(color: Colors.white.withOpacity(0.6)),
                    ),
                    onTap: () => Navigator.pop(context, template),
                    hoverColor: Colors.white.withOpacity(0.05),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
