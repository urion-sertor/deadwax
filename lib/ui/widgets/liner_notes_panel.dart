import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../theme/deadwax_tokens.dart';
import 'smooth_scroll_area.dart';

/// Archival Liner Notes reader rendering extracted plain text from `.rtf`,
/// `.md`, and `.txt` album documents (`SPEC.md` Rule 6).
class LinerNotesPanel extends StatefulWidget {
  const LinerNotesPanel({
    required this.linerNotes,
    required this.albumTitle,
    required this.tokens,
    required this.strings,
    super.key,
  });

  final List<LinerNote> linerNotes;
  final String? albumTitle;
  final DeadwaxTokens tokens;
  final AppStrings strings;

  @override
  State<LinerNotesPanel> createState() => _LinerNotesPanelState();
}

class _LinerNotesPanelState extends State<LinerNotesPanel> {
  final SmoothDesktopScrollController _scrollController =
      SmoothDesktopScrollController();
  int _selectedIndex = 0;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant LinerNotesPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedIndex >= widget.linerNotes.length) {
      _selectedIndex = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final DeadwaxTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;

    if (widget.linerNotes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  strings.noLinerNotesTitle,
                  style: tokens.display(size: 20, weight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(
                  strings.noLinerNotesBody,
                  style: tokens.ui(
                    size: 13,
                    color: tokens.inkSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final int safeIndex = _selectedIndex.clamp(0, widget.linerNotes.length - 1);
    final LinerNote activeNote = widget.linerNotes[safeIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: tokens.borderHairline),
            ),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (widget.linerNotes.length == 1)
                Text(
                  '${activeNote.title.toUpperCase()} · ${activeNote.format.extension.toUpperCase()}',
                  style: tokens.mono(
                    size: 11,
                    weight: FontWeight.w600,
                    color: tokens.inkPrimary,
                    letterSpacing: 0.9,
                  ),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (int i = 0; i < widget.linerNotes.length; i++)
                      InkWell(
                        mouseCursor: SystemMouseCursors.click,
                        onTap: () => setState(() => _selectedIndex = i),
                        borderRadius: const BorderRadius.all(
                          Radius.circular(2),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: i == safeIndex
                                ? tokens.accentPrimary
                                : tokens.bgSurface,
                            border: Border.all(
                              color: i == safeIndex
                                  ? tokens.accentPrimary
                                  : tokens.borderHairline,
                            ),
                            borderRadius: const BorderRadius.all(
                              Radius.circular(2),
                            ),
                          ),
                          child: Text(
                            '${widget.linerNotes[i].title} · ${widget.linerNotes[i].format.extension.toUpperCase()}',
                            style: tokens.mono(
                              size: 10,
                              weight: i == safeIndex
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: i == safeIndex
                                  ? tokens.accentInverse
                                  : tokens.inkSecondary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              if (widget.albumTitle != null && widget.albumTitle!.isNotEmpty)
                Text(
                  widget.albumTitle!.toUpperCase(),
                  style: tokens.mono(
                    size: 10,
                    color: tokens.inkMuted,
                    letterSpacing: 0.8,
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: SelectableText(
                activeNote.plainText,
                style: tokens.ui(
                  size: 15,
                  color: tokens.inkPrimary,
                  height: 1.72,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
