import Foundation

/// One of several photos or videos,
/// cleaned: its copy, or why there's none.
struct Cleaned {
  /// Its place among them all, from 1.
  let number: Int
  /// Its place among the photos, or among
  /// the videos, from 1: what it's named.
  let named: Int
  let outcome: Result<Copy, Problem>
  /// Whether it's a Live Photo's still.
  var isLive = false
  /// Whether it's a video.
  var isVideo = false

  /// Its copy, if one was made.
  var copy: Copy? {
    try? outcome.get()
  }

  /// Whether its copy passed the check.
  var passed: Bool {
    copy?.report.isClean == true
  }

  /// What was removed from its copy.
  var summary: String {
    copy?.report.removalSummary ?? ""
  }
}

extension Report {
  var removalSummary: String {
    let kinds = self.kinds(.removed)
    guard !kinds.isEmpty else {
      return String(
        localized: "Nothing needed removing"
      )
    }
    return String(
      localized: """
        Removed \(kinds.count) kinds of data
        """
    )
  }
}

extension Cleaned {
  /// Why it has no copy, if it hasn't.
  var problem: Problem? {
    guard case .failure(let problem) =
      outcome
    else { return nil }
    return problem
  }

  /// Whether a video of `all` passed.
  static func passedVideo(
    _ all: [Self]
  ) -> Bool {
    all.contains { $0.passed && $0.isVideo }
  }

  /// What a list of `all` is headed:
  /// photos, videos or both.
  static func heading(
    _ all: [Self]
  ) -> String {
    guard all.contains(where: \.isVideo)
    else {
      return String(localized: "Photos")
    }
    return all.allSatisfy(\.isVideo)
      ? String(localized: "Videos")
      : String(
        localized: "Photos and Videos"
      )
  }

  /// The copies of `all` that passed, to
  /// share.
  static func passed(
    _ all: [Self]
  ) -> [URL] {
    all.filter(\.passed)
      .compactMap(\.copy?.url)
  }
}

extension Copy {
  /// Its picture to show: the one drawn
  /// when it was checked, or drawn again
  /// from its file.
  var preview: Drawing? {
    guard redraws,
      let data = try? Data(contentsOf: url)
    else { return drawing }
    return try? Checked.of([UInt8](data))
      .get().drawing
  }

  /// The same copy as one of several: a
  /// photo's without its drawing, which is
  /// a few megabytes each.
  var light: Self {
    guard drawing != nil else {
      return self
    }
    return Self(
      url: url,
      report: report,
      drawing: nil,
      redraws: true
    )
  }
}

extension Session {
  /// Cleans each photo or video `sources`
  /// give, however many, one at a time,
  /// then shows them all.
  func clean(
    _ sources: [some PhotoSource]
  ) {
    run { mine in
      await self.clean(
        sources, request: mine
      )
    }
  }

  /// What another app shares: one photo
  /// or video opens as usual, several are
  /// cleaned together.
  func open(_ shared: SharedPhoto) {
    let each = shared.photos
    if each.count > 1 {
      clean(each)
    } else {
      choose(shared, video: shared.isVideo)
    }
  }

  /// Cleans `sources` in turn, showing how
  /// many are done, unless newer work than
  /// `mine` comes. It stops where storage
  /// runs out: the rest are listed without
  /// a copy, unread.
  func clean(
    _ sources: [some PhotoSource],
    request mine: Int
  ) async {
    await exporter.clear(generation: mine)
    let count = sources.count
    var done: [Cleaned] = []
    for source in sources {
      guard current(mine) else {
        return
      }
      let next = Stage.cleaning(
        done: done.count, count: count
      )
      show(next, request: mine)
      let one = await cleaned(
        source, after: done, request: mine
      )
      guard let one, current(mine) else {
        return
      }
      done.append(one)
      if one.problem == .noSpace {
        let rest = sources.dropFirst(
          done.count
        )
        done = await Self.listing(
          Array(rest), after: done
        )
        break
      }
    }
    show(.batch(done), request: mine)
  }

  /// `done`, then each of `rest` (never
  /// read, as storage ran out), numbered
  /// on, without a copy.
  private static func listing(
    _ rest: [some PhotoSource],
    after done: [Cleaned]
  ) async -> [Cleaned] {
    var all = done
    for source in rest {
      let video = await source.isVideo
      let named = all.filter {
        $0.isVideo == video
      }
      .count + 1
      all.append(Cleaned(
        number: all.count + 1,
        named: named,
        outcome: .failure(.noSpace),
        isVideo: video
      ))
    }
    return all
  }

  /// Whether work numbered `mine` is still
  /// wanted: not cancelled, nothing newer.
  private func current(_ mine: Int) -> Bool {
    mine == request && !Task.isCancelled
  }

  /// The photo or video `source` gives,
  /// checked and copied after `done`,
  /// numbered among its own kind; nil if
  /// newer work came.
  private func cleaned(
    _ source: some PhotoSource,
    after done: [Cleaned],
    request mine: Int
  ) async -> Cleaned? {
    let loaded = await picked(
      from: source, request: mine
    )
    let checked: Result<Inspection, Problem>
    var live = false
    // A hint before it loads, so a video
    // that fails still says so; what it
    // turns out to be wins.
    var video = await source.isVideo
    switch loaded {
    case nil:
      return nil
    case .failure(let problem):
      checked = .failure(problem)
    case .success(.photo(let photo)):
      live = photo.isLive
      video = false
      let bytes = photo.bytes
      checked = await Self.check(bytes)
        .map(\.inspection)
    case .success(.video(let url)):
      video = true
      checked = await Self.inspect(
        video: url
      )
    }
    let named = done.filter {
      $0.isVideo == video
    }
    .count + 1
    let made = await copy(
      checked, number: named, request: mine
    )
    return made.map {
      Cleaned(
        number: done.count + 1,
        named: named,
        outcome: $0.map(\.light),
        isLive: live,
        isVideo: video
      )
    }
  }

  /// What `source` gives, or why not; nil
  /// if newer work came while it loaded,
  /// so it's never inspected (a video kept
  /// for it is deleted).
  func picked(
    from source: some PhotoSource,
    request mine: Int
  ) async -> Result<Pick, Problem>? {
    let loaded: Result<Pick, Problem>
    do {
      let pick = try await source.pick()
      guard let pick else {
        throw Problem.unreadable
      }
      loaded = .success(pick)
    } catch {
      let problem = error as? Problem
      loaded = .failure(
        problem ?? .unreadable
      )
    }
    guard current(mine) else {
      if case .success(.video(let url)) =
        loaded {
        Videos.drop(url)
      }
      return nil
    }
    return loaded
  }

  /// What `checked` found, copied as
  /// number `number`; nil if newer work
  /// came.
  private func copy(
    _ checked: Result<Inspection, Problem>,
    number: Int,
    request mine: Int
  ) async -> Result<Copy, Problem>? {
    switch checked {
    case .success(let found):
      return await exporter.copy(
        of: found,
        generation: mine,
        number: number
      )
    case .failure(let problem):
      return .failure(problem)
    }
  }
}
