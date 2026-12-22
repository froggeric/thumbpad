import SwiftUI

struct WatchControlView: View {
    @EnvironmentObject private var connection: WatchConnection

    var body: some View {
        GeometryReader { geometry in
            let isCompact = geometry.size.width < 180
            let controlSpacing: CGFloat = isCompact ? 4 : 6

            VStack(spacing: isCompact ? 3 : 4) {
                HStack(spacing: controlSpacing) {
                    VStack(spacing: controlSpacing) {
                        commandButton(.togglePlayback, icon: "playpause.fill")

                        HStack(spacing: controlSpacing) {
                            commandButton(.volumeDown, icon: "speaker.minus.fill")
                            commandButton(.volumeUp, icon: "speaker.plus.fill")
                        }
                    }
                    .frame(maxWidth: .infinity)

                    VStack(spacing: controlSpacing) {
                        commandButton(.previous, icon: "chevron.up")
                        commandButton(.next, icon: "chevron.down")
                    }
                    .frame(maxWidth: .infinity)
                }
                .frame(maxHeight: .infinity)

                status
                    .padding(.bottom, 4)
            }
            .padding(.horizontal, isCompact ? 2 : 4)
            .padding(.top, 2)
            .ignoresSafeArea(.container, edges: .bottom)
        }
        .containerBackground(.black, for: .navigation)
        .background(Color.black.ignoresSafeArea())
    }

    private var status: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(connection.status.isAvailable ? Color.white : Color.gray)
                .frame(width: 6, height: 6)
            Text(connection.status.title)
                .font(.caption2)
                .foregroundStyle(Color.gray)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(height: 12)
        .accessibilityElement(children: .combine)
    }

    private func commandButton(_ command: WatchCommand, icon: String) -> some View {
        Button {
            connection.send(command)
        } label: {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(WatchCommandButtonStyle())
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityLabel(accessibilityLabel(for: command))
    }

    private func accessibilityLabel(for command: WatchCommand) -> String {
        switch command {
        case .previous: "Previous video"
        case .togglePlayback: "Play or pause"
        case .next: "Next video"
        case .volumeDown: "Volume down"
        case .volumeUp: "Volume up"
        }
    }
}

private struct WatchCommandButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Color.white.opacity(0.24) : Color.white.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

#Preview {
    WatchControlView()
        .environmentObject(WatchConnection())
}
