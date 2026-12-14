//
//  MimarTests.swift
//  PaperCraftTests
//

import Testing
@testable import PaperCraft

struct MimarTests {

    @Test func alignsCloseEdgesAndEqualRowHeights() {
        let out = Mimar.tidy([GozcuItem(label: "button", box: [45, 700, 950, 760], text: "Google"),
                              GozcuItem(label: "button", box: [52, 772, 946, 828], text: "Apple")])
        #expect(out.map(\.box) == [[48, 700, 948, 758], [48, 772, 948, 830]])   // 48.5 → 48: çifte yuvarlama
    }

    @Test func dropsDuplicatesAndSorts() {
        let out = Mimar.tidy([GozcuItem(label: "text", box: [100, 500, 400, 530], text: "Alt"),
                              GozcuItem(label: "text", box: [100, 100, 400, 130], text: "Üst"),
                              GozcuItem(label: "text", box: [102, 101, 401, 131], text: "Üst")])
        #expect(out.map(\.text) == ["Üst", "Alt"])
    }

    @Test func barsSpanFullWidth() {
        let out = Mimar.tidy([GozcuItem(label: "tabBar", box: [3, 920, 990, 1000], text: nil),
                              GozcuItem(label: "navigationBar", box: [10, 50, 995, 100], text: nil)])
        #expect(out.map(\.box) == [[0, 50, 1000, 100], [0, 920, 1000, 1000]])
    }
}
