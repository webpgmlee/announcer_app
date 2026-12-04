import 'dart:async';
import 'dart:io';

import 'package:announcer_app/analysis/compare.dart';
import 'package:announcer_app/analysis/intonation.dart';
import 'package:announcer_app/analysis/pitch.dart';
import 'package:announcer_app/audio/player.dart';
import 'package:announcer_app/data/models.dart';
import 'package:announcer_app/practice/practice_controller.dart';
import 'package:announcer_app/screens/result_screen.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final script = Script(id: 1, title: '경제', body: '경제가 성장했습니다', createdAt: DateTime(2026));
final session = PracticeSession(
  id: 3,
  scriptId: 1,
  audioPath: 'x.wav',
  elapsed: const Duration(minutes: 1, seconds: 5),
  syllablesPerMinute: 312.4,
  pitch: [
    for (var i = 0; i < 300; i++)
      PitchPoint(t: Duration(milliseconds: i * 10), hz: 180 + (i % 50).toDouble()),
  ],
  createdAt: DateTime(2026),
);
const intonation = IntonationReport(
  flatRanges: [DurationRange(Duration.zero, Duration(seconds: 3))],
  risingEnds: [Duration(seconds: 2)],
  noVoice: false,
);

Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(home: Scaffold(body: child)));

void main() {
  testWidgets('인식 중(metricsReady)에도 시간·빠르기·억양을 먼저 보여준다', (tester) async {
    await pump(
        tester,
        ResultView(
          script: script,
          session: session,
          intonation: intonation,
          status: ResultStatus.metricsReady,
          progress: 0.4,
        ));
    expect(find.text('1:05'), findsOneWidget);
    expect(find.text('312'), findsOneWidget);
    expect(find.text('다르게 들린 단어'), findsOneWidget);
    expect(find.text('원고와 맞춰 보는 중이에요 (40%)'), findsOneWidget);
    expect(find.text('단조로운 구간 1곳'), findsOneWidget);
    expect(find.text('문장 끝이 올라간 곳 1곳'), findsOneWidget);
  });

  testWidgets('비교가 끝나면 원고 위에 표시한다', (tester) async {
    await pump(
        tester,
        ResultView(
          script: script,
          session: session,
          intonation: intonation,
          status: ResultStatus.complete,
          marks: const [
            WordMark(scriptWord: '경제가', status: MarkStatus.matched),
            WordMark(scriptWord: '성장했습니다', heardWord: '생장했습니다', status: MarkStatus.misheard),
          ],
        ));
    expect(find.text('성장했습니다'), findsOneWidget);
    expect(find.textContaining('맞춰 보는 중'), findsNothing);
  });

  testWidgets('무음이면 안내만 보여준다 (Review Focus 1)', (tester) async {
    var retried = false;
    await pump(
        tester,
        ResultView(
          script: script,
          status: ResultStatus.complete,
          message: noVoiceMessage,
          onRetry: () => retried = true,
        ));
    expect(find.text('목소리가 들리지 않았어요'), findsOneWidget);
    await tester.tap(find.text('다시 연습'));
    expect(retried, isTrue);
  });

  testWidgets('녹음이 끊겼으면 알려준다', (tester) async {
    await pump(
        tester,
        ResultView(
          script: script,
          session: session,
          intonation: intonation,
          status: ResultStatus.complete,
          interrupted: true,
        ));
    expect(find.text('녹음이 중간에 끊겨서 그때까지 저장했어요'), findsOneWidget);
  });

  testWidgets('화면에 "점수", "채점"이라는 말이 없다', (tester) async {
    await pump(
        tester,
        ResultView(
          script: script,
          session: session,
          intonation: intonation,
          status: ResultStatus.complete,
          marks: const [WordMark(scriptWord: '경제가', status: MarkStatus.matched)],
        ));
    expect(find.textContaining('점수'), findsNothing);
    expect(find.textContaining('채점'), findsNothing);
  });

  testWidgets('녹음 파일이 없는 기록(다른 폰에서 불러옴)은 재생 버튼 대신 안내를 보여준다', (tester) async {
    await pump(
        tester,
        ResultView(
          script: script,
          session: PracticeSession(
            id: 4,
            scriptId: 1,
            audioPath: '',
            elapsed: const Duration(seconds: 30),
            syllablesPerMinute: 300,
            pitch: session.pitch,
            createdAt: DateTime(2026),
          ),
          intonation: intonation,
          status: ResultStatus.complete,
          playerFactory: SilentPlayer.new,
        ));
    expect(find.byTooltip('다시 듣기'), findsNothing);
    expect(find.text('이 폰에 녹음 파일이 없어요'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('억양 그래프에서 위치 옮기기·구간 반복', () {
    late Directory dir;
    late FakePlayer player;
    late PracticeSession withAudio;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('seek');
      final f = File('${dir.path}/a.wav')..writeAsBytesSync([0]);
      player = FakePlayer();
      // 억양 점은 3초까지, 녹음은 10초.
      withAudio = PracticeSession(
        id: 5,
        scriptId: 1,
        audioPath: f.path,
        elapsed: const Duration(seconds: 10),
        syllablesPerMinute: 300,
        pitch: session.pitch,
        createdAt: DateTime(2026),
      );
    });
    tearDown(() => dir.deleteSync(recursive: true));

    Future<void> open(WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(500, 1400);
      addTearDown(tester.view.reset);
      await pump(
          tester,
          ResultView(
            script: script,
            session: withAudio,
            intonation: intonation,
            status: ResultStatus.complete,
            playerFactory: () => player,
          ));
    }

    testWidgets('그래프를 누르면 그 자리로 옮기고, 끌면 놓은 자리로 옮긴다', (tester) async {
      await open(tester);
      final box = tester.getRect(find.byKey(const ValueKey('pitch-seek')));
      await tester.tapAt(Offset(box.left + box.width / 2, box.center.dy));
      await tester.pump();
      expect(player.seeks.last.inMilliseconds, closeTo(5000, 50));
      expect(find.text('0:05.0 / 0:10.0'), findsOneWidget);

      await tester.dragFrom(
          Offset(box.left + box.width * 0.2, box.center.dy), Offset(box.width * 0.6, 0));
      await tester.pump();
      expect(player.seeks.last.inMilliseconds, closeTo(8000, 100));
    });

    testWidgets('구간 반복: 지금 위치부터 5초를 고르고, 끝에 닿으면 시작으로 돌아간다', (tester) async {
      await open(tester);
      final box = tester.getRect(find.byKey(const ValueKey('pitch-seek')));
      await tester.tapAt(Offset(box.left + box.width * 0.2, box.center.dy));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('loop-toggle')));
      await tester.pump();
      expect(find.byKey(const ValueKey('loop-range')), findsOneWidget);
      expect(find.text('시작 0:02.0'), findsOneWidget);
      expect(find.text('끝 0:07.0'), findsOneWidget);

      await tester.tap(find.byTooltip('다시 듣기'));
      await tester.pump();
      expect(player.plays, 1);
      player.emitPosition(const Duration(seconds: 7));
      await tester.pump();
      expect(player.seeks.last, const Duration(seconds: 2));

      // 구간 밖을 누르면 구간 시작으로 간다.
      await tester.tapAt(Offset(box.left + box.width * 0.9, box.center.dy));
      await tester.pump();
      expect(player.seeks.last, const Duration(seconds: 2));
    });

    testWidgets('구간 반복: 그래프에서 고른 위치를 끝으로 정한다', (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('loop-toggle')));
      await tester.pump();
      expect(find.text('끝 0:05.0'), findsOneWidget);
      player.emitPosition(const Duration(milliseconds: 3500));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('loop-end-here')));
      await tester.pump();
      expect(find.text('끝 0:03.5'), findsOneWidget);
    });

    testWidgets('끝까지 들으면 멈추고, 구간 반복 중이면 시작부터 다시 재생한다', (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('다시 듣기'));
      await tester.pump();
      player.complete();
      await tester.pump();
      expect(player.pauses, 1);

      await tester.tap(find.byKey(const ValueKey('loop-toggle')));
      await tester.pump();
      player.complete();
      await tester.pump();
      expect(player.seeks.last, Duration.zero);
      expect(player.plays, 2);
    });
  });
}

class SilentPlayer implements Player {
  @override
  Future<void> play(String path) async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> seek(String path, Duration to) async {}
  @override
  Stream<Duration> get position => const Stream.empty();
  @override
  Stream<bool> get playing => const Stream.empty();
  @override
  Stream<void> get completed => const Stream.empty();
  @override
  Future<void> dispose() async {}
}

/// 재생 요청을 기록하고, 위치·끝남 소식을 테스트가 보낸다.
class FakePlayer implements Player {
  final _pos = StreamController<Duration>.broadcast(sync: true);
  final _playing = StreamController<bool>.broadcast(sync: true);
  final _done = StreamController<void>.broadcast(sync: true);
  final seeks = <Duration>[];
  var plays = 0;
  var pauses = 0;

  void emitPosition(Duration p) => _pos.add(p);
  void complete() => _done.add(null);

  @override
  Future<void> play(String path) async {
    plays++;
    _playing.add(true);
  }

  @override
  Future<void> pause() async {
    pauses++;
    _playing.add(false);
  }

  @override
  Future<void> seek(String path, Duration to) async => seeks.add(to);
  @override
  Stream<Duration> get position => _pos.stream;
  @override
  Stream<bool> get playing => _playing.stream;
  @override
  Stream<void> get completed => _done.stream;
  @override
  Future<void> dispose() async {}
}
