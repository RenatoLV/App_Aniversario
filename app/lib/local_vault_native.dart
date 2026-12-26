import 'package:sembast/sembast.dart';

/// Phones have no 5 MB limit, so they need no second database.
Future<Database?> openVaultDatabase() async => null;
