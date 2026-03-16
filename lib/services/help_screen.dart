import 'package:flutter/material.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Help Contents')),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: const [
          _HelpSection(
            title: 'Getting Started',
            icon: Icons.flag,
            children: [
              _HelpItem(
                title: 'Creating a Project',
                content:
                    'To create a new project, go to File > New > Project. You can also use the "Create Project" button on the main screen. Choose a project type (e.g., Maven) and follow the wizard.',
              ),
              _HelpItem(
                title: 'Importing a Project',
                content:
                    'To import an existing project, use the "Import Project" button. You can import from the file system, a Git repository, or an archive file.',
              ),
            ],
          ),
          SizedBox(height: 16),
          _HelpSection(
            title: 'Running and Debugging',
            icon: Icons.play_circle_fill,
            children: [
              _HelpItem(
                title: 'Running a Project',
                content:
                    'To run a project, right-click on it in the Project Explorer and select Run As > Maven Test. You can also use the Run menu (Ctrl+F11). The output will be displayed in the Console view.',
              ),
              _HelpItem(
                title: 'Debugging a Project',
                content:
                    'To debug, right-click and select Debug As. Use the debug controls (Resume, Suspend, Step Over) in the Run menu or toolbar to control execution. Breakpoints can be toggled with Ctrl+Shift+B.',
              ),
              _HelpItem(
                title: 'Run Configurations',
                content:
                    'For more control over how your project is launched, use Run > Run Configurations... to create and manage specific launch profiles.',
              ),
            ],
          ),
          SizedBox(height: 16),
          _HelpSection(
            title: 'Keyboard Shortcuts',
            icon: Icons.keyboard,
            children: [
              _HelpItem(
                title: 'Open Resource (Ctrl+Shift+R)',
                content: 'Quickly find and open any file in your workspace.',
              ),
              _HelpItem(
                title: 'Open Type (Ctrl+Shift+T)',
                content: 'Quickly find and open a Java class or interface.',
              ),
              _HelpItem(
                title: 'Search (Ctrl+H)',
                content: 'Perform a workspace-wide search for text in files.',
              ),
              _HelpItem(
                title: 'Save (Ctrl+S)',
                content: 'Saves the currently active editor.',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HelpSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _HelpSection({
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: ExpansionTile(
        leading: Icon(icon, color: Theme.of(context).primaryColor),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        children: children,
      ),
    );
  }
}

class _HelpItem extends StatelessWidget {
  final String title;
  final String content;

  const _HelpItem({required this.title, required this.content});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4.0, bottom: 8.0),
        child: Text(content),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
    );
  }
}
