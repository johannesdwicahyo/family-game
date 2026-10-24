import XCTest

/// Huddle 1.1 games (ABC Lima Dasar, Kategori Kilat, Trivia, Truth or Dare), played to their result screens.
/// An extension so the Indonesian subclass runs them too.
extension PlayThroughTests {
    /// A screenshot once the phase slide has finished.
    func shotB(_ name: String) {
        sleep(1)
        shot(name)
    }

    /// Opens a game card that may be further down the (lazy) hub grid.
    func openB(_ gameName: String, shotName: String? = nil) {
        let card = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", gameName)).firstMatch
        var tries = 0
        while !card.waitForExistence(timeout: 1) && tries < 8 {
            app.swipeUp(velocity: .slow)
            tries += 1
        }
        if let shotName { shotB(shotName) }
        open(gameName)
    }

    func testABC() {
        launch(players: ["Mia", "Leo", "Sam"])
        openB(t("Name Place Animal", "ABC Lima Dasar"))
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

    func testKategoriKilat() {
        launch(players: ["Mia", "Leo", "Sam"])
        openB(t("Category Blitz", "Kategori Kilat"))
        shotB("kilat_1_setup")
        tap(t("12 sec", "12 dtk"))
        tap("3")
        start()
        for r in 0..<3 {
            if r == 0 { shotB("kilat_2_ready") }
            tap(t("GO!", "MULAI!"))
            for _ in 0..<3 { tap(t("GOT ONE", "BISA")) }
            if r == 0 { shotB("kilat_3_play") }
            tap(t("OUT", "GUGUR"))
            if r == 0 { shotB("kilat_4_out") }
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", t("NEXT:", "LANJUT:"))).firstMatch.tap()
            tap(t("OUT", "GUGUR"))
            if r == 0 { shotB("kilat_5_round") }
            tap(r == 2 ? t("SEE RESULTS", "LIHAT HASIL") : t("NEXT ROUND", "RONDE BERIKUTNYA"))
        }
        XCTAssertTrue(app.buttons[t("PLAY AGAIN", "MAIN LAGI")].waitForExistence(timeout: 5))
        shotB("kilat_6_result")
    }

    func testTrivia() {
        launch(players: ["Mia", "Leo", "Sam"])
        openB("Trivia")
        tap(t("Mixed", "Campur"))
        shotB("trivia_1_setup")
        start()
        for n in 0..<10 {
            if n == 0 { shotB("trivia_2_question") }
            tap(["Mia", "Leo", "Sam"][n % 3])
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "A: ")).firstMatch.tap()
            let next = n == 9 ? t("SEE RESULTS", "LIHAT HASIL") : t("NEXT QUESTION", "SOAL BERIKUTNYA")
            if !exists(next) { tap(t("Nobody knows — show the answer", "Nggak ada yang tahu — lihat jawaban")) }
            if n == 0 { shotB("trivia_3_reveal") }
            tap(next)
        }
        XCTAssertTrue(app.buttons[t("PLAY AGAIN", "MAIN LAGI")].waitForExistence(timeout: 5))
        shotB("trivia_4_result")
    }

    func testTruthOrDare() {
        launch(players: ["Mia", "Leo", "Sam"])
        openB(t("Truth or Dare", "Jujur atau Tantangan"), shotName: "tod_0_hub")
        tap(t("Couples", "Pasangan"))
        tap("2")
        shotB("tod_1_setup")
        start()
        for turn in 0..<6 {
            if turn == 0 { shotB("tod_2_choose") }
            tap(turn % 2 == 0 ? t("Truth", "Jujur") : t("Dare", "Tantangan"))
            if turn == 1 {
                tap(t("Swap card (2 left)", "Ganti kartu (sisa 2)"))
                shotB("tod_3_card")
            }
            tap(turn % 2 == 0 ? t("ANSWERED · +1", "SUDAH JAWAB · +1") : t("DONE IT · +2", "SUDAH · +2"))
        }
        XCTAssertTrue(app.buttons[t("PLAY AGAIN", "MAIN LAGI")].waitForExistence(timeout: 5))
        shotB("tod_4_result")
    }
}
