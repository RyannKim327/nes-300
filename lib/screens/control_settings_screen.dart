import 'package:flutter/material.dart';

import '../data/control_settings.dart';
import '../data/screen_orientation.dart';
import '../widgets/feedback_dialog.dart';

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
          body: OrientationBuilder(
            builder: (context, orientation) {
              settings.updateLayoutOrientation(orientation);
              return ListView(
                children: [
                  const _SectionHeader('Default screen orientation'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SegmentedButton<ScreenOrientation>(
                      segments: const [
                        ButtonSegment<ScreenOrientation>(
                          value: ScreenOrientation.auto,
                          label: Text('Auto'),
                          icon: Icon(Icons.screen_rotation),
                        ),
                        ButtonSegment<ScreenOrientation>(
                          value: ScreenOrientation.landscape,
                          label: Text('Landscape'),
                          icon: Icon(Icons.stay_current_landscape),
                        ),
                        ButtonSegment<ScreenOrientation>(
                          value: ScreenOrientation.portrait,
                          label: Text('Portrait'),
                          icon: Icon(Icons.stay_current_portrait),
                        ),
                      ],
                      selected: {settings.screenOrientation},
                      onSelectionChanged: (selection) =>
                          settings.setScreenOrientation(selection.first),
                    ),
                  ),
                  const Divider(),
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
                    subtitle:
                        'Start hidden; tap the game screen to show controls',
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
                  const _SectionHeader('Control size and layout'),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Text(
                      'Layout is saved separately for portrait and landscape. Open this from the game screen to edit the current orientation, or drag controls in-game while holding the device that way.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  _ScaleTile(
                    icon: Icons.gamepad,
                    title: 'Direction pad',
                    value: settings.navScale,
                    onChanged: settings.setNavScale,
                    onChangeEnd: () => settings.savePositions(),
                  ),
                  _ScaleTile(
                    icon: Icons.sports_esports,
                    title: 'A / B buttons',
                    value: settings.actionScale,
                    onChanged: settings.setActionScale,
                    onChangeEnd: () => settings.savePositions(),
                  ),
                  _ScaleTile(
                    icon: Icons.radio_button_checked,
                    title: 'Select / Start',
                    value: settings.selectStartScale,
                    onChanged: settings.setSelectStartScale,
                    onChangeEnd: () => settings.savePositions(),
                  ),
                  _ScaleTile(
                    icon: Icons.bolt,
                    title: 'Turbo keys',
                    value: settings.turboScale,
                    onChanged: settings.setTurboScale,
                    onChangeEnd: () => settings.savePositions(),
                  ),
                  const Divider(),
                  const _SectionHeader('Button spacing'),
                  _GapTile(
                    icon: Icons.horizontal_rule,
                    title: 'A / B gap',
                    value: settings.actionGap,
                    onChanged: settings.setActionGap,
                    onChangeEnd: () => settings.savePositions(),
                  ),
                  _GapTile(
                    icon: Icons.horizontal_rule,
                    title: 'SELECT / START gap',
                    value: settings.selectStartGap,
                    onChanged: settings.setSelectStartGap,
                    onChangeEnd: () => settings.savePositions(),
                  ),
                  _GapTile(
                    icon: Icons.horizontal_rule,
                    title: 'Turbo A / B gap',
                    value: settings.turboGap,
                    onChanged: settings.setTurboGap,
                    onChangeEnd: () => settings.savePositions(),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.center_focus_strong),
                    title: const Text('Reset layout'),
                    subtitle: Text(
                      'Restore default positions and sizes for ${settings.isPortraitLayout ? 'portrait' : 'landscape'}',
                    ),
                    onTap: () => settings.resetPositions(),
                  ),
                  ListTile(
                    leading: const Icon(Icons.feedback_outlined),
                    title: const Text('Send feedback'),
                    subtitle: const Text('Share your experience with NES300'),
                    onTap: () => showFeedbackDialog(context),
                  ),
                  if (allowLayoutEdit)
                    ListTile(
                      leading: const Icon(Icons.open_with),
                      title: const Text('Move controls'),
                      subtitle: const Text(
                        'Drag to move and pinch to resize in the preview',
                      ),
                      onTap: () => Navigator.of(context).pop(true),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _ScaleTile extends StatelessWidget {
  const _ScaleTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final IconData icon;
  final String title;
  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback onChangeEnd;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Row(
        children: [
          Expanded(child: Text(title)),
          Text('${(value * 100).round()}%'),
        ],
      ),
      subtitle: Slider(
        value: value,
        min: ControlSettings.minControlScale,
        max: ControlSettings.maxControlScale,
        divisions: 28,
        label: '${(value * 100).round()}%',
        onChanged: onChanged,
        onChangeEnd: (_) => onChangeEnd(),
      ),
    );
  }
}

class _GapTile extends StatelessWidget {
  const _GapTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final IconData icon;
  final String title;
  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback onChangeEnd;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Row(
        children: [
          Expanded(child: Text(title)),
          Text('${value.round()} px'),
        ],
      ),
      subtitle: Slider(
        value: value,
        min: ControlSettings.minButtonGap,
        max: ControlSettings.maxButtonGap,
        divisions: (ControlSettings.maxButtonGap - ControlSettings.minButtonGap)
            .round(),
        label: '${value.round()} px',
        onChanged: onChanged,
        onChangeEnd: (_) => onChangeEnd(),
      ),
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
