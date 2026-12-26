import 'package:sembast_web/sembast_web.dart';

Future<Database?> openVaultDatabase() =>
    databaseFactoryWeb.openDatabase('anivermaru-vault-v1', version: 1);
