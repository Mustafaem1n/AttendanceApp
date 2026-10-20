import 'package:flutter/material.dart';

import '../../shared/role_home_placeholder.dart';
import 'device_requests_tile.dart';

class TeacherHomeScreen extends StatelessWidget {
  const TeacherHomeScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const RoleHomePlaceholder(icon: Icons.co_present_outlined, children: [DeviceRequestsTile()]);
}
