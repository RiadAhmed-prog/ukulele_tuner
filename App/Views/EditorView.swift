import SwiftUI

struct EditorView: View {
    @EnvironmentObject var model: TunerModel
    let k: CGFloat
    let top: CGFloat

    private var draft: Draft { model.draft ?? Draft(id: nil, name: "", notes: model.physics.base) }
    private var note: Int { draft.notes[draft.string] }
    private var base: Int { model.physics.base[draft.string] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                Text("Name").style(14 * k, .bold).foregroundStyle(Color.muted).frame(height: 20 * k).padding(.top, 10 * k)
                nameField
                title("1. Pick a string")
                HStack(spacing: 8 * k) { ForEach(0..<4, id: \.self) { stringChip($0) } }.padding(.top, 6 * k)
                title("2. Pick its note")
                notes.padding(.top, 6 * k)
                title("The app picks the frequency")
                VStack(spacing: 6 * k) {
                    ForEach([note + 12, note, note - 12], id: \.self) { octave($0) }
                }
                .padding(.top, 6 * k)
                pullCard.padding(.top, 14 * k)
                if draft.id != nil {
                    Button { model.deleteDraft() } label: {
                        Text("Delete this tuning").style(16 * k, .heavy).foregroundStyle(Color.danger)
                            .frame(maxWidth: .infinity).frame(height: 44 * k)
                    }
                    .buttonStyle(Press())
                    .padding(.top, 6 * k)
                }
            }
            .padding(.horizontal, 20 * k)
            .padding(.bottom, 20 * k)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.immediately)
        .padding(.top, max(48 * k, top))
    }

    private var header: some View {
        ZStack {
            Text(draft.id == nil ? "New tuning" : "Edit tuning").style(20 * k, .black)
            HStack {
                Button { model.cancelDraft() } label: { Text("Cancel").style(16 * k, .heavy).frame(height: 44 * k) }
                Spacer()
                Button { model.saveDraft() } label: {
                    Text("Save").style(16 * k, .heavy).foregroundStyle(Color.white)
                        .padding(.horizontal, 18 * k).frame(height: 44 * k).card(.deep, 22 * k)
                }
            }
            .buttonStyle(Press())
        }
    }

    private var nameField: some View {
        TextField("My tuning", text: Binding(get: { draft.name }, set: { model.draft?.name = String($0.prefix(22)) }))
            .font(.system(size: 17 * k, weight: .heavy, design: .rounded))
            .submitLabel(.done)
            .padding(.horizontal, 14 * k)
            .frame(height: 48 * k)
            .card(.white, 14 * k)
            .overlay(RoundedRectangle(cornerRadius: 14 * k, style: .continuous).strokeBorder(Color.switchOff, lineWidth: 2 * k))
            .accessibilityLabel("Tuning name")
    }

    private func title(_ s: String) -> some View {
        Text(s).style(16 * k, .heavy).frame(height: 22 * k).padding(.top, 14 * k)
    }

    private func stringChip(_ i: Int) -> some View {
        let on = draft.string == i
        return Button { model.draft?.string = i } label: {
            VStack(spacing: 0) {
                Text("String \(4 - i)").style(12 * k, .bold).frame(height: 16 * k)
                Text(model.name(draft.notes[i])).style(24 * k, .black).frame(height: 28 * k)
                Text(model.physics.zone(note: draft.notes[i], string: i).word).style(12 * k, .heavy).frame(height: 16 * k)
            }
            .foregroundStyle(on ? Color.white : Color.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 74 * k)
            .card(on ? .deep : .quiet, 16 * k)
        }
        .buttonStyle(Press())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var notes: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6 * k), count: 6), spacing: 6 * k) {
            ForEach(0..<12, id: \.self) { c in
                Chip(label: model.names[c], isOn: NoteName.pitchClass(note) == c, k: k, size: 18, height: 46) {
                    let i = draft.string
                    model.draft?.notes[i] = model.physics.best(string: i, pitchClass: c)
                }
            }
        }
    }

    private func octave(_ n: Int) -> some View {
        let zone = model.physics.zone(n - base), picked = n == note
        let label = picked ? "Picked: \(zone.word.lowercased())" : zone == .stop ? "Blocked: may snap" : "Skipped: too loose"
        let tone: Color = picked ? .ink : zone == .stop ? .danger : .muted
        return HStack(spacing: 10 * k) {
            Text("\(model.hz(n)) Hz").style(18 * k, .black).frame(width: 96 * k, alignment: .leading)
            Text(label).style(14 * k, .heavy).foregroundStyle(tone)
            Spacer(minLength: 0)
            Text("\(Int((StringPhysics.pull(Double(n - base)) * 100).rounded()))% pull").style(14 * k, .bold)
        }
        .lineLimit(1)
        .padding(.horizontal, 14 * k)
        .frame(height: 50 * k)
        .card(picked ? .mintSoft : .white, 14 * k)
        .overlay {
            if picked { RoundedRectangle(cornerRadius: 14 * k, style: .continuous).strokeBorder(Color.deep, lineWidth: 2 * k) }
        }
        .accessibilityElement(children: .combine)
    }

    private func place(_ semitones: Int) -> CGFloat {
        CGFloat(min(0.99, max(0.01, StringPhysics.pull(Double(semitones)) / 2)))
    }

    private var pullCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { g in
                let w = g.size.width, from = place(-4), to = place(model.physics.comfortable)
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(hex: 0xE9B8B3)).frame(height: 10 * k)
                    Capsule().fill(Color.zone).frame(width: (to - from) * w, height: 10 * k).offset(x: from * w)
                    Capsule().fill(Color.ink).frame(width: 6 * k, height: 24 * k).offset(x: place(note - base) * w - 3 * k)
                }
                .frame(height: g.size.height)
            }
            .frame(height: 24 * k)
            HStack {
                Text("Floppy").style(13 * k, .bold)
                Spacer()
                Text("Comfortable pull").style(13 * k, .bold)
                Spacer()
                Text("May snap").style(13 * k, .bold)
            }
            .foregroundStyle(Color.muted)
            .frame(height: 18 * k)
            Text(advice).style(15 * k, .bold).fixedSize(horizontal: false, vertical: true).padding(.top, 6 * k)
        }
        .padding(.horizontal, 16 * k)
        .padding(.vertical, 12 * k)
        .card(.white, 18 * k)
    }

    private var advice: String {
        let letter = model.name(note)
        let better = model.physics.betterString(for: note, than: draft.string).map { " \(letter) sits better on string \(4 - $0)." } ?? ""
        switch model.physics.zone(note - base) {
        case .ok: return "Good for this string."
        case .tight: return "Reachable, but tighter than normal. Go up slowly."
        case .loose: return "Safe, but loose. It may buzz." + better
        case .floppy: return "Too loose to sound good, and the higher \(letter) may snap it." + better
        case .stop: return "These strings can’t safely reach this. Pick the note again."
        }
    }
}
