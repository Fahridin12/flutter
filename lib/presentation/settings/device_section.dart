import 'package:flutter/material.dart';

import '../../core/di/injection.dart';
import '../../core/l10n/app_strings.dart';
import '../../data/services/crash_reporter.dart';
import '../../data/services/device_channel.dart';

/// Неделя 11: данные, полученные через собственный Platform Channel.
class DeviceInfoSection extends StatefulWidget {
  const DeviceInfoSection({super.key, this.channel});

  final DeviceChannel? channel;

  @override
  State<DeviceInfoSection> createState() => _DeviceInfoSectionState();
}

class _DeviceInfoSectionState extends State<DeviceInfoSection> {
  late final DeviceChannel _channel = widget.channel ?? getIt<DeviceChannel>();
  late Future<(DeviceInfo?, int?)> _future = _load();

  Future<(DeviceInfo?, int?)> _load() async =>
      (await _channel.getDeviceInfo(), await _channel.getBatteryLevel());

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(s.deviceInfo, style: theme.textTheme.titleSmall)),
            if (_channel.isSupported)
              IconButton(
                tooltip: s.retry,
                icon: const Icon(Icons.refresh),
                onPressed: () => setState(() => _future = _load()),
              ),
          ],
        ),
        if (!_channel.isSupported)
          Text(s.platformChannelUnavailable, style: TextStyle(color: theme.colorScheme.outline))
        else
          FutureBuilder<(DeviceInfo?, int?)>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              final (info, battery) = snapshot.data ?? (null, null);
              return Column(
                children: [
                  _InfoTile(Icons.smartphone, s.deviceModel, info?.deviceName ?? '—'),
                  _InfoTile(Icons.android, s.osPlatform, info?.platformLabel ?? '—'),
                  _InfoTile(Icons.info_outline, s.appVersion, info?.appVersion ?? '—'),
                  _InfoTile(
                    Icons.battery_std,
                    s.batteryLevel,
                    battery == null ? '—' : '$battery%',
                  ),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile(this.icon, this.title, this.value);

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      trailing: Text(value, style: Theme.of(context).textTheme.bodyMedium),
    );
  }
}

/// Неделя 14: проверка отправки отчёта в Firebase Crashlytics.
class CrashlyticsSection extends StatelessWidget {
  const CrashlyticsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final reporter = getIt<CrashReporter>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.diagnostics, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        if (!reporter.isEnabled)
          Text(s.crashlyticsDisabled,
              style: TextStyle(color: Theme.of(context).colorScheme.outline))
        else
          OutlinedButton.icon(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final ok = await reporter.sendTestReport();
              messenger.showSnackBar(
                SnackBar(content: Text(ok ? s.testErrorSent : s.crashlyticsDisabled)),
              );
            },
            icon: const Icon(Icons.bug_report_outlined),
            label: Text(s.sendTestError),
          ),
      ],
    );
  }
}
