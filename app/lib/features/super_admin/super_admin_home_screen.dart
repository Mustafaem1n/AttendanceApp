import 'package:flutter/material.dart';

import '../../shared/role_home_placeholder.dart';
import '../teacher/device_requests_tile.dart';

class SuperAdminHomeScreen extends StatelessWidget {
  const SuperAdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) => const RoleHomePlaceholder(
    icon: Icons.admin_panel_settings_outlined,
    children: [DeviceRequestsTile()],
  );
}
