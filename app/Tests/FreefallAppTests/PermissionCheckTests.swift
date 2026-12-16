import Foundation
import FreefallCore
import Testing
@testable import FreefallApp

@Suite struct PermissionCheckTests {
    @Test func reportsRoundTripAllStates() {
        for ax in [true, false] {
            for screen in [true, false] {
                for mic in [true, false] {
                    let value = PermissionSnapshot(accessibility: ax, screen: screen, microphone: mic)
                    #expect(PermissionSnapshot.parse(Data((value.output + "\n").utf8)) == value)
                    #expect(value.changes(from: value).isEmpty)
                }
            }
        }
    }

    @Test func partialOrUnexpectedOutputDoesNotClaimPermission() {
        for line in ["", "accessibility=true screen=true", "accessibility=true screen=1 microphone=true",
                     "screen=true accessibility=false microphone=true", "accessibility=true screen=true microphone=true false"] {
            #expect(PermissionSnapshot.parse(Data(line.utf8)) == nil)
        }
    }

    @Test func reportIncludesOnlyChangesAndNeverChangesEffectiveState() {
        let now = PermissionSnapshot(accessibility: false, screen: false, microphone: true)
        let fresh = PermissionSnapshot(accessibility: true, screen: true, microphone: true)
        #expect(fresh.changes(from: now) == [tr("Accessibility"), tr("Screen Recording")])
        #expect(!now.screen && !now.accessibility)
        let revoked = PermissionSnapshot(accessibility: true, screen: true, microphone: false)
        #expect(revoked.changes(from: fresh) == [tr("Microphone")])
    }

    @Test func guidanceDistinguishesMicrophoneFromPanesThatAcceptAppPaths() {
        let all = PermissionSnapshot(accessibility: true, screen: true, microphone: true)
        #expect(all.followUp == tr("All allowed"))
        let mic = PermissionSnapshot(accessibility: true, screen: true, microphone: false)
        #expect(mic.followUp != all.followUp)
        #expect(!mic.followUp.contains("⇧⌘G"))
        for (ax, screen) in [(true, false), (false, true), (false, false)] {
            let missing = PermissionSnapshot(accessibility: ax, screen: screen, microphone: false)
            #expect(missing.followUp.contains("⇧⌘G"))
        }
        #expect(InterfaceLanguage.chinese.translate("Copy path") == "复制路径")
        #expect(InterfaceLanguage.english.translate("Copy path") == "Copy path")
    }
}
