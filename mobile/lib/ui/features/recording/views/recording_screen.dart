import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../data/services/export_service.dart';
import '../../../../data/services/segmented_recorder_service.dart';
import '../../../../domain/models/recording.dart';
import '../../../core/app_controller.dart';
import '../../../core/design_tokens.dart';
import '../../../core/island_widgets.dart';

class RecordingScreen extends StatefulWidget {
  const RecordingScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends State<RecordingScreen> {
  String? _inlineToast;
  bool _starting = false;
  String? _startError;

  @override
  void initState() {
    super.initState();
    _ensureStarted();
  }

  Future<void> _ensureStarted() async {
    if (widget.controller.recorder.snapshot.isActive) return;
    setState(() {
      _starting = true;
      _startError = null;
    });
    try {
      await widget.controller.startRecording();
      if (mounted) setState(() => _starting = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _starting = false;
          _startError = e.toString();
        });
      }
    }
  }

  Future<void> _handleAddBookmark() async {
    HapticFeedback.mediumImpact();
    final bm = await widget.controller.recorder.addBookmark();
    if (!mounted || bm == null) return;
    final msg = '已打点 ${ExportService.formatClock(bm.offsetMs)}';
    setState(() => _inlineToast = msg);
    Future<void>.delayed(const Duration(milliseconds: 1600), () {
      if (mounted && _inlineToast == msg) {
        setState(() => _inlineToast = null);
      }
    });
  }

  Future<void> _editBookmarkNote(Bookmark bm) async {
    final tc = TextEditingController(text: bm.label);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('备注 · ${ExportService.formatClock(bm.offsetMs)}'),
        content: TextField(
          controller: tc,
          autofocus: true,
          decoration: const InputDecoration(hintText: '一句话标记重点'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: EchoColors.islandSurface,
            ),
            onPressed: () => Navigator.pop(ctx, tc.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    tc.dispose();
    if (updated != null && updated.isNotEmpty) {
      await widget.controller.recorder.updateBookmarkLabel(bm.id, updated);
    }
  }

  Future<void> _editTitle(String currentTitle) async {
    final tc = TextEditingController(text: currentTitle);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('修改标题'),
        content: TextField(controller: tc, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: EchoColors.islandSurface,
            ),
            onPressed: () => Navigator.pop(ctx, tc.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    tc.dispose();
    if (updated != null && updated.isNotEmpty) {
      await widget.controller.recorder.updateTitle(updated);
    }
  }

  Future<void> _handleStop() async {
    HapticFeedback.heavyImpact();
    final recorder = widget.controller.recorder;
    if (recorder.snapshot.elapsedMs >= 10000) {
      final confirm = await showModalBottomSheet<bool>(
        context: context,
        backgroundColor: EchoColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(EchoMetrics.radiusCard),
          ),
        ),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: EchoColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('完成录音？', style: EchoTextStyles.cardTitle),
                const SizedBox(height: 4),
                ValueListenableBuilder<int>(
                  valueListenable: recorder.elapsedMsNotifier,
                  builder: (_, ms, _) => Text(
                    '时长 ${ExportService.formatFullClock(ms)} · ${recorder.snapshot.segmentCount} 段已保护',
                    style: EchoTextStyles.tabularCaption,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('继续'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: EchoColors.statusRecording,
                        ),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('保存'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      if (confirm != true) return;
    }

    final savedId = await widget.controller.finishRecording();
    if (!mounted) return;
    Navigator.of(context).pop(savedId);
  }

  @override
  Widget build(BuildContext context) {
    final recorder = widget.controller.recorder;
    return ListenableBuilder(
      listenable: recorder,
      builder: (context, _) {
        final snap = recorder.snapshot;
        final isRecording = snap.state == RecorderSessionState.recording;
        final isInterrupted = snap.state == RecorderSessionState.interrupted;
        final formatLabel =
            snap.format == RecordingFormat.wav16k ? 'WAV 16k' : 'M4A';

        return Scaffold(
          backgroundColor: EchoColors.background,
          body: SafeArea(
            child: Column(
              children: [
                // Self-explanatory top bar: "收起" (minimizes to background) · Segment pill · Rename
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: EchoColors.surface,
                            borderRadius: BorderRadius.circular(
                              EchoMetrics.radiusPill,
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 20,
                                color: EchoColors.text,
                              ),
                              SizedBox(width: 2),
                              Text(
                                '收起',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: EchoColors.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        height: 32,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: EchoColors.surface,
                          borderRadius: BorderRadius.circular(
                            EchoMetrics.radiusPill,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: EchoColors.statusSynced,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '第 ${snap.segmentCount} 段',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: EchoColors.text,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        tooltip: '改标题',
                        onPressed: () => _editTitle(snap.title),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      EchoMetrics.screenGutter,
                      4,
                      EchoMetrics.screenGutter,
                      24,
                    ),
                    child: Column(
                      children: [
                        // PURE-BLACK OBSIDIAN RECORDING ISLAND
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: EchoColors.islandSurface,
                            borderRadius: BorderRadius.circular(
                              EchoMetrics.radiusIsland,
                            ),
                            boxShadow: EchoMetrics.islandShadow,
                          ),
                          child: Column(
                            children: [
                              SizedBox(
                                height: 24,
                                child: Center(
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 180),
                                    child: _inlineToast != null
                                        ? Container(
                                            key: ValueKey(_inlineToast),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: EchoColors.islandBtnBookmarkBg,
                                              borderRadius: BorderRadius.circular(
                                                EchoMetrics.radiusPill,
                                              ),
                                            ),
                                            child: Text(
                                              _inlineToast!,
                                              style: const TextStyle(
                                                color: EchoColors
                                                    .islandBtnBookmarkFg,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          )
                                        : GestureDetector(
                                            key: const ValueKey('rec_title'),
                                            onTap: () => _editTitle(snap.title),
                                            child: Text(
                                              _starting
                                                  ? '正在启动麦克风…'
                                                  : (snap.title.isEmpty
                                                        ? '新录音'
                                                        : snap.title),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: EchoColors.islandTextMuted,
                                                fontSize: 15,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                  ),
                                ),
                              ),

                              if (_startError != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  _startError!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: EchoColors.islandBtnStopFg,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ] else if (isInterrupted &&
                                  snap.statusBanner != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  snap.statusBanner!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: EchoColors.islandBtnBookmarkFg,
                                    fontSize: 12,
                                  ),
                                ),
                              ],

                              const SizedBox(height: 24),

                              // Focal row: localized ValueListenableBuilders (0 full-screen rebuilds!)
                              Row(
                                children: [
                                  BreathingRecordDot(
                                    active: isRecording,
                                    size: 12,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: ValueListenableBuilder<int>(
                                        valueListenable:
                                            recorder.elapsedMsNotifier,
                                        builder: (_, ms, _) => Text(
                                          ExportService.formatFullClock(ms),
                                          style: EchoTextStyles.islandTimer,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  ValueListenableBuilder<double>(
                                    valueListenable: recorder.levelNotifier,
                                    builder: (_, level, _) {
                                      final db = recorder.dbNotifier.value.round();
                                      final label = !isRecording
                                          ? '暂停'
                                          : (db <= -54 ? '静音' : '${db}dB');
                                      return PrecisionLevelGauge(
                                        level: level,
                                        isActive: isRecording,
                                        centerLabel: label,
                                      );
                                    },
                                  ),
                                ],
                              ),

                              const SizedBox(height: 22),
                              const Divider(
                                height: 1,
                                thickness: 1,
                                color: EchoColors.islandDivider,
                              ),
                              const SizedBox(height: 18),

                              // 3 uniformly labeled circular buttons
                              Row(
                                children: [
                                  IslandTintedCircleButton(
                                    icon: isRecording
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    iconSize: 20,
                                    microLabel: isRecording ? '暂停' : '继续',
                                    semanticLabel:
                                        isRecording ? '暂停录音' : '继续录音',
                                    variant: IslandCircleVariant.neutral,
                                    enabled: !_starting && snap.isActive,
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      if (isRecording) {
                                        recorder.pause();
                                      } else {
                                        recorder.resume();
                                      }
                                    },
                                  ),
                                  const SizedBox(width: 14),
                                  IslandTintedCircleButton(
                                    icon: Icons.bookmark_rounded,
                                    iconSize: 20,
                                    microLabel: '打点',
                                    semanticLabel: '标记重点',
                                    variant: IslandCircleVariant.bookmark,
                                    enabled: !_starting && snap.isActive,
                                    onTap: _handleAddBookmark,
                                  ),
                                  const SizedBox(width: 14),
                                  IslandTintedCircleButton(
                                    icon: Icons.stop_rounded,
                                    iconSize: 20,
                                    microLabel: '完成',
                                    semanticLabel: '完成保存',
                                    variant: IslandCircleVariant.stop,
                                    enabled: !_starting && snap.isActive,
                                    onTap: _handleStop,
                                  ),
                                  const Spacer(),
                                  Text(
                                    formatLabel,
                                    style: const TextStyle(
                                      color: EchoColors.islandTextMuted,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Minimal Bookmarks Card
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: EchoColors.surface,
                            borderRadius: BorderRadius.circular(
                              EchoMetrics.radiusCard,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.bookmark_rounded,
                                    size: 17,
                                    color: EchoColors.statusBookmark,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '重点打点 · ${snap.bookmarks.length}',
                                    style: EchoTextStyles.cardTitle,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              if (snap.bookmarks.isEmpty)
                                const Text(
                                  '点击「打点」随时标记重点时刻',
                                  style: EchoTextStyles.caption,
                                )
                              else
                                for (var i = 0; i < snap.bookmarks.length; i++) ...[
                                  if (i > 0)
                                    const Divider(
                                      height: 16,
                                      thickness: 0.6,
                                      color: EchoColors.border,
                                    ),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () =>
                                        _editBookmarkNote(snap.bookmarks[i]),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 3,
                                      ),
                                      child: Row(
                                        children: [
                                          Text(
                                            ExportService.formatClock(
                                              snap.bookmarks[i].offsetMs,
                                            ),
                                            style: EchoTextStyles.tabularCaption,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              snap.bookmarks[i].label,
                                              style: const TextStyle(
                                                fontSize: 14.5,
                                                color: EchoColors.text,
                                              ),
                                            ),
                                          ),
                                          const Icon(
                                            Icons.edit_outlined,
                                            size: 15,
                                            color: EchoColors.textSubtle,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
