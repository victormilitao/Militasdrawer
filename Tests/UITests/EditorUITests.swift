import XCTest

final class EditorUITests: XCTestCase {
    @MainActor func testArrowFollowsSourceWhenDragStartsAtItsEdge() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let canvas = app.otherElements["drawingCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        func point(_ x: Double, _ y: Double) -> XCUICoordinate {
            canvas.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
        }
        for left in [0.15, 0.65] {
            app.buttons["shapePickerButton"].tap()
            app.buttons["shapeOption_rectangle"].tap()
            point(left, 0.25).press(forDuration: 0.1, thenDragTo: point(left + 0.2, 0.45))
        }
        app.buttons["Arrow"].tap()
        point(0.35, 0.35).press(forDuration: 0.1, thenDragTo: point(0.75, 0.35))
        point(0.25, 0.35).press(forDuration: 0.1, thenDragTo: point(0.25, 0.65))

        // The space between the shapes should contain only the new diagonal.
        let delete = app.buttons["Delete Selection"]
        point(0.5, 0.35).tap()
        XCTAssertTrue(delete.wait(for: \.isEnabled, toEqual: false, timeout: 3))
        point(0.5, 0.5).tap()
        XCTAssertTrue(delete.wait(for: \.isEnabled, toEqual: true, timeout: 3))

        // Pull the selected arrow's start into empty space, then reconnect it.
        point(0.35, 0.59).press(forDuration: 0.1, thenDragTo: point(0.25, 0.35))
        point(0.5, 0.5).tap()
        XCTAssertTrue(delete.wait(for: \.isEnabled, toEqual: false, timeout: 3))
        point(0.5, 0.35).tap()
        XCTAssertTrue(delete.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        point(0.25, 0.35).press(forDuration: 0.1, thenDragTo: point(0.25, 0.65))
        point(0.25, 0.65).press(forDuration: 0.1, thenDragTo: point(0.25, 0.25))
        point(0.5, 0.5).tap()
        XCTAssertTrue(delete.wait(for: \.isEnabled, toEqual: false, timeout: 3))
        point(0.5, 0.30).tap()
        XCTAssertTrue(delete.wait(for: \.isEnabled, toEqual: true, timeout: 3))
    }

    @MainActor func testExportDrawingOpensShareSheet() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let canvas = app.otherElements["drawingCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        let export = app.buttons["exportDrawingButton"]
        XCTAssertFalse(export.isEnabled)
        app.buttons["Rectangle"].tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.2))
            .press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.4)))
        XCTAssertTrue(export.isEnabled)
        export.tap()
        XCTAssertTrue(app.cells["Save to Files"].waitForExistence(timeout: 10))
    }

    @MainActor func testEdgeSwipeOpensDrawingsWithoutDrawingOnCanvas() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        let canvas = app.otherElements["drawingCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        app.buttons["Retângulo"].tap()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
            .withOffset(CGVector(dx: 8, dy: 0))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.5)))
        let newDrawing = app.buttons["Novo desenho"]
        XCTAssertTrue(newDrawing.waitForExistence(timeout: 3))
        newDrawing.swipeLeft()
        XCTAssertTrue(app.buttons["recentDrawingsButton"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["recentDrawingsButton"].isHittable)
        XCTAssertEqual(canvas.value as? String, "0 elementos")
    }

    @MainActor func testTopLeftButtonOpensRecentDrawingsFromEntireTouchArea() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        let recent = app.buttons["recentDrawingsButton"]
        XCTAssertTrue(recent.waitForExistence(timeout: 10))
        XCTAssertTrue(recent.isHittable)
        // Tap the padding, outside the symbol itself.
        recent.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        let newDrawing = app.buttons["Novo desenho"]
        XCTAssertTrue(newDrawing.waitForExistence(timeout: 3))
        XCTAssertTrue(newDrawing.isHittable)
        newDrawing.tap()
        XCTAssertEqual(app.buttons["Renomear desenho"].value as? String, "Sem título 2")
        recent.tap()
        XCTAssertTrue(newDrawing.waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Sem título 1"].exists)
        XCTAssertTrue(app.staticTexts["Sem título 2"].exists)
    }
    @MainActor func testRecentDrawingsSwitchAndRestoreLastOpened() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        let canvas = app.otherElements["drawingCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        app.buttons["Retângulo"].tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.2)).press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.4)))
        app.buttons["Desenhos recentes"].tap()
        app.buttons["Novo desenho"].tap()
        XCTAssertEqual(canvas.value as? String, "0 elementos")
        XCTAssertFalse(app.buttons["Desfazer"].isEnabled)
        app.buttons["Desenhos recentes"].tap()
        app.buttons.containing(.staticText, identifier: "Sem título 1").firstMatch.tap()
        XCTAssertEqual(canvas.value as? String, "1 elementos")
        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        XCTAssertEqual(canvas.value as? String, "1 elementos")
        app.buttons["Desenhos recentes"].tap()
        app.buttons.containing(.staticText, identifier: "Sem título 2").firstMatch.tap()
        XCTAssertEqual(canvas.value as? String, "0 elementos")
    }
    @MainActor func testEnglishAndUnsupportedLanguageFallback() throws {
        for language in ["en-US", "fr-FR", "pt-BR"] {
            let app = XCUIApplication()
            app.launchArguments = ["-ui-testing-reset", "-AppleLanguages", "(\(language))", "-AppleLocale", "en_US"]
            app.launch()
            XCTAssertTrue(app.buttons[language == "pt-BR" ? "Retângulo" : "Rectangle"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons[language == "pt-BR" ? "Desfazer" : "Undo"].exists)
            XCTAssertFalse(app.staticTexts[language == "pt-BR" ? "Salvo neste dispositivo" : "Saved on this device"].exists)
            XCTAssertEqual(app.otherElements["drawingCanvas"].value as? String, language == "pt-BR" ? "0 elementos" : "0 elements")
            app.buttons["recentDrawingsButton"].tap()
            XCTAssertTrue(app.buttons[language == "pt-BR" ? "Novo desenho" : "New Drawing"].waitForExistence(timeout: 3))
            XCTAssertTrue(app.staticTexts["Militasdraw"].exists)
            XCTAssertTrue(app.staticTexts[language == "pt-BR" ? "Sem título 1" : "Untitled 1"].exists)
            app.terminate()
        }
    }


    @MainActor func testStandaloneTextEditsInlineAndDiscardsEmptyDrafts() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        let canvas = app.otherElements["drawingCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        app.buttons["Texto"].tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.2)).tap()
        let editor = app.textViews["canvasTextEditor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        if app.buttons["Continue"].firstMatch.exists { app.buttons["Continue"].firstMatch.tap() }
        XCTAssertFalse(app.buttons["Salvar"].exists)
        XCTAssertFalse(app.buttons["Concluir"].exists)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.2)).tap()
        XCTAssertEqual(canvas.value as? String, "0 elementos")
        app.buttons["Texto"].tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.2)).tap()
        editor.typeText("Texto livre\nSegunda linha")
        XCTAssertEqual(editor.value as? String, "Texto livre\nSegunda linha")
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Texto livre direto no quadro"; shot.lifetime = .keepAlways; add(shot)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.2)).tap()
        XCTAssertEqual(canvas.value as? String, "1 elementos")
        app.buttons["Desfazer"].tap()
        XCTAssertEqual(canvas.value as? String, "0 elementos")
        app.buttons["Refazer"].tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.21)).doubleTap()
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        XCTAssertEqual(editor.value as? String, "Texto livre\nSegunda linha")
        editor.tap()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText(XCUIKeyboardKey.delete.rawValue)
        XCTAssertEqual(editor.value as? String, "")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.2)).tap()
        XCTAssertEqual(canvas.value as? String, "0 elementos")
        app.buttons["Desfazer"].tap()
        XCTAssertEqual(canvas.value as? String, "1 elementos")
    }
    @MainActor func testMarqueeSelectionMovesAndDeletesMultipleObjects() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        let canvas = app.otherElements["drawingCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        func drag(_ x: Double, _ y: Double, _ endX: Double, _ endY: Double) {
            canvas.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: endX, dy: endY)))
        }
        app.buttons["Retângulo"].tap(); drag(0.15, 0.2, 0.3, 0.35)
        app.buttons["Elipse"].tap(); drag(0.5, 0.2, 0.65, 0.35)
        app.buttons["Losango"].tap(); drag(0.7, 0.7, 0.85, 0.85)
        drag(0.1, 0.15, 0.68, 0.4)
        XCTAssertTrue(app.buttons["Excluir seleção"].isEnabled)
        XCTAssertFalse(app.buttons["Editar texto"].exists)
        drag(0.22, 0.27, 0.3, 0.52)
        // Old area is now empty; the selection gesture must not create an undo entry.
        drag(0.1, 0.15, 0.68, 0.4)
        XCTAssertFalse(app.buttons["Excluir seleção"].isEnabled)
        // Reverse-direction marquee encloses both moved shapes, excluding the diamond.
        drag(0.76, 0.64, 0.2, 0.43)
        XCTAssertTrue(app.buttons["Excluir seleção"].isEnabled)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Seleção múltipla"; shot.lifetime = .keepAlways; add(shot)
        app.buttons["Excluir seleção"].tap()
        XCTAssertEqual(canvas.value as? String, "1 elementos")
        app.buttons["Desfazer"].tap()
        XCTAssertEqual(canvas.value as? String, "3 elementos")
        app.buttons["Desfazer"].tap()
        drag(0.1, 0.15, 0.68, 0.4)
        app.buttons["Excluir seleção"].tap()
        XCTAssertEqual(canvas.value as? String, "1 elementos")
    }
    @MainActor func testDoubleTapEditsCenteredShapeText() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        let canvas = app.otherElements["drawingCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        for tool in ["Retângulo", "Elipse", "Losango"] {
            app.buttons[tool].tap()
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.15)).press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.65)))
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.4)).doubleTap()
            let editor = app.textViews["shapeTextEditor"]
            XCTAssertTrue(editor.waitForExistence(timeout: 3))
            if app.buttons["Continue"].firstMatch.exists { app.buttons["Continue"].firstMatch.tap() }
            XCTAssertFalse(app.buttons["Salvar"].exists)
            XCTAssertFalse(app.buttons["Concluir"].exists)
            editor.typeText("Ideia\ncentral")
            XCTAssertEqual(editor.value as? String, "Ideia\ncentral")
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.name = "Digitação na forma - \(tool)"; shot.lifetime = .keepAlways; add(shot)
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.2)).tap()
            XCTAssertTrue(canvas.waitForExistence(timeout: 3))
            XCTAssertEqual(canvas.value as? String, "1 elementos")
            app.buttons["Desfazer"].tap()
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.4)).doubleTap()
            XCTAssertEqual(editor.value as? String, "")
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.2)).tap()
            app.buttons["Refazer"].tap()
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.4)).doubleTap()
            XCTAssertEqual(editor.value as? String, "Ideia\ncentral")
            editor.typeKey("a", modifierFlags: .command)
            editor.typeText(XCUIKeyboardKey.delete.rawValue)
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.2)).tap()
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.4)).doubleTap()
            XCTAssertEqual(editor.value as? String, "")
            // Tapping outside finishes inline editing and dismisses the keyboard.
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.2)).tap()
            let dismissed = NSPredicate { _, _ in (!editor.exists || !editor.isHittable) && !app.keyboards.firstMatch.exists }
            expectation(for: dismissed, evaluatedWith: app)
            waitForExpectations(timeout: 3)
            XCTAssertEqual(canvas.value as? String, "1 elementos")
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.4)).tap()
            app.buttons["Excluir seleção"].tap()
            XCTAssertEqual(canvas.value as? String, "0 elementos")
        }
    }
    @MainActor func testShapesSwitchToSelectionAndResizeWithoutCreatingObjects() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        let canvas = app.otherElements["drawingCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        for tool in ["Selecionar", "Navegar", "shapePickerButton", "Seta", "Desenhar", "Texto"] {
            XCTAssertTrue(app.buttons[tool].isHittable, "Ferramenta deve caber na tela: \(tool)")
        }
        for tool in ["rectangle", "ellipse", "diamond"] {
            app.buttons["shapePickerButton"].tap()
            app.buttons["shapeOption_\(tool)"].tap()
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.2)).press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
            XCTAssertTrue(app.buttons["Selecionar"].isSelected)
            XCTAssertEqual(canvas.value as? String, "1 elementos")
            // The lower-right handle extends the existing shape.
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.75)))
            XCTAssertEqual(canvas.value as? String, "1 elementos")
            // This point is inside the enlarged shape but outside its old bounds.
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.58, dy: 0.58)).tap()
            XCTAssertTrue(app.buttons["Excluir seleção"].isEnabled)
            // Undo must restore the original bounds.
            app.buttons["Desfazer"].tap()
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.58, dy: 0.58)).tap()
            XCTAssertFalse(app.buttons["Excluir seleção"].isEnabled)
            // Dragging empty space must not create another shape.
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.8)).press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.9)))
            XCTAssertEqual(canvas.value as? String, "1 elementos")
            app.buttons["Desfazer"].tap()
            XCTAssertEqual(canvas.value as? String, "0 elementos")
        }
    }
    @MainActor func testDrawingUndoTextAndPersistence() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        let canvas = app.otherElements["drawingCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        XCTAssertEqual(canvas.value as? String, "0 elementos")
        app.buttons["Retângulo"].tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.25)).press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.45)))
        XCTAssertEqual(canvas.value as? String, "1 elementos")
        app.buttons["Desfazer"].tap()
        XCTAssertEqual(canvas.value as? String, "0 elementos")
        app.buttons["Refazer"].tap()
        XCTAssertEqual(canvas.value as? String, "1 elementos")
        app.buttons["Elipse"].tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.6)).press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.8)))
        XCTAssertEqual(canvas.value as? String, "2 elementos")
        app.buttons["Seta"].tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.35)).press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.7)))
        XCTAssertEqual(canvas.value as? String, "3 elementos")
        app.buttons["Texto"].tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.1)).tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.tap(); editor.typeText("Minha primeira ideia")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.2)).tap()
        XCTAssertEqual(canvas.value as? String, "4 elementos")
        XCTAssertTrue(app.staticTexts["Salvo neste dispositivo"].waitForExistence(timeout: 5))
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); shot.name = "Editor com diagrama"; shot.lifetime = .keepAlways; add(shot)
        app.terminate(); app.launchArguments = ["-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]; app.launch()
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        XCTAssertEqual(canvas.value as? String, "4 elementos")
    }
    @MainActor func testInkSelectionZoomAndLandscape() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        let canvas = app.otherElements["drawingCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        app.buttons["shapePickerButton"].tap()
        app.buttons["shapeOption_diamond"].tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.2)).press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        app.buttons["Desenhar"].tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.65)).press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.8)))
        XCTAssertEqual(canvas.value as? String, "2 elementos")
        XCTAssertTrue(app.buttons["Selecionar"].isSelected)
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.35)).press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.4)))
        app.buttons["Excluir seleção"].tap()
        XCTAssertEqual(canvas.value as? String, "1 elementos")
        app.buttons["Desfazer"].tap()
        XCTAssertEqual(canvas.value as? String, "2 elementos")
        canvas.pinch(withScale: 1.5, velocity: 1)
        XCTAssertEqual(canvas.value as? String, "2 elementos")
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let landscape = NSPredicate { _, _ in app.frame.width > app.frame.height }
        expectation(for: landscape, evaluatedWith: app)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.buttons["Desfazer"].isHittable)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Editor em paisagem"; shot.lifetime = .keepAlways; add(shot)
    }

    @MainActor func testFreehandStrokeCanBeResizedOnTheNextDrag() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        let canvas = app.otherElements["drawingCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        func point(_ x: Double, _ y: Double) -> XCUICoordinate {
            canvas.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
        }

        app.buttons["Desenhar"].tap()
        XCTAssertTrue(app.staticTexts["Desenhe um círculo, uma elipse, um retângulo ou um losango e solte para criar a forma."].exists)
        point(0.2, 0.3).press(forDuration: 0.1, thenDragTo: point(0.5, 0.5))
        XCTAssertTrue(app.buttons["Selecionar"].isSelected)
        let deleteSelection = app.buttons["Excluir seleção"]
        XCTAssertTrue(deleteSelection.isEnabled)

        point(0.5, 0.5).press(forDuration: 0.1, thenDragTo: point(0.75, 0.7))
        XCTAssertEqual(canvas.value as? String, "1 elementos")
        point(0.8, 0.3).tap()
        XCTAssertTrue(deleteSelection.wait(for: \.isEnabled, toEqual: false, timeout: 3))
        point(0.64, 0.62).tap()
        XCTAssertTrue(deleteSelection.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        app.buttons["Desfazer"].tap()
        point(0.38, 0.42).tap()
        XCTAssertTrue(deleteSelection.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        point(0.64, 0.62).tap()
        XCTAssertTrue(deleteSelection.wait(for: \.isEnabled, toEqual: false, timeout: 3))
    }

}
