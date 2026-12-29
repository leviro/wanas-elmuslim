import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/app/bootstrap/bootstrap.dart';
import 'app/licenses.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  Licenses.registerLicenses();
  runApp(const Bootstrap());
}
