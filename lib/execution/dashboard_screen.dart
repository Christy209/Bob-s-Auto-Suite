import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/workspace_service.dart';
import '../projects/project_model.dart';

class DashboardScreen extends StatelessWidget {
  final VoidCallback onProjectsTap;

  const DashboardScreen({super.key, required this.onProjectsTap});

  // Dummy data for recent executions
  final List<Map<String, dynamic>> _recentExecutions = const [
    {
      'name': 'Login Test',
      'status': 'Passed',
      'duration': '2s',
      'runTime': 'Today 05:04 PM'
    },
    {
      'name': 'Payment Processing',
      'status': 'Failed',
      'duration': '6s',
      'runTime': 'Today 05:01 PM'
    },
    {
      'name': 'Search Functionality',
      'status': 'Passed',
      'duration': '1s',
      'runTime': 'Today 04:55 PM'
    },
    {
      'name': 'User Profile Update',
      'status': 'Passed',
      'duration': '3s',
      'runTime': 'Yesterday 11:20 AM'
    },
    {
      'name': 'API Data Fetch',
      'status': 'Failed',
      'duration': '5s',
      'runTime': 'Yesterday 11:15 AM'
    },
  ];

  @override
  Widget build(BuildContext context) {
    final projects = WorkspaceService.projects;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),
            const SizedBox(height: 24),
            _buildSummaryCards(context, projects),
            const SizedBox(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: _buildRecentExecutionsPanel(context),
                ),
                const SizedBox(width: 24),
                Expanded(
                  flex: 1,
                  child: _buildRecentProjectsPanel(context, projects),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildExecutionTrendsPanel(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return const Text(
      "Dashboard",
      style: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.bold,
        color: Color(0xFF0A1D37),
      ),
    );
  }

  Widget _buildSummaryCards(BuildContext context, List<Project> projects) {
    // Dummy data for cards
    final totalProjects = projects.length;
    const totalExecutions = 128;
    const successRate = 92.5;

    return Row(
      children: [
        Expanded(
          child: _summaryCard(
            context,
            title: 'Total Projects',
            value: '$totalProjects',
            icon: Icons.folder_copy,
            color: Colors.blue,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _summaryCard(
            context,
            title: 'Total Executions',
            value: '$totalExecutions',
            icon: Icons.play_circle_filled,
            color: Colors.orange,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _summaryCard(
            context,
            title: 'Success Rate',
            value: '$successRate%',
            icon: Icons.check_circle,
            color: Colors.green,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _summaryCard(
            context,
            title: 'Last Run Failed',
            value: '2',
            icon: Icons.cancel,
            color: Colors.red,
          ),
        ),
      ],
    );
  }

  Widget _summaryCard(BuildContext context,
      {required String title,
      required String value,
      required IconData icon,
      required Color color}) {
    return Card(
      elevation: 4,
      shadowColor: Colors.black.withOpacity(0.1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            colors: [color.withOpacity(0.8), color],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 5),
            )
          ],
        ),
        child: Row(
          children: [
            Icon(icon, size: 40, color: Colors.white),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                      fontSize: 14,
                      color: Colors.white,
                      fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                      fontSize: 24,
                      color: Colors.white,
                      fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentExecutionsPanel(BuildContext context) {
    return _panel(
      context,
      title: 'Recent Executions',
      child: Column(
        children: [
          _buildExecutionHeader(),
          const Divider(),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _recentExecutions.length,
            itemBuilder: (context, index) {
              final execution = _recentExecutions[index];
              return _buildExecutionRow(execution);
            },
            separatorBuilder: (context, index) => const Divider(height: 1),
          ),
        ],
      ),
    );
  }

  Widget _buildExecutionHeader() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      child: Row(
        children: [
          Expanded(
              flex: 3,
              child: Text('Test Case',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.grey))),
          Expanded(
              flex: 2,
              child: Text('Status',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.grey))),
          Expanded(
              flex: 1,
              child: Text('Duration',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.grey))),
          Expanded(
              flex: 2,
              child: Text('Run Time',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.grey))),
        ],
      ),
    );
  }

  Widget _buildExecutionRow(Map<String, dynamic> execution) {
    final bool isPassed = execution['status'] == 'Passed';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      child: Row(
        children: [
          Expanded(
              flex: 3,
              child: Text(execution['name'],
                  style: const TextStyle(fontWeight: FontWeight.w500))),
          Expanded(
            flex: 2,
            child: _statusBadge(isPassed),
          ),
          Expanded(flex: 1, child: Text(execution['duration'])),
          Expanded(flex: 2, child: Text(execution['runTime'])),
        ],
      ),
    );
  }

  Widget _statusBadge(bool isPassed) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: (isPassed ? Colors.green : Colors.red).withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        isPassed ? 'Passed' : 'Failed',
        style: TextStyle(
          color: isPassed ? Colors.green.shade800 : Colors.red.shade800,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildRecentProjectsPanel(
      BuildContext context, List<Project> projects) {
    // Sort projects by creation date, newest first
    final sortedProjects = List<Project>.from(projects)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return _panel(
      context,
      title: 'Recent Projects',
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: sortedProjects.take(5).length, // Show top 5
        itemBuilder: (context, index) {
          final project = sortedProjects[index];
          return ListTile(
            leading: const Icon(Icons.folder_outlined, color: Colors.blue),
            title: Text(project.name,
                style: const TextStyle(fontWeight: FontWeight.w500)),
            subtitle: Text(
                'Created: ${DateFormat.yMMMd().format(project.createdAt)}'),
            onTap: onProjectsTap,
          );
        },
        separatorBuilder: (context, index) => const Divider(height: 1),
      ),
    );
  }

  Widget _buildExecutionTrendsPanel(BuildContext context) {
    return _panel(
      context,
      title: 'Execution Trends',
      child: SizedBox(
        height: 250,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: LineChart(
            _mainChartData(),
          ),
        ),
      ),
    );
  }

  LineChartData _mainChartData() {
    return LineChartData(
      gridData: FlGridData(
        show: true,
        drawVerticalLine: true,
        getDrawingHorizontalLine: (value) {
          return const FlLine(
            color: Colors.grey,
            strokeWidth: 0.2,
          );
        },
        getDrawingVerticalLine: (value) {
          return const FlLine(
            color: Colors.grey,
            strokeWidth: 0.2,
          );
        },
      ),
      titlesData: const FlTitlesData(
        show: true,
        rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 30,
            // getTitlesWidget: bottomTitleWidgets,
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 42,
          ),
        ),
      ),
      borderData: FlBorderData(
          show: true, border: Border.all(color: const Color(0xff37434d), width: 1)),
      minX: 0,
      maxX: 6,
      minY: 0,
      maxY: 100,
      lineBarsData: [
        // Successful runs
        LineChartBarData(
          spots: const [
            FlSpot(0, 80),
            FlSpot(1, 91),
            FlSpot(2, 75),
            FlSpot(3, 88),
            FlSpot(4, 95),
            FlSpot(5, 82),
            FlSpot(6, 90),
          ],
          isCurved: true,
          color: Colors.green,
          barWidth: 5,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
            show: true,
            color: Colors.green.withOpacity(0.3),
          ),
        ),
        // Failed runs
        LineChartBarData(
          spots: const [
            FlSpot(0, 20),
            FlSpot(1, 9),
            FlSpot(2, 25),
            FlSpot(3, 12),
            FlSpot(4, 5),
            FlSpot(5, 18),
            FlSpot(6, 10),
          ],
          isCurved: true,
          color: Colors.red,
          barWidth: 5,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
            show: true,
            color: Colors.red.withOpacity(0.3),
          ),
        ),
      ],
    );
  }

  Widget _panel(BuildContext context,
      {required String title, required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0A1D37),
              ),
            ),
          ),
          const Divider(height: 1),
          child,
        ],
      ),
    );
  }
}