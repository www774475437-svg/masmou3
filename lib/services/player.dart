import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../data/catalog.dart';
import 'downloads.dart';
import 'store.dart';

/// The one player of the app: a book is given to it with the recording to begin from, and the
/// recordings after it follow by themselves. It goes on with the screen off and shows on the lock screen.
class Player extends ChangeNotifier {
  Player._();
  static final Player I = Player._();

  final AudioPlayer _p = AudioPlayer();
  List<Chapter> queue = [];
  Book? book;
  int index = -1;
  bool playing = false, waiting = false;
  Duration position = Duration.zero, duration = Duration.zero, buffered = Duration.zero;
  String? problem; // a short reason when a recording could not be played
  DateTime? sleepAt;
  bool sleepAtEnd = false; // stops when this recording ends
  bool repeat = false; // the same recording again and again
  Timer? _sleep;
  int _kept = 0;
  bool _started = false;
  bool _byHand = false;

  Chapter? get current => index >= 0 && index < queue.length ? queue[index] : null;
  bool get active => current != null;
  bool get hasNext => index + 1 < queue.length;
  bool get hasPrev => index > 0;

  void _start() {
    if (_started) return;
    _started = true;
    _p.playerStateStream.listen((st) {
      playing = st.playing && st.processingState != ProcessingState.completed;
      waiting = st.processingState == ProcessingState.loading || st.processingState == ProcessingState.buffering;
      if (st.processingState == ProcessingState.completed) {
        final c = current;
        if (c != null) Store.I.markHeard(c);
      }
      notifyListeners();
    });
    _p.positionStream.listen((d) {
      position = d;
      final c = current;
      if (c != null && (d.inSeconds - _kept).abs() >= 5) {
        if (playing && d.inSeconds > _kept) Store.I.addListen(((d.inSeconds - _kept) / (_p.speed <= 0 ? 1 : _p.speed)).round());
        _kept = d.inSeconds;
        Store.I.keepPlace(c, d.inSeconds);
      }
      notifyListeners();
    });
    _p.bufferedPositionStream.listen((d) => buffered = d);
    _p.durationStream.listen((d) {
      duration = d ?? Duration.zero;
      notifyListeners();
    });
    _p.currentIndexStream.listen((i) {
      if (i == null || i == index || i >= queue.length) return;
      final before = current;
      final byHand = _byHand;
      _byHand = false;
      if (before != null && !byHand) Store.I.markHeard(before);
      index = i;
      _kept = 0;
      problem = null;
      final c = current;
      if (c != null) Store.I.keepPlace(c, 0, silent: false);
      // it came to the next one by itself: he may have asked it to stop here
      if (!byHand && (sleepAtEnd || !Store.I.autoNext)) {
        _p.pause();
        if (sleepAtEnd) {
          sleepAtEnd = false;
        }
      }
      notifyListeners();
    });
    _p.errorStream.listen((e) => _failed());
  }

  void _failed() {
    problem = 'تعذّر تشغيل هذا المقطع الآن. تأكد من اتصال الشبكة، أو عُد إليه بعد قليل.';
    waiting = false;
    playing = false;
    notifyListeners();
  }

  /// Plays the book beginning from the recording at [at]. With [from] it begins at that second;
  /// without it, from where he stopped in that recording.
  Future<void> open(Book b, List<Chapter> all, int at, {int? from, bool play = true}) async {
    _start();
    if (at < 0 || at >= all.length) return;
    final first = all[at];
    book = b;
    queue = all;
    index = at;
    problem = null;
    waiting = true;
    position = Duration.zero;
    duration = Duration.zero;
    _kept = 0;
    notifyListeners();
    final start = from ?? (Store.I.heard.contains(first.key) ? 0 : (Store.I.places[first.key] ?? 0));
    try {
      await _p.setAudioSources(
        [
          for (final c in all)
            AudioSource.uri(Downloads.I.pathOf(c.key) != null ? Uri.file(Downloads.I.pathOf(c.key)!) : Uri.parse(b.urlOf(c)),
                tag: MediaItem(id: c.key, title: c.name, album: b.title, artist: b.who, duration: c.secs > 0 ? Duration(seconds: c.secs) : null))
        ],
        initialIndex: at,
        initialPosition: Duration(seconds: from != null ? from : (start > 5 ? start - 3 : 0)),
      );
      await _p.setSpeed(Store.I.speed);
      await _p.setLoopMode(repeat ? LoopMode.one : LoopMode.off);
      Store.I.keepPlace(first, start, silent: false);
      if (play) unawaited(_p.play());
    } catch (_) {
      _failed();
    }
  }

  void toggle() {
    if (!active) return;
    if (_p.playing) {
      _p.pause();
    } else {
      if (_p.processingState == ProcessingState.completed) _p.seek(Duration.zero, index: index);
      _p.play();
    }
  }

  void pause() => _p.pause();

  void seek(Duration d) {
    if (d < Duration.zero) d = Duration.zero;
    if (duration > Duration.zero && d > duration) d = duration;
    _p.seek(d);
  }

  void jump(int seconds) => seek(position + Duration(seconds: seconds));

  void next() {
    if (!hasNext) return;
    _byHand = true;
    _p.seek(Duration.zero, index: index + 1);
  }

  void prev() {
    if (position.inSeconds > 5 || !hasPrev) {
      _p.seek(Duration.zero);
    } else {
      _byHand = true;
      _p.seek(Duration.zero, index: index - 1);
    }
  }

  void goTo(int i, {int from = 0}) {
    if (i < 0 || i >= queue.length) return;
    if (i != index) _byHand = true;
    _p.seek(Duration(seconds: from), index: i);
    _p.play();
  }

  void setSpeed(double s) {
    Store.I.setSpeed(s);
    _p.setSpeed(s);
    notifyListeners();
  }

  void setRepeat(bool on) {
    repeat = on;
    _p.setLoopMode(on ? LoopMode.one : LoopMode.off);
    notifyListeners();
  }

  /// Stops by itself after [minutes]; zero cancels it; -1 stops at the end of this recording.
  void sleepIn(int minutes) {
    _sleep?.cancel();
    sleepAt = null;
    sleepAtEnd = false;
    if (minutes < 0) {
      sleepAtEnd = true;
    } else if (minutes > 0) {
      sleepAt = DateTime.now().add(Duration(minutes: minutes));
      _sleep = Timer(Duration(minutes: minutes), () {
        _p.pause();
        sleepAt = null;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  bool get sleeping => sleepAt != null || sleepAtEnd;

  Future<void> close() async {
    _sleep?.cancel();
    sleepAt = null;
    sleepAtEnd = false;
    final c = current;
    if (c != null) Store.I.keepPlace(c, position.inSeconds, silent: false);
    await _p.stop();
    queue = [];
    index = -1;
    book = null;
    playing = false;
    notifyListeners();
  }
}
