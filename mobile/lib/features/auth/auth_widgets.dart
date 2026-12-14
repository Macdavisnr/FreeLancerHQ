import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

// Pieces shared by sign-up and "forgot password": both go details -> 6-digit code -> password.

/// White page with a back button, a title and the step dots, scrolling above the keyboard.
class AuthPage extends StatelessWidget {
  const AuthPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.steps,
    required this.current,
    required this.children,
  });

  final String title;
  final Widget subtitle;
  final List<String> steps;
  final int current;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(backgroundColor: AppColors.surface, surfaceTintColor: Colors.transparent),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4)),
              const SizedBox(height: 8),
              DefaultTextStyle.merge(style: text.bodyLarge?.copyWith(color: AppColors.muted, height: 1.4), child: subtitle),
              const SizedBox(height: 20),
              StepDots(steps: steps, current: current),
              const SizedBox(height: 24),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// "✓ — 2 Verify — 3": done steps ticked, the current one named, all in brand colour up to here.
class StepDots extends StatelessWidget {
  const StepDots({super.key, required this.steps, required this.current});
  final List<String> steps;
  final int current;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step ${current + 1} of ${steps.length}: ${steps[current]}',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  color: i <= current ? AppColors.primary : AppColors.line,
                ),
              ),
            _Dot(number: i + 1, label: steps[i], done: i < current, active: i == current),
          ],
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.number, required this.label, required this.done, required this.active});
  final int number;
  final String label;
  final bool done;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final on = done || active;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: on ? AppColors.primary : AppColors.line, shape: BoxShape.circle),
          child: done
              ? const Icon(LucideIcons.check, size: 15, color: Colors.white)
              : Text('$number',
                  style: TextStyle(color: on ? Colors.white : AppColors.muted, fontWeight: FontWeight.w800, fontSize: 13)),
        ),
        // Only the current step is named, so three steps fit a small phone at large text sizes.
        if (active) ...[
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700, fontSize: 13)),
        ],
      ],
    );
  }
}

/// One box for the 6-digit code. iOS offers the code from Mail/Messages above the keyboard.
/// Calls [onCompleted] as soon as the sixth digit is in, like the web app.
class CodeField extends StatelessWidget {
  const CodeField({super.key, required this.controller, required this.onCompleted, this.enabled = true, this.hasError = false});

  static const length = 6;
  final TextEditingController controller;
  final ValueChanged<String> onCompleted;
  final bool enabled;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      autofocus: true,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(length)],
      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 12, color: AppColors.ink),
      decoration: InputDecoration(
        hintText: '••••••',
        hintStyle: const TextStyle(letterSpacing: 12, color: AppColors.hint),
        enabledBorder: hasError
            ? OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.red, width: 1.5))
            : null,
      ),
      onChanged: (v) {
        if (v.length == length) onCompleted(v);
      },
    );
  }
}

/// Amber box shown only in development, when no email provider is set up and the API hands
/// the code back instead of sending it.
class DevCodeNotice extends StatelessWidget {
  const DevCodeNotice(this.code, {super.key});
  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.amberSoft, borderRadius: BorderRadius.circular(12)),
      child: Text.rich(
        TextSpan(
          style: const TextStyle(color: AppColors.amber, height: 1.4),
          children: [
            const TextSpan(text: 'Development mode: ', style: TextStyle(fontWeight: FontWeight.w800)),
            const TextSpan(text: 'no email provider is set up, so nothing was really sent. Your code is '),
            TextSpan(text: code, style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2)),
            const TextSpan(text: '.'),
          ],
        ),
      ),
    );
  }
}

/// "Didn't get it? Resend code in 24s", counting down, then a "Resend code" button.
class ResendCode extends StatefulWidget {
  const ResendCode({super.key, required this.availableAt, required this.onResend, this.busy = false});
  final DateTime availableAt;
  final VoidCallback onResend;
  final bool busy;

  @override
  State<ResendCode> createState() => _ResendCodeState();
}

class _ResendCodeState extends State<ResendCode> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(ResendCode old) {
    super.didUpdateWidget(old);
    if (old.availableAt != widget.availableAt) _start(); // a new code was sent: count down again
  }

  /// Ticks once a second while counting down, and stops at zero.
  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!clock.now().isBefore(widget.availableAt)) timer.cancel();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = (widget.availableAt.difference(clock.now()).inMilliseconds / 1000).ceil();
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text("Didn't get it? ", style: TextStyle(color: AppColors.muted)),
        if (seconds > 0)
          Text('Resend code in ${seconds}s', style: const TextStyle(color: AppColors.muted))
        else
          TextButton(
            onPressed: widget.busy ? null : widget.onResend,
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
            child: const Text('Resend code', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
      ],
    );
  }
}

/// New password + confirm, each with show/hide. Validated by the surrounding Form.
class NewPasswordFields extends StatefulWidget {
  const NewPasswordFields({super.key, required this.password, required this.confirm, required this.onSubmitted});
  final TextEditingController password;
  final TextEditingController confirm;
  final VoidCallback onSubmitted;

  @override
  State<NewPasswordFields> createState() => _NewPasswordFieldsState();
}

class _NewPasswordFieldsState extends State<NewPasswordFields> {
  bool _show = false;

  @override
  Widget build(BuildContext context) {
    final toggle = IconButton(
      tooltip: _show ? 'Hide password' : 'Show password',
      icon: Icon(_show ? LucideIcons.eyeOff : LucideIcons.eye, color: AppColors.muted),
      onPressed: () => setState(() => _show = !_show),
    );
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FieldLabel('Password'),
          TextFormField(
            controller: widget.password,
            obscureText: !_show,
            autofocus: true,
            autofillHints: const [AutofillHints.newPassword],
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(hintText: 'At least 8 characters', suffixIcon: toggle),
            validator: (v) => (v == null || v.length < 8) ? 'Password must be at least 8 characters.' : null,
          ),
          const SizedBox(height: 18),
          const FieldLabel('Confirm password'),
          TextFormField(
            controller: widget.confirm,
            obscureText: !_show,
            autofillHints: const [AutofillHints.newPassword],
            decoration: const InputDecoration(hintText: 'Type your password again'),
            validator: (v) => v != widget.password.text ? 'Passwords do not match.' : null,
            onFieldSubmitted: (_) => widget.onSubmitted(),
          ),
        ],
      ),
    );
  }
}

/// The full-width primary button with a spinner and "…ing" label while busy.
class BusyButton extends StatelessWidget {
  const BusyButton({super.key, required this.label, required this.busyLabel, required this.busy, required this.onPressed});
  final String label;
  final String busyLabel;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      child: busy
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)),
                const SizedBox(width: 10),
                Flexible(child: Text(busyLabel, overflow: TextOverflow.ellipsis)),
              ],
            )
          : Text(label),
    );
  }
}
