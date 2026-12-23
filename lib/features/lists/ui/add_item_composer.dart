import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_cart/app/theme/app_tokens.dart';
import 'package:zero_cart/core/limits.dart';
import 'package:zero_cart/core/text_normalize.dart';
import 'package:zero_cart/core/ui/error_messages.dart';
import 'package:zero_cart/features/lists/add_item_notifier.dart';
import 'package:zero_cart/features/lists/lists_providers.dart';
import 'package:zero_cart/l10n/generated/app_localizations.dart';

/// Two-line add-item composer docked at the bottom of an active list (IT-1).
class AddItemComposer extends ConsumerStatefulWidget {
  const AddItemComposer({required this.listId, super.key});

  final String listId;

  @override
  ConsumerState<AddItemComposer> createState() => _AddItemComposerState();
}

class _AddItemComposerState extends ConsumerState<AddItemComposer> {
  final _name = TextEditingController();
  final _details = TextEditingController();
  final _nameFocus = FocusNode();
  final _detailsFocus = FocusNode();
  bool _submitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameFocus.addListener(_onFocusChange);
    _detailsFocus.addListener(_onFocusChange);
    _name.addListener(_onFocusChange);
    _details.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _nameFocus.removeListener(_onFocusChange);
    _detailsFocus.removeListener(_onFocusChange);
    _name.removeListener(_onFocusChange);
    _details.removeListener(_onFocusChange);
    _name.dispose();
    _details.dispose();
    _nameFocus.dispose();
    _detailsFocus.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (mounted) {
      setState(() {});
    }
  }

  bool get _canSubmit => !_submitting && _name.text.trim().isNotEmpty;

  void _clearError() {
    if (_errorText != null) {
      setState(() => _errorText = null);
    }
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    final title = normalizeTitle(_name.text);
    if (title.isEmpty) {
      return;
    }
    final description = normalizeDescription(_details.text);
    final l10n = AppLocalizations.of(context);
    final restoreDetails = _detailsFocus.hasFocus;
    setState(() {
      _errorText = null;
      _submitting = true;
    });
    try {
      final created = await ref
          .read(listsRepositoryProvider)
          .addItem(
            listId: widget.listId,
            title: title,
            description: description,
          );
      if (!mounted) {
        return;
      }
      ref
          .read(addItemNotifierProvider(widget.listId).notifier)
          .setPendingScroll(created.id);
      _name.clear();
      _details.clear();
      setState(() => _submitting = false);
      _nameFocus.requestFocus();
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _submitting = false;
        _errorText = messageFor(l10n, error);
      });
      if (restoreDetails) {
        _detailsFocus.requestFocus();
      } else {
        _nameFocus.requestFocus();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final nameStyle = textTheme.bodyLarge?.copyWith(
      fontWeight: FontWeight.w500,
      color: scheme.onSurface,
    );
    final detailsStyle = textTheme.bodyMedium?.copyWith(
      color: scheme.onSurface,
    );

    return Column(
      key: const Key('list_add_composer'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(tokens.addItemRadius),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              tokens.spacing8,
              tokens.addItemPadding,
              tokens.addItemPadding,
              tokens.addItemPadding,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ComposerRow(
                        fieldKey: const Key('list_add_title'),
                        controller: _name,
                        focusNode: _nameFocus,
                        hint: l10n.addItemHint,
                        semanticsLabel: l10n.addItemNameLabel,
                        style: nameStyle,
                        hintStyle: nameStyle?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        maxLength: maxItemTitleLength,
                        minHeight: tokens.addItemNameMinHeight,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(tokens.addItemFocusRadius),
                        ),
                        onChanged: _clearError,
                        onSubmitted: _submit,
                      ),
                      SizedBox(
                        height: tokens.addItemDivider,
                        width: double.infinity,
                        child: ColoredBox(color: scheme.outlineVariant),
                      ),
                      _ComposerRow(
                        fieldKey: const Key('list_add_description'),
                        controller: _details,
                        focusNode: _detailsFocus,
                        hint: l10n.addItemDetailsHint,
                        semanticsLabel: l10n.addItemDetailsLabel,
                        style: detailsStyle,
                        hintStyle: detailsStyle?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        maxLength: maxItemDescriptionLength,
                        minHeight: tokens.addItemDetailsMinHeight,
                        borderRadius: BorderRadius.vertical(
                          bottom: Radius.circular(tokens.addItemFocusRadius),
                        ),
                        onChanged: _clearError,
                        onSubmitted: _submit,
                      ),
                    ],
                  ),
                ),
                SizedBox(width: tokens.addItemGap),
                _AddButton(
                  enabled: _canSubmit,
                  label: l10n.addItemButtonLabel,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
        if (_errorText != null)
          Padding(
            padding: EdgeInsets.only(top: tokens.spacing4),
            child: Text(
              _errorText!,
              key: const Key('list_add_error'),
              style: textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ),
      ],
    );
  }
}

/// Fixed dock under the scrolling list. Hidden for read-only lists.
class AddItemDock extends StatelessWidget {
  const AddItemDock({required this.listId, super.key});

  final String listId;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      key: const Key('list_add_dock'),
      color: scheme.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant,
              width: tokens.addItemDivider,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          left: false,
          right: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              tokens.addItemDockPadding,
              tokens.spacing8,
              tokens.addItemDockPadding,
              tokens.addItemDockPaddingBottom,
            ),
            child: AddItemComposer(listId: listId),
          ),
        ),
      ),
    );
  }
}

class _ComposerRow extends StatelessWidget {
  const _ComposerRow({
    required this.fieldKey,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.semanticsLabel,
    required this.style,
    required this.hintStyle,
    required this.maxLength,
    required this.minHeight,
    required this.borderRadius,
    required this.onChanged,
    required this.onSubmitted,
  });

  final Key fieldKey;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final String semanticsLabel;
  final TextStyle? style;
  final TextStyle? hintStyle;
  final int maxLength;
  final double minHeight;
  final BorderRadius borderRadius;
  final VoidCallback onChanged;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final scheme = Theme.of(context).colorScheme;
    final focused = focusNode.hasFocus;
    return MergeSemantics(
      child: Semantics(
        label: semanticsLabel,
        child: Material(
          color: focused ? scheme.surfaceContainerHigh : Colors.transparent,
          borderRadius: borderRadius,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: focusNode.requestFocus,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: tokens.spacing8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextField(
                    key: fieldKey,
                    controller: controller,
                    focusNode: focusNode,
                    maxLines: 1,
                    maxLength: maxLength,
                    textInputAction: TextInputAction.done,
                    style: style,
                    cursorColor: scheme.primary,
                    decoration: InputDecoration(
                      hintText: hint,
                      hintStyle: hintStyle,
                      counterText: '',
                      isCollapsed: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                    ),
                    onChanged: (_) => onChanged(),
                    onSubmitted: (_) => onSubmitted(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({
    required this.enabled,
    required this.label,
    required this.onPressed,
  });

  final bool enabled;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final scheme = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: SizedBox(
          key: const Key('list_add_button'),
          width: tokens.addItemButtonSize,
          height: tokens.addItemButtonSize,
          child: Material(
            color: enabled ? scheme.primary : scheme.secondaryContainer,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: enabled ? onPressed : null,
              child: ExcludeSemantics(
                child: Icon(
                  Icons.add_rounded,
                  color: enabled ? scheme.onPrimary : scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
