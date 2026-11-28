import 'package:baocode/chat/chat_models.dart';
import 'package:baocode/kernel/claude_code/claude_code_translator.dart';
import 'package:baocode/kernel/transcript.dart';
import 'package:flutter_test/flutter_test.dart';

// Upstream's live and replayed switches between Claude Code and Antigravity
// ACP are not here: this fork runs Claude Code alone (upstream's Antigravity
// kernel is not taken). What stays is what a conversation's history may say
// of other kernels itself.

Map<String, Object?> _userEntry(
  String uuid,
  String text, {
  String? timestamp,
}) => {
  'type': 'user',
  'uuid': uuid,
  'timestamp': timestamp ?? '2026-11-28T10:00:00Z',
  'message': {'role': 'user', 'content': text},
};

Map<String, Object?> _assistantEntry(
  String uuid,
  String messageId,
  String text, {
  String model = 'claude-sonnet-4-6',
  String? kernelId,
  String? timestamp,
}) => {
  'type': 'assistant',
  'uuid': uuid,
  'kernelId': ?kernelId,
  'timestamp': timestamp ?? '2026-11-28T10:00:02Z',
  'message': {
    'id': messageId,
    'role': 'assistant',
    'model': model,
    'content': [
      {'type': 'text', 'text': text},
    ],
  },
};

List<String> _summary(Transcript transcript) => [
  for (var i = 0; i < transcript.length; i++)
    switch (transcript.itemAt(i)) {
      UserMessageItem(:final text) => 'user:$text',
      AssistantTextItem(:final text) => 'assistant:$text',
      KernelSwitchItem(
        :final fromKernel,
        :final toKernel,
        :final fromName,
        :final toName,
      ) =>
        'switch:$fromKernel${fromName == null ? '' : '($fromName)'}'
            '->$toKernel${toName == null ? '' : '($toName)'}',
      NoticeItem(:final kind, :final text) => 'notice:${kind.name}:$text',
      _ => '',
    },
].where((s) => s.isNotEmpty).toList();

void main() {
  test('a conversation on Claude Code alone shows no switch', () {
    final transcript = Transcript();
    var seq = 0;
    final translator = ClaudeTranslator(
      emit: transcript.apply,
      nextSeq: () => ++seq,
    )..replaying = true;

    final entries = <Map<String, Object?>>[
      _userEntry('u1', 'first'),
      _assistantEntry('a1', 'msg_01', 'one'),
      _userEntry('u2', 'second'),
      _assistantEntry('a2', 'msg_02', 'two', model: 'claude-opus-5-5'),
    ];
    translator.prepareReplayKernels(entries);
    for (final line in entries) {
      translator.translate(line);
    }
    translator.endReplay();

    expect(_summary(transcript), [
      'user:first',
      'assistant:one',
      'user:second',
      'assistant:two',
    ]);
  });

  test('supports explicit kernelId and system kernel_switch entries for future '
      'kernels', () {
    final transcript = Transcript();
    var seq = 0;
    final translator = ClaudeTranslator(
      emit: transcript.apply,
      nextSeq: () => ++seq,
    )..replaying = true;

    final entries = <Map<String, Object?>>[
      _userEntry('u1', 'from claude'),
      _assistantEntry('a1', 'msg_01', 'claude answer'),
      _userEntry('u2', 'to codex'),
      _assistantEntry('a2', 'msg_codex_1', 'codex answer', kernelId: 'codex'),
      {
        'type': 'system',
        'subtype': 'kernel_switch',
        'uuid': 'sw-explicit',
        'from': 'codex',
        'to': 'future-acp',
        'from_name': 'Codex',
        'to_name': 'Future ACP',
        'prompt_uuid': 'u3',
      },
      _userEntry('u3', 'to future'),
      _assistantEntry(
        'a3',
        'msg_future_1',
        'future answer',
        kernelId: 'future-acp',
      ),
    ];

    translator.prepareReplayKernels(entries);
    for (final line in entries) {
      translator.translate(line);
    }
    translator.endReplay();

    expect(_summary(transcript), [
      'user:from claude',
      'assistant:claude answer',
      'switch:claude-code->codex',
      'user:to codex',
      'assistant:codex answer',
      'switch:codex(Codex)->future-acp(Future ACP)',
      'user:to future',
      'assistant:future answer',
    ]);
  });
}
