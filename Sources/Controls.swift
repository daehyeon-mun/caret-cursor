import SwiftUI

final class Preferences: ObservableObject {
    private let defaults: UserDefaults
    @Published var hat: Hat { didSet { defaults.set(hat.rawValue, forKey: "hat") } }
    @Published var size: Double { didSet { defaults.set(size, forKey: "size") } }
    @Published var glasses: Glasses { didSet { defaults.set(glasses.rawValue, forKey: "glasses") } }
    @Published var enabled = true

    init(_ defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: ["hat": 1, "size": 58.0])
        hat = Hat(rawValue: defaults.integer(forKey: "hat")) ?? .santa
        glasses = Glasses(rawValue: defaults.integer(forKey: "glasses")) ?? .auto
        size = min(112, max(32, defaults.double(forKey: "size")))
    }
}

private struct PreviewStage: NSViewRepresentable {
    let stage: Stage
    func makeNSView(context: Context) -> Stage { stage }
    func updateNSView(_ nsView: Stage, context: Context) {}
}

struct Controls: View {
    @ObservedObject var preferences: Preferences
    let stage: Stage
    let icons: [NSImage]
    let perform: (Move) -> Void

    private let ink = Color(red: 0.07, green: 0.15, blue: 0.27)
    private let paper = Color(red: 0.959, green: 0.966, blue: 0.98)
    private let blue = Color(red: 0, green: 0.38, blue: 0.91)
    private let reactions: [(Move, String, String, Color)] = [
        (.jump, "Jump", "arrow.up", .blue), (.love, "Love", "heart.fill", .pink),
        (.dizzy, "Dizzy", "tornado", .orange), (.fart, "Fart", "wind", .green),
        (.sleep, "Nap", "moon.zzz.fill", .indigo)
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable().frame(width: 34, height: 34).accessibilityHidden(true)
                Text("Caret Cursor").font(.system(size: 19, weight: .bold, design: .rounded))
                Spacer()
                Toggle("Follow pointer", isOn: $preferences.enabled)
                    .toggleStyle(.switch).labelsHidden().help("Follow pointer")
            }
            .padding(.horizontal, 20).frame(height: 54)
            PreviewStage(stage: stage)
                .frame(height: 203).contentShape(Rectangle())
                .onTapGesture { perform(.wink) }
                .help("Click for a wink")
            HStack(spacing: 8) {
                ForEach(Hat.allCases, id: \.self) { hat in
                    let selected = preferences.hat == hat
                    Button {
                        preferences.hat = hat
                        perform(.idle)
                    } label: {
                        VStack(spacing: 2) {
                            Image(nsImage: icons[hat.rawValue]).resizable().frame(width: 54, height: 54)
                                .padding(.vertical,-7)
                            Text(["Bare", "Santa", "Beanie", "Gang"][hat.rawValue])
                                .foregroundStyle(selected ? blue : ink)
                        }
                        .frame(maxWidth: .infinity).frame(height: 76)
                        .background(selected ? blue.opacity(0.07) : .white, in: .rect(cornerRadius: 15))
                        .overlay(RoundedRectangle(cornerRadius: 15).stroke(selected ? blue : ink.opacity(0.055),
                                                                         lineWidth: selected ? 2 : 1))
                    }
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 18)
            HStack(spacing: 10) {
                Image(systemName: "sunglasses.fill").font(.system(size: 18))
                Picker("Sunglasses", selection: $preferences.glasses) {
                    ForEach(Glasses.allCases, id: \.self) { mode in
                        Text(["Auto","On","Up","Off"][mode.rawValue]).tag(mode)
                    }
                }.labelsHidden().pickerStyle(.segmented)
                    .help("Auto changes with each reaction. Up lifts the glasses onto the forehead.")
                    .onChange(of: preferences.glasses) { _,_ in perform(.idle) }
            }.padding(.horizontal, 21).padding(.top, 16)
            HStack(spacing: 12) {
                Image(systemName: "minus.magnifyingglass")
                Slider(value: $preferences.size, in: 32...112) { Text("Cursor size") }.labelsHidden()
                Image(systemName: "plus.magnifyingglass")
            }.foregroundStyle(ink.opacity(0.65)).padding(.horizontal, 23).frame(height: 54)
            HStack(spacing: 3) {
                ForEach(reactions, id: \.0) { move, title, symbol, color in
                    Button { perform(move) } label: {
                        VStack(spacing: 7) {
                            Image(systemName: symbol).font(.system(size: 19, weight: .bold))
                                .foregroundStyle(color).frame(height: 22)
                            Text(title).font(.system(size: 11,weight:.medium,design:.rounded))
                        }
                        .frame(maxWidth: .infinity).frame(height: 65).contentShape(Rectangle())
                    }
                }
            }
            .padding(.horizontal, 6).background(.white, in: .rect(cornerRadius: 16))
            .padding(.horizontal, 18)
            HStack {
                Menu("More moves") {
                    ForEach([Move.walk,.run,.tap,.wink,.drag,.roll,.sit,.stretch,.wake,.play], id: \.self) { move in
                        Button(move.rawValue.capitalized) { perform(move) }
                    }
                }.menuStyle(.borderlessButton).fixedSize()
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.keyboardShortcut("q")
                Button("Done") { stage.window?.orderOut(nil) }
                    .foregroundStyle(blue).keyboardShortcut(.cancelAction).padding(.leading, 9)
            }.foregroundStyle(ink.opacity(0.7)).padding(.horizontal,22).frame(height: 48)
        }
        .frame(width: 344).background(paper).foregroundStyle(ink).buttonStyle(.plain)
        .font(.system(size: 13, weight: .semibold, design: .rounded))
        .tint(blue).environment(\.colorScheme, .light)
    }
}
