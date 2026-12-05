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
                title: const Text('Turbo keys'),
                subtitle: const Text('Show rapid-fire A and B buttons'),
                value: settings.showTurbo,
                onChanged: (value) => settings.setShowTurbo(value),
              ),
              const Divider(),
              const _SectionHeader('Control visibility'),
              _VisibilityTile(
                icon: Icons.visibility,
                title: 'Always show',
                subtitle: 'Keep the controls on screen at all times',
                value: ControlsVisibility.show,
                selected: settings.visibility,
                onSelected: settings.setVisibility,
              ),
              _VisibilityTile(
                icon: Icons.timer_outlined,
                title: 'Auto hide',
                subtitle: 'Controls fade away after a few seconds',
                value: ControlsVisibility.autoHide,
                selected: settings.visibility,
                onSelected: settings.setVisibility,
              ),
              _VisibilityTile(
                icon: Icons.visibility_off,
                title: 'Hidden',
                subtitle: 'Start hidden; tap the game screen to show controls',
                value: ControlsVisibility.hidden,
                selected: settings.visibility,
                onSelected: settings.setVisibility,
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
                  subtitle: const Text(
                    'Drag each control group in the game screen',
                  ),
                  onTap: () => Navigator.of(context).pop(true),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _VisibilityTile extends StatelessWidget {
  const _VisibilityTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.selected,
    required this.onSelected,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final ControlsVisibility value;
  final ControlsVisibility selected;
  final void Function(ControlsVisibility) onSelected;

  @override
  Widget build(BuildContext context) {
    final isSelected = value == selected;
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(icon, color: isSelected ? scheme.primary : null),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Icon(
        isSelected ? Icons.check_circle : Icons.circle_outlined,
        color: isSelected ? scheme.primary : null,
      ),
      onTap: () => onSelected(value),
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
