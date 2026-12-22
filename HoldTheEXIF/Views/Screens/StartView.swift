import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Where the app starts: pick media in
/// Photos or Files.
struct StartView: View {
  @Bindable private var session: Session

  init(session: Session) {
    self.session = session
  }

  var body: some View {
    ScrollView {
      VStack(spacing: 24) {
        introduction
        choose
        NavigationLink {
          FormatsView()
        } label: {
          Label(
            "Supported Files",
            systemImage: "info.circle"
          )
          .frame(minHeight: 44)
        }
        Label(
          """
          No uploads. Originals stay \
          untouched.
          """,
          systemImage: "lock.fill"
        )
        .font(.footnote)
        .foregroundStyle(.secondary)
      }
      .multilineTextAlignment(.center)
      .padding(24)
      .fullWidth()
    }
    .navigationTitle("Hold the EXIF")
    .navigationBarTitleDisplayMode(.inline)
    .fileImporter(
      isPresented: $session.isChoosingFile,
      allowedContentTypes: [
        .jpeg, .heic, .png, .webP,
        .quickTimeMovie, .mpeg4Movie,
      ],
      allowsMultipleSelection: true,
      onCompletion: session.importFile
    )
  }

  private var mark: some View {
    Image(systemName: "photo.fill")
      .resizable()
      .scaledToFit()
      .frame(width: 112)
      .foregroundStyle(
        LinearGradient(
          colors: [.cyan, .indigo],
          startPoint: .topTrailing,
          endPoint: .bottomLeading
        )
      )
      .padding(4)
      .background(
        .background,
        in: RoundedRectangle(
          cornerRadius: 14
        )
      )
      .background {
        RoundedRectangle(cornerRadius: 12)
          .fill(.indigo)
          .frame(width: 108, height: 78)
          .offset(x: -10, y: 12)
      }
      .rotationEffect(.degrees(-8))
      .accessibilityHidden(true)
      .overlay(
        alignment: .bottomTrailing
      ) {
        sparkle
      }
      .padding(.vertical, 26)
  }

  private var sparkle: some View {
    Image(systemName: "sparkles")
      .accessibilityHidden(true)
      .font(.title.bold())
      .foregroundStyle(.indigo)
      .padding(8)
      .background(
        .background, in: Circle()
      )
  }

  private var introduction: some View {
    VStack(spacing: 12) {
      mark
      Text("Remove metadata")
        .font(.largeTitle.bold())
        .accessibilityAddTraits(.isHeader)
      Text("""
        Inspect one photo or video, or \
        clean several at once.
        """)
        .foregroundStyle(.secondary)
    }
  }

  /// The most items picked at once.
  private var limit: Int {
    Opening.batchLimit
  }

  private var photos: some View {
    PhotosPicker(
      selection: $session.photoItems,
      maxSelectionCount: limit,
      selectionBehavior: .ordered,
      matching: .any(
        of: [.images, .videos]
      ),
      preferredItemEncoding: .current
    ) {
      Label(
        "Choose from Photos",
        systemImage: "photo.on.rectangle"
      )
      .frame(maxWidth: .infinity)
    }
    .buttonStyle(.borderedProminent)
  }

  private var choose: some View {
    VStack(spacing: 12) {
      photos
      Button {
        session.isChoosingFile = true
      } label: {
        Label(
          "Choose from Files",
          systemImage: "folder"
        )
        .fullWidth()
      }
      .buttonStyle(.bordered)
      Text("""
        Up to \(limit) at once.
        """)
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }
    .font(.headline)
    .controlSize(.large)
    .tint(.indigo)
  }
}
