import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../execution/models/execution_result.dart';

class ResultsBarChart extends StatelessWidget {
  final ExecutionResult result;

  const ResultsBarChart({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 250,
      child: BarChart(
        BarChartData(
          maxY: result.totalTests.toDouble() > 0
              ? result.totalTests.toDouble()
              : 1,
          alignment: BarChartAlignment.spaceAround,
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(showTitles: true, reservedSize: 28),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  switch (value.toInt()) {
                    case 0:
                      return const Text('Passed');
                    case 1:
                      return const Text('Failed');
                    case 2:
                      return const Text('Skipped');
                  }
                  return const Text('');
                },
              ),
            ),
          ),
          barGroups: [
            _barData(0, result.passed, Colors.green),
            _barData(1, result.failed, Colors.red),
            _barData(2, result.skipped, Colors.orange),
          ],
        ),
      ),
    );
  }

  BarChartGroupData _barData(int x, int value, Color color) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: value.toDouble(),
          color: color,
          width: 25,
          borderRadius: BorderRadius.zero,
        ),
      ],
    );
  }
}
