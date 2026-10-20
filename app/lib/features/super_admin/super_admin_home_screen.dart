import 'package:flutter/material.dart';

import '../../shared/role_home_placeholder.dart';

class SuperAdminHomeScreen extends StatelessWidget {
  const SuperAdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const RoleHomePlaceholder(icon: Icons.admin_panel_settings_outlined);
}
