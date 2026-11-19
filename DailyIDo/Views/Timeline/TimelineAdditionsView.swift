import SwiftUI

// Things the couple adds to a built timeline: their own lines and their
// vendors' contact details.

extension TimelineItem {
    /// The row label. Partner lines lead with the partner's name, since rows
    /// don't carry a "who" tag.
    var displayLabel: String {
        if case .partner = track { return "\(trackName): \(label)" }
        return label
    }
}

// MARK: - Custom lines

struct CustomItemEditor: View {
    @ObservedObject var store: TimelineStore
    let isNew: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var item: CustomTimelineItem
    @State private var time: Date
    @State private var confirmDelete = false

    init(item: CustomTimelineItem, isNew: Bool, store: TimelineStore) {
        self.store = store
        self.isNew = isNew
        _item = State(initialValue: item)
        _time = State(initialValue: item.time.date())
    }

    /// Times before 5 AM count as after midnight (an after-party, a late shuttle).
    private var pickedTime: TimeOfDay {
        let picked = TimeOfDay(date: time)
        return picked.minutes < 5 * 60 ? picked + 1440 : picked
    }

    private var canSave: Bool {
        !item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        SubLabel(text: "What's happening?")
                        AnswerTextField(placeholder: "e.g. Sparkler photos", text: $item.title)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        SubLabel(text: "Time")
                        DatePicker("", selection: $time, displayedComponents: .hourAndMinute)
                            .datePickerStyle(.wheel)
                            .labelsHidden()
                            .frame(maxWidth: .infinity)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        SubLabel(text: "Note (optional)")
                        AnswerTextField(placeholder: "Where, who, what to bring", text: $item.note.orEmpty)
                    }

                    if !isNew {
                        Button(action: {
                            HapticManager.shared.buttonTap()
                            confirmDelete = true
                        }) {
                            Label("Delete this item", systemImage: "trash")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(TimelineStyle.rose)
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(20)
            }
            .navigationTitle(isNew ? "Add to your timeline" : "Edit item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(TimelineStyle.secondary)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isNew ? "Add" : "Save") {
                        HapticManager.shared.success()
                        item.time = pickedTime
                        store.saveCustomItem(item)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(canSave ? TimelineStyle.rose : TimelineStyle.secondary.opacity(0.5))
                    .disabled(!canSave)
                }
            }
            .confirmationDialog("Delete this item?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    store.deleteCustomItem(id: item.id)
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
        }
        .presentationDetents([.large])
    }
}

// MARK: - Vendor contacts

struct VendorContactsSection: View {
    let contacts: [VendorContact]
    let onAdd: () -> Void
    let onEdit: (VendorContact) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Vendor contacts")
                .font(TimelineStyle.title(24))
                .foregroundColor(TimelineStyle.ink)

            if contacts.isEmpty {
                Text("Keep every vendor's name, phone and email with your timeline so they're handy on the day.")
                    .font(.system(size: 15))
                    .foregroundColor(TimelineStyle.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: 0) {
                    ForEach(contacts.indices, id: \.self) { index in
                        VendorContactRow(contact: contacts[index]) {
                            HapticManager.shared.buttonTap()
                            onEdit(contacts[index])
                        }
                        if index < contacts.count - 1 {
                            Divider()
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 18).fill(TimelineStyle.card))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(TimelineStyle.border, lineWidth: 1))
            }

            SecondaryButton(title: "Add a vendor", action: onAdd)
        }
    }
}

private struct VendorContactRow: View {
    let contact: VendorContact
    let onTap: () -> Void

    private func trimmed(_ value: String?) -> String? {
        let value = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        return (value?.isEmpty == false) ? value : nil
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(contact.category.label.uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.4)
                        .foregroundColor(TimelineStyle.secondary)
                    Text(trimmed(contact.businessName) ?? contact.category.label)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(TimelineStyle.text)
                        .multilineTextAlignment(.leading)
                    if let name = trimmed(contact.contactName) {
                        Text(name)
                            .font(.system(size: 13))
                            .foregroundColor(TimelineStyle.secondary)
                    }
                    if let notes = trimmed(contact.notes) {
                        Text(notes)
                            .font(.system(size: 13))
                            .foregroundColor(TimelineStyle.secondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())

            HStack(spacing: 8) {
                if let phone = trimmed(contact.phone),
                   let url = URL(string: "tel:" + phone.filter { $0.isNumber || $0 == "+" }) {
                    contactButton("phone.fill", url: url)
                }
                if let email = trimmed(contact.email), let url = URL(string: "mailto:" + email) {
                    contactButton("envelope.fill", url: url)
                }
            }
        }
        .padding(.vertical, 10)
    }

    private func contactButton(_ icon: String, url: URL) -> some View {
        Link(destination: url) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(TimelineStyle.ink)
                .frame(width: 36, height: 36)
                .background(Circle().fill(TimelineStyle.cream))
        }
    }
}

struct VendorContactEditor: View {
    @ObservedObject var store: TimelineStore
    let isNew: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var contact: VendorContact
    @State private var confirmDelete = false

    init(contact: VendorContact, isNew: Bool, store: TimelineStore) {
        self.store = store
        self.isNew = isNew
        _contact = State(initialValue: contact)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        SubLabel(text: "Type of vendor")
                        Menu {
                            Picker("Type of vendor", selection: $contact.category) {
                                ForEach(VendorCategory.allCases, id: \.self) { category in
                                    Text(category.label).tag(category)
                                }
                            }
                        } label: {
                            HStack {
                                Text(contact.category.label)
                                    .font(.system(size: 16))
                                    .foregroundColor(TimelineStyle.text)
                                Spacer()
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.system(size: 13))
                                    .foregroundColor(TimelineStyle.secondary)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 48)
                            .background(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.3), lineWidth: 1.2))
                        }
                    }

                    field("Business name", placeholder: "e.g. Lilac & Lace Florals", text: $contact.businessName)
                    field("Contact person", placeholder: "Name", text: $contact.contactName.orEmpty)
                    field("Phone", placeholder: "Phone number", text: $contact.phone.orEmpty)
                        .keyboardType(.phonePad)
                    field("Email", placeholder: "Email address", text: $contact.email.orEmpty)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    field("Notes", placeholder: "Arrival time, balance due, day-of contact", text: $contact.notes.orEmpty)

                    if !isNew {
                        Button(action: {
                            HapticManager.shared.buttonTap()
                            confirmDelete = true
                        }) {
                            Label("Delete this vendor", systemImage: "trash")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(TimelineStyle.rose)
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(20)
            }
            .navigationTitle(isNew ? "Add a vendor" : "Edit vendor")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(TimelineStyle.secondary)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isNew ? "Add" : "Save") {
                        HapticManager.shared.success()
                        store.saveVendorContact(contact)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(TimelineStyle.rose)
                }
            }
            .confirmationDialog("Delete this vendor?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    store.deleteVendorContact(id: contact.id)
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
        }
        .presentationDetents([.large])
    }

    private func field(_ label: String, placeholder: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SubLabel(text: label)
            AnswerTextField(placeholder: placeholder, text: text)
        }
    }
}
