
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:desktopapp/core/models/execution_summary.dart'; // Adjust import

class ProjectComparisonChart extends StatelessWidget {
  final List<ExecutionSummary> summaries;

  const ProjectComparisonChart({super.key, required this.summaries});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: _calculateMaxY(),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                tooltipBgColor: Colors.blueGrey,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  final summary = summaries[groupIndex];
                  return BarTooltipItem(
                    '${summary.projectName}
'
                    'Passed: ${summary.passed}
'
                    'Failed: ${summary.failed}',
                    const TextStyle(color: Colors.white),
                  );
                },
              ),
            ),
            titlesData: FlTitlesData(
              show: true,
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (double value, TitleMeta meta) {
                    final index = value.toInt();
                    if (index >= 0 && index < summaries.length) {
                      return SideTitleWidget(
                        axisSide: meta.axisSide,
                        space: 4.0,
                        child: Text(summaries[index].projectName, style: const TextStyle(fontSize: 10)),
                      );
                    }
                    return const Text('');
                  },
                  reservedSize: 30,
                ),
              ),
              leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40)),
              topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            ),
            borderData: FlBorderData(show: false),
            barGroups: _generateBarGroups(),
            gridData: FlGridData(show: true, horizontalInterval: _calculateMaxY() / 5),
          ),
        ),
      ),
    );
  }

  double _calculateMaxY() {
    double maxY = 0;
    for (var summary in summaries) {
      if (summary.totalTests > maxY) {
        maxY = summary.totalTests.toDouble();
      }
    }
    return maxY * 1.2; // Add some padding to the top
  }

  List<BarChartGroupData> _generateBarGroups() {
    return List.generate(summaries.length, (index) {
      final summary = summaries[index];
      return BarChartGroupData(
        x: index,
        barRods: [
          BarChartRodData(
            toY: summary.totalTests.toDouble(),
            rodStackItems: [
              BarChartRodStackItem(0, summary.passed.toDouble(), Colors.green),
              BarChartRodStackItem(summary.passed.toDouble(), summary.passed.toDouble() + summary.failed.toDouble(), Colors.red),
              BarChartRodStackItem(summary.passed.toDouble() + summary.failed.toDouble(), summary.totalTests.toDouble(), Colors.orange),
            ],
            width: 25,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(6),
              topRight: Radius.circular(6),
            ),
          ),
        ],
      );
    });
  }
}
