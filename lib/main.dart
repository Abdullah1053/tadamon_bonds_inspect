import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/excel_report_card.dart';
import 'data/services/app_state.dart';
import 'features/inspect/inspect_screen.dart';
import 'features/stacks/stacks_screen.dart';
import 'features/sync/sync_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appState = AppState();
  await appState.init();
  runApp(TadamonBondsApp(appState: appState));
}

class TadamonBondsApp extends StatelessWidget {
  final AppState appState;

  const TadamonBondsApp({
    super.key,
    required this.appState,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: MainShell(appState: appState),
    );
  }
}

class MainShell extends StatelessWidget {
  final AppState appState;

  const MainShell({
    super.key,
    required this.appState,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text(AppConstants.appTitle),
            actions: [
              if (appState.currentTabIndex == 1)
                IconButton(
                  tooltip: 'تقرير الإكسل الشامل',
                  onPressed: () =>
                      showExcelReportBottomSheet(context, appState),
                  icon: const Icon(Icons.table_view_outlined),
                ),
              // Online / Offline Indicator
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: appState.isOnline
                      ? AppColors.emerald600.withValues(alpha: 0.2)
                      : AppColors.slate700,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: appState.isOnline
                        ? AppColors.emerald50.withValues(alpha: 0.4)
                        : AppColors.slate500,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: appState.isOnline
                            ? AppColors.emerald50
                            : AppColors.slate300,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      appState.isOnline ? 'متصل' : 'بدون إنترنت',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              // Quick Sync Button
              IconButton(
                tooltip: 'مزامنة البيانات',
                onPressed: appState.isAnySyncRunning
                    ? null
                    : () async {
                        final ok = await appState.runDataOnlySync();
                        if (!context.mounted) return;
                        if (ok) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('تمت مزامنة البيانات بنجاح.'),
                              backgroundColor: AppColors.emerald600,
                            ),
                          );
                        } else if (appState.syncError != null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(appState.syncError!),
                              backgroundColor: AppColors.red600,
                            ),
                          );
                        }
                      },
                icon: appState.isAnySyncRunning
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.sync),
              ),
            ],
          ),
          body: IndexedStack(
            index: appState.currentTabIndex,
            children: [
              InspectScreen(appState: appState),
              StacksScreen(appState: appState),
              SyncScreen(appState: appState),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: appState.currentTabIndex,
            onDestinationSelected: appState.setTabIndex,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.document_scanner_outlined),
                selectedIcon: Icon(Icons.document_scanner),
                label: 'فحص السند',
              ),
              NavigationDestination(
                icon: Icon(Icons.collections_bookmark_outlined),
                selectedIcon: Icon(Icons.collections_bookmark),
                label: 'الدفاتر',
              ),
              NavigationDestination(
                icon: Icon(Icons.sync_outlined),
                selectedIcon: Icon(Icons.sync),
                label: 'المزامنة',
              ),
            ],
          ),
        );
      },
    );
  }
}
