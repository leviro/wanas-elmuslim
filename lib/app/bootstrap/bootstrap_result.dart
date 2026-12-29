import 'package:material_ui/material_ui.dart';
import '/app/app_scope.dart';
import '/data/reminders/notification_service.dart';
import '/data/user_store.dart';

typedef BootstrapResult = ({
  AppScope Function(Widget) scope,
  UserStore user,
  NotificationService? notifications,
});
