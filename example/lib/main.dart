import 'package:flutter/material.dart' hide NavigationMode;
import 'package:usac_campus_map/usac_campus_map.dart';

void main() {
  runApp(const UsacCampusMapExampleApp());
}

class UsacCampusMapExampleApp extends StatelessWidget {
  const UsacCampusMapExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'USAC Campus Map',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF002B49),
          primary: const Color(0xFF002B49),
          secondary: const Color(0xFFD4AF37),
        ),
        useMaterial3: true,
      ),
      home: const CampusMapHomePage(),
    );
  }
}

class CampusMapHomePage extends StatefulWidget {
  const CampusMapHomePage({super.key});

  @override
  State<CampusMapHomePage> createState() => _CampusMapHomePageState();
}

class _CampusMapHomePageState extends State<CampusMapHomePage> {
  final UsacCampusMapController _mapController = UsacCampusMapController();

  @override
  void initState() {
    super.initState();
    _mapController.loadData();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: UsacCampusMap(
        controller: _mapController,
        theme: const UsacMapTheme(
          primaryColor: Color(0xFF002B49),
          accentColor: Color(0xFFD4AF37),
        ),
      ),
    );
  }
}
