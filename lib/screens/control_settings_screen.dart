import 'package:flutter/material.dart';

import '../data/control_settings.dart';

class ControlSettingsScreen extends StatelessWidget {
  const ControlSettingsScreen({super.key, this.allowLayoutEdit = false});

  final bool allowLayoutEdit;

  @override
  Widget build(BuildContext context) {
    final settings = ControlSettings.instance;
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: const Text('Controls')),
          body: ListView(
            children: [
              const _SectionHeader('On-screen buttons'),
              SwitchListTile(
                title: const Text('Turbo A button'),
                subtitle: const Text('Rapid-fire A while held'),
                value: settings.showTurboA,
                onChanged: (value) => settings.setShowTurboA(value),
              ),
              SwitchListTile(
                title: const Text('Turbo B button'),
                subtitle: const Text('Rapid-fire B while held'),
                value: settings.showTurboB,
                onChanged: (value) => settings.setShowTurboB(value),
              ),
              const Divider(),
              const _SectionHeader('Direction control'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<DpadStyle>(
                  segments: const [
                    ButtonSegment<DpadStyle>(
                      value: DpadStyle.cross,
                      label: Text('Cross (+)'),
                      icon: Icon(Icons.add),
                    ),
                    ButtonSegment<DpadStyle>(
                      value: DpadStyle.analog,
                      label: Text('Analog'),
                      icon: Icon(Icons.circle_outlined),
                    ),
                  ],
                  selected: {settings.dpadStyle},
                  onSelectionChanged: (selection) =>
                      settings.setDpadStyle(selection.first),
                ),
              ),
              const Divider(),
              const _SectionHeader('Layout'),
              ListTile(
                leading: const Icon(Icons.center_focus_strong),
                title: const Text('Reset control positions'),
                onTap: () => settings.resetPositions(),
              ),
              if (allowLayoutEdit)
                ListTile(
                  leading: const Icon(Icons.open_with),
                  title: const Text('Move controls'),
                  subtitle: const Text('Drag the pads in the game screen'),
                  onTap: () => Navigator.of(context).pop(true),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}
