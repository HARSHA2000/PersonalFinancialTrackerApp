import 'package:flutter/material.dart';

import 'screens/add_entry_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/investments_screen.dart';
import 'screens/loans_screen.dart';
import 'services/finance_api.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const FinanceTrackerApp());
}

class FinanceTrackerApp extends StatelessWidget {
  const FinanceTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Finance tracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const RootNav(),
    );
  }
}

/// Bottom navigation shell. Each tab keeps its own Navigator-less screen
/// (screens push their own detail routes via the app's root Navigator),
/// and "Add" is handled as a full-screen push rather than a persistent tab
/// body, matching how most finance apps treat entry creation.
class RootNav extends StatefulWidget {
  const RootNav({super.key});

  @override
  State<RootNav> createState() => _RootNavState();
}

class _RootNavState extends State<RootNav> {
  final FinanceApi _api = FinanceApi();
  int _index = 0;

  void _goToLoans() => setState(() => _index = 1);

  Future<void> _openAddEntry() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AddEntryScreen(api: _api)),
    );
    setState(() {}); // rebuild in case the dashboard/loans data should refresh
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      DashboardScreen(api: _api, onViewAllLoans: _goToLoans),
      LoansScreen(api: _api),
      InvestmentsScreen(api: _api),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: screens),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddEntry,
        child: const Icon(Icons.add),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.account_balance_outlined), selectedIcon: Icon(Icons.account_balance), label: 'Loans'),
          NavigationDestination(icon: Icon(Icons.trending_up_outlined), selectedIcon: Icon(Icons.trending_up), label: 'Invest'),
        ],
      ),
    );
  }
}
