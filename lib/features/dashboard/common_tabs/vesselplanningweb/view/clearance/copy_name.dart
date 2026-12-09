import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/theme/status_tone.dart';

/// A name that is copied with one tap (owner 2026-11-24: vessel names on Cargo Clearance are pasted into WhatsApp,
/// mails and the port's site). The small copy mark turns into a tick for a moment, so it also shows inside a
/// bottom sheet where a snack bar would be hidden. Copy only: the job is not changed.
class CopyName extends StatefulWidget {
  const CopyName({super.key, required this.copy, required this.label, this.style});

  /// The text put on the clipboard (the vessel's name alone).
  final String copy;

  /// The text shown; may say more than what is copied ("Offload from · MSC ANNA").
  final String label;
  final TextStyle? style;

  @override
  State<CopyName> createState() => _CopyNameState();
}

class _CopyNameState extends State<CopyName> {
  bool _copied = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.copy.trim()));
    if (!mounted) return;
    setState(() => _copied = true);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Text(widget.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: widget.style);
    if (widget.copy.trim().isEmpty) return text;
    final mc = context.mc;
    return Semantics(
      button: true,
      label: _copied ? '${widget.copy} copied' : 'Copy ${widget.copy}',
      excludeSemantics: true,
      child: InkWell(
        onTap: _copy,
        borderRadius: BorderRadius.circular(4),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: text),
          const SizedBox(width: 6),
          Icon(_copied ? Icons.check_rounded : Icons.copy_rounded,
              size: 14, color: _copied ? mc.toneFg(StatusTone.success) : mc.faint),
        ]),
      ),
    );
  }
}
