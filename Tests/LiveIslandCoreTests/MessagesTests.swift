import Foundation
import Testing
@testable import LiveIslandCore

/// Made-up people and groups only: never real names, numbers or messages.
enum MessageFixture {
    static let now = Date(timeIntervalSince1970: 1_792_000_000)

    static let sam = ConversationRef(service: .whatsApp, id: "447700900123@s.whatsapp.net", name: "Sam",
                                     handle: "447700900123")
    static let studio = ConversationRef(service: .whatsApp, id: "120363000000000000@g.us", name: "Studio group", isGroup: true)

    static func message(_ serial: Int64 = 10, from conversation: ConversationRef = sam, sender: String? = nil,
                        kind: MessageKind = .text, text: String? = "See you at 8", age: TimeInterval = 5,
                        duration: TimeInterval? = nil, muted: Bool = false, archived: Bool = false) -> IncomingMessage {
        IncomingMessage(service: .whatsApp, serial: serial, conversation: conversation, sender: sender, kind: kind, text: text,
                        date: now.addingTimeInterval(-age), duration: duration, isMuted: muted, isArchived: archived)
    }
}

@Suite("Messages: what the island says about a message")
struct MessageTextTests {
    @Test func plainTextIsItsOwnPreview() {
        let message = MessageFixture.message(text: "See you\n at   8")
        #expect(MessageText.preview(message, showText: true, hidingDetails: false) == "See you at 8")
    }

    @Test func otherKindsSayWhatTheyAre() {
        let voice = MessageFixture.message(kind: .voice, text: nil, duration: 12.4)
        #expect(MessageText.preview(voice, showText: true, hidingDetails: false) == "Voice message · 0:12")
        let photo = MessageFixture.message(kind: .image, text: "Look at this")
        #expect(MessageText.preview(photo, showText: true, hidingDetails: false) == "Photo · Look at this")
        let sticker = MessageFixture.message(kind: .sticker, text: nil)
        #expect(MessageText.preview(sticker, showText: true, hidingDetails: false) == "Sticker")
        let location = MessageFixture.message(kind: .location, text: nil)
        #expect(MessageText.preview(location, showText: true, hidingDetails: false) == "Location")
        let video = MessageFixture.message(kind: .video, text: nil, duration: 75)
        #expect(MessageText.preview(video, showText: true, hidingDetails: false) == "Video · 1:15")
    }

    @Test func hiddenTextLeavesOnlyTheKind() {
        let text = MessageFixture.message(text: "Secret plans")
        #expect(MessageText.preview(text, showText: false, hidingDetails: false) == "Message")
        #expect(MessageText.preview(text, showText: true, hidingDetails: true) == "Message", "never text while the screen is shared")
        let photo = MessageFixture.message(kind: .image, text: "Secret caption")
        #expect(MessageText.preview(photo, showText: true, hidingDetails: true) == "Photo")
        #expect(MessageText.body(text, showText: true, hidingDetails: true) == "Message")
        #expect(MessageText.body(text, showText: true, hidingDetails: false) == "Secret plans")
    }

    @Test func aGroupMessageNamesItsSender() {
        let message = MessageFixture.message(from: MessageFixture.studio, sender: "Alex")
        #expect(MessageText.title(message) == "Alex · Studio group")
        #expect(MessageText.title(MessageFixture.message()) == "Sam")
    }

    @Test func voiceOverSaysWhoAndWhatAndNothingWhileShared() {
        let message = MessageFixture.message(from: MessageFixture.studio, sender: "Alex", kind: .voice, text: nil, duration: 90)
        #expect(MessageText.spoken(message, showText: true, hidingDetails: false)
                == "Alex in Studio group: Voice message, 1 minute 30 seconds")
        #expect(MessageText.spoken(MessageFixture.message(), showText: true, hidingDetails: false) == "Message from Sam: See you at 8")
        #expect(MessageText.spoken(MessageFixture.message(), showText: false, hidingDetails: false) == "Message from Sam")
        #expect(MessageText.spoken(message, showText: true, hidingDetails: true) == "New WhatsApp message")
    }

    @Test func conversationPreviewMarksThePersonsOwnLastMessage() {
        var conversation = Conversation(ref: MessageFixture.sam, unread: 2, lastDate: MessageFixture.now, lastText: "On my way",
                                        lastFromMe: true, isMuted: true)
        #expect(MessageText.preview(conversation, showText: true, hidingDetails: false) == "You: On my way")
        #expect(MessageText.preview(conversation, showText: false, hidingDetails: false) == "Message")
        #expect(MessageText.spoken(conversation, showText: true, hidingDetails: false) == "Sam, 2 unread messages, muted, You: On my way")
        #expect(MessageText.spoken(conversation, showText: true, hidingDetails: true) == "Conversation, 2 unread messages, muted, Message")
        conversation.lastFromMe = false
        conversation.lastKind = .document
        conversation.lastText = "Plan.pdf"
        #expect(MessageText.preview(conversation, showText: true, hidingDetails: false) == "Document · Plan.pdf")
    }

    @Test func initialsComeFromTheFirstLetters() {
        #expect(MessageText.initials("Sam Lee") == "SL")
        #expect(MessageText.initials("studio") == "S")
        #expect(MessageText.initials("Studio group chat") == "SG")
        #expect(MessageText.initials("+44 7700 900123") == nil, "a number gets the person symbol")
    }

    @Test func longTextIsCut() {
        let message = MessageFixture.message(text: String(repeating: "a", count: 400))
        let preview = MessageText.preview(message, showText: true, hidingDetails: false)
        #expect(preview.count == MessageText.previewLength)
        #expect(preview.hasSuffix("…"))
    }

    @Test func timesReadLikeAChatList() {
        let time = MessageTime(locale: Locale(identifier: "en_GB"), timeZone: TimeZone(identifier: "Europe/London")!)
        let now = MessageFixture.now
        #expect(time.text(now.addingTimeInterval(-20), now: now) == "Now")
        #expect(time.text(now.addingTimeInterval(-26 * 3600), now: now) == "Yesterday")
        #expect(!time.text(now.addingTimeInterval(-3 * 86_400), now: now).contains(" "), "a weekday this week")
        #expect(time.text(now.addingTimeInterval(-40 * 86_400), now: now).count >= 5, "a date further back")
    }
}

@Suite("Messages: when a message pops")
struct MessagePopTests {
    private let calm = MessagePop.Context(quietInFocus: true, focused: false, serviceInFront: false)
    private let options = MessageOptions()

    @Test func aFreshMessagePops() {
        #expect(MessagePop.shouldPop(MessageFixture.message(), options: options, context: calm, now: MessageFixture.now))
    }

    @Test func oldRowsFromAHistorySyncStayQuiet() {
        let old = MessageFixture.message(age: MessagePop.freshness + 1)
        #expect(!MessagePop.shouldPop(old, options: options, context: calm, now: MessageFixture.now))
    }

    @Test func mutedAndArchivedPopOnlyWhenAsked() {
        let muted = MessageFixture.message(muted: true)
        let archived = MessageFixture.message(archived: true)
        #expect(!MessagePop.shouldPop(muted, options: options, context: calm, now: MessageFixture.now))
        #expect(!MessagePop.shouldPop(archived, options: options, context: calm, now: MessageFixture.now))
        let loud = MessageOptions(popMuted: true)
        #expect(MessagePop.shouldPop(muted, options: loud, context: calm, now: MessageFixture.now))
        #expect(MessagePop.shouldPop(archived, options: loud, context: calm, now: MessageFixture.now))
    }

    @Test func groupsFollowTheirSetting() {
        let group = MessageFixture.message(from: MessageFixture.studio, sender: "Alex")
        #expect(MessagePop.shouldPop(group, options: options, context: calm, now: MessageFixture.now))
        #expect(!MessagePop.shouldPop(group, options: MessageOptions(popGroups: false), context: calm, now: MessageFixture.now))
    }

    @Test func aFocusKeepsItQuietLikeAgentSounds() {
        let focused = MessagePop.Context(quietInFocus: true, focused: true, serviceInFront: false)
        #expect(!MessagePop.shouldPop(MessageFixture.message(), options: options, context: focused, now: MessageFixture.now))
        let unknown = MessagePop.Context(quietInFocus: true, focused: nil, serviceInFront: false)
        #expect(MessagePop.shouldPop(MessageFixture.message(), options: options, context: unknown, now: MessageFixture.now),
                "when macOS won't say, it pops, as sounds play")
        let allowed = MessagePop.Context(quietInFocus: false, focused: true, serviceInFront: false)
        #expect(MessagePop.shouldPop(MessageFixture.message(), options: options, context: allowed, now: MessageFixture.now))
    }

    @Test func notWhileTheServicesAppIsInFront() {
        let front = MessagePop.Context(quietInFocus: false, focused: nil, serviceInFront: true)
        #expect(!MessagePop.shouldPop(MessageFixture.message(), options: options, context: front, now: MessageFixture.now))
    }

    @Test func aBurstShowsTheNewestThatPops() {
        let batch = [MessageFixture.message(10, text: "one"), MessageFixture.message(12, text: "three", muted: true),
                     MessageFixture.message(11, text: "two")]
        #expect(MessagePop.pick(batch, options: options, context: calm, now: MessageFixture.now)?.serial == 11)
        #expect(MessagePop.pick([], options: options, context: calm, now: MessageFixture.now) == nil)
    }

    @Test func theMomentRanksBelowCallsAndAgentsThatNeedYouAboveMusic() {
        let message = IslandActivity.message(MessageFixture.message())
        #expect(message.priority < IslandActivity.call(app: "FaceTime", since: MessageFixture.now).priority)
        #expect(message.priority < IslandActivity.agentNeedsYou(.claude, project: "app").priority)
        #expect(message.priority > IslandActivity.nowPlaying(title: "Song", isPlaying: true).priority)
        #expect(message.priority > IslandActivity.agentWorking(.claude, project: "app", since: MessageFixture.now).priority)
        #expect(message.priority > IslandActivity.agentDone(.claude, project: "app").priority)
        #expect(IslandActivity.mostImportant([.nowPlaying(title: "Song", isPlaying: true), message]) == message)
        #expect(message.caption == "Sam")
        #expect(!message.showsOverFullScreen)
    }

    @Test func theClosedIslandSpeaksWithoutTheText() {
        let message = IslandActivity.message(MessageFixture.message())
        #expect(message.spokenLabel(now: MessageFixture.now) == "Message from Sam")
        #expect(message.spokenLabel(now: MessageFixture.now, hidingDetails: true) == "New WhatsApp message")
    }

    @Test func noServiceCanReplyYet() {
        for service in MessageService.allCases { #expect(!MessageCapabilities.canReply(service)) }
        #expect(MessageFixture.sam.key == "whatsapp:447700900123@s.whatsapp.net")
    }
}

private func observe(_ watch: inout MessageReadWatch, _ unread: [String: Int]) -> Bool {
    watch.observe(unread)
}

@Suite("Messages: reading the conversation in its app ends the moment")
struct MessageReadWatchTests {
    @Test func onlyADropAfterUnreadCounts() {
        var watch = MessageReadWatch()
        watch.watch("whatsapp:a")
        #expect(!observe(&watch, [:]), "the unread count may not be written yet")
        #expect(!observe(&watch, ["whatsapp:a": 1]))
        #expect(!observe(&watch, ["whatsapp:a": 2, "whatsapp:b": 1]))
        #expect(observe(&watch, ["whatsapp:b": 1]), "read in the app")
        #expect(!observe(&watch, [:]), "once")
        #expect(watch.conversation == nil)
    }

    @Test func anotherConversationStartsAgain() {
        var watch = MessageReadWatch()
        watch.watch("whatsapp:a")
        _ = watch.observe(["whatsapp:a": 1])
        watch.watch("whatsapp:b")
        #expect(!observe(&watch, [:]), "b was never seen unread")
    }

    @Test func listsMergeNewestFirst() {
        let old = Conversation(ref: MessageFixture.sam, lastDate: MessageFixture.now.addingTimeInterval(-100))
        let new = Conversation(ref: MessageFixture.studio, lastDate: MessageFixture.now)
        let merged = MessageLists.merged([[old], [new, old]], limit: 5)
        #expect(merged.map(\.name) == ["Studio group", "Sam"])
        #expect(MessageLists.merged([[old, new]], limit: 1).map(\.name) == ["Studio group"])
    }
}
