import SwiftUI
import Testing
import UIKit
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
@Suite(.serialized)
struct TabShellTests {
    @Test func tabSelectionFollowsRouterToTabBar() async throws {
        let shell = try HostedShell()
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))

        shell.router.selectedTab = .vision
        #expect(shell.router.selectedTab == .vision)
        #expect(await shell.waitForSelectedTab(.vision))
    }

    @Test func openGoalShowsGoalsTab() async throws {
        let shell = try HostedShell()
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))

        shell.router.openGoal(id: UUID())
        #expect(shell.router.selectedTab == .goals)
        #expect(await shell.waitForSelectedTab(.goals))
    }

    @Test func showOnSpreadShowsTodayTab() async throws {
        let shell = try HostedShell()
        defer { shell.close() }
        shell.router.selectedTab = .tasks
        #expect(await shell.waitForSelectedTab(.tasks))

        let week = try #require(PeriodKey(rawValue: "2026-W16"))
        shell.router.showOnSpread(goalID: UUID(), periodKey: week)
        #expect(shell.router.activeSpread == week)
        #expect(await shell.waitForSelectedTab(.today))
        #expect(PeriodKey.day(containing: Date(), timeZone: .current).level == .day)
    }

    @Test func appLaunchOpensTodayOnLocalDayPeriod() throws {
        let before = PeriodKey.day(containing: Date(), timeZone: .current)
        let router = DuoPlannerApp.makeRouter()
        let after = PeriodKey.day(containing: Date(), timeZone: .current)
        #expect(router.selectedTab == .today)
        #expect(router.activeSpread.level == .day)
        #expect([before, after].contains(router.activeSpread))

        let instant = try #require(ISO8601DateFormatter().date(from: "2026-04-15T02:00:00Z"))
        let losAngeles = try #require(TimeZone(identifier: "America/Los_Angeles"))
        #expect(DuoPlannerApp.makeRouter(now: instant, timeZone: losAngeles).activeSpread.rawValue == "2026-04-14")
    }

    @Test(arguments: [PlannerTab.goals, .tasks, .vision])
    func placeholderCopyDoesNotTruncateAtAccessibility3On390ptWidth(tab: PlannerTab) async throws {
        let large = try await hostedPlaceholder(tab: tab, typeSize: .large)
        defer { large.window.isHidden = true }
        let accessibility = try await hostedPlaceholder(tab: tab, typeSize: .accessibility3)
        defer { accessibility.window.isHidden = true }

        #expect(accessibility.scroll.contentSize.width <= accessibility.scroll.bounds.width + 0.5)
        #expect(accessibility.scroll.contentSize.height > large.scroll.contentSize.height)
    }

    @Test func todayDrawsContentAfterLaunch() async throws {
        let shell = try HostedShell()
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))

        let sampleRect = try #require(shell.tabContentSafeRect(), "tab content safe rect missing")
        #expect(!sampleRect.isEmpty, "sample rect empty")

        var foundContrast = false
        let deadline = ContinuousClock.now + .seconds(5)
        while ContinuousClock.now <= deadline {
            let image = try shell.windowSnapshot()
            savePNG(image, named: "duo-today-portrait.png")
            let contrasting = try contrastingPixelCount(in: image, sampleRectInWindow: sampleRect)
            if contrasting >= 100 {
                foundContrast = true
                break
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(foundContrast, "Today content area lacked text-level contrast pixels (need >= 100 at 1x)")
    }

    @Test func verticalTabBarIsIncludedInShellSafeAreaInsets() async throws {
        var logLines: [String] = []
        defer { SafeAreaLog.write(lines: logLines) }
        let shell = try HostedShell()
        defer { shell.close() }
        shell.router.selectedTab = .goals
        #expect(await shell.waitForSelectedTab(.goals))

        var sideBarObserved = false
        let poses: [(String, UIInterfaceOrientationMask, Bool)] = [
            ("landscape", .landscape, true),
            ("portrait", .portrait, false),
        ]
        for (name, mask, landscape) in poses {
            let rotated = try await rotateScene(shell, to: mask, landscape: landscape) { error in
                logLines.append("[safe-area] requestGeometryUpdate(\(name)) error: \(error)")
            }
            if !rotated {
                logLines.append("[safe-area] window did not reach or settle in \(name); size=\(shell.window.bounds.size)")
            }
            #expect(rotated, "window did not reach or settle in \(name)")

            let tabBarController = try #require(shell.tabBarController, "UITabBarController not found")
            let contentView = try #require(tabBarController.selectedViewController?.view)
            let insets = contentView.safeAreaInsets
            let safeRect = contentView.convert(contentView.bounds.inset(by: insets), to: shell.window)
            let bar = try #require(shell.tabBarFrame(), "tab bar frame missing in \(name)")
            let vertical = bar.height > bar.width
            let edge = vertical ? (bar.midX < shell.window.bounds.midX ? "left" : "right") : "bottom"
            logLines.append(
                "[safe-area] pose=\(name) orientation=\(orientationName(shell.scene.effectiveGeometry.interfaceOrientation)) window=\(shell.window.bounds.size) barEdge=\(edge) barFrame=\(bar) insets(top=\(insets.top) left=\(insets.left) bottom=\(insets.bottom) right=\(insets.right)) windowInsets=\(shell.window.safeAreaInsets)"
            )
            let snapshot = try shell.windowSnapshot()
            savePNG(snapshot, named: name == "portrait" ? "duo-shell-portrait.png" : "duo-shell-landscape.png")

            if vertical {
                sideBarObserved = true
                #expect(edge == "left" ? insets.left > insets.right : insets.right > insets.left)
                let strips = verticalTabBarPixelStrips(
                    safeRect: safeRect,
                    windowBounds: shell.window.bounds,
                    barOnLeft: edge == "left"
                )
                let insetCount = try contrastingPixelCount(
                    in: snapshot,
                    sampleRectInWindow: strips.inset,
                    channelThreshold: tabBarPixelChannelThreshold,
                    sampleStep: 1
                )
                let contentCount = try contrastingPixelCount(
                    in: snapshot,
                    sampleRectInWindow: strips.content,
                    channelThreshold: tabBarPixelChannelThreshold,
                    sampleStep: 1
                )
                logLines.append(
                    "[tab-bar-pixels] pose=\(name) inset=\(strips.inset) count=\(insetCount) content=\(strips.content) count=\(contentCount)"
                )
                #expect(
                    insetCount >= 100,
                    "\(name): vertical tab bar inset strip has \(insetCount) contrasting pixels (need >= 100)"
                )
                #expect(
                    contentCount == 0,
                    "\(name): vertical tab bar content probe has \(contentCount) contrasting pixels (need 0)"
                )
            } else {
                #expect(
                    !safeRect.insetBy(dx: 0.5, dy: 0.5).intersects(bar),
                    "\(name): tab bar overlaps the shell safe area"
                )
            }
        }
        #expect(sideBarObserved)
    }
}