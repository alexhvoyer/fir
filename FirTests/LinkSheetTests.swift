import Foundation
import Testing
import WebKit
@testable import Fir

/// The link sheet's pages stay out of the tab list until opened as a tab, and keep their web view when they are.
@MainActor @Suite(.serialized) struct LinkSheetTests {
    let page = URL(string: "https://example.com/")!

    private func savedTabIDs() -> [UUID] {
        ((try? SessionStore.load())?.tabs ?? []).map(\.id)
    }

    @Test func aGlanceLeavesTabsAndTheSavedSessionAlone() {
        let model = BrowserModel()
        model.save()
        let tabs = model.tabs.map(\.id)
        let saved = savedTabIDs()
        let glance = model.sheetTab(page, in: model.selected.spaceID)
        model.glance(glance, from: model.selected)
        model.save()
        #expect(model.tabs.map(\.id) == tabs)
        #expect(savedTabIDs() == saved)
        #expect(model.livePages.contains { $0 === glance })
    }

    @Test func openingInAWorkspaceKeepsTheWebView() {
        let model = BrowserModel()
        let glance = model.sheetTab(page, in: nil)
        model.glance(glance, from: model.selected)
        let webView = glance.webView
        model.setTarget(.space("work"), at: 0)
        model.openSheetPage()
        #expect(model.selected === glance)
        #expect(glance.webView === webView)
        #expect(glance.spaceID == "work")
        #expect(model.sheetPages.isEmpty)
        model.close(glance)
    }

    @Test func thisTabAddsNoTab() {
        let model = BrowserModel()
        let source = model.selected
        let count = model.tabs.count
        model.glance(model.sheetTab(page, in: source.spaceID), from: source)
        model.setTarget(.thisTab, at: 0)
        model.openSheetPage()
        #expect(model.tabs.count == count)
        #expect(model.selected === source)
        #expect(model.sheetPages.isEmpty)
    }

    @Test func aPrivateGlanceOpensAPrivateTab() {
        let model = BrowserModel()
        model.open(page, in: BrowserModel.privateSpace)
        let source = model.selected
        #expect(source.isPrivate)
        let glance = model.sheetTab(page, in: source.spaceID)
        model.glance(glance, from: source)
        model.openSheetPage()
        #expect(model.selected === glance)
        #expect(glance.isPrivate)
        model.close(glance)
        model.close(source)
    }

    @Test func atMostFiveGlances() {
        let model = BrowserModel()
        for _ in 0..<6 {
            let from = model.sheetPages.last?.tab ?? model.selected
            model.glance(model.sheetTab(page, in: nil), from: from)
        }
        #expect(model.sheetPages.count == 5)
        // Glances of glances go back to the tab the first came from.
        #expect(model.sheetPages.allSatisfy { $0.source === model.selected })
        model.closeSheetPages()
        #expect(model.sheetPages.isEmpty)
    }

    @Test func linksFromOtherAppsOpenInTheSheetWhenOn() {
        let defaults = UserDefaults.standard
        let before = defaults.object(forKey: SettingsKey.openLinksInSheet)
        defer { defaults.set(before, forKey: SettingsKey.openLinksInSheet) }
        defaults.set(true, forKey: SettingsKey.openLinksInSheet)

        let model = BrowserModel()
        let count = model.tabs.count
        model.openLink(page)
        #expect(model.tabs.count == count)
        #expect(model.sheetPages.count == 1)
        #expect(model.sheetPages.first?.source == nil)

        // A second link takes the first one's place and keeps the workspace picked for it.
        model.setTarget(.space("work"), at: 0)
        let first = model.sheetPages.first?.tab
        model.openLink(URL(string: "https://example.org/")!)
        #expect(model.sheetPages.count == 1)
        #expect(model.sheetPages.first?.tab !== first)
        #expect(model.sheetPages.first?.target == .space("work"))
        model.closeSheetPages()
    }

    @Test func linksFromOtherAppsOpenATabWhenOff() {
        let defaults = UserDefaults.standard
        let before = defaults.object(forKey: SettingsKey.openLinksInSheet)
        defer { defaults.set(before, forKey: SettingsKey.openLinksInSheet) }
        defaults.set(false, forKey: SettingsKey.openLinksInSheet)

        let model = BrowserModel()
        let front = model.selected
        model.openLink(page)
        // A blank tab in front gives way to the page, so the count is no measure.
        #expect(model.selected !== front)
        #expect(model.tabs.contains { $0 === model.selected })
        #expect(model.selected.url == page)
        #expect(model.sheetPages.isEmpty)
        model.close(model.selected)
    }

    @Test func aLinkWithAPrivateTabInFrontIsNotPrivate() {
        let defaults = UserDefaults.standard
        let before = defaults.object(forKey: SettingsKey.openLinksInSheet)
        defer { defaults.set(before, forKey: SettingsKey.openLinksInSheet) }
        defaults.set(true, forKey: SettingsKey.openLinksInSheet)

        let model = BrowserModel()
        model.open(page, in: BrowserModel.privateSpace)
        let privateTab = model.selected
        model.openLink(page)
        #expect(model.sheetPages.first?.tab.isPrivate == false)
        #expect(model.sheetPages.first?.target != .space(BrowserModel.privateSpace))
        model.closeSheetPages()
        model.close(privateTab)
    }
}
