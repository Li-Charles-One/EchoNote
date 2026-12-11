import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../../data/services/export_service.dart';
import '../../../../data/services/segment_player_service.dart';
import '../../../../domain/models/app_settings.dart';
import '../../../../domain/models/recording.dart';
import '../../../core/app_controller.dart';
import '../../../core/design_tokens.dart';
import '../../../core/island_widgets.dart';
import '../../settings/views/settings_screen.dart';

class DetailScreen extends StatefulWidget {
  const DetailScreen({
    super.key,
    required this.controller,
    required this.recordingId,
  });

  final AppController controller;
  final String recordingId;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late final SegmentPlayerService _player;
  int _selectedTab = 0; // 0: 文稿, 1: 纪要, 2: 打点
  bool _summaryExpanded = true;
  SummaryTemplate _selectedTemplate = SummaryTemplate.meeting;
  String _inlineSearch = '';
  bool _showInlineSearch = false;

  @override
  void initState() {
    super.initState();
    _player = SegmentPlayerService();
    _loadAudio();
  }

  Future<void> _loadAudio() async {
    final rec = widget.controller.findRecording(widget.recordingId) ??
        await widget.controller.repository.getById(widget.recordingId);
    if (rec != null && mounted) {
      await _player.loadRecording(rec);
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  void _showToast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 152),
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

  Future<void> _triggerTranscription(Recording rec) async {
    final s = widget.controller.settings;
    if (s.transcriptionMode == TranscriptionMode.localModel) {
      await widget.controller.updateSettings(
        s.copyWith(transcriptionMode: TranscriptionMode.cloudApi),
      );
    }
    if (!widget.controller.settings.hasAsrConfigured) {
      await _openSettings();
      return;
    }
    try {
      await widget.controller.transcribeRecording(rec.id);
      _showToast('转写完成');
    } catch (e) {
      _showToast(e.toString());
    }
  }

  Future<void> _triggerSummary(Recording rec) async {
    if (!widget.controller.settings.hasLlmConfigured) {
      await _openSettings();
      return;
    }
    try {
      final res = await widget.controller.summarizeRecording(
        rec.id,
        _selectedTemplate,
      );
      final cacheTag = res.hasCacheHit
          ? ' · 命中缓存 ${res.cacheHitTokens} tokens'
          : '';
      _showToast('${_selectedTemplate.label}已生成$cacheTag');
    } catch (e) {
      _showToast(e.toString());
    }
  }

  Future<void> _showExportSheet(Recording rec) async {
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
            for (final fmt in ExportFormat.values)
              ListTile(
                leading: Icon(switch (fmt) {
                  ExportFormat.markdown => Icons.description_outlined,
                  ExportFormat.plainText => Icons.text_snippet_outlined,
                  ExportFormat.srt => Icons.subtitles_outlined,
                  ExportFormat.audio => Icons.audiotrack_outlined,
                }),
                title: Text(fmt.label),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    await widget.controller.exportRecording(rec, fmt);
                  } catch (e) {
                    _showToast(e.toString());
                  }
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _showMoreMenu(Recording rec) async {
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
              leading: const Icon(Icons.search_rounded),
              title: Text(_showInlineSearch ? '关闭搜索' : '文稿内搜索'),
              onTap: () {
                Navigator.pop(ctx);
                setState(() {
                  _showInlineSearch = !_showInlineSearch;
                  if (!_showInlineSearch) _inlineSearch = '';
                  _selectedTab = 0;
                });
              },
            ),
            ListTile(
              leading: const Icon(Icons.auto_awesome_outlined),
              title: Text(rec.hasTranscript ? '重新转写' : '开始转文字'),
              onTap: () {
                Navigator.pop(ctx);
                _triggerTranscription(rec);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('重命名'),
              onTap: () async {
                Navigator.pop(ctx);
                final tc = TextEditingController(text: rec.title);
                final next = await showDialog<String>(
                  context: context,
                  builder: (dCtx) => AlertDialog(
                    title: const Text('重命名'),
                    content: TextField(controller: tc, autofocus: true),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dCtx),
                        child: const Text('取消'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: EchoColors.islandSurface,
                        ),
                        onPressed: () => Navigator.pop(dCtx, tc.text.trim()),
                        child: const Text('保存'),
                      ),
                    ],
                  ),
                );
                tc.dispose();
                if (next != null && next.isNotEmpty) {
                  await widget.controller.renameRecording(rec.id, next);
                }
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
                await _player.pause();
                await widget.controller.deleteRecording(rec.id);
                if (mounted) Navigator.of(context).pop();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _renameSpeakerDialog(Recording rec, String speakerId) async {
    final tc = TextEditingController(text: rec.displaySpeakerName(speakerId));
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重命名说话人'),
        content: TextField(
          controller: tc,
          autofocus: true,
          decoration: const InputDecoration(hintText: '例如：张总 / 我'),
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
      await widget.controller.renameSpeaker(rec.id, speakerId, updated);
    }
  }

  Future<void> _addBookmarkAtCurrent(Recording rec) async {
    HapticFeedback.lightImpact();
    final offsetMs = _player.positionMs;
    final tc = TextEditingController();
    final label = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('打点 · ${ExportService.formatClock(offsetMs)}'),
        content: TextField(
          controller: tc,
          autofocus: true,
          decoration: const InputDecoration(hintText: '简短备注（可选）'),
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
    if (label != null) {
      await widget.controller.addBookmarkToRecording(
        rec.id,
        offsetMs: offsetMs,
        label: label.isEmpty ? '重点时刻' : label,
      );
    }
  }

  int _findActiveUtteranceIndex(List<TranscriptUtterance> utts, int posMs) {
    for (var i = 0; i < utts.length; i++) {
      final u = utts[i];
      final end = u.endMs > u.startMs
          ? u.endMs
          : (i + 1 < utts.length ? utts[i + 1].startMs : u.startMs + 4000);
      if (posMs >= u.startMs && posMs <= end) return i;
    }
    return -1;
  }

  @override
  Widget build(BuildContext context) {
    // Only rebuild whole screen on data/recording changes, NOT on 200ms playback ticks!
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final rec = widget.controller.findRecording(widget.recordingId);
        if (rec == null) {
          return const Scaffold(
            backgroundColor: EchoColors.background,
            body: Center(child: Text('录音不存在')),
          );
        }

        final isTranscribing = widget.controller.isTranscribing(rec.id);
        final progressText = widget.controller.transcriptionProgressOf(rec.id);
        final isSummarizing = widget.controller.isSummarizing(rec.id);
        final metaLine =
            '${DateFormat('MM/dd HH:mm').format(rec.createdAt)} · '
            '${ExportService.formatClock(rec.durationMs)} · '
            '${rec.segmentCount}段';

        return Scaffold(
          backgroundColor: EchoColors.background,
          body: SafeArea(
            bottom: false,
            child: Stack(
              children: [
                Column(
                  children: [
                    // Minimal top bar: Back · Title · Share · More
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 4, 6, 2),
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.arrow_back_rounded, size: 23),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  rec.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: EchoTextStyles.navTitle,
                                ),
                                Text(metaLine, style: EchoTextStyles.tabularCaption),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.ios_share_outlined, size: 21),
                            tooltip: '导出',
                            onPressed: () => _showExportSheet(rec),
                          ),
                          IconButton(
                            icon: const Icon(Icons.more_horiz_rounded, size: 23),
                            tooltip: '更多',
                            onPressed: () => _showMoreMenu(rec),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),

                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: EchoMetrics.screenGutter,
                      ),
                      child: _SegmentedSwitch(
                        selectedIndex: _selectedTab,
                        bookmarkCount: rec.bookmarks.length,
                        onSelect: (idx) => setState(() => _selectedTab = idx),
                      ),
                    ),
                    const SizedBox(height: 12),

                    Expanded(
                      child: switch (_selectedTab) {
                        0 => _buildTranscriptTab(
                          rec,
                          isTranscribing: isTranscribing,
                          progressText: progressText,
                          isSummarizing: isSummarizing,
                        ),
                        1 => _buildSummaryTab(
                          rec,
                          isSummarizing: isSummarizing,
                        ),
                        _ => _buildBookmarksTab(rec),
                      },
                    ),
                  ],
                ),

                // Floating Obsidian Mini-Player (isolated ValueNotifier updates!)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 0,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ObsidianMiniPlayer(
                        player: _player,
                        bookmarks: rec.bookmarks,
                        onAddBookmark: () => _addBookmarkAtCurrent(rec),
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

  Widget _buildTranscriptTab(
    Recording rec, {
    required bool isTranscribing,
    required String? progressText,
    required bool isSummarizing,
  }) {
    final s = widget.controller.settings;
    final q = _inlineSearch.trim().toLowerCase();
    final visibleUtts = q.isEmpty
        ? rec.utterances
        : rec.utterances
              .where(
                (u) =>
                    u.text.toLowerCase().contains(q) ||
                    rec
                        .displaySpeakerName(u.speakerId)
                        .toLowerCase()
                        .contains(q),
              )
              .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        EchoMetrics.screenGutter,
        2,
        EchoMetrics.screenGutter,
        164,
      ),
      children: [
        if (_showInlineSearch)
          Container(
            height: 40,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: EchoColors.surface,
              borderRadius: BorderRadius.circular(EchoMetrics.radiusPill),
            ),
            child: Row(
              children: [
                const Icon(Icons.search, size: 17, color: EchoColors.textSubtle),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    autofocus: true,
                    onChanged: (v) => setState(() => _inlineSearch = v),
                    decoration: const InputDecoration(
                      hintText: '搜索文稿',
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => setState(() {
                    _showInlineSearch = false;
                    _inlineSearch = '';
                  }),
                  child: const Icon(Icons.close, size: 17),
                ),
              ],
            ),
          ),

        // Compact AI Summary preview card
        if (rec.hasSummary || rec.hasTranscript) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: EchoColors.surface,
              borderRadius: BorderRadius.circular(EchoMetrics.radiusCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () =>
                      setState(() => _summaryExpanded = !_summaryExpanded),
                  child: Row(
                    children: [
                      const Text('AI 摘要', style: EchoTextStyles.cardTitle),
                      const Spacer(),
                      if (!rec.hasSummary && !isSummarizing)
                        GestureDetector(
                          onTap: () => _triggerSummary(rec),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: EchoColors.islandSurface,
                              borderRadius: BorderRadius.circular(
                                EchoMetrics.radiusPill,
                              ),
                            ),
                            child: const Text(
                              '生成',
                              style: TextStyle(
                                color: EchoColors.islandText,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        )
                      else
                        Icon(
                          _summaryExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: EchoColors.textMuted,
                        ),
                    ],
                  ),
                ),
                if (isSummarizing) ...[
                  const SizedBox(height: 10),
                  const LinearProgressIndicator(
                    minHeight: 2.5,
                    color: EchoColors.text,
                    backgroundColor: EchoColors.border,
                  ),
                ] else if (rec.hasSummary && _summaryExpanded) ...[
                  const SizedBox(height: 10),
                  _TimestampRichText(
                    text: rec.summary!,
                    maxLines: 5,
                    onTapTimestampMs: (ms) => _player.seekToMs(ms, autoPlay: true),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        if (isTranscribing) ...[
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: EchoColors.surface,
              borderRadius: BorderRadius.circular(EchoMetrics.radiusCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(progressText ?? '转写中…', style: EchoTextStyles.cardTitle),
                const SizedBox(height: 10),
                const LinearProgressIndicator(
                  minHeight: 3,
                  color: EchoColors.text,
                  backgroundColor: EchoColors.border,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        if (!isTranscribing && rec.utterances.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: EchoColors.surface,
              borderRadius: BorderRadius.circular(EchoMetrics.radiusCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: _openSettings,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: EchoColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(
                            EchoMetrics.radiusPill,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              s.transcriptionMode == TranscriptionMode.cloudApi
                                  ? Icons.cloud_outlined
                                  : Icons.smartphone_outlined,
                              size: 14,
                              color: EchoColors.text,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              s.activeEngineShortLabel,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 3),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 15,
                              color: EchoColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (s.transcriptionMode == TranscriptionMode.cloudApi &&
                        s.asrProvider == AsrProviderType.doubao) ...[
                      const Text('分说话人', style: EchoTextStyles.caption),
                      const SizedBox(width: 4),
                      Switch.adaptive(
                        value: s.enableSpeakerDiarization,
                        activeTrackColor: EchoColors.islandSurface,
                        onChanged: (v) => widget.controller.updateSettings(
                          s.copyWith(enableSpeakerDiarization: v),
                        ),
                      ),
                    ],
                  ],
                ),
                if (rec.errorMessage != null && rec.errorMessage!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    rec.errorMessage!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: EchoColors.statusError,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: EchoColors.islandSurface,
                      foregroundColor: EchoColors.islandText,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          EchoMetrics.radiusPill,
                        ),
                      ),
                    ),
                    onPressed: () => _triggerTranscription(rec),
                    child: Text(
                      s.transcriptionMode == TranscriptionMode.localModel
                          ? '本机模型敬请期待 · 切外部 API 转写'
                          : (s.hasAsrConfigured ? '开始转文字' : '去配置 API Key'),
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          // Localized active-line tracking via positionMsNotifier (zero full-page rebuilds)
          ValueListenableBuilder<int>(
            valueListenable: _player.positionMsNotifier,
            builder: (context, posMs, _) {
              final activeIdx = _findActiveUtteranceIndex(rec.utterances, posMs);
              return Column(
                children: [
                  for (final utt in visibleUtts) ...[
                    Builder(
                      builder: (context) {
                        final origIdx = rec.utterances.indexOf(utt);
                        final isActive = origIdx == activeIdx;
                        final isPast = activeIdx >= 0 && origIdx < activeIdx;
                        final spk = rec.displaySpeakerName(utt.speakerId);

                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _player.seekToMs(utt.startMs, autoPlay: true);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: EdgeInsets.symmetric(
                              horizontal: isActive ? 16 : 6,
                              vertical: isActive ? 14 : 6,
                            ),
                            decoration: BoxDecoration(
                              color: isActive
                                  ? EchoColors.surface
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(
                                EchoMetrics.radiusCard,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (isActive)
                                      Container(
                                        width: 7,
                                        height: 7,
                                        margin: const EdgeInsets.only(right: 6),
                                        decoration: const BoxDecoration(
                                          color: EchoColors.statusRecording,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    GestureDetector(
                                      onTap: utt.speakerId == null
                                          ? null
                                          : () => _renameSpeakerDialog(
                                              rec,
                                              utt.speakerId!,
                                            ),
                                      child: Text(
                                        '$spk · ${ExportService.formatClock(utt.startMs)}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: isActive
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: isActive
                                              ? EchoColors.text
                                              : EchoColors.textMuted,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  utt.text,
                                  style: isPast
                                      ? EchoTextStyles.bodyMuted
                                      : EchoTextStyles.body,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _buildSummaryTab(Recording rec, {required bool isSummarizing}) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        EchoMetrics.screenGutter,
        4,
        EchoMetrics.screenGutter,
        164,
      ),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final tpl in SummaryTemplate.values) ...[
                ChoiceChip(
                  label: Text(tpl.label),
                  selected: _selectedTemplate == tpl,
                  showCheckmark: false,
                  selectedColor: EchoColors.text,
                  backgroundColor: EchoColors.surface,
                  labelStyle: TextStyle(
                    fontSize: 13,
                    color: _selectedTemplate == tpl
                        ? EchoColors.surface
                        : EchoColors.text,
                    fontWeight: FontWeight.w500,
                  ),
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(EchoMetrics.radiusPill),
                  ),
                  onSelected: (_) => setState(() => _selectedTemplate = tpl),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: EchoColors.surface,
            borderRadius: BorderRadius.circular(EchoMetrics.radiusCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    rec.summaryTemplate ?? _selectedTemplate.label,
                    style: EchoTextStyles.cardTitle,
                  ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: EchoColors.islandSurface,
                      foregroundColor: EchoColors.islandText,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                    ),
                    onPressed: isSummarizing || !rec.hasTranscript
                        ? null
                        : () => _triggerSummary(rec),
                    child: Text(isSummarizing ? '生成中…' : '生成'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (!rec.hasTranscript)
                const Text('请先完成转写', style: EchoTextStyles.caption)
              else if (isSummarizing)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: EchoColors.text,
                    ),
                  ),
                )
              else if (!rec.hasSummary)
                Text(_selectedTemplate.instruction, style: EchoTextStyles.caption)
              else
                _TimestampRichText(
                  text: rec.summary!,
                  onTapTimestampMs: (ms) => _player.seekToMs(ms, autoPlay: true),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBookmarksTab(Recording rec) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        EchoMetrics.screenGutter,
        4,
        EchoMetrics.screenGutter,
        164,
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: EchoColors.surface,
            borderRadius: BorderRadius.circular(EchoMetrics.radiusCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '重点打点 · ${rec.bookmarks.length}',
                    style: EchoTextStyles.cardTitle,
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => _addBookmarkAtCurrent(rec),
                    icon: const Icon(Icons.bookmark_add_outlined, size: 17),
                    label: const Text('新增'),
                  ),
                ],
              ),
              if (rec.bookmarks.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('暂无打点', style: EchoTextStyles.caption),
                )
              else
                for (var i = 0; i < rec.bookmarks.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 12,
                      thickness: 0.6,
                      color: EchoColors.border,
                    ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Text(
                      ExportService.formatClock(rec.bookmarks[i].offsetMs),
                      style: EchoTextStyles.tabularCaption,
                    ),
                    title: Text(rec.bookmarks[i].label, style: EchoTextStyles.body),
                    trailing: IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: EchoColors.textSubtle,
                      ),
                      onPressed: () =>
                          widget.controller.deleteBookmark(rec.bookmarks[i].id),
                    ),
                    onTap: () => _player.seekToMs(
                      rec.bookmarks[i].offsetMs,
                      autoPlay: true,
                    ),
                  ),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SegmentedSwitch extends StatelessWidget {
  const _SegmentedSwitch({
    required this.selectedIndex,
    required this.bookmarkCount,
    required this.onSelect,
  });

  final int selectedIndex;
  final int bookmarkCount;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final labels = [
      '文稿',
      '纪要',
      bookmarkCount > 0 ? '打点 $bookmarkCount' : '打点',
    ];
    return Container(
      height: 38,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFE5E7EB),
        borderRadius: BorderRadius.circular(EchoMetrics.radiusPill),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onSelect(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selectedIndex == i
                        ? EchoColors.islandSurface
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(EchoMetrics.radiusPill),
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: selectedIndex == i
                          ? EchoColors.islandText
                          : EchoColors.textMuted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TimestampRichText extends StatelessWidget {
  const _TimestampRichText({
    required this.text,
    required this.onTapTimestampMs,
    this.maxLines,
  });

  final String text;
  final ValueChanged<int> onTapTimestampMs;
  final int? maxLines;

  static final _tsRegex = RegExp(r'\[(\d{1,2}):(\d{2})(?::(\d{2}))?\]');

  int _parseToMs(RegExpMatch m) {
    final p1 = int.parse(m.group(1)!);
    final p2 = int.parse(m.group(2)!);
    final p3 = m.group(3) != null ? int.parse(m.group(3)!) : null;
    if (p3 != null) return (p1 * 3600 + p2 * 60 + p3) * 1000;
    return (p1 * 60 + p2) * 1000;
  }

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in _tsRegex.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(
          TextSpan(
            text: text.substring(cursor, match.start),
            style: EchoTextStyles.body,
          ),
        );
      }
      final ms = _parseToMs(match);
      spans.add(
        TextSpan(
          text: match.group(0),
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: EchoColors.statusRecording,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
          recognizer: TapGestureRecognizer()..onTap = () => onTapTimestampMs(ms),
        ),
      );
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(
        TextSpan(text: text.substring(cursor), style: EchoTextStyles.body),
      );
    }
    return Text.rich(
      TextSpan(children: spans),
      maxLines: maxLines,
      overflow: maxLines != null ? TextOverflow.ellipsis : TextOverflow.visible,
    );
  }
}

class _ObsidianMiniPlayer extends StatelessWidget {
  const _ObsidianMiniPlayer({
    required this.player,
    required this.bookmarks,
    required this.onAddBookmark,
  });

  final SegmentPlayerService player;
  final List<Bookmark> bookmarks;
  final VoidCallback onAddBookmark;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final total = player.totalDurationMs;
        final bmFractions = total > 0
            ? bookmarks.map((b) => (b.offsetMs / total).clamp(0.0, 1.0)).toList()
            : const <double>[];
        final speedText = player.speed == player.speed.roundToDouble()
            ? '${player.speed.toInt()}.0×'
            : '${player.speed}×';

        return Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
          decoration: BoxDecoration(
            color: EchoColors.islandSurface,
            borderRadius: BorderRadius.circular(EchoMetrics.radiusIsland),
            boxShadow: EchoMetrics.islandShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Only scrubber + timestamps rebuild on positionMsNotifier!
              ValueListenableBuilder<int>(
                valueListenable: player.positionMsNotifier,
                builder: (_, pos, _) {
                  final progress = total > 0 ? (pos / total).clamp(0.0, 1.0) : 0.0;
                  final remaining = (total - pos).clamp(0, total);
                  return Column(
                    children: [
                      IslandTickScrubber(
                        progress: progress,
                        bookmarkFractions: bmFractions,
                        onSeekFraction: (frac) {
                          if (total > 0) {
                            player.seekToMs((frac * total).round());
                          }
                        },
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            ExportService.formatClock(pos),
                            style: EchoTextStyles.islandTabularSmall,
                          ),
                          const Spacer(),
                          Text(
                            '-${ExportService.formatClock(remaining)}',
                            style: EchoTextStyles.islandTabularSmall,
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),
              const Divider(
                height: 1,
                thickness: 1,
                color: EchoColors.islandDivider,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      player.cycleSpeed();
                    },
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: EchoColors.islandBtnNeutralBg,
                        borderRadius: BorderRadius.circular(
                          EchoMetrics.radiusPill,
                        ),
                      ),
                      child: Text(
                        speedText,
                        style: const TextStyle(
                          color: EchoColors.islandText,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  _SkipSecondsButton(
                    seconds: 15,
                    isForward: false,
                    onTap: () => player.skipBySeconds(-15),
                  ),
                  const SizedBox(width: 8),
                  IslandTintedCircleButton(
                    size: 50,
                    iconSize: 26,
                    icon: player.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    semanticLabel: player.isPlaying ? '暂停播放' : '开始播放',
                    variant: IslandCircleVariant.bookmark,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      player.togglePlayPause();
                    },
                  ),
                  const SizedBox(width: 8),
                  _SkipSecondsButton(
                    seconds: 15,
                    isForward: true,
                    onTap: () => player.skipBySeconds(15),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(
                      Icons.bookmark_add_outlined,
                      color: EchoColors.islandText,
                      size: 22,
                    ),
                    tooltip: '打点',
                    onPressed: onAddBookmark,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SkipSecondsButton extends StatelessWidget {
  const _SkipSecondsButton({
    required this.seconds,
    required this.isForward,
    required this.onTap,
  });

  final int seconds;
  final bool isForward;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = isForward ? '快进 $seconds 秒' : '快退 $seconds 秒';
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                isForward ? Icons.refresh_rounded : Icons.replay_rounded,
                color: EchoColors.islandText,
                size: 27,
              ),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '$seconds',
                  style: const TextStyle(
                    color: EchoColors.islandText,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    height: 1,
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
