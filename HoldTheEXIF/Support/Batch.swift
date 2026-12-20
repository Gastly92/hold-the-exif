import Foundation

/// One of several photos, cleaned: its
/// copy, or why there's none.
struct Cleaned {
  /// Its place among the photos, from 1.
  let number: Int
  let outcome: Result<Copy, Problem>
  /// Whether it's a Live Photo's still.
  var isLive = false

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
    let kinds = copy?.report
      .kinds(.removed) ?? []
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

  /// Why it has no copy, if it hasn't.
  var problem: Problem? {
    guard case .failure(let problem) =
      outcome
    else { return nil }
    return problem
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

extension Session {
  /// Cleans each photo `sources` give, one
  /// at a time, then shows them all.
  func clean(
    _ sources: [some PhotoSource]
  ) {
    let limit = Opening.batchLimit
    guard sources.count <= limit else {
      refuse(.tooMany)
      return
    }
    run { mine in
      await self.clean(
        sources, request: mine
      )
    }
  }

  /// What another app shares: one photo
  /// opens as usual, several are cleaned
  /// together.
  func open(_ shared: SharedPhoto) {
    switch shared.photos {
    case .failure(let problem):
      refuse(problem)
    case .success(let photos):
      if photos.count > 1 {
        clean(photos)
      } else {
        choose(shared)
      }
    }
  }

  /// Cleans `sources` in turn, showing how
  /// many are done, unless newer work than
  /// `mine` comes.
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
        source,
        number: done.count + 1,
        request: mine
      )
      guard let one, current(mine) else {
        return
      }
      done.append(one)
    }
    show(.batch(done), request: mine)
  }

  /// Whether work numbered `mine` is still
  /// wanted: not cancelled, nothing newer.
  private func current(_ mine: Int) -> Bool {
    mine == request && !Task.isCancelled
  }

  /// The photo `source` gives, checked and
  /// copied as number `number`; nil if
  /// newer work came.
  private func cleaned(
    _ source: some PhotoSource,
    number: Int,
    request mine: Int
  ) async -> Cleaned? {
    let picked: Picked
    do {
      guard let photo =
        try await source.photo()
      else { throw Problem.unreadable }
      picked = photo
    } catch {
      let problem = error as? Problem
      return Cleaned(
        number: number,
        outcome: .failure(
          problem ?? .unreadable
        )
      )
    }
    let made: Result<Copy, Problem>?
    switch await Self.check(picked.bytes) {
    case .success(let found):
      made = await exporter.copy(
        of: found.inspection,
        generation: mine,
        number: number
      )
    case .failure(let problem):
      made = .failure(problem)
    }
    return made.map {
      Cleaned(
        number: number,
        outcome: $0,
        isLive: picked.isLive
      )
    }
  }
}
