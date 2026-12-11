import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../../data/services/export_service.dart';
import '../../../../domain/models/recording.dart';
import '../../../core/app_controller.dart';
import '../../../core/design_tokens.dart';
import '../../../core/island_widgets.dart';
import '../../detail/views/detail_screen.dart';
import '../../recording/views/recording_screen.dart';
import '../../settings/views/settings_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openRecordingScreen() async {
    HapticFeedback.mediumImpact();
    final finishedId = await Navigator.of(context).push<String?>(
      PageRouteBuilder<String?>(
        transitionDuration: const Duration(milliseconds: 240),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (_, _, _) => RecordingScreen(controller: widget.controller),
        transitionsBuilder: (context, animation, _, child) {
          if (MediaQuery.of(context).disableAnimations) return child;
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
    if (finishedId != null && mounted) {
      await _openDetail(finishedId);
    }
  }

  Future<void> _openDetail(String recordingId) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => DetailScreen(
          controller: widget.controller,
          recordingId: recordingId,
        ),
      ),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(controller: widget.controller),
      ),
    );
  }

  Future<void> _showCardActions(Recording rec) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: EchoColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(EchoMetrics.radiusCard),
        ),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: EchoColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('重命名'),
              onTap: () {
                Navigator.pop(ctx);
                _showRenameDialog(rec);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline,
                color: EchoColors.statusError,
              ),
              title: const Text(
                '删除',
                style: TextStyle(color: EchoColors.statusError),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (dCtx) => AlertDialog(
                    title: const Text('删除录音？'),
                    content: Text('「${rec.title}」删除后不可恢复。'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dCtx, false),
                        child: const Text('取消'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: EchoColors.statusError,
                        ),
                        onPressed: () => Navigator.pop(dCtx, true),
                        child: const Text('删除'),
                      ),
                    ],
                  ),
                );
                if (ok == true) {
                  await widget.controller.deleteRecording(rec.id);
                }
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _showRenameDialog(Recording rec) async {
    final tc = TextEditingController(text: rec.title);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重命名'),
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
      await widget.controller.renameRecording(rec.id, updated);
    }
  }

  Map<String, List<Recording>> _groupByDate(List<Recording> items) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekStart = todayStart.subtract(const Duration(days: 7));
    final today = <Recording>[];
    final week = <Recording>[];
    final earlier = <Recording>[];
    for (final rec in items) {
      if (!rec.createdAt.isBefore(todayStart)) {
        today.add(rec);
      } else if (!rec.createdAt.isBefore(weekStart)) {
        week.add(rec);
      } else {
        earlier.add(rec);
      }
    }
    return {
      if (today.isNotEmpty) '今天': today,
      if (week.isNotEmpty) '本周': week,
      if (earlier.isNotEmpty) '更早': earlier,
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final recordings = ctrl.filteredRecordings;
        final grouped = _groupByDate(recordings);
        final apiReady = ctrl.settings.hasAsrConfigured;

        return Scaffold(
          backgroundColor: EchoColors.background,
          body: SafeArea(
            bottom: false,
            child: Stack(
              children: [
                CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        EchoMetrics.screenGutter,
                        12,
                        EchoMetrics.screenGutter,
                        0,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top row: Title · Self-explanatory API status pill · Settings gear
                            Row(
                              children: [
                                const Text('录音', style: EchoTextStyles.pageTitle),
                                const Spacer(),
                                GestureDetector(
                                  onTap: _openSettings,
                                  child: Container(
                                    height: 36,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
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
                                          width: 7,
                                          height: 7,
                                          decoration: BoxDecoration(
                                            color: apiReady
                                                ? EchoColors.statusSynced
                                                : EchoColors.statusBookmark,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          ctrl.settings.activeEngineShortLabel,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: EchoColors.text,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Material(
                                  color: EchoColors.surface,
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: _openSettings,
                                    child: const SizedBox(
                                      width: 40,
                                      height: 40,
                                      child: Icon(
                                        Icons.settings_outlined,
                                        size: 20,
                                        color: EchoColors.text,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // Minimal search bar
                            Container(
                              height: 44,
                              decoration: BoxDecoration(
                                color: EchoColors.surface,
                                borderRadius: BorderRadius.circular(
                                  EchoMetrics.radiusPill,
                                ),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.search,
                                    size: 19,
                                    color: EchoColors.textSubtle,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: _searchController,
                                      onChanged: ctrl.setSearchQuery,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        color: EchoColors.text,
                                      ),
                                      decoration: const InputDecoration(
                                        hintText: '搜索',
                                        hintStyle: TextStyle(
                                          fontSize: 15,
                                          color: EchoColors.textSubtle,
                                        ),
                                        border: InputBorder.none,
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                  if (ctrl.searchQuery.isNotEmpty)
                                    GestureDetector(
                                      onTap: () {
                                        _searchController.clear();
                                        ctrl.setSearchQuery('');
                                      },
                                      child: const Icon(
                                        Icons.close,
                                        size: 17,
                                        color: EchoColors.textMuted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),

                            // 3 lean filter pills (no dead placeholder tabs)
                            Row(
                              children: [
                                for (final item in LibraryFilter.values) ...[
                                  _FilterPill(
                                    label: item.label,
                                    selected: ctrl.filter == item,
                                    onTap: () => ctrl.setFilter(item),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                              ],
                            ),

                            if (ctrl.recoveredCount > 0) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: EchoColors.surface,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.verified_outlined,
                                      size: 17,
                                      color: EchoColors.statusSynced,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '已自动恢复 ${ctrl.recoveredCount} 条中断录音',
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: ctrl.clearRecoveredBanner,
                                      child: const Icon(
                                        Icons.close,
                                        size: 16,
                                        color: EchoColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    if (!ctrl.initialized)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: EchoColors.text,
                          ),
                        ),
                      )
                    else if (recordings.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 120),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.mic_none_rounded,
                                size: 32,
                                color: EchoColors.textSubtle,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                ctrl.searchQuery.isNotEmpty ||
                                        ctrl.filter != LibraryFilter.all
                                    ? '无匹配结果'
                                    : '点击下方开始录音',
                                style: EchoTextStyles.caption,
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(
                          EchoMetrics.screenGutter,
                          14,
                          EchoMetrics.screenGutter,
                          116,
                        ),
                        sliver: SliverList.builder(
                          itemCount: grouped.length,
                          itemBuilder: (context, idx) {
                            final title = grouped.keys.elementAt(idx);
                            final items = grouped[title]!;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: EdgeInsets.only(
                                    left: 4,
                                    top: idx == 0 ? 0 : 10,
                                    bottom: 8,
                                  ),
                                  child: Text(title, style: EchoTextStyles.caption),
                                ),
                                for (final rec in items) ...[
                                  _RecordingCard(
                                    recording: rec,
                                    transcribingText:
                                        ctrl.transcriptionProgressOf(rec.id),
                                    onTap: () => _openDetail(rec.id),
                                    onLongPress: () => _showCardActions(rec),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                              ],
                            );
                          },
                        ),
                      ),
                  ],
                ),

                // Floating Obsidian Launcher (updates locally via ValueNotifiers — 0 page rebuilds!)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 0,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _ObsidianRecordLauncher(
                        recorder: ctrl.recorder,
                        onTap: _openRecordingScreen,
                      ),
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

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? EchoColors.text : EchoColors.surface,
          borderRadius: BorderRadius.circular(EchoMetrics.radiusPill),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: selected ? EchoColors.surface : EchoColors.text,
          ),
        ),
      ),
    );
  }
}

class _RecordingCard extends StatelessWidget {
  const _RecordingCard({
    required this.recording,
    required this.onTap,
    required this.onLongPress,
    this.transcribingText,
  });

  final Recording recording;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final String? transcribingText;

  @override
  Widget build(BuildContext context) {
    final timeStr = DateFormat('MM/dd HH:mm').format(recording.createdAt);
    final durationStr = ExportService.formatClock(recording.durationMs);
    final preview = recording.previewSnippet;
    final meta = <String>[
      timeStr,
      if (recording.segmentCount > 1) '${recording.segmentCount}段',
      if (recording.hasBookmarks) '${recording.bookmarks.length}打点',
    ].join(' · ');

    final statusBadge = transcribingText != null
        ? '转写中'
        : recording.hasSummary
            ? '纪要'
            : recording.hasTranscript
                ? '文稿'
                : '待转写';

    return Material(
      color: EchoColors.surface,
      borderRadius: BorderRadius.circular(EchoMetrics.radiusCard),
      child: InkWell(
        borderRadius: BorderRadius.circular(EchoMetrics.radiusCard),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      recording.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EchoTextStyles.cardTitle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: recording.hasTranscript
                          ? EchoColors.text
                          : EchoColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(EchoMetrics.radiusPill),
                    ),
                    child: Text(
                      statusBadge,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: recording.hasTranscript
                            ? EchoColors.surface
                            : EchoColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  Text(durationStr, style: EchoTextStyles.tabularCaption),
                  const SizedBox(width: 8),
                  Text(meta, style: EchoTextStyles.caption),
                ],
              ),
              if (transcribingText != null) ...[
                const SizedBox(height: 8),
                Text(
                  transcribingText!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EchoTextStyles.caption,
                ),
              ] else if (preview != null && preview.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  preview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: EchoColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ObsidianRecordLauncher extends StatelessWidget {
  const _ObsidianRecordLauncher({
    required this.recorder,
    required this.onTap,
  });

  final dynamic recorder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isActive = recorder.snapshot.isActive as bool;
    return Semantics(
      button: true,
      label: isActive ? '返回录音' : '开始录音',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 66,
          padding: const EdgeInsets.fromLTRB(22, 9, 9, 9),
          decoration: BoxDecoration(
            color: EchoColors.islandSurface,
            borderRadius: BorderRadius.circular(EchoMetrics.radiusPill),
            boxShadow: EchoMetrics.islandShadow,
          ),
          child: Row(
            children: [
              if (isActive) ...[
                const BreathingRecordDot(active: true, size: 10),
                const SizedBox(width: 10),
                ValueListenableBuilder<int>(
                  valueListenable: recorder.elapsedMsNotifier,
                  builder: (_, ms, _) => Text(
                    ExportService.formatFullClock(ms),
                    style: const TextStyle(
                      color: EchoColors.islandText,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ] else
                const Text(
                  '开始录音',
                  style: TextStyle(
                    color: EchoColors.islandText,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              const SizedBox(width: 14),
              Expanded(
                child: ValueListenableBuilder<double>(
                  valueListenable: recorder.levelNotifier,
                  builder: (_, level, _) => LauncherTickWave(
                    level: level,
                    isRecording: isActive,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: EchoColors.islandBtnStopBg,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: EchoColors.islandBtnStopFg,
                        width: 2.2,
                      ),
                    ),
                    child: Center(
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: const BoxDecoration(
                          color: EchoColors.islandBtnStopFg,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
