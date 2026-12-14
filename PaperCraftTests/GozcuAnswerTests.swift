//
//  GozcuAnswerTests.swift
//  PaperCraftTests
//

import Testing
@testable import PaperCraft

struct GozcuAnswerTests {

    @Test func readsLabelBoxAndText() {
        let items = GozcuAnswer.parse(#"[{"label":"button","bbox_2d":[44,165,952,210],"text":"Giriş"}]"#)
        #expect(items == [GozcuItem(label: "button", box: [44, 165, 952, 210], text: "Giriş")])
    }

    @Test func readsJsonInsideCodeFence() {
        let items = GozcuAnswer.parse("İşte liste:\n```json\n[{\"label\":\"text\",\"bbox_2d\":[1,2,3,4]}]\n```")
        #expect(items == [GozcuItem(label: "text", box: [1, 2, 3, 4], text: nil)])
    }

    @Test func truncatedAnswerIsUnreadable() {
        #expect(GozcuAnswer.parse(#"[{"label":"text","bbox_2d":[1,2,3,4]},{"label":"bu"#) == nil)
    }

    @Test func itemsWithoutFourNumbersAreDropped() {
        let items = GozcuAnswer.parse(#"[{"label":"text","bbox_2d":[1,2,3]},{"label":"image","bbox_2d":[1,2,3,4.6]},"x"]"#)
        #expect(items == [GozcuItem(label: "image", box: [1, 2, 3, 5], text: nil)])
    }

    @Test func hugeOrInfiniteNumbersDropTheItem() {
        let items = GozcuAnswer.parse(#"[{"label":"text","bbox_2d":[1,2,3,1e30]},{"label":"image","bbox_2d":[1,2,3,4]}]"#)
        #expect(items == [GozcuItem(label: "image", box: [1, 2, 3, 4], text: nil)])
    }

    @Test func emptyListIsReadable() { #expect(GozcuAnswer.parse("[]") == []) }
}
