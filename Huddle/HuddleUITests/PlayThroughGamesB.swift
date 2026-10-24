import XCTest

/// Huddle 1.1 games (ABC Lima Dasar, Kategori Kilat, Trivia, Truth or Dare), played to their result screens.
/// An extension so the Indonesian subclass runs them too.
extension PlayThroughTests {
    /// A screenshot once the phase slide has finished.
    func shotB(_ name: String) {
        sleep(1)
        shot(name)
    }

    func testABC() {
        launch(players: ["Mia", "Leo", "Sam"])
        open(t("Name Place Animal", "ABC Lima Dasar"))
        shotB("abc_1_setup")
        tap("3")
        start()
        for r in 0..<3 {
            tap(t("COUNT IT", "HITUNG"))
            let go = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", t("START ·", "MULAI ·"))).firstMatch
            XCTAssertTrue(go.waitForExistence(timeout: 5))
            if r == 0 { shotB("abc_2_letter") }
            go.tap()
            if r == 0 { shotB("abc_3_write") }
            tap(t("STOP! PENS DOWN", "STOP! PULPEN TURUN"))
            for c in 0..<5 {
                tap("\(["Mia", "Sam", "Mia", "Sam", "Mia"][c]) 10")
                tap("Leo 5")
                if r == 0 && c == 0 { shotB("abc_4_score") }
                tap(c == 4 ? t("DONE SCORING", "SELESAI MENILAI") : t("NEXT CATEGORY", "KATEGORI BERIKUTNYA"))
            }
            if r == 0 { shotB("abc_5_summary") }
            tap(r == 2 ? t("SEE RESULTS", "LIHAT HASIL") : t("NEXT ROUND", "RONDE BERIKUTNYA"))
        }
        XCTAssertTrue(app.buttons[t("PLAY AGAIN", "MAIN LAGI")].waitForExistence(timeout: 5))
        shotB("abc_6_result")
    }
}
