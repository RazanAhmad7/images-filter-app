// =========================
// Flutter counter demo app
// with line-by-line comments
// =========================

// Import the Flutter Material library which provides ready-made Material Design widgets
import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'dart:io';
import 'services/filter_preloader.dart';
import 'widgets/splash_screen.dart';
import 'package:image_picker/image_picker.dart';
// photofilters types used by selector screen internally
import 'screens/filter_selector.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';

// Entry point of every Dart program
Future<void> main() async {
  // Insert the root widget of the app into the widget tree managed by Flutter
  WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();
  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('ar')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      child: const MyApp(),
    ),
  );
}

// Define a widget that does not hold mutable state (immutable after creation)
class MyApp extends StatefulWidget {
  const MyApp({super.key});

  static _MyAppState? of(BuildContext context) =>
      context.findAncestorStateOfType<_MyAppState>();

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  ThemeMode _themeMode = ThemeMode.system;

  ThemeMode get themeMode => _themeMode;

  void toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'app.title'.tr(),
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _themeMode,
      debugShowCheckedModeBanner: false,
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      home: _RootNavigator(onReady: () {
        // noop; handled inside _RootNavigator
      }),
    );
  }
}

class _RootNavigator extends StatefulWidget {
  const _RootNavigator({required this.onReady});

  final VoidCallback onReady;

  @override
  State<_RootNavigator> createState() => _RootNavigatorState();
}

class _RootNavigatorState extends State<_RootNavigator> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    // Start warmup as early as possible
    FilterPreloader.instance.warmUp().ignore();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return SplashScreen(
        onReady: () {
          setState(() => _ready = true);
          widget.onReady();
        },
      );
    }
    return const MyHomePage();
  }
}

// A widget whose appearance depends on mutable state held in a separate State object
class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

// Private State class that contains the mutable data and UI-building logic
class _MyHomePageState extends State<MyHomePage> {
  XFile? _imageFile;
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickFromGallery() async {
    final XFile? picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() => _imageFile = picked);
    }
  }

  Future<void> _takePhoto() async {
    final XFile? picked = await _picker.pickImage(source: ImageSource.camera);
    if (picked != null) {
      setState(() => _imageFile = picked);
    }
  }

  Future<void> _openFilters() async {
    if (_imageFile == null) return;

    final originalBytes = await File(_imageFile!.path).readAsBytes();

    // Ensure filters are warmed up before opening selector without blocking UI
    if (!FilterPreloader.instance.isReady) {
      // kick off warm up, but do not await to keep UI responsive
      // ignore: discarded_futures
      FilterPreloader.instance.warmUp();
    }

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FilterSelectorScreen(
          originalImageBytes: originalBytes,
          filename: p.basename(_imageFile!.path),
        ),
      ),
    );

    if (result != null && result['image_filtered'] != null) {
      final File filteredFile = result['image_filtered'];

      setState(() {
        _imageFile = XFile(filteredFile.path);
      });

      // save this filtered file to history
      _saveToHistory(filteredFile.path);

      debugPrint("✅ Filter applied and preview updated: ${filteredFile.path}");
    }
  }

  // Save image path to history
  Future<void> _saveToHistory(String path) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> history = prefs.getStringList('photo_history') ?? [];
    history.add(path);
    await prefs.setStringList('photo_history', history);
  }

  void _openHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const HistoryScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('app.title'.tr()),
        actions: [
          IconButton(
            icon: const Icon(Icons.language_rounded),
            tooltip: 'lang.toggle'.tr(),
            onPressed: () {
              final bool isEnglish = context.locale.languageCode == 'en';
              context.setLocale(
                  isEnglish ? const Locale('ar') : const Locale('en'));
            },
          ),
          IconButton(
            icon: Icon(MyApp.of(context)?.themeMode == ThemeMode.dark
                ? Icons.light_mode_rounded
                : Icons.dark_mode_rounded),
            tooltip: MyApp.of(context)?.themeMode == ThemeMode.dark
                ? 'theme.light'.tr()
                : 'theme.dark'.tr(),
            onPressed: () => MyApp.of(context)?.toggleTheme(),
          ),
          IconButton(
            icon: const Icon(Icons.history_rounded),
            tooltip: 'history.title'.tr(),
            onPressed: _openHistory,
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                clipBehavior: Clip.antiAlias,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Center(
                    child: _imageFile == null
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.image_outlined,
                                  size: 56,
                                  color: Theme.of(context).colorScheme.primary),
                              const SizedBox(height: 8),
                              Text('home.noImage'.tr()),
                            ],
                          )
                        : Image.file(
                            File(_imageFile!.path),
                            fit: BoxFit.cover,
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _pickFromGallery,
                      icon: const Icon(Icons.photo_library_rounded),
                      label: Text('home.gallery'.tr()),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _takePhoto,
                      icon: const Icon(Icons.camera_alt_rounded),
                      label: Text('home.camera'.tr()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: _imageFile == null ? null : _openFilters,
                icon: const Icon(Icons.auto_awesome_rounded),
                label: Text('home.addFilters'.tr()),
              ),
              const SizedBox(height: 8),
              Text(
                'home.tip'.tr(),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<String> _history = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _history = prefs.getStringList('photo_history') ?? [];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('history.title'.tr()),
        actions: [
          IconButton(
            icon: const Icon(Icons.language_rounded),
            tooltip: 'lang.toggle'.tr(),
            onPressed: () {
              final bool isEnglish = context.locale.languageCode == 'en';
              context.setLocale(
                  isEnglish ? const Locale('ar') : const Locale('en'));
            },
          ),
          IconButton(
            icon: Icon(MyApp.of(context)?.themeMode == ThemeMode.dark
                ? Icons.light_mode_rounded
                : Icons.dark_mode_rounded),
            tooltip: MyApp.of(context)?.themeMode == ThemeMode.dark
                ? 'theme.light'.tr()
                : 'theme.dark'.tr(),
            onPressed: () => MyApp.of(context)?.toggleTheme(),
          ),
        ],
      ),
      body: _history.isEmpty
          ? Center(child: Text('history.empty'.tr()))
          : ListView.builder(
              itemCount: _history.length,
              itemBuilder: (context, index) {
                final path = _history[index];
                return Card(
                  child: ListTile(
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        File(path),
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      ),
                    ),
                    title: Text('history.itemTitle'
                        .tr(namedArgs: {'index': '${index + 1}'})),
                    subtitle: Text(path,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => Scaffold(
                            appBar: AppBar(
                              title: Text('history.itemTitle'
                                  .tr(namedArgs: {'index': '${index + 1}'})),
                            ),
                            body: Center(child: Image.file(File(path))),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }
}
