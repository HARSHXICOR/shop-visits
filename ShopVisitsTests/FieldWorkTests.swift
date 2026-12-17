import Foundation
import os
import SwiftData
import Testing
import UIKit
@testable import ShopVisits

/// Orders, payments, contacts, photos, targets and reminders.
@MainActor
struct FieldWorkTests {
    private let store: VisitStore
    private let userID = UUID().uuidString // targets are cached per user

    init() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).store")
        store = VisitStore(container: try ModelContainer(for: Visit.self, configurations: ModelConfiguration(url: url)), ownerID: userID)
    }

    private func today(api: any VisitAPI = StubVisitAPI(latency: .zero) { .online },
                       reminders: (any ReminderScheduling)? = nil) -> (TodayViewModel, SyncEngine) {
        let engine = SyncEngine(store: store, api: api, sleep: { _ in throw CancellationError() })
        return (TodayViewModel(user: AppUser(id: userID, name: "Agent", email: nil), isDemo: true, store: store,
                               engine: engine, reminders: reminders), engine)
    }

    private func form(_ today: TodayViewModel, _ name: String = "Corner Shop", _ outcome: Outcome = .orderPlaced) -> LogVisitViewModel {
        let form = today.makeLogVisitViewModel()
        form.shopName = name
        form.outcome = outcome
        return form
    }

    private func photo() -> Data {
        UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 900)).jpegData(withCompressionQuality: 1) {
            UIColor.red.setFill()
            $0.fill(CGRect(x: 0, y: 0, width: 1200, height: 900))
        }
    }

    // MARK: Money

    @Test func amountsAreReadExactlyOrNotAtAll() {
        let india = Locale(identifier: "en_IN")
        #expect(Money.paise(from: "99.50", locale: india) == 9950)
        #expect(Money.paise(from: " 1,20,000 ", locale: india) == 1_20_000_00)
        #expect(Money.paise(from: "0.29", locale: india) == 29)
        for wrong in ["", "abc", "12abc", "-5", "1.234", "1.2.3", "999999999"] {
            #expect(Money.paise(from: wrong, locale: india) == nil, "\(wrong)")
        }
        #expect(Money.paise(from: "99,50", locale: Locale(identifier: "de_DE")) == 9950)
        #expect(Money.paise(from: Money.typed(123_450, locale: india), locale: india) == 123_450)
    }

    // MARK: Orders and payments

    @Test func balanceIsOrdersMinusPayments() throws {
        let (today, _) = today()
        let order = form(today)
        order.addItem(OrderItem(name: "Tea", quantity: 1, pricePaise: 120_00))
        order.items[0].quantity = 3
        order.collected = "100"
        #expect(order.orderTotal == 360_00)
        #expect(order.balanceAfter == 260_00)
        #expect(order.save())
        #expect(today.shops.first?.balancePaise == 260_00)

        let payment = form(today, "Corner Shop", .noOrder)
        payment.collected = "300"
        #expect(payment.balanceAfter == -40_00) // paid ahead
        #expect(payment.save())
        #expect(today.shops.first?.balancePaise == -40_00)
        #expect(today.month == MonthProgress(visits: try store.all(), since: .distantPast))
        #expect(today.month.salesPaise == 360_00 && today.month.collectedPaise == 400_00)
    }

    @Test func aHalfFilledItemOrWrongPaymentStopsTheSave() {
        let (today, _) = today()
        let form = form(today)
        form.addItem()
        #expect(form.canSave) // an untouched line is ignored
        form.items[0].name = "Tea"
        #expect(!form.canSave)
        form.items[0].price = "12"
        #expect(form.canSave)
        form.collected = "ten"
        #expect(!form.canSave)
    }

    @Test func itemsAreOnlySavedOnAnOrderAndOfferedNextTime() throws {
        let (today, _) = today()
        let order = form(today)
        order.addItem(OrderItem(name: "Tea", quantity: 1, pricePaise: 120_00))
        order.outcome = .noOrder
        #expect(order.save())
        #expect(try store.all()[0].items.isEmpty)

        let second = form(today)
        second.addItem(OrderItem(name: "Tea", quantity: 1, pricePaise: 120_00))
        #expect(second.save())
        #expect(today.makeLogVisitViewModel().pastItems.map(\.name) == ["Tea"])
    }

    // MARK: Contacts

    @Test func phoneNumbersGetACountryCode() {
        func digits(_ phone: String) -> String? { ShopContact(phone: phone).internationalDigits }
        #expect(digits("98765 43210") == "919876543210")
        #expect(digits("098765-43210") == "919876543210")
        #expect(digits("+91 98765 43210") == "919876543210")
        #expect(digits("0044 20 7946 0958") == "442079460958")
        #expect(digits("+44 20 7946 0958") == "442079460958")
        #expect(digits("12") == nil)
        #expect(ShopContact(phone: "9876543210").whatsAppURL?.absoluteString == "https://wa.me/919876543210")
    }

    @Test func aContactIsFilledInAndOnlyRecordedWhenItChanges() throws {
        let (today, _) = today()
        let first = form(today)
        first.contact = ShopContact(name: "Asha", phone: "9876543210")
        #expect(first.save())

        let second = form(today)
        #expect(second.contact.name == "Asha")
        second.shopName = "Corner Shop 2" // a different shop
        #expect(second.contact.isEmpty)
        second.shopName = "Corner Shop"
        #expect(second.save())
        #expect(try store.all()[0].contact == nil)
        #expect(today.shops.first?.contact.name == "Asha") // still known

        let third = form(today)
        third.contact.phone = "9000000000"
        #expect(third.save())
        #expect(today.shops.first?.contact == ShopContact(name: "Asha", phone: "9000000000"))
    }

    // MARK: Photos

    @Test func photosAreShrunk() async throws {
        let big = UIGraphicsImageRenderer(size: CGSize(width: 1500, height: 1000)).jpegData(withCompressionQuality: 1) { _ in }
        let small = try #require(await PhotoCompressor.jpeg(from: big))
        let size = try #require(UIImage(data: small)).size
        #expect(max(size.width, size.height) == CGFloat(PhotoCompressor.maxPixels))
        #expect(small.count < big.count)
        #expect(await PhotoCompressor.jpeg(from: Data("no".utf8)) == nil)
    }

    @Test func photosWaitForSignalAndAreSentAfterTheirVisit() async throws {
        let mode = OSAllocatedUnfairLock(initialState: SignalMode.offline)
        let api = StubVisitAPI(latency: .zero) { mode.withLock { $0 } }
        let visit = Visit(shopName: "Corner Shop", outcome: .noOrder, note: "")
        try store.add(visit, photos: [VisitPhoto(kind: .shelf, jpeg: photo()), VisitPhoto(kind: .bill, jpeg: photo())])
        let (today, engine) = today(api: api)

        await engine.sync()
        #expect(today.unsyncedCount == 1)
        #expect(await api.photos.isEmpty)

        mode.withLock { $0 = .flaky } // every other reply is lost
        for _ in 0..<6 where !visit.isFullySynced { await engine.sync() }
        #expect(visit.isFullySynced)
        #expect(await api.photos.count == 2)
        #expect(await api.photos.values.allSatisfy { $0.visitID == visit.id })
        #expect(today.status(of: visit) == .synced)
    }

    @Test func aVisitIsNotSyncedUntilItsPhotosAre() async throws {
        let visit = Visit(shopName: "Corner Shop", outcome: .noOrder, note: "")
        try store.add(visit, photos: [VisitPhoto(kind: .shelf, jpeg: photo())])
        let (today, engine) = today(api: NoPhotosAPI())
        await engine.sync()
        #expect(visit.syncedAt != nil)
        #expect(today.status(of: visit) == .sendingPhotos)
        #expect(today.unsyncedCount == 1) // so signing out still warns
    }

    @Test func theFormKeepsAPhotoWithItsVisit() async throws {
        let (today, _) = today()
        let form = form(today)
        let original = photo()
        await form.addPhoto(.bill) { original }
        await form.addPhoto(.bill) { nil }
        #expect(form.photoFailed)
        #expect(form.save())
        let saved = try #require(try store.all().first)
        #expect(saved.photos.map(\.kind) == ["Bill"])
        #expect(saved.photosToSend == 1)
    }

    // MARK: Targets

    @Test func theTargetIsKeptForWhenThereIsNoSignal() async {
        let (today, engine) = today()
        await engine.sync(downloading: true)
        #expect(today.target?.visits == 100)
        #expect(self.today().0.target == today.target) // a relaunch, before any sync
        #expect(TargetCache(ownerID: userID).load(month: "2000-01-01") == nil)
        #expect(TargetCache(ownerID: "someone else").load(month: DayString.month(of: .now)) == nil)
    }

    // MARK: Reminders

    @Test func oneReminderPerMorningStillToCome() throws {
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: .now)
        func add(_ name: String, due: Int) throws {
            let day = calendar.date(byAdding: .day, value: due, to: midnight)!
            try store.add(Visit(shopName: name, outcome: .followUp, note: "", followUpOn: DayString.make(from: day)))
        }
        try add("Late", due: -1)
        try add("Today", due: 0)
        try add("B", due: 1)
        try add("A", due: 1)
        let (today, _) = today()

        let early = calendar.date(byAdding: .hour, value: 8, to: midnight)!
        let plan = Reminder.plan(for: today.shops, now: early)
        #expect(plan.map(\.title) == ["Follow-up due today", "2 follow-ups due today"])
        #expect(plan.last?.body == ["A", "B"].formatted(.list(type: .and)))
        #expect(Reminder.plan(for: today.shops, now: early.addingTimeInterval(7200)).count == 1) // past 9
    }

    // MARK: Settings

    @Test func choicesAreKeptForEachUser() {
        let settings = FeatureSettings(userID: userID)
        #expect(!settings.isSetUp)
        #expect(settings.enabled == Set(Feature.allCases).subtracting([.notes]))
        settings.set(.photos, on: false)
        settings.set(.notes, on: true)
        settings.finishSetUp()
        let reopened = FeatureSettings(userID: userID)
        #expect(reopened.isSetUp)
        #expect(reopened.enabled == Set(Feature.allCases).subtracting([.photos]))
        #expect(FeatureSettings(userID: UUID().uuidString).enabled.contains(.photos))
    }

    @Test func switchingOffHidesButNeverDeletes() throws {
        let (today, _) = today()
        let first = form(today)
        first.contact.phone = "9876543210"
        first.addItem(OrderItem(name: "Tea", quantity: 1, pricePaise: 120_00))
        #expect(first.save())

        for feature in Feature.allCases { today.setFeature(feature, on: false) }
        let second = form(today, "Corner Shop", .noOrder)
        #expect(second.features.isEmpty)
        #expect(second.balanceAfter == nil)
        #expect(second.save())
        #expect(today.shops.first?.contact.phone == "9876543210")
        #expect(today.shops.first?.balancePaise == 120_00)
    }

    @Test func switchingRemindersOffCancelsThem() {
        let reminders = FakeReminders()
        let (today, _) = today(reminders: reminders)
        #expect(form(today, "Corner Shop", .followUp).save())
        today.setFeature(.reminders, on: false)
        #expect(reminders.waiting.isEmpty)
        today.setFeature(.reminders, on: true)
        #expect(reminders.waiting.count == 1)
    }

    @Test func remindersFollowTheVisitsAndStopAtSignOut() {
        let reminders = FakeReminders()
        let (today, _) = today(reminders: reminders)
        #expect(reminders.asked == false)
        #expect(form(today, "Corner Shop", .followUp).save())
        #expect(reminders.waiting.count == 1 && reminders.asked) // asked only once it makes sense
        #expect(form(today, "Corner Shop", .noOrder).save())
        #expect(reminders.waiting.isEmpty)
        #expect(form(today, "Corner Shop", .followUp).save())
        today.stop()
        #expect(reminders.waiting.isEmpty)
    }
}

private final class FakeReminders: ReminderScheduling {
    var waiting: [Reminder] = []
    var asked = false
    func isDenied() async -> Bool { false }
    func replace(with reminders: [Reminder], asking: Bool) {
        waiting = reminders
        asked = asked || asking
    }
}

private struct NoPhotosAPI: VisitAPI {
    func send(_ visit: VisitPayload) async throws {}
    func send(_ photo: PhotoPayload) async throws { throw URLError(.timedOut) }
}
