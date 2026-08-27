import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';

class MpinInput extends StatefulWidget {
  const MpinInput({
    super.key,
    required this.controller,
    this.onCompleted,
    this.autofocus = false,
    this.compact = false,
  });

  final TextEditingController controller;
  final VoidCallback? onCompleted;
  final bool autofocus;
  final bool compact;

  @override
  State<MpinInput> createState() => _MpinInputState();
}

class _MpinInputState extends State<MpinInput> {
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChanged);
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openKeyboard();
      });
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChanged() => setState(() {});

  void _onTextChanged() {
    final text = widget.controller.text;
    if (text.length > 4) {
      widget.controller.text = text.substring(0, 4);
      widget.controller.selection = const TextSelection.collapsed(offset: 4);
    }
    if (text.length == 4) {
      widget.onCompleted?.call();
    }
    setState(() {});
  }

  /// Requests focus AND explicitly re-shows the keyboard. When the user
  /// dismisses the keyboard the field often keeps focus, so requestFocus()
  /// alone is a no-op and the keyboard never reopens.
  void _openKeyboard() {
    if (!_focusNode.hasFocus) {
      _focusNode.requestFocus();
    }
    SystemChannels.textInput.invokeMethod<void>('TextInput.show');
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text;
    final digits = text.split('');
    while (digits.length < 4) {
      digits.add('');
    }

    return Column(
      children: [
        // Hidden input that actually receives keystrokes.
        SizedBox(
          width: 1,
          height: 1,
          child: Opacity(
            opacity: 0,
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              keyboardType: TextInputType.number,
              maxLength: 4,
              autofocus: widget.autofocus,
              showCursor: false,
              enableSuggestions: false,
              autocorrect: false,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                counterText: '',
                border: InputBorder.none,
              ),
            ),
          ),
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _openKeyboard,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(4, (index) {
                final filled = digits[index].isNotEmpty;
                final isActive =
                    _focusNode.hasFocus && index == text.length.clamp(0, 3);
                final boxSize = widget.compact ? 52.0 : 60.0;
                final boxHeight = widget.compact ? 58.0 : 68.0;

                return AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: boxSize,
                  height: boxHeight,
                  margin: EdgeInsets.only(right: index < 3 ? 12 : 0),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: filled || isActive
                          ? AppColors.accent
                          : AppColors.border,
                      width: filled || isActive ? 2 : 1,
                    ),
                    boxShadow: [
                      if (isActive)
                        BoxShadow(
                          color: AppColors.accent.withValues(alpha: 0.18),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: filled
                      ? Container(
                          width: 14,
                          height: 14,
                          decoration: const BoxDecoration(
                            gradient: AppColors.accentGradient,
                            shape: BoxShape.circle,
                          ),
                        )
                      : null,
                );
              }),
            ),
          ),
        ),
        if (!widget.compact) ...[
          const SizedBox(height: 12),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: _focusNode.hasFocus ? 0 : 1,
            child: Text(
              'Tap the boxes to type',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textTertiary.withValues(alpha: 0.9),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
