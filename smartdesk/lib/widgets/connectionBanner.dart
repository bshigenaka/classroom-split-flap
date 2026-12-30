import 'package:flutter/material.dart';

import '../Functions/displayLink.dart';

/// Covers the bottom of the main screen while the display can't be reached.
class ConnectionBanner extends StatelessWidget {
  const ConnectionBanner({Key? key}) : super(key: key);

  Future<void> _choosePort(BuildContext context) async {
    final link = DisplayLink.instance;
    final ports = link.availablePorts();
    final chosen = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Choose the display port'),
        children: [
          if (ports.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Text('No ports found. Check that the cable is plugged in.'),
            ),
          for (final port in ports)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(port),
              child: Text(port),
            ),
        ],
      ),
    );
    if (chosen == null) return;
    final problem = await link.connect(chosen);
    if (problem == null || !context.mounted) return;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Display not connected'),
        content: Text(problem),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.black),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final link = DisplayLink.instance;
    return AnimatedBuilder(
      animation: link,
      builder: (context, _) {
        final stuck = link.stuckFlap;
        if (link.state == LinkState.connected && stuck == null) {
          return const SizedBox.shrink();
        }
        final connecting = link.state == LinkState.connecting;
        return Material(
          color: const Color(0xFFB3261E),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                const Icon(Icons.usb_off, color: Colors.white),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    stuck != null
                        ? 'Flap $stuck from the left did not stop moving. If the display is wrong or stuck, turn it off and on again.'
                        : connecting
                        ? 'Connecting to the display on ${link.portName}...'
                        : 'Display disconnected. Check the cable. It will reconnect by itself.',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: connecting ? null : () => _choosePort(context),
                  child: const Text('CHANGE PORT'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
